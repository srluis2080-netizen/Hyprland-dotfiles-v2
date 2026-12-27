import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications

Scope {
    id: root

    // Ajusta esta ruta a tu theme.conf generado por Matugen
    property string themeConfPath: "/usr/share/sddm/themes/material-you/theme.conf"

    property color surfaceColor: "#171216"
    property color tileColor: "#231e23"
    property color lineColor: "#2e282d"
    property color hoverColor: "#393338"
    property color textColor: "#ebdfe6"
    property color subTextColor: "#d0c3cc"
    property color accentColor: "#ecb5ec"
    property color accentTextColor: "#110d11"
    property color criticalColor: "#ff5f7e"
    property string fontFamily: "JetBrainsMono Nerd Font"

    property bool centerOpen: false
    property bool dndActive: false
    property bool audioMuted: false
    property int volumePercent: 50
    property real visualVolumePercent: 50

    property string mediaTitle: "Sin reproducción"
    property string mediaArtist: "MPRIS"
    property string mediaStatus: "Stopped"
    property string mediaArtUrl: ""
    property real mediaPosSec: 0
    property real mediaLenSec: 0
    property bool isSeeking: false

    readonly property bool isPlaying: mediaStatus === "Playing"
    readonly property real mediaProgress: mediaLenSec > 0
        ? Math.max(0, Math.min(1, mediaPosSec / mediaLenSec))
        : 0

    // Cola de notificaciones: { id, app, summary, body, critical, time }
    property var notifications: []
    property var popups: []
    property int nextNotifId: 1

    readonly property int unreadCount: notifications.length

    function safePaint(canvas): void {
        if (canvas && canvas.width > 0 && canvas.height > 0) {
            canvas.requestPaint()
        }
    }

    Behavior on visualVolumePercent {
        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
    }

    onVisualVolumePercentChanged: safePaint(volumeCanvas)
    onAudioMutedChanged: safePaint(volumeCanvas)
    onAccentColorChanged: {
        safePaint(volumeCanvas)
        safePaint(mediaWaveCanvas)
        safePaint(playCookieCanvas)
        safePaint(albumArtCanvas)
    }
    onAccentTextColorChanged: safePaint(playCookieCanvas)
    onLineColorChanged: {
        safePaint(volumeCanvas)
        safePaint(mediaWaveCanvas)
        safePaint(albumArtCanvas)
    }
    onTextColorChanged: {
        safePaint(volumeCanvas)
        safePaint(mediaWaveCanvas)
        safePaint(albumArtCanvas)
    }
    onMediaProgressChanged: safePaint(mediaWaveCanvas)
    onMediaStatusChanged: {
        safePaint(mediaWaveCanvas)
        safePaint(playCookieCanvas)
    }
    onMediaArtUrlChanged: {
        if (!albumArtCanvas) return
        albumArtCanvas.artReady = false
        if (root.mediaArtUrl !== "") {
            albumArtCanvas.loadImage(root.mediaArtUrl)
        }
        safePaint(albumArtCanvas)
    }

    function appendCookieSubpath(ctx, cx, cy, lobes, rOuter, rInner, ctrlRatio) {
        const n = Math.max(3, lobes)
        const rCtrl = (rOuter + rInner) * ctrlRatio
        const step = (Math.PI * 2) / n

        for (let i = 0; i < n; i++) {
            const a0 = i * step - Math.PI / 2
            const aMid = a0 + step * 0.5
            const a1 = (i + 1) * step - Math.PI / 2

            const x0 = cx + Math.cos(a0) * rOuter
            const y0 = cy + Math.sin(a0) * rOuter
            const xMid = cx + Math.cos(aMid) * rInner
            const yMid = cy + Math.sin(aMid) * rInner
            const x1 = cx + Math.cos(a1) * rOuter
            const y1 = cy + Math.sin(a1) * rOuter

            if (i === 0) ctx.moveTo(x0, y0)
            ctx.quadraticCurveTo(
                cx + Math.cos(a0 + step * 0.25) * rCtrl,
                cy + Math.sin(a0 + step * 0.25) * rCtrl,
                xMid, yMid
            )
            ctx.quadraticCurveTo(
                cx + Math.cos(aMid + step * 0.25) * rCtrl,
                cy + Math.sin(aMid + step * 0.25) * rCtrl,
                x1, y1
            )
        }
        ctx.closePath()
    }

    function parseThemeConf(raw: string): void {
        const lines = raw.split("\n")
        const validKeys = ["Surface", "Tile", "Line", "Text", "SubText", "Accent", "AccentText"]
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim()
            if (!line || line.startsWith("#") || line.startsWith("[")) continue
            const eq = line.indexOf("=")
            if (eq < 0) continue
            const key = line.slice(0, eq).trim()
            if (validKeys.indexOf(key) < 0) continue
            const val = line.slice(eq + 1).trim().replace(/^"|"$/g, "")
            if (!val.startsWith("#") && !val.startsWith("rgb")) continue
            const col = Qt.color(val)
            if (col.a <= 0) continue
            if (key === "Surface") root.surfaceColor = col
            else if (key === "Tile") root.tileColor = col
            else if (key === "Line") root.lineColor = col
            else if (key === "Text") root.textColor = col
            else if (key === "SubText") root.subTextColor = col
            else if (key === "Accent") root.accentColor = col
            else if (key === "AccentText") root.accentTextColor = col
        }
    }

    FileView {
        id: themeFile
        path: root.themeConfPath
        watchChanges: true
        onLoaded: root.parseThemeConf(text())
        onFileChanged: reload()
    }

    Process { id: actionProc }
    Process { id: volSetProc }
    Process { id: stateWriterProc }

    function syncWaybarState(): void {
        const runtimeDir = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
        const filePath = runtimeDir + "/qs-notif-state.json"
        const payload = JSON.stringify({
            count: root.notifications.length,
            dnd: root.dndActive,
            inhibited: false
        })
        const escaped = payload.replace(/'/g, "'\\''")
        stateWriterProc.command = [
            "sh", "-c",
            "printf '%s\\n' '" + escaped + "' > '" + filePath + "'"
        ]
        stateWriterProc.running = true
    }

    onNotificationsChanged: syncWaybarState()
    onDndActiveChanged: syncWaybarState()

    Component.onCompleted: {
        syncWaybarState()
        stateProc.running = true
        mprisProc.running = true
    }

    function pushNotification(app: string, summary: string, body: string, urgency: string): void {
        const critical = urgency === "critical"
        const item = {
            id: root.nextNotifId++,
            app: app || "Sistema",
            summary: summary || "",
            body: body || "",
            critical: critical,
            time: Qt.formatTime(new Date(), "hh:mm")
        }
        root.notifications = [item].concat(root.notifications)
        if (!root.dndActive) {
            root.popups = root.popups.concat([item])
        }
    }

    function dismissPopup(id: int): void {
        root.popups = root.popups.filter(n => n.id !== id)
    }

    function dismissNotification(id: int): void {
        root.notifications = root.notifications.filter(n => n.id !== id)
        root.dismissPopup(id)
    }

    function clearNotifications(): void {
        root.notifications = []
        root.popups = []
        if (root.centerOpen) root.centerOpen = false
    }

    function runCmd(cmd: string): void {
        actionProc.command = ["sh", "-c", cmd]
        actionProc.running = true
    }

    function setSystemVolume(pct: real): void {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)))
        root.volumePercent = clamped
        root.visualVolumePercent = clamped
        root.audioMuted = clamped === 0
        safePaint(volumeCanvas)

        volSetProc.command = [
            "sh", "-c",
            "if command -v wpctl >/dev/null 2>&1; then " +
            "  wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " + (clamped / 100).toFixed(2) + "; " +
            "elif command -v pamixer >/dev/null 2>&1; then " +
            "  pamixer --unmute; pamixer --set-volume " + clamped + "; " +
            "elif command -v pactl >/dev/null 2>&1; then " +
            "  pactl set-sink-mute @DEFAULT_SINK@ 0; pactl set-sink-volume @DEFAULT_SINK@ " + clamped + "%; " +
            "fi"
        ]
        volSetProc.running = true
    }

    function toggleMute(): void {
        root.audioMuted = !root.audioMuted
        safePaint(volumeCanvas)
        volSetProc.command = [
            "sh", "-c",
            "if command -v wpctl >/dev/null 2>&1; then " +
            "  wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; " +
            "elif command -v pamixer >/dev/null 2>&1; then " +
            "  pamixer --toggle-mute; " +
            "elif command -v pactl >/dev/null 2>&1; then " +
            "  pactl set-sink-mute @DEFAULT_SINK@ toggle; " +
            "fi"
        ]
        volSetProc.running = true
    }

    function mediaAction(cmd: string): void {
        runCmd("playerctl " + cmd + " >/dev/null 2>&1")
        mprisRefreshTimer.restart()
    }

    function seekMediaToFraction(frac: real, commitToPlayer: bool): void {
        if (root.mediaLenSec <= 0) return
        const clamped = Math.max(0, Math.min(1, frac))
        const targetSec = clamped * root.mediaLenSec
        root.mediaPosSec = targetSec
        safePaint(mediaWaveCanvas)
        if (commitToPlayer) {
            runCmd("playerctl position " + targetSec.toFixed(2) + " >/dev/null 2>&1")
            mprisRefreshTimer.restart()
        }
    }

    function seekRelativeSeconds(deltaSec: real): void {
        const sign = deltaSec >= 0 ? "+" : "-"
        const absSec = Math.abs(deltaSec)
        if (root.mediaLenSec > 0) {
            root.mediaPosSec = Math.max(0, Math.min(root.mediaLenSec, root.mediaPosSec + deltaSec))
            safePaint(mediaWaveCanvas)
        }
        runCmd("playerctl position " + absSec + sign + " >/dev/null 2>&1")
        mprisRefreshTimer.restart()
    }

    Timer {
        id: mprisRefreshTimer
        interval: 250
        repeat: false
        onTriggered: mprisProc.running = true
    }

    Process {
        id: stateProc
        command: [
            "sh", "-c",
            "if command -v pamixer >/dev/null 2>&1; then " +
            "  vol=$(pamixer --get-volume 2>/dev/null || echo 0); " +
            "  mute=$(pamixer --get-mute 2>/dev/null || echo false); " +
            "  echo \"$vol|$mute\"; " +
            "elif command -v wpctl >/dev/null 2>&1; then " +
            "  out=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null); " +
            "  vol=$(echo \"$out\" | awk '{printf \"%d\", $2*100}'); " +
            "  mute=$(echo \"$out\" | grep -q MUTED && echo true || echo false); " +
            "  echo \"${vol:-0}|${mute}\"; " +
            "fi"
        ]
        stdout: SplitParser {
            onRead: line => {
                if (volSetProc.running) return
                const p = line.trim().split("|")
                if (p.length >= 2) {
                    const v = Math.max(0, Math.min(100, parseInt(p[0], 10) || 0))
                    root.volumePercent = v
                    root.visualVolumePercent = v
                    root.audioMuted = (p[1] === "true")
                }
            }
        }
    }

    Process {
        id: mprisProc
        command: [
            "sh", "-c",
            "if command -v playerctl >/dev/null 2>&1; then " +
            "  art=$(playerctl metadata mpris:artUrl 2>/dev/null || echo ''); " +
            "  st=$(playerctl status 2>/dev/null || echo 'Stopped'); " +
            "  ti=$(playerctl metadata title 2>/dev/null || echo 'Sin reproducción'); " +
            "  ar=$(playerctl metadata artist 2>/dev/null || echo 'MPRIS'); " +
            "  pos=$(playerctl position 2>/dev/null || echo '0'); " +
            "  len=$(playerctl metadata mpris:length 2>/dev/null || echo '0'); " +
            "  echo \"ART:${art}\"; echo \"STATUS:${st}\"; echo \"TITLE:${ti}\"; echo \"ARTIST:${ar}\"; echo \"POS:${pos}\"; echo \"LEN_US:${len}\"; " +
            "fi"
        ]
        stdout: SplitParser {
            onRead: line => {
                const txt = line.trim()
                if (txt.indexOf("ART:") === 0) {
                    let rawArt = txt.replace("ART:", "").trim()
                    if (rawArt.indexOf("/") === 0) rawArt = "file://" + rawArt
                    root.mediaArtUrl = rawArt
                } else if (txt.indexOf("STATUS:") === 0) {
                    root.mediaStatus = txt.replace("STATUS:", "").trim() || "Stopped"
                } else if (txt.indexOf("TITLE:") === 0) {
                    root.mediaTitle = txt.replace("TITLE:", "").trim() || "Sin reproducción"
                } else if (txt.indexOf("ARTIST:") === 0) {
                    root.mediaArtist = txt.replace("ARTIST:", "").trim() || "MPRIS"
                } else if (txt.indexOf("POS:") === 0 && !root.isSeeking) {
                    const p = parseFloat(txt.replace("POS:", "").trim())
                    if (!isNaN(p) && p >= 0) root.mediaPosSec = p
                } else if (txt.indexOf("LEN_US:") === 0) {
                    const lUs = parseFloat(txt.replace("LEN_US:", "").trim())
                    root.mediaLenSec = (!isNaN(lUs) && lUs > 0) ? (lUs / 1000000.0) : 0
                }
            }
        }
    }

    Timer {
        interval: 1500
        running: root.centerOpen
        repeat: true
        onTriggered: {
            if (!stateProc.running) stateProc.running = true
            if (!mprisProc.running) mprisProc.running = true
        }
    }

    IpcHandler {
        target: "notifications"

        function toggleCenter(): void {
            root.centerOpen = !root.centerOpen
            if (root.centerOpen) {
                stateProc.running = true
                mprisProc.running = true
            }
        }

        function toggleDnd(): void {
            root.dndActive = !root.dndActive
        }

        function clear(): void {
            root.clearNotifications()
        }

        function pushJson(payload: string): void {
            try {
                const data = JSON.parse(payload)
                root.pushNotification(
                    data.app || "Sistema",
                    data.summary || "",
                    data.body || "",
                    data.urgency || "normal"
                )
            } catch (e) {
                root.pushNotification("Sistema", payload, "", "normal")
            }
        }
    }

    NotificationServer {
        id: notifServer
        imageSupported: true
        bodyMarkupSupported: true
        keepOnReload: true
        onNotification: notif => {
            root.pushNotification(
                notif.appName,
                notif.summary,
                notif.body,
                notif.urgency === NotificationUrgency.Critical ? "critical" : "normal"
            )
        }
    }

    // Popups flotantes (arriba al centro · Material Expressive)
    PanelWindow {
        visible: root.popups.length > 0
        anchors { top: true }
        margins { top: 12 }
        implicitWidth: 424
        implicitHeight: Math.max(1, popupCol.implicitHeight + 14)
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay

        Column {
            id: popupCol
            width: 408
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Repeater {
                model: root.popups
                delegate: Rectangle {
                    id: popupCard
                    required property var modelData
                    readonly property bool isCrit: Boolean(modelData.critical)

                    width: parent.width
                    implicitHeight: pRow.implicitHeight + 30
                    radius: isCrit ? 20 : 26
                    color: root.surfaceColor
                    border.width: isCrit ? 1.5 : 1
                    border.color: isCrit ? root.criticalColor : root.lineColor

                    opacity: 0
                    transform: Translate { id: popSlide; y: -14 }

                    Component.onCompleted: {
                        opacity = 1
                        popSlideAnim.start()
                        lifeAnim.start()
                    }

                    NumberAnimation {
                        id: popSlideAnim
                        target: popSlide
                        property: "y"
                        to: 0
                        duration: 280
                        easing.type: Easing.OutBack
                    }

                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Timer {
                        interval: 5000
                        running: true
                        onTriggered: root.dismissPopup(modelData.id)
                    }

                    Rectangle {
                        width: 4
                        radius: 2
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 12 }
                        color: isCrit ? root.criticalColor : root.accentColor
                    }

                    Row {
                        id: pRow
                        anchors {
                            left: parent.left; right: parent.right; top: parent.top
                            leftMargin: 22; rightMargin: 12; topMargin: 12
                        }
                        spacing: 11

                        Item {
                            width: 38; height: 38
                            anchors.verticalCenter: parent.verticalCenter

                            Canvas {
                                anchors.fill: parent
                                antialiasing: true

                                RotationAnimation on rotation {
                                    running: popupCard.visible
                                    loops: Animation.Infinite
                                    from: 0
                                    to: popupCard.isCrit ? -360 : 360
                                    duration: popupCard.isCrit ? 6500 : 12000
                                    direction: popupCard.isCrit
                                        ? RotationAnimation.Counterclockwise
                                        : RotationAnimation.Clockwise
                                }

                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.reset()
                                    if (width <= 0 || height <= 0) return
                                    const cx = width / 2, cy = height / 2
                                    const rOuter = Math.min(width, height) * 0.47
                                    const rInner = rOuter * (popupCard.isCrit ? 0.68 : 0.80)

                                    ctx.beginPath()
                                    root.appendCookieSubpath(
                                        ctx, cx, cy,
                                        popupCard.isCrit ? 8 : 12,
                                        rOuter, rInner, 0.52
                                    )
                                    ctx.fillStyle = popupCard.isCrit
                                        ? Qt.rgba(root.criticalColor.r, root.criticalColor.g, root.criticalColor.b, 0.22)
                                        : root.tileColor
                                    ctx.fill()
                                    ctx.strokeStyle = popupCard.isCrit ? root.criticalColor : root.accentColor
                                    ctx.lineWidth = 1.4
                                    ctx.stroke()
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: popupCard.isCrit
                                    ? ""
                                    : ((modelData.app && modelData.app.length > 0) ? modelData.app[0].toUpperCase() : "!")
                                color: popupCard.isCrit ? root.criticalColor : root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: popupCard.isCrit ? 13 : 12
                                font.bold: true
                            }
                        }

                        Column {
                            width: parent.width - 78
                            spacing: 2
                            Text {
                                text: modelData.app + " · " + modelData.time
                                color: popupCard.isCrit ? root.criticalColor : root.subTextColor
                                font.family: root.fontFamily
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                width: parent.width
                            }
                            Text {
                                text: modelData.summary
                                color: root.textColor
                                font.family: root.fontFamily
                                font.bold: true
                                font.pixelSize: 13
                                elide: Text.ElideRight
                                width: parent.width
                            }
                            Text {
                                text: modelData.body
                                color: root.subTextColor
                                font.family: root.fontFamily
                                font.pixelSize: 12
                                wrapMode: Text.WordWrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                width: parent.width
                                visible: text.length > 0
                            }
                        }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: popCloseArea.containsMouse ? root.accentColor : root.tileColor
                            Behavior on color { ColorAnimation { duration: 130 } }
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: popCloseArea.containsMouse ? root.accentTextColor : root.subTextColor
                                font.pixelSize: 14
                                font.bold: true
                            }
                            MouseArea {
                                id: popCloseArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.dismissPopup(modelData.id)
                            }
                        }
                    }

                    Rectangle {
                        id: lifeBar
                        height: 2.5
                        radius: 1.25
                        width: Math.max(0, parent.width - 44)
                        x: 22
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        color: isCrit ? root.criticalColor : root.accentColor
                        opacity: 0.78

                        NumberAnimation {
                            id: lifeAnim
                            target: lifeBar
                            property: "width"
                            from: Math.max(0, popupCard.width - 44)
                            to: 0
                            duration: 5000
                            easing.type: Easing.Linear
                        }
                    }
                }
            }
        }
    }

    // Centro de control superpuesto
    PanelWindow {
        visible: root.centerOpen
        anchors { top: true; right: true; bottom: true }
        margins { top: 11; right: 8; bottom: 10 }
        implicitWidth: 400
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay

        Rectangle {
            anchors.fill: parent
            radius: 28
            color: root.surfaceColor
            border.width: 1
            border.color: root.lineColor

            Column {
                anchors { fill: parent; margins: 12 }
                spacing: 10

                // 1. DND
                Rectangle {
                    width: parent.width; height: 48; radius: 24; color: root.tileColor
                    Row {
                        anchors { fill: parent; leftMargin: 18; rightMargin: 12 }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Do not Disturb"
                            color: root.textColor
                            font.family: root.fontFamily
                            font.bold: true
                            font.pixelSize: 14
                            width: parent.width - 52
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 52; height: 30; radius: 15
                            color: root.dndActive ? root.accentColor : root.lineColor
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 22; height: 22; radius: 11
                                anchors.verticalCenter: parent.verticalCenter
                                x: root.dndActive ? parent.width - width - 4 : 4
                                color: root.dndActive ? root.accentTextColor : root.subTextColor
                                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.dndActive = !root.dndActive
                            }
                        }
                    }
                }

                // 2. Botones rápidos
                Row {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: [
                            { label: "󰕾", active: root.audioMuted, cmd: "pactl set-sink-mute @DEFAULT_SINK@ toggle" },
                            { label: "󰌾", active: false,           cmd: "hyprlock" },
                            { label: "󰭹", active: false,           cmd: "brave-origin --class=webapp-gemini --app=https://gemini.google.com/" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isActive: Boolean(modelData.active)
                            width: (parent.width - 12) / 3; height: 52; radius: 20
                            color: isActive ? root.accentColor : (quickArea.containsMouse ? root.hoverColor : root.tileColor)
                            Behavior on color { ColorAnimation { duration: 130 } }
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: root.fontFamily
                                font.pixelSize: 19
                                color: isActive ? root.accentTextColor : root.textColor
                            }
                            MouseArea {
                                id: quickArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { root.runCmd(modelData.cmd); stateProc.running = true }
                            }
                        }
                    }
                }

                // 3. Volumen estilo MaterialDashboard
                Rectangle {
                    id: volCard
                    width: parent.width
                    height: 54
                    radius: 18
                    color: root.tileColor
                    border.width: 1
                    border.color: root.lineColor

                    readonly property real barStartX: 8
                    readonly property real barEndX: width - 38

                    function roundRectCorners(ctx, x, y, w, h, tl, tr, br, bl) {
                        const maxR = Math.min(w / 2, h / 2)
                        const rTL = Math.max(0, Math.min(tl, maxR))
                        const rTR = Math.max(0, Math.min(tr, maxR))
                        const rBR = Math.max(0, Math.min(br, maxR))
                        const rBL = Math.max(0, Math.min(bl, maxR))

                        ctx.beginPath()
                        ctx.moveTo(x + rTL, y)
                        ctx.lineTo(x + w - rTR, y)
                        if (rTR > 0) ctx.quadraticCurveTo(x + w, y, x + w, y + rTR)
                        else ctx.lineTo(x + w, y)
                        ctx.lineTo(x + w, y + h - rBR)
                        if (rBR > 0) ctx.quadraticCurveTo(x + w, y + h, x + w - rBR, y + h)
                        else ctx.lineTo(x + w, y + h)
                        ctx.lineTo(x + rBL, y + h)
                        if (rBL > 0) ctx.quadraticCurveTo(x, y + h, x, y + h - rBL)
                        else ctx.lineTo(x, y + h)
                        ctx.lineTo(x, y + rTL)
                        if (rTL > 0) ctx.quadraticCurveTo(x, y, x + rTL, y)
                        else ctx.lineTo(x, y)
                        ctx.closePath()
                    }

                    Canvas {
                        id: volumeCanvas
                        anchors.fill: parent
                        antialiasing: true
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            if (width <= 0 || height <= 0) return

                            const cy = height / 2
                            const trackH = 34
                            const trackY = cy - trackH / 2
                            const startX = volCard.barStartX
                            const endX = volCard.barEndX
                            const trackW = Math.max(24, endX - startX)
                            const frac = root.audioMuted ? 0 : Math.max(0, Math.min(1, root.visualVolumePercent / 100))
                            const activeW = trackW * frac
                            const activeEndX = startX + activeW
                            const divX = Math.min(endX - 3, activeEndX + 5)
                            const remStartX = Math.min(endX - 4, divX + 5)
                            const remW = Math.max(0, endX - remStartX)

                            if (remW > 2) {
                                volCard.roundRectCorners(ctx, remStartX, trackY, remW, trackH, 3, 12, 12, 3)
                                ctx.fillStyle = root.surfaceColor
                                ctx.fill()
                            }

                            if (activeW > 2) {
                                volCard.roundRectCorners(ctx, startX, trackY, activeW, trackH, 14, 3, 3, 14)
                                ctx.fillStyle = root.audioMuted ? root.subTextColor : root.accentColor
                                ctx.fill()

                                ctx.beginPath()
                                ctx.moveTo(divX, trackY - 3)
                                ctx.lineTo(divX, trackY + trackH + 3)
                                ctx.lineWidth = 2.5
                                ctx.lineCap = "round"
                                ctx.strokeStyle = root.audioMuted ? root.subTextColor : root.accentColor
                                ctx.stroke()
                            }

                            const iconX = width - 20
                            ctx.strokeStyle = root.audioMuted ? root.subTextColor : root.textColor
                            ctx.fillStyle = root.audioMuted ? root.subTextColor : root.textColor
                            ctx.lineWidth = 1.6
                            ctx.lineCap = "round"

                            ctx.beginPath()
                            ctx.moveTo(iconX - 5, cy - 3.5)
                            ctx.lineTo(iconX - 1.5, cy - 3.5)
                            ctx.lineTo(iconX + 3, cy - 7.5)
                            ctx.lineTo(iconX + 3, cy + 7.5)
                            ctx.lineTo(iconX - 1.5, cy + 3.5)
                            ctx.lineTo(iconX - 5, cy + 3.5)
                            ctx.closePath()
                            ctx.fill()

                            if (root.audioMuted) {
                                ctx.beginPath()
                                ctx.moveTo(iconX + 5, cy - 3.5)
                                ctx.lineTo(iconX + 9.5, cy + 3.5)
                                ctx.moveTo(iconX + 9.5, cy - 3.5)
                                ctx.lineTo(iconX + 5, cy + 3.5)
                                ctx.stroke()
                            } else {
                                ctx.beginPath()
                                ctx.arc(iconX + 4, cy, 4.2, -0.65, 0.65, false)
                                ctx.stroke()
                            }
                        }
                    }

                    MouseArea {
                        id: volArea
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: Qt.PointingHandCursor

                        function applyFromX(mouseX) {
                            const pct = ((mouseX - volCard.barStartX) / Math.max(1, volCard.barEndX - volCard.barStartX)) * 100
                            root.setSystemVolume(pct)
                        }

                        onPressed: mouse => {
                            if (mouse.x >= volCard.barEndX) root.toggleMute()
                            else applyFromX(mouse.x)
                        }
                        onPositionChanged: mouse => { if (pressed) applyFromX(mouse.x) }
                        onWheel: wheel => root.setSystemVolume(root.volumePercent + (wheel.angleDelta.y > 0 ? 5 : -5))
                    }
                }

                // 4. Reproductor MPRIS estilo MaterialDashboard
                Rectangle {
                    id: mediaCard
                    width: parent.width
                    height: 118
                    radius: 22
                    color: root.tileColor
                    border.width: 1
                    border.color: root.lineColor
                    visible: root.mediaStatus !== "Stopped"

                    property real wavePhase: 0
                    property real thumbSpinAngle: 0

                    Timer {
                        interval: 55
                        running: root.isPlaying && root.centerOpen
                        repeat: true
                        onTriggered: {
                            mediaCard.wavePhase += 0.18
                            mediaCard.thumbSpinAngle = (mediaCard.thumbSpinAngle + 4.5) % 360
                            root.safePaint(mediaWaveCanvas)
                        }
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6

                        Row {
                            width: parent.width
                            spacing: 10

                            Item {
                                id: artCookieWrapper
                                width: 48; height: 48
                                anchors.verticalCenter: parent.verticalCenter

                                Canvas {
                                    id: albumArtCanvas
                                    anchors.fill: parent
                                    antialiasing: true
                                    property bool artReady: false

                                    RotationAnimation on rotation {
                                        running: root.isPlaying && root.centerOpen
                                        loops: Animation.Infinite
                                        from: 0; to: 360
                                        duration: 9000
                                        direction: RotationAnimation.Clockwise
                                    }

                                    onImageLoaded: { artReady = true; requestPaint() }

                                    onPaint: {
                                        const ctx = getContext("2d")
                                        ctx.reset()
                                        if (width <= 0 || height <= 0) return

                                        const cx = width / 2, cy = height / 2
                                        const rOuter = Math.min(width, height) * 0.47
                                        const rInner = rOuter * 0.80

                                        ctx.save()
                                        ctx.beginPath()
                                        root.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52)
                                        ctx.clip()

                                        ctx.fillStyle = root.lineColor
                                        ctx.fillRect(0, 0, width, height)

                                        const artUrl = root.mediaArtUrl
                                        const canDrawArt = artUrl !== "" && !isImageError(artUrl) && (isImageLoaded(artUrl) || artReady)
                                        if (canDrawArt) {
                                            ctx.drawImage(artUrl, 0, 0, width, height)
                                        } else {
                                            ctx.strokeStyle = root.accentColor
                                            ctx.fillStyle = root.accentColor
                                            ctx.lineWidth = 2
                                            ctx.beginPath()
                                            ctx.moveTo(cx - 2, cy + 5); ctx.lineTo(cx - 2, cy - 6)
                                            ctx.lineTo(cx + 5, cy - 4); ctx.lineTo(cx + 5, cy + 3)
                                            ctx.stroke()
                                            ctx.beginPath()
                                            ctx.arc(cx - 4.5, cy + 5, 2.8, 0, Math.PI * 2, false)
                                            ctx.arc(cx + 2.5, cy + 3, 2.8, 0, Math.PI * 2, false)
                                            ctx.fill()
                                        }
                                        ctx.restore()

                                        ctx.beginPath()
                                        root.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52)
                                        ctx.strokeStyle = root.accentColor
                                        ctx.lineWidth = 1.4
                                        ctx.stroke()
                                    }
                                }
                            }

                            Column {
                                width: parent.width - artCookieWrapper.width - playCookieWrapper.width - 20
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text {
                                    width: parent.width
                                    text: root.mediaTitle
                                    color: root.textColor
                                    font.family: root.fontFamily
                                    font.pixelSize: 13; font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: root.mediaArtist
                                    color: root.subTextColor
                                    font.family: root.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            Item {
                                id: playCookieWrapper
                                width: 42; height: 42
                                anchors.verticalCenter: parent.verticalCenter
                                scale: playCookieArea.pressed ? 0.92 : (playCookieArea.containsMouse ? 1.05 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                Canvas {
                                    id: playCookieCanvas
                                    anchors.fill: parent
                                    antialiasing: true
                                    onPaint: {
                                        const ctx = getContext("2d")
                                        ctx.reset()
                                        if (width <= 0 || height <= 0) return

                                        const cx = width / 2, cy = height / 2
                                        const rOuter = Math.min(width, height) * 0.47
                                        const rInner = rOuter * 0.78

                                        ctx.beginPath()
                                        root.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52)
                                        ctx.fillStyle = root.accentColor
                                        ctx.fill()

                                        ctx.fillStyle = root.accentTextColor
                                        if (root.isPlaying) {
                                            ctx.fillRect(cx - 4.8, cy - 5, 3.2, 10)
                                            ctx.fillRect(cx + 1.6, cy - 5, 3.2, 10)
                                        } else {
                                            ctx.beginPath()
                                            ctx.moveTo(cx - 3.5, cy - 5.5)
                                            ctx.lineTo(cx + 5.5, cy)
                                            ctx.lineTo(cx - 3.5, cy + 5.5)
                                            ctx.closePath()
                                            ctx.fill()
                                        }
                                    }
                                }

                                MouseArea {
                                    id: playCookieArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.mediaAction("play-pause")
                                }
                            }
                        }

                        Item {
                            id: seekContainer
                            width: parent.width; height: 24
                            readonly property real startX: 8
                            readonly property real endX: width - 8

                            Canvas {
                                id: mediaWaveCanvas
                                anchors.fill: parent
                                antialiasing: true
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.reset()
                                    if (width <= 0 || height <= 0) return

                                    const cy = height / 2
                                    const startX = seekContainer.startX
                                    const endX = seekContainer.endX
                                    const len = Math.max(10, endX - startX)
                                    const frac = root.mediaProgress
                                    const curX = startX + len * frac
                                    const amp = root.isPlaying ? 3.2 : 1.2

                                    ctx.beginPath()
                                    ctx.moveTo(curX, cy); ctx.lineTo(endX, cy)
                                    ctx.lineWidth = 3.5; ctx.lineCap = "round"
                                    ctx.strokeStyle = root.lineColor
                                    ctx.stroke()

                                    if (frac > 0) {
                                        ctx.beginPath()
                                        for (let x = startX; x <= curX; x += 3) {
                                            const y = cy + Math.sin((x - startX) * 0.24 - mediaCard.wavePhase) * amp
                                            if (x === startX) ctx.moveTo(x, y)
                                            else ctx.lineTo(x, y)
                                        }
                                        ctx.lineWidth = 4; ctx.lineCap = "round"
                                        ctx.strokeStyle = root.accentColor
                                        ctx.stroke()
                                    }

                                    const activeThumb = seekArea.containsMouse || seekArea.pressed
                                    const rOuter = activeThumb ? 8.2 : 6.6
                                    ctx.save()
                                    ctx.translate(curX, cy)
                                    ctx.rotate(mediaCard.thumbSpinAngle * Math.PI / 180)
                                    ctx.beginPath()
                                    root.appendCookieSubpath(ctx, 0, 0, 8, rOuter, rOuter * 0.72, 0.52)
                                    ctx.fillStyle = root.textColor
                                    ctx.fill()
                                    ctx.restore()
                                }
                            }

                            MouseArea {
                                id: seekArea
                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                cursorShape: root.mediaLenSec > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

                                function fracFromX(mouseX) {
                                    return (mouseX - seekContainer.startX) / Math.max(1, seekContainer.endX - seekContainer.startX)
                                }
                                onPressed: mouse => {
                                    if (root.mediaLenSec <= 0) return
                                    root.isSeeking = true
                                    root.seekMediaToFraction(fracFromX(mouse.x), false)
                                }
                                onPositionChanged: mouse => {
                                    if (pressed && root.mediaLenSec > 0) root.seekMediaToFraction(fracFromX(mouse.x), false)
                                }
                                onReleased: mouse => {
                                    if (root.mediaLenSec > 0) root.seekMediaToFraction(fracFromX(mouse.x), true)
                                    root.isSeeking = false
                                }
                                onCanceled: root.isSeeking = false
                            }
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 16

                            Rectangle {
                                width: 54; height: 22; radius: 11
                                color: rewArea.containsMouse ? root.lineColor : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "◀ 5s"
                                    color: rewArea.containsMouse ? root.accentColor : root.textColor
                                    font.family: root.fontFamily; font.pixelSize: 11; font.bold: true
                                }
                                MouseArea {
                                    id: rewArea; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.seekRelativeSeconds(-5)
                                }
                            }

                            Rectangle {
                                width: 54; height: 22; radius: 11
                                color: fwdArea.containsMouse ? root.lineColor : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "5s ▶"
                                    color: fwdArea.containsMouse ? root.accentColor : root.textColor
                                    font.family: root.fontFamily; font.pixelSize: 11; font.bold: true
                                }
                                MouseArea {
                                    id: fwdArea; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.seekRelativeSeconds(5)
                                }
                            }
                        }
                    }
                }

                // 5. Cabecera + Clear
                Row {
                    width: parent.width
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Notifications (" + root.unreadCount + ")"
                        color: root.textColor
                        font.family: root.fontFamily; font.bold: true; font.pixelSize: 15
                        width: parent.width - 84
                    }
                    Rectangle {
                        width: 76; height: 30; radius: 15
                        color: clearArea.containsMouse ? root.hoverColor : root.lineColor
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Text {
                            anchors.centerIn: parent
                            text: "Clear"
                            color: root.textColor
                            font.family: root.fontFamily; font.pixelSize: 12; font.bold: true
                        }
                        MouseArea {
                            id: clearArea; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.clearNotifications()
                        }
                    }
                }

                // Estado vacío
                Rectangle {
                    visible: root.notifications.length === 0
                    width: parent.width; height: 84; radius: 22
                    color: root.tileColor; border.width: 1; border.color: root.lineColor
                    Text {
                        anchors.centerIn: parent
                        text: "Sin notificaciones pendientes"
                        color: root.subTextColor; font.family: root.fontFamily; font.pixelSize: 12
                    }
                }

                // 6. Lista de notificaciones (Material Expressive)
                ListView {
                    visible: root.notifications.length > 0
                    width: parent.width
                    height: Math.max(120, parent.height - y)
                    clip: true; spacing: 8
                    model: root.notifications

                    add: Transition {
                        NumberAnimation { properties: "opacity"; from: 0; to: 1; duration: 180 }
                    }
                    remove: Transition {
                        NumberAnimation { properties: "opacity"; to: 0; duration: 140 }
                    }

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isCrit: Boolean(modelData.critical)

                        width: ListView.view.width
                        implicitHeight: nCol.implicitHeight + 24
                        radius: isCrit ? 18 : 24
                        color: root.tileColor
                        border.width: isCrit ? 1.5 : 1
                        border.color: isCrit ? root.criticalColor : root.lineColor

                        Row {
                            anchors { fill: parent; margins: 12 }
                            spacing: 10

                            Item {
                                width: 32; height: 32
                                anchors.verticalCenter: parent.verticalCenter

                                Canvas {
                                    anchors.fill: parent
                                    antialiasing: true
                                    rotation: isCrit ? 22 : 0
                                    onPaint: {
                                        const ctx = getContext("2d")
                                        ctx.reset()
                                        if (width <= 0 || height <= 0) return
                                        const cx = width / 2, cy = height / 2
                                        const rOuter = Math.min(width, height) * 0.47
                                        ctx.beginPath()
                                        root.appendCookieSubpath(
                                            ctx, cx, cy,
                                            isCrit ? 8 : 10,
                                            rOuter, rOuter * 0.76, 0.52
                                        )
                                        ctx.fillStyle = root.surfaceColor
                                        ctx.fill()
                                        ctx.strokeStyle = isCrit ? root.criticalColor : root.accentColor
                                        ctx.lineWidth = 1.3
                                        ctx.stroke()
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: isCrit
                                        ? ""
                                        : ((modelData.app && modelData.app.length > 0) ? modelData.app[0].toUpperCase() : "!")
                                    color: isCrit ? root.criticalColor : root.accentColor
                                    font.family: root.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            Column {
                                id: nCol
                                width: parent.width - 72
                                spacing: 2
                                Text {
                                    text: modelData.app + " · " + modelData.time
                                    color: isCrit ? root.criticalColor : root.subTextColor
                                    font.family: root.fontFamily; font.pixelSize: 10
                                }
                                Text {
                                    text: modelData.summary
                                    color: root.textColor
                                    font.family: root.fontFamily; font.bold: true; font.pixelSize: 13
                                    elide: Text.ElideRight; width: parent.width
                                }
                                Text {
                                    text: modelData.body
                                    color: root.subTextColor
                                    font.family: root.fontFamily; font.pixelSize: 12
                                    wrapMode: Text.WordWrap; width: parent.width
                                    visible: text.length > 0
                                }
                            }

                            Rectangle {
                                width: 22; height: 22; radius: 11
                                color: rowDismissArea.containsMouse ? root.accentColor : root.lineColor
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: rowDismissArea.containsMouse ? root.accentTextColor : root.textColor
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: rowDismissArea; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.dismissNotification(modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
