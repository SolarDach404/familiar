//! Centre de contrôle : volume système, radios Wi-Fi / Bluetooth, nom du réseau.
//! Aucune élévation de droits ; commandes fixes, aucune entrée utilisateur exécutée.
use serde::Serialize;

#[derive(Serialize, Default)]
pub struct SysStatus {
    pub volume: f32,
    pub muted: bool,
    pub wifi: Option<bool>,
    pub bluetooth: Option<bool>,
    pub ssid: String,
}

#[cfg(windows)]
mod imp {
    use super::*;
    use std::os::windows::process::CommandExt;
    use windows::Devices::Radios::{Radio, RadioKind, RadioState};
    use windows::Win32::Foundation::BOOL;
    use windows::Win32::Media::Audio::{
        eConsole, eRender, Endpoints::IAudioEndpointVolume, IMMDeviceEnumerator, MMDeviceEnumerator,
    };
    use windows::Win32::System::Com::{CoCreateInstance, CoInitializeEx, CLSCTX_ALL, COINIT_MULTITHREADED};

    fn endpoint() -> windows::core::Result<IAudioEndpointVolume> {
        unsafe {
            let _ = CoInitializeEx(None, COINIT_MULTITHREADED);
            let e: IMMDeviceEnumerator = CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)?;
            let d = e.GetDefaultAudioEndpoint(eRender, eConsole)?;
            d.Activate::<IAudioEndpointVolume>(CLSCTX_ALL, None)
        }
    }

    fn volume() -> (f32, bool) {
        endpoint()
            .map(|v| unsafe {
                (
                    v.GetMasterVolumeLevelScalar().unwrap_or(0.0),
                    v.GetMute().map(|b| b.as_bool()).unwrap_or(false),
                )
            })
            .unwrap_or((0.0, false))
    }

    pub fn set_volume(level: f32) -> Result<(), String> {
        let v = endpoint().map_err(|e| e.to_string())?;
        unsafe { v.SetMasterVolumeLevelScalar(level.clamp(0.0, 1.0), std::ptr::null()) }.map_err(|e| e.to_string())
    }

    pub fn set_mute(muted: bool) -> Result<(), String> {
        let v = endpoint().map_err(|e| e.to_string())?;
        unsafe { v.SetMute(BOOL::from(muted), std::ptr::null()) }.map_err(|e| e.to_string())
    }

    fn radios() -> Vec<Radio> {
        let _ = Radio::RequestAccessAsync().and_then(|o| o.get());
        Radio::GetRadiosAsync()
            .and_then(|o| o.get())
            .map(|v| v.into_iter().collect())
            .unwrap_or_default()
    }

    fn find(kind: RadioKind) -> Option<Radio> {
        radios().into_iter().find(|r| r.Kind().map(|k| k == kind).unwrap_or(false))
    }

    pub fn set_radio(name: &str, on: bool) -> Result<(), String> {
        let kind = match name {
            "wifi" => RadioKind::WiFi,
            "bluetooth" => RadioKind::Bluetooth,
            _ => return Err("Radio inconnue".into()),
        };
        let r = find(kind).ok_or("Radio introuvable")?;
        r.SetStateAsync(if on { RadioState::On } else { RadioState::Off })
            .and_then(|o| o.get())
            .map(|_| ())
            .map_err(|e| e.to_string())
    }

    fn ssid() -> String {
        std::process::Command::new("netsh")
            .args(["wlan", "show", "interfaces"])
            .creation_flags(0x0800_0000) // pas de fenêtre console
            .output()
            .ok()
            .and_then(|o| {
                String::from_utf8_lossy(&o.stdout).lines().find_map(|l| {
                    let t = l.trim();
                    if t.starts_with("SSID") && !t.starts_with("BSSID") {
                        t.split_once(':').map(|x| x.1.trim().to_string())
                    } else {
                        None
                    }
                })
            })
            .unwrap_or_default()
    }

    pub fn status() -> SysStatus {
        let (volume, muted) = volume();
        let state = |k| find(k).and_then(|r| r.State().ok()).map(|s| s == RadioState::On);
        let wifi = state(RadioKind::WiFi);
        SysStatus {
            volume,
            muted,
            bluetooth: state(RadioKind::Bluetooth),
            ssid: if wifi == Some(true) { ssid() } else { String::new() },
            wifi,
        }
    }
}

#[cfg(not(windows))]
mod imp {
    //! Linux : PipeWire / PulseAudio (wpctl, pactl), NetworkManager (nmcli), BlueZ (bluetoothctl).
    //! Commandes fixes ; seules des valeurs numériques ou on/off venant de l'interface y sont insérées.
    use super::*;
    use std::process::Command;

    fn run(cmd: &str, args: &[&str]) -> Option<String> {
        let o = Command::new(cmd).args(args).env("LC_ALL", "C").output().ok()?;
        if o.status.success() {
            Some(String::from_utf8_lossy(&o.stdout).into_owned())
        } else {
            None
        }
    }

    fn volume() -> (f32, bool) {
        if let Some(s) = run("wpctl", &["get-volume", "@DEFAULT_AUDIO_SINK@"]) {
            // « Volume: 0.45 » ou « Volume: 0.45 [MUTED] »
            let v = s.split_whitespace().nth(1).and_then(|x| x.parse::<f32>().ok()).unwrap_or(0.0);
            return (v.clamp(0.0, 1.0), s.contains("[MUTED]"));
        }
        let v = run("pactl", &["get-sink-volume", "@DEFAULT_SINK@"])
            .and_then(|s| {
                s.split('/')
                    .find_map(|p| p.trim().strip_suffix('%').and_then(|n| n.trim().parse::<f32>().ok()))
            })
            .map(|p| p / 100.0)
            .unwrap_or(0.0);
        let m = run("pactl", &["get-sink-mute", "@DEFAULT_SINK@"])
            .map(|s| s.to_lowercase().contains("yes"))
            .unwrap_or(false);
        (v.clamp(0.0, 1.0), m)
    }

    pub fn set_volume(level: f32) -> Result<(), String> {
        let l = level.clamp(0.0, 1.0);
        if run("wpctl", &["set-volume", "@DEFAULT_AUDIO_SINK@", &format!("{l:.2}")]).is_some() {
            return Ok(());
        }
        run("pactl", &["set-sink-volume", "@DEFAULT_SINK@", &format!("{}%", (l * 100.0).round() as u32)])
            .map(|_| ())
            .ok_or_else(|| "Ni wpctl ni pactl n'est disponible".to_string())
    }

    pub fn set_mute(muted: bool) -> Result<(), String> {
        let v = if muted { "1" } else { "0" };
        if run("wpctl", &["set-mute", "@DEFAULT_AUDIO_SINK@", v]).is_some() {
            return Ok(());
        }
        run("pactl", &["set-sink-mute", "@DEFAULT_SINK@", v])
            .map(|_| ())
            .ok_or_else(|| "Ni wpctl ni pactl n'est disponible".to_string())
    }

    fn wifi_state() -> Option<bool> {
        run("nmcli", &["radio", "wifi"]).map(|s| s.trim() == "enabled")
    }

    fn bt_state() -> Option<bool> {
        let s = run("bluetoothctl", &["show"])?;
        s.lines().find_map(|l| l.trim().strip_prefix("Powered:").map(|v| v.trim() == "yes"))
    }

    pub fn set_radio(name: &str, on: bool) -> Result<(), String> {
        let (word, flag) = if on { ("on", "unblock") } else { ("off", "block") };
        match name {
            "wifi" => run("nmcli", &["radio", "wifi", word]).map(|_| ()).ok_or_else(|| "nmcli indisponible".to_string()),
            "bluetooth" => {
                if on {
                    let _ = run("rfkill", &[flag, "bluetooth"]);
                }
                run("bluetoothctl", &["power", word]).map(|_| ()).ok_or_else(|| "bluetoothctl indisponible".to_string())
            }
            _ => Err("Radio inconnue".into()),
        }
    }

    fn ssid() -> String {
        run("nmcli", &["-t", "-f", "ACTIVE,SSID", "dev", "wifi"])
            .and_then(|s| {
                s.lines()
                    .find_map(|l| l.strip_prefix("yes:").map(|n| n.replace("\\:", ":")))
            })
            .unwrap_or_default()
    }

    pub fn status() -> SysStatus {
        let (volume, muted) = volume();
        let wifi = wifi_state();
        SysStatus {
            volume,
            muted,
            bluetooth: bt_state(),
            ssid: if wifi == Some(true) { ssid() } else { String::new() },
            wifi,
        }
    }
}

pub use imp::{set_mute, set_radio, set_volume, status};
