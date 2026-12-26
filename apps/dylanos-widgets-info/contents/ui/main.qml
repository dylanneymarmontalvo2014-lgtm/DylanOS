pragma ComponentBehavior: Bound
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import "lib/WidgetTokens.js" as Tokens

PlasmoidItem {
    id: root
    readonly property var supportedSizes: [Tokens.large]
    readonly property string defaultSize: Tokens.large
    property var snapshot: ({})
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    function request(action) {
        reader.connectSource("/usr/lib/dylanos/dylanos-widget-snapshot " + action);
    }
    Timer {
        interval: 60000
        running: !root.snapshot.live
        repeat: true
        triggeredOnStart: true
        onTriggered: root.request("info")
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
    fullRepresentation: InfoFace {
        snapshot: root.snapshot
        visible: !root.snapshot.live
    }
}
