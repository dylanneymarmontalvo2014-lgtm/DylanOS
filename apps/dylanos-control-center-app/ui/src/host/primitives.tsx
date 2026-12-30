// Primitivas nativas: lo único que React puede pintar.
import type { ReactNode } from 'react'
import { createElement } from 'react'

type Edge = number | [number, number] | [number, number, number, number]
export interface Anim {
  dur?: number
  delay?: number
  loop?: boolean
  ease?: 'out' | 'inout' | 'linear'
  opacity?: [number, number]
  tx?: [number, number]
  ty?: [number, number]
  scale?: [number, number]
  rot?: [number, number]
  dash?: [number, number]
}

export interface LayoutProps {
  dir?: 'row' | 'column'
  gap?: number
  rowGap?: number
  colGap?: number
  grid?: number
  pad?: Edge
  m?: Edge
  align?: 'start' | 'center' | 'end' | 'stretch'
  self?: 'start' | 'center' | 'end' | 'stretch'
  justify?: 'start' | 'center' | 'end' | 'between'
  wrap?: boolean
  grow?: number
  flex?: number
  shrink?: number
  w?: number
  h?: number
  minW?: number
  minH?: number
  maxW?: number
  maxH?: number
  abs?: boolean
  left?: number
  right?: number
  top?: number
  bottom?: number
  overflow?: 'visible' | 'hidden' | 'scroll'
  display?: 'none'
}

export interface VisualProps {
  bg?: string
  bg2?: string
  grad?: 'v' | 'h' | 'd' | 'radial'
  glowY?: number
  glowR?: number
  radius?: number
  borderW?: number
  borderColor?: string
  shadowBlur?: number
  shadowY?: number
  shadowColor?: string
  specular?: boolean
  specularColor?: string
  /** Filo de la línea especular (por defecto, el crimson de marca); el Centro
   *  de Control lo tiñe con el color de acento elegido en Configuration. */
  specularMid?: string
  opacity?: number
  tx?: number
  ty?: number
  scale?: number
  rot?: number
  transition?: number
  anim?: Anim
  animKey?: string | number
}

export interface EventProps {
  onClick?: () => void
  onEnter?: () => void
  onLeave?: () => void
  onDown?: () => void
  onUp?: () => void
  onKey?: (ev: KeyEvent) => boolean | void
  /** Arrastre con el botón pulsado: posición relativa 0..1 dentro del nodo. */
  onDrag?: (ev: { x: number; y: number; w: number; h: number }) => void
  onDragEnd?: () => void
  focusable?: boolean
  disabled?: boolean
  dragWindow?: boolean
  pointer?: 'none'
}

export interface KeyEvent {
  key: string
  ctrl: boolean
  alt: boolean
  shift: boolean
  meta: boolean
}

export type ViewProps = LayoutProps & VisualProps & EventProps & { children?: ReactNode }

export const View = (props: ViewProps) => createElement('box', props as any)

export interface TextProps extends LayoutProps, VisualProps {
  children?: ReactNode
  size?: number
  weight?: number
  color?: string
  mono?: boolean
  italic?: boolean
  upper?: boolean
  lines?: number
  ellipsis?: boolean
  nowrap?: boolean
  spacing?: number
  lh?: number
  textAlign?: 'left' | 'center' | 'right'
  spans?: { text: string; weight?: number; color?: string; mono?: boolean }[]
}

function flatten(children: ReactNode): string {
  if (children == null || typeof children === 'boolean') return ''
  if (typeof children === 'string' || typeof children === 'number') return String(children)
  if (Array.isArray(children)) return children.map(flatten).join('')
  return ''
}

export const Text = ({ children, ...rest }: TextProps) => createElement('text', { ...rest, text: flatten(children) } as any)

export interface ImageProps extends LayoutProps, VisualProps {
  src?: string
  icon?: string
  iw?: number
  ih?: number
  fit?: 'contain' | 'cover'
  /** Trazado SVG 24×24 que se pinta sobre una baldosa si el icono no existe. */
  fallbackD?: string
}
export const Img = (props: ImageProps) => createElement('image', props as any)

export interface IconProps extends LayoutProps, VisualProps {
  d: string
  size?: number
  color?: string
  strokeW?: number
  vb?: number
  dash?: number
  /** Relleno sólido del trazado; con strokeW 0 no se dibuja contorno. */
  fill?: string
}
export const Glyph = (props: IconProps) => createElement('icon', props as any)

export interface InputProps extends LayoutProps, VisualProps {
  value: string
  placeholder?: string
  placeholderColor?: string
  size?: number
  color?: string
  onChange?: (ev: { value: string }) => void
  disabled?: boolean
}
export const Input = (props: InputProps) => createElement('input', props as any)
