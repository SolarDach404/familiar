//! Applications installées, lancement, liens et réglages système.
//! Windows : raccourcis du menu Démarrer + explorer.exe.
//! Linux   : fichiers .desktop (XDG) + gio / xdg-open. Aucun shell n'est utilisé.
use serde::Serialize;

#[derive(Serialize, Clone)]
pub struct AppEntry {
    pub name: String,
    pub path: String,
}

#[cfg(windows)]
mod imp {
    use super::*;
    use std::{
        fs,
        path::{Path, PathBuf},
        process::Command,
    };

    fn scan(dir: &Path, out: &mut Vec<AppEntry>, depth: u8) {
        if depth > 4 {
            return;
        }
        let Ok(rd) = fs::read_dir(dir) else { return };
        for e in rd.flatten() {
            let p = e.path();
            if p.is_dir() {
                scan(&p, out, depth + 1);
            } else if p
                .extension()
                .and_then(|x| x.to_str())
                .map(|x| x.eq_ignore_ascii_case("lnk"))
                .unwrap_or(false)
            {
                if let (Some(n), Some(s)) = (p.file_stem().and_then(|n| n.to_str()), p.to_str()) {
                    out.push(AppEntry { name: n.to_string(), path: s.to_string() });
                }
            }
        }
    }

    pub fn list() -> Vec<AppEntry> {
        let mut roots: Vec<PathBuf> = vec![];
        for var in ["ProgramData", "APPDATA"] {
            if let Ok(p) = std::env::var(var) {
                roots.push(PathBuf::from(p).join(r"Microsoft\Windows\Start Menu\Programs"));
            }
        }
        let mut apps = vec![];
        for r in roots {
            scan(&r, &mut apps, 0);
        }
        apps
    }

    pub fn launch(path: &str) -> Result<(), String> {
        Command::new("explorer.exe")
            .arg(path)
            .spawn()
            .map(|_| ())
            .map_err(|e| e.to_string())
    }

    pub fn open_url(url: &str) -> Result<(), String> {
        Command::new("explorer.exe").arg(url).spawn().map(|_| ()).map_err(|e| e.to_string())
    }

    pub fn open_service(name: &str) -> Result<(), String> {
        let url = match name {
            "spotify" => "spotify:",
            "ytmusic" => "https://music.youtube.com",
            "settings-wifi" => "ms-settings:network-wifi",
            "settings-bluetooth" => "ms-settings:bluetooth",
            "settings-sound" => "ms-settings:sound",
            "settings-display" => "ms-settings:display",
            _ => return Err("Service inconnu".into()),
        };
        open_url(url)
    }
}

#[cfg(not(windows))]
mod imp {
    use super::*;
    use std::{
        fs,
        path::{Path, PathBuf},
        process::{Command, Stdio},
    };

    /// Dossiers où chercher les fichiers .desktop.
    fn app_dirs() -> Vec<PathBuf> {
        let mut v: Vec<PathBuf> = vec![];
        let home = std::env::var("HOME").ok().filter(|s| !s.is_empty()).map(PathBuf::from);
        let data_home = std::env::var("XDG_DATA_HOME")
            .ok()
            .filter(|s| !s.is_empty())
            .map(PathBuf::from)
            .or_else(|| home.as_ref().map(|h| h.join(".local/share")));
        if let Some(d) = data_home {
            v.push(d.join("applications"));
        }
        let data_dirs = std::env::var("XDG_DATA_DIRS")
            .ok()
            .filter(|s| !s.is_empty())
            .unwrap_or_else(|| "/usr/local/share:/usr/share".to_string());
        for d in data_dirs.split(':').filter(|s| !s.is_empty()) {
            v.push(PathBuf::from(d).join("applications"));
        }
        v.push(PathBuf::from("/var/lib/flatpak/exports/share/applications"));
        v.push(PathBuf::from("/var/lib/snapd/desktop/applications"));
        if let Some(h) = &home {
            v.push(h.join(".local/share/flatpak/exports/share/applications"));
        }
        let mut seen = std::collections::HashSet::new();
        v.retain(|p| seen.insert(p.clone()));
        v
    }

    struct Desktop {
        name: String,
        icon: String,
    }

    /// Lit un fichier .desktop. None si ce n'est pas une application à afficher.
    fn parse(path: &Path) -> Option<Desktop> {
        let txt = fs::read_to_string(path).ok()?;
        let lang = std::env::var("LANG").unwrap_or_default();
        let lang: String = lang.chars().take_while(|c| c.is_ascii_alphabetic()).collect();
        let loc_key = format!("Name[{lang}]");
        let (mut inside, mut name, mut loc_name, mut icon) = (false, String::new(), String::new(), String::new());
        let (mut is_app, mut hidden) = (false, false);
        for line in txt.lines() {
            let l = line.trim();
            if l.starts_with('[') {
                inside = l == "[Desktop Entry]";
                continue;
            }
            if !inside || l.starts_with('#') {
                continue;
            }
            let Some((k, v)) = l.split_once('=') else { continue };
            let (k, v) = (k.trim(), v.trim());
            match k {
                "Name" => name = v.to_string(),
                "Icon" => icon = v.to_string(),
                "Type" => is_app = v == "Application",
                "NoDisplay" | "Hidden" => {
                    if v.eq_ignore_ascii_case("true") {
                        hidden = true;
                    }
                }
                _ => {
                    if !lang.is_empty() && k == loc_key {
                        loc_name = v.to_string();
                    }
                }
            }
        }
        if !is_app || hidden {
            return None;
        }
        let name = if loc_name.is_empty() { name } else { loc_name };
        if name.is_empty() {
            return None;
        }
        Some(Desktop { name, icon })
    }

    /// Nom d'icône (ou chemin) déclaré par un fichier .desktop.
    pub fn desktop_icon(path: &str) -> Option<String> {
        let d = parse(Path::new(path))?;
        if d.icon.is_empty() {
            None
        } else {
            Some(d.icon)
        }
    }

    fn scan(dir: &Path, out: &mut Vec<AppEntry>, depth: u8) {
        if depth > 3 {
            return;
        }
        let Ok(rd) = fs::read_dir(dir) else { return };
        for e in rd.flatten() {
            let p = e.path();
            if p.is_dir() {
                scan(&p, out, depth + 1);
            } else if p.extension().and_then(|x| x.to_str()) == Some("desktop") {
                if let (Some(d), Some(s)) = (parse(&p), p.to_str()) {
                    out.push(AppEntry { name: d.name, path: s.to_string() });
                }
            }
        }
    }

    pub fn list() -> Vec<AppEntry> {
        let mut apps = vec![];
        for d in app_dirs() {
            scan(&d, &mut apps, 0);
        }
        apps
    }

    /// Lance un programme sans attendre, en évitant les processus zombies. Aucun shell.
    fn spawn(cmd: &str, args: &[&str]) -> Result<(), String> {
        let mut child = Command::new(cmd)
            .args(args)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn()
            .map_err(|e| format!("{cmd} : {e}"))?;
        std::thread::spawn(move || {
            let _ = child.wait();
        });
        Ok(())
    }

    /// Essaie chaque commande dans l'ordre ; s'arrête à la première qui démarre.
    fn first_ok(cmds: &[Vec<&str>]) -> Result<(), String> {
        for c in cmds {
            if let Some((cmd, args)) = c.split_first() {
                if spawn(cmd, args).is_ok() {
                    return Ok(());
                }
            }
        }
        Err("Aucun programme adapté n'a été trouvé sur ce système".into())
    }

    pub fn launch(path: &str) -> Result<(), String> {
        let stem = Path::new(path).file_stem().and_then(|s| s.to_str()).unwrap_or("");
        let mut cmds: Vec<Vec<&str>> = vec![vec!["gio", "launch", path]];
        if !stem.is_empty() {
            cmds.push(vec!["gtk-launch", stem]);
        }
        first_ok(&cmds)
    }

    pub fn open_url(url: &str) -> Result<(), String> {
        first_ok(&[vec!["xdg-open", url], vec!["gio", "open", url]])
    }

    pub fn open_service(name: &str) -> Result<(), String> {
        let desktop = std::env::var("XDG_CURRENT_DESKTOP").unwrap_or_default().to_lowercase();
        let kde = desktop.contains("kde");
        // (gnome, kde, autre) : un réglage = plusieurs outils possibles selon le bureau.
        let pick = |gnome: [&'static str; 2], kcm: &'static str, other: &'static str, cinnamon: &'static str| {
            let mut v: Vec<Vec<&str>> = vec![];
            let g = vec![gnome[0], gnome[1]];
            let k6 = vec!["kcmshell6", kcm];
            let k5 = vec!["kcmshell5", kcm];
            let c = vec!["cinnamon-settings", cinnamon];
            if kde {
                v.extend([k6, k5, g, c]);
            } else {
                v.extend([g, c, k6, k5]);
            }
            v.push(vec![other]);
            v
        };
        match name {
            "spotify" => first_ok(&[vec!["spotify"], vec!["xdg-open", "https://open.spotify.com"]]),
            "ytmusic" => open_url("https://music.youtube.com"),
            "settings-wifi" => first_ok(&pick(["gnome-control-center", "wifi"], "kcm_networkmanagement", "nm-connection-editor", "network")),
            "settings-bluetooth" => first_ok(&pick(["gnome-control-center", "bluetooth"], "kcm_bluetooth", "blueman-manager", "bluetooth")),
            "settings-sound" => first_ok(&pick(["gnome-control-center", "sound"], "kcm_pulseaudio", "pavucontrol", "sound")),
            "settings-display" => first_ok(&pick(["gnome-control-center", "display"], "kcm_kscreen", "arandr", "display")),
            _ => Err("Service inconnu".into()),
        }
    }
}

pub use imp::{launch, list, open_service, open_url};

#[cfg(not(windows))]
pub use imp::desktop_icon;
