import QtQuick
import Quickshell.Io

Item {
    id: weatherWidget

    property real latitude: -2.1346
    property real longitude: -79.5942
    property int refreshIntervalMs: 1800000 // cada 30 min

    // Paleta oscura Material You (compatible con Matugen)
    property color pebbleColor: "#141414"
    property color borderColor: "#262626"
    property color tempColor: "#E6E6E6"
    property color moonColor: "#8FA8C8"
    property color cloudColor: "#D8DEE6"
    property color sunColor: "#E6B85C"

    property int temperature: 25
    property int weatherCode: 2 // WMO: 0 despejado, 1-3 poco nublado/nublado, 45+ niebla, 51+ lluvia, 95+ tormenta

    readonly property bool isNight: {
        const h = new Date().getHours()
        return h < 6 || h >= 18
    }
    readonly property bool isClear: weatherCode === 0 || weatherCode === 1
    readonly property bool isRain: (weatherCode >= 51 && weatherCode <= 67) || (weatherCode >= 80 && weatherCode <= 82)
    readonly property bool isStorm: weatherCode >= 95

    onPebbleColorChanged: pebbleCanvas.requestPaint()
    onBorderColorChanged: pebbleCanvas.requestPaint()
    onTemperatureChanged: glyphCanvas.requestPaint()
    onWeatherCodeChanged: glyphCanvas.requestPaint()
    onMoonColorChanged: glyphCanvas.requestPaint()
    onCloudColorChanged: glyphCanvas.requestPaint()
    onSunColorChanged: glyphCanvas.requestPaint()

    Process {
        id: weatherProc
        command: [
            "sh", "-c",
            "curl -fsSL 'https://api.open-meteo.com/v1/forecast?latitude=" +
            weatherWidget.latitude + "&longitude=" + weatherWidget.longitude +
            "&current=temperature_2m,weather_code' 2>/dev/null"
        ]
        stdout: SplitParser {
            onRead: line => {
                if (!line || line.trim() === "") return
                try {
                    const data = JSON.parse(line)
                    if (data.current) {
                        if (typeof data.current.temperature_2m === "number") {
                            weatherWidget.temperature = Math.round(data.current.temperature_2m)
                        }
                        if (typeof data.current.weather_code === "number") {
                            weatherWidget.weatherCode = data.current.weather_code
                            glyphCanvas.requestPaint()
                        }
                    }
                } catch (e) {
                    console.log("Error parseando clima:", e)
                }
            }
        }
    }

    Component.onCompleted: {
        weatherProc.running = true
        pebbleCanvas.requestPaint()
        glyphCanvas.requestPaint()
    }

    Timer {
        interval: weatherWidget.refreshIntervalMs
        running: true
        repeat: true
        onTriggered: weatherProc.running = true
    }

    // --- Silueta orgánica asimétrica tipo piedra / pebble ---
    Canvas {
        id: pebbleCanvas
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

            ctx.beginPath()
            // Punto inicial en la curva superior
            ctx.moveTo(w * 0.56, h * 0.09)
            
            // Lóbulo superior derecho (más amplio y circular como en la referencia)
            ctx.bezierCurveTo(w * 0.77, h * 0.09, w * 0.91, h * 0.25, w * 0.89, h * 0.46)
            
            // Diagonal inferior derecha hacia la base
            ctx.bezierCurveTo(w * 0.88, h * 0.63, w * 0.71, h * 0.78, w * 0.58, h * 0.86)
            
            // Lóbulo inferior izquierdo (base redondeada e inclinada)
            ctx.bezierCurveTo(w * 0.43, h * 0.94, w * 0.24, h * 0.90, w * 0.15, h * 0.75)
            
            // Diagonal superior izquierda regresando al inicio
            ctx.bezierCurveTo(w * 0.06, h * 0.59, w * 0.11, h * 0.41, w * 0.24, h * 0.28)
            ctx.bezierCurveTo(w * 0.35, h * 0.17, w * 0.44, h * 0.09, w * 0.56, h * 0.09)
            
            ctx.closePath()

            ctx.fillStyle = weatherWidget.pebbleColor.toString()
            ctx.fill()

            ctx.lineWidth = 1.5
            ctx.strokeStyle = weatherWidget.borderColor.toString()
            ctx.stroke()
        }
    }


    // --- Temperatura grande con símbolo de grado ---
    Item {
        id: tempContainer
        width: tempRow.implicitWidth
        height: tempRow.implicitHeight
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: weatherWidget.width * 0.06
        anchors.verticalCenterOffset: -weatherWidget.height * 0.11

        Row {
            id: tempRow
            spacing: 1

            Text {
                text: weatherWidget.temperature
                color: weatherWidget.tempColor
                font.pixelSize: Math.min(weatherWidget.width, weatherWidget.height) * 0.29
                font.weight: Font.Bold
            }

            Text {
                text: "°"
                color: weatherWidget.tempColor
                font.pixelSize: Math.min(weatherWidget.width, weatherWidget.height) * 0.21
                font.weight: Font.Bold
                anchors.top: parent.top
                anchors.topMargin: height * 0.03
            }
        }
    }

    // --- Ícono del clima actual (sol / luna / nube / lluvia / tormenta) ---
    Canvas {
        id: glyphCanvas
        readonly property real s: Math.min(weatherWidget.width, weatherWidget.height) * 0.34
        width: s
        height: s
        x: weatherWidget.width * 0.22
        y: weatherWidget.height * 0.47
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function drawPillDrop(ctx, cx, topY, w, h, col) {
            const r = w / 2
            ctx.fillStyle = col
            ctx.beginPath()
            ctx.arc(cx, topY + r, r, Math.PI, 0, false)
            ctx.lineTo(cx + r, topY + h - r)
            ctx.arc(cx, topY + h - r, r, 0, Math.PI, false)
            ctx.closePath()
            ctx.fill()
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const s = width
            if (s <= 0) return

            // 1. Sol o luna detrás de la nube
            if (weatherWidget.isNight) {
                ctx.beginPath()
                ctx.arc(s * 0.60, s * 0.36, s * 0.25, 0, Math.PI * 2)
                ctx.fillStyle = weatherWidget.moonColor.toString()
                ctx.fill()

                ctx.globalCompositeOperation = "destination-out"
                ctx.beginPath()
                ctx.arc(s * 0.72, s * 0.27, s * 0.21, 0, Math.PI * 2)
                ctx.fill()
                ctx.globalCompositeOperation = "source-over"
            } else {
                // Sol (brilla completo si está despejado, o asomado detrás de la nube si hay nubes)
                const sunR = weatherWidget.isClear ? s * 0.28 : s * 0.21
                const sunX = weatherWidget.isClear ? s * 0.52 : s * 0.62
                const sunY = weatherWidget.isClear ? s * 0.52 : s * 0.36
                ctx.beginPath()
                ctx.arc(sunX, sunY, sunR, 0, Math.PI * 2)
                ctx.fillStyle = weatherWidget.sunColor.toString()
                ctx.fill()
            }

            // 2. Nube si no está totalmente despejado
            if (!weatherWidget.isClear) {
                const c = weatherWidget.cloudColor.toString()
                ctx.fillStyle = c

                // Base plana inferior + lóbulos redondeados
                ctx.beginPath()
                ctx.arc(s * 0.32, s * 0.62, s * 0.15, Math.PI * 0.5, Math.PI * 1.5, false)
                ctx.arc(s * 0.48, s * 0.52, s * 0.20, Math.PI * 1.15, Math.PI * 1.95, false)
                ctx.arc(s * 0.66, s * 0.62, s * 0.15, Math.PI * 1.5, Math.PI * 0.5, false)
                ctx.lineTo(s * 0.32, s * 0.77)
                ctx.closePath()
                ctx.fill()
            }

            // 3. Gotas si hay lluvia o tormenta
            if (weatherWidget.isRain || weatherWidget.isStorm) {
                const dropCol = weatherWidget.moonColor.toString()
                drawPillDrop(ctx, s * 0.36, s * 0.81, s * 0.06, s * 0.14, dropCol)
                drawPillDrop(ctx, s * 0.50, s * 0.81, s * 0.06, s * 0.14, dropCol)
                drawPillDrop(ctx, s * 0.64, s * 0.81, s * 0.06, s * 0.14, dropCol)
            }
        }
    }
}