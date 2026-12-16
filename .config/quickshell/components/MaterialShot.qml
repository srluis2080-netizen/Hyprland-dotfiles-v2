import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: shotRoot

    property color surfaceColor: "#141414"
    property color tileColor: "#1D1D1D"
    property color lineColor: "#2A2A2A"
    property color textColor: "#F2F2F2"
    property color subTextColor: "#8E8E8E"
    property color accentColor: "#D71921"
    property color accentTextColor: "#F2F2F2"
    property string fontFamily: "Roboto"

    readonly property color safeSurface: (surfaceColor && surfaceColor.toString() !== "") ? surfaceColor : "#141414"
    readonly property color safeTile: (tileColor && tileColor.toString() !== "") ? tileColor : "#1D1D1D"
    readonly property color safeLine: (lineColor && lineColor.toString() !== "") ? lineColor : "#2A2A2A"
    readonly property color safeText: (textColor && textColor.toString() !== "") ? textColor : "#F2F2F2"
    readonly property color safeSubText: (subTextColor && subTextColor.toString() !== "") ? subTextColor : "#8E8E8E"
    readonly property color safeAccent: (accentColor && accentColor.toString() !== "") ? accentColor : "#D71921"
    readonly property color safeAccentText: (accentTextColor && accentTextColor.toString() !== "") ? accentTextColor : "#F2F2F2"

    property string lastShotPath: ""
    property string lastShotMeta: ""
    property bool cardVisible: false
    property string externalEditorCmd: "swappy -f"

    IpcHandler {
        target: "materialshot"
        function region(): void { shotRoot.capture("region") }
        function window(): void { shotRoot.capture("window") }
        function output(): void { shotRoot.capture("output") }
        function clipboardOnly(): void {
            shotRoot.cardVisible = false
            capProc.cmd =
                "dir=\"$HOME/.cache/material-shot\"; " +
                "mkdir -p \"$dir\"; " +
                "file=\"$dir/clip_$(date +%Y%m%d_%H%M%S).png\"; " +
                "hyprshot -m region -o \"$dir\" -f \"$(basename \"$file\")\" --silent >/dev/null 2>&1; " +
                "if [ -s \"$file\" ]; then " +
                "  wl-copy < \"$file\" 2>/dev/null || true; " +
                "  printf '%s\\n' \"$file\"; " +
                "fi"
            capProc.command = ["sh", "-c", capProc.cmd]
            capProc.running = true
        }
    }

    function capture(mode) {
        const m = (mode === "window" || mode === "output") ? mode : "region"
        autoHideTimer.stop()
        shotRoot.cardVisible = false
        capProc.running = false

        capProc.cmd =
            "dir=\"$HOME/Imágenes/Screenshots\"; " +
            "mkdir -p \"$dir\"; " +
            "file=\"$dir/shot_$(date +%Y%m%d_%H%M%S).png\"; " +
            "hyprshot -m " + m + " -o \"$dir\" -f \"$(basename \"$file\")\" --silent >/dev/null 2>&1; " +
            "if [ -s \"$file\" ]; then " +
            "  wl-copy < \"$file\" 2>/dev/null || true; " +
            "  printf '%s\\n' \"$file\"; " +
            "fi"
        capProc.command = ["sh", "-c", capProc.cmd]
        capProc.running = true
    }

    function copyLastShot() {
        if (shotRoot.lastShotPath === "") return
        const safePath = shotRoot.lastShotPath.replace(/'/g, "'\\''")
        actionProc.running = false
        actionProc.command = ["sh", "-c", "wl-copy < '" + safePath + "'"]
        actionProc.running = true
    }

    function deleteLastShot() {
        if (shotRoot.lastShotPath === "") return
        const targetFile = shotRoot.lastShotPath
        const safePath = targetFile.replace(/'/g, "'\\''")
        shotRoot.cardVisible = false
        autoHideTimer.stop()
        shotRoot.lastShotPath = ""
        actionProc.running = false
        actionProc.command = ["sh", "-c", "rm -f -- '" + safePath + "'"]
        actionProc.running = true
    }

    function editLastShot() {
        if (shotRoot.lastShotPath === "") return
        const safePath = shotRoot.lastShotPath.replace(/"/g, '\\"')
        shotRoot.cardVisible = false
        autoHideTimer.stop()
        actionProc.running = false
        actionProc.command = [
            "sh",
            "-c",
            "if command -v swappy >/dev/null 2>&1; then " +
            "  swappy -f \"" + safePath + "\" >/dev/null 2>&1 & " +
            "else " +
            "  " + shotRoot.externalEditorCmd + " \"" + safePath + "\" >/dev/null 2>&1 & " +
            "fi"
        ]
        actionProc.running = true
    }

    Process {
        id: capProc
        property string cmd: ""
        command: ["sh", "-c", cmd]
        stdout: SplitParser {
            onRead: function(line) {
                const p = line.trim()
                if (p.startsWith("/")) {
                    shotRoot.lastShotPath = ""
                    shotRoot.lastShotPath = p
                    shotRoot.lastShotMeta = Qt.formatTime(new Date(), "hh:mm:ss")
                    shotRoot.cardVisible = true
                    autoHideTimer.restart()
                }
            }
        }
    }

    Process {
        id: actionProc
        property string cmd: ""
        command: ["sh", "-c", cmd]
    }

    Timer {
        id: autoHideTimer
        interval: 6000
        repeat: false
        onTriggered: shotRoot.cardVisible = false
    }

    PanelWindow {
        id: cardWin
        visible: shotRoot.cardVisible && shotRoot.lastShotPath !== ""
        implicitWidth: 312
        implicitHeight: 236
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "material-shot-card"

        anchors {
            right: true
            bottom: true
        }
        margins.right: 18
        margins.bottom: 18

        Rectangle {
            width: parent.width
            height: parent.height
            radius: 26
            color: shotRoot.safeSurface
            border.width: 1
            border.color: shotRoot.safeLine

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Rectangle {
                    width: parent.width
                    height: 132
                    radius: 18
                    color: shotRoot.safeTile
                    border.width: 1
                    border.color: shotRoot.safeLine
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: shotRoot.lastShotPath !== "" ? ("file://" + shotRoot.lastShotPath) : ""
                        fillMode: Image.PreserveAspectCrop
                        cache: false
                        asynchronous: true
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: 8
                        radius: 10
                        color: shotRoot.safeSurface
                        opacity: 0.9
                        width: metaText.implicitWidth + 14
                        height: 22

                        Text {
                            id: metaText
                            anchors.centerIn: parent
                            text: "Captura · " + shotRoot.lastShotMeta
                            color: shotRoot.safeText
                            font.family: shotRoot.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        width: 24
                        height: 24
                        radius: 12
                        color: closeCardArea.containsMouse ? shotRoot.safeAccent : shotRoot.safeSurface
                        opacity: 0.92

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 11
                            font.bold: true
                            color: closeCardArea.containsMouse ? shotRoot.safeAccentText : shotRoot.safeText
                        }

                        MouseArea {
                            id: closeCardArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shotRoot.cardVisible = false
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 36
                    spacing: 8

                    Rectangle {
                        width: (parent.width - 16) * 0.44
                        height: parent.height
                        radius: 14
                        color: copyArea.containsMouse ? Qt.lighter(shotRoot.safeAccent, 1.08) : shotRoot.safeAccent

                        Text {
                            anchors.centerIn: parent
                            text: "Copiar"
                            color: shotRoot.safeAccentText
                            font.family: shotRoot.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            id: copyArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shotRoot.copyLastShot()
                        }
                    }

                    Rectangle {
                        width: (parent.width - 16) * 0.34
                        height: parent.height
                        radius: 14
                        color: editArea.containsMouse ? shotRoot.safeLine : shotRoot.safeTile
                        border.width: 1
                        border.color: shotRoot.safeLine

                        Text {
                            anchors.centerIn: parent
                            text: "Editar"
                            color: shotRoot.safeText
                            font.family: shotRoot.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            id: editArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shotRoot.editLastShot()
                        }
                    }

                    Rectangle {
                        width: (parent.width - 16) * 0.22
                        height: parent.height
                        radius: 14
                        color: delArea.containsMouse ? shotRoot.safeLine : shotRoot.safeTile
                        border.width: 1
                        border.color: shotRoot.safeLine

                        Text {
                            anchors.centerIn: parent
                            text: "🗑"
                            color: shotRoot.safeSubText
                            font.pixelSize: 13
                        }

                        MouseArea {
                            id: delArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shotRoot.deleteLastShot()
                        }
                    }
                }
            }
        }
    }
}

