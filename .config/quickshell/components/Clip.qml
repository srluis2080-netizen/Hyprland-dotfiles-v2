import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Portapapeles tipo panel dividido estilo Material You:
// Izquierda: buscador, filtros por tipo, lista de cliphist y atajos.
// Derecha: vista previa completa del elemento seleccionado.
PanelWindow {
    id: root

    property color surfaceColor: "#141414"
    property color tileColor: "#1D1D1D"
    property color lineColor: "#2A2A2A"
    property color textColor: "#F2F2F2"
    property color subTextColor: "#8E8E8E"
    property color accentColor: "#D71921"
    property color accentTextColor: "#F2F2F2"
    property string fontFamily: "Roboto"
    property int cookieLobes: 9
    property int chipLobes: 16
    property int fileLobes: 4

    readonly property color safeSurface: (surfaceColor && surfaceColor.toString() !== "") ? surfaceColor : "#141414"
    readonly property color safeTile: (tileColor && tileColor.toString() !== "") ? tileColor : "#1D1D1D"
    readonly property color safeLine: (lineColor && lineColor.toString() !== "") ? lineColor : "#2A2A2A"
    readonly property color safeText: (textColor && textColor.toString() !== "") ? textColor : "#F2F2F2"
    readonly property color safeSubText: (subTextColor && subTextColor.toString() !== "") ? subTextColor : "#8E8E8E"
    readonly property color safeAccent: (accentColor && accentColor.toString() !== "") ? accentColor : "#D71921"
    readonly property color safeAccentText: (accentTextColor && accentTextColor.toString() !== "") ? accentTextColor : "#F2F2F2"
    readonly property color cardHoverColor: Qt.lighter(safeTile, 1.18)
    readonly property color selectionColor: Qt.rgba(safeAccent.r, safeAccent.g, safeAccent.b, 0.28)
    readonly property int safeCookieLobes: Math.max(5, root.cookieLobes)
    readonly property int safeChipLobes: Math.max(6, root.chipLobes)
    readonly property int safeFileLobes: Math.max(3, root.fileLobes)

    readonly property var icons: ({
        code: "\u{F0169}",
        text: "\u{F09A8}",
        link: "\u{F0337}",
        image: "\u{F02E9}",
        color: "\u{F03D8}",
        file: "\u{F0214}",
        pin: "\u{F0403}",
        search: "\u{F0349}",
        empty: "\u{F014C}"
    })

    readonly property var filters: ["todos", "texto", "enlaces", "imágenes"]
    readonly property string cachePrefix: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/material-clip-"

    property var entries: []
    property var held: []
    property int filter: 0
    property int sel: 0
    property var cached: ({})
    readonly property string query: input.text.toLowerCase()

    readonly property var view: entries.filter(e =>
        (filter === 0
            || (filter === 2 && e.type === "link")
            || (filter === 3 && e.type === "image")
            || (filter === 1 && e.type !== "link" && e.type !== "image"))
        && e.text.toLowerCase().includes(query)
    )

    readonly property var cur: view[sel] ?? null
    property string full: ""
    property string fullId: ""
    property string decId: ""
    readonly property string body: cur && fullId === cur.id ? full : (cur?.text ?? "")

    function safeId(rawId) {
        return String(rawId || "").replace(/[^a-zA-Z0-9_-]/g, "")
    }

    function kind(t) {
        if (/^\[\[ binary data .* (png|jpe?g|webp|gif|bmp) \d+x\d+ \]\]$/.test(t)) return "image"
        if (t.startsWith("[[ binary data")) return "file"
        if (/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(t)) return "color"
        if (/^https?:\/\/\S+$/.test(t)) return "link"
        if (/^(file:\/\/|~?\/)\S+$/.test(t)) return "file"
        if (/[{};]|^(sudo|git|cd|qs|hyprctl|pacman|paru|yay|npm|cargo|systemctl|sh|bash|curl) /.test(t)) return "code"
        return "text"
    }

    function img(e) {
        return e?.text.match(/binary data (.+) (\w+) (\d+)x(\d+) \]\]$/)?.slice(1) ?? ["", "", 0, 0]
    }

    function rgb(s) {
        s = String(s || "").trim()
        return s.length === 9 ? "#" + s.slice(7) + s.slice(1, 7) : s
    }

    function traceCookie(ctx, w, h, lobes, outerRatio, innerRatio, ctrlRatio) {
        const cx = w / 2
        const cy = h / 2
        const n = Math.max(3, lobes)
        const rOuter = Math.min(w, h) * outerRatio
        const rInner = rOuter * innerRatio
        const rCtrl = (rOuter + rInner) * ctrlRatio
        const step = (Math.PI * 2) / n

        ctx.beginPath()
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
                xMid,
                yMid
            )
            ctx.quadraticCurveTo(
                cx + Math.cos(aMid + step * 0.25) * rCtrl,
                cy + Math.sin(aMid + step * 0.25) * rCtrl,
                x1,
                y1
            )
        }
        ctx.closePath()
    }

    property bool shown: false
    property real t: shown ? 1 : 0
    Behavior on t {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    function open() {
        list.running = false
        list.running = true
        input.text = ""
        filter = 0
        sel = 0
        shown = true
    }

    function close() {
        shown = false
    }

    function toggle() {
        shown ? close() : open()
    }

    function move(d) {
        if (view.length) {
            sel = Math.max(0, Math.min(sel + d, view.length - 1))
        }
    }

    function fire() {
        if (!cur) return
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", cur.id])
        close()
    }

    function hold() {
        const id = cur?.id
        if (!id) return
        held = held.includes(id) ? held.filter(h => h !== id) : [...held, id]
        heldFile.setText(held.join("\n"))
    }

    function burn() {
        const it = cur
        if (!it || held.includes(it.id)) return
        del.exec(["sh", "-c", 'printf "%s\t\n" "$1" | cliphist delete', "sh", it.id])
    }

    function clearAll() {
        held = []
        heldFile.setText("")
        wipeProc.exec(["sh", "-c", 'cliphist wipe >/dev/null 2>&1 || true; rm -f -- "$1"*', "sh", root.cachePrefix])
        root.entries = []
        root.cached = ({})
        root.sel = 0
    }

    IpcHandler {
        target: "clip"

        function toggle() { root.toggle() }
        function open() { root.open() }
        function close() { root.close() }
        function clear() { root.clearAll() }
    }

    onQueryChanged: sel = 0
    onFilterChanged: sel = 0
    onViewChanged: sel = Math.max(0, Math.min(sel, view.length - 1))
    onSelChanged: rows.positionViewAtIndex(sel, ListView.Contain)
    onCurChanged: if (cur) decode.restart()
    onVisibleChanged: if (visible) input.forceActiveFocus()

    Process {
        id: list
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(l => l.includes("\t")).map(l => {
                    const idx = l.indexOf("\t")
                    const t = l.slice(idx + 1)
                    return { id: l.slice(0, idx), text: t, type: root.kind(t) }
                })
            }
        }
    }

    Process {
        id: del
        onExited: list.running = true
    }

    Process {
        id: wipeProc
    }

    Process {
        id: dec
        stdout: StdioCollector {
            onStreamFinished: {
                root.full = text
                root.fullId = root.decId
            }
        }
    }

    Timer {
        id: decode
        interval: 80
        onTriggered: {
            if (!root.cur || root.cur.text.startsWith("[[ binary data")) return
            root.decId = root.cur.id
            dec.exec(["sh", "-c", 'cliphist decode "$1" | head -c 4000', "sh", root.cur.id])
        }
    }

    FileView {
        id: heldFile
        path: Quickshell.statePath("clip-held")
        printErrors: false
        onLoaded: root.held = text().split("\n").filter(l => l)
    }

    visible: t > 0
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "material-clip"

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.45 * root.t
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Rectangle {
        id: panel
        x: (parent.width - width) / 2
        y: Math.max(48, (parent.height - height) / 2) + 20 * (1 - root.t)
        width: Math.min(parent.width - 80, 1120)
        height: Math.min(parent.height - 160, 740)
        opacity: root.t
        radius: 28
        color: root.safeSurface
        border.width: 1
        border.color: root.safeLine
        MouseArea { anchors.fill: parent }

        Rectangle {
            id: search
            x: 28
            y: 26
            width: parent.width - 56
            height: 60
            radius: 30
            color: root.safeTile
            border.width: 1
            border.color: root.safeLine

            Text {
                id: lens
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                text: root.icons.search
                color: root.safeSubText
                font.pixelSize: 20
            }

            TextInput {
                id: input
                focus: true
                anchors {
                    left: lens.right
                    leftMargin: 14
                    right: chips.left
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                font.family: root.fontFamily
                font.pixelSize: 18
                color: root.safeText
                selectionColor: root.selectionColor
                clip: true

                cursorDelegate: Rectangle {
                    width: 2
                    color: root.safeAccent
                    Timer {
                        running: input.activeFocus
                        interval: 500
                        repeat: true
                        onTriggered: parent.opacity = 1 - parent.opacity
                    }
                }

                Text {
                    visible: !input.text
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Buscar en el portapapeles..."
                    font: input.font
                    color: root.safeSubText
                }

                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier
                    if (e.key === Qt.Key_Escape) root.close()
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.fire()
                    else if (e.key === Qt.Key_Tab) root.filter = (root.filter + 1) % 4
                    else if (e.key === Qt.Key_Backtab) root.filter = (root.filter + 3) % 4
                    else if (e.key === Qt.Key_Down || (ctrl && e.key === Qt.Key_J)) root.move(1)
                    else if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_K)) root.move(-1)
                    else if (ctrl && e.key === Qt.Key_P) root.hold()
                    else if (e.key === Qt.Key_Delete) root.burn()
                    else return
                    e.accepted = true
                }
            }

            Row {
                id: chips
                anchors {
                    right: parent.right
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                spacing: 8

                Repeater {
                    model: root.filters
                    Item {
                        id: chipItem
                        required property string modelData
                        required property int index
                        readonly property bool active: root.filter === index
                        width: chipText.implicitWidth + 28
                        height: 38

                        Rectangle {
                            anchors.fill: parent
                            visible: !chipItem.active
                            radius: 19
                            color: "transparent"
                            border.width: 1
                            border.color: root.safeLine
                        }

                        Canvas {
                            id: chipWaveCanvas
                            anchors.centerIn: parent
                            width: Math.max(chipItem.width, chipItem.height) + 4
                            height: width
                            visible: chipItem.active
                            antialiasing: true

                            RotationAnimation on rotation {
                                running: chipItem.active && root.visible
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: 20000
                                direction: RotationAnimation.Clockwise
                            }

                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                root.traceCookie(ctx, width, height, root.safeChipLobes, 0.48, 0.84, 0.52)
                                ctx.fillStyle = root.safeAccent
                                ctx.fill()
                            }

                            Connections {
                                target: chipItem
                                function onActiveChanged() {
                                    if (chipItem.active) {
                                        chipWaveCanvas.rotation = 0
                                        chipWaveCanvas.requestPaint()
                                    }
                                }
                            }
                            Connections {
                                target: root
                                function onSafeChipLobesChanged() { if (chipItem.active) chipWaveCanvas.requestPaint() }
                                function onSafeAccentChanged() { if (chipItem.active) chipWaveCanvas.requestPaint() }
                            }
                        }

                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            text: modelData
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            font.bold: chipItem.active
                            color: chipItem.active ? root.safeAccentText : root.safeSubText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.filter = index
                                input.forceActiveFocus()
                            }
                        }
                    }
                }
            }
        }

        Row {
            id: head
            x: 34
            y: search.y + search.height + 24
            spacing: 10

            Text {
                anchors.baseline: hlab.baseline
                text: String(root.view.length)
                font.family: root.fontFamily
                font.pixelSize: 28
                font.bold: true
                color: root.safeAccent
            }

            Text {
                id: hlab
                text: root.view.length === 1 ? "entrada" : "entradas"
                font.family: root.fontFamily
                font.pixelSize: 15
                color: root.safeSubText
            }
        }

        ListView {
            id: rows
            anchors {
                left: parent.left
                leftMargin: 28
                top: head.bottom
                topMargin: 14
                bottom: parent.bottom
                bottomMargin: 28
            }
            width: Math.min(480, parent.width * 0.44)
            clip: true
            spacing: 6
            model: root.view
            boundsBehavior: Flickable.StopAtBounds
            delegate: Entry {}
        }

        Rectangle {
            id: card
            anchors {
                left: rows.right
                leftMargin: 20
                right: parent.right
                rightMargin: 28
                top: head.top
                bottom: parent.bottom
                bottomMargin: 28
            }
            radius: 24
            color: root.safeTile
            border.width: 1
            border.color: root.safeLine

            Text {
                id: kindLb
                x: 24
                y: 22
                text: root.cur ? `${root.cur.type} · ${root.sel + 1} de ${root.view.length}` : ""
                font.family: root.fontFamily
                font.pixelSize: 13
                color: root.safeSubText
            }

            Row {
                anchors {
                    right: parent.right
                    rightMargin: 24
                    verticalCenter: kindLb.verticalCenter
                }
                visible: !!root.cur && root.held.includes(root.cur.id)
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.icons.pin
                    font.pixelSize: 14
                    color: root.safeAccent
                }

                Text {
                    text: "fijado"
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    color: root.safeAccent
                }
            }

            Loader {
                anchors {
                    left: parent.left
                    right: parent.right
                    top: kindLb.bottom
                    bottom: parent.bottom
                    margins: 24
                    topMargin: 18
                }
                clip: true
                sourceComponent: root.cur
                    ? ({
                        text: textPv,
                        code: codePv,
                        link: linkPv,
                        color: colorPv,
                        image: imagePv,
                        file: filePv
                    })[root.cur.type]
                    : emptyPv
            }
        }

        Row {
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.bottom
                topMargin: 14
            }
            spacing: 24

            Repeater {
                model: ["↑↓ mover", "↵ copiar", "Tab filtrar", "Ctrl+P fijar", "Del borrar", "Esc cerrar"]
                Text {
                    required property string modelData
                    text: modelData
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    color: root.safeSubText
                }
            }
        }
    }

    component Entry: Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property string type: modelData.type
        readonly property var m: type === "image" ? root.img(modelData) : null
        readonly property bool on: root.sel === index
        readonly property string cleanId: root.safeId(modelData.id)
        readonly property string cachedFile: root.cachePrefix + cleanId + ".png"

        width: rows.width
        height: 60
        radius: 20
        color: on ? root.safeAccent : (rowHover.hovered ? root.cardHoverColor : "transparent")
        border.width: on ? 0 : 1
        border.color: rowHover.hovered ? root.safeLine : "transparent"

        Item {
            id: dot
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            height: 44

            readonly property bool hasCachedImg: row.type === "image" && !!root.cached[row.modelData.id] && row.cleanId !== ""
            readonly property string imgUrl: hasCachedImg ? ("file://" + row.cachedFile) : ""

            readonly property color badgeFill: row.type === "color"
                ? root.rgb(row.modelData.text)
                : (row.on ? root.safeAccentText : root.safeTile)

            readonly property color badgeFg: row.on ? root.safeAccent : root.safeText

            Image {
                id: cookieProbe
                visible: false
                asynchronous: true
                source: row.on ? dot.imgUrl : ""
                onStatusChanged: {
                    if (status === Image.Ready && row.on) {
                        cookieCanvas.requestPaint()
                    }
                }
            }

            Canvas {
                id: cookieCanvas
                anchors.fill: parent
                visible: row.on
                antialiasing: true

                RotationAnimation on rotation {
                    running: row.on && root.visible
                    loops: Animation.Infinite
                    from: 0
                    to: 360
                    duration: 18000
                    direction: RotationAnimation.Clockwise
                }

                onImageLoaded: {
                    if (row.on) requestPaint()
                }

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()

                    const pad = dot.hasCachedImg ? 4 : 0
                    const innerW = Math.max(1, width - pad * 2)
                    const innerH = Math.max(1, height - pad * 2)

                    ctx.save()
                    ctx.translate(pad, pad)
                    root.traceCookie(ctx, innerW, innerH, root.safeCookieLobes, 0.48, 0.78, 0.52)

                    if (dot.hasCachedImg) {
                        ctx.clip()
                        ctx.fillStyle = dot.badgeFill
                        ctx.fillRect(0, 0, innerW, innerH)

                        if (!isImageLoaded(dot.imgUrl)) {
                            loadImage(dot.imgUrl)
                        }

                        if (isImageLoaded(dot.imgUrl)) {
                            const natW = cookieProbe.implicitWidth > 0 ? cookieProbe.implicitWidth : innerW
                            const natH = cookieProbe.implicitHeight > 0 ? cookieProbe.implicitHeight : innerH
                            const scale = Math.max(innerW / natW, innerH / natH)
                            const drawW = natW * scale
                            const drawH = natH * scale
                            const drawX = (innerW - drawW) / 2
                            const drawY = (innerH - drawH) / 2
                            ctx.drawImage(dot.imgUrl, drawX, drawY, drawW, drawH)
                        }
                    } else {
                        ctx.fillStyle = dot.badgeFill
                        ctx.fill()
                        if (row.type === "color") {
                            ctx.lineWidth = 1.2
                            ctx.strokeStyle = root.safeLine
                            ctx.stroke()
                        }
                    }
                    ctx.restore()
                }

                Connections {
                    target: row
                    function onOnChanged() {
                        if (row.on) {
                            cookieCanvas.rotation = 0
                            if (dot.hasCachedImg && !cookieCanvas.isImageLoaded(dot.imgUrl)) {
                                cookieCanvas.loadImage(dot.imgUrl)
                            }
                            cookieCanvas.requestPaint()
                        }
                    }
                }
                Connections {
                    target: dot
                    function onImgUrlChanged() {
                        if (row.on && dot.imgUrl !== "") {
                            cookieCanvas.loadImage(dot.imgUrl)
                            cookieCanvas.requestPaint()
                        }
                    }
                }
                Connections {
                    target: root
                    function onSafeCookieLobesChanged() { if (row.on) cookieCanvas.requestPaint() }
                    function onSafeAccentChanged() { if (row.on) cookieCanvas.requestPaint() }
                    function onSafeAccentTextChanged() { if (row.on) cookieCanvas.requestPaint() }
                    function onSafeLineChanged() { if (row.on) cookieCanvas.requestPaint() }
                }
            }

            Rectangle {
                anchors.fill: parent
                visible: !row.on
                radius: 22
                color: dot.badgeFill
                border.width: row.type === "color" ? 1 : 0
                border.color: root.safeLine
            }

            Text {
                anchors.centerIn: parent
                visible: row.type !== "image" && row.type !== "color"
                text: root.icons[row.type] || root.icons.text
                font.pixelSize: 20
                color: dot.badgeFg
            }

            Image {
                anchors.fill: parent
                anchors.margins: 4
                visible: row.type === "image" && !row.on && dot.hasCachedImg
                source: dot.imgUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Process {
            running: row.type === "image" && !root.cached[row.modelData.id] && row.cleanId !== ""
            command: [
                "sh", "-c",
                'mkdir -p "$(dirname "$1")"; [ -s "$1" ] || { cliphist decode "$2" > "$1.$$" && mv "$1.$$" "$1"; }',
                "sh", row.cachedFile, row.modelData.id
            ]
            onExited: code => {
                if (!code) {
                    root.cached = Object.assign({}, root.cached, { [row.modelData.id]: true })
                }
            }
        }

        Column {
            anchors {
                left: dot.right
                leftMargin: 12
                right: tail.left
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            spacing: 2

            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: row.m ? `${row.m[2]}×${row.m[3]}` : row.modelData.text.replace(/\s+/g, " ").trim()
                font.family: root.fontFamily
                font.pixelSize: 14
                font.bold: row.on
                color: row.on ? root.safeAccentText : root.safeText
            }

            Text {
                text: row.m ? `imagen · ${row.m[1]} · ${row.m[0]}` : row.type
                font.family: root.fontFamily
                font.pixelSize: 11
                color: row.on ? root.safeAccentText : root.safeSubText
                opacity: row.on ? 0.8 : 1
            }
        }

        Row {
            id: tail
            anchors {
                right: parent.right
                rightMargin: 16
                verticalCenter: parent.verticalCenter
            }
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.held.includes(row.modelData.id)
                text: root.icons.pin
                font.pixelSize: 14
                color: row.on ? root.safeAccentText : root.safeAccent
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String(row.index + 1).padStart(2, "0")
                font.family: root.fontFamily
                font.pixelSize: 16
                font.bold: true
                color: row.on ? root.safeAccentText : root.safeSubText
            }
        }

        TapHandler {
            onTapped: {
                if (row.on) root.fire()
                else root.sel = row.index
            }
        }

        HoverHandler {
            id: rowHover
            cursorShape: Qt.PointingHandCursor
        }
    }

    Component {
        id: textPv
        Text {
            text: root.body.trim()
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            font.family: root.fontFamily
            font.pixelSize: 22
            lineHeight: 1.25
            color: root.safeText
        }
    }

    Component {
        id: codePv
        Text {
            text: root.body.replace(/\s+$/, "")
            textFormat: Text.PlainText
            font.family: "monospace"
            font.pixelSize: 14
            lineHeight: 1.5
            color: root.safeText
        }
    }

    Component {
        id: linkPv
        Column {
            spacing: 12
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.body.match(/^\w+:\/\/([^\/?#]+)/)?.[1] ?? root.body
                font.family: root.fontFamily
                font.pixelSize: 34
                font.bold: true
                color: root.safeText
            }
            Mono { text: root.body.trim() }
        }
    }

    Component {
        id: colorPv
        Column {
            readonly property color c: root.rgb(root.body)
            spacing: 20
            Rectangle {
                width: 160
                height: 160
                radius: 80
                color: parent.c
                border.width: 1
                border.color: root.safeLine
            }
            Text {
                textFormat: Text.PlainText
                text: root.body.trim().toUpperCase()
                font.family: root.fontFamily
                font.pixelSize: 44
                font.bold: true
                color: root.safeText
            }
            Text {
                text: `rgb ${[parent.c.r, parent.c.g, parent.c.b].map(v => Math.round(v * 255)).join(" ")}`
                font.family: root.fontFamily
                font.pixelSize: 14
                color: root.safeSubText
            }
        }
    }

    Component {
        id: imagePv
        Column {
            id: ipv
            readonly property var m: root.img(root.cur)
            readonly property string cid: root.safeId(root.cur?.id)
            spacing: 16

            Image {
                width: parent.width
                height: Math.max(80, parent.height - dims.height - parent.spacing)
                source: (root.cur && root.cached[root.cur.id] && ipv.cid !== "")
                    ? ("file://" + root.cachePrefix + ipv.cid + ".png")
                    : ""
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                asynchronous: true
            }

            Row {
                id: dims
                spacing: 12
                Text {
                    anchors.baseline: dlab.baseline
                    text: `${ipv.m[2]}×${ipv.m[3]}`
                    font.family: root.fontFamily
                    font.pixelSize: 26
                    font.bold: true
                    color: root.safeText
                }
                Text {
                    id: dlab
                    text: `${ipv.m[1]} · ${ipv.m[0]}`
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    color: root.safeSubText
                }
            }
        }
    }

    Component {
        id: filePv
        Column {
            spacing: 16

            Item {
                width: 84
                height: 84

                Canvas {
                    id: fileCookieCanvas
                    anchors.fill: parent
                    antialiasing: true

                    RotationAnimation on rotation {
                        running: root.visible && root.cur?.type === "file"
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 24000
                        direction: RotationAnimation.Clockwise
                    }

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        root.traceCookie(ctx, width, height, root.safeFileLobes, 0.47, 0.72, 0.54)
                        ctx.fillStyle = root.safeSurface
                        ctx.fill()
                        ctx.lineWidth = 1.2
                        ctx.strokeStyle = root.safeLine
                        ctx.stroke()
                    }

                    Connections {
                        target: root
                        function onSafeFileLobesChanged() { fileCookieCanvas.requestPaint() }
                        function onSafeSurfaceChanged() { fileCookieCanvas.requestPaint() }
                        function onSafeLineChanged() { fileCookieCanvas.requestPaint() }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.icons.file
                    font.pixelSize: 32
                    color: root.safeAccent
                }
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.body.trim().replace(/\/$/, "").split("/").pop()
                font.family: root.fontFamily
                font.pixelSize: 26
                font.bold: true
                color: root.safeText
            }
            Mono { text: root.body.trim() }
        }
    }

    Component {
        id: emptyPv
        Item {
            Column {
                anchors.centerIn: parent
                spacing: 14
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.icons.empty
                    font.pixelSize: 42
                    color: root.safeSubText
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.entries.length ? "sin coincidencias" : "portapapeles vacío"
                    font.family: root.fontFamily
                    font.pixelSize: 15
                    color: root.safeSubText
                }
            }
        }
    }

    component Mono: Text {
        width: parent?.width ?? 0
        textFormat: Text.PlainText
        wrapMode: Text.WrapAnywhere
        maximumLineCount: 8
        elide: Text.ElideRight
        font.family: "monospace"
        font.pixelSize: 14
        lineHeight: 1.5
        color: root.safeSubText
    }
}
