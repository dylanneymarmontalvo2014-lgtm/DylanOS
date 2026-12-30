//! Diagnóstico: `dylanos-control-center-probe [llamada] [argumento]` imprime el JSON.
fn main() {
    let mut args = std::env::args().skip(1);
    let name = args.next().unwrap_or_else(|| "state".into());
    let arg = args.next().unwrap_or_default();
    println!("{}", dylanos_control_center_core::call(&name, &arg));
}
