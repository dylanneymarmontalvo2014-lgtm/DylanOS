// Datos simulados del prototipo. En el plasmoid real cada valor sale de
// nmcli, BluezQt, PowerDevil, pactl, MPRIS, NotificationManager y
// dylanos-configuration (ver README del control center).
window.DATOS = {
  fecha: "Lun 28 dic",
  hora: "9:41",
  espacios: [1, 2, 3, 4],
  wifi: {
    activo: true,
    red: "DylanNet",
    redes: [
      { ssid: "DylanNet", senal: 4, segura: true, conectada: true },
      { ssid: "Crimson-5G", senal: 3, segura: true },
      { ssid: "Casa_Montalvo", senal: 2, segura: true },
      { ssid: "Cafetería libre", senal: 1, segura: false },
    ],
  },
  bluetooth: {
    activo: true,
    dispositivos: [
      { nombre: "Auriculares DX-200", tipo: "audio", conectado: true, bateria: 82 },
      { nombre: "Teclado K3", tipo: "teclado", conectado: true, bateria: 54 },
      { nombre: "Mando Crimson", tipo: "mando", conectado: false },
    ],
  },
  kdeconnect: false,
  mosaico: false,
  proyectar: false,
  musica: {
    titulo: "DylanOS",
    artista: "DylanOS Project",
    reproductor: "Elisa",
    reproduciendo: false,
    duracion: 214,
    posicion: 71,
  },
  concentracion: {
    activo: "ninguno",
    modos: [
      { id: "nomolestar", nombre: "No molestar", detalle: "Silencia todas las notificaciones" },
      { id: "trabajo", nombre: "Trabajo", detalle: "Solo apps de desarrollo y correo" },
      { id: "gaming", nombre: "Gaming", detalle: "Perfil Competitive · sin avisos" },
      { id: "dormir", nombre: "Dormir", detalle: "Luz nocturna + No molestar hasta 7:00" },
    ],
  },
  brillo: 78,
  luzNocturna: false,
  volumen: 62,
  silencio: false,
  microfono: 45,
  salidas: [
    { id: "altavoces", nombre: "Altavoces internos", tipo: "altavoz" },
    { id: "dx200", nombre: "Auriculares DX-200", tipo: "auriculares" },
    { id: "hdmi", nombre: "Monitor LG · HDMI", tipo: "monitor" },
  ],
  salidaActiva: "altavoces",
  modoOscuro: true,
  bateria: { nivel: 87, cargando: false, restante: "5 h 12 min" },
  perfilEnergia: "equilibrado",
  gaming: {
    perfil: "balanced",
    perfiles: [
      { id: "balanced", nombre: "Balanced" },
      { id: "performance", nombre: "Performance" },
      { id: "competitive", nombre: "Competitive" },
      { id: "streaming", nombre: "Streaming" },
      { id: "emulation", nombre: "Emulation" },
    ],
    cpu: 34, gpu: 21, temp: 58, fps: 144, gamemode: false,
  },
  notificaciones: [
    { app: "DylanOS Store", texto: "3 actualizaciones disponibles", hace: "5 min" },
    { app: "KDE Connect", texto: "Pixel de Dylan: batería al 20 %", hace: "18 min" },
  ],
};
