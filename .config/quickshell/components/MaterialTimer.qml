import QtQuick
import Quickshell.Io

Item {
    id: timerWidget

    // Paleta oscura Material You (compatible con Matugen)
    property color surfaceColor: "#141414"
    property color tileColor: "#1E1E1E"
    property color lineColor: "#2C2C2C"
    property color textColor: "#F2F2F2"
    property color subTextColor: "#8C8C8C"
    property color accentColor: "#D71921"
    property color accentTextColor: "#F2F2F2"
    property string clockFontFamily: "Roboto"

    // Estado del temporizador
    property var presetsMinutes: [15, 30, 45, 60]
    property int selectedMinutes: 30
    property int totalSeconds: selectedMinutes * 60
    property int remainingSeconds: totalSeconds
    property bool running: false
    property int sessionCount: 1
    property string alarmSoundPath: ""

    // Progreso objetivo según segundos restantes (0.0 a 1.0)
    readonly property real targetProgress: totalSeconds > 0
        ? Math.max(0, Math.min(1, remainingSeconds / totalSeconds))
        : 0

    // Progreso interpolado para que el anillo avance suave estilo Material You
    property real smoothProgress: totalSeconds > 0
        ? Math.max(0, Math.min(1, remainingSeconds / totalSeconds))
        : 0

    // Marca de tiempo (ms) del último tick de 1 segundo
    property real lastTickMs: 0

    readonly property string formattedTime: {
        const m = Math.floor(remainingSeconds / 60)
        const s = remainingSeconds % 60
        return (m < 10 ? "0" + m : "" + m) + ":" + (s < 10 ? "0" + s : "" + s)
    }

    implicitWidth: 270
    implicitHeight: 310

    onSmoothProgressChanged: ringCanvas.requestPaint()
    onRunningChanged: {
        if (running) {
            lastTickMs = Date.now()
            smoothAnimTimer.running = true
        }
    }
    onAccentColorChanged: {
        ringCanvas.requestPaint()
        playIconCanvas.requestPaint()
    }
    onAccentTextColorChanged: playIconCanvas.requestPaint()
    onLineColorChanged: ringCanvas.requestPaint()
    onTextColorChanged: resetIconCanvas.requestPaint()

    function syncVisualProgress() {
        smoothProgress = targetProgress
        ringCanvas.requestPaint()
    }

    function selectPreset(mins) {
        const clamped = Math.max(1, Math.min(240, Math.round(mins)))
        running = false
        selectedMinutes = clamped
        totalSeconds = clamped * 60
        remainingSeconds = totalSeconds
        syncVisualProgress()
    }

    function setCustomMinutes(mins) {
        selectPreset(mins)
    }

    function resetTimer() {
        running = false
        remainingSeconds = totalSeconds
    }

    Process {
        id: alarmProc
    }

    function triggerAlarm() {
        const msg = "Se completó la sesión " + timerWidget.sessionCount + " (" + timerWidget.selectedMinutes + "m)"
        const cmd = timerWidget.alarmSoundPath !== ""
            ? "notify-send -a 'Quickshell Timer' 'Temporizador terminado' '" + msg + "'; " +
              "(pw-play '" + timerWidget.alarmSoundPath + "' || paplay '" + timerWidget.alarmSoundPath + "' || ffplay -nodisp -autoexit '" + timerWidget.alarmSoundPath + "') >/dev/null 2>&1 &"
            : "notify-send -a 'Quickshell Timer' 'Temporizador terminado' '" + msg + "'"
        alarmProc.command = ["sh", "-c", cmd]
        alarmProc.running = true
    }

    Timer {
        id: countdown
        interval: 1000
        running: timerWidget.running && timerWidget.remainingSeconds > 0
        repeat: true
        onTriggered: {
            timerWidget.lastTickMs = Date.now()
            if (timerWidget.remainingSeconds > 0) {
                timerWidget.remainingSeconds -= 1
                if (timerWidget.remainingSeconds === 0) {
                    timerWidget.running = false
                    timerWidget.sessionCount += 1
                    timerWidget.triggerAlarm()
                }
            }
        }
    }

    Timer {
        id: smoothAnimTimer
        interval: 30
        running: true
        repeat: true
        onTriggered: {
            let goal = timerWidget.targetProgress
            if (timerWidget.running && timerWidget.totalSeconds > 0 && timerWidget.remainingSeconds > 0) {
                const elapsedSec = Math.min(1.0, Math.max(0.0, (Date.now() - timerWidget.lastTickMs) / 1000.0))
                const exactRem = Math.max(0, timerWidget.remainingSeconds - elapsedSec)
                goal = Math.max(0, Math.min(1, exactRem / timerWidget.totalSeconds))
            }

            const diff = goal - timerWidget.smoothProgress
            if (Math.abs(diff) < 0.0005) {
                if (timerWidget.smoothProgress !== goal) {
                    timerWidget.smoothProgress = goal
                }
                return
            }

            const factor = timerWidget.running ? 0.35 : 0.22
            timerWidget.smoothProgress += diff * factor
        }
    }

    Component.onCompleted: {
        lastTickMs = Date.now()
        syncVisualProgress()
        resetIconCanvas.requestPaint()
        playIconCanvas.requestPaint()
    }

    Column {
        anchors.centerIn: parent
        spacing: 14

        // --- Bloque superior: círculo con anillo + botón reinicio + botón play/pausa ---
        Item {
            id: dialArea
            width: 246
            height: 236
            anchors.horizontalCenter: parent.horizontalCenter

            // Círculo oscuro principal
            Rectangle {
                id: mainCircle
                width: 224
                height: 224
                radius: width / 2
                anchors.centerIn: parent
                color: timerWidget.surfaceColor
                border.width: 1
                border.color: timerWidget.lineColor
                Behavior on color { ColorAnimation { duration: 400 } }

                // Anillo de progreso fluido que se va acabando según pasa el tiempo
                Canvas {
                    id: ringCanvas
                    anchors.fill: parent
                    antialiasing: true

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const w = width
                        const h = height
                        if (w <= 0 || h <= 0) return

                        const cx = w / 2
                        const cy = h / 2
                        const thick = 7
                        const r = (Math.min(w, h) / 2) - 16

                        // Pista base
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                        ctx.lineWidth = thick
                        ctx.strokeStyle = timerWidget.lineColor
                        ctx.stroke()

                        // Arco restante fluido
                        if (timerWidget.smoothProgress > 0) {
                            const startAng = -Math.PI / 2
                            const endAng = startAng + (Math.PI * 2 * timerWidget.smoothProgress)
                            ctx.beginPath()
                            ctx.arc(cx, cy, r, startAng, endAng, false)
                            ctx.lineWidth = thick
                            ctx.lineCap = "round"
                            ctx.strokeStyle = timerWidget.accentColor
                            ctx.stroke()
                        }
                    }
                }

                // Textos centrales
                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "TEMPORIZADOR"
                        color: timerWidget.subTextColor
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1.1
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: timerWidget.formattedTime
                        color: timerWidget.textColor
                        font.family: timerWidget.clockFontFamily
                        font.pixelSize: 38
                        font.bold: true
                        Behavior on color { ColorAnimation { duration: 400 } }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "SESION " + timerWidget.sessionCount
                        color: timerWidget.subTextColor
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1.0
                    }
                }
            }

            // Botón cuadrado redondeado arriba a la derecha (Reiniciar)
            Rectangle {
                id: resetBtn
                width: 44
                height: 44
                radius: 14
                anchors.top: parent.top
                anchors.right: parent.right
                color: resetArea.containsMouse ? timerWidget.lineColor : timerWidget.tileColor
                border.width: 1
                border.color: timerWidget.lineColor
                Behavior on color { ColorAnimation { duration: 200 } }

                Canvas {
                    id: resetIconCanvas
                    width: 20
                    height: 20
                    anchors.centerIn: parent
                    antialiasing: true
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        ctx.strokeStyle = timerWidget.textColor
                        ctx.lineWidth = 2.2
                        ctx.lineCap = "round"

                        // Arco superior + flecha
                        ctx.beginPath()
                        ctx.arc(10, 10, 6, Math.PI * 1.15, Math.PI * 0.1, false)
                        ctx.stroke()
                        ctx.beginPath()
                        ctx.moveTo(14, 4)
                        ctx.lineTo(16.5, 7)
                        ctx.lineTo(13, 8)
                        ctx.stroke()

                        // Arco inferior + flecha
                        ctx.beginPath()
                        ctx.arc(10, 10, 6, Math.PI * 0.15, Math.PI * 1.1, false)
                        ctx.stroke()
                        ctx.beginPath()
                        ctx.moveTo(6, 16)
                        ctx.lineTo(3.5, 13)
                        ctx.lineTo(7, 12)
                        ctx.stroke()
                    }
                }

                MouseArea {
                    id: resetArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: timerWidget.resetTimer()
                }
            }

            // Botón cuadrado redondeado abajo a la izquierda (Play / Pausa)
            Rectangle {
                id: playBtn
                width: 44
                height: 44
                radius: 14
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                color: timerWidget.accentColor
                scale: playArea.pressed ? 0.94 : 1.0
                Behavior on color { ColorAnimation { duration: 300 } }
                Behavior on scale { NumberAnimation { duration: 100 } }

                // Triángulo Play
                Canvas {
                    id: playIconCanvas
                    visible: !timerWidget.running
                    width: 18
                    height: 18
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 1
                    antialiasing: true
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        ctx.fillStyle = timerWidget.accentTextColor
                        ctx.beginPath()
                        ctx.moveTo(4, 2)
                        ctx.lineTo(16, 9)
                        ctx.lineTo(4, 16)
                        ctx.closePath()
                        ctx.fill()
                    }
                }

                // Barras Pausa
                Row {
                    visible: timerWidget.running
                    anchors.centerIn: parent
                    spacing: 4
                    Rectangle { width: 4; height: 14; radius: 2; color: timerWidget.accentTextColor }
                    Rectangle { width: 4; height: 14; radius: 2; color: timerWidget.accentTextColor }
                }

                MouseArea {
                    id: playArea
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (timerWidget.remainingSeconds === 0) {
                            timerWidget.remainingSeconds = timerWidget.totalSeconds
                            timerWidget.smoothProgress = timerWidget.targetProgress
                        }
                        timerWidget.running = !timerWidget.running
                    }
                }
            }
        }

        // --- Fila inferior de píldoras de tiempo (15m, 30m, 45m, 60m) ---
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            Repeater {
                model: timerWidget.presetsMinutes

                Rectangle {
                    readonly property bool isSelected: timerWidget.selectedMinutes === modelData
                    width: 56
                    height: 32
                    radius: height / 2
                    color: isSelected ? timerWidget.accentColor : (pillMouse.containsMouse ? timerWidget.lineColor : timerWidget.tileColor)
                    border.width: isSelected ? 0 : 1
                    border.color: timerWidget.lineColor

                    Behavior on color { ColorAnimation { duration: 220 } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData + "m"
                        color: isSelected ? timerWidget.accentTextColor : timerWidget.subTextColor
                        font.pixelSize: 12
                        font.bold: true
                        Behavior on color { ColorAnimation { duration: 220 } }
                    }

                    MouseArea {
                        id: pillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: timerWidget.selectPreset(modelData)
                    }
                }
            }
        }

        // --- Fila inferior: selector personalizado (- [N min] +) ---
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            // Botón menos (-)
            Rectangle {
                width: 34
                height: 32
                radius: 16
                color: minusArea.containsMouse ? timerWidget.lineColor : timerWidget.tileColor
                border.width: 1
                border.color: timerWidget.lineColor
                scale: minusArea.pressed ? 0.94 : 1.0
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 90 } }

                Text {
                    anchors.centerIn: parent
                    text: "−"
                    color: timerWidget.textColor
                    font.pixelSize: 16
                    font.bold: true
                }

                MouseArea {
                    id: minusArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: timerWidget.setCustomMinutes(timerWidget.selectedMinutes - 1)
                }
            }

            // Cápsula central con minutos + unidad "min" (soporta rueda del ratón)
            Rectangle {
                width: 138
                height: 32
                radius: 16
                color: timerWidget.tileColor
                border.width: 1
                border.color: timerWidget.lineColor

                Row {
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        id: minValueText
                        text: timerWidget.selectedMinutes
                        color: timerWidget.textColor
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Text {
                        text: "min"
                        color: timerWidget.subTextColor
                        font.pixelSize: 11
                        font.bold: true
                        anchors.baseline: minValueText.baseline
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.SizeHorCursor
                    onWheel: function(wheel) {
                        const step = wheel.angleDelta.y > 0 ? 1 : -1
                        timerWidget.setCustomMinutes(timerWidget.selectedMinutes + step)
                    }
                }
            }

            // Botón más (+)
            Rectangle {
                width: 34
                height: 32
                radius: 16
                color: plusArea.containsMouse ? timerWidget.lineColor : timerWidget.tileColor
                border.width: 1
                border.color: timerWidget.lineColor
                scale: plusArea.pressed ? 0.94 : 1.0
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 90 } }

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: timerWidget.textColor
                    font.pixelSize: 16
                    font.bold: true
                }

                MouseArea {
                    id: plusArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: timerWidget.setCustomMinutes(timerWidget.selectedMinutes + 1)
                }
            }
        }
    }
}