import type { PackageDef } from './types'

// Texto editorial. Los componentes citan paquetes reales de packages/{iot,gaming,development};
// los conteos y tamaños salen de dpkg y apt-get -s en tiempo de ejecución.
export const packageDefs: PackageDef[] = [
  {
    id: 'iot',
    name: 'IoT Package',
    tagline: 'Electrónica, firmware y domótica',
    icon: 'chip',
    description: 'Herramientas para programar microcontroladores, depurar buses y conectar dispositivos por MQTT.',
    highlights: ['Firmware y depuración', 'MQTT y domótica', 'Serie, I²C, CAN y GPIO'],
    components: [
      { name: 'Arduino y AVR', detail: 'arduino, gcc-avr, avrdude' },
      { name: 'ESP y STM32', detail: 'esptool, stm32flash, OpenOCD' },
      { name: 'MQTT', detail: 'Mosquitto (servicio desactivado), paho-mqtt' },
      { name: 'Buses y GPIO', detail: 'can-utils, i2c-tools, gpiod' },
      { name: 'Consolas serie', detail: 'Minicom, Tio, picocom' },
      { name: 'Analizador lógico', detail: 'sigrok-cli, PulseView' },
    ],
    profiles: ['Home Automation', 'IoT Development', 'Embedded Systems', 'Electronics Design', 'Robotics Engineering'],
  },
  {
    id: 'gaming',
    name: 'Gaming Package',
    tagline: 'Juegos, rendimiento y streaming',
    icon: 'gamepad',
    description: 'Plataformas de juego, compatibilidad con Windows y herramientas para medir y ajustar el rendimiento.',
    highlights: ['Steam y Lutris', 'Wine y DXVK', 'MangoHud y GameMode'],
    components: [
      { name: 'Plataformas', detail: 'Steam, Lutris' },
      { name: 'Compatibilidad', detail: 'Wine, Winetricks, DXVK, VKD3D' },
      { name: 'Rendimiento', detail: 'GameMode, MangoHud, GOverlay, CoreCtrl' },
      { name: 'Emulación', detail: 'RetroArch, Dolphin Emulator' },
      { name: 'Streaming', detail: 'OBS Studio' },
      { name: 'Gráficos', detail: 'Mesa Vulkan, vulkan-tools' },
    ],
    profiles: ['Balanced', 'Performance', 'Competitive', 'Streaming', 'Emulation'],
  },
  {
    id: 'development',
    name: 'Development Package',
    tagline: 'Código, compilación y contenedores',
    icon: 'code',
    description: 'Un entorno de desarrollo completo: editor, toolchains, lenguajes y contenedores sin root.',
    highlights: ['Visual Studio Code', 'C/C++, Python y Node.js', 'Podman sin root'],
    components: [
      { name: 'Editor', detail: 'Visual Studio Code (repo oficial)' },
      { name: 'Control de versiones', detail: 'git, openssh-client' },
      { name: 'C y C++', detail: 'build-essential, cmake, ninja, gdb' },
      { name: 'Lenguajes', detail: 'Python 3 con venv y pip, Node.js y npm' },
      { name: 'Contenedores', detail: 'Podman, uidmap, fuse-overlayfs' },
      { name: 'Utilidades', detail: 'jq, ripgrep, shellcheck, curl' },
    ],
  },
]
