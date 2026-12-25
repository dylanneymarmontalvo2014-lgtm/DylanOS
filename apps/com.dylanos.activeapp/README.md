# Plasmoid DylanOS Active App

ID `com.dylanos.activeapp`. Muestra en negrita el nombre de la ventana activa mediante `TaskManager.TasksModel`; si no hay una ventana activa, muestra «DylanOS». Si una aplicación no publica un nombre, usa su nombre genérico, app id o título visible. Se usa junto al menú de aplicaciones en la barra superior.

El botón «Atajos» ofrece configuración, descargas, complementos y configuración avanzada para Firefox y DylanOS Browser mediante sus páginas internas. También muestra secciones de DylanOS Configuration y ubicaciones de Explorer cuando esas aplicaciones están enfocadas. En las demás ofrece acciones reales de la ventana (nueva ventana, minimizar, maximizar, mantener encima y cerrar), con las capacidades no disponibles desactivadas. En el escritorio abre Configuration o Explorer. El dock inferior proporciona las tareas (`com.dylanos.dock`).

QML: `contents/ui/main.qml`; metadata: `metadata.json`. Ver [índice de plasmoids](../com.dylanos.search/README.md), [guía del escritorio](../../docs/guia-de-uso.md) y [`test_shell_contract.py`](../../scripts/tests/test_shell_contract.py).
