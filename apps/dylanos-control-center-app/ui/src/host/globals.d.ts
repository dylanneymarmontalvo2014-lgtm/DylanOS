// Globales que aporta el contenedor Qt (ver kPolyfill en shell/main.cpp).
declare function setTimeout(fn: () => void, ms?: number): number
declare function clearTimeout(id: number): void
declare const console: { log(...a: unknown[]): void; warn(...a: unknown[]): void; error(...a: unknown[]): void }
declare function setInterval(fn: () => void, ms?: number): number
declare function clearInterval(id: number): void
