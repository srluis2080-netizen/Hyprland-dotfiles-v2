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

    // Estado del sistema, audio y bluetooth
    property int cpuPercent: 6
    property int ramPercent: 21
    property int diskPercent: 35
    property int volumePercent: 50
    property bool muted: false

    property bool btPowered: false
    property string btDeviceName: "Sin dispositivo"
    property int btBattery: -1 // -1 si no reporta batería

    // Variables internas para cálculo delta de CPU
    property real prevIdle: 0
    property real prevTotal: 0

    implicitWidth: 276
    implicitHeight: 420

    onCpuPercentChanged: ringsCanvas.requestPaint()
    onRamPercentChanged: ringsCanvas.requestPaint()
    onDiskPercentChanged: ringsCanvas.requestPaint()
    onAccentColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        btIconCanvas.requestPaint()
        powerIconCanvas.requestPaint()
    }
    onLineColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
    }
    onTextColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        btIconCanvas.requestPaint()
        powerIconCanvas.requestPaint()
    }
    onVolumePercentChanged: volumeCanvas.requestPaint()
    onMutedChanged: volumeCanvas.requestPaint()
    onBtPoweredChanged: btIconCanvas.requestPaint()

    // --- Reloj y fecha ---
    SystemClock {
        id: dashClock
        precision: SystemClock.Seconds
    }

    readonly property string formattedClock: {
        const d = dashClock.date
        const rawHours = d.getHours()
        const ampm = rawHours >= 12 ? "PM" : "AM"
        const h12 = rawHours % 12 || 12 // Convierte 0 en 12
        const hh = String(h12).padStart(2, "0")
        const mm = String(d.getMinutes()).padStart(2, "0")
        const ss = String(d.getSeconds()).padStart(2, "0")
        return hh + ":" + mm +  " " + ampm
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

    // --- Lectura de CPU, RAM, Disco, Volumen y Bluetooth ---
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
            "fi"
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
                    if (nameVal !== "") {
                        dashWidget.btDeviceName = nameVal
                    } else {
                        dashWidget.btDeviceName = "Sin dispositivo"
                    }
                    const parsedBat = parseInt(batVal, 10)
                    dashWidget.btBattery = (!isNaN(parsedBat) && parsedBat >= 0 && parsedBat <= 100) ? parsedBat : -1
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

    function toggleBluetooth() {
        const nextState = dashWidget.btPowered ? "off" : "on"
        actionProc.command = ["sh", "-c", "bluetoothctl power " + nextState + " >/dev/null 2>&1"]
        actionProc.running = true
        refreshTimer.restart()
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

    Process {
        id: volSetProc
    }

    Process {
        id: actionProc
    }

    Timer {
        id: refreshTimer
        interval: 400
        repeat: false
        onTriggered: statsProc.running = true
    }

    Component.onCompleted: {
        statsProc.running = true
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        btIconCanvas.requestPaint()
        powerIconCanvas.requestPaint()
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: statsProc.running = true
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
            spacing: 12

            // 1. Reloj y fecha
            Column {
                width: parent.width
                spacing: 2

                Text {
                    text: dashWidget.formattedClock
                    color: dashWidget.textColor
                    font.pixelSize: 50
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
                height: 108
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
                        const r = 24

                        drawRingItem(ctx, colW * 0.5, cy, r, dashWidget.cpuPercent, "CPU")
                        drawRingItem(ctx, colW * 1.5, cy, r, dashWidget.ramPercent, "RAM")
                        drawRingItem(ctx, colW * 2.5, cy, r, dashWidget.diskPercent, "DSK")
                    }
                }
            }

           // 3. Barra de volumen tipo wave (interactiva: clic, arrastre y rueda)
            Rectangle {
                id: volCard
                width: parent.width
                height: 64
                radius: 20
                color: dashWidget.tileColor
                border.width: 1
                border.color: dashWidget.lineColor

                readonly property real barStartX: 48
                readonly property real barEndX: width - 20
                property real wavePhase: 0

                Timer {
                    interval: 60
                    running: true
                    repeat: true
                    onTriggered: {
                        volCard.wavePhase += dashWidget.muted ? 0.05 : 0.16
                        volumeCanvas.requestPaint()
                    }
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
                        const iconX = 30
                        const barStartX = volCard.barStartX
                        const barEndX = volCard.barEndX
                        const barLen = Math.max(20, barEndX - barStartX)
                        const frac = dashWidget.muted ? 0 : (dashWidget.volumePercent / 100)
                        const activeEndX = barStartX + barLen * frac

                        // Ícono de bocina (clic en su zona mutea/desmutea)
                        ctx.fillStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.accentColor
                        ctx.beginPath()
                        ctx.moveTo(iconX - 6, cy - 4)
                        ctx.lineTo(iconX - 1, cy - 4)
                        ctx.lineTo(iconX + 4, cy - 9)
                        ctx.lineTo(iconX + 4, cy + 9)
                        ctx.lineTo(iconX - 1, cy + 4)
                        ctx.lineTo(iconX - 6, cy + 4)
                        ctx.closePath()
                        ctx.fill()

                        if (dashWidget.muted) {
                            ctx.strokeStyle = dashWidget.subTextColor
                            ctx.lineWidth = 1.8
                            ctx.lineCap = "round"
                            ctx.beginPath()
                            ctx.moveTo(iconX + 6, cy - 4)
                            ctx.lineTo(iconX + 11, cy + 4)
                            ctx.moveTo(iconX + 11, cy - 4)
                            ctx.lineTo(iconX + 6, cy + 4)
                            ctx.stroke()
                        } else {
                            ctx.strokeStyle = dashWidget.accentColor
                            ctx.lineWidth = 1.8
                            ctx.lineCap = "round"
                            ctx.beginPath()
                            ctx.arc(iconX + 5, cy, 5, -0.7, 0.7, false)
                            ctx.stroke()
                        }

                        // Pista restante en onda suave
                        ctx.beginPath()
                        const step = 3
                        for (let x = barStartX; x <= barEndX; x += step) {
                            const waveY = cy + Math.sin((x - barStartX) * 0.22 - volCard.wavePhase) * 2.2
                            if (x === barStartX) ctx.moveTo(x, waveY)
                            else ctx.lineTo(x, waveY)
                        }
                        ctx.lineWidth = 3
                        ctx.lineCap = "round"
                        ctx.strokeStyle = dashWidget.lineColor
                        ctx.stroke()

                        // Progreso activo en onda marcada
                        if (frac > 0) {
                            ctx.beginPath()
                            for (let x = barStartX; x <= activeEndX; x += step) {
                                const waveY = cy + Math.sin((x - barStartX) * 0.22 - volCard.wavePhase) * 3.4
                                if (x === barStartX) ctx.moveTo(x, waveY)
                                else ctx.lineTo(x, waveY)
                            }
                            ctx.lineWidth = 3.5
                            ctx.lineCap = "round"
                            ctx.strokeStyle = dashWidget.accentColor
                            ctx.stroke()
                        }

                        // Tirador circular
                        ctx.beginPath()
                        ctx.arc(activeEndX, cy, volArea.containsMouse || volArea.pressed ? 7.5 : 6.5, 0, Math.PI * 2, false)
                        ctx.fillStyle = dashWidget.textColor
                        ctx.fill()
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
                        // Si se pulsa directamente sobre el ícono de bocina, alterna mute
                        if (mouse.x < volCard.barStartX - 6) {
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
                        if (pressed) {
                            applyFromX(mouse.x)
                        }
                    }

                    onWheel: function(wheel) {
                        const delta = wheel.angleDelta.y > 0 ? 5 : -5
                        dashWidget.setSystemVolume(dashWidget.volumePercent + delta)
                    }
                }
            }
            // 4. Fila inferior: Botón Bluetooth (dispositivo + batería) y Botón Bloqueo / Apagado
            Row {
                width: parent.width
                height: 76
                spacing: 10

                // Botón Bluetooth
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

                // Botón Bloqueo (clic) / Apagado (clic derecho)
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
                        spacing: 4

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
                            font.pixelSize: 15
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
        }
    }
}