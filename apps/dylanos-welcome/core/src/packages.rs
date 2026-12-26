//! Paquetes reales: listas de `packages/`, estado de dpkg y tamaños de APT.
//!
//! `apt-get -s` (simulación sin privilegios) dice QUÉ instalaría APT, con sus
//! dependencias; los tamaños salen de `apt-cache show` (`Size` = descarga,
//! `Installed-Size` = disco) de cada uno de esos paquetes. No hay estimaciones
//! fijas: si el catálogo APT local está vacío se informa `sin-catalogo`.

use crate::json::Json;
use std::collections::HashSet;
use std::path::PathBuf;
use std::process::Command;

pub fn packages_dir() -> PathBuf {
    std::env::var_os("DYLANOS_PACKAGES_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("/usr/share/dylanos/welcome/packages"))
}

pub fn read_list(text: &str) -> Vec<String> {
    let mut seen = HashSet::new();
    let mut out = Vec::new();
    for line in text.lines() {
        let name = line.split('#').next().unwrap_or("").trim();
        if name.is_empty() || name.contains(char::is_whitespace) {
            continue;
        }
        if seen.insert(name.to_string()) {
            out.push(name.to_string());
        }
    }
    out
}

fn installed_set(pkgs: &[String]) -> HashSet<String> {
    let mut set = HashSet::new();
    if pkgs.is_empty() {
        return set;
    }
    let out = Command::new("dpkg-query")
        .args(["-W", "-f=${Package}:${Architecture}\t${db:Status-Abbrev}\n"])
        .args(pkgs)
        .env("LC_ALL", "C")
        .output();
    if let Ok(o) = out {
        for line in String::from_utf8_lossy(&o.stdout).lines() {
            if let Some((name, status)) = line.split_once('\t') {
                if status.starts_with("ii") {
                    if let Some((base, _arch)) = name.rsplit_once(':') {
                        set.insert(base.to_string());
                    }
                    set.insert(name.to_string());
                }
            }
        }
    }
    set
}

pub fn parse_size(text: &str) -> Option<u64> {
    let t = text.trim().replace(',', "");
    let mut it = t.split_whitespace();
    let n: f64 = it.next()?.parse().ok()?;
    let mult = match it.next()? {
        "B" => 1.0,
        "kB" => 1e3,
        "MB" => 1e6,
        "GB" => 1e9,
        _ => return None,
    };
    Some((n * mult) as u64)
}

struct Simulation {
    install: Vec<String>,
    dropped: Vec<String>,
}

/// Paquetes que `apt-get -s` marcaría con `Inst` (los pedidos y sus dependencias).
pub fn parse_inst(stdout: &str) -> Vec<String> {
    stdout
        .lines()
        .filter_map(|l| l.strip_prefix("Inst "))
        .filter_map(|l| l.split_whitespace().next())
        .map(str::to_string)
        .collect()
}

/// (descarga en bytes, espacio en disco en bytes) según los metadatos del catálogo.
pub fn parse_sizes(show: &str) -> (u64, u64) {
    let (mut download, mut disk) = (0u64, 0u64);
    for line in show.lines() {
        if let Some(v) = line.strip_prefix("Size: ") {
            download += v.trim().parse::<u64>().unwrap_or(0);
        } else if let Some(v) = line.strip_prefix("Installed-Size: ") {
            disk += v.trim().parse::<u64>().unwrap_or(0) * 1024;
        }
    }
    (download, disk)
}

fn sizes_of(names: &[String]) -> Result<(u64, u64), String> {
    let (mut download, mut disk) = (0u64, 0u64);
    for chunk in names.chunks(150) {
        let out = Command::new("apt-cache")
            .args(["show", "--no-all-versions"])
            .args(chunk)
            .env("LC_ALL", "C")
            .output()
            .map_err(|e| format!("apt-cache: {e}"))?;
        let (d, k) = parse_sizes(&String::from_utf8_lossy(&out.stdout));
        download += d;
        disk += k;
    }
    Ok((download, disk))
}

fn rejected(stderr: &str) -> Vec<String> {
    let mut v = Vec::new();
    for line in stderr.lines() {
        if let Some(rest) = line.strip_prefix("E: Unable to locate package ") {
            v.push(rest.trim().to_string());
        } else if let Some(rest) = line.strip_prefix("E: Package '") {
            if let Some((name, tail)) = rest.split_once('\'') {
                if tail.contains("no installation candidate") {
                    v.push(name.to_string());
                }
            }
        }
    }
    v
}

fn simulate(pkgs: &[String]) -> Result<Simulation, String> {
    let mut list: Vec<String> = pkgs.to_vec();
    let mut dropped = Vec::new();
    for _ in 0..8 {
        if list.is_empty() {
            return Ok(Simulation { install: Vec::new(), dropped });
        }
        let out = Command::new("apt-get")
            .args(["-s", "-q", "-o", "Debug::NoLocking=true", "install", "--no-install-recommends"])
            .args(&list)
            .env("LC_ALL", "C")
            .output()
            .map_err(|e| format!("apt-get: {e}"))?;
        let stdout = String::from_utf8_lossy(&out.stdout);
        let stderr = String::from_utf8_lossy(&out.stderr);
        if out.status.success() {
            return Ok(Simulation { install: parse_inst(&stdout), dropped });
        }
        let bad = rejected(&stderr);
        if bad.is_empty() {
            let first = stderr.lines().find(|l| l.starts_with("E:")).unwrap_or("apt-get falló");
            return Err(first.to_string());
        }
        list.retain(|p| !bad.iter().any(|b| b == p));
        dropped.extend(bad);
    }
    Err("demasiados paquetes sin candidato".into())
}

pub fn profile_json(id: &str) -> String {
    let safe = id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_');
    let path = packages_dir().join(id).join("packages.list");
    let text = if safe { std::fs::read_to_string(&path).ok() } else { None };
    let Some(text) = text else {
        return Json::obj()
            .with("id", Json::s(id))
            .with("available", Json::Bool(false))
            .with("message", Json::s(format!("No existe {}", path.display())))
            .render();
    };
    let pkgs = read_list(&text);
    let installed = installed_set(&pkgs);
    let missing: Vec<String> = pkgs.iter().filter(|p| !installed.contains(*p)).cloned().collect();
    let mut obj = Json::obj()
        .with("id", Json::s(id))
        .with("available", Json::Bool(true))
        .with("total", Json::Num(pkgs.len() as f64))
        .with("installed", Json::Num((pkgs.len() - missing.len()) as f64))
        .with("missing", Json::Num(missing.len() as f64));
    obj = match simulate(&missing).and_then(|sim| {
        let sizes = sizes_of(&sim.install)?;
        Ok((sim, sizes))
    }) {
        Ok((sim, (download, disk))) => {
            let all_dropped = !missing.is_empty() && sim.dropped.len() >= missing.len();
            obj.with("apt", Json::s(if all_dropped { "sin-catalogo" } else { "ok" }))
                .with("downloadBytes", Json::Num(download as f64))
                .with("diskBytes", Json::Num(disk as f64))
                .with("toInstall", Json::Num(sim.install.len() as f64))
                .with("unavailable", Json::Arr(sim.dropped.into_iter().map(Json::Str).collect()))
        }
        Err(e) => obj
            .with("apt", Json::s("error"))
            .with("message", Json::s(e))
            .with("downloadBytes", Json::Null)
            .with("diskBytes", Json::Null),
    };
    obj.render()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lista_sin_comentarios_ni_duplicados() {
        let l = read_list("# c\ngit\n\nwine32:i386 # x\ngit\n");
        assert_eq!(l, vec!["git", "wine32:i386"]);
    }

    #[test]
    fn tamanos_de_apt() {
        assert_eq!(parse_size("1,234 MB"), Some(1_234_000_000));
        assert_eq!(parse_size("245 kB"), Some(245_000));
        assert_eq!(parse_size("0 B"), Some(0));
    }

    #[test]
    fn lista_inst_y_tamanos() {
        let out = "Inst git (1:2.47 Debian:13/stable [amd64])\nConf git (1:2.47 Debian:13/stable [amd64])\nInst libc6:i386 (2.41 x)\n";
        assert_eq!(parse_inst(out), vec!["git", "libc6:i386"]);
        let show = "Package: git\nSize: 8000000\nInstalled-Size: 40000\n\nPackage: x\nSize: 1000\nInstalled-Size: 10\n";
        assert_eq!(parse_sizes(show), (8_001_000, 40_010 * 1024));
    }

    #[test]
    fn detecta_paquetes_rechazados() {
        let e = "E: Unable to locate package foo\nE: Package 'bar:i386' has no installation candidate\n";
        assert_eq!(rejected(e), vec!["foo", "bar:i386"]);
    }
}
