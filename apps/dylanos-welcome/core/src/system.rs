//! Estado real del sistema y de la sesión.

use crate::desktop::{home, spawn_detached};
use crate::json::Json;
use std::path::PathBuf;

fn config_dir() -> Option<PathBuf> {
    std::env::var_os("XDG_CONFIG_HOME").map(PathBuf::from).or_else(|| home().map(|h| h.join(".config")))
}

/// Color de énfasis de `kdeglobals [General] AccentColor` (el que elige DylanOS
/// Configuration en Personalización) normalizado a `#rrggbb`. Acepta también el
/// formato `r,g,b` de KDE; si falta o no es válido, la interfaz usa crimson.
pub fn accent_from(kdeglobals: &str) -> Option<String> {
    let raw = ini_value(kdeglobals, "General", "AccentColor")?;
    let raw = raw.trim();
    if let Some(hex) = raw.strip_prefix('#') {
        if hex.len() == 6 && hex.chars().all(|c| c.is_ascii_hexdigit()) {
            return Some(format!("#{}", hex.to_ascii_lowercase()));
        }
        return None;
    }
    let parts: Vec<u8> = raw.split(',').filter_map(|p| p.trim().parse::<u8>().ok()).collect();
    match (raw.split(',').count(), parts.as_slice()) {
        (3, [r, g, b]) => Some(format!("#{r:02x}{g:02x}{b:02x}")),
        _ => None,
    }
}

pub fn state_dir() -> Option<PathBuf> {
    std::env::var_os("XDG_STATE_HOME")
        .map(PathBuf::from)
        .or_else(|| home().map(|h| h.join(".local/state")))
        .map(|p| p.join("dylanos"))
}

fn ini_value(text: &str, section: &str, key: &str) -> Option<String> {
    let mut inside = false;
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            inside = line == format!("[{section}]");
        } else if inside {
            if let Some((k, v)) = line.split_once('=') {
                if k.trim() == key {
                    return Some(v.trim().to_string());
                }
            }
        }
    }
    None
}

fn os_release(key: &str) -> Option<String> {
    let text = std::fs::read_to_string("/etc/os-release").ok()?;
    text.lines().find_map(|l| {
        l.strip_prefix(&format!("{key}=")).map(|v| v.trim_matches('"').to_string())
    })
}

/// True si la sesión arrancó desde el medio live (lo purga el instalador).
pub fn is_live() -> bool {
    std::path::Path::new("/run/live/medium").exists()
}

pub fn system_json() -> String {
    let kdeglobals = config_dir()
        .and_then(|c| std::fs::read_to_string(c.join("kdeglobals")).ok())
        .unwrap_or_default();
    let kwinrc = config_dir()
        .and_then(|c| std::fs::read_to_string(c.join("kwinrc")).ok())
        .unwrap_or_default();
    let scheme = ini_value(&kdeglobals, "General", "ColorScheme");
    let decoration = ini_value(&kwinrc, "org.kde.kdecoration2", "theme");
    let user = std::env::var("USER").or_else(|_| std::env::var("LOGNAME")).ok();
    let hostname = std::fs::read_to_string("/proc/sys/kernel/hostname").ok().map(|s| s.trim().to_string());
    Json::obj()
        .with("osName", Json::opt(os_release("PRETTY_NAME")))
        .with("osVersion", Json::opt(os_release("VERSION").or_else(|| os_release("VERSION_ID"))))
        .with("user", Json::opt(user))
        .with("hostname", Json::opt(hostname))
        .with("session", Json::opt(std::env::var("XDG_SESSION_TYPE").ok()))
        .with("live", Json::Bool(is_live()))
        .with("colorScheme", Json::opt(scheme.clone()))
        .with("accent", Json::opt(accent_from(&kdeglobals)))
        .with(
            "appearance",
            match scheme.as_deref() {
                Some(s) if s.to_lowercase().contains("light") => Json::s("light"),
                Some(_) => Json::s("dark"),
                None => Json::Null,
            },
        )
        .with("crimsonGlass", Json::Bool(decoration.map(|d| d.contains("Crimson-Glass")).unwrap_or(false)))
        .render()
}

pub fn apply_appearance(mode: &str) -> Result<(), String> {
    let scheme = match mode {
        "dark" => "DylanOSDark",
        "light" => "DylanOSLight",
        _ => return Err(format!("apariencia desconocida: {mode}")),
    };
    spawn_detached("plasma-apply-colorscheme", &[scheme.to_string()])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lee_ini() {
        let t = "[General]\nColorScheme=DylanOSDark\n[Other]\nColorScheme=X\n";
        assert_eq!(ini_value(t, "General", "ColorScheme").as_deref(), Some("DylanOSDark"));
    }

    #[test]
    fn lee_acento() {
        assert_eq!(accent_from("[General]\nAccentColor=#2F7BE8\n").as_deref(), Some("#2f7be8"));
        assert_eq!(accent_from("[General]\nAccentColor=31,154,166\n").as_deref(), Some("#1f9aa6"));
        assert_eq!(accent_from("[General]\nAccentColor=rojo\n"), None);
        assert_eq!(accent_from("[General]\nAccentColor=1,2,3,4\n"), None);
        assert_eq!(accent_from("[Colors:View]\nAccentColor=#2F7BE8\n"), None);
    }
}
