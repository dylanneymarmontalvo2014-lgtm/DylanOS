# Prototipos del Centro de Control Crimson (React, datos simulados)

Maquetas interactivas para el rediseño del plasmoid `com.dylanos.controlcenter`.
No se envían en la ISO: todos los datos salen de `datos.js` y cada control
solo muestra, en un aviso inferior, el comando real que ejecutaría el plasmoid.

```bash
python3 -m http.server 8765 --bind 127.0.0.1   # desde la raíz del repo
# abrir http://127.0.0.1:8765/apps/dylanos-control-center-app/prototipos/
```

React 18 y Babel se cargan desde cdnjs; no hay build ni `node_modules`.

## Prototipos

- **A · Referencia**: la composición de la imagen de referencia (Wi-Fi en
  pastilla, 2×2 circulares, música, Concentración, Pantalla, Sonido, 4 accesos y
  «Configuración rápida»). Wi-Fi, Bluetooth, Concentración y la salida de audio
  abren hojas de detalle.
- **B · Gaming**: perfiles de DylanOS Configuration, GameMode, métricas
  CPU/GPU/temperatura/FPS, overlay MangoHud y grabación de clips.
- **C · Compacto**: una columna para portátiles: 8 interruptores con etiqueta,
  batería, perfiles de `powerprofilesctl`, bloquear y apagar.

## Sustitución de funciones de Apple

| Referencia (Apple) | DylanOS / Linux | Comando real |
|---|---|---|
| AirDrop | KDE Connect | `kdeconnect-cli` |
| Stage Manager | Mosaico de ventanas (KWin) | `qdbus org.kde.KWin …` |
| Duplicar pantalla | Proyectar pantalla (KScreen) | `kcmshell6 kcm_kscreen` |
| Focus | Concentración: No molestar, Trabajo, Gaming, Dormir | NotificationManager / `dylanos-configuration` |
| AirPlay (salida) | Salida de audio de PipeWire | `pactl set-default-sink` |
| Calculadora | `calculator` (app oficial) | `calculator` |
| Temporizador | Widget Pomodoro | `com.dylanos.widgets.pomodoro` |
| Captura | Spectacle | `spectacle --region` |
| Control Settings | Configuración rápida | `dylanos-configuration` |

## Estilo (análisis de la referencia)

- Panel de vidrio: radio 38 px, relleno granate translúcido, borde crimson
  `#ff5274` al 55 %, línea especular superior blanca y halo rojo abajo a la derecha.
- Tarjetas: radio 30 px o pastilla, degradado blanco 8 %→3 % con tinte crimson,
  borde blanco al 11 %.
- Estado activo: degradado `#ff2a54→#e81740→#ad0a2a` con brillo interior y sombra roja.
- Deslizadores: pista de 8 px hundida, relleno crimson con resplandor y perilla blanca de 38 px.
- Tipografía Inter 600–700 en blanco; secundarios `#B3B3B3`.
- Medidas a escala de la referencia; el panel se reduce con `zoom` (0,62 por defecto)
  y se ajusta al alto de la ventana.
