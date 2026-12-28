# Plasmoid DylanOS Active App

ID `com.dylanos.activeapp`. Muestra en negrita el nombre de la ventana activa mediante `TaskManager.TasksModel`; si no hay una ventana activa, muestra «DylanOS». Si una aplicación no publica un nombre, usa su nombre genérico, app id o título visible. Se usa junto al menú de aplicaciones en la barra superior.

Muestra solo el nombre completo de la aplicación activa; la barra superior no tiene botón de atajos. El dock inferior proporciona las tareas (`com.dylanos.dock`).

QML: `contents/ui/main.qml`; metadata: `metadata.json`. Ver [índice de plasmoids](../com.dylanos.search/README.md), [guía del escritorio](../../docs/guia-de-uso.md) y [`test_shell_contract.py`](../../scripts/tests/test_shell_contract.py).
