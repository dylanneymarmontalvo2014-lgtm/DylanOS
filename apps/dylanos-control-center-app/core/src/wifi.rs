//! Wi-Fi real mediante NetworkManager (`nmcli`).

use crate::json::Json;
use crate::run::{exists, ok, run};

/// Divide una línea de `nmcli -t`, que escapa `:` y `\` con barra invertida.
pub fn split_terse(line: &str) -> Vec<String> {
    let mut out = vec![String::new()];
    let mut chars = line.chars();
    while let Some(c) = chars.next() {
        match c {
            '\\' => {
                if let Some(n) = chars.next() {
                    out.last_mut().unwrap().push(n);
                }
            }
            ':' => out.push(String::new()),
            c => out.last_mut().unwrap().push(c),
        }
    }
    out
}

pub struct Network {
    pub ssid: String,
    pub signal: u32,
    pub secure: bool,
    pub active: bool,
}

/// Interpreta `nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list`.
pub fn parse_networks(text: &str) -> Vec<Network> {
    let mut nets: Vec<Network> = Vec::new();
    for line in text.lines() {
        let f = split_terse(line);
        if f.len() < 4 || f[1].trim().is_empty() {
            continue;
        }
        let net = Network {
            ssid: f[1].clone(),
            signal: f[2].trim().parse().unwrap_or(0),
            secure: !f[3].trim().is_empty() && f[3].trim() != "--",
            active: f[0].trim() == "*",
        };
        match nets.iter_mut().find(|n| n.ssid == net.ssid) {
            Some(n) => {
                n.active |= net.active;
                n.signal = n.signal.max(net.signal);
            }
            None => nets.push(net),
        }
    }
    nets.sort_by(|a, b| b.active.cmp(&a.active).then(b.signal.cmp(&a.signal)));
    nets
}

pub fn status_json() -> Json {
    if !exists("nmcli") {
        return Json::obj().with("available", Json::Bool(false));
    }
    let has_device = run("nmcli", &["-t", "-f", "TYPE", "device"], 3000)
        .map(|o| o.stdout.lines().any(|l| l.trim() == "wifi"))
        .unwrap_or(false);
    if !has_device {
        return Json::obj().with("available", Json::Bool(false));
    }
    let enabled = run("nmcli", &["radio", "wifi"], 3000)
        .map(|o| o.stdout.trim() == "enabled")
        .unwrap_or(false);
    let nets = if enabled {
        run("nmcli", &["-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "no"], 4000)
            .map(|o| parse_networks(&o.stdout))
            .unwrap_or_default()
    } else {
        Vec::new()
    };
    let ssid = nets.iter().find(|n| n.active).map(|n| n.ssid.clone());
    Json::obj()
        .with("available", Json::Bool(true))
        .with("enabled", Json::Bool(enabled))
        .with("ssid", Json::opt(ssid))
        .with(
            "networks",
            Json::Arr(
                nets.into_iter()
                    .take(8)
                    .map(|n| {
                        Json::obj()
                            .with("ssid", Json::s(n.ssid))
                            .with("signal", Json::Num(n.signal as f64))
                            .with("secure", Json::Bool(n.secure))
                            .with("active", Json::Bool(n.active))
                    })
                    .collect(),
            ),
        )
}

pub fn set_power(on: bool) -> Result<(), String> {
    ok("nmcli", &["radio", "wifi", if on { "on" } else { "off" }], 5000)
}

/// Activa una conexión guardada con ese nombre o, si no existe, se asocia a la
/// red; NetworkManager pide la contraseña al agente de Plasma si hace falta.
pub fn connect(ssid: &str) -> Result<(), String> {
    if ssid.is_empty() {
        return Err("SSID vacío".into());
    }
    if ok("nmcli", &["connection", "up", "id", ssid], 30000).is_ok() {
        return Ok(());
    }
    ok("nmcli", &["device", "wifi", "connect", ssid], 45000)
        .map_err(|_| format!("No se pudo conectar a «{ssid}»"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn separa_con_escapes() {
        assert_eq!(split_terse(r"*:Mi\:Red:80:WPA2"), vec!["*", "Mi:Red", "80", "WPA2"]);
    }

    #[test]
    fn ordena_y_deduplica() {
        let t = " :Vecino:40:WPA2\n*:Casa:70:WPA2 WPA3\n :Casa:90:WPA2\n :Libre:55:\n :::\n";
        let n = parse_networks(t);
        assert_eq!(n.len(), 3);
        assert_eq!(n[0].ssid, "Casa");
        assert!(n[0].active);
        assert_eq!(n[0].signal, 90);
        assert!(!n.iter().find(|x| x.ssid == "Libre").unwrap().secure);
    }
}
