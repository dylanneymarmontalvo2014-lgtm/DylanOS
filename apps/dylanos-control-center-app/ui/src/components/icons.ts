// Iconos 24×24: trazos (stroke) o sólidos (fill), en el lenguaje de los prototipos.
const circle = (cx: number, cy: number, r: number) =>
  `M${cx - r} ${cy}a${r} ${r} 0 1 0 ${2 * r} 0a${r} ${r} 0 1 0 ${-2 * r} 0z`
const rect = (x: number, y: number, w: number, h: number, r: number) =>
  `M${x + r} ${y}h${w - 2 * r}a${r} ${r} 0 0 1 ${r} ${r}v${h - 2 * r}a${r} ${r} 0 0 1 ${-r} ${r}h${-(w - 2 * r)}a${r} ${r} 0 0 1 ${-r} ${-r}v${-(h - 2 * r)}a${r} ${r} 0 0 1 ${r} ${-r}z`

export const stroke = {
  wifi: 'M2 8.8a15 15 0 0 1 20 0M5 12.6a10 10 0 0 1 14 0M8.5 16.3a5 5 0 0 1 7 0M12 19.6h.01',
  wifiOff: 'M3 3l18 18M8.5 16.3a5 5 0 0 1 7 0M5 12.6a10 10 0 0 1 5.2-2.8M2 8.8a15 15 0 0 1 4.2-2.6M13.8 9.8A10 10 0 0 1 19 12.6M12 19.6h.01',
  bluetooth: 'M7 7l10 10-5 5V2l5 5L7 17',
  kdeconnect: rect(7, 2.5, 10, 19, 2.5) + 'M11 18.5h2M3 9.5a5 5 0 0 1 0 5M21 9.5a5 5 0 0 0 0 5',
  mosaico: rect(3, 3, 8, 18, 2) + rect(13, 3, 8, 8, 2) + rect(13, 13, 8, 8, 2),
  proyectar: rect(2, 4, 14, 10, 2) + rect(8, 10, 14, 10, 2),
  chevron: 'M9 6l6 6-6 6',
  atras: 'M15 6l-6 6 6 6',
  sol: circle(12, 12, 4) + 'M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4',
  solPeq: circle(12, 12, 3) + 'M12 4v1.5M12 18.5V20M6.3 6.3l1 1M16.7 16.7l1 1M4 12h1.5M18.5 12H20M6.3 17.7l1-1M16.7 7.3l1-1',
  ondas: 'M15.5 9a4 4 0 0 1 0 6M18.5 6.5a7.5 7.5 0 0 1 0 11',
  silencioX: 'M16 9.5l5 5M21 9.5l-5 5',
  salida: 'M6 17a8 8 0 1 1 12 0M8.8 14.5a4 4 0 1 1 6.4 0',
  auriculares: 'M4 15v-3a8 8 0 0 1 16 0v3' + rect(3, 14, 4, 7, 1.5) + rect(17, 14, 4, 7, 1.5),
  monitor: rect(2.5, 4, 19, 13, 2) + 'M8 21h8M12 17v4',
  calculadora: rect(5, 2.5, 14, 19, 3) + rect(8, 5.5, 8, 4, 1) + 'M8.5 13h.01M12 13h.01M15.5 13h.01M8.5 16.5h.01M12 16.5h.01M15.5 16.5h.01',
  temporizador: circle(12, 13.5, 8) + 'M12 13.5l3-3.5M10 2.5h4',
  captura: 'M3 8V6a3 3 0 0 1 3-3h2M16 3h2a3 3 0 0 1 3 3v2M21 16v2a3 3 0 0 1-3 3h-2M8 21H6a3 3 0 0 1-3-3v-2' + rect(7, 8.5, 10, 8, 2) + circle(12, 12.5, 2),
  engranaje: circle(12, 12, 6.5) + 'M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1',
  candado: rect(5, 11, 14, 10, 2.5) + 'M8 11V8a4 4 0 0 1 8 0v3',
  check: 'M5 12.5l4.5 4.5L19 7.5',
  teclado: rect(2, 6, 20, 12, 2.5) + 'M6 10h.01M10 10h.01M14 10h.01M18 10h.01M7 14h10',
  raton: rect(6, 3, 12, 18, 6) + 'M12 7v3',
  telefono: rect(7, 2.5, 10, 19, 2.5) + 'M11 18.5h2',
  mando: 'M6.5 7h11A4.5 4.5 0 0 1 22 11.5l.5 4.5a2.5 2.5 0 0 1-4.3 2l-2.2-2.5H8l-2.2 2.5A2.5 2.5 0 0 1 1.5 16L2 11.5A4.5 4.5 0 0 1 6.5 7zM7 10v3M5.5 11.5h3',
  dispositivo: rect(4, 4, 16, 16, 4) + circle(12, 12, 3),
  microfono: rect(9, 3, 6, 11, 3) + 'M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21',
  nota: 'M9 18V5l11-2v13' + circle(6, 18, 3) + circle(17, 16, 3),
  reloj: circle(12, 12, 9) + 'M12 7v5l3 2',
  aro: circle(12, 12, 9),
}

export const solid = {
  luna: 'M20 14.5A8.5 8.5 0 1 1 9.5 4a7 7 0 0 0 10.5 10.5z',
  altavoz: 'M4 9.5h3.5L12 5.5v13l-4.5-4H4z',
  contraste: 'M12 3a9 9 0 0 0 0 18z',
  anterior: 'M11 6L3 12l8 6zM21 6l-8 6 8 6z',
  siguiente: 'M3 6l8 6-8 6zM13 6l8 6-8 6z',
  play: 'M7 4.5l13 7.5-13 7.5z',
  pausa: rect(6, 4.5, 4.2, 15, 1.2) + rect(13.8, 4.5, 4.2, 15, 1.2),
  triangulo: 'M12 14l4 6H8z',
  punto: circle(12, 12, 3),
}

export type StrokeIcon = keyof typeof stroke
export type SolidIcon = keyof typeof solid
