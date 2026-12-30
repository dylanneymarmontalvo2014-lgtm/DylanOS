//! Ejecución de herramientas del sistema con tiempo límite y sin shell.

use std::io::Read;
use std::path::PathBuf;
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

pub struct Output {
    pub ok: bool,
    pub stdout: String,
}

/// Ejecuta `prog` con `args` y devuelve su salida; `None` si no existe o se pasa del límite.
pub fn run(prog: &str, args: &[&str], timeout_ms: u64) -> Option<Output> {
    let mut child = Command::new(prog)
        .args(args)
        .env("LC_ALL", "C")
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .ok()?;
    let mut stdout = child.stdout.take()?;
    let reader = std::thread::spawn(move || {
        let mut s = String::new();
        let _ = stdout.read_to_string(&mut s);
        s
    });
    let deadline = Instant::now() + Duration::from_millis(timeout_ms);
    loop {
        match child.try_wait() {
            Ok(Some(status)) => {
                let text = reader.join().unwrap_or_default();
                return Some(Output { ok: status.success(), stdout: text });
            }
            Ok(None) if Instant::now() < deadline => std::thread::sleep(Duration::from_millis(8)),
            _ => {
                let _ = child.kill();
                let _ = child.wait();
                return None;
            }
        }
    }
}

/// Igual que `run`, pero solo interesa si terminó bien.
pub fn ok(prog: &str, args: &[&str], timeout_ms: u64) -> Result<(), String> {
    match run(prog, args, timeout_ms) {
        Some(o) if o.ok => Ok(()),
        Some(_) => Err(format!("{prog} terminó con error")),
        None => Err(format!("{prog} no está disponible o no respondió")),
    }
}

pub fn which(prog: &str) -> Option<PathBuf> {
    let path = std::env::var_os("PATH")?;
    std::env::split_paths(&path).map(|d| d.join(prog)).find(|p| {
        use std::os::unix::fs::PermissionsExt;
        p.metadata().map(|m| m.is_file() && m.permissions().mode() & 0o111 != 0).unwrap_or(false)
    })
}

pub fn exists(prog: &str) -> bool {
    which(prog).is_some()
}

/// Lanza un programa desacoplado (su propio grupo de procesos) para que
/// sobreviva al cierre del Centro de Control.
pub fn spawn_detached(prog: &str, args: &[&str]) -> Result<(), String> {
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

pub fn home() -> Option<PathBuf> {
    std::env::var_os("HOME").map(PathBuf::from)
}

pub fn config_dir() -> Option<PathBuf> {
    std::env::var_os("XDG_CONFIG_HOME").map(PathBuf::from).or_else(|| home().map(|h| h.join(".config")))
}

/// Valor `clave=valor` de una sección de un archivo INI de KDE.
pub fn ini_value(text: &str, section: &str, key: &str) -> Option<String> {
    let mut inside = false;
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            inside = line == format!("[{section}]");
        } else if inside {
            if let Some((k, v)) = line.split_once('=') {
                if k.trim() == key {
                    return Some(v.trim().to_string());
                }
            }
        }
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lee_ini_por_seccion() {
        let t = "[General]\nColorScheme=DylanOSDark\n[Otra]\nColorScheme=X\n";
        assert_eq!(ini_value(t, "General", "ColorScheme").as_deref(), Some("DylanOSDark"));
        assert_eq!(ini_value(t, "Nada", "ColorScheme"), None);
    }

    #[test]
    fn programa_inexistente() {
        assert!(run("dylanos-no-existe-xyz", &[], 500).is_none());
        assert!(!exists("dylanos-no-existe-xyz"));
    }

    #[test]
    fn respeta_el_limite() {
        let t = Instant::now();
        assert!(run("sleep", &["5"], 200).is_none());
        assert!(t.elapsed() < Duration::from_secs(2));
    }
}
