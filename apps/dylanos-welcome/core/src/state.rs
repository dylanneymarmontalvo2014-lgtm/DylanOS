//! Estado persistente de Welcome en `~/.local/state/dylanos`.
//!
//! `welcome-seen` conserva el contrato histórico del arranque; las demás
//! preferencias viven en `welcome.state` (clave=valor).

use crate::json::Json;
use crate::system::{is_live, state_dir};
use std::collections::BTreeMap;

fn read_map() -> BTreeMap<String, String> {
    let mut m = BTreeMap::new();
    if let Some(text) = state_dir().and_then(|d| std::fs::read_to_string(d.join("welcome.state")).ok()) {
        for line in text.lines() {
            if let Some((k, v)) = line.split_once('=') {
                m.insert(k.trim().to_string(), v.trim().to_string());
            }
        }
    }
    m
}

pub fn get_json() -> String {
    let seen = state_dir().map(|d| d.join("welcome-seen").exists()).unwrap_or(false);
    let mut obj = Json::obj().with("seen", Json::Bool(seen));
    for (k, v) in read_map() {
        obj = obj.with(&k, Json::Str(v));
    }
    obj.render()
}

pub fn set(key: &str, value: &str) -> Result<(), String> {
    if key.is_empty() || !key.chars().all(|c| c.is_ascii_alphanumeric() || c == '_') || value.contains('\n') {
        return Err("clave o valor no válidos".into());
    }
    let dir = state_dir().ok_or("sin HOME")?;
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let mut m = read_map();
    m.insert(key.to_string(), value.to_string());
    let body: String = m.iter().map(|(k, v)| format!("{k}={v}\n")).collect();
    let tmp = dir.join("welcome.state.tmp");
    std::fs::write(&tmp, body).map_err(|e| e.to_string())?;
    std::fs::rename(&tmp, dir.join("welcome.state")).map_err(|e| e.to_string())
}

pub fn mark_seen() -> Result<(), String> {
    let dir = state_dir().ok_or("sin HOME")?;
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    std::fs::write(dir.join("welcome-seen"), b"").map_err(|e| e.to_string())
}

/// ¿Debe abrirse en el arranque de sesión? Una vez vista, solo si el usuario
/// pidió mantenerla (`show_at_login=1`). En la sesión live no se muestra
/// nunca: el escritorio de vista previa no incluye Welcome.
pub fn should_run_at_login() -> bool {
    if is_live() {
        return false;
    }
    let seen = state_dir().map(|d| d.join("welcome-seen").exists()).unwrap_or(false);
    !seen || read_map().get("show_at_login").map(|v| v == "1").unwrap_or(false)
}
