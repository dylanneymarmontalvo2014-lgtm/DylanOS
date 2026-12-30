//! Apariencia, KDE Connect y accesos directos (solo programas conocidos).

use crate::json::Json;
use crate::run::{config_dir, exists, ini_value, ok, run, spawn_detached};

/// Color de énfasis de fábrica (branding/colors/dylanos.conf) cuando
/// `kdeglobals` no trae `AccentColor` o trae un valor que no es un `#RRGGBB`.
const DEFAULT_ACCENT: &str = "#DC143C";

fn valid_hex_color(s: &str) -> bool {
    s.len() == 7 && s.starts_with('#') && s[1..].chars().all(|c| c.is_ascii_hexdigit())
}

/// Mismo color de énfasis que elige DylanOS Configuration en
/// Personalización (`System.accent`, guardado en `kdeglobals [General]
/// AccentColor`); la paleta de la interfaz se deriva de este valor.
pub fn accent() -> String {
    let value = config_dir()
        .and_then(|c| std::fs::read_to_string(c.join("kdeglobals")).ok())
        .and_then(|t| ini_value(&t, "General", "AccentColor"));
    match value {
        Some(hex) if valid_hex_color(&hex) => hex,
        _ => DEFAULT_ACCENT.to_string(),
    }
}

pub fn appearance_json() -> Json {
    let scheme = config_dir()
        .and_then(|c| std::fs::read_to_string(c.join("kdeglobals")).ok())
        .and_then(|t| ini_value(&t, "General", "ColorScheme"));
    let dark = scheme.as_deref().map(|s| !s.to_lowercase().contains("light")).unwrap_or(true);
    Json::obj()
        .with("available", Json::Bool(exists("plasma-apply-colorscheme")))
        .with("dark", Json::Bool(dark))
        .with("scheme", Json::opt(scheme))
        .with("accent", Json::s(accent()))
}

pub fn set_appearance(mode: &str) -> Result<(), String> {
    let scheme = match mode {
        "dark" => "DylanOSDark",
        "light" => "DylanOSLight",
        _ => return Err(format!("apariencia desconocida: {mode}")),
    };
    ok("plasma-apply-colorscheme", &[scheme], 8000)
}

pub fn kdeconnect_json() -> Json {
    if !exists("kdeconnect-cli") {
        return Json::obj().with("available", Json::Bool(false));
    }
    let names: Vec<Json> = run("kdeconnect-cli", &["-a", "--name-only"], 2500)
        .filter(|o| o.ok)
        .map(|o| o.stdout.lines().map(str::trim).filter(|l| !l.is_empty()).map(Json::s).collect())
        .unwrap_or_default();
    Json::obj()
        .with("available", Json::Bool(exists("kdeconnect-app")))
        .with("devices", Json::Arr(names))
}

/// Accesos del panel: identificador → programa y argumentos. Nada fuera de
/// esta tabla se ejecuta.
fn target(id: &str) -> Option<(&'static str, Vec<&'static str>)> {
    Some(match id {
        "calculadora" => ("dylanos-calculator", vec![]),
        "pomodoro" => ("plasmawindowed", vec!["com.dylanos.widgets.pomodoro"]),
        "captura" => ("spectacle", vec!["--region"]),
        "kdeconnect" => ("kdeconnect-app", vec![]),
        "configuracion" => ("dylanos-configuration", vec![]),
        "red" => ("dylanos-configuration", vec!["--page", "network"]),
        "bluetooth" => ("dylanos-configuration", vec!["--page", "bluetooth"]),
        "sonido" => ("dylanos-configuration", vec!["--page", "sound"]),
        "pantalla" => ("dylanos-configuration", vec!["--page", "display"]),
        "notificaciones" => ("dylanos-configuration", vec!["--page", "notifications"]),
        "personalizacion" => ("dylanos-configuration", vec!["--page", "personalization"]),
        // Editor de mosaicos de KWin (el mismo que Meta+T).
        "mosaico" => (
            "busctl",
            vec!["--user", "call", "org.kde.kglobalaccel", "/component/kwin",
                 "org.kde.kglobalaccel.Component", "invokeShortcut", "s", "Edit Tiles"],
        ),
        _ => return None,
    })
}

pub const LAUNCHERS: [&str; 12] = [
    "calculadora", "pomodoro", "captura", "kdeconnect", "configuracion", "red", "bluetooth",
    "sonido", "pantalla", "notificaciones", "personalizacion", "mosaico",
];

pub fn launchers_json() -> Json {
    let mut obj = Json::obj();
    for id in LAUNCHERS {
        let present = target(id).map(|(p, _)| exists(p)).unwrap_or(false);
        obj = obj.with(id, Json::Bool(present));
    }
    obj
}

pub fn launch(id: &str) -> Result<(), String> {
    let (prog, args) = target(id).ok_or_else(|| format!("acceso desconocido: {id}"))?;
    if !exists(prog) {
        return Err(format!("{prog} no está instalado"));
    }
    spawn_detached(prog, &args)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn acento_valida_el_formato_hex() {
        assert!(valid_hex_color("#DC143C"));
        assert!(valid_hex_color("#2f7be8"));
        assert!(!valid_hex_color("DC143C"));
        assert!(!valid_hex_color("#DC143"));
        assert!(!valid_hex_color("#DC143CZ"));
        assert!(!valid_hex_color(""));
    }

    #[test]
    fn solo_accesos_conocidos() {
        assert!(launch("rm -rf /").is_err());
        assert!(set_appearance("azul").is_err());
        for id in LAUNCHERS {
            assert!(target(id).is_some(), "{id}");
        }
    }
}
