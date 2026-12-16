import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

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
    property int ringWaves: 12
    property bool showAmbientShapes: true

    readonly property color safeSurface: (surfaceColor && surfaceColor.toString() !== "") ? surfaceColor : "#141414"
    readonly property color safeLine: (lineColor && lineColor.toString() !== "") ? lineColor : "#2A2A2A"
    readonly property color safeText: (textColor && textColor.toString() !== "") ? textColor : "#F2F2F2"
    readonly property color safeSubText: (subTextColor && subTextColor.toString() !== "") ? subTextColor : "#8E8E8E"
    readonly property color safeAccent: (accentColor && accentColor.toString() !== "") ? accentColor : "#D71921"
    readonly property color safeAccentText: (accentTextColor && accentTextColor.toString() !== "") ? accentTextColor : "#F2F2F2"
    readonly property int safeRingWaves: Math.max(4, root.ringWaves)

    property real uptimeLimitSeconds: 6 * 3600

    property int sel: 2
    property real targetUptimeSeconds: 0
    property real animatedRatio: 0
    property real _lastPaintedRatio: -1

    readonly property int optionCount: optionsModel.count
    readonly property real targetRatio: Math.max(0, Math.min(1, targetUptimeSeconds / Math.max(1, uptimeLimitSeconds)))

    readonly property var shapeConfigs: ({
        lock:     { lobes: 4,  outerRatio: 0.48, innerRatio: 0.62, ctrlRatio: 0.50, duration: 10000 },
        suspend:  { lobes: 6,  outerRatio: 0.48, innerRatio: 0.72, ctrlRatio: 0.52, duration: 11000 },
        poweroff: { lobes: 9,  outerRatio: 0.48, innerRatio: 0.78, ctrlRatio: 0.52, duration: 9000  },
        reboot:   { lobes: 12, outerRatio: 0.48, innerRatio: 0.78, ctrlRatio: 0.52, duration: 9500  },
        logout:   { lobes: 16, outerRatio: 0.48, innerRatio: 0.80, ctrlRatio: 0.52, duration: 11000 }
    })

    // Figuras ambientales distribuidas por el fondo (posiciones relativas a width/height)
       readonly property var ambientShapes: [
        { kind: "cookie6",   xRel: 0.06, yRel: 0.14, size: 132, alpha: 0.12, accent: true,  duration: 24000, cw: true,  drift: 14 },
        { kind: "triangle",  xRel: 0.28, yRel: 0.12, size: 112, alpha: 0.10, accent: false, duration: 28000, cw: false, drift: 12 },
        { kind: "pill",      xRel: 0.49, yRel: 0.18, size: 126, alpha: 0.10, accent: false, duration: 26000, cw: true,  drift: 15 },
        { kind: "cookie9",   xRel: 0.77, yRel: 0.13, size: 145, alpha: 0.12, accent: true,  duration: 30000, cw: false, drift: 13 },
        { kind: "diamond",   xRel: 0.92, yRel: 0.25, size: 110, alpha: 0.10, accent: false, duration: 22000, cw: true,  drift: 11 },
        { kind: "gem",       xRel: 0.44, yRel: 0.47, size: 124, alpha: 0.10, accent: false, duration: 32000, cw: false, drift: 14 },
        { kind: "cookie4",   xRel: 0.05, yRel: 0.78, size: 138, alpha: 0.12, accent: true,  duration: 23000, cw: true,  drift: 13 },
        { kind: "fan",       xRel: 0.34, yRel: 0.82, size: 118, alpha: 0.10, accent: false, duration: 27000, cw: false, drift: 12 },
        { kind: "pentagon",  xRel: 0.56, yRel: 0.76, size: 122, alpha: 0.10, accent: false, duration: 25000, cw: true,  drift: 13 },
        { kind: "cookie7",   xRel: 0.84, yRel: 0.80, size: 155, alpha: 0.12, accent: true,  duration: 29000, cw: true,  drift: 15 },
        { kind: "sunny",     xRel: 0.64, yRel: 0.32, size: 108, alpha: 0.09, accent: false, duration: 34000, cw: false, drift: 10 },
        { kind: "arrow",     xRel: 0.22, yRel: 0.64, size: 106, alpha: 0.09, accent: false, duration: 25000, cw: true,  drift: 12 }
    ]


    ListModel {
        id: optionsModel
        ListElement { title: "BLOQUEAR"; actionId: "lock" }
        ListElement { title: "SUSPENDER"; actionId: "suspend" }
        ListElement { title: "APAGAR"; actionId: "poweroff" }
        ListElement { title: "REINICIAR"; actionId: "reboot" }
        ListElement { title: "CERRAR SESIÓN"; actionId: "logout" }
    }

    function shapeFor(actionId) {
        return root.shapeConfigs[actionId] || {
            lobes: 9,
            outerRatio: 0.48,
            innerRatio: 0.78,
            ctrlRatio: 0.52,
            duration: 10000
        };
    }

    function appendCookieSubpath(ctx, cx, cy, lobes, rOuter, rInner, ctrlRatio) {
        const n = Math.max(3, lobes);
        const rCtrl = (rOuter + rInner) * ctrlRatio;
        const step = (Math.PI * 2) / n;

        for (let i = 0; i < n; i++) {
            const a0 = i * step - Math.PI / 2;
            const aMid = a0 + step * 0.5;
            const a1 = (i + 1) * step - Math.PI / 2;

            const x0 = cx + Math.cos(a0) * rOuter;
            const y0 = cy + Math.sin(a0) * rOuter;
            const xMid = cx + Math.cos(aMid) * rInner;
            const yMid = cy + Math.sin(aMid) * rInner;
            const x1 = cx + Math.cos(a1) * rOuter;
            const y1 = cy + Math.sin(a1) * rOuter;

            if (i === 0) ctx.moveTo(x0, y0);
            ctx.quadraticCurveTo(
                cx + Math.cos(a0 + step * 0.25) * rCtrl,
                cy + Math.sin(a0 + step * 0.25) * rCtrl,
                xMid,
                yMid
            );
            ctx.quadraticCurveTo(
                cx + Math.cos(aMid + step * 0.25) * rCtrl,
                cy + Math.sin(aMid + step * 0.25) * rCtrl,
                x1,
                y1
            );
        }
        ctx.closePath();
    }

    function traceCookie(ctx, w, h, lobes, outerRatio, innerRatio, ctrlRatio) {
        const cx = w / 2;
        const cy = h / 2;
        const rOuter = Math.min(w, h) * outerRatio;
        const rInner = rOuter * innerRatio;
        ctx.beginPath();
        appendCookieSubpath(ctx, cx, cy, lobes, rOuter, rInner, ctrlRatio);
    }

    function tracePolygonRounded(ctx, cx, cy, sides, radius, insetRatio) {
        const n = Math.max(3, sides);
        const step = (Math.PI * 2) / n;
        ctx.beginPath();
        for (let i = 0; i < n; i++) {
            const a0 = i * step - Math.PI / 2;
            const a1 = (i + 1) * step - Math.PI / 2;
            const aMid = (a0 + a1) * 0.5;

            const p0x = cx + Math.cos(a0) * radius;
            const p0y = cy + Math.sin(a0) * radius;
            const p1x = cx + Math.cos(a1) * radius;
            const p1y = cy + Math.sin(a1) * radius;

            const cornerPull = 1 - insetRatio;
            const c0x = cx + Math.cos(a0) * (radius * cornerPull);
            const c0y = cy + Math.sin(a0) * (radius * cornerPull);
            const c1x = cx + Math.cos(a1) * (radius * cornerPull);
            const c1y = cy + Math.sin(a1) * (radius * cornerPull);

            const m0x = p0x + (p1x - p0x) * 0.22;
            const m0y = p0y + (p1y - p0y) * 0.22;
            const m1x = p0x + (p1x - p0x) * 0.78;
            const m1y = p0y + (p1y - p0y) * 0.78;

            if (i === 0) ctx.moveTo(m0x, m0y);
            ctx.lineTo(m1x, m1y);
            ctx.quadraticCurveTo(
                cx + Math.cos(aMid) * (radius * (1 + insetRatio * 0.12)),
                cy + Math.sin(aMid) * (radius * (1 + insetRatio * 0.12)),
                p1x,
                p1y
            );
            ctx.quadraticCurveTo(c1x, c1y, m1x, m1y);
            void aMid;
            void c0x;
            void c0y;
        }
        ctx.closePath();
    }

    function drawExpressiveShape(ctx, w, h, kind) {
        const cx = w / 2;
        const cy = h / 2;
        const r = Math.min(w, h) * 0.44;

        ctx.beginPath();
        if (kind === "cookie4") {
            appendCookieSubpath(ctx, cx, cy, 4, r, r * 0.62, 0.50);
        } else if (kind === "cookie6") {
            appendCookieSubpath(ctx, cx, cy, 6, r, r * 0.72, 0.52);
        } else if (kind === "cookie7") {
            appendCookieSubpath(ctx, cx, cy, 7, r, r * 0.75, 0.52);
        } else if (kind === "cookie9") {
            appendCookieSubpath(ctx, cx, cy, 9, r, r * 0.78, 0.52);
        } else if (kind === "sunny") {
            appendCookieSubpath(ctx, cx, cy, 10, r, r * 0.68, 0.48);
        } else if (kind === "pill") {
            const rx = r * 1.05;
            const ry = r * 0.68;
            ctx.ellipse(cx - rx, cy - ry, rx * 2, ry * 2);
        } else if (kind === "diamond") {
            ctx.moveTo(cx, cy - r * 1.08);
            ctx.quadraticCurveTo(cx + r * 0.25, cy - r * 0.25, cx + r * 0.82, cy);
            ctx.quadraticCurveTo(cx + r * 0.25, cy + r * 0.25, cx, cy + r * 1.08);
            ctx.quadraticCurveTo(cx - r * 0.25, cy + r * 0.25, cx - r * 0.82, cy);
            ctx.quadraticCurveTo(cx - r * 0.25, cy - r * 0.25, cx, cy - r * 1.08);
            ctx.closePath();
        } else if (kind === "triangle") {
            const a0 = -Math.PI / 2;
            const a1 = a0 + (Math.PI * 2) / 3;
            const a2 = a0 + (Math.PI * 4) / 3;
            const p0 = [cx + Math.cos(a0) * r, cy + Math.sin(a0) * r];
            const p1 = [cx + Math.cos(a1) * r, cy + Math.sin(a1) * r];
            const p2 = [cx + Math.cos(a2) * r, cy + Math.sin(a2) * r];
            ctx.moveTo(cx, cy - r * 0.68);
            ctx.quadraticCurveTo(p0[0], p0[1], cx + r * 0.58, cy + r * 0.46);
            ctx.quadraticCurveTo(p1[0], p1[1], cx - r * 0.58, cy + r * 0.46);
            ctx.quadraticCurveTo(p2[0], p2[1], cx, cy - r * 0.68);
            ctx.closePath();
        } else if (kind === "arrow") {
            ctx.moveTo(cx, cy - r * 0.96);
            ctx.quadraticCurveTo(cx + r * 0.95, cy + r * 0.55, cx + r * 0.72, cy + r * 0.76);
            ctx.quadraticCurveTo(cx, cy + r * 0.35, cx - r * 0.72, cy + r * 0.76);
            ctx.quadraticCurveTo(cx - r * 0.95, cy + r * 0.55, cx, cy - r * 0.96);
            ctx.closePath();
        } else if (kind === "fan") {
            ctx.moveTo(cx - r * 0.75, cy + r * 0.75);
            ctx.lineTo(cx - r * 0.75, cy - r * 0.75);
            ctx.arc(cx - r * 0.75, cy + r * 0.75, r * 1.5, -Math.PI / 2, 0, false);
            ctx.closePath();
        } else if (kind === "pentagon" || kind === "gem") {
            const sides = kind === "pentagon" ? 5 : 6;
            const step = (Math.PI * 2) / sides;
            for (let i = 0; i < sides; i++) {
                const a = i * step - Math.PI / 2;
                const x = cx + Math.cos(a) * r;
                const y = cy + Math.sin(a) * r;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.closePath();
        } else {
            appendCookieSubpath(ctx, cx, cy, 8, r, r * 0.74, 0.52);
        }
        ctx.fill();
    }

    function traceSineCircle(ctx, cx, cy, baseRadius, waves, amp) {
        const segments = Math.max(180, waves * 24);
        ctx.beginPath();
        for (let i = 0; i <= segments; i++) {
            const t = i / segments;
            const angle = -Math.PI / 2 + t * Math.PI * 2;
            const r = baseRadius + Math.sin(angle * waves) * amp;
            const x = cx + Math.cos(angle) * r;
            const y = cy + Math.sin(angle) * r;
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }
        ctx.closePath();
    }

    function triggerAction(actionId) {
        if (actionId === "lock") {
            Quickshell.execDetached(["hyprlock"]);
        } else if (actionId === "suspend") {
            Quickshell.execDetached(["systemctl", "suspend"]);
        } else if (actionId === "poweroff") {
            Quickshell.execDetached(["systemctl", "poweroff"]);
        } else if (actionId === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"]);
        } else if (actionId === "logout") {
            Quickshell.execDetached([
                "sh",
                "-c",
                "hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"
            ]);
        }
    }

    function refreshUptime() {
        uptimeProc.running = false;
        uptimeProc.running = true;
    }

    function startRingFill() {
        ringFillAnim.stop();
        root.animatedRatio = 0;
        root._lastPaintedRatio = -1;
        ringCanvas.requestPaint();
        ringFillAnim.to = root.targetRatio;
        ringFillAnim.start();
    }

    function open() {
        sel = 2;
        root.animatedRatio = 0;
        root._lastPaintedRatio = -1;
        visible = true;
        refreshUptime();
        ringCanvas.requestPaint();
        stage.forceActiveFocus();
    }

    function close() {
        ringFillAnim.stop();
        root.animatedRatio = 0;
        visible = false;
    }

    function accept() {
        const current = optionsModel.get(root.sel);
        const actionId = current ? current.actionId : "";
        close();
        if (actionId) root.triggerAction(actionId);
    }

    function formatUptime(sec) {
        const total = Math.max(0, Math.floor(sec));
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        return `${h}:${String(m).padStart(2, "0")}`;
    }

    onVisibleChanged: {
        if (visible) {
            root._lastPaintedRatio = -1;
            ringCanvas.requestPaint();
        }
    }

    onTargetUptimeSecondsChanged: {
        if (root.visible) startRingFill();
    }

    onAnimatedRatioChanged: {
        if (Math.abs(animatedRatio - _lastPaintedRatio) >= 0.002 || animatedRatio === 0 || animatedRatio >= targetRatio) {
            _lastPaintedRatio = animatedRatio;
            ringCanvas.requestPaint();
        }
    }

    onSafeAccentChanged: if (root.visible) ringCanvas.requestPaint()
    onSafeLineChanged: if (root.visible) ringCanvas.requestPaint()
    onSafeRingWavesChanged: if (root.visible) ringCanvas.requestPaint()

    NumberAnimation {
        id: ringFillAnim
        target: root
        property: "animatedRatio"
        from: 0
        to: root.targetRatio
        duration: 650
        easing.type: Easing.OutCubic
    }

    IpcHandler {
        target: "power"

        function toggle() {
            if (root.visible) root.close();
            else root.open();
        }

        function open() { root.open(); }
        function close() { root.close(); }
    }

    Process {
        id: uptimeProc
        command: ["sh", "-c", "awk '{print $1}' /proc/uptime"]
        stdout: StdioCollector {
            onStreamFinished: {
                const val = parseFloat(text.trim());
                if (!isNaN(val)) {
                    root.targetUptimeSeconds = val;
                    if (root.visible) root.startRingFill();
                }
            }
        }
    }

    visible: false
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "material-power"

    Rectangle {
        anchors.fill: parent
        color: root.safeSurface
        opacity: 0.96

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Item {
        id: stage
        anchors.fill: parent
        focus: true

        Keys.onPressed: e => {
            if (!root.visible) return;
            const count = root.optionCount;
            if (!count) return;
            if (e.key === Qt.Key_Up || e.key === Qt.Key_K) {
                root.sel = (root.sel - 1 + count) % count;
            } else if (e.key === Qt.Key_Down || e.key === Qt.Key_J || e.key === Qt.Key_Tab) {
                root.sel = (root.sel + 1) % count;
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                root.accept();
            } else if (e.key === Qt.Key_Escape) {
                root.close();
            } else {
                return;
            }
            e.accepted = true;
        }

        // Figuras ambientales girando y flotando en el fondo
                Item {
            id: ambientLayer
            anchors.fill: parent
            visible: root.showAmbientShapes

            Repeater {
                model: root.ambientShapes

                Canvas {
                    id: bgShape
                    required property var modelData
                    readonly property real baseX: stage.width * modelData.xRel - width / 2
                    readonly property real baseY: stage.height * modelData.yRel - height / 2
                    property real driftOffset: 0

                    width: modelData.size
                    height: modelData.size
                    x: baseX + driftOffset * 0.6
                    y: baseY + driftOffset
                    opacity: modelData.alpha
                    antialiasing: true

                    RotationAnimation {
                        id: bgSpin
                        target: bgShape
                        property: "rotation"
                        running: root.visible && root.showAmbientShapes
                        loops: Animation.Infinite
                        from: 0
                        to: bgShape.modelData.cw ? 360 : -360
                        duration: bgShape.modelData.duration
                    }

                    SequentialAnimation {
                        id: bgDrift
                        running: root.visible && root.showAmbientShapes
                        loops: Animation.Infinite
                        NumberAnimation {
                            target: bgShape
                            property: "driftOffset"
                            from: -bgShape.modelData.drift
                            to: bgShape.modelData.drift
                            duration: 4200
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            target: bgShape
                            property: "driftOffset"
                            from: bgShape.modelData.drift
                            to: -bgShape.modelData.drift
                            duration: 4200
                            easing.type: Easing.InOutSine
                        }
                    }

                    Component.onCompleted: requestPaint()

                    onPaint: {
                        if (width <= 0 || height <= 0) return;
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.fillStyle = bgShape.modelData.accent
                            ? root.safeAccent.toString()
                            : root.safeText.toString();
                        root.drawExpressiveShape(ctx, width, height, bgShape.modelData.kind);
                    }

                    Connections {
                        target: root
                        function onVisibleChanged() {
                            if (root.visible && root.showAmbientShapes) {
                                bgSpin.restart();
                                bgDrift.restart();
                            } else {
                                bgSpin.stop();
                                bgDrift.stop();
                            }
                        }
                        function onSafeAccentChanged() {
                            if (bgShape.modelData.accent) bgShape.requestPaint();
                        }
                        function onSafeTextChanged() {
                            if (!bgShape.modelData.accent) bgShape.requestPaint();
                        }
                    }
                }
            }
        }


        Column {
            id: menuColumn
            anchors {
                left: parent.left
                leftMargin: Math.max(64, parent.width * 0.12)
                verticalCenter: parent.verticalCenter
            }
            spacing: 14

            Repeater {
                model: optionsModel

                Item {
                    id: optionItem
                    required property string title
                    required property string actionId
                    required property int index

                    readonly property bool selected: root.sel === index
                    readonly property var cfg: root.shapeFor(actionId)

                    width: optionRow.implicitWidth
                    height: optionRow.implicitHeight

                    Row {
                        id: optionRow
                        spacing: 18

                        Item {
                            id: badgeSlot
                            anchors.verticalCenter: parent.verticalCenter
                            width: optionItem.selected ? 34 : 0
                            height: 34
                            visible: width > 0

                            Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            Canvas {
                                id: cookieBadge
                                anchors.fill: parent
                                antialiasing: true

                                RotationAnimation on rotation {
                                    id: spinAnim
                                    running: optionItem.selected && root.visible
                                    loops: Animation.Infinite
                                    from: 0
                                    to: 360
                                    duration: optionItem.cfg.duration
                                    direction: RotationAnimation.Clockwise
                                }

                                onPaint: {
                                    if (width <= 0 || height <= 0) return;
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    root.traceCookie(
                                        ctx,
                                        width,
                                        height,
                                        optionItem.cfg.lobes,
                                        optionItem.cfg.outerRatio,
                                        optionItem.cfg.innerRatio,
                                        optionItem.cfg.ctrlRatio
                                    );
                                    ctx.fillStyle = root.safeAccent;
                                    ctx.fill();
                                }

                                Connections {
                                    target: optionItem
                                    function onSelectedChanged() {
                                        if (optionItem.selected) {
                                            cookieBadge.rotation = 0;
                                            cookieBadge.requestPaint();
                                            spinAnim.restart();
                                        } else {
                                            spinAnim.stop();
                                        }
                                    }
                                }
                                Connections {
                                    target: root
                                    function onSafeAccentChanged() { cookieBadge.requestPaint(); }
                                }
                            }
                        }

                        Text {
                            id: optionLabel
                            anchors.verticalCenter: parent.verticalCenter
                            transformOrigin: Item.Left
                            scale: optionItem.selected ? 1.55 : 1.0
                            text: optionItem.title
                            font.family: root.fontFamily
                            font.pixelSize: 40
                            font.bold: optionItem.selected
                            font.weight: optionItem.selected ? Font.Bold : Font.Normal
                            color: optionItem.selected ? root.safeText : root.safeSubText

                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.sel = optionItem.index
                        onClicked: {
                            root.sel = optionItem.index;
                            root.accept();
                        }
                    }
                }
            }
        }

        Item {
            anchors {
                right: parent.right
                rightMargin: Math.max(64, parent.width * 0.11)
                verticalCenter: parent.verticalCenter
            }
            width: Math.min(380, stage.width * 0.32)
            height: width
            visible: stage.width > 860

            Canvas {
                id: ringCanvas
                anchors.fill: parent
                antialiasing: true
                readonly property real progress: root.animatedRatio

                RotationAnimation on rotation {
                    running: root.visible
                    loops: Animation.Infinite
                    from: 0
                    to: 360
                    duration: 30000
                    direction: RotationAnimation.Clockwise
                }

                Component.onCompleted: requestPaint()

                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const size = Math.min(width, height);
                    const strokeWidth = Math.max(9, size * 0.032);
                    const waveAmp = Math.max(4.5, strokeWidth * 0.65);
                    const cx = width / 2;
                    const cy = height / 2;
                    const baseRadius = (size / 2) - strokeWidth - waveAmp - 4;

                    root.traceSineCircle(ctx, cx, cy, baseRadius, root.safeRingWaves, waveAmp);
                    ctx.strokeStyle = root.safeLine.toString();
                    ctx.lineWidth = strokeWidth;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    ctx.stroke();

                    if (progress > 0.001) {
                        const sweep = Math.PI * 2 * Math.min(1, progress);
                        ctx.save();
                        ctx.beginPath();
                        ctx.moveTo(cx, cy);
                        ctx.arc(cx, cy, size, -Math.PI / 2, -Math.PI / 2 + sweep, false);
                        ctx.closePath();
                        ctx.clip();

                        root.traceSineCircle(ctx, cx, cy, baseRadius, root.safeRingWaves, waveAmp);
                        ctx.strokeStyle = root.safeAccent.toString();
                        ctx.lineWidth = strokeWidth;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        ctx.stroke();
                        ctx.restore();
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 6

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "UPTIME"
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                    font.letterSpacing: 2.0
                    color: root.safeSubText
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.formatUptime(root.targetUptimeSeconds)
                    font.family: root.fontFamily
                    font.pixelSize: 58
                    font.bold: true
                    color: root.safeText
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    readonly property int winCount: Hyprland.toplevels.values.length
                    text: `${winCount} ${winCount === 1 ? "VENTANA ABIERTA" : "VENTANAS ABIERTAS"}`
                    font.family: root.fontFamily
                    font.pixelSize: 11
                    font.letterSpacing: 1.2
                    color: root.safeSubText
                }
            }
        }

        Row {
            anchors {
                left: parent.left
                leftMargin: Math.max(64, parent.width * 0.12)
                bottom: parent.bottom
                bottomMargin: 42
            }
            spacing: 28

            Text { text: "↑↓ SELECCIONAR"; font.family: root.fontFamily; font.pixelSize: 11; font.letterSpacing: 1.0; color: root.safeSubText }
            Text { text: "↵ CONFIRMAR"; font.family: root.fontFamily; font.pixelSize: 11; font.letterSpacing: 1.0; color: root.safeSubText }
            Text { text: "ESC CANCELAR"; font.family: root.fontFamily; font.pixelSize: 11; font.letterSpacing: 1.0; color: root.safeSubText }
        }
    }
}
