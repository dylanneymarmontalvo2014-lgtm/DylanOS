// Iconos de trazo propios (24×24) para no depender de paquetes externos.
const trazo = { fill: "none", stroke: "currentColor", strokeWidth: 2, strokeLinecap: "round", strokeLinejoin: "round" };

function Icono({ nombre, tam = 24, grosor = 2, ...resto }) {
  const p = ICONOS[nombre];
  return (
    <svg width={tam} height={tam} viewBox="0 0 24 24" {...trazo} strokeWidth={grosor} aria-hidden="true" {...resto}>
      {p}
    </svg>
  );
}

const ICONOS = {
  wifi: <><path d="M2 8.8a15 15 0 0 1 20 0" /><path d="M5 12.6a10 10 0 0 1 14 0" /><path d="M8.5 16.3a5 5 0 0 1 7 0" /><circle cx="12" cy="19.6" r="1.1" fill="currentColor" /></>,
  wifiOff: <><path d="M2 2l20 20" /><path d="M8.5 16.3a5 5 0 0 1 7 0" /><path d="M5 12.6a10 10 0 0 1 5.2-2.8" /><path d="M2 8.8a15 15 0 0 1 4.2-2.6" /><path d="M13.8 9.8A10 10 0 0 1 19 12.6" /><circle cx="12" cy="19.6" r="1.1" fill="currentColor" /></>,
  bluetooth: <path d="M7 7l10 10-5 5V2l5 5L7 17" />,
  kdeconnect: <><rect x="7" y="2.5" width="10" height="19" rx="2.5" /><path d="M11 18.5h2" /><path d="M2 9a6 6 0 0 1 0 6" opacity=".7" /><path d="M22 9a6 6 0 0 0 0 6" opacity=".7" /></>,
  mosaico: <><rect x="3" y="3" width="8" height="18" rx="2" /><rect x="13" y="3" width="8" height="8" rx="2" /><rect x="13" y="13" width="8" height="8" rx="2" /></>,
  proyectar: <><rect x="2" y="4" width="15" height="11" rx="2" /><rect x="8" y="9" width="14" height="11" rx="2" fill="rgba(0,0,0,.35)" /></>,
  luna: <path d="M20 14.5A8.5 8.5 0 1 1 9.5 4a7 7 0 0 0 10.5 10.5z" fill="currentColor" stroke="none" />,
  chevron: <path d="M9 6l6 6-6 6" />,
  atras: <path d="M15 6l-6 6 6 6" />,
  sol: <><circle cx="12" cy="12" r="4" /><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4" /></>,
  solPeq: <><circle cx="12" cy="12" r="3" /><path d="M12 4v1.5M12 18.5V20M6.3 6.3l1 1M16.7 16.7l1 1M4 12h1.5M18.5 12H20M6.3 17.7l1-1M16.7 7.3l1-1" /></>,
  altavoz: <><path d="M4 9.5h3.5L12 5.5v13l-4.5-4H4z" fill="currentColor" /><path d="M15.5 9a4 4 0 0 1 0 6" /><path d="M18.5 6.5a7.5 7.5 0 0 1 0 11" /></>,
  altavozBajo: <path d="M6 9.5h3.5L14 5.5v13l-4.5-4H6z" fill="currentColor" />,
  silencio: <><path d="M4 9.5h3.5L12 5.5v13l-4.5-4H4z" fill="currentColor" /><path d="M16 9.5l5 5M21 9.5l-5 5" /></>,
  salida: <><path d="M6 17a8 8 0 1 1 12 0" /><path d="M8.8 14.5a4 4 0 1 1 6.4 0" /><path d="M12 14l4 6H8z" fill="currentColor" stroke="none" /></>,
  auriculares: <><path d="M4 15v-3a8 8 0 0 1 16 0v3" /><rect x="3" y="14" width="4" height="7" rx="1.5" /><rect x="17" y="14" width="4" height="7" rx="1.5" /></>,
  monitor: <><rect x="2.5" y="4" width="19" height="13" rx="2" /><path d="M8 21h8M12 17v4" /></>,
  contraste: <><circle cx="12" cy="12" r="9" /><path d="M12 3a9 9 0 0 0 0 18z" fill="currentColor" /></>,
  calculadora: <><rect x="5" y="2.5" width="14" height="19" rx="3" /><rect x="8" y="5.5" width="8" height="4" rx="1" /><path d="M8.5 13h.01M12 13h.01M15.5 13h.01M8.5 16.5h.01M12 16.5h.01M15.5 16.5h.01M8.5 19h.01M12 19h.01M15.5 19h.01" strokeWidth="2.6" /></>,
  temporizador: <><circle cx="12" cy="13.5" r="8" /><path d="M12 13.5l3-3.5" /><path d="M10 2.5h4" /></>,
  captura: <><path d="M3 8V6a3 3 0 0 1 3-3h2M16 3h2a3 3 0 0 1 3 3v2M21 16v2a3 3 0 0 1-3 3h-2M8 21H6a3 3 0 0 1-3-3v-2" /><rect x="7" y="8.5" width="10" height="8" rx="2" /><circle cx="12" cy="12.5" r="2" /></>,
  engranaje: <><circle cx="12" cy="12" r="3" fill="currentColor" stroke="none" /><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1" strokeWidth="3" /><circle cx="12" cy="12" r="6" /></>,
  anterior: <><path d="M11 6L3 12l8 6z" fill="currentColor" stroke="none" /><path d="M21 6l-8 6 8 6z" fill="currentColor" stroke="none" /></>,
  siguiente: <><path d="M3 6l8 6-8 6z" fill="currentColor" stroke="none" /><path d="M13 6l8 6-8 6z" fill="currentColor" stroke="none" /></>,
  play: <path d="M7 4.5l13 7.5-13 7.5z" fill="currentColor" stroke="none" />,
  pausa: <><rect x="6" y="4.5" width="4.2" height="15" rx="1.2" fill="currentColor" stroke="none" /><rect x="13.8" y="4.5" width="4.2" height="15" rx="1.2" fill="currentColor" stroke="none" /></>,
  buscar: <><circle cx="10.5" cy="10.5" r="6.5" /><path d="M20 20l-4.8-4.8" /></>,
  escudo: <><path d="M12 2.5l8 3v6c0 5-3.5 8.5-8 10-4.5-1.5-8-5-8-10v-6z" /><path d="M8.5 12l2.5 2.5 4.5-5" /></>,
  conmutador: <><rect x="3" y="4" width="18" height="7" rx="3.5" /><rect x="3" y="13" width="18" height="7" rx="3.5" /><circle cx="16.5" cy="7.5" r="1.6" fill="currentColor" /><circle cx="7.5" cy="16.5" r="1.6" fill="currentColor" /></>,
  bateria: <><rect x="2.5" y="7" width="17" height="10" rx="2.5" /><path d="M22 10.5v3" /></>,
  candado: <><rect x="5" y="11" width="14" height="10" rx="2.5" /><path d="M8 11V8a4 4 0 0 1 8 0v3" /></>,
  check: <path d="M5 12.5l4.5 4.5L19 7.5" />,
  mando: <><path d="M6.5 7h11A4.5 4.5 0 0 1 22 11.5l.5 4.5a2.5 2.5 0 0 1-4.3 2l-2.2-2.5H8l-2.2 2.5A2.5 2.5 0 0 1 1.5 16L2 11.5A4.5 4.5 0 0 1 6.5 7z" /><path d="M7 10v3M5.5 11.5h3" /><circle cx="16.5" cy="10.5" r=".6" fill="currentColor" /><circle cx="18" cy="12.5" r=".6" fill="currentColor" /></>,
  teclado: <><rect x="2" y="6" width="20" height="12" rx="2.5" /><path d="M6 10h.01M10 10h.01M14 10h.01M18 10h.01M7 14h10" strokeWidth="2.2" /></>,
  rayo: <path d="M13 2L4 14h7l-1 8 9-12h-7z" fill="currentColor" stroke="none" />,
  hoja: <><path d="M5 19c0-9 6-14 15-14 0 9-5 15-14 15" /><path d="M5 19l8-8" /></>,
  cohete: <><path d="M12 15l-3-3c1.5-5 5-8.5 11-9-.5 6-4 9.5-8 12z" /><path d="M9 12l-4 .5L3 15l4 1M12 15l-.5 4L9 21l-1-4" /><circle cx="15" cy="9" r="1.3" /></>,
  apagar: <><path d="M12 3v8" /><path d="M6.4 6.6a8 8 0 1 0 11.2 0" /></>,
  bloquear: <><rect x="5" y="11" width="14" height="10" rx="2.5" /><path d="M8 11V8a4 4 0 0 1 8 0v3" /></>,
  ojo: <><path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z" /><circle cx="12" cy="12" r="3" /></>,
  campana: <><path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15z" /><path d="M10 21h4" /></>,
  microfono: <><rect x="9" y="3" width="6" height="11" rx="3" /><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21" /></>,
};

window.Icono = Icono;
