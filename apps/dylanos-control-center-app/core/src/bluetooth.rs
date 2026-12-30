//! Bluetooth real mediante BlueZ (`bluetoothctl`).

use crate::json::Json;
use crate::run::{exists, ok, run};

pub struct Device {
    pub mac: String,
    pub name: String,
    pub icon: String,
    pub connected: bool,
    pub battery: Option<u32>,
}

pub fn valid_mac(mac: &str) -> bool {
    let parts: Vec<&str> = mac.split(':').collect();
    parts.len() == 6 && parts.iter().all(|p| p.len() == 2 && p.chars().all(|c| c.is_ascii_hexdigit()))
}

/// Interpreta `bluetoothctl info <MAC>`.
pub fn parse_info(mac: &str, text: &str) -> Device {
    let field = |k: &str| {
        text.lines().find_map(|l| l.trim().strip_prefix(k).map(|v| v.trim().to_string()))
    };
    let battery = field("Battery Percentage:").and_then(|v| {
        // "0x52 (82)"
        v.split('(').nth(1).and_then(|s| s.trim_end_matches(')').trim().parse().ok())
    });
    Device {
        mac: mac.to_string(),
        name: field("Alias:").or_else(|| field("Name:")).unwrap_or_else(|| mac.to_string()),
        icon: field("Icon:").unwrap_or_default(),
        connected: field("Connected:").map(|v| v == "yes").unwrap_or(false),
        battery,
    }
}

/// MAC de cada línea `Device AA:BB:… Nombre`.
pub fn parse_devices(text: &str) -> Vec<String> {
    text.lines()
        .filter_map(|l| l.trim().strip_prefix("Device ").and_then(|r| r.split_whitespace().next()))
        .filter(|m| valid_mac(m))
        .map(str::to_string)
        .collect()
}

fn kind(icon: &str) -> &'static str {
    if icon.starts_with("audio") {
        "auriculares"
    } else if icon.contains("keyboard") {
        "teclado"
    } else if icon.contains("mouse") {
        "raton"
    } else if icon.contains("gaming") || icon.contains("joystick") {
        "mando"
    } else if icon.contains("phone") {
        "telefono"
    } else {
        "dispositivo"
    }
}

pub fn status_json() -> Json {
    let off = || Json::obj().with("available", Json::Bool(false));
    if !exists("bluetoothctl") {
        return off();
    }
    let show = match run("bluetoothctl", &["show"], 2500) {
        Some(o) if o.stdout.contains("Controller") => o.stdout,
        _ => return off(),
    };
    let powered = show.lines().any(|l| l.trim() == "Powered: yes");
    let mut macs = run("bluetoothctl", &["devices", "Paired"], 2500).map(|o| parse_devices(&o.stdout)).unwrap_or_default();
    if macs.is_empty() {
        macs = run("bluetoothctl", &["paired-devices"], 2500).map(|o| parse_devices(&o.stdout)).unwrap_or_default();
    }
    let handles: Vec<_> = macs
        .into_iter()
        .take(8)
        .map(|mac| {
            std::thread::spawn(move || {
                let text = run("bluetoothctl", &["info", &mac], 2500).map(|o| o.stdout).unwrap_or_default();
                parse_info(&mac, &text)
            })
        })
        .collect();
    let mut devices: Vec<Device> = handles.into_iter().filter_map(|h| h.join().ok()).collect();
    devices.sort_by(|a, b| b.connected.cmp(&a.connected).then(a.name.cmp(&b.name)));
    Json::obj()
        .with("available", Json::Bool(true))
        .with("powered", Json::Bool(powered))
        .with(
            "devices",
            Json::Arr(
                devices
                    .into_iter()
                    .map(|d| {
                        Json::obj()
                            .with("mac", Json::s(d.mac))
                            .with("name", Json::s(d.name))
                            .with("kind", Json::s(kind(&d.icon)))
                            .with("connected", Json::Bool(d.connected))
                            .with("battery", d.battery.map(|b| Json::Num(b as f64)).unwrap_or(Json::Null))
                    })
                    .collect(),
            ),
        )
}

pub fn set_power(on: bool) -> Result<(), String> {
    ok("bluetoothctl", &["power", if on { "on" } else { "off" }], 5000)
}

/// `arg` = `connect:MAC` o `disconnect:MAC`.
pub fn device(arg: &str) -> Result<(), String> {
    let (action, mac) = arg.split_once(':').ok_or("se esperaba acción:MAC")?;
    if !valid_mac(mac) {
        return Err("MAC no válida".into());
    }
    match action {
        "connect" | "disconnect" => ok("bluetoothctl", &[action, mac], 20000),
        _ => Err(format!("acción desconocida: {action}")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lee_info() {
        let t = "Device 11:22:33:44:55:66 (public)\n\tName: DX-200\n\tAlias: Auriculares DX\n\tIcon: audio-headset\n\tConnected: yes\n\tBattery Percentage: 0x52 (82)\n";
        let d = parse_info("11:22:33:44:55:66", t);
        assert_eq!(d.name, "Auriculares DX");
        assert!(d.connected);
        assert_eq!(d.battery, Some(82));
        assert_eq!(kind(&d.icon), "auriculares");
    }

    #[test]
    fn lista_y_valida() {
        let t = "Device 11:22:33:44:55:66 Teclado\nDevice zz Mal\nOtra cosa\n";
        assert_eq!(parse_devices(t), vec!["11:22:33:44:55:66"]);
        assert!(!valid_mac("11:22:33:44:55"));
        assert!(device("borrar:11:22:33:44:55:66").is_err());
    }
}
