import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    implicitWidth: 268
    implicitHeight: 54

    property color bgColor: "#141414"
    property color tileColor: "#1E221D"
    property color lineColor: "#2E352D"
    property color textColor: "#EAEFE8"
    property color subTextColor: "#9BA698"
    property color accentColor: "#B7DF9E"
    property color accentTextColor: "#121810"

    property int selectedIndex: 1
    property string colorMode: "dark" // "dark" | "light"

    Process {
        id: applyProc
        property string cmd: ""
        command: ["sh", "-c", cmd]
    }

    function applyPalette(idx, mode) {
        selectedIndex = idx
        colorMode = mode
        applyProc.cmd =
            "cfg=\"$HOME/.config/waypaper/config.ini\"; " +
            "[ -f \"$cfg\" ] || exit 0; " +
            "if grep -q -- '--source-color-index' \"$cfg\"; then " +
            "  sed -i -E 's/(--source-color-index[[:space:]]+)[0-9]+/\\1" + idx + "/' \"$cfg\"; " +
            "else " +
            "  sed -i -E 's|^(post_command[[:space:]]*=.*)|\\1 --source-color-index " + idx + "|' \"$cfg\"; " +
            "fi; " +
            "if grep -q -- '--mode' \"$cfg\"; then " +
            "  sed -i -E 's/(--mode[[:space:]]+)(dark|light)/\\1" + mode + "/' \"$cfg\"; " +
            "fi; " +
            "wp=$(sed -n 's/^wallpaper[[:space:]]*=[[:space:]]*//p' \"$cfg\" | head -n1); " +
            "wp=\"${wp/#\\~/$HOME}\"; " +
            "[ -n \"$wp\" ] && [ -f \"$wp\" ] && matugen image \"$wp\" --mode " + mode + " --source-color-index " + idx + " >/dev/null 2>&1 &"
        applyProc.running = true
    }

    Rectangle {
        anchors.fill: parent
        radius: 22
        color: root.bgColor
        border.width: 1
        border.color: root.lineColor

        Row {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            Repeater {
                model: [0, 1, 2, 3]

                Rectangle {
                    width: 42
                    height: parent.height
                    radius: 15
                    color: root.selectedIndex === modelData
                        ? root.accentColor
                        : (mArea.containsMouse ? root.lineColor : root.tileColor)
                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: "" + modelData
                        font.pixelSize: 12
                        font.bold: true
                        color: root.selectedIndex === modelData ? root.accentTextColor : root.textColor
                    }

                    MouseArea {
                        id: mArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.applyPalette(modelData, root.colorMode)
                    }
                }
            }

            Rectangle {
                width: 66
                height: parent.height
                radius: 15
                color: root.tileColor
                border.width: 1
                border.color: root.lineColor

                Text {
                    anchors.centerIn: parent
                    text: root.colorMode === "dark" ? "DARK" : "LIGHT"
                    font.pixelSize: 11
                    font.bold: true
                    color: root.accentColor
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const nextMode = root.colorMode === "dark" ? "light" : "dark"
                        root.applyPalette(root.selectedIndex, nextMode)
                    }
                }
            }
        }
    }
}