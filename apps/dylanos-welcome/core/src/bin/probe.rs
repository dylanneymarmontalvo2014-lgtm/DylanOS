//! Sonda de línea de comandos: imprime lo mismo que recibe la interfaz.
//! Uso: dylanos-welcome-probe <apps|shortcuts|package|system|state> [arg]

fn main() {
    let mut args = std::env::args().skip(1);
    let name = args.next().unwrap_or_else(|| "system".into());
    let arg = args.next().unwrap_or_default();
    println!("{}", dylanos_welcome_core::call(&name, &arg));
}
