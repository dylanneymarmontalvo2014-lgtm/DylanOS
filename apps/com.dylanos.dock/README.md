# DylanOS Dock (`com.dylanos.dock`)

Dock inferior de Plasma 6. El panel flotante centrado usa la superficie translúcida del tema y el desenfoque de KWin. El vidrio usa un tinte negro en el tema oscuro y blanco en el claro, con un filo carmesí. El dock ajusta su ancho al contenido y a la pantalla. Los perfiles nuevos lo reciben desde el [layout de DylanOS](../../themes/lookandfeel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js).

El orden inicial es Explorer, Firefox ESR, VS Code, Console, App Center, Store, Configuration y Calculator. El separador precede a la papelera, que abre `trash:/` en DylanOS Explorer. Plasma agrupa las ventanas de una aplicación en el mismo icono.

El cursor controla una campana de magnificación cosenoidal continua a lo largo de la fila. Los iconos pasan de 62 a 90 px en el centro de su celda, se elevan conservando la base y sus vecinos reciben una ampliación menor. Las celdas se mantienen estables para evitar saltos de hitboxes o relayout. La ampliación entra y sale en 150 ms y sigue la preferencia de animación de Plasma. La superficie usa vidrio con tinte carmesí, borde especular y reflejo interior, con blur del tema nativo de Plasma/KWin y sin shaders adicionales. Tamaños, espaciado, opacidad y los lanzadores se guardan por instancia del dock.
