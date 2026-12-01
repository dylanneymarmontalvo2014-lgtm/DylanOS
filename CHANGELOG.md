# Changelog

Cambios importantes del proyecto, inspirados en el formato Keep a Changelog y versionado semántico.

## [Unreleased]

### Añadido

- Disposición propia de Plasma: barra superior con reloj centrado, dock flotante centrado que se aparta de las ventanas y widgets en el escritorio (tarjeta con hora, fecha, CPU y memoria, y nota de bienvenida).
- Tema global claro **DylanOS Claro** con esquema `DylanOSLight` y fondo claro; el tema global oscuro **DylanOS** pasa a ser el de cuentas nuevas.
- Widget propio **DylanOS: hora y sistema** (`org.dylanos.sistema`).
- Fondo de pantalla como paquete de Plasma con variantes clara y oscura que cambian solas con el esquema de color.
- README visual con banner y paleta derivada de los temas de DylanOS.
- Guías de estado, identidad visual y escritorio, y alcance de pruebas.

### Cambiado

- El esquema de color oscuro `DylanOS` define ahora todos los grupos de Plasma (cabecera, tooltip, complementario y colores de estado), así que paneles y menús ya no mezclan colores de Breeze.
- Se corrige el README para usar rutas de documentación que existen e instrucciones reales de build, pruebas y Docker.
- Se amplía la documentación de arquitectura, instalación, construcción, herramientas, contribución y roadmap para distinguir configuración de validación real.
- Se separa el build manual de artefactos del workflow que publica Releases etiquetadas, evitando dos publicadores para el mismo tag.
- Se retira de la CI por PR el smoke test QEMU que reconstruía la ISO completa; `scripts/test-iso.sh` sigue disponible para pruebas manuales.

## [0.1.0-alpha] - En desarrollo

### Añadido

- Creación del repositorio oficial y estructura inicial.
- Branding, configuración del sistema y listas de paquetes.
- Constructor de ISO, pruebas automatizadas y documentación base.
