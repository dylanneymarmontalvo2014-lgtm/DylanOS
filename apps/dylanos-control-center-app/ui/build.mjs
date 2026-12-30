// Empaqueta React + la app en un único script ES2016 para QJSEngine (V4 de Qt).
import { build } from 'esbuild'

await build({
  entryPoints: ['src/main.tsx'],
  bundle: true,
  format: 'iife',
  target: 'es2016',
  minify: true,
  legalComments: 'none',
  jsx: 'automatic',
  define: { 'process.env.NODE_ENV': '"production"' },
  outfile: 'dist/control-center.js',
  logLevel: 'info',
})
