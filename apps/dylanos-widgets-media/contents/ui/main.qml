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
    fullRepresentation: MediaFace {
        snapshot: root.snapshot
        visible: !root.snapshot.live
        onControl: action => root.request(action)
    }
}
