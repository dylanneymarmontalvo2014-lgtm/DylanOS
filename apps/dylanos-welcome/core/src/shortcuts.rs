//! Atajos globales reales leídos de `kglobalshortcutsrc`.

use crate::desktop::home;
use crate::json::Json;
use std::collections::HashMap;
use std::path::PathBuf;

fn sources() -> Vec<PathBuf> {
    if let Ok(v) = std::env::var("DYLANOS_KGLOBALSHORTCUTS") {
        return v.split(':').filter(|s| !s.is_empty()).map(PathBuf::from).collect();
    }
    let config = std::env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .or_else(|| home().map(|h| h.join(".config")));
    let mut v = Vec::new();
    if let Some(c) = config {
        v.push(c.join("kglobalshortcutsrc"));
    }
    v.push(PathBuf::from("/etc/skel/.config/kglobalshortcutsrc"));
    v
}

/// `[componente]` → `acción` → (actuales, predeterminados).
pub type Table = HashMap<(String, String), (String, String)>;

pub fn parse(text: &str) -> Table {
    let mut table = Table::new();
    let mut component = String::new();
    for line in text.lines() {
        let line = line.trim_end();
        if let Some(rest) = line.strip_prefix('[') {
            component = rest.trim_end_matches(']').replace("\\x2e", ".");
            continue;
        }
        if let Some((action, value)) = line.split_once('=') {
            let mut parts = value.splitn(3, ',');
            let current = parts.next().unwrap_or("").to_string();
            let default = parts.next().unwrap_or("").to_string();
            table
                .entry((component.clone(), action.to_string()))
                .or_insert((current, default));
        }
    }
    table
}

fn clean(keys: &str) -> Vec<String> {
    keys.split('\t')
        .map(str::trim)
        .filter(|k| !k.is_empty() && *k != "none")
        .map(str::to_string)
        .collect()
}

/// `queries`: `componente|acción` separados por `;`. El archivo del usuario
/// manda; si no existe una acción se consulta el skel del sistema.
pub fn lookup_json(queries: &str) -> String {
    let tables: Vec<Table> = sources()
        .into_iter()
        .filter_map(|p| std::fs::read_to_string(p).ok())
        .map(|t| parse(&t))
        .collect();
    let mut out = Vec::new();
    for q in queries.split(';').filter(|s| !s.is_empty()) {
        let (component, action) = q.split_once('|').unwrap_or((q, ""));
        let key = (component.to_string(), action.to_string());
        let found = tables.iter().find_map(|t| t.get(&key));
        let item = match found {
            Some((current, default)) => Json::obj()
                .with("query", Json::s(q))
                .with("found", Json::Bool(true))
                .with("current", Json::Arr(clean(current).into_iter().map(Json::Str).collect()))
                .with("default", Json::Arr(clean(default).into_iter().map(Json::Str).collect())),
            None => Json::obj().with("query", Json::s(q)).with("found", Json::Bool(false)),
        };
        out.push(item);
    }
    Json::Arr(out).render()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lee_actual_y_predeterminado() {
        let t = parse("[kwin]\nWindow Maximize=Meta+PgUp,Meta+PgUp,Maximizar\nX=none,Meta+X,Y\n");
        let (cur, def) = &t[&("kwin".to_string(), "Window Maximize".to_string())];
        assert_eq!(clean(cur), vec!["Meta+PgUp"]);
        assert_eq!(clean(def), vec!["Meta+PgUp"]);
        assert!(clean(&t[&("kwin".to_string(), "X".to_string())].0).is_empty());
    }
}
