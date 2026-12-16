import QtQuick
import Quickshell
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
    property string fontFamily: "Roboto"
    property int ringWaves: 15

    readonly property color safeSurface: (surfaceColor && surfaceColor.toString() !== "") ? surfaceColor : "#141414"
    readonly property color safeTile: (tileColor && tileColor.toString() !== "") ? tileColor : "#1D1D1D"
    readonly property color safeLine: (lineColor && lineColor.toString() !== "") ? lineColor : "#2A2A2A"
    readonly property color safeText: (textColor && textColor.toString() !== "") ? textColor : "#F2F2F2"
    readonly property color safeSubText: (subTextColor && subTextColor.toString() !== "") ? subTextColor : "#8E8E8E"
    readonly property color safeAccent: (accentColor && accentColor.toString() !== "") ? accentColor : "#D71921"
    readonly property int safeRingWaves: Math.max(4, root.ringWaves)

    property string secretBuffer: ""
    property var secretShapes: []
    property string statusMsg: "MODO PRUEBA · ESCRIBE Y PULSA ENTER"
    property bool isError: false

    readonly property var shapeKinds: ["cookie", "circle", "pill", "diamond", "triangle"]

    function randomGlyphSpec() {
        const idx = Math.floor(Math.random() * root.shapeKinds.length);
        const dir = Math.random() < 0.5 ? 1 : -1;
        return {
            kind: root.shapeKinds[idx],
            angle: Math.floor(Math.random() * 360),
            spinStep: dir * 360,
            spinDuration: 6500 + Math.floor(Math.random() * 4500),
            useAccent: (Math.random() < 0.25)
        };
    }

    function syncSecretShapes(newText) {
        const prevLen = root.secretShapes.length;
        const nextLen = newText.length;
        if (nextLen === prevLen) return;

        let nextList = root.secretShapes.slice(0, Math.min(prevLen, nextLen));
        for (let i = nextList.length; i < nextLen; i++) {
            nextList.push(root.randomGlyphSpec());
        }
        root.secretShapes = nextList;
    }

    function clearSecret() {
        root.secretBuffer = "";
        root.secretShapes = [];
        hiddenInput.text = "";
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

    function drawSecretGlyph(ctx, w, h, kind) {
        const cx = w / 2;
        const cy = h / 2;
        const r = Math.min(w, h) * 0.44;
        ctx.beginPath();

        if (kind === "cookie") {
            root.appendCookieSubpath(ctx, cx, cy, 6, r, r * 0.72, 0.52);
        } else if (kind === "circle") {
            ctx.arc(cx, cy, r * 0.9, 0, Math.PI * 2);
        } else if (kind === "pill") {
            const pw = r * 1.85;
            const ph = r * 1.05;
            const rad = ph / 2;
            const x = cx - pw / 2;
            const y = cy - ph / 2;
            ctx.moveTo(x + rad, y);
            ctx.lineTo(x + pw - rad, y);
            ctx.quadraticCurveTo(x + pw, y, x + pw, y + rad);
            ctx.quadraticCurveTo(x + pw, y + ph, x + pw - rad, y + ph);
            ctx.lineTo(x + rad, y + ph);
            ctx.quadraticCurveTo(x, y + ph, x, y + ph - rad);
            ctx.quadraticCurveTo(x, y, x + rad, y);
            ctx.closePath();
        } else if (kind === "diamond") {
            ctx.moveTo(cx, cy - r);
            ctx.lineTo(cx + r * 0.88, cy);
            ctx.lineTo(cx, cy + r);
            ctx.lineTo(cx - r * 0.88, cy);
            ctx.closePath();
        } else {
            ctx.moveTo(cx, cy - r);
            ctx.lineTo(cx + r * 0.95, cy + r * 0.82);
            ctx.lineTo(cx - r * 0.95, cy + r * 0.82);
            ctx.closePath();
        }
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

    function focusInput() {
        stage.forceActiveFocus();
        hiddenInput.forceActiveFocus();
    }

    function open() {
        root.clearSecret();
        root.isError = false;
        root.statusMsg = "MODO PRUEBA · ESCRIBE Y PULSA ENTER";
        visible = true;
        lockRingCanvas.requestPaint();
        lockCookieCanvas.requestPaint();
        Qt.callLater(root.focusInput);
    }

    function close() {
        root.clearSecret();
        visible = false;
    }

    function submitTest() {
        if (root.secretBuffer.length === 0) {
            root.isError = true;
            root.statusMsg = "CAMPO VACÍO (PRUEBA)";
            return;
        }
        if (root.secretBuffer === "1234") {
            root.isError = false;
            root.statusMsg = "SIMULACIÓN OK (CLAVE DE PRUEBA: 1234)";
            unlockTimer.restart();
        } else {
            root.isError = true;
            root.statusMsg = "FALLO SIMULADO · PRUEBA '1234' O ESC";
            root.clearSecret();
        }
    }

    Timer {
        id: unlockTimer
        interval: 650
        repeat: false
        onTriggered: root.close()
    }

    IpcHandler {
        target: "lockpreview"

        function toggle() {
            if (root.visible) root.close();
            else root.open();
        }

        function open() { root.open(); }
        function close() { root.close(); }
    }

    visible: false
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "material-lock-preview"

    Rectangle {
        anchors.fill: parent
        color: root.safeSurface
        opacity: 0.96
    }

    Item {
        id: stage
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: e => {
            if (!root.visible) return;
            root.close();
            e.accepted = true;
        }

        TextInput {
            id: hiddenInput
            opacity: 0
            width: 1
            height: 1
            echoMode: TextInput.Password
            focus: root.visible

            onTextChanged: {
                root.secretBuffer = text;
                root.syncSecretShapes(text);
                if (text.length > 0) {
                    root.isError = false;
                    root.statusMsg = "MODO PRUEBA · PULSA ENTER PARA SIMULAR";
                }
            }

            Keys.onReturnPressed: e => {
                if (!root.visible) return;
                root.submitTest();
                e.accepted = true;
            }

            Keys.onEnterPressed: e => {
                if (!root.visible) return;
                root.submitTest();
                e.accepted = true;
            }

            Keys.onEscapePressed: e => {
                if (!root.visible) return;
                root.close();
                e.accepted = true;
            }
        }

        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -24
            spacing: 24

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 280
                height: 280

                Canvas {
                    id: lockRingCanvas
                    anchors.fill: parent
                    antialiasing: true

                    RotationAnimation on rotation {
                        running: root.visible
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 28000
                        direction: RotationAnimation.Clockwise
                    }

                    Component.onCompleted: requestPaint()

                    onPaint: {
                        if (width <= 0 || height <= 0) return;
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        const size = Math.min(width, height);
                        const strokeWidth = 8;
                        const waveAmp = 5;
                        const cx = width / 2;
                        const cy = height / 2;
                        const baseRadius = (size / 2) - strokeWidth - waveAmp - 4;

                        root.traceSineCircle(ctx, cx, cy, baseRadius, root.safeRingWaves, waveAmp);
                        ctx.strokeStyle = root.isError ? root.safeAccent.toString() : root.safeLine.toString();
                        ctx.lineWidth = strokeWidth;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        ctx.stroke();
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(new Date(), "h:mm AP")
                        font.family: root.fontFamily
                        font.pixelSize: 36
                        font.bold: true
                        color: root.safeText
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(new Date(), "ddd, d MMM")
                        font.family: root.fontFamily
                        font.pixelSize: 15
                        color: root.safeSubText
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 420
                height: 60
                radius: 30
                color: root.safeTile
                border.width: 1
                border.color: root.isError ? root.safeAccent : root.safeLine

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: root.focusInput()
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 18
                    spacing: 12

                    Canvas {
                        id: lockCookieCanvas
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        height: 30
                        antialiasing: true

                        RotationAnimation on rotation {
                            running: root.visible
                            loops: Animation.Infinite
                            from: 0
                            to: 360
                            duration: 9000
                            direction: RotationAnimation.Clockwise
                        }

                        Component.onCompleted: requestPaint()

                        onPaint: {
                            if (width <= 0 || height <= 0) return;
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.beginPath();
                            root.appendCookieSubpath(
                                ctx,
                                width / 2,
                                height / 2,
                                8,
                                Math.min(width, height) * 0.46,
                                Math.min(width, height) * 0.46 * 0.74,
                                0.52
                            );
                            ctx.fillStyle = root.safeAccent.toString();
                            ctx.fill();
                        }
                    }

                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(
                            0,
                            parent.width
                            - lockCookieCanvas.width
                            - (counterLabel.visible ? counterLabel.width + 12 : 0)
                            - 12
                        )
                        height: 32
                        clip: true

                        Text {
                            visible: root.secretShapes.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Contraseña (simulada)"
                            font.family: root.fontFamily
                            font.pixelSize: 15
                            color: root.safeSubText
                        }

                        Row {
                            visible: root.secretShapes.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            Repeater {
                                model: root.secretShapes

                                delegate: Canvas {
                                    id: glyphDelegate
                                    required property var modelData
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 18
                                    height: 18
                                    scale: 0.25
                                    opacity: 0.0
                                    rotation: modelData ? modelData.angle : 0
                                    antialiasing: true

                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: 240
                                            easing.type: Easing.OutBack
                                            easing.overshoot: 1.35
                                        }
                                    }

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 180
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    NumberAnimation on rotation {
                                        running: root.visible && glyphDelegate.modelData !== undefined
                                        loops: Animation.Infinite
                                        from: glyphDelegate.modelData ? glyphDelegate.modelData.angle : 0
                                        to: (glyphDelegate.modelData ? glyphDelegate.modelData.angle : 0)
                                            + (glyphDelegate.modelData ? glyphDelegate.modelData.spinStep : 360)
                                        duration: glyphDelegate.modelData ? glyphDelegate.modelData.spinDuration : 8000
                                        easing.type: Easing.Linear
                                    }

                                    Component.onCompleted: {
                                        requestPaint();
                                        scale = 1.0;
                                        opacity = 1.0;
                                    }

                                    onPaint: {
                                        if (width <= 0 || height <= 0 || !modelData) return;
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        root.drawSecretGlyph(ctx, width, height, modelData.kind);
                                        ctx.fillStyle = modelData.useAccent
                                            ? root.safeAccent.toString()
                                            : root.safeText.toString();
                                        ctx.fill();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        id: counterLabel
                        visible: root.secretBuffer.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.secretBuffer.length.toString()
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: root.isError ? root.safeAccent : root.safeSubText
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.statusMsg
                font.family: root.fontFamily
                font.pixelSize: 11
                font.letterSpacing: 1.1
                color: root.isError ? root.safeAccent : root.safeSubText
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 160
                height: 36
                radius: 18
                color: root.safeTile
                border.width: 1
                border.color: root.safeLine

                Text {
                    anchors.centerIn: parent
                    text: "SALIR (ESC)"
                    font.family: root.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1.2
                    color: root.safeText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.close()
                }
            }
        }
    }
}
