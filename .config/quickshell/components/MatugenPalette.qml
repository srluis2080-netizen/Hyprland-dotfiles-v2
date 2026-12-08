import QtQuick
import Quickshell
import Quickshell.Io

// Selector de color fuente de matugen (--source-color-index 0..3)
// Cada muestra enseña la paleta REAL que saldría con ese índice, como el selector
// de Material You: un círculo partido en primary (mitad superior), secondary
// (abajo izquierda) y tertiary (abajo derecha).
// La ficha elegida se "transforma" en círculo y muestra un check sobre el primary.
Item {
    id: root
    implicitWidth: 290
    implicitHeight: col.implicitHeight + 25

    // ── Tema del módulo (pásalo desde fuera si ya lo generas con matugen) ──
    property color bgColor: "#141414"
    property color tileColor: "#1E221D"
    property color lineColor: "#2E352D"
    property color textColor: "#EAEFE8"
    property color subTextColor: "#9BA698"
    property color accentColor: "#B7DF9E"
    property color accentTextColor: "#121810"
    property string fontFamily: "Ndot 57"
    property bool showLabels: true

    // ── Estado ──
    property int selectedIndex: 1
    property string colorMode: "dark" // "dark" | "light"
    // [{ primary, container, onPrimary }, ...] x4  (null mientras carga)
    property var palettes: [null, null, null, null]
    property bool _dirty: false

    Component.onCompleted: refresh()

    // ── Aplicar paleta (igual que tu versión anterior) ──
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

    function setMode(mode) {
        if (mode === colorMode) return
        applyPalette(selectedIndex, mode)
        refresh()
    }

    // ── Leer los 4 colores que saca matugen (dry-run, no toca nada) ──
    Process {
        id: palProc
        property string runMode: "dark"
        stdout: StdioCollector {
            onStreamFinished: root.parsePalettes(text, palProc.runMode)
        }
        onExited: {
            if (root._dirty) {
                root._dirty = false
                root.refresh()
            }
        }
    }

    function listScript(mode) {
        return "cfg=\"$HOME/.config/waypaper/config.ini\"; " +
            "[ -f \"$cfg\" ] || exit 0; " +
            "wp=$(sed -n 's/^wallpaper[[:space:]]*=[[:space:]]*//p' \"$cfg\" | head -n1); " +
            "wp=\"${wp/#\\~/$HOME}\"; " +
            "[ -n \"$wp\" ] && [ -f \"$wp\" ] || exit 0; " +
            "for i in 0 1 2 3; do " +
            "  matugen image \"$wp\" --dry-run --json hex --mode " + mode + " --source-color-index $i 2>/dev/null | tr -d '\\n'; " +
            "  echo; " +
            "done"
    }

    // Llama a refresh() cuando cambies de fondo de pantalla.
    function refresh() {
        if (palProc.running) {
            _dirty = true
            return
        }
        palProc.runMode = colorMode
        palProc.command = ["bash", "-c", listScript(colorMode)]
        palProc.running = true
    }

    // ── Detectar cambio de fondo y refrescar solo ──
    // Cada pocos segundos mira la ruta del fondo en el config de waypaper
    // junto con la fecha de modificación de la imagen; si algo cambia, refresh().
    property string _wallSig: ""

    Process {
        id: watchProc
        command: ["bash", "-c",
            "cfg=\"$HOME/.config/waypaper/config.ini\"; " +
            "[ -f \"$cfg\" ] || exit 0; " +
            "wp=$(sed -n 's/^wallpaper[[:space:]]*=[[:space:]]*//p' \"$cfg\" | head -n1); " +
            "wp=\"${wp/#\\~/$HOME}\"; " +
            "[ -n \"$wp\" ] && [ -f \"$wp\" ] && stat -c '%n %Y' \"$wp\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const sig = text.trim()
                if (sig === "" || sig === root._wallSig) return
                const first = root._wallSig === ""
                root._wallSig = sig
                if (!first) root.refresh()
            }
        }
    }

    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: if (!watchProc.running) watchProc.running = true
    }

    // Soporta las dos formas del JSON de matugen:
    //   colors.primary.{dark,light,default}   y   colors.dark.primary
    function pick(j, role, mode) {
        const c = j.colors
        if (!c) return null
        const asHex = v => (typeof v === "string") ? v : ((v && (v.color || v.hex)) || null)

        const v = c[role]
        if (v !== undefined && v !== null) {
            if (typeof v === "string") return v
            if (v[mode] !== undefined) return asHex(v[mode])
            if (v.default !== undefined) return asHex(v.default)
            return null
        }
        const m = c[mode]
        if (m && m[role] !== undefined) return asHex(m[role])
        return null
    }

    function parsePalettes(text, mode) {
        const lines = text.split("\n")
        const out = []
        for (let i = 0; i < 4; i++) {
            let p = null
            try {
                const j = JSON.parse(lines[i])
                const primary = pick(j, "primary", mode)
                if (primary) {
                    p = {
                        primary: primary,
                        secondary: pick(j, "secondary", mode) || primary,
                        tertiary: pick(j, "tertiary", mode) || primary,
                        surface: pick(j, "surface_container_high", mode)
                              || pick(j, "surface_variant", mode)
                              || root.tileColor,
                        onPrimary: pick(j, "on_primary", mode) || root.accentTextColor
                    }
                }
            } catch (e) {
                p = null
            }
            out.push(p)
        }
        palettes = out
    }

    // ── UI ──
    Rectangle {
        anchors.fill: parent
        radius: 28
        color: root.bgColor
        border.width: 1
        border.color: root.lineColor

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 14

            // Muestras
            Row {
                id: swatchRow
                width: parent.width
                spacing: (width - 4 * 56) / 3

                Repeater {
                    model: 4

                    delegate: Item {
                        id: sw
                        required property int index
                        readonly property var pal: root.palettes[index]
                        readonly property bool selected: root.selectedIndex === index

                        width: 56
                        height: 56 + (root.showLabels ? 20 : 0)

                        Rectangle {
                            id: tile
                            width: 56
                            height: 56
                            radius: sw.selected ? width / 2 : 18
                            color: sw.pal ? sw.pal.surface : root.tileColor
                            border.width: sw.selected ? 2 : 0
                            border.color: sw.pal ? sw.pal.primary : root.accentColor
                            scale: mArea.pressed ? 0.93 : (mArea.containsMouse ? 1.06 : 1.0)

                            Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 200 } }
                            Behavior on border.color { ColorAnimation { duration: 200 } }

                            // círculo partido: primary / secondary / tertiary
                            Canvas {
                                id: pie
                                anchors.centerIn: parent
                                width: 38
                                height: 38
                                antialiasing: true

                                readonly property var pal: sw.pal
                                onPalChanged: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.reset()
                                    const r = width / 2
                                    const c1 = pal ? pal.primary : "" + root.subTextColor
                                    const c2 = pal ? pal.secondary : "" + root.lineColor
                                    const c3 = pal ? pal.tertiary : "" + root.lineColor
                                    const gap = pal ? "" + pal.surface : "" + root.tileColor

                                    function slice(a0, a1, color) {
                                        ctx.beginPath()
                                        ctx.moveTo(r, r)
                                        ctx.arc(r, r, r, a0, a1, false)
                                        ctx.closePath()
                                        ctx.fillStyle = color
                                        ctx.fill()
                                    }

                                    slice(Math.PI, 2 * Math.PI, c1)   // mitad superior
                                    slice(Math.PI / 2, Math.PI, c2)   // abajo izquierda
                                    slice(0, Math.PI / 2, c3)         // abajo derecha

                                    // separaciones finas del color de la ficha
                                    ctx.strokeStyle = gap
                                    ctx.lineWidth = 2
                                    ctx.beginPath()
                                    ctx.moveTo(0, r)
                                    ctx.lineTo(width, r)
                                    ctx.moveTo(r, r)
                                    ctx.lineTo(r, height)
                                    ctx.stroke()
                                }
                            }

                            // check sobre la mitad primary
                            Text {
                                anchors.horizontalCenter: pie.horizontalCenter
                                anchors.verticalCenter: pie.top
                                anchors.verticalCenterOffset: pie.height * 0.26
                                text: "✓"
                                font.pixelSize: 14
                                font.bold: true
                                color: sw.pal ? sw.pal.onPrimary : root.accentTextColor
                                opacity: sw.selected ? 1 : 0
                                scale: sw.selected ? 1 : 0.4
                                Behavior on opacity { NumberAnimation { duration: 160 } }
                                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                            }

                            MouseArea {
                                id: mArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.applyPalette(sw.index, root.colorMode)
                            }
                        }

                        Text {
                            visible: root.showLabels
                            anchors.top: tile.bottom
                            anchors.topMargin: 6
                            anchors.horizontalCenter: tile.horizontalCenter
                            text: "Color " + (sw.index + 1)
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            color: sw.selected ? root.textColor : root.subTextColor
                            Behavior on color { ColorAnimation { duration: 160 } }
                        }
                    }
                }
            }

            // Selector oscuro / claro (píldora segmentada)
            Rectangle {
                id: modePill
                width: parent.width
                height: 38
                radius: height / 2
                color: root.tileColor
                border.width: 1
                border.color: root.lineColor

                Rectangle {
                    width: modePill.width / 2 - 4
                    height: modePill.height - 8
                    y: 4
                    x: root.colorMode === "dark" ? 4 : modePill.width / 2
                    radius: height / 2
                    color: root.accentColor
                    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                }

                Row {
                    anchors.fill: parent

                    Repeater {
                        model: [
                            { mode: "dark", label: "OSCURO" },
                            { mode: "light", label: "CLARO" }
                        ]

                        delegate: Item {
                            required property var modelData
                            width: modePill.width / 2
                            height: modePill.height

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: root.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: root.colorMode === modelData.mode ? root.accentTextColor : root.subTextColor
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setMode(modelData.mode)
                            }
                        }
                    }
                }
            }
        }
    }
}
