//! DylanOS Welcome — núcleo de datos reales.
//!
//! Una única puerta C (`dw_call`) devuelve JSON; la capa Qt la invoca desde un
//! hilo de trabajo y entrega el resultado a React.

pub mod desktop;
pub mod json;
pub mod packages;
pub mod shortcuts;
pub mod state;
pub mod system;

use json::Json;
use std::ffi::{c_char, CStr, CString};

pub fn call(name: &str, arg: &str) -> String {
    let ok = || Json::obj().with("ok", Json::Bool(true)).render();
    let fail = |e: String| Json::obj().with("error", Json::s(e)).render();
    match name {
        "apps" => desktop::apps_json(arg),
        "shortcuts" => shortcuts::lookup_json(arg),
        "package" => packages::profile_json(arg),
        "system" => system::system_json(),
        "state" => state::get_json(),
        "state_set" => match arg.split_once('=') {
            Some((k, v)) => state::set(k, v).map(|_| ok()).unwrap_or_else(fail),
            None => fail("se esperaba clave=valor".into()),
        },
        "seen" => state::mark_seen().map(|_| ok()).unwrap_or_else(fail),
        "should_run" => Json::Bool(state::should_run_at_login()).render(),
        "launch" => desktop::launch(arg).map(|_| ok()).unwrap_or_else(fail),
        "appearance" => system::apply_appearance(arg).map(|_| ok()).unwrap_or_else(fail),
        other => fail(format!("llamada desconocida: {other}")),
    }
}

/// # Safety
/// `name` y `arg` deben ser cadenas C válidas terminadas en NUL (o nulas).
#[no_mangle]
pub unsafe extern "C" fn dw_call(name: *const c_char, arg: *const c_char) -> *mut c_char {
    let read = |p: *const c_char| {
        if p.is_null() {
            String::new()
        } else {
            CStr::from_ptr(p).to_string_lossy().into_owned()
        }
    };
    let out = call(&read(name), &read(arg));
    CString::new(out.replace('\0', "")).unwrap_or_default().into_raw()
}

/// # Safety
/// `p` debe provenir de `dw_call` y no haberse liberado antes.
#[no_mangle]
pub unsafe extern "C" fn dw_free(p: *mut c_char) {
    if !p.is_null() {
        drop(CString::from_raw(p));
    }
}
