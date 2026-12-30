//! Brillo real: PowerDevil por D-Bus (busctl) o, si no responde, brightnessctl.

use crate::json::Json;
use crate::run::{exists, ok, run};

const SERVICE: &str = "org.kde.Solid.PowerManagement";
const PATH: &str = "/org/kde/Solid/PowerManagement/Actions/BrightnessControl";
const IFACE: &str = "org.kde.Solid.PowerManagement.Actions.BrightnessControl";

/// Valor de una respuesta `busctl call` del tipo `i 500`.
pub fn parse_busctl_int(text: &str) -> Option<i64> {
    let mut it = text.split_whitespace();
    match it.next()? {
        "i" | "u" | "x" | "t" => it.next()?.parse().ok(),
        _ => None,
    }
}

fn powerdevil(method: &str) -> Option<i64> {
    run("busctl", &["--user", "call", SERVICE, PATH, IFACE, method], 2000)
        .filter(|o| o.ok)
        .and_then(|o| parse_busctl_int(&o.stdout))
}

/// `brightnessctl -m -c backlight` → `dispositivo,clase,actual,porcentaje%,máximo`.
pub fn parse_brightnessctl(text: &str) -> Option<u32> {
    let line = text.lines().next()?;
    line.split(',').nth(3)?.trim_end_matches('%').parse().ok()
}

pub fn status_json() -> Json {
    if exists("busctl") {
        if let (Some(max), Some(cur)) = (powerdevil("brightnessMax"), powerdevil("brightness")) {
            if max > 0 {
                return Json::obj()
                    .with("available", Json::Bool(true))
                    .with("percent", Json::Num(((cur as f64 / max as f64) * 100.0).round()))
                    .with("backend", Json::s("powerdevil"));
            }
        }
    }
    if exists("brightnessctl") {
        if let Some(p) = run("brightnessctl", &["-m", "-c", "backlight"], 2000).filter(|o| o.ok).and_then(|o| parse_brightnessctl(&o.stdout)) {
            return Json::obj()
                .with("available", Json::Bool(true))
                .with("percent", Json::Num(p as f64))
                .with("backend", Json::s("brightnessctl"));
        }
    }
    Json::obj().with("available", Json::Bool(false))
}

pub fn set(arg: &str) -> Result<(), String> {
    let pct: i64 = arg.trim().parse::<i64>().map_err(|_| "brillo no válido".to_string())?.clamp(1, 100);
    if exists("busctl") {
        if let Some(max) = powerdevil("brightnessMax").filter(|m| *m > 0) {
            let value = ((max as f64) * pct as f64 / 100.0).round() as i64;
            return ok("busctl", &["--user", "call", SERVICE, PATH, IFACE, "setBrightnessSilent", "i", &value.to_string()], 2000);
        }
    }
    ok("brightnessctl", &["-q", "-c", "backlight", "set", &format!("{pct}%")], 2000)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lee_respuestas() {
        assert_eq!(parse_busctl_int("i 750\n"), Some(750));
        assert_eq!(parse_busctl_int("s \"x\""), None);
        assert_eq!(parse_brightnessctl("intel_backlight,backlight,600,60%,1000\n"), Some(60));
    }
}
