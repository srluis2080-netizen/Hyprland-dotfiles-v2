import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: dashWidget

    // Paleta oscura Material You (compatible con Matugen)
    property color surfaceColor: "#141414"
    property color tileColor: "#1D1D1D"
    property color lineColor: "#2A2A2A"
    property color textColor: "#F2F2F2"
    property color subTextColor: "#8E8E8E"
    property color accentColor: "#D71921"
    property color accentTextColor: "#F2F2F2"

    // Estado del sistema, volumen, bluetooth, DND, recorder y MPRIS
    property int cpuPercent: 6
    property int ramPercent: 21
    property int diskPercent: 35
    property int volumePercent: 50
    property bool muted: false

    property bool btPowered: false
    property string btDeviceName: "Sin dispositivo"
    property int btBattery: -1 // -1 si no reporta batería

    property bool dndActive: false
    property bool recordingActive: false

    property string mediaStatus: "Stopped" // Playing, Paused, Stopped
    property string mediaTitle: "Sin reproducción"
    property string mediaArtist: "MPRIS"
    property string mediaArtUrl: ""
    property real mediaPosSec: 0
    property real mediaLenSec: 0
    property bool isSeeking: false

    // Variables internas para cálculo delta de CPU
    property real prevIdle: 0
    property real prevTotal: 0

    implicitWidth: 276
    implicitHeight: 625

    readonly property bool isPlaying: mediaStatus === "Playing"
    readonly property real mediaProgress: (mediaLenSec > 0)
        ? Math.max(0, Math.min(1, mediaPosSec / mediaLenSec))
        : 0

    onCpuPercentChanged: ringsCanvas.requestPaint()
    onRamPercentChanged: ringsCanvas.requestPaint()
    onDiskPercentChanged: ringsCanvas.requestPaint()
    onAccentColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        mediaWaveCanvas.requestPaint()
        btIconCanvas.requestPaint()
        powerIconCanvas.requestPaint()
        camIconCanvas.requestPaint()
    }
    onLineColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        mediaWaveCanvas.requestPaint()
    }
    onTextColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        mediaWaveCanvas.requestPaint()
        btIconCanvas.requestPaint()
        powerIconCanvas.requestPaint()
        camIconCanvas.requestPaint()
    }
    onVolumePercentChanged: volumeCanvas.requestPaint()
    onMutedChanged: volumeCanvas.requestPaint()
    onBtPoweredChanged: btIconCanvas.requestPaint()
    onRecordingActiveChanged: camIconCanvas.requestPaint()
    onMediaProgressChanged: mediaWaveCanvas.requestPaint()
    onMediaStatusChanged: mediaWaveCanvas.requestPaint()

    // --- Reloj y fecha ---
    SystemClock {
        id: dashClock
        precision: SystemClock.Seconds
    }

    readonly property string formattedClock: {
        const d = dashClock.date
        const rawHours = d.getHours()
        const ampm = rawHours >= 12 ? "PM" : "AM"
        const h12 = rawHours % 12 || 12
        const hh = String(h12).padStart(2, "0")
        const mm = String(d.getMinutes()).padStart(2, "0")
        return hh + ":" + mm + " " + ampm
    }

    readonly property string formattedDate: {
        const days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        const d = dashClock.date
        return days[d.getDay()] + ", " + d.getDate() + " of " + months[d.getMonth()]
    }

    readonly property string btSubtitle: {
        if (!btPowered) return "Apagado"
        if (btDeviceName === "Sin dispositivo" || btDeviceName === "") return "Conectado"
        return btBattery >= 0 ? (btDeviceName + " · " + btBattery + "%") : btDeviceName
    }

    // --- Lectura de CPU, RAM, Disco, Volumen, Bluetooth, SwayNC y Recorder ---
    Process {
        id: statsProc
        command: [
            "sh", "-c",
            "awk '/^cpu / {print $2+$3+$4+$5+$6+$7+$8, $5+$6}' /proc/stat; " +
            "awk '/MemTotal:/ {t=$2} /MemAvailable:/ {a=$2} END {if(t>0) printf \"%.0f\\n\", ((t-a)/t)*100}' /proc/meminfo; " +
            "df -P / | awk 'NR==2 {gsub(/%/,\"\",$5); print $5}'; " +
            "if command -v wpctl >/dev/null 2>&1; then " +
            "  wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null; " +
            "elif command -v pactl >/dev/null 2>&1; then " +
            "  pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null; pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null; " +
            "fi; " +
            "if command -v bluetoothctl >/dev/null 2>&1; then " +
            "  pwr=$(bluetoothctl show 2>/dev/null | awk '/Powered:/ {print $2}'); " +
            "  dev=$(bluetoothctl devices Connected 2>/dev/null | head -n1); " +
            "  mac=$(echo \"$dev\" | awk '{print $2}'); " +
            "  name=$(echo \"$dev\" | cut -d' ' -f3-); " +
            "  bat=''; " +
            "  if [ -n \"$mac\" ]; then " +
            "    bat=$(bluetoothctl info \"$mac\" 2>/dev/null | awk -F'[()]' '/Battery Percentage:/ {print $2}'); " +
            "  fi; " +
            "  echo \"BT_PWR:${pwr:-no}|BT_NAME:${name}|BT_BAT:${bat}\"; " +
            "fi; " +
            "if command -v swaync-client >/dev/null 2>&1; then " +
            "  dnd_st=$(swaync-client -D 2>/dev/null || echo 'false'); " +
            "  echo \"DND:${dnd_st}\"; " +
            "fi; " +
            "if pgrep -x wf-recorder >/dev/null 2>&1; then echo \"REC:1\"; else echo \"REC:0\"; fi"
        ]
        onExited: function() {
            statsStdout.lineIdx = 0
        }
        stdout: SplitParser {
            id: statsStdout
            property int lineIdx: 0
            onRead: function(line) {
                const txt = line.trim()
                if (txt === "") return

                if (txt.indexOf("BT_PWR:") === 0) {
                    const parts = txt.split("|")
                    const pwrVal = (parts[0] || "").replace("BT_PWR:", "")
                    const nameVal = (parts[1] || "").replace("BT_NAME:", "").trim()
                    const batVal = (parts[2] || "").replace("BT_BAT:", "").trim()

                    dashWidget.btPowered = (pwrVal === "yes")
                    dashWidget.btDeviceName = (nameVal !== "") ? nameVal : "Sin dispositivo"
                    const parsedBat = parseInt(batVal, 10)
                    dashWidget.btBattery = (!isNaN(parsedBat) && parsedBat >= 0 && parsedBat <= 100) ? parsedBat : -1
                    return
                }

                if (txt.indexOf("DND:") === 0) {
                    const dndVal = txt.replace("DND:", "").trim().toLowerCase()
                    dashWidget.dndActive = (dndVal === "true" || dndVal === "1" || dndVal === "on")
                    return
                }

                if (txt.indexOf("REC:") === 0) {
                    if (!recordProc.running) {
                        dashWidget.recordingActive = (txt.replace("REC:", "").trim() === "1")
                    }
                    return
                }

                if (lineIdx === 0) {
                    const parts = txt.split(/\s+/)
                    if (parts.length >= 2) {
                        const total = parseFloat(parts[0])
                        const idle = parseFloat(parts[1])
                        if (dashWidget.prevTotal > 0 && total > dashWidget.prevTotal) {
                            const dTotal = total - dashWidget.prevTotal
                            const dIdle = idle - dashWidget.prevIdle
                            dashWidget.cpuPercent = Math.max(0, Math.min(100, Math.round(((dTotal - dIdle) / dTotal) * 100)))
                        }
                        dashWidget.prevTotal = total
                        dashWidget.prevIdle = idle
                    }
                } else if (lineIdx === 1) {
                    const r = parseInt(txt, 10)
                    if (!isNaN(r)) dashWidget.ramPercent = Math.max(0, Math.min(100, r))
                } else if (lineIdx === 2) {
                    const dk = parseInt(txt, 10)
                    if (!isNaN(dk)) dashWidget.diskPercent = Math.max(0, Math.min(100, dk))
                } else {
                    if (txt.indexOf("Volume:") === 0) {
                        const m = txt.match(/Volume:\s*([0-9.]+)/)
                        if (m) dashWidget.volumePercent = Math.max(0, Math.min(100, Math.round(parseFloat(m[1]) * 100)))
                        dashWidget.muted = txt.indexOf("[MUTED]") !== -1
                    } else if (txt.indexOf("%") !== -1) {
                        const pm = txt.match(/([0-9]+)%/)
                        if (pm) dashWidget.volumePercent = Math.max(0, Math.min(100, parseInt(pm[1], 10)))
                    } else if (txt.indexOf("Mute:") === 0) {
                        dashWidget.muted = txt.indexOf("yes") !== -1
                    }
                }
                lineIdx += 1
            }
        }
    }

    // --- Lectura MPRIS vía playerctl ---
    Process {
        id: mprisProc
        command: [
            "sh", "-c",
            "if command -v playerctl >/dev/null 2>&1; then " +
            "  st=$(playerctl status 2>/dev/null || echo 'Stopped'); " +
            "  ti=$(playerctl metadata title 2>/dev/null || echo 'Sin reproducción'); " +
            "  ar=$(playerctl metadata artist 2>/dev/null || echo 'MPRIS'); " +
            "  pos=$(playerctl position 2>/dev/null || echo '0'); " +
            "  len=$(playerctl metadata mpris:length 2>/dev/null || echo '0'); " +
            "  art=$(playerctl metadata mpris:artUrl 2>/dev/null || echo ''); " +
            "  echo \"ART:${art}\"; " +
            "  echo \"STATUS:${st}\"; " +
            "  echo \"TITLE:${ti}\"; " +
            "  echo \"ARTIST:${ar}\"; " +
            "  echo \"POS:${pos}\"; " +
            "  echo \"LEN_US:${len}\"; " +
            "fi"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                const txt = line.trim()
                if (txt.indexOf("ART:") === 0) {
                    let rawArt = txt.replace("ART:", "").trim()
                    if (rawArt.indexOf("file://") === 0) {
                        rawArt = rawArt.replace("file://", "")
                    }
                    dashWidget.mediaArtUrl = rawArt
                } else if (txt.indexOf("STATUS:") === 0) {
                    dashWidget.mediaStatus = txt.replace("STATUS:", "").trim() || "Stopped"
                } else if (txt.indexOf("TITLE:") === 0) {
                    dashWidget.mediaTitle = txt.replace("TITLE:", "").trim() || "Sin reproducción"
                } else if (txt.indexOf("ARTIST:") === 0) {
                    dashWidget.mediaArtist = txt.replace("ARTIST:", "").trim() || "MPRIS"
                } else if (txt.indexOf("POS:") === 0) {
                    if (!dashWidget.isSeeking) {
                        const p = parseFloat(txt.replace("POS:", "").trim())
                        if (!isNaN(p) && p >= 0) dashWidget.mediaPosSec = p
                    }
                } else if (txt.indexOf("LEN_US:") === 0) {
                    const lUs = parseFloat(txt.replace("LEN_US:", "").trim())
                    if (!isNaN(lUs) && lUs > 0) dashWidget.mediaLenSec = lUs / 1000000.0
                    else dashWidget.mediaLenSec = 0
                }
            }
        }
    }

    function setSystemVolume(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)))
        dashWidget.volumePercent = clamped
        dashWidget.muted = clamped === 0
        volumeCanvas.requestPaint()

        volSetProc.command = [
            "sh", "-c",
            "if command -v wpctl >/dev/null 2>&1; then " +
            "  wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " + (clamped / 100).toFixed(2) + "; " +
            "elif command -v pactl >/dev/null 2>&1; then " +
            "  pactl set-sink-mute @DEFAULT_SINK@ 0; pactl set-sink-volume @DEFAULT_SINK@ " + clamped + "%; " +
            "fi"
        ]
        volSetProc.running = true
    }

    function seekMediaToFraction(frac, commitToPlayer) {
        if (dashWidget.mediaLenSec <= 0) return
        const clampedFrac = Math.max(0, Math.min(1, frac))
        const targetSec = clampedFrac * dashWidget.mediaLenSec
        dashWidget.mediaPosSec = targetSec
        mediaWaveCanvas.requestPaint()

        if (commitToPlayer) {
            actionProc.command = [
                "sh", "-c",
                "playerctl position " + targetSec.toFixed(2) + " >/dev/null 2>&1"
            ]
            actionProc.running = true
            mprisRefreshTimer.restart()
        }
    }

    function seekRelativeSeconds(deltaSec) {
        const sign = deltaSec >= 0 ? "+" : "-"
        const absSec = Math.abs(deltaSec)

        if (dashWidget.mediaLenSec > 0) {
            dashWidget.mediaPosSec = Math.max(0, Math.min(dashWidget.mediaLenSec, dashWidget.mediaPosSec + deltaSec))
            mediaWaveCanvas.requestPaint()
        }

        actionProc.command = [
            "sh", "-c",
            "playerctl position " + absSec + sign + " >/dev/null 2>&1"
        ]
        actionProc.running = true
        mprisRefreshTimer.restart()
    }

    function mediaAction(cmd) {
        actionProc.command = ["sh", "-c", "playerctl " + cmd + " >/dev/null 2>&1"]
        actionProc.running = true
        mprisRefreshTimer.restart()
    }

    function toggleBluetooth() {
        const nextState = dashWidget.btPowered ? "off" : "on"
        actionProc.command = ["sh", "-c", "bluetoothctl power " + nextState + " >/dev/null 2>&1"]
        actionProc.running = true
        refreshTimer.restart()
    }

    function toggleDnd() {
        const nextVal = !dashWidget.dndActive
        dashWidget.dndActive = nextVal
        actionProc.command = [
            "sh", "-c",
            "if command -v swaync-client >/dev/null 2>&1; then " +
            "  swaync-client -d " + (nextVal ? "true" : "false") + " >/dev/null 2>&1 || swaync-client -df >/dev/null 2>&1; " +
            "fi"
        ]
        actionProc.running = true
        refreshTimer.restart()
    }

function toggleScreenRecord() {
    if (!dashWidget.recordingActive) {
        dashWidget.recordingActive = true
        const ts = Math.floor(Date.now() / 1000)
        const outFile = "$HOME/Videos/rec_" + ts + ".mp4"
        recordProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/Videos\"; exec wf-recorder --audio=\"bluez_output.41_42_A1_D3_17_7B.1.monitor\" -f \"" + outFile + "\""
        ]
        recordProc.running = true
    } else {
        dashWidget.recordingActive = false
        actionProc.command = [
            "sh", "-c",
            "pkill -INT -x wf-recorder >/dev/null 2>&1 || true"
        ]
        actionProc.running = true
        refreshTimer.restart()
    }
}

    function lockScreen() {
        actionProc.command = [
            "sh", "-c",
            "if command -v hyprlock >/dev/null 2>&1; then hyprlock; else loginctl lock-session; fi"
        ]
        actionProc.running = true
    }

    function powerOffSystem() {
        actionProc.command = ["sh", "-c", "systemctl poweroff"]
        actionProc.running = true
    }

    Process { id: volSetProc }
    Process { id: actionProc }

    Process {
        id: recordProc
        onExited: function() {
            dashWidget.recordingActive = false
        }
    }

    Timer {
        id: refreshTimer
        interval: 400
        repeat: false
        onTriggered: statsProc.running = true
    }

    Timer {
        id: mprisRefreshTimer
        interval: 250
        repeat: false
        onTriggered: mprisProc.running = true
    }

    Component.onCompleted: {
        statsProc.running = true
        mprisProc.running = true
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        mediaWaveCanvas.requestPaint()
        btIconCanvas.requestPaint()
        powerIconCanvas.requestPaint()
        camIconCanvas.requestPaint()
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: statsProc.running = true
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: mprisProc.running = true
    }

    // --- Tarjeta contenedora principal ---
    Rectangle {
        anchors.fill: parent
        radius: 28
        color: dashWidget.surfaceColor
        border.width: 1
        border.color: dashWidget.lineColor
        Behavior on color { ColorAnimation { duration: 400 } }

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 11

            // 1. Reloj y fecha
            Column {
                width: parent.width
                spacing: 2

                Text {
                    text: dashWidget.formattedClock
                    color: dashWidget.textColor
                    font.pixelSize: 48
                    font.bold: true
                    font.letterSpacing: 1.5
                    Behavior on color { ColorAnimation { duration: 400 } }
                }

                Text {
                    text: dashWidget.formattedDate
                    color: dashWidget.subTextColor
                    font.pixelSize: 12
                }
            }

            // 2. Tres anillos: CPU, RAM, Disco
            Rectangle {
                width: parent.width
                height: 104
                radius: 20
                color: dashWidget.tileColor
                border.width: 1
                border.color: dashWidget.lineColor

                Canvas {
                    id: ringsCanvas
                    anchors.fill: parent
                    antialiasing: true

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    function drawRingItem(ctx, cx, cy, r, pct, title) {
                        const thick = 6
                        const startAng = -Math.PI / 2
                        const frac = Math.max(0, Math.min(1, pct / 100))

                        ctx.beginPath()
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                        ctx.lineWidth = thick
                        ctx.strokeStyle = dashWidget.lineColor
                        ctx.stroke()

                        if (frac > 0) {
                            ctx.beginPath()
                            ctx.arc(cx, cy, r, startAng, startAng + Math.PI * 2 * frac, false)
                            ctx.lineWidth = thick
                            ctx.lineCap = "round"
                            ctx.strokeStyle = dashWidget.accentColor
                            ctx.stroke()
                        }

                        ctx.fillStyle = dashWidget.textColor
                        ctx.font = "bold 13px sans-serif"
                        ctx.textAlign = "center"
                        ctx.textBaseline = "middle"
                        ctx.fillText(title, cx, cy)

                        ctx.fillStyle = dashWidget.subTextColor
                        ctx.font = "bold 11px sans-serif"
                        ctx.fillText(pct + "%", cx, cy + r + 14)
                    }

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        if (width <= 0 || height <= 0) return

                        const colW = width / 3
                        const cy = height * 0.42
                        const r = 23

                        drawRingItem(ctx, colW * 0.5, cy, r, dashWidget.cpuPercent, "CPU")
                        drawRingItem(ctx, colW * 1.5, cy, r, dashWidget.ramPercent, "RAM")
                        drawRingItem(ctx, colW * 2.5, cy, r, dashWidget.diskPercent, "DSK")
                    }
                }
            }

            // 3. Barra de volumen estilo píldora con esquinas asimétricas y divisor vertical
            Rectangle {
                id: volCard
                width: parent.width
                height: 54
                radius: 18
                color: dashWidget.tileColor
                border.width: 1
                border.color: dashWidget.lineColor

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
                        const frac = dashWidget.muted ? 0 : Math.max(0, Math.min(1, dashWidget.volumePercent / 100))
                        const activeW = trackW * frac
                        const activeEndX = startX + activeW
                        const divX = Math.min(endX - 3, activeEndX + 5)
                        const remStartX = Math.min(endX - 4, divX + 5)
                        const remW = Math.max(0, endX - remStartX)

                        if (remW > 2) {
                            volCard.roundRectCorners(ctx, remStartX, trackY, remW, trackH, 3, 12, 12, 3)
                            ctx.fillStyle = dashWidget.surfaceColor
                            ctx.fill()
                        }

                        if (activeW > 2) {
                            volCard.roundRectCorners(ctx, startX, trackY, activeW, trackH, 14, 3, 3, 14)
                            ctx.fillStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.accentColor
                            ctx.fill()

                            ctx.beginPath()
                            ctx.moveTo(divX, trackY - 3)
                            ctx.lineTo(divX, trackY + trackH + 3)
                            ctx.lineWidth = 2.5
                            ctx.lineCap = "round"
                            ctx.strokeStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.accentColor
                            ctx.stroke()
                        }

                        const iconX = width - 20
                        ctx.strokeStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.textColor
                        ctx.fillStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.textColor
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

                        if (dashWidget.muted) {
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
                        dashWidget.setSystemVolume(pct)
                    }

                    onPressed: function(mouse) {
                        if (mouse.x >= volCard.barEndX) {
                            dashWidget.muted = !dashWidget.muted
                            volumeCanvas.requestPaint()
                            volSetProc.command = [
                                "sh", "-c",
                                "if command -v wpctl >/dev/null 2>&1; then " +
                                "  wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; " +
                                "elif command -v pactl >/dev/null 2>&1; then " +
                                "  pactl set-sink-mute @DEFAULT_SINK@ toggle; " +
                                "fi"
                            ]
                            volSetProc.running = true
                        } else {
                            applyFromX(mouse.x)
                        }
                    }

                    onPositionChanged: function(mouse) {
                        if (pressed) applyFromX(mouse.x)
                    }

                    onWheel: function(wheel) {
                        const delta = wheel.angleDelta.y > 0 ? 5 : -5
                        dashWidget.setSystemVolume(dashWidget.volumePercent + delta)
                    }
                }
            }

            // 4. Fila de accesos rápidos: Botón Bluetooth y Botón Bloqueo / Apagado
            Row {
                width: parent.width
                height: 68
                spacing: 10

                Rectangle {
                    width: (parent.width - parent.spacing) * 0.62
                    height: parent.height
                    radius: 22
                    color: dashWidget.btPowered ? dashWidget.accentColor : dashWidget.tileColor
                    border.width: 1
                    border.color: dashWidget.btPowered ? dashWidget.accentColor : dashWidget.lineColor
                    scale: btArea.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 220 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 10

                        Canvas {
                            id: btIconCanvas
                            width: 20
                            height: 24
                            anchors.verticalCenter: parent.verticalCenter
                            antialiasing: true
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = dashWidget.btPowered ? dashWidget.accentTextColor : dashWidget.textColor
                                ctx.lineWidth = 2
                                ctx.lineCap = "round"
                                ctx.lineJoin = "round"
                                ctx.beginPath()
                                ctx.moveTo(10, 3)
                                ctx.lineTo(10, 21)
                                ctx.moveTo(10, 3)
                                ctx.lineTo(16, 8)
                                ctx.lineTo(4, 16)
                                ctx.moveTo(10, 21)
                                ctx.lineTo(16, 16)
                                ctx.lineTo(4, 8)
                                ctx.stroke()
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 36
                            spacing: 2

                            Text {
                                text: "Bluetooth"
                                color: dashWidget.btPowered ? dashWidget.accentTextColor : dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                                width: parent.width
                            }

                            Text {
                                text: dashWidget.btSubtitle
                                color: dashWidget.btPowered ? dashWidget.accentTextColor : dashWidget.subTextColor
                                opacity: dashWidget.btPowered ? 0.88 : 1.0
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    MouseArea {
                        id: btArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.toggleBluetooth()
                    }
                }

                Rectangle {
                    width: (parent.width - parent.spacing) * 0.38
                    height: parent.height
                    radius: 22
                    color: powerArea.containsMouse ? dashWidget.lineColor : dashWidget.tileColor
                    border.width: 1
                    border.color: dashWidget.lineColor
                    scale: powerArea.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        Canvas {
                            id: powerIconCanvas
                            width: 20
                            height: 20
                            anchors.horizontalCenter: parent.horizontalCenter
                            antialiasing: true
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = dashWidget.accentColor
                                ctx.lineWidth = 2.2
                                ctx.lineCap = "round"
                                ctx.beginPath()
                                ctx.arc(10, 11, 6.5, Math.PI * 1.25, Math.PI * 1.75, true)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(10, 3)
                                ctx.lineTo(10, 10)
                                ctx.stroke()
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Bloquear"
                            color: dashWidget.textColor
                            font.pixelSize: 13
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: powerArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                dashWidget.powerOffSystem()
                            } else {
                                dashWidget.lockScreen()
                            }
                        }
                    }
                }
            }

            // 5. Fila extra entre Bluetooth y mediaCard: Do Not Disturb (SwayNC) + Recorder
            Row {
                width: parent.width
                height: 64
                spacing: 10

                // Botón Do Not Disturb (SwayNC)
                Rectangle {
                    width: (parent.width - parent.spacing) * 0.64
                    height: parent.height
                    radius: 22
                    color: dashWidget.dndActive ? dashWidget.accentColor : dashWidget.tileColor
                    border.width: 1
                    border.color: dashWidget.dndActive ? dashWidget.accentColor : dashWidget.lineColor
                    scale: dndArea.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            width: 42
                            height: 42
                            radius: 14
                            anchors.verticalCenter: parent.verticalCenter
                            color: dashWidget.dndActive ? dashWidget.surfaceColor : dashWidget.lineColor

                            Rectangle {
                                width: 14
                                height: 3
                                radius: 1.5
                                anchors.centerIn: parent
                                color: dashWidget.dndActive ? dashWidget.accentColor : dashWidget.textColor
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 62
                            spacing: 1

                            Text {
                                width: parent.width
                                text: "Do Not Disturb"
                                color: dashWidget.dndActive ? dashWidget.accentTextColor : dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: dashWidget.dndActive ? "On" : "Off"
                                color: dashWidget.dndActive ? dashWidget.accentTextColor : dashWidget.subTextColor
                                opacity: dashWidget.dndActive ? 0.9 : 1.0
                                font.pixelSize: 11
                            }
                        }
                    }

                    MouseArea {
                        id: dndArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.toggleDnd()
                    }
                }

                // Botón Screen Recorder (wf-recorder)
                Rectangle {
                    width: (parent.width - parent.spacing) * 0.36
                    height: parent.height
                    radius: 22
                    color: dashWidget.recordingActive ? dashWidget.accentColor : dashWidget.tileColor
                    border.width: 1
                    border.color: dashWidget.recordingActive ? dashWidget.accentColor : dashWidget.lineColor
                    scale: recArea.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Canvas {
    id: camIconCanvas
    width: 28
    height: 20
    anchors.centerIn: parent
    antialiasing: true

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const c = dashWidget.recordingActive ? dashWidget.accentTextColor : dashWidget.textColor
        ctx.fillStyle = c

        // Cuerpo de la cámara
        ctx.beginPath()
        ctx.moveTo(4, 4)
        ctx.lineTo(15, 4)
        ctx.quadraticCurveTo(17, 4, 17, 6)
        ctx.lineTo(17, 14)
        ctx.quadraticCurveTo(17, 16, 15, 16)
        ctx.lineTo(4, 16)
        ctx.quadraticCurveTo(2, 16, 2, 14)
        ctx.lineTo(2, 6)
        ctx.quadraticCurveTo(2, 4, 4, 4)
        ctx.closePath()
        ctx.fill()

        // Lente derecha
        ctx.beginPath()
        ctx.moveTo(18, 7.5)
        ctx.lineTo(25, 4.5)
        ctx.lineTo(25, 15.5)
        ctx.lineTo(18, 12.5)
        ctx.closePath()
        ctx.fill()
    }
}

                    MouseArea {
                        id: recArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.toggleScreenRecord()
                    }
                }
            }

            // 6. Reproductor MPRIS abajo del todo con carátula y barra ondulada interactiva
            Rectangle {
                id: mediaCard
                width: parent.width
                height: 118
                radius: 22
                color: dashWidget.tileColor
                border.width: 1
                border.color: dashWidget.lineColor

                property real wavePhase: 0

                Timer {
                    interval: 55
                    running: dashWidget.isPlaying
                    repeat: true
                    onTriggered: {
                        mediaCard.wavePhase += 0.18
                        mediaWaveCanvas.requestPaint()
                    }
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    Row {
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            id: artContainer
                            width: 44
                            height: 44
                            radius: width / 2
                            color: dashWidget.lineColor
                            border.width: 1
                            border.color: dashWidget.accentColor
                            clip: true
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                id: albumArtImg
                                anchors.fill: parent
                                source: dashWidget.mediaArtUrl
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                smooth: true
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "♪"
                                color: dashWidget.accentColor
                                font.pixelSize: 16
                                font.bold: true
                                visible: albumArtImg.status !== Image.Ready
                            }
                        }

                        Column {
                            width: parent.width - artContainer.width - 36 - 20
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                text: dashWidget.mediaTitle
                                color: dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: dashWidget.mediaArtist
                                color: dashWidget.subTextColor
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 18
                            color: dashWidget.accentColor
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: dashWidget.isPlaying ? "❚❚" : "▶"
                                color: dashWidget.accentTextColor
                                font.pixelSize: 13
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashWidget.mediaAction("play-pause")
                            }
                        }
                    }

                    Item {
                        id: seekContainer
                        width: parent.width
                        height: 24

                        readonly property real startX: 6
                        readonly property real endX: width - 6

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
                                const frac = dashWidget.mediaProgress
                                const curX = startX + len * frac
                                const amp = dashWidget.isPlaying ? 3.2 : 1.2
                                const step = 3

                                ctx.beginPath()
                                ctx.moveTo(curX, cy)
                                ctx.lineTo(endX, cy)
                                ctx.lineWidth = 3.5
                                ctx.lineCap = "round"
                                ctx.strokeStyle = dashWidget.lineColor
                                ctx.stroke()

                                if (frac > 0) {
                                    ctx.beginPath()
                                    for (let x = startX; x <= curX; x += step) {
                                        const y = cy + Math.sin((x - startX) * 0.24 - mediaCard.wavePhase) * amp
                                        if (x === startX) ctx.moveTo(x, y)
                                        else ctx.lineTo(x, y)
                                    }
                                    ctx.lineWidth = 4
                                    ctx.lineCap = "round"
                                    ctx.strokeStyle = dashWidget.accentColor
                                    ctx.stroke()
                                }

                                ctx.beginPath()
                                ctx.arc(curX, cy, seekArea.containsMouse || seekArea.pressed ? 6.0 : 4.5, 0, Math.PI * 2, false)
                                ctx.fillStyle = dashWidget.textColor
                                ctx.fill()
                            }
                        }

                        MouseArea {
                            id: seekArea
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: dashWidget.mediaLenSec > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

                            function fracFromX(mouseX) {
                                return (mouseX - seekContainer.startX) / Math.max(1, seekContainer.endX - seekContainer.startX)
                            }

                            onPressed: function(mouse) {
                                if (dashWidget.mediaLenSec <= 0) return
                                dashWidget.isSeeking = true
                                dashWidget.seekMediaToFraction(fracFromX(mouse.x), false)
                            }

                            onPositionChanged: function(mouse) {
                                if (pressed && dashWidget.mediaLenSec > 0) {
                                    dashWidget.seekMediaToFraction(fracFromX(mouse.x), false)
                                }
                            }

                            onReleased: function(mouse) {
                                if (dashWidget.mediaLenSec > 0) {
                                    dashWidget.seekMediaToFraction(fracFromX(mouse.x), true)
                                }
                                dashWidget.isSeeking = false
                            }

                            onCanceled: {
                                dashWidget.isSeeking = false
                            }

                            onWheel: function(wheel) {
                                if (dashWidget.mediaLenSec <= 0) return
                                const stepSec = wheel.angleDelta.y > 0 ? 5 : -5
                                const nextSec = Math.max(0, Math.min(dashWidget.mediaLenSec, dashWidget.mediaPosSec + stepSec))
                                dashWidget.mediaPosSec = nextSec
                                mediaWaveCanvas.requestPaint()
                                actionProc.command = [
                                    "sh", "-c",
                                    "playerctl position " + nextSec.toFixed(2) + " >/dev/null 2>&1"
                                ]
                                actionProc.running = true
                                mprisRefreshTimer.restart()
                            }
                        }
                    }

                    // Controles: -5s / +5s
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 16

                        Rectangle {
                            width: 46
                            height: 22
                            radius: 11
                            color: rew5Area.containsMouse ? dashWidget.lineColor : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: " 5s ◄"
                                color: dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                            }

                            MouseArea {
                                id: rew5Area
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashWidget.seekRelativeSeconds(-5)
                            }
                        }

                        Rectangle {
                            width: 46
                            height: 22
                            radius: 11
                            color: fwd5Area.containsMouse ? dashWidget.lineColor : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "► 5s "
                                color: dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                            }

                            MouseArea {
                                id: fwd5Area
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashWidget.seekRelativeSeconds(5)
                            }
                        }
                    }
                }
            }
        }
    }
}
