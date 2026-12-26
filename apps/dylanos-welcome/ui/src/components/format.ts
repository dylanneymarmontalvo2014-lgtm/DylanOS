const nf1 = (n: number) => (Math.round(n * 10) / 10).toString().replace('.', ',')

/** Tamaños decimales como los muestra APT (kB = 1000 B). */
export function formatBytes(b: number | null | undefined): string {
  if (b == null) return '—'
  if (b >= 1e9) return `${nf1(b / 1e9)} GB`
  if (b >= 1e6) return `${Math.round(b / 1e6)} MB`
  if (b >= 1e3) return `${Math.round(b / 1e3)} kB`
  return `${b} B`
}
