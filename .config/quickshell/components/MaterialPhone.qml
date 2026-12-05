import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: phoneWidget

    // Paleta oscura Material You (compatible con Matugen)
    property color surfaceColor: "#141414"
    property color tileColor: "#1E1E1E"
    property color lineColor: "#2C2C2C"
    property color textColor: "#F2F2F2"
    property color subTextColor: "#8E8E8E"
    property color accentColor: "#D71921"
    property color accentTextColor: "#F2F2F2"
    property string clockFontFamily: "Ndot 57"

    // Estado de KDE Connect / dispositivo
    property string deviceName: "HOT 11 2022"
    property string deviceId: ""
    property int batteryLevel: 75
    property bool connected: false
    property string statusFeedback: ""

    implicitWidth: 224
    implicitHeight: 368

    property bool revealed: true

    opacity: revealed ? 1.0 : 0.0
    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    // --- Consulta estado y batería vía kdeconnect-cli ---
    Process {
        id: kdeStatusProc
        command: [
            "sh", "-c",
            "id_line=$(kdeconnect-cli -a --id-name-only 2>/dev/null | head -n1); " +
            "dev_id=$(echo \"$id_line\" | awk '{print $1}'); " +
            "dev_name=$(echo \"$id_line\" | cut -d' ' -f2-); " +
            "is_reach=$(kdeconnect-cli -a 2>/dev/null | grep -F \"$dev_id\" | grep -c 'reachable'); " +
            "bat=''; " +
            "if [ -n \"$dev_id\" ]; then " +
            "  if command -v qdbus >/dev/null 2>&1; then " +
            "    bat=$(qdbus org.kde.kdeconnect \"/modules/kdeconnect/devices/$dev_id/battery\" org.kde.kdeconnect.device.battery.charge 2>/dev/null); " +
            "  elif command -v gdbus >/dev/null 2>&1; then " +
            "    bat=$(gdbus call --session --dest org.kde.kdeconnect " +
            "      --object-path \"/modules/kdeconnect/devices/$dev_id/battery\" " +
            "      --method org.freedesktop.DBus.Properties.Get " +
            "      org.kde.kdeconnect.device.battery charge 2>/dev/null | grep -oE '[0-9]+' | head -n1); " +
            "  fi; " +
            "fi; " +
            "echo \"ID:${dev_id}|NAME:${dev_name}|REACH:${is_reach:-0}|BAT:${bat:-75}\""
        ]
        stdout: SplitParser {
            onRead: function(line) {
                const txt = line.trim()
                if (txt.indexOf("ID:") !== 0) return

                const parts = txt.split("|")
                const idVal = (parts[0] || "").replace("ID:", "").trim()
                const nameVal = (parts[1] || "").replace("NAME:", "").trim()
                const reachVal = parseInt((parts[2] || "0").replace("REACH:", "").trim(), 10)
                const batVal = parseInt((parts[3] || "").replace("BAT:", "").trim(), 10)

                if (idVal !== "") phoneWidget.deviceId = idVal
                if (nameVal !== "") phoneWidget.deviceName = nameVal
                phoneWidget.connected = reachVal > 0
                if (!isNaN(batVal) && batVal >= 0 && batVal <= 100) {
                    phoneWidget.batteryLevel = batVal
                }
            }
        }
    }

    Process {
        id: actionProc
    }

    Timer {
        id: feedbackTimer
        interval: 2200
        repeat: false
        onTriggered: phoneWidget.statusFeedback = ""
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: kdeStatusProc.running = true
    }

    Component.onCompleted: {
        kdeStatusProc.running = true
    }

    function setFeedback(msg) {
        phoneWidget.statusFeedback = msg
        feedbackTimer.restart()
    }

    function launchScrcpy() {
        setFeedback("SCRCPY USB")
        actionProc.command = ["sh", "-c", "~/Scrips/scrcpy-usb.sh"]
        actionProc.running = true
    }

    function syncClipboard() {
        setFeedback("PORTAPAPELES")
        const targetFlag = phoneWidget.deviceId !== "" ? ("-d '" + phoneWidget.deviceId + "'") : ""
        actionProc.command = [
            "sh", "-c",
            "if command -v wl-paste >/dev/null 2>&1; then " +
            "  clip=$(wl-paste --no-newline 2>/dev/null); " +
            "elif command -v xclip >/dev/null 2>&1; then " +
            "  clip=$(xclip -o -selection clipboard 2>/dev/null); " +
            "fi; " +
            "if [ -n \"$clip\" ]; then " +
            "  printf '%s' \"$clip\" | kdeconnect-cli " + targetFlag + " --share-text - >/dev/null 2>&1; " +
            "else " +
            "  kdeconnect-cli " + targetFlag + " --send-clipboard >/dev/null 2>&1; " +
            "fi"
        ]
        actionProc.running = true
    }

    function reloadWidget() {
        setFeedback("RECARGANDO")
        const targetFlag = phoneWidget.deviceId !== "" ? ("-d '" + phoneWidget.deviceId + "'") : ""
        actionProc.command = [
            "sh", "-c",
            "kdeconnect-cli --refresh >/dev/null 2>&1; " +
            (targetFlag !== "" ? ("kdeconnect-cli " + targetFlag + " --ping >/dev/null 2>&1; ") : "") +
            "true"
        ]
        actionProc.running = true
        kdeStatusProc.running = true
    }

    // --- Cuerpo tipo trasera Pixel 8 ---
    Rectangle {
        anchors.fill: parent
        radius: 28
        color: phoneWidget.surfaceColor
        border.width: 1.5
        border.color: phoneWidget.lineColor
        Behavior on color { ColorAnimation { duration: 400 } }
        Behavior on border.color { ColorAnimation { duration: 400 } }

        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            // 1. Visor horizontal estilo Pixel 8 (cámaras + flash/sensor)
            Rectangle {
                width: parent.width
                height: 58
                radius: 20
                color: phoneWidget.tileColor
                border.width: 1
                border.color: phoneWidget.lineColor
                Behavior on color { ColorAnimation { duration: 400 } }
                Behavior on border.color { ColorAnimation { duration: 400 } }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 18
                    spacing: 12

                    // Cápsula doble de lentes
                    Rectangle {
                        width: 92
                        height: 36
                        radius: 18
                        anchors.verticalCenter: parent.verticalCenter
                        color: phoneWidget.surfaceColor
                        border.width: 1
                        border.color: phoneWidget.lineColor
                        Behavior on color { ColorAnimation { duration: 400 } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 16

                            // Lente principal
                            Rectangle {
                                width: 22
                                height: 22
                                radius: 11
                                color: "#0D0D0F"
                                border.width: 2
                                border.color: "#3A3A42"

                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: 4
                                    anchors.centerIn: parent
                                    color: phoneWidget.accentColor
                                    opacity: 0.8
                                    Behavior on color { ColorAnimation { duration: 400 } }
                                }
                            }

                            // Lente secundaria
                            Rectangle {
                                width: 20
                                height: 20
                                radius: 10
                                color: "#0D0D0F"
                                border.width: 2
                                border.color: "#3A3A42"

                                Rectangle {
                                    width: 7
                                    height: 7
                                    radius: 3.5
                                    anchors.centerIn: parent
                                    color: phoneWidget.textColor
                                    opacity: 0.35
                                }
                            }
                        }
                    }

                    Item { width: 1; height: 1 }

                    // Flash LED + sensor
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 10
                            height: 10
                            radius: 5
                            color: "#D8D4C8"
                            opacity: 0.85
                        }

                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: "#22252A"
                            border.width: 1
                            border.color: "#3E434C"
                        }
                    }
                }
            }

// 2. Información del teléfono + barra vertical continua a la derecha
            Rectangle {
                width: parent.width
                height: 220
                radius: 22
                color: phoneWidget.tileColor
                border.width: 1
                border.color: phoneWidget.lineColor
                Behavior on color { ColorAnimation { duration: 400 } }
                Behavior on border.color { ColorAnimation { duration: 400 } }

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: phoneWidget.statusFeedback !== "" ? phoneWidget.statusFeedback : "MOVIL"
                        color: phoneWidget.statusFeedback !== "" ? phoneWidget.accentColor : phoneWidget.subTextColor
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1.4
                        Behavior on color { ColorAnimation { duration: 250 } }
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Column {
                            width: parent.width - 26
                            spacing: 2

                            Text {
                                text: phoneWidget.deviceName
                                color: phoneWidget.textColor
                                font.pixelSize: 12
                                font.bold: true
                                font.letterSpacing: 0.5
                                elide: Text.ElideRight
                                width: parent.width
                                Behavior on color { ColorAnimation { duration: 400 } }
                            }

                            Text {
                                text: phoneWidget.batteryLevel + "%"
                                color: phoneWidget.textColor
                                font.family: phoneWidget.clockFontFamily
                                font.pixelSize: 36
                                font.bold: true
                                Behavior on color { ColorAnimation { duration: 400 } }
                            }
                        }

                        // Barra vertical continua al lado derecho
                        Item {
                            width: 12
                            height: 150
                            anchors.verticalCenter: parent.verticalCenter

                            Rectangle {
                                anchors.fill: parent
                                radius: 7
                                color: phoneWidget.lineColor
                                Behavior on color { ColorAnimation { duration: 400 } }
                            }

                            Rectangle {
                                readonly property real pct: Math.max(0, Math.min(1, phoneWidget.batteryLevel / 100))
                                width: parent.width
                                height: parent.height * pct
                                y: parent.height - height
                                radius: 7
                                color: phoneWidget.accentColor
                                Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 400 } }
                            }
                        }
                    }

                    // Badge de estado de conexión
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 24
                        width: statusLabel.implicitWidth + 20
                        radius: 12
                        color: phoneWidget.surfaceColor
                        border.width: 1
                        border.color: phoneWidget.connected ? phoneWidget.accentColor : phoneWidget.lineColor
                        Behavior on color { ColorAnimation { duration: 400 } }
                        Behavior on border.color { ColorAnimation { duration: 400 } }

                        Text {
                            id: statusLabel
                            anchors.centerIn: parent
                            text: phoneWidget.connected ? "CONECTADO" : "LISTO"
                            color: phoneWidget.connected ? phoneWidget.textColor : phoneWidget.subTextColor
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 1.0
                            Behavior on color { ColorAnimation { duration: 400 } }
                        }
                    }
                }
            }

            // 3. Fila inferior: Enviar / scrcpy USB, Portapapeles y Recargar
            Row {
                width: parent.width
                height: 54
                spacing: 10

                // Botón 1: scrcpy USB
                Rectangle {
                    width: (parent.width - parent.spacing * 2) / 3
                    height: parent.height
                    radius: 16
                    color: scrcpyArea.containsMouse ? phoneWidget.accentColor : phoneWidget.tileColor
                    border.width: 1
                    border.color: scrcpyArea.containsMouse ? phoneWidget.accentColor : phoneWidget.lineColor
                    scale: scrcpyArea.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰄠"
                            color: scrcpyArea.containsMouse ? phoneWidget.accentTextColor : phoneWidget.textColor
                            font.pixelSize: 15
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "SCRCPY"
                            color: scrcpyArea.containsMouse ? phoneWidget.accentTextColor : phoneWidget.subTextColor
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: scrcpyArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: phoneWidget.launchScrcpy()
                    }
                }

                // Botón 2: Portapapeles
                Rectangle {
                    width: (parent.width - parent.spacing * 2) / 3
                    height: parent.height
                    radius: 16
                    color: clipArea.containsMouse ? phoneWidget.lineColor : phoneWidget.tileColor
                    border.width: 1
                    border.color: phoneWidget.lineColor
                    scale: clipArea.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰆏"
                            color: phoneWidget.textColor
                            font.pixelSize: 15
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "CLIP"
                            color: phoneWidget.subTextColor
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: clipArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: phoneWidget.syncClipboard()
                    }
                }

                // Botón 3: Recargar
                Rectangle {
                    width: (parent.width - parent.spacing * 2) / 3
                    height: parent.height
                    radius: 16
                    color: reloadArea.containsMouse ? phoneWidget.lineColor : phoneWidget.tileColor
                    border.width: 1
                    border.color: phoneWidget.lineColor
                    scale: reloadArea.pressed ? 0.94 : 1.0
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰑓"
                            color: phoneWidget.textColor
                            font.pixelSize: 15
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "RELOAD"
                            color: phoneWidget.subTextColor
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: reloadArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: phoneWidget.reloadWidget()
                    }
                }
            }
        }
    }
}