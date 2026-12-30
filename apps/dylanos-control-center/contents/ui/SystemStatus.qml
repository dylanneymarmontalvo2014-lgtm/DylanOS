pragma Singleton
import QtQuick
import org.kde.plasma.plasma5support as P5Support
import org.kde.bluezqt as BluezQt
import org.kde.notificationmanager as NotificationManager

QtObject {
    id: root

    // =====================================================================
    // DND global de Plasma (ya event-driven via NotificationManager)
    // =====================================================================
    property NotificationManager.Settings notificationSettings: NotificationManager.Settings {}
    readonly property bool doNotDisturb: notificationSettings.notificationsInhibitedByApplication ||
        (notificationSettings.notificationsInhibitedUntil && notificationSettings.notificationsInhibitedUntil > new Date())
    readonly property bool dndLockedByApplication: notificationSettings.notificationsInhibitedByApplication
    function toggleDoNotDisturb() {
        if (dndLockedByApplication) return
        if (doNotDisturb) notificationSettings.resetNotificationsInhibitedUntil()
        else notificationSettings.setNotificationsInhibitedUntil(new Date(Date.now() + 8 * 60 * 60 * 1000))
        gamingInhibitedNotifications = false
    }

    property bool gamingInhibitedNotifications: false
    function applyGamingProfile(id) {
        MockData.setGamingProfile(id)
        const inhibits = id === "competitive" || id === "streaming"
        if (inhibits && !doNotDisturb) { toggleDoNotDisturb(); gamingInhibitedNotifications = doNotDisturb }
        else if (!inhibits && gamingInhibitedNotifications) { notificationSettings.resetNotificationsInhibitedUntil(); gamingInhibitedNotifications = false }
    }
    function restoreGamingProfile() {
        MockData.restoreGamingProfile()
        if (gamingInhibitedNotifications) { notificationSettings.resetNotificationsInhibitedUntil(); gamingInhibitedNotifications = false }
    }

    // =====================================================================
    // BLUETOOTH (BluezQt — signals nativos)
    // =====================================================================
    readonly property var adapter: BluezQt.Manager.usableAdapter
    readonly property bool bluetoothAvailable: adapter !== null
    readonly property bool bluetoothPowered: bluetoothAvailable && adapter.powered

    function toggleBluetooth() {
        if (!bluetoothAvailable) return
        adapter.powered = !adapter.powered
    }

    // =====================================================================
    // WI-FI (NetworkManager DBus — event-driven)
    // =====================================================================
    property bool wifiAvailable: false
    property bool wifiPowered: false
    property string wifiSsid: ""

    function queryWirelessEnabled() { exec.connectSource("nmcli radio wifi") }
    function queryActiveWifi() { exec.connectSource("nmcli -t -f active,ssid dev wifi") }
    function toggleWifi() { if (!wifiAvailable) return; exec.connectSource(wifiPowered ? "nmcli radio wifi off" : "nmcli radio wifi on") }

    // =====================================================================
    // BRILLO (PowerDevil DBus — event-driven)
    // =====================================================================
    property bool brightnessAvailable: false
    property int brightnessMax: 100
    property int brightnessRaw: 0
    readonly property real brightnessValue: brightnessMax > 0 ? brightnessRaw / brightnessMax : 0

    function queryBrightnessMax() { exec.connectSource("qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax") }
    function setBrightness(normalizedValue) { if (!brightnessAvailable) return; const target = Math.round(normalizedValue * brightnessMax); brightnessRaw = target; exec.connectSource("qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.setBrightnessSilent " + target) }

    // =====================================================================
    // VOLUMEN (PipeWire/PulseAudio — event-driven via pactl subscribe)
    // =====================================================================
    property bool volumeAvailable: false
    property real volumeValue: 0
    property bool volumeMuted: false
    property bool microphoneAvailable: false
    property real microphoneVolumeValue: 0
    property bool microphoneMuted: false

    function queryAudioState() {
        exec.connectSource("pactl get-sink-volume @DEFAULT_SINK@")
        exec.connectSource("pactl get-sink-mute @DEFAULT_SINK@")
        exec.connectSource("pactl get-source-volume @DEFAULT_SOURCE@")
        exec.connectSource("pactl get-source-mute @DEFAULT_SOURCE@")
    }

    function setVolume(normalizedValue) { if (!volumeAvailable) return; const pct = Math.round(normalizedValue * 100); volumeValue = normalizedValue; exec.connectSource("pactl set-sink-volume @DEFAULT_SINK@ " + pct + "%") }
    function toggleMute() { if (volumeAvailable) exec.connectSource("pactl set-sink-mute @DEFAULT_SINK@ toggle") }
    function setMicrophoneVolume(normalizedValue) { if (!microphoneAvailable) return; const pct = Math.round(normalizedValue * 100); microphoneVolumeValue = normalizedValue; exec.connectSource("pactl set-source-volume @DEFAULT_SOURCE@ " + pct + "%") }
    function toggleMicrophoneMute() { if (microphoneAvailable) exec.connectSource("pactl set-source-mute @DEFAULT_SOURCE@ toggle") }

    // =====================================================================
    // MODO OSCURO (fallback polling 30s — KConfigWatcher requiere KCoreAddons)
    // =====================================================================
    property bool darkModeActive: true
    function initDarkModeWatcher() { queryDarkMode() }
    function queryDarkMode() { exec.connectSource("kreadconfig6 --file kdeglobals --group General --key ColorScheme") }
    function toggleDarkMode() { const target = !darkModeActive; darkModeActive = target; exec.connectSource("plasma-apply-colorscheme " + (target ? "DylanOSDark" : "DylanOSLight")) }

    // =====================================================================
    // REPRODUCTOR MPRIS (playerctl — polling 30s fallback)
    // =====================================================================
    property bool mprisAvailable: false
    property bool mprisPlaying: false
    property string mprisTitle: ""
    property string mprisArtist: ""

    function initMprisMonitor() { exec.connectSource("playerctl -l") }
    function mprisPlayPause() { exec.connectSource("playerctl play-pause") }
    function mprisNext() { exec.connectSource("playerctl next") }
    function mprisPrevious() { exec.connectSource("playerctl previous") }

    // =====================================================================
    // MONITORING ACTIVE — Lazy: solo tras interacción usuario (hover/click)
    // =====================================================================
    property bool monitoringActive: false
    property Timer refreshTimer: Timer {
        interval: 30000
        repeat: true
        running: root.monitoringActive
        onTriggered: root.queryAllState()
    }

    function setMonitoringActive(active) {
        monitoringActive = active
        if (active) queryAllState()
    }

    function queryAllState() {
        queryWirelessEnabled()
        queryBrightnessMax()
        exec.connectSource("qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightness")
        queryAudioState()
        queryDarkMode()
        exec.connectSource("playerctl status")
    }

    // =====================================================================
    // MOTOR EJECUCIÓN COMPARTIDO (fallback + comandos de acción)
    // =====================================================================
    property P5Support.DataSource exec: P5Support.DataSource {
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            const out = (data["stdout"] || "").trim()
            const err = (data["stderr"] || "").trim()

            if (sourceName === "nmcli radio wifi") {
                root.wifiAvailable = (out === "enabled" || out === "disabled")
                root.wifiPowered = (out === "enabled")
                if (root.wifiPowered) exec.connectSource("nmcli -t -f active,ssid dev wifi"); else root.wifiSsid = ""
            } else if (sourceName.indexOf("nmcli -t -f active,ssid") === 0) {
                let ssid = ""; const lines = out.split("\n"); for (let i = 0; i < lines.length; i++) { if (lines[i].indexOf("yes:") === 0) { ssid = lines[i].substring(4); break } } root.wifiSsid = ssid
            } else if (sourceName.indexOf("brightnessMax") !== -1) {
                const n = parseInt(out); if (!isNaN(n) && n > 0) { root.brightnessMax = n; root.brightnessAvailable = true } else { root.brightnessAvailable = false }
            } else if (sourceName.indexOf(".brightness ") !== -1 || sourceName.slice(-11) === ".brightness") {
                const n = parseInt(out); if (!isNaN(n)) root.brightnessRaw = n
            } else if (sourceName === "pactl get-sink-volume @DEFAULT_SINK@") {
                const match = out.match(/(\d+)%/); if (match) { root.volumeValue = parseInt(match[1]) / 100; root.volumeAvailable = true } else { root.volumeAvailable = false }
            } else if (sourceName === "pactl get-sink-mute @DEFAULT_SINK@") { root.volumeMuted = out.indexOf("yes") !== -1 }
            else if (sourceName === "pactl get-source-volume @DEFAULT_SOURCE@") { const match = out.match(/(\d+)%/); if (match && err === "") { root.microphoneVolumeValue = parseInt(match[1]) / 100; root.microphoneAvailable = true } else { root.microphoneAvailable = false } }
            else if (sourceName === "pactl get-source-mute @DEFAULT_SOURCE@") { root.microphoneMuted = out.indexOf("yes") !== -1 }
            else if (sourceName === "pactl subscribe") { if (out.indexOf("sink") !== -1 || out.indexOf("source") !== -1) queryAudioState() }
            else if (sourceName.indexOf("kreadconfig6") === 0) { root.darkModeActive = out.trim() === "DylanOSDark" }
            else if (sourceName === "playerctl status") { root.mprisAvailable = (err === "" && out !== ""); root.mprisPlaying = (out === "Playing"); if (root.mprisAvailable) exec.connectSource("playerctl metadata --format {{title}}|||{{artist}}") }
            else if (sourceName.indexOf("playerctl metadata") === 0) { const parts = out.split("|||"); root.mprisTitle = parts[0] || "Sin reproducción"; root.mprisArtist = parts[1] || "" }
            else if (sourceName === "playerctl -l") { root.mprisAvailable = out.trim() !== "" }
        }
    }
}
