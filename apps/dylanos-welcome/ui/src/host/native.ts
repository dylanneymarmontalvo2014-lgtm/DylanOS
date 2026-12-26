// Puente con el contenedor Qt (`host`) y con el núcleo Rust.

export interface Host {
  create(id: number, type: string, props: object, handlers: string[]): void
  setProps(id: number, props: object, handlers: string[]): void
  append(parent: number, child: number): void
  insertBefore(parent: number, child: number, before: number): void
  remove(parent: number, child: number): void
  dispose(id: number): void
  setRoot(id: number): void
  commit(): void
  setTimeout(cb: () => void, ms: number, repeat: boolean): number
  clearTimeout(id: number): void
  rust(name: string, arg: string, cbId: number): void
  window(cmd: 'close' | 'minimize' | 'maximize' | 'move'): void
  assets(): string
  log(msg: string): void
}

declare const host: Host
export const nativeHost: Host = host

const pending = new Map<number, (json: string) => void>()
let nextCall = 1

;(globalThis as any).__nativeResult = (id: number, json: string) => {
  const cb = pending.get(id)
  pending.delete(id)
  if (cb) cb(json)
}

/** Llama al núcleo Rust (hilo aparte) y devuelve el JSON ya interpretado. */
export function core<T = unknown>(name: string, arg = ''): Promise<T> {
  return new Promise<T>((resolve, reject) => {
    const id = nextCall++
    pending.set(id, (json) => {
      try {
        const v = JSON.parse(json)
        if (v && typeof v === 'object' && !Array.isArray(v) && 'error' in v) reject(new Error(String(v.error)))
        else resolve(v as T)
      } catch (e) {
        reject(e)
      }
    })
    nativeHost.rust(name, arg, id)
  })
}

export function assetPath(rel: string): string {
  return `${nativeHost.assets()}/${rel}`
}

export const windowCommand = (cmd: 'close' | 'minimize' | 'maximize' | 'move') => nativeHost.window(cmd)
