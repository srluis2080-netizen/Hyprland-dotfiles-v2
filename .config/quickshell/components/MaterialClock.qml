import QtQuick
import QtQuick.Shapes

Item {
    id: mClock

    // Entradas configurables desde shell.qml (por defecto en modo oscuro)
    property date currentTime: new Date()
    property color faceColor: "#141414"
    property color borderColor: "#262626"
    property color hourColor: "#E6E6E6"
    property color minuteColor: "#80D4E6"
    property color secondColor: "#74779F"

    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real baseR: Math.min(width, height) * 0.47
    readonly property real waveAmp: baseR * 0.047
    readonly property int lobes: 12

    readonly property int secs: currentTime.getSeconds()
    readonly property real mins: currentTime.getMinutes() + secs / 60.0
    readonly property real hrs: (currentTime.getHours() % 12) + mins / 60.0

    readonly property real hourAngle: hrs * 30.0
    readonly property real minuteAngle: mins * 6.0
    readonly property real secondAngleRad: (secs * 6.0 - 90.0) * Math.PI / 180.0

    // --- Fondo festoneado oscuro (12 ondas Material You) ---
    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            strokeWidth: 1.5
            strokeColor: mClock.borderColor
            fillColor: mClock.faceColor
            Behavior on fillColor { ColorAnimation { duration: 400 } }
            Behavior on strokeColor { ColorAnimation { duration: 400 } }

            PathPolyline {
                path: {
                    let pts = []
                    const steps = 240
                    for (let i = 0; i <= steps; i++) {
                        const theta = (i / steps) * Math.PI * 2
                        const r = mClock.baseR + mClock.waveAmp * Math.cos(mClock.lobes * theta)
                        pts.push(Qt.point(
                            mClock.cx + r * Math.cos(theta),
                            mClock.cy + r * Math.sin(theta)
                        ))
                    }
                    return pts
                }
            }
        }
    }

    // --- Manecilla de horas (corta, debajo) ---
    Rectangle {
        id: hourHand
        readonly property real handW: mClock.baseR * 0.21
        readonly property real handL: mClock.baseR * 0.56
        width: handW
        height: handL
        radius: handW / 2
        color: mClock.hourColor
        x: mClock.cx - width / 2
        y: mClock.cy - height + width / 2

        transform: Rotation {
            origin.x: hourHand.width / 2
            origin.y: hourHand.height - hourHand.width / 2
            angle: mClock.hourAngle
            Behavior on angle { SpringAnimation { spring: 3; damping: 0.35; modulus: 360 } }
        }
        Behavior on color { ColorAnimation { duration: 400 } }
    }

    // --- Manecilla de minutos (larga, encima) ---
    Rectangle {
        id: minuteHand
        readonly property real handW: mClock.baseR * 0.20
        readonly property real handL: mClock.baseR * 0.80
        width: handW
        height: handL
        radius: handW / 2
        color: mClock.minuteColor
        x: mClock.cx - width / 2
        y: mClock.cy - height + width / 2

        transform: Rotation {
            origin.x: minuteHand.width / 2
            origin.y: minuteHand.height - minuteHand.width / 2
            angle: mClock.minuteAngle
            Behavior on angle { SpringAnimation { spring: 3; damping: 0.35; modulus: 360 } }
        }
        Behavior on color { ColorAnimation { duration: 400 } }
    }

    // --- Punto de segundos orbitando ---
    Rectangle {
    id: secondDot
    readonly property real orbitR: mClock.baseR * 0.83
    width: mClock.baseR * 0.20
    height: width
    radius: width / 2
    color: mClock.secondColor

        x: mClock.cx + orbitR * Math.cos(mClock.secondAngleRad) - width / 2
        y: mClock.cy + orbitR * Math.sin(mClock.secondAngleRad) - height / 3

        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 400 } }
    }
}