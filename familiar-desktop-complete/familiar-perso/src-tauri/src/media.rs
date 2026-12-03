//! Musique : lit la session multimédia du système — Spotify, YouTube Music dans un navigateur, etc. —
//! et analyse la sortie audio du PC en local. Rien n'est enregistré, le micro n'est jamais utilisé,
//! aucun compte requis.
//!   Windows : session multimédia (SMTC) + boucle WASAPI (cpal).
//!   Linux   : MPRIS via `playerctl` + « moniteur » de la sortie via `parec` (PipeWire / PulseAudio).
use serde::Serialize;
use std::time::Duration;
use tauri::{AppHandle, Emitter};

const BANDS: usize = 32;

#[derive(Serialize, Clone, Default)]
pub struct MediaInfo {
    pub active: bool,
    pub title: String,
    pub artist: String,
    pub app: String,
    pub playing: bool,
    pub position: f64,
    pub duration: f64,
    /// Envoyée seulement quand le morceau change ("" = pas de pochette).
    pub cover: Option<String>,
}

#[cfg(windows)]
mod imp {
    use super::*;
    use base64::{engine::general_purpose::STANDARD, Engine};
    use windows::core::Interface;
    use windows::Media::Control::{
        GlobalSystemMediaTransportControlsSession as Session,
        GlobalSystemMediaTransportControlsSessionManager as Manager,
        GlobalSystemMediaTransportControlsSessionMediaProperties as Props,
        GlobalSystemMediaTransportControlsSessionPlaybackStatus as Status,
    };
    use windows::Storage::Streams::{DataReader, IInputStream, IRandomAccessStream};

    fn session() -> windows::core::Result<Session> {
        Manager::RequestAsync()?.get()?.GetCurrentSession()
    }

    fn cover(props: &Props) -> Option<String> {
        let stream = props.Thumbnail().ok()?.OpenReadAsync().ok()?.get().ok()?;
        let ras: IRandomAccessStream = stream.cast().ok()?;
        let size = ras.Size().ok()? as u32;
        if size == 0 || size > 4_000_000 {
            return None;
        }
        let input: IInputStream = ras.cast().ok()?;
        let reader = DataReader::CreateDataReader(&input).ok()?;
        reader.LoadAsync(size).ok()?.get().ok()?;
        let mut buf = vec![0u8; size as usize];
        reader.ReadBytes(&mut buf).ok()?;
        Some(format!("data:image/png;base64,{}", STANDARD.encode(buf)))
    }

    pub fn read(key: &mut String) -> MediaInfo {
        let Ok(s) = session() else {
            key.clear();
            return MediaInfo::default();
        };
        let Ok(props) = s.TryGetMediaPropertiesAsync().and_then(|o| o.get()) else {
            return MediaInfo::default();
        };
        let title = props.Title().map(|t| t.to_string()).unwrap_or_default();
        let artist = props.Artist().map(|t| t.to_string()).unwrap_or_default();
        let app = s.SourceAppUserModelId().map(|t| t.to_string()).unwrap_or_default();
        let k = format!("{app}|{title}|{artist}");
        let mut cover_out = None;
        if *key != k {
            cover_out = Some(cover(&props).unwrap_or_default());
            *key = k;
        }
        let playing = s
            .GetPlaybackInfo()
            .and_then(|i| i.PlaybackStatus())
            .map(|st| st == Status::Playing)
            .unwrap_or(false);
        let (position, duration) = s
            .GetTimelineProperties()
            .map(|t| {
                let p = t.Position().map(|d| d.Duration).unwrap_or(0) as f64 / 1e7;
                let e = t.EndTime().map(|d| d.Duration).unwrap_or(0) as f64 / 1e7;
                (p, e)
            })
            .unwrap_or((0.0, 0.0));
        MediaInfo { active: true, title, artist, app, playing, position, duration, cover: cover_out }
    }

    pub fn control(action: &str) -> Result<(), String> {
        let s = session().map_err(|e| e.to_string())?;
        let op = match action {
            "toggle" => s.TryTogglePlayPauseAsync(),
            "next" => s.TrySkipNextAsync(),
            "prev" => s.TrySkipPreviousAsync(),
            _ => return Err("Action inconnue".into()),
        }
        .map_err(|e| e.to_string())?;
        op.get().map(|_| ()).map_err(|e| e.to_string())
    }
}

#[cfg(not(windows))]
mod imp {
    use super::*;
    use base64::{engine::general_purpose::STANDARD, Engine};
    use std::{process::Command, sync::Mutex};

    // Instance du lecteur choisi à la dernière lecture (pour lui envoyer les commandes).
    static PLAYER: Mutex<String> = Mutex::new(String::new());

    fn mime(b: &[u8]) -> Option<&'static str> {
        if b.starts_with(&[0x89, b'P', b'N', b'G']) {
            Some("image/png")
        } else if b.starts_with(&[0xFF, 0xD8]) {
            Some("image/jpeg")
        } else if b.len() > 12 && &b[0..4] == b"RIFF" && &b[8..12] == b"WEBP" {
            Some("image/webp")
        } else {
            None
        }
    }

    fn unescape(s: &str) -> String {
        let b = s.as_bytes();
        let mut out: Vec<u8> = Vec::with_capacity(b.len());
        let mut i = 0;
        while i < b.len() {
            if b[i] == b'%' && i + 2 < b.len() {
                let hex = std::str::from_utf8(&b[i + 1..i + 3]).ok().and_then(|h| u8::from_str_radix(h, 16).ok());
                if let Some(v) = hex {
                    out.push(v);
                    i += 3;
                    continue;
                }
            }
            out.push(b[i]);
            i += 1;
        }
        String::from_utf8_lossy(&out).into_owned()
    }

    /// Pochette : fichier local (file://) ou image https (Spotify, YouTube Music…).
    fn cover(url: &str) -> Option<String> {
        let bytes: Vec<u8> = if let Some(p) = url.strip_prefix("file://") {
            let path = unescape(p);
            let meta = std::fs::metadata(&path).ok()?;
            if meta.len() == 0 || meta.len() > 4_000_000 {
                return None;
            }
            std::fs::read(&path).ok()?
        } else if url.starts_with("https://") && url.len() < 2048 {
            let url = url.to_string();
            tauri::async_runtime::block_on(async move {
                let client = reqwest::Client::builder().timeout(Duration::from_secs(5)).build().ok()?;
                let resp = client.get(url).send().await.ok()?;
                let body = resp.bytes().await.ok()?;
                Some(body.to_vec())
            })?
        } else {
            return None;
        };
        if bytes.is_empty() || bytes.len() > 4_000_000 {
            return None;
        }
        let m = mime(&bytes)?;
        Some(format!("data:{m};base64,{}", STANDARD.encode(bytes)))
    }

    pub fn read(key: &mut String) -> MediaInfo {
        let fmt = "{{status}}\u{1f}{{playerName}}\u{1f}{{title}}\u{1f}{{artist}}\u{1f}{{position}}\u{1f}{{mpris:length}}\u{1f}{{mpris:artUrl}}\u{1f}{{playerInstance}}";
        let out = Command::new("playerctl").args(["-a", "metadata", "--format", fmt]).output();
        let Ok(out) = out else {
            key.clear();
            return MediaInfo::default();
        };
        if !out.status.success() {
            key.clear();
            return MediaInfo::default();
        }
        let text = String::from_utf8_lossy(&out.stdout).into_owned();
        let rows: Vec<Vec<&str>> = text
            .lines()
            .map(|l| l.split('\u{1f}').collect::<Vec<&str>>())
            .filter(|f| f.len() >= 8)
            .collect();
        let Some(row) = rows
            .iter()
            .find(|f| f[0] == "Playing")
            .or_else(|| rows.iter().find(|f| f[0] == "Paused"))
            .or_else(|| rows.first())
        else {
            key.clear();
            return MediaInfo::default();
        };
        if let Ok(mut p) = PLAYER.lock() {
            *p = row[7].to_string();
        }
        let (app, title, artist) = (row[1].to_string(), row[2].to_string(), row[3].to_string());
        let k = format!("{app}|{title}|{artist}");
        let mut cover_out = None;
        if *key != k {
            cover_out = Some(cover(row[6]).unwrap_or_default());
            *key = k;
        }
        let micros = |s: &str| s.trim().parse::<f64>().unwrap_or(0.0) / 1e6;
        MediaInfo {
            active: true,
            title,
            artist,
            app,
            playing: row[0] == "Playing",
            position: micros(row[4]),
            duration: micros(row[5]),
            cover: cover_out,
        }
    }

    pub fn control(action: &str) -> Result<(), String> {
        let cmd = match action {
            "toggle" => "play-pause",
            "next" => "next",
            "prev" => "previous",
            _ => return Err("Action inconnue".into()),
        };
        let player = PLAYER.lock().map(|p| p.clone()).unwrap_or_default();
        let mut c = Command::new("playerctl");
        if !player.is_empty() {
            c.arg(format!("--player={player}"));
        }
        let st = c.arg(cmd).status().map_err(|_| "playerctl n'est pas installé".to_string())?;
        if st.success() {
            Ok(())
        } else {
            Err("Aucun lecteur multimédia actif".into())
        }
    }
}

pub use imp::control;

pub fn start_media(app: AppHandle) {
    std::thread::spawn(move || {
        let mut key = String::new();
        loop {
            let _ = app.emit("media", imp::read(&mut key));
            std::thread::sleep(Duration::from_millis(1000));
        }
    });
}

#[cfg(windows)]
pub fn start_spectrum(app: AppHandle) {
    std::thread::spawn(move || {
        use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
        use rustfft::{num_complex::Complex, FftPlanner};

        let host = cpal::default_host();
        let Some(dev) = host.default_output_device() else { return };
        let Ok(supported) = dev.default_output_config() else { return };
        if supported.sample_format() != cpal::SampleFormat::F32 {
            return;
        }
        let cfg = supported.config();
        let ch = cfg.channels as usize;
        let bin_hz = cfg.sample_rate.0 as f32 / 1024.0;
        let fft = FftPlanner::<f32>::new().plan_fft_forward(1024);
        let mut buf: Vec<f32> = Vec::with_capacity(4096);
        let mut smooth = [0f32; BANDS];
        let mut turn = 0u32;

        // Construire un flux d'entrée sur un périphérique de sortie = capture « loopback » WASAPI.
        let stream = dev.build_input_stream(
            &cfg,
            move |data: &[f32], _| {
                for frame in data.chunks(ch) {
                    buf.push(frame.iter().sum::<f32>() / ch as f32);
                }
                if buf.len() < 1024 {
                    return;
                }
                let start = buf.len() - 1024;
                let mut c: Vec<Complex<f32>> = buf[start..]
                    .iter()
                    .enumerate()
                    .map(|(i, v)| {
                        let w = 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / 1024.0).cos();
                        Complex::new(v * w, 0.0)
                    })
                    .collect();
                buf.clear();
                turn += 1;
                if turn % 2 == 1 {
                    return; // ~25 images/s
                }
                fft.process(&mut c);
                let mut out = Vec::with_capacity(BANDS);
                for b in 0..BANDS {
                    let lo = 60.0 * 200f32.powf(b as f32 / BANDS as f32);
                    let hi = 60.0 * 200f32.powf((b + 1) as f32 / BANDS as f32);
                    let i0 = ((lo / bin_hz) as usize).clamp(1, 511);
                    let i1 = ((hi / bin_hz) as usize).clamp(i0 + 1, 512);
                    let mag = c[i0..i1].iter().map(|z| z.norm()).sum::<f32>() / (i1 - i0) as f32 / 256.0;
                    let level = ((20.0 * (mag + 1e-6).log10() + 60.0) / 60.0).clamp(0.0, 1.0);
                    smooth[b] = level.max(smooth[b] * 0.82);
                    out.push((smooth[b] * 255.0) as u8);
                }
                let _ = app.emit("spectrum", out);
            },
            |_| {},
            None,
        );
        let Ok(stream) = stream else { return };
        if stream.play().is_err() {
            return;
        }
        loop {
            std::thread::sleep(Duration::from_secs(3600)); // garde le flux en vie
        }
    });
}

/// Linux : `parec` lit le « moniteur » de la sortie par défaut (ce que vous entendez), en flottants 32 bits mono.
/// Fonctionne avec PipeWire (pipewire-pulse) comme avec PulseAudio. Si `parec` est absent, les ondes restent simulées.
#[cfg(not(windows))]
pub fn start_spectrum(app: AppHandle) {
    use rustfft::{num_complex::Complex, FftPlanner};
    use std::{
        io::Read,
        process::{Command, Stdio},
        sync::mpsc::{self, RecvTimeoutError},
        time::Instant,
    };

    const N: usize = 1024;
    const RATE: f32 = 44100.0;

    fn default_sink() -> String {
        Command::new("pactl")
            .arg("get-default-sink")
            .output()
            .ok()
            .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
            .unwrap_or_default()
    }

    std::thread::spawn(move || {
        let fft = FftPlanner::<f32>::new().plan_fft_forward(N);
        let bin_hz = RATE / N as f32;
        let mut smooth = [0f32; BANDS];
        let mut turn = 0u32;
        loop {
            let sink = default_sink();
            let spawned = Command::new("parec")
                .args(["-d", "@DEFAULT_MONITOR@", "--format=float32le", "--rate=44100", "--channels=1", "--latency-msec=30"])
                .stdin(Stdio::null())
                .stdout(Stdio::piped())
                .stderr(Stdio::null())
                .spawn();
            let Ok(mut child) = spawned else { return };
            let Some(mut out) = child.stdout.take() else {
                let _ = child.kill();
                let _ = child.wait();
                return;
            };
            let (tx, rx) = mpsc::channel::<Vec<f32>>();
            std::thread::spawn(move || {
                let mut raw = [0u8; N * 4];
                while out.read_exact(&mut raw).is_ok() {
                    let v: Vec<f32> = raw.chunks_exact(4).map(|b| f32::from_le_bytes([b[0], b[1], b[2], b[3]])).collect();
                    if tx.send(v).is_err() {
                        break;
                    }
                }
            });
            let mut last_check = Instant::now();
            loop {
                match rx.recv_timeout(Duration::from_secs(1)) {
                    Ok(samples) => {
                        turn += 1;
                        if turn % 2 == 1 {
                            continue; // ~21 images/s
                        }
                        let mut c: Vec<Complex<f32>> = samples
                            .iter()
                            .enumerate()
                            .map(|(i, v)| {
                                let w = 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / N as f32).cos();
                                Complex::new(v * w, 0.0)
                            })
                            .collect();
                        fft.process(&mut c);
                        let mut out = Vec::with_capacity(BANDS);
                        for b in 0..BANDS {
                            let lo = 60.0 * 200f32.powf(b as f32 / BANDS as f32);
                            let hi = 60.0 * 200f32.powf((b + 1) as f32 / BANDS as f32);
                            let i0 = ((lo / bin_hz) as usize).clamp(1, 511);
                            let i1 = ((hi / bin_hz) as usize).clamp(i0 + 1, 512);
                            let mag = c[i0..i1].iter().map(|z| z.norm()).sum::<f32>() / (i1 - i0) as f32 / 256.0;
                            let level = ((20.0 * (mag + 1e-6).log10() + 60.0) / 60.0).clamp(0.0, 1.0);
                            smooth[b] = level.max(smooth[b] * 0.82);
                            out.push((smooth[b] * 255.0) as u8);
                        }
                        let _ = app.emit("spectrum", out);
                    }
                    Err(RecvTimeoutError::Timeout) => {}
                    Err(RecvTimeoutError::Disconnected) => break,
                }
                // Sortie audio changée (casque, enceinte) : on suit la nouvelle sortie.
                if last_check.elapsed() > Duration::from_secs(5) {
                    last_check = Instant::now();
                    if default_sink() != sink {
                        break;
                    }
                }
            }
            let _ = child.kill();
            let _ = child.wait();
            std::thread::sleep(Duration::from_secs(2));
        }
    });
}
