//! Centro de Control de DylanOS — núcleo de datos reales.
//!
//! Una única puerta C (`cc_call`) devuelve JSON; la capa Qt la invoca desde un
//! hilo de trabajo y entrega el resultado a React. Sin dependencias externas.

pub mod audio;
pub mod bluetooth;
pub mod display;
pub mod focus;
pub mod json;
pub mod media;
pub mod run;
pub mod system;
pub mod wifi;

use json::Json;
use std::ffi::{c_char, CStr, CString};

/// Estado completo; cada módulo consulta en su propio hilo.
pub fn state_json() -> String {
    type Probe = fn() -> Json;
    let probes: [(&str, Probe); 9] = [
        ("wifi", wifi::status_json),
        ("bluetooth", bluetooth::status_json),
        ("audio", audio::status_json),
        ("brightness", display::status_json),
        ("media", media::status_json),
        ("focus", focus::status_json),
        ("appearance", system::appearance_json),
        ("kdeconnect", system::kdeconnect_json),
        ("launchers", system::launchers_json),
    ];
    let handles: Vec<_> = probes.iter().map(|(k, f)| (*k, std::thread::spawn(*f))).collect();
    let mut obj = Json::obj();
    for (k, h) in handles {
        obj = obj.with(k, h.join().unwrap_or(Json::Null));
    }
    obj.render()
}

pub fn call(name: &str, arg: &str) -> String {
    let done = |r: Result<(), String>| match r {
        Ok(()) => Json::obj().with("ok", Json::Bool(true)).render(),
        Err(e) => Json::obj().with("error", Json::s(e)).render(),
    };
    match name {
        "state" => state_json(),
        "wifi" => wifi::status_json().render(),
        "bluetooth" => bluetooth::status_json().render(),
        "audio" => audio::status_json().render(),
        "brightness" => display::status_json().render(),
        "media" => media::status_json().render(),
        "focus" => focus::status_json().render(),
        "appearance" => system::appearance_json().render(),
        "kdeconnect" => system::kdeconnect_json().render(),
        "launchers" => system::launchers_json().render(),
        "wifi_power" => done(wifi::set_power(arg == "on")),
        "wifi_connect" => done(wifi::connect(arg)),
        "bt_power" => done(bluetooth::set_power(arg == "on")),
        "bt_device" => done(bluetooth::device(arg)),
        "volume" => done(audio::set_volume(arg)),
        "mute" => done(audio::toggle_mute()),
        "mic" => done(audio::set_mic(arg)),
        "mic_mute" => done(audio::toggle_mic()),
        "sink" => done(audio::set_sink(arg)),
        "brightness_set" => done(display::set(arg)),
        "media_control" => done(media::control(arg)),
        "focus_set" => done(focus::set(arg)),
        "appearance_set" => done(system::set_appearance(arg)),
        "launch" => done(system::launch(arg)),
        other => Json::obj().with("error", Json::s(format!("llamada desconocida: {other}"))).render(),
    }
}

/// # Safety
/// `name` y `arg` deben ser cadenas C válidas terminadas en NUL (o nulas).
#[no_mangle]
pub unsafe extern "C" fn cc_call(name: *const c_char, arg: *const c_char) -> *mut c_char {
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
/// `p` debe provenir de `cc_call` y no haberse liberado antes.
#[no_mangle]
pub unsafe extern "C" fn cc_free(p: *mut c_char) {
    if !p.is_null() {
        drop(CString::from_raw(p));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn llamada_desconocida() {
        assert!(call("borrar_todo", "").contains("error"));
    }

    #[test]
    fn estado_es_un_objeto_completo() {
        let s = state_json();
        for k in ["\"wifi\"", "\"bluetooth\"", "\"audio\"", "\"brightness\"", "\"media\"", "\"focus\"", "\"launchers\""] {
            assert!(s.contains(k), "{k}");
        }
    }
}
