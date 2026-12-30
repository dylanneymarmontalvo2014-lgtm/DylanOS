//! Reproducción real por MPRIS mediante `playerctl`.

use crate::json::Json;
use crate::run::{exists, ok, run};

const FORMAT: &str = "{{status}}\t{{xesam:title}}\t{{xesam:artist}}\t{{mpris:artUrl}}\t{{playerName}}";

/// Decodifica `%XX` de una URL `file://`.
pub fn decode_file_url(url: &str) -> Option<String> {
    let rest = url.strip_prefix("file://")?;
    let bytes = rest.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' && i + 2 < bytes.len() {
            if let Ok(v) = u8::from_str_radix(&rest[i + 1..i + 3], 16) {
                out.push(v);
                i += 3;
                continue;
            }
        }
        out.push(bytes[i]);
        i += 1;
    }
    String::from_utf8(out).ok()
}

pub fn status_json() -> Json {
    let none = || Json::obj().with("available", Json::Bool(false));
    if !exists("playerctl") {
        return none();
    }
    let out = match run("playerctl", &["metadata", "--format", FORMAT], 2000) {
        Some(o) if o.ok && !o.stdout.trim().is_empty() => o.stdout,
        _ => return none(),
    };
    let f: Vec<&str> = out.trim_end_matches('\n').split('\t').collect();
    let get = |i: usize| f.get(i).map(|s| s.trim().to_string()).unwrap_or_default();
    let art = decode_file_url(&get(3)).filter(|p| std::path::Path::new(p).is_file());
    let title = get(1);
    Json::obj()
        .with("available", Json::Bool(true))
        .with("playing", Json::Bool(get(0) == "Playing"))
        .with("title", Json::s(if title.is_empty() { get(4) } else { title }))
        .with("artist", Json::s(get(2)))
        .with("art", Json::opt(art))
        .with("player", Json::s(get(4)))
}

pub fn control(action: &str) -> Result<(), String> {
    match action {
        "play-pause" | "next" | "previous" => ok("playerctl", &[action], 2500),
        _ => Err(format!("acción desconocida: {action}")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn decodifica_rutas() {
        assert_eq!(decode_file_url("file:///tmp/Mi%20disco.png").as_deref(), Some("/tmp/Mi disco.png"));
        assert_eq!(decode_file_url("https://x/y.png"), None);
        assert_eq!(decode_file_url("file:///a%2").as_deref(), Some("/a%2"));
        assert!(control("rm").is_err());
    }
}
