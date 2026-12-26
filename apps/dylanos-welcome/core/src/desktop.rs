//! Lectura de entradas `.desktop` reales y lanzamiento de aplicaciones.

use crate::json::Json;
use std::collections::HashMap;
use std::path::PathBuf;
use std::process::{Command, Stdio};

pub fn applications_dirs() -> Vec<PathBuf> {
    if let Ok(v) = std::env::var("DYLANOS_APPLICATIONS_DIRS") {
        return v.split(':').filter(|s| !s.is_empty()).map(PathBuf::from).collect();
    }
    let mut dirs = vec![
        PathBuf::from("/usr/share/applications"),
        PathBuf::from("/usr/local/share/applications"),
    ];
    if let Some(home) = home() {
        dirs.push(home.join(".local/share/applications"));
    }
    dirs
}

pub fn home() -> Option<PathBuf> {
    std::env::var_os("HOME").map(PathBuf::from)
}

/// Sección `[Desktop Entry]` como mapa clave → valor.
pub fn parse_entry(text: &str) -> HashMap<String, String> {
    let mut map = HashMap::new();
    let mut inside = false;
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            inside = line == "[Desktop Entry]";
            continue;
        }
        if !inside || line.is_empty() || line.starts_with('#') {
            continue;
        }
        if let Some((k, v)) = line.split_once('=') {
            map.entry(k.trim().to_string()).or_insert_with(|| v.trim().to_string());
        }
    }
    map
}

fn locale_key(key: &str, entry: &HashMap<String, String>) -> Option<String> {
    let lang = std::env::var("LC_MESSAGES")
        .or_else(|_| std::env::var("LANG"))
        .unwrap_or_default();
    let short = lang.split(['_', '.', '@']).next().unwrap_or("");
    if !short.is_empty() {
        if let Some(v) = entry.get(&format!("{key}[{short}]")) {
            return Some(v.clone());
        }
    }
    entry.get(key).cloned()
}

pub fn find_entry(id: &str) -> Option<HashMap<String, String>> {
    let name = if id.ends_with(".desktop") { id.to_string() } else { format!("{id}.desktop") };
    for dir in applications_dirs() {
        if let Ok(text) = std::fs::read_to_string(dir.join(&name)) {
            let entry = parse_entry(&text);
            if entry.get("Type").map(|t| t == "Application").unwrap_or(false) {
                return Some(entry);
            }
        }
    }
    None
}

/// Información real de cada id; las aplicaciones no instaladas se omiten.
pub fn apps_json(ids: &str) -> String {
    let mut out = Vec::new();
    for id in ids.split(',').map(str::trim).filter(|s| !s.is_empty()) {
        let Some(e) = find_entry(id) else { continue };
        if e.get("Hidden").map(|v| v == "true").unwrap_or(false) {
            continue;
        }
        out.push(
            Json::obj()
                .with("id", Json::s(id))
                .with("name", Json::opt(locale_key("Name", &e)))
                .with("genericName", Json::opt(locale_key("GenericName", &e)))
                .with("comment", Json::opt(locale_key("Comment", &e)))
                .with("icon", Json::opt(e.get("Icon").cloned()))
                .with("exec", Json::opt(e.get("Exec").cloned())),
        );
    }
    Json::Arr(out).render()
}

/// Divide `Exec` respetando comillas y elimina los códigos de campo.
pub fn split_exec(exec: &str) -> Vec<String> {
    let mut args = Vec::new();
    let mut cur = String::new();
    let mut quoted = false;
    let mut has = false;
    let mut chars = exec.chars().peekable();
    while let Some(c) = chars.next() {
        match c {
            '"' => {
                quoted = !quoted;
                has = true;
            }
            '\\' if quoted => {
                if let Some(n) = chars.next() {
                    cur.push(n);
                }
            }
            c if c.is_whitespace() && !quoted => {
                if has || !cur.is_empty() {
                    args.push(std::mem::take(&mut cur));
                    has = false;
                }
            }
            c => cur.push(c),
        }
    }
    if has || !cur.is_empty() {
        args.push(cur);
    }
    let mut result = Vec::new();
    for a in args {
        if a.len() == 2 && a.starts_with('%') && "fFuUdDnNickvm".contains(&a[1..]) {
            continue;
        }
        result.push(a.replace("%%", "%"));
    }
    result
}

/// Lanza una aplicación real por su `Exec`, sin shell.
pub fn launch(id: &str) -> Result<(), String> {
    let entry = find_entry(id).ok_or_else(|| format!("{id}: entrada .desktop no instalada"))?;
    let exec = entry.get("Exec").ok_or("la entrada no tiene Exec")?;
    let argv = split_exec(exec);
    let (prog, args) = argv.split_first().ok_or("Exec vacío")?;
    spawn_detached(prog, args)
}

pub fn spawn_detached(prog: &str, args: &[String]) -> Result<(), String> {
    use std::os::unix::process::CommandExt;
    let mut child = Command::new(prog)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .process_group(0)
        .spawn()
        .map_err(|e| format!("{prog}: {e}"))?;
    std::thread::spawn(move || {
        let _ = child.wait();
    });
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn exec_sin_codigos_de_campo() {
        assert_eq!(split_exec("dylanos-explorer %U"), vec!["dylanos-explorer"]);
        assert_eq!(
            split_exec(r#"sh -c "echo hola %% mundo""#),
            vec!["sh", "-c", "echo hola % mundo"]
        );
    }

    #[test]
    fn entrada_con_locale() {
        let e = parse_entry("[Desktop Entry]\nType=Application\nName=A\nName[es]=B\n[Desktop Action x]\nName=Z\n");
        assert_eq!(e["Name"], "A");
        assert_eq!(e["Name[es]"], "B");
    }
}
