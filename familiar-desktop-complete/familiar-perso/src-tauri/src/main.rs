#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod ai;
mod apps;
mod icons;
mod media;
mod privacy;
mod running;
mod sysctl;

use serde::Serialize;
use std::{
    collections::HashSet,
    sync::{
        atomic::{AtomicBool, Ordering},
        Mutex,
    },
    time::Duration,
};
use tauri::{AppHandle, Manager, State};

// Vrai quand l'app joue le rôle de bureau (fenêtre gardée derrière les autres).
static DESKTOP: AtomicBool = AtomicBool::new(false);

// Liste blanche : seuls les raccourcis (Windows) ou fichiers .desktop (Linux) découverts
// par l'application peuvent être lancés. Le front ne peut pas exécuter un chemin arbitraire.
#[derive(Default)]
struct Allowed(Mutex<HashSet<String>>);

#[tauri::command]
fn list_apps(state: State<Allowed>) -> Vec<apps::AppEntry> {
    let mut apps = apps::list();
    apps.sort_by_key(|a| a.name.to_lowercase());
    apps.dedup_by(|a, b| a.name.eq_ignore_ascii_case(&b.name));
    let mut set = state.0.lock().unwrap();
    set.clear();
    set.extend(apps.iter().map(|a| a.path.clone()));
    apps
}

#[tauri::command]
fn launch_app(path: String, state: State<Allowed>) -> Result<(), String> {
    if !state.0.lock().unwrap().contains(&path) {
        return Err("Raccourci non autorisé".into());
    }
    apps::launch(&path)
}

#[derive(Serialize)]
struct Mon {
    name: String,
    x: i32,
    y: i32,
    w: u32,
    h: u32,
    primary: bool,
}

// Liste des écrans branchés (pour choisir sur lequel afficher Familiar).
#[tauri::command]
async fn list_monitors(app: AppHandle) -> Result<Vec<Mon>, String> {
    let w = app.get_webview_window("main").ok_or("Fenêtre introuvable")?;
    let prim = w
        .primary_monitor()
        .map_err(|e| e.to_string())?
        .map(|m| (m.position().x, m.position().y));
    let ms = w.available_monitors().map_err(|e| e.to_string())?;
    Ok(ms
        .iter()
        .map(|m| Mon {
            name: m.name().map(|s| s.to_string()).unwrap_or_default(),
            x: m.position().x,
            y: m.position().y,
            w: m.size().width,
            h: m.size().height,
            primary: Some((m.position().x, m.position().y)) == prim,
        })
        .collect())
}

// Place la fenêtre : écran choisi (x, y = coin de l'écran, sinon on ne le change pas),
// puis mode Bureau (maximisée, sans bouton dans la barre des tâches, toujours derrière les autres fenêtres)
// ou mode plein écran (par-dessus tout).
#[tauri::command]
async fn set_desktop_mode(app: AppHandle, on: bool, x: Option<i32>, y: Option<i32>) -> Result<(), String> {
    let w = app.get_webview_window("main").ok_or("Fenêtre introuvable")?;
    DESKTOP.store(on, Ordering::Relaxed);
    let e = |x: tauri::Error| x.to_string();
    // Sous Linux (surtout Wayland), « derrière » et « sans barre des tâches » ne sont pas
    // toujours possibles : on ignore l'échec au lieu de bloquer le changement de mode.
    let soft = |r: tauri::Result<()>| -> Result<(), String> {
        if cfg!(windows) { r.map_err(|x| x.to_string()) } else { Ok(()) }
    };
    if let (Some(px), Some(py)) = (x, y) {
        let found = w
            .available_monitors()
            .map_err(e)?
            .iter()
            .any(|m| m.position().x == px && m.position().y == py);
        if found {
            w.set_fullscreen(false).map_err(e)?;
            w.unmaximize().map_err(e)?;
            w.set_position(tauri::Position::Physical(tauri::PhysicalPosition { x: px, y: py }))
                .map_err(e)?;
            std::thread::sleep(Duration::from_millis(200));
        }
    }
    if on {
        w.set_fullscreen(false).map_err(e)?;
        w.maximize().map_err(e)?;
        soft(w.set_skip_taskbar(true))?;
        soft(w.set_always_on_bottom(true))?;
    } else {
        soft(w.set_always_on_bottom(false))?;
        soft(w.set_skip_taskbar(false))?;
        w.set_fullscreen(true).map_err(e)?;
    }
    Ok(())
}

#[tauri::command]
async fn ai_chat(provider: String, base_url: String, model: String, api_key: String, system: String, messages: Vec<ai::Msg>) -> Result<String, String> {
    ai::chat(&provider, &base_url, &model, &api_key, &system, &messages).await
}

#[tauri::command]
async fn fetch_text(url: String) -> Result<String, String> {
    ai::fetch_text(&url).await
}

#[tauri::command]
async fn ai_models(provider: String, base_url: String, api_key: String) -> Result<Vec<String>, String> {
    ai::models(&provider, &base_url, &api_key).await
}

#[tauri::command]
fn quit(app: AppHandle) {
    app.exit(0);
}

#[tauri::command]
async fn media_control(action: String) -> Result<(), String> {
    media::control(&action)
}

// Services musique et réglages : liste blanche fixe, aucune URL arbitraire venant du front.
#[tauri::command]
fn open_service(name: String) -> Result<(), String> {
    apps::open_service(&name)
}

// Ouvre un lien https dans le navigateur par défaut (pour les sites qui refusent l'affichage en cadre).
#[tauri::command]
fn open_url(url: String) -> Result<(), String> {
    if !url.starts_with("https://") || url.len() > 2048 || url.chars().any(|c| c.is_whitespace() || c == '"') {
        return Err("Lien non autorisé".into());
    }
    apps::open_url(&url)
}

// Icônes : uniquement pour des applications découvertes par list_apps (liste blanche).
#[tauri::command]
async fn app_icons(paths: Vec<String>, state: State<'_, Allowed>) -> Result<Vec<String>, String> {
    let mut idx = vec![];
    let mut list = vec![];
    {
        let set = state.0.lock().unwrap();
        for (i, p) in paths.iter().enumerate() {
            if set.contains(p) {
                idx.push(i);
                list.push(p.clone());
            }
        }
    }
    let icons = tauri::async_runtime::spawn_blocking(move || icons::extract(&list))
        .await
        .map_err(|e| e.to_string())?;
    let mut out = vec![String::new(); paths.len()];
    for (k, i) in idx.into_iter().enumerate() {
        if let Some(v) = icons.get(k) {
            out[i] = v.clone();
        }
    }
    Ok(out)
}

#[tauri::command]
async fn privacy_status() -> privacy::Privacy {
    privacy::status()
}

#[tauri::command]
async fn running_windows() -> Vec<running::Win> {
    running::list()
}

#[tauri::command]
async fn sys_status() -> sysctl::SysStatus {
    sysctl::status()
}

#[tauri::command]
async fn set_volume(level: f32) -> Result<(), String> {
    sysctl::set_volume(level)
}

#[tauri::command]
async fn set_mute(muted: bool) -> Result<(), String> {
    sysctl::set_mute(muted)
}

#[tauri::command]
async fn set_radio(kind: String, on: bool) -> Result<(), String> {
    sysctl::set_radio(&kind, on)
}

fn main() {
    tauri::Builder::default()
        .manage(Allowed::default())
        .setup(|app| {
            media::start_media(app.handle().clone());
            media::start_spectrum(app.handle().clone());
            if let Some(w) = app.get_webview_window("main") {
                // Quand on clique sur Familiar, on le renvoie aussitôt derrière les autres fenêtres.
                let w1 = w.clone();
                w.on_window_event(move |ev| {
                    if let tauri::WindowEvent::Focused(true) = ev {
                        if DESKTOP.load(Ordering::Relaxed) {
                            let w2 = w1.clone();
                            std::thread::spawn(move || {
                                let _ = w2.set_always_on_bottom(false);
                                let _ = w2.set_always_on_bottom(true);
                            });
                        }
                    }
                });
                // Win+D ou « réduire tout » : on remet Familiar à l'écran, c'est le bureau.
                let w3 = w.clone();
                std::thread::spawn(move || loop {
                    std::thread::sleep(Duration::from_millis(800));
                    if DESKTOP.load(Ordering::Relaxed) && w3.is_minimized().unwrap_or(false) {
                        let _ = w3.unminimize();
                        let _ = w3.set_always_on_bottom(true);
                    }
                });
            }
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![ai_chat, ai_models, fetch_text, set_desktop_mode, list_monitors, list_apps, launch_app, quit, media_control, open_service, sys_status, set_volume, set_mute, set_radio, open_url, app_icons, privacy_status, running_windows])
        .run(tauri::generate_context!())
        .expect("erreur au lancement de Familiar Perso");
}
