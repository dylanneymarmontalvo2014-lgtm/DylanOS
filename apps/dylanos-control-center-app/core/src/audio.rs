//! Sonido real de PipeWire/PulseAudio mediante `pactl`.

use crate::json::Json;
use crate::run::{exists, ok, run};

/// Primer porcentaje de `pactl get-sink-volume` (canal izquierdo).
pub fn parse_percent(text: &str) -> Option<u32> {
    let idx = text.find('%')?;
    let digits: String = text[..idx].chars().rev().take_while(|c| c.is_ascii_digit()).collect();
    digits.chars().rev().collect::<String>().parse().ok()
}

pub struct Sink {
    pub name: String,
    pub description: String,
}

/// Nombre y descripción de cada bloque de `pactl list sinks`.
pub fn parse_sinks(text: &str) -> Vec<Sink> {
    let mut out: Vec<Sink> = Vec::new();
    for line in text.lines() {
        let l = line.trim();
        if let Some(n) = l.strip_prefix("Name: ") {
            out.push(Sink { name: n.to_string(), description: n.to_string() });
        } else if let Some(d) = l.strip_prefix("Description: ") {
            if let Some(s) = out.last_mut() {
                s.description = d.to_string();
            }
        }
    }
    out
}

fn kind(name: &str) -> &'static str {
    if name.starts_with("bluez") {
        "auriculares"
    } else if name.contains("hdmi") || name.contains("HDMI") || name.contains("DisplayPort") {
        "monitor"
    } else if name.contains("headphone") || name.contains("usb") {
        "auriculares"
    } else {
        "altavoz"
    }
}

fn get(args: &[&str]) -> Option<String> {
    run("pactl", args, 2500).filter(|o| o.ok).map(|o| o.stdout)
}

pub fn status_json() -> Json {
    if !exists("pactl") {
        return Json::obj().with("available", Json::Bool(false));
    }
    let volume = match get(&["get-sink-volume", "@DEFAULT_SINK@"]).and_then(|t| parse_percent(&t)) {
        Some(v) => v,
        None => return Json::obj().with("available", Json::Bool(false)),
    };
    let muted = get(&["get-sink-mute", "@DEFAULT_SINK@"]).map(|t| t.contains("yes")).unwrap_or(false);
    let default_sink = get(&["get-default-sink"]).map(|t| t.trim().to_string()).unwrap_or_default();
    let sinks = get(&["list", "sinks"]).map(|t| parse_sinks(&t)).unwrap_or_default();
    let source = get(&["get-default-source"]).map(|t| t.trim().to_string()).unwrap_or_default();
    let mic = if source.is_empty() || source.ends_with(".monitor") {
        None
    } else {
        get(&["get-source-volume", "@DEFAULT_SOURCE@"]).and_then(|t| parse_percent(&t))
    };
    let mic_muted = mic.is_some() && get(&["get-source-mute", "@DEFAULT_SOURCE@"]).map(|t| t.contains("yes")).unwrap_or(false);
    Json::obj()
        .with("available", Json::Bool(true))
        .with("volume", Json::Num(volume.min(150) as f64))
        .with("muted", Json::Bool(muted))
        .with("sink", Json::s(default_sink))
        .with(
            "sinks",
            Json::Arr(
                sinks
                    .into_iter()
                    .map(|s| {
                        Json::obj()
                            .with("kind", Json::s(kind(&s.name)))
                            .with("name", Json::s(s.name))
                            .with("description", Json::s(s.description))
                    })
                    .collect(),
            ),
        )
        .with("mic", mic.map(|v| Json::Num(v as f64)).unwrap_or(Json::Null))
        .with("micMuted", Json::Bool(mic_muted))
}

fn percent(arg: &str) -> Result<u32, String> {
    arg.trim().parse::<u32>().map(|v| v.min(100)).map_err(|_| "volumen no válido".to_string())
}

pub fn set_volume(arg: &str) -> Result<(), String> {
    let v = percent(arg)?;
    ok("pactl", &["set-sink-volume", "@DEFAULT_SINK@", &format!("{v}%")], 2500)?;
    if v > 0 {
        let _ = ok("pactl", &["set-sink-mute", "@DEFAULT_SINK@", "0"], 2500);
    }
    Ok(())
}

pub fn toggle_mute() -> Result<(), String> {
    ok("pactl", &["set-sink-mute", "@DEFAULT_SINK@", "toggle"], 2500)
}

pub fn set_mic(arg: &str) -> Result<(), String> {
    let v = percent(arg)?;
    ok("pactl", &["set-source-volume", "@DEFAULT_SOURCE@", &format!("{v}%")], 2500)
}

pub fn toggle_mic() -> Result<(), String> {
    ok("pactl", &["set-source-mute", "@DEFAULT_SOURCE@", "toggle"], 2500)
}

pub fn set_sink(name: &str) -> Result<(), String> {
    if name.is_empty() || name.starts_with('-') {
        return Err("salida no válida".into());
    }
    ok("pactl", &["set-default-sink", name], 2500)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lee_porcentaje() {
        let t = "Volume: front-left: 40632 /  62% / -12.45 dB,   front-right: 40632 /  62% / -12.45 dB\n";
        assert_eq!(parse_percent(t), Some(62));
        assert_eq!(parse_percent("nada"), None);
    }

    #[test]
    fn lee_salidas() {
        let t = "Sink #1\n\tState: RUNNING\n\tName: alsa_output.pci.analog-stereo\n\tDescription: Audio interno\nSink #2\n\tName: bluez_output.11_22\n\tDescription: DX-200\n";
        let s = parse_sinks(t);
        assert_eq!(s.len(), 2);
        assert_eq!(s[0].description, "Audio interno");
        assert_eq!(kind(&s[1].name), "auriculares");
        assert!(set_sink("-x").is_err());
    }
}
