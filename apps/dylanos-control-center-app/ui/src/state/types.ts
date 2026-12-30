// Forma del JSON que devuelve el núcleo Rust (`state`).
export interface Network { ssid: string; signal: number; secure: boolean; active: boolean }
export interface Wifi { available: boolean; enabled?: boolean; ssid?: string | null; networks?: Network[] }
export interface BtDevice { mac: string; name: string; kind: string; connected: boolean; battery: number | null }
export interface Bluetooth { available: boolean; powered?: boolean; devices?: BtDevice[] }
export interface Sink { name: string; description: string; kind: string }
export interface Audio {
  available: boolean; volume?: number; muted?: boolean; sink?: string; sinks?: Sink[]
  mic?: number | null; micMuted?: boolean
}
export interface Brightness { available: boolean; percent?: number; backend?: string }
export interface Media { available: boolean; playing?: boolean; title?: string; artist?: string; art?: string | null; player?: string }
export interface Focus { available: boolean; active: boolean; until: string | null }
export interface Appearance { available: boolean; dark: boolean; scheme: string | null; accent: string }
export interface KdeConnect { available: boolean; devices?: string[] }
export type LauncherId =
  | 'calculadora' | 'pomodoro' | 'captura' | 'kdeconnect' | 'configuracion' | 'red' | 'bluetooth'
  | 'sonido' | 'pantalla' | 'notificaciones' | 'personalizacion' | 'mosaico'

export interface State {
  wifi: Wifi
  bluetooth: Bluetooth
  audio: Audio
  brightness: Brightness
  media: Media
  focus: Focus
  appearance: Appearance
  kdeconnect: KdeConnect
  launchers: Partial<Record<LauncherId, boolean>>
}

export const emptyState: State = {
  wifi: { available: false },
  bluetooth: { available: false },
  audio: { available: false },
  brightness: { available: false },
  media: { available: false },
  focus: { available: false, active: false, until: null },
  appearance: { available: false, dark: true, scheme: null, accent: '#dc143c' },
  kdeconnect: { available: false },
  launchers: {},
}
