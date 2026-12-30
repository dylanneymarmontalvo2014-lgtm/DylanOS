//! No molestar real de Plasma: `[DoNotDisturb] Until` en plasmanotifyrc.
//!
//! Se escribe con `kwriteconfig6 --notify`, que avisa a plasmashell para que
//! NotificationManager recargue la configuración al momento.

use crate::json::Json;
use crate::run::{config_dir, exists, ini_value, ok, run};

/// `2026,12,28,18,41,0` (formato de QDateTime en KConfig) → `2026-12-28 18:41:00`.
pub fn kconfig_to_date(value: &str) -> Option<String> {
    let n: Vec<u32> = value
        .split(',')
        .map(|p| p.trim().split('.').next().unwrap_or("").parse::<u32>())
        .collect::<Result<_, _>>()
        .ok()?;
    if n.len() < 5 {
        return None;
    }
    let s = n.get(5).copied().unwrap_or(0);
    Some(format!("{:04}-{:02}-{:02} {:02}:{:02}:{:02}", n[0], n[1], n[2], n[3], n[4], s))
}

fn date(args: &[&str]) -> Option<String> {
    run("date", args, 1500).filter(|o| o.ok).map(|o| o.stdout.trim().to_string())
}

fn now_epoch() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0)
}

pub fn status_json() -> Json {
    let available = exists("kwriteconfig6");
    let until = config_dir()
        .and_then(|c| std::fs::read_to_string(c.join("plasmanotifyrc")).ok())
        .and_then(|t| ini_value(&t, "DoNotDisturb", "Until"))
        .and_then(|v| kconfig_to_date(&v));
    let mut active = false;
    let mut label = Json::Null;
    if let Some(u) = until {
        if let Some(epoch) = date(&["-d", &u, "+%s"]).and_then(|s| s.parse::<i64>().ok()) {
            if epoch > now_epoch() {
                active = true;
                label = Json::opt(date(&["-d", &u, "+%H:%M"]));
            }
        }
    }
    Json::obj()
        .with("available", Json::Bool(available))
        .with("active", Json::Bool(active))
        .with("until", label)
}

/// `1h`, `4h`, `manana` (mañana a las 8:00) u `off`.
pub fn set(mode: &str) -> Result<(), String> {
    let base = ["--file", "plasmanotifyrc", "--group", "DoNotDisturb", "--key", "Until", "--notify"];
    if mode == "off" {
        let mut args = base.to_vec();
        args.push("--delete");
        return ok("kwriteconfig6", &args, 3000);
    }
    let when = match mode {
        "1h" => "+1 hour",
        "4h" => "+4 hours",
        "manana" => "tomorrow 08:00",
        _ => return Err(format!("modo desconocido: {mode}")),
    };
    let value = date(&["-d", when, "+%Y,%-m,%-d,%-H,%-M,%-S"]).ok_or("no se pudo calcular la hora")?;
    let mut args = base.to_vec();
    args.push(&value);
    ok("kwriteconfig6", &args, 3000)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn convierte_fecha_kconfig() {
        assert_eq!(kconfig_to_date("2026,12,28,18,41,0").as_deref(), Some("2026-12-28 18:41:00"));
        assert_eq!(kconfig_to_date("2026,1,2,3,4,5.250").as_deref(), Some("2026-01-02 03:04:05"));
        assert_eq!(kconfig_to_date("x"), None);
        assert!(set("siempre").is_err());
    }
}
