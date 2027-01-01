<h1 align="center">DylanOS Crimson 1.0</h1>


<p align="center">
	<img src="https://raw.githubusercontent.com/dylanneymarmontalvo2014-lgtm/DylanOS/development/branding/logo.png" alt="Logotipo de DylanOS" width="112">
</p>

<p align="center">
	<strong>Un escritorio Linux con identidad propia.</strong><br>
	Debian 13 · KDE Plasma 6 · Qt 6 · DylanOS Crimson
</p>

<p align="center">
	<a href="docs/install.md">Instalación</a> ·
	<a href="docs/build-hosts.md">Hosts de compilación</a> ·
	<a href="MAINTAINERS.txt">Mantenedores</a> ·
	<a href="docs/architecture.md">Arquitectura</a> ·
	<a href="docs/roadmap.md">Roadmap</a> ·
	<a href="CONTRIBUTING.md">Contribuir</a>
</p>

<p align="center">
	<img src="docs/assets/capturas/desktop.jpg" alt="Escritorio de DylanOS Crimson en la sesión live" width="100%">
</p>

> [!NOTE]
> Las capturas de este README son reales: se tomaron el 30 y el 31 de diciembre de 2026 arrancando la ISO `DylanOS-1.1.0-pre-beta-amd64.iso` en QEMU/KVM (sesión live, 1920×1080). La excepción es la pantalla de acceso, descrita más abajo. Los diseños objetivo, o planos, están en [`previews/`](previews/) e incluyen elementos que todavía no existen en la ISO, como los widgets del escritorio y la barra de menús.

## La experiencia Crimson

DylanOS combina la base de Debian con KDE Plasma y una capa visual propia. El rojo carmesí identifica acciones y detalles; los fondos negros y grises dan profundidad, mientras el blanco y el gris claro mantienen la interfaz legible.

<p align="center">
	<img src="docs/assets/capturas/controlcenter.jpg" alt="Centro de Control de DylanOS abierto desde la barra superior" width="49%">
	<img src="docs/assets/capturas/login.jpg" alt="Pantalla de acceso de DylanOS Login Manager" width="49%">
</p>

## Aplicaciones DylanOS

El proyecto reúne aplicaciones y herramientas propias alrededor de tareas cotidianas del escritorio:

- **Workspace**: bienvenida, archivos, notas, desarrollo, monitor y ajustes ([guía](apps/workspace/README.md)).
- **Spotlight**: lanzador y búsqueda de aplicaciones/proyectos ([estado y límites](apps/dylanos-spotlight/README.md)).
- **DylanOS Explorer**, **Store**, **App Center**, **Calculator** y widgets tienen [documentación de uso y estado](docs/guia-de-uso.md).
- **DylanOS Explorer**: gestor de archivos nativo basado en KIO.
- **DylanOS Store**: catálogo, instalación y actualización de software.
- **App Center**: acceso a las aplicaciones instaladas.
- **Spotlight**: búsqueda rápida.
- **Calculator**: calculadora de escritorio Qt.
- **DylanOS Browser**: fork de Zen/Gecko en cimentación; aún no tiene binario para uso diario y no se compila ni empaqueta en la ISO.
- **DylanOS Process**: monitor real de procesos y recursos del sistema.

<p align="center">
	<img src="docs/assets/capturas/explorer.jpg" alt="DylanOS Explorer en la carpeta personal" width="49%">
	<img src="docs/assets/capturas/store.jpg" alt="DylanOS Store en la página de inicio" width="49%">
</p>
<p align="center">
	<img src="docs/assets/capturas/configuration.jpg" alt="DylanOS Configuration en la página Sistema" width="49%">
	<img src="docs/assets/capturas/process.jpg" alt="DylanOS Process con la lista de procesos" width="49%">
</p>
<p align="center">
	<img src="docs/assets/capturas/appcenter.jpg" alt="DylanOS App Center con las aplicaciones instaladas" width="49%">
	<img src="docs/assets/capturas/spotlight.jpg" alt="DylanOS Spotlight buscando aplicaciones" width="49%">
</p>
<p align="center">
	<img src="docs/assets/capturas/welcome.jpg" alt="DylanOS Welcome en su primera pantalla" width="49%">
	<img src="docs/assets/capturas/console.jpg" alt="DylanOS Console con el resumen de Neofetch" width="49%">
</p>
<p align="center">
	<img src="docs/assets/capturas/calculator.jpg" alt="Calculadora de DylanOS" width="49%">
</p>

La Store, DylanOS Console y la Calculadora se capturaron de nuevo con la ISO regenerada el 31 de diciembre, que ya incluye sus arreglos: la Store trae sus bibliotecas, Neofetch sale completo y la Calculadora responde al teclado. La pantalla de acceso se capturó el 1 de enero de 2027 con el greeter real y las bibliotecas de esa ISO (QtWebEngine 6.8, a 1920×1080), pero sin arrancar una ISO nueva: muestra los cambios de `development` que esa ISO todavía no trae, como las siete tarjetas del prototipo y el clima real de la zona horaria. La primera vez que se abre la Store tras arrancar la sesión live, la ventana deja de responder y el catálogo queda vacío; al cerrarla y abrirla de nuevo carga con normalidad. Para conocer el estado de cada aplicación, consulta su código y la [guía de arquitectura](docs/architecture.md).

## Paleta oficial

La paleta se mantiene en [`branding/colors/dylanos.conf`](branding/colors/dylanos.conf) y guía los recursos gráficos del sistema.

<p align="center">
	<img src="https://raw.githubusercontent.com/dylanneymarmontalvo2014-lgtm/DylanOS/development/docs/assets/crimson-palette.svg" alt="Paleta DylanOS: Crimson #DC143C, Black #0A0A0A, White #FFFFFF, Gray #1A1A1A y Light Gray #B3B3B3" width="100%">
</p>

| Color | HEX | Aplicación |
|---|---|---|
| DylanOS Crimson | `#DC143C` | Acentos, acciones e identidad |
| DylanOS Black | `#0A0A0A` | Fondos profundos |
| DylanOS White | `#FFFFFF` | Texto y contraste |
| DylanOS Gray | `#1A1A1A` | Paneles y superficies |
| DylanOS Light Gray | `#B3B3B3` | Texto secundario y detalles |

## Componentes del sistema

| Ruta | Propósito |
|---|---|
| `apps/` | Aplicaciones de DylanOS |
| `branding/` | Logo, colores, iconos y fondos |
| `configs/` | Ajustes del sistema y del entorno de usuario |
| `installer/` | Componentes del instalador |
| `packages/` | Selección de paquetes del sistema |
| `scripts/` | Construcción, staging y comprobaciones |
| `themes/` | Temas de Plasma, SDDM, GRUB, GTK y Plymouth |
| `previews/` | Capturas y referencias del diseño objetivo |

## Construir y probar

La construcción integra [Linux Zen](https://github.com/zen-kernel/zen-kernel/releases/tag/v7.3.10-zen1) desde su versión y commit fijados en `scripts/lib/linux-zen.sh`. Compila el kernel oficial en el chroot Debian, genera e instala su paquete .deb y exige que la ISO arranque con su imagen e initramfs. No se modifican los kernels del host ni se guarda el código fuente en la raíz del repositorio. Debian conserva su kernel como recuperación. La primera compilación requiere espacio, memoria y tiempo adicionales; `--resume` reutiliza el Zen ya instalado. Se necesita validar la ISO en QEMU y hardware real antes de publicarla. El kernel personalizado no lleva una firma Secure Boot de Debian: el arranque seguro necesita firma y enrolamiento propios.

Desde la raíz del repositorio ejecuta `bash init.sh`. Detecta el sistema: en Debian/Ubuntu amd64 instala dependencias nativas y prepara `.venv`; en otras distribuciones Linux amd64 usa Docker. Acepta el plugin `docker compose` y `docker-compose` v2 standalone (no Compose v1). Si falta Docker o Compose, intenta instalarlos y arrancar el servicio automáticamente en Arch, Fedora/RHEL, openSUSE y Alpine; en otras distribuciones Docker debe estar instalado. Consulta la [matriz de hosts de compilación](docs/build-hosts.md) para conocer los requisitos. Antes de instalar paquetes, iniciar el daemon o construir la imagen, muestra lo que hará y pide confirmación. Si respondes que no, no hace cambios.

```bash
bash init.sh
```

Después de preparar las dependencias nativas en Debian/Ubuntu, ejecuta:

```bash
make check PYTHON=.venv/bin/python
make build
make iso
make test-iso
```

`make` sin argumentos muestra la ayuda. `make build PROFILE=minimal` construye el perfil base; el perfil predeterminado es `development`. Para continuar un chroot existente usa `make build RESUME=1`. `make qemu-test` ejecuta la prueba de arranque en QEMU sobre una ISO ya creada. También puedes invocar los scripts de `scripts/` directamente.

### Construir con Docker

También puedes usar el entorno de construcción incluido. Requiere Docker Engine y Compose v2 en un host Linux amd64, además de al menos 25 GB libres. El contenedor del builder usa modo privilegiado para permitir los namespaces y montajes del chroot; ejecútalo solo con código de confianza.

```bash
docker compose build builder
docker compose run --rm builder make check
docker compose run --rm builder make build
docker compose run --rm builder make iso test-iso
# Si Compose v2 está instalado como binario standalone, reemplaza "docker compose" por "docker-compose".
```

Para el perfil base usa `docker compose run --rm builder make build PROFILE=minimal`; para continuar un chroot existente, agrega `RESUME=1`. La ISO queda en la raíz del repositorio. Los archivos generados pueden quedar propiedad de `root`. Si tu usuario no tiene acceso al daemon, antepone `sudo` a los comandos `docker compose`. La prueba gráfica de QEMU se ejecuta en el host, con QEMU instalado, usando `make qemu-test`.

Para la configuración de desarrollo, los criterios de prueba y las precauciones antes de instalar, sigue la [guía de instalación y QA](docs/install.md). Una prueba automatizada correcta no sustituye la validación de arranque e instalación en una máquina virtual.

## Documentación

- [Instalación y QA](docs/install.md)
- [Guía de uso y estado de las funciones](docs/guia-de-uso.md)
- [Índice completo de documentación](docs/README.md)
- [Optimización del sistema e ISO](docs/optimization.md)
- [Arquitectura](docs/architecture.md)
- [Roadmap](docs/roadmap.md)
- [Branding](branding/README.md)
- [Licencias de recursos](docs/licenses/assets.md)
- [Índice de documentación](docs/README.md)
- [Contribuir](CONTRIBUTING.md)

Los informes y auditorías fechados en `docs/` se conservan como contexto histórico; consulta las guías anteriores para el estado vigente.

## Contribuir

Las contribuciones son bienvenidas. Lee [`CONTRIBUTING.md`](CONTRIBUTING.md), mantén los cambios enfocados y describe las pruebas realizadas.

## Licencia

El código de DylanOS se distribuye bajo la [GNU General Public License v3.0 o posterior](LICENSE), salvo que un archivo o recurso indique expresamente otra licencia.
