//! Icônes des raccourcis du menu Démarrer, lues via un petit script PowerShell fixe.
//! Les chemins arrivent par l'entrée standard (jamais dans la ligne de commande).

#[cfg(windows)]
pub fn extract(paths: &[String]) -> Vec<String> {
    use base64::{engine::general_purpose::STANDARD, Engine};
    use std::{
        io::Write,
        os::windows::process::CommandExt,
        process::{Command, Stdio},
    };

    const PS: &str = r#"
Add-Type -AssemblyName System.Drawing
$sr = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), [System.Text.Encoding]::UTF8)
$paths = @($sr.ReadToEnd() | ConvertFrom-Json)
$res = @()
foreach ($p in $paths) {
  $b = ''
  try {
    $ico = [System.Drawing.Icon]::ExtractAssociatedIcon($p)
    $bmp = $ico.ToBitmap()
    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $b = [Convert]::ToBase64String($ms.ToArray())
    $ms.Dispose(); $bmp.Dispose(); $ico.Dispose()
  } catch { }
  $res += $b
}
ConvertTo-Json -InputObject @($res) -Compress
"#;

    let empty = vec![String::new(); paths.len()];
    let Ok(input) = serde_json::to_string(paths) else { return empty };
    let utf16: Vec<u8> = PS.encode_utf16().flat_map(|u| u.to_le_bytes()).collect();
    let enc = STANDARD.encode(utf16);
    let spawned = Command::new("powershell.exe")
        .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-EncodedCommand", enc.as_str()])
        .creation_flags(0x0800_0000) // pas de fenêtre console
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn();
    let Ok(mut child) = spawned else { return empty };
    if let Some(mut si) = child.stdin.take() {
        let _ = si.write_all(input.as_bytes());
    }
    let Ok(out) = child.wait_with_output() else { return empty };
    let s = String::from_utf8_lossy(&out.stdout);
    let t = s.trim();
    serde_json::from_str::<Vec<String>>(t)
        .or_else(|_| serde_json::from_str::<String>(t).map(|x| vec![x]))
        .unwrap_or(empty)
}

/// Linux : on lit le champ Icon= du fichier .desktop, puis on cherche l'image dans les thèmes
/// d'icônes installés. Le résultat est une adresse « data: » complète (PNG ou SVG).
#[cfg(not(windows))]
pub fn extract(paths: &[String]) -> Vec<String> {
    let themes = linux::theme_dirs();
    paths
        .iter()
        .map(|p| {
            crate::apps::desktop_icon(p)
                .and_then(|name| linux::find(&name, &themes))
                .unwrap_or_default()
        })
        .collect()
}

#[cfg(not(windows))]
mod linux {
    use base64::{engine::general_purpose::STANDARD, Engine};
    use std::{
        fs,
        path::{Path, PathBuf},
    };

    const SIZES: [&str; 6] = ["256x256", "128x128", "96x96", "64x64", "48x48", "512x512"];
    const MAX_BYTES: u64 = 1_500_000;

    fn bases() -> Vec<PathBuf> {
        let mut v: Vec<PathBuf> = vec![];
        let home = std::env::var("HOME").ok().filter(|s| !s.is_empty()).map(PathBuf::from);
        if let Some(h) = &home {
            v.push(h.join(".local/share/icons"));
            v.push(h.join(".icons"));
            v.push(h.join(".local/share/flatpak/exports/share/icons"));
        }
        let data_dirs = std::env::var("XDG_DATA_DIRS")
            .ok()
            .filter(|s| !s.is_empty())
            .unwrap_or_else(|| "/usr/local/share:/usr/share".to_string());
        for d in data_dirs.split(':').filter(|s| !s.is_empty()) {
            v.push(PathBuf::from(d).join("icons"));
        }
        v.push(PathBuf::from("/var/lib/flatpak/exports/share/icons"));
        v.push(PathBuf::from("/var/lib/snapd/desktop/icons"));
        v
    }

    /// Dossiers de thèmes, « hicolor » en premier (c'est lui qui contient le plus d'icônes d'applications).
    pub fn theme_dirs() -> Vec<PathBuf> {
        let mut first = vec![];
        let mut others = vec![];
        for b in bases() {
            let Ok(rd) = fs::read_dir(&b) else { continue };
            for e in rd.flatten() {
                let p = e.path();
                if !p.is_dir() {
                    continue;
                }
                if p.file_name().and_then(|n| n.to_str()) == Some("hicolor") {
                    first.push(p);
                } else {
                    others.push(p);
                }
            }
        }
        first.extend(others);
        first
    }

    fn load(p: &Path, mime: &str) -> Option<String> {
        let meta = fs::metadata(p).ok()?;
        if !meta.is_file() || meta.len() == 0 || meta.len() > MAX_BYTES {
            return None;
        }
        let bytes = fs::read(p).ok()?;
        Some(format!("data:{mime};base64,{}", STANDARD.encode(bytes)))
    }

    fn load_any(p: &Path) -> Option<String> {
        match p.extension().and_then(|e| e.to_str()).map(|e| e.to_ascii_lowercase()).as_deref() {
            Some("png") => load(p, "image/png"),
            Some("svg") => load(p, "image/svg+xml"),
            _ => None,
        }
    }

    pub fn find(name: &str, themes: &[PathBuf]) -> Option<String> {
        if name.is_empty() || name.len() > 256 {
            return None;
        }
        // Chemin absolu donné directement dans le .desktop.
        if name.starts_with('/') {
            return load_any(Path::new(name));
        }
        // Un nom d'icône ne doit jamais sortir des dossiers de thèmes.
        if name.contains('/') || name.contains("..") {
            return None;
        }
        let png = format!("{name}.png");
        let svg = format!("{name}.svg");
        // 1. PNG, du plus grand au plus petit, thème par thème (hicolor d'abord).
        for t in themes {
            for s in SIZES {
                if let Some(u) = load(&t.join(s).join("apps").join(&png), "image/png") {
                    return Some(u);
                }
            }
        }
        // 2. Dossier « pixmaps ».
        for base in ["/usr/share/pixmaps", "/usr/local/share/pixmaps"] {
            let b = Path::new(base);
            if let Some(u) = load(&b.join(&png), "image/png") {
                return Some(u);
            }
            if let Some(u) = load(&b.join(&svg), "image/svg+xml") {
                return Some(u);
            }
        }
        // 3. SVG vectoriel.
        for t in themes {
            if let Some(u) = load(&t.join("scalable").join("apps").join(&svg), "image/svg+xml") {
                return Some(u);
            }
        }
        None
    }
}
