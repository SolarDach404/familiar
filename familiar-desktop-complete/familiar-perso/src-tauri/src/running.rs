//! Fenêtres ouvertes (points sous les icônes du Dock + liste des fenêtres au survol).
//! Windows : `tasklist /v` (titre de fenêtre). Linux : `wmctrl -lp` si installé.
//! Lecture seule, commandes fixes, aucune entrée utilisateur exécutée.
use serde::Serialize;

#[derive(Serialize, Clone)]
pub struct Win {
    pub exe: String,
    pub title: String,
}

pub fn list() -> Vec<Win> {
    imp::list()
}

#[cfg(windows)]
mod imp {
    use super::Win;
    use std::os::windows::process::CommandExt;

    const IGNORE: [&str; 6] = [
        "explorer.exe",
        "textinputhost.exe",
        "searchhost.exe",
        "startmenuexperiencehost.exe",
        "shellexperiencehost.exe",
        "familiar-perso.exe",
    ];

    pub fn list() -> Vec<Win> {
        let Ok(o) = std::process::Command::new("tasklist")
            .args(["/v", "/fo", "csv", "/nh"])
            .creation_flags(0x0800_0000) // pas de fenêtre console
            .output()
        else {
            return Vec::new();
        };
        let text = String::from_utf8_lossy(&o.stdout).into_owned();
        let mut out = Vec::new();
        for line in text.lines() {
            let f: Vec<&str> = line.trim().trim_matches('"').split("\",\"").collect();
            if f.len() < 9 {
                continue;
            }
            let (exe, title) = (f[0], f[8].trim());
            if title.is_empty() || title == "N/A" || title == "N/D" || title.contains("IME") || title.starts_with("GDI+") {
                continue;
            }
            if IGNORE.contains(&exe.to_lowercase().as_str()) {
                continue;
            }
            out.push(Win { exe: exe.to_string(), title: title.to_string() });
        }
        out
    }
}

#[cfg(not(windows))]
mod imp {
    use super::Win;

    pub fn list() -> Vec<Win> {
        let Ok(o) = std::process::Command::new("wmctrl").arg("-lp").output() else {
            return Vec::new();
        };
        let text = String::from_utf8_lossy(&o.stdout).into_owned();
        let mut out = Vec::new();
        for line in text.lines() {
            let parts: Vec<&str> = line.split_whitespace().collect();
            if parts.len() < 5 {
                continue;
            }
            let title = parts[4..].join(" ");
            let exe = std::fs::read_to_string(format!("/proc/{}/comm", parts[2]))
                .unwrap_or_default()
                .trim()
                .to_string();
            if exe.is_empty() || exe.contains("familiar") {
                continue;
            }
            out.push(Win { exe, title });
        }
        out
    }
}
