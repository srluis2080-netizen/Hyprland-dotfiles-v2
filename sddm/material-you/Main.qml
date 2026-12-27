import QtQuick
import QtQuick.Controls
import SddmComponents 2.0

Rectangle {
    id: root
    width: parent ? parent.width : 1600
    height: parent ? parent.height : 900

    function readConfigString(key, fallback) {
        if (typeof config === "undefined" || !config) return fallback;
        const val = config[key];
        if (val === undefined || val === null) return fallback;
        const str = String(val).trim();
        return str.length > 0 ? str : fallback;
    }

    function readConfigColor(key, fallback) {
        const str = readConfigString(key, "");
        if (!str) return fallback;
        const parsed = Qt.color(str);
        return parsed.a > 0 ? parsed : fallback;
    }

    readonly property string themeMode: readConfigString("Mode", "dark").toLowerCase()
    readonly property bool isLight: themeMode === "light"

    property bool capsLockActive: false
    property int capsOverride: -1
    property int numOverride: -1
    property bool numLockActive: false

    readonly property bool effectiveCapsLock: capsOverride === -1 ? root.capsLockActive : (capsOverride === 1)
    readonly property bool effectiveNumLock:  numOverride  === -1 ? root.numLockActive  : (numOverride  === 1)

    readonly property color surfaceColor: readConfigColor("Surface", isLight ? "#F6F5F0" : "#0B0B0B")
    readonly property color tileColor: readConfigColor("Tile", isLight ? "#EAE8E1" : "#141414")
    readonly property color lineColor: readConfigColor("Line", isLight ? "#C8C6BE" : "#262626")
    readonly property color textColor: readConfigColor("Text", isLight ? "#1A1C19" : "#F2F2F2")
    readonly property color subTextColor: readConfigColor("SubText", isLight ? "#555752" : "#9A9A9A")
    readonly property color accentColor: readConfigColor("Accent", isLight ? "#4F6328" : "#B8CE7E")
    readonly property color accentTextColor: readConfigColor("AccentText", isLight ? "#FFFFFF" : "#141F00")

    readonly property int passwordTargetLength: 11
    readonly property var shapeKinds: ["cookie", "circle", "pill", "diamond", "triangle"]

    color: root.surfaceColor

    property date currentTime: new Date()
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string errorMessage: ""
    property bool authBusy: false
    property int passwordLength: 0
    property var secretShapes: []

    readonly property real passwordFillRatio: Math.min(1.0, root.passwordLength / Math.max(1, root.passwordTargetLength))

    readonly property var ambientModel: [
        { kind: "cookie",   x: 0.08, y: 0.16, s: 88, r: 12,  dx: 38,  dy: 26,  dur: 7600,  spin: 360,  spinDur: 18000, tone: "accent" },
        { kind: "pill",     x: 0.91, y: 0.18, s: 82, r: -28, dx: -36, dy: 24,  dur: 8400,  spin: -360, spinDur: 22000, tone: "text" },
        { kind: "diamond",  x: 0.12, y: 0.82, s: 76, r: 22,  dx: 34,  dy: -30, dur: 9100,  spin: 360,  spinDur: 20000, tone: "line" },
        { kind: "triangle", x: 0.88, y: 0.78, s: 92, r: 44,  dx: -42, dy: -26, dur: 7200,  spin: -360, spinDur: 17000, tone: "accent" },
        { kind: "cookie",   x: 0.50, y: 0.10, s: 64, r: 60,  dx: 28,  dy: 18,  dur: 10200, spin: 360,  spinDur: 25000, tone: "line" },
        { kind: "circle",   x: 0.28, y: 0.28, s: 56, r: 0,   dx: -24, dy: -22, dur: 8900,  spin: 360,  spinDur: 27000, tone: "text" },
        { kind: "pill",     x: 0.73, y: 0.30, s: 68, r: 35,  dx: 26,  dy: -20, dur: 9500,  spin: -360, spinDur: 23000, tone: "line" },
        { kind: "diamond",  x: 0.32, y: 0.74, s: 62, r: -18, dx: 24,  dy: 28,  dur: 8100,  spin: 360,  spinDur: 19000, tone: "accent" },
        { kind: "cookie",   x: 0.69, y: 0.72, s: 74, r: 15,  dx: -30, dy: 24,  dur: 8700,  spin: -360, spinDur: 21000, tone: "text" },
        { kind: "triangle", x: 0.05, y: 0.50, s: 70, r: -12, dx: 26,  dy: -34, dur: 9800,  spin: 360,  spinDur: 24000, tone: "line" },
        { kind: "circle",   x: 0.95, y: 0.52, s: 60, r: 0,   dx: -28, dy: 30,  dur: 7900,  spin: -360, spinDur: 26000, tone: "accent" },
        { kind: "pill",     x: 0.52, y: 0.90, s: 76, r: 14,  dx: -32, dy: -16, dur: 10600, spin: 360,  spinDur: 28000, tone: "text" }
    ]

    function randomGlyphSpec() {
        const idx = Math.floor(Math.random() * root.shapeKinds.length);
        const dir = Math.random() < 0.5 ? 1 : -1;
        return {
            kind: root.shapeKinds[idx],
            angle: Math.floor(Math.random() * 360),
            spinStep: dir * 360,
            spinDuration: 6500 + Math.floor(Math.random() * 4500)
        };
    }

    function syncSecretShapes(nextLen) {
        const prevLen = root.secretShapes.length;
        if (nextLen === prevLen) return;

        let nextList = root.secretShapes.slice(0, Math.min(prevLen, nextLen));
        for (let i = nextList.length; i < nextLen; i++) {
            nextList.push(root.randomGlyphSpec());
        }
        root.secretShapes = nextList;
    }

    function syncLockStates() {
        if (typeof keyboard !== "undefined" && keyboard) {
            if (typeof keyboard.capsLock === "boolean") root.capsLockActive = keyboard.capsLock;
            if (typeof keyboard.numLock === "boolean") root.numLockActive = keyboard.numLock;
        }
    }

    function ambientToneColor(tone) {
        if (tone === "accent") return root.accentColor.toString();
        if (tone === "text") return root.textColor.toString();
        return root.lineColor.toString();
    }

    function repaintThemeVisuals() {
        ringCanvas.requestPaint();
        badgeCookieCanvas.requestPaint();
        capsCookieCanvas.requestPaint();
        numCookieCanvas.requestPaint();
        ambientRepeater.repaintAll();
    }

    onSurfaceColorChanged: repaintThemeVisuals()
    onTileColorChanged: repaintThemeVisuals()
    onLineColorChanged: repaintThemeVisuals()
    onTextColorChanged: repaintThemeVisuals()
    onAccentColorChanged: repaintThemeVisuals()
    onAccentTextColorChanged: repaintThemeVisuals()
    onPasswordFillRatioChanged: ringCanvas.requestPaint()
    onErrorMessageChanged: ringCanvas.requestPaint()
    onEffectiveCapsLockChanged: capsCookieCanvas.requestPaint()
    onEffectiveNumLockChanged: numCookieCanvas.requestPaint()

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

    function drawExpressiveShape(ctx, w, h, kind) {
        const cx = w / 2;
        const cy = h / 2;
        const r = Math.min(w, h) * 0.46;
        ctx.beginPath();

        if (kind === "cookie") {
            root.appendCookieSubpath(ctx, cx, cy, 6, r, r * 0.72, 0.52);
        } else if (kind === "circle") {
            ctx.arc(cx, cy, r * 0.90, 0, Math.PI * 2);
        } else if (kind === "pill") {
            const pw = r * 1.92;
            const ph = r * 1.02;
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

    function traceSineArc(ctx, cx, cy, baseRadius, waves, amp, startRatio, endRatio) {
        const clampedStart = Math.max(0, Math.min(1, startRatio));
        const clampedEnd = Math.max(clampedStart, Math.min(1, endRatio));
        const span = clampedEnd - clampedStart;
        if (span <= 0.0005) return false;

        const segments = Math.max(24, Math.ceil(waves * 24 * span));
        ctx.beginPath();
        for (let i = 0; i <= segments; i++) {
            const t = clampedStart + (i / segments) * span;
            const angle = -Math.PI / 2 + t * Math.PI * 2;
            const r = baseRadius + Math.sin(angle * waves) * amp;
            const x = cx + Math.cos(angle) * r;
            const y = cy + Math.sin(angle) * r;
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }
        return true;
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.currentTime = new Date()
    }

    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: root.syncLockStates()
    }

    Timer {
        id: repaintTimer
        interval: 120
        running: false
        repeat: false
        onTriggered: root.repaintThemeVisuals()
    }

    Connections {
        target: sddm
        function onLoginSucceeded() {
            root.authBusy = false;
            root.errorMessage = "";
        }
        function onLoginFailed() {
            root.authBusy = false;
            root.errorMessage = "CONTRASEÑA INCORRECTA";
            passwordInput.text = "";
            root.passwordLength = 0;
            root.secretShapes = [];
            passwordInput.forceActiveFocus();
        }
    }

    Item {
        id: ambientLayer
        anchors.fill: parent

        Repeater {
            id: ambientRepeater
            model: root.ambientModel

            function repaintAll() {
                for (let i = 0; i < count; i++) {
                    const item = itemAt(i);
                    if (item) item.requestPaint();
                }
            }

            delegate: Canvas {
                id: ambientShape
                required property var modelData

                property real driftX: 0
                property real driftY: 0

                x: ambientLayer.width * modelData.x - width / 2 + driftX
                y: ambientLayer.height * modelData.y - height / 2 + driftY
                width: modelData.s
                height: modelData.s
                rotation: modelData.r
                opacity: root.isLight ? 0.16 : 0.14
                antialiasing: true

                SequentialAnimation {
                    running: true
                    loops: Animation.Infinite

                    ParallelAnimation {
                        NumberAnimation { target: ambientShape; property: "driftX"; from: 0; to: ambientShape.modelData.dx; duration: ambientShape.modelData.dur; easing.type: Easing.InOutSine }
                        NumberAnimation { target: ambientShape; property: "driftY"; from: 0; to: ambientShape.modelData.dy; duration: ambientShape.modelData.dur; easing.type: Easing.InOutSine }
                    }
                    ParallelAnimation {
                        NumberAnimation { target: ambientShape; property: "driftX"; from: ambientShape.modelData.dx; to: 0; duration: ambientShape.modelData.dur; easing.type: Easing.InOutSine }
                        NumberAnimation { target: ambientShape; property: "driftY"; from: ambientShape.modelData.dy; to: 0; duration: ambientShape.modelData.dur; easing.type: Easing.InOutSine }
                    }
                }

                NumberAnimation on rotation {
                    running: true
                    loops: Animation.Infinite
                    from: ambientShape.modelData.r
                    to: ambientShape.modelData.r + ambientShape.modelData.spin
                    duration: ambientShape.modelData.spinDur
                    easing.type: Easing.Linear
                }

                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    root.drawExpressiveShape(ctx, width, height, modelData.kind);
                    ctx.fillStyle = root.ambientToneColor(modelData.tone);
                    ctx.fill();
                }
            }
        }
    }

    // Arriba a la derecha: CAPS y NUM compactos (galletas de 11 puntas sin letras en el centro)
    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 22
        anchors.rightMargin: 26
        spacing: 14

        Row {
            spacing: 6

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "CAPS"
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 1.0
                color: root.effectiveCapsLock ? root.accentColor : root.subTextColor
                opacity: root.effectiveCapsLock ? 1.0 : 0.65
            }

            Item {
                width: 34
                height: 34

                Canvas {
                    id: capsCookieCanvas
                    anchors.fill: parent
                    antialiasing: true
                    opacity: root.effectiveCapsLock ? 1.0 : 0.34

                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    RotationAnimation on rotation {
                        running: root.effectiveCapsLock
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 8500
                    }

                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.beginPath();
                        root.appendCookieSubpath(ctx, width / 2, height / 2, 11, width * 0.46, width * 0.46 * 0.76, 0.52);
                        ctx.fillStyle = root.effectiveCapsLock ? root.accentColor.toString() : root.lineColor.toString();
                        ctx.fill();
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.capsOverride = root.effectiveCapsLock ? 0 : 1
                }
            }
        }

        Row {
            spacing: 6

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "NUM"
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 1.0
                color: root.effectiveNumLock ? root.accentColor : root.subTextColor
                opacity: root.effectiveNumLock ? 1.0 : 0.65
            }

            Item {
                width: 34
                height: 34

                Canvas {
                    id: numCookieCanvas
                    anchors.fill: parent
                    antialiasing: true
                    opacity: root.effectiveNumLock ? 1.0 : 0.34

                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    RotationAnimation on rotation {
                        running: root.effectiveNumLock
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 8500
                    }

                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.beginPath();
                        root.appendCookieSubpath(ctx, width / 2, height / 2, 11, width * 0.46, width * 0.46 * 0.76, 0.52);
                        ctx.fillStyle = root.effectiveNumLock ? root.accentColor.toString() : root.lineColor.toString();
                        ctx.fill();
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.numOverride = root.effectiveNumLock ? 0 : 1
                }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 20

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 268
            height: 268

            Canvas {
                id: ringCanvas
                anchors.fill: parent
                antialiasing: true

                property real fillProgress: root.passwordFillRatio

                Behavior on fillProgress { NumberAnimation { duration: 550; easing.type: Easing.OutCubic } }
                onFillProgressChanged: requestPaint()

                RotationAnimation on rotation {
                    running: true
                    loops: Animation.Infinite
                    from: 0
                    to: 360
                    duration: root.authBusy ? 4500 : 32000
                }

                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const cx = width / 2;
                    const cy = height / 2;
                    const strokeWidth = 7;
                    const waveAmp = 5;
                    const baseRadius = Math.min(width, height) / 2 - strokeWidth - waveAmp - 4;

                    root.traceSineCircle(ctx, cx, cy, baseRadius, 15, waveAmp);
                    ctx.strokeStyle = root.lineColor.toString();
                    ctx.lineWidth = strokeWidth;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    ctx.stroke();

                    if (fillProgress > 0.001) {
                        const ok = root.traceSineArc(ctx, cx, cy, baseRadius, 15, waveAmp, 0.0, fillProgress);
                        if (ok) {
                            ctx.strokeStyle = root.errorMessage !== "" ? root.textColor.toString() : root.accentColor.toString();
                            ctx.lineWidth = strokeWidth + 1.5;
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";
                            ctx.stroke();
                        }
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(root.currentTime, "h:mm AP")
                    font.pixelSize: 38
                    font.bold: true
                    color: root.textColor
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(root.currentTime, "ddd, d MMM")
                    font.pixelSize: 14
                    color: root.subTextColor
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1) || userModel.lastUser
            font.pixelSize: 14
            font.bold: true
            color: root.accentColor
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 380
            height: 56
            radius: 28
            color: root.tileColor
            border.width: 1.5
            border.color: root.errorMessage !== "" ? root.accentColor : (passwordInput.activeFocus ? root.accentColor : root.lineColor)

            Row {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 16
                spacing: 10

                Canvas {
                    id: badgeCookieCanvas
                    width: 32
                    height: 32
                    anchors.verticalCenter: parent.verticalCenter
                    antialiasing: true

                    RotationAnimation on rotation {
                        running: true
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: root.authBusy ? 1600 : 10000
                    }

                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.beginPath();
                        root.appendCookieSubpath(ctx, width / 2, height / 2, 8, width * 0.46, width * 0.46 * 0.74, 0.52);
                        ctx.fillStyle = root.accentColor.toString();
                        ctx.fill();

                        ctx.beginPath();
                        ctx.arc(width / 2, height / 2, 4.2, 0, Math.PI * 2);
                        ctx.fillStyle = root.accentTextColor.toString();
                        ctx.fill();
                    }
                }

                Item {
                    width: parent.width - 88
                    height: parent.height
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        text: "Contraseña"
                        color: root.subTextColor
                        font.pixelSize: 15
                        visible: passwordInput.text.length === 0
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        spacing: 7
                        visible: root.secretShapes.length > 0

                        Repeater {
                            model: root.secretShapes

                            delegate: Canvas {
                                id: glyphDelegate
                                required property var modelData
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                height: 20
                                rotation: modelData ? modelData.angle : 0
                                antialiasing: true

                                NumberAnimation on rotation {
                                    running: true
                                    loops: Animation.Infinite
                                    from: glyphDelegate.modelData ? glyphDelegate.modelData.angle : 0
                                    to: (glyphDelegate.modelData ? glyphDelegate.modelData.angle : 0)
                                        + (glyphDelegate.modelData ? glyphDelegate.modelData.spinStep : 360)
                                    duration: glyphDelegate.modelData ? glyphDelegate.modelData.spinDuration : 8000
                                    easing.type: Easing.Linear
                                }

                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    if (!modelData) return;
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    root.drawExpressiveShape(ctx, width, height, modelData.kind);
                                    ctx.fillStyle = root.errorMessage !== "" ? root.textColor.toString() : root.accentColor.toString();
                                    ctx.fill();
                                }
                            }
                        }
                    }

                    TextInput {
                        id: passwordInput
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: "transparent"
                        selectionColor: "transparent"
                        selectedTextColor: "transparent"
                        cursorVisible: false
                        cursorDelegate: Item {}
                        font.pixelSize: 15
                        focus: true


                        onTextChanged: {
                            root.passwordLength = text.length;
                            root.syncSecretShapes(text.length);
                            root.syncLockStates();
                            if (text.length > 0 && root.errorMessage !== "") {
                                root.errorMessage = "";
                            }
                        }

                        function submitLogin() {
                            root.authBusy = true;
                            var u = userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1) || userModel.lastUser;
                            sddm.login(u, passwordInput.text, root.sessionIndex);
                        }

                        Keys.onReturnPressed: submitLogin()
                        Keys.onEnterPressed: submitLogin()
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.passwordLength > 0
                    text: root.passwordLength + "/" + root.passwordTargetLength
                    font.pixelSize: 12
                    font.bold: true
                    color: root.subTextColor
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.errorMessage !== "" ? root.errorMessage : "PULSA ENTER PARA ENTRAR"
            font.pixelSize: 11
            font.letterSpacing: 1.1
            color: root.errorMessage !== "" ? root.accentColor : root.subTextColor
        }
    }

    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 28
        anchors.bottomMargin: 24
        spacing: 10

        Rectangle {
            height: 38
            width: sessionText.implicitWidth + 30
            radius: 19
            color: root.tileColor
            border.width: 1
            border.color: root.lineColor

            Text {
                id: sessionText
                anchors.centerIn: parent
                text: sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.UserRole + 4) || "Sesión"
                color: root.textColor
                font.pixelSize: 12
                font.bold: true
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.sessionIndex = (root.sessionIndex + 1) % sessionModel.rowCount()
            }
        }

        Rectangle {
            width: 38
            height: 38
            radius: 19
            color: root.tileColor
            border.width: 1
            border.color: root.lineColor

            Text {
                anchors.centerIn: parent
                text: "↻"
                color: root.textColor
                font.pixelSize: 15
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.reboot()
            }
        }

        Rectangle {
            width: 38
            height: 38
            radius: 19
            color: root.accentColor

            Text {
                anchors.centerIn: parent
                text: "⏻"
                color: root.accentTextColor
                font.pixelSize: 15
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.powerOff()
            }
        }
    }

    Shortcut {
        sequence: "Ctrl+Alt+C"
        onActivated: root.capsOverride = root.effectiveCapsLock ? 0 : 1
    }

    Shortcut {
        sequence: "Ctrl+Alt+N"
        onActivated: root.numOverride = root.effectiveNumLock ? 0 : 1
    }

    Component.onCompleted: {
        console.log("SDDM DBG", readConfigString("Surface", ""), readConfigString("Accent", ""), root.surfaceColor, root.accentColor);
        syncLockStates();
        passwordInput.forceActiveFocus();
        repaintThemeVisuals();
        repaintTimer.start();
    }
}
