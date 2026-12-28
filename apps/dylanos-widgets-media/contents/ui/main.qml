pragma ComponentBehavior: Bound
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import "lib/WidgetTokens.js" as Tokens

PlasmoidItem {
    id: root
    readonly property var supportedSizes: [Tokens.mediumWide, Tokens.large]
    readonly property string defaultSize: Tokens.mediumWide
    property var snapshot: ({})
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    function request(action) {
        reader.connectSource("/usr/lib/dylanos/dylanos-widget-snapshot " + action);
    }
    Timer {
        interval: 5000
        running: !root.snapshot.live
        repeat: true
        triggeredOnStart: true
        onTriggered: root.request("media")
    }
    P5Support.DataSource {
        id: reader
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            try {
                root.snapshot = JSON.parse(data.stdout || "{}");
            } catch (e) {
                root.snapshot = {};
            }
        }
    }
    fullRepresentation: Item {
        id: caja
        // Geometría exacta de la referencia (ver contents/config/main.xml).
        readonly property var diseno: String(Plasmoid.configuration.designRect || "").split(",").map(Number)
        readonly property bool fija: diseno.length === 6 && diseno[2] > 0 && diseno[3] > 0
            && Math.abs(width - diseno[4]) <= 1 && Math.abs(height - diseno[5]) <= 1
        implicitWidth: cara.implicitWidth
        implicitHeight: cara.implicitHeight
        MediaFace {
            id: cara
            x: caja.fija ? caja.diseno[0] : 0
            y: caja.fija ? caja.diseno[1] : 0
            width: caja.fija ? caja.diseno[2] : caja.width
            height: caja.fija ? caja.diseno[3] : caja.height
            snapshot: root.snapshot
            visible: !root.snapshot.live
            onControl: action => root.request(action)
        }
    }
}
