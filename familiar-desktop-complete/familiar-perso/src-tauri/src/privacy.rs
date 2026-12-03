//! Pastilles micro / caméra réelles + disposition du clavier.
//! Windows : lecture du registre (CapabilityAccessManager, tenu à jour par Windows lui-même).
//! Linux : pactl (flux d'enregistrement) et /proc (périphériques /dev/video* ouverts).
//! Lecture seule, commandes fixes, aucune entrée utilisateur exécutée.
use serde::Serialize;

#[derive(Serialize, Default)]
pub struct Privacy {
    /// Nom de l'application qui utilise le micro en ce moment (None = personne).
    pub mic: Option<String>,
    /// Nom de l'application qui utilise la caméra en ce moment (None = personne).
    pub cam: Option<String>,
    /// Disposition du clavier, ex. « FR » (vide si inconnue).
    pub layout: String,
}

pub fn status() -> Privacy {
    imp::status()
}

#[cfg(windows)]
mod imp {
    use super::Privacy;
    use std::os::windows::process::CommandExt;

    fn reg(args: &[&str]) -> String {
        std::process::Command::new("reg")
            .args(args)
            .creation_flags(0x0800_0000) // pas de fenêtre console
            .output()
            .map(|o| String::from_utf8_lossy(&o.stdout).into_owned())
            .unwrap_or_default()
    }

    fn nice(key: &str) -> String {
        let last = key.rsplit('\\').next().unwrap_or(key).replace('#', "\\");
        let name = last.rsplit('\\').next().unwrap_or(&last);
        let name = name.split('_').next().unwrap_or(name);
        name.trim_end_matches(".exe").to_string()
    }

    /// Application qui utilise le périphérique : fin d'utilisation == 0 et début != 0.
    fn in_use(device: &str) -> Option<String> {
        let path = format!(
            "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\CapabilityAccessManager\\ConsentStore\\{device}"
        );
        let text = reg(&["query", &path, "/s"]);
        let (mut key, mut start0) = (String::new(), true);
        for line in text.lines() {
            let t = line.trim();
            if t.starts_with("HKEY_") {
                key = t.to_string();
                start0 = true;
            } else if t.starts_with("LastUsedTimeStart") {
                start0 = t.ends_with("0x0");
            } else if t.starts_with("LastUsedTimeStop") && t.ends_with("0x0") && !start0 {
                let n = nice(&key);
                if !n.to_lowercase().contains("familiar") {
                    return Some(n);
                }
            }
        }
        None
    }

    fn layout() -> String {
        let out = reg(&["query", "HKCU\\Keyboard Layout\\Preload", "/v", "1"]);
        let hex = out
            .lines()
            .find(|l| l.trim().starts_with('1'))
            .and_then(|l| l.split_whitespace().last().map(str::to_string))
            .unwrap_or_default();
        let id = u32::from_str_radix(hex.trim(), 16).unwrap_or(0) & 0xFF;
        let code = match id {
            0x09 => "ENG",
            0x0c => "FR",
            0x07 => "DE",
            0x0a => "ES",
            0x10 => "IT",
            0x16 => "PT",
            0x13 => "NL",
            0x15 => "PL",
            0x19 => "RU",
            0x11 => "JA",
            _ => "",
        };
        code.to_string()
    }

    pub fn status() -> Privacy {
        Privacy { mic: in_use("microphone"), cam: in_use("webcam"), layout: layout() }
    }
}

#[cfg(not(windows))]
mod imp {
    use super::Privacy;

    fn mic() -> Option<String> {
        let out = std::process::Command::new("pactl").args(["list", "source-outputs"]).output().ok()?;
        let text = String::from_utf8_lossy(&out.stdout).into_owned();
        for block in text.split("Source Output #").skip(1) {
            let get = |k: &str| {
                block.lines().find_map(|l| {
                    let t = l.trim();
                    t.strip_prefix(k).map(|v| v.trim().trim_matches('"').to_string())
                })
            };
            let bin = get("application.process.binary = ").unwrap_or_default();
            if bin.contains("parec") || bin.contains("familiar") {
                continue; // notre propre analyseur de spectre
            }
            return Some(get("application.name = ").filter(|s| !s.is_empty()).unwrap_or(bin));
        }
        None
    }

    fn cam() -> Option<String> {
        for e in std::fs::read_dir("/proc").ok()?.flatten() {
            let pid = e.file_name().to_string_lossy().into_owned();
            if !pid.chars().all(|c| c.is_ascii_digit()) {
                continue;
            }
            let Ok(fds) = std::fs::read_dir(format!("/proc/{pid}/fd")) else { continue };
            for fd in fds.flatten() {
                if let Ok(t) = std::fs::read_link(fd.path()) {
                    if t.to_string_lossy().starts_with("/dev/video") {
                        let name = std::fs::read_to_string(format!("/proc/{pid}/comm")).unwrap_or_default();
                        return Some(name.trim().to_string());
                    }
                }
            }
        }
        None
    }

    fn layout() -> String {
        std::process::Command::new("setxkbmap")
            .arg("-query")
            .output()
            .ok()
            .and_then(|o| {
                String::from_utf8_lossy(&o.stdout).lines().find_map(|l| {
                    l.strip_prefix("layout:").map(|v| v.trim().split(',').next().unwrap_or("").to_uppercase())
                })
            })
            .unwrap_or_default()
    }

    pub fn status() -> Privacy {
        Privacy { mic: mic(), cam: cam(), layout: layout() }
    }
}
