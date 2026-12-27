import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland

Scope {
    id: root

    property color surfaceColor: "#0B0B0B"
    property color tileColor: "#141414"
    property color lineColor: "#262626"
    property color textColor: "#F2F2F2"
    property color subTextColor: "#9A9A9A"
    property color accentColor: "#D71921"
    property color accentTextColor: "#0B0B0B"
    property string fontFamily: "Roboto"
    property int ringWaves: 15
    property int maxFailedAttempts: 5
    property int ringFillDuration: 750
    property int ambientShapeCount: 16
    property int ambientMinSize: 42
    property int ambientMaxSize: 96
    property real ambientShapeOpacity: 0.16
    property string pamConfig: "hyprlock"

    readonly property color safeSurface: (surfaceColor && surfaceColor.toString() !== "") ? surfaceColor : "#0B0B0B"
    readonly property color safeTile: (tileColor && tileColor.toString() !== "") ? tileColor : "#141414"
    readonly property color safeLine: (lineColor && lineColor.toString() !== "") ? lineColor : "#262626"
    readonly property color safeText: (textColor && textColor.toString() !== "") ? textColor : "#F2F2F2"
    readonly property color safeSubText: (subTextColor && subTextColor.toString() !== "") ? subTextColor : "#9A9A9A"
    readonly property color safeAccent: (accentColor && accentColor.toString() !== "") ? accentColor : "#D71921"
    readonly property color safeAccentText: (accentTextColor && accentTextColor.toString() !== "") ? accentTextColor : "#0B0B0B"
    readonly property int safeRingWaves: Math.max(4, root.ringWaves)
    readonly property int safeMaxAttempts: Math.max(1, root.maxFailedAttempts)
    readonly property int safeFillDuration: Math.max(100, root.ringFillDuration)
    readonly property int safeAmbientCount: Math.max(0, Math.min(40, root.ambientShapeCount))
    readonly property int safeMinSize: Math.max(16, root.ambientMinSize)
    readonly property int safeMaxSize: Math.max(root.safeMinSize + 8, root.ambientMaxSize)
    readonly property real safeAmbientOpacity: Math.max(0.02, Math.min(0.65, root.ambientShapeOpacity))

    property string secretBuffer: ""
    property var secretShapes: []
    property var ambientShapes: []
    property string statusMsg: "INGRESA TU CONTRASEÑA"
    property bool isError: false
    property bool isUnlocking: false
    property bool authInProgress: false
    property int failedAttempts: 0
    property date currentTime: new Date()

    // Estados de botones rápidos
    property bool btPowered: false
    property string btDeviceName: "Sin dispositivo"
    property int btBattery: -1
    property bool dndActive: false
    property bool nightLightActive: false
    property bool powerConfirmOpen: false

    // Estado del reproductor MPRIS
    property string mediaStatus: "Stopped"
    property string mediaTitle: "Sin reproducción"
    property string mediaArtist: "MPRIS"
    property string mediaArtUrl: ""
    property real mediaPosSec: 0
    property real mediaLenSec: 0
    property bool isSeeking: false

    readonly property bool isPlaying: mediaStatus === "Playing"
    readonly property real mediaProgress: (mediaLenSec > 0)
        ? Math.max(0, Math.min(1, mediaPosSec / mediaLenSec))
        : 0

    readonly property string btLockLabel: {
        if (!btPowered) return "BT · Off";
        if (btDeviceName === "Sin dispositivo" || btDeviceName === "") return "Bluetooth";
        return btBattery >= 0 ? (btDeviceName + " · " + btBattery + "%") : btDeviceName;
    }

    readonly property var shapeKinds: ["cookie", "circle", "pill", "diamond", "triangle"]

    function repaintLockVisuals() {
        btLockCanvas.requestPaint();
        nlLockCanvas.requestPaint();
        powerLockCanvas.requestPaint();
        lockCookieMaskCanvas.requestPaint();
        lockPlayCookieCanvas.requestPaint();
        mediaLockWaveCanvas.requestPaint();
        seekLockStepCanvas.requestPaint();
        lockRingCanvas.requestPaint();
        lockCookieCanvas.requestPaint();
    }

    onBtPoweredChanged: btLockCanvas.requestPaint()
    onNightLightActiveChanged: nlLockCanvas.requestPaint()
    onPowerConfirmOpenChanged: powerLockCanvas.requestPaint()
    onMediaStatusChanged: {
        mediaLockWaveCanvas.requestPaint();
        lockPlayCookieCanvas.requestPaint();
    }
    onMediaProgressChanged: mediaLockWaveCanvas.requestPaint()
    onMediaArtUrlChanged: lockCookieMaskCanvas.requestPaint()
    onSafeSurfaceChanged: repaintLockVisuals()
    onSafeTileChanged: repaintLockVisuals()
    onSafeAccentChanged: repaintLockVisuals()
    onSafeAccentTextChanged: repaintLockVisuals()
    onSafeTextChanged: repaintLockVisuals()
    onSafeLineChanged: repaintLockVisuals()

    function pickEdgeBiasedCoord(edgeBias) {
        if (!edgeBias) {
            return -0.03 + Math.random() * 1.06;
        }
        if (Math.random() < 0.5) {
            return -0.03 + Math.random() * 0.16;
        }
        return 0.87 + Math.random() * 0.16;
    }

    function generateAmbientShapes() {
        let list = [];
        const spanSize = root.safeMaxSize - root.safeMinSize;
        for (let i = 0; i < root.safeAmbientCount; i++) {
            const kind = root.shapeKinds[Math.floor(Math.random() * root.shapeKinds.length)];
            const size = root.safeMinSize + Math.floor(Math.random() * (spanSize + 1));
            const edgeSlot = i < Math.min(6, root.safeAmbientCount);
            const nx = edgeSlot
                ? (i % 2 === 0 ? root.pickEdgeBiasedCoord(true) : (-0.03 + Math.random() * 1.06))
                : (-0.03 + Math.random() * 1.06);
            const ny = edgeSlot
                ? (i % 2 === 1 ? root.pickEdgeBiasedCoord(true) : (-0.03 + Math.random() * 1.06))
                : (-0.03 + Math.random() * 1.06);
            const driftX = (Math.random() < 0.5 ? -1 : 1) * (24 + Math.floor(Math.random() * 52));
            const driftY = (Math.random() < 0.5 ? -1 : 1) * (20 + Math.floor(Math.random() * 46));
            const moveDuration = 5500 + Math.floor(Math.random() * 6500);
            const spinDir = Math.random() < 0.5 ? 1 : -1;
            const spinDuration = 9000 + Math.floor(Math.random() * 11000);
            const angle = Math.floor(Math.random() * 360);
            const colorRoll = Math.random();
            const tone = colorRoll < 0.22 ? "accent" : (colorRoll < 0.62 ? "text" : "line");

            list.push({
                kind: kind,
                size: size,
                nx: nx,
                ny: ny,
                driftX: driftX,
                driftY: driftY,
                moveDuration: moveDuration,
                angle: angle,
                spinStep: spinDir * 360,
                spinDuration: spinDuration,
                tone: tone
            });
        }
        root.ambientShapes = list;
    }

    function ambientToneColor(tone) {
        if (tone === "accent") return root.safeAccent.toString();
        if (tone === "text") return root.safeText.toString();
        return root.safeLine.toString();
    }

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
        const r = Math.min(w, h) * 0.48;
        ctx.beginPath();

        if (kind === "cookie") {
            root.appendCookieSubpath(ctx, cx, cy, 6, r, r * 0.72, 0.52);
        } else if (kind === "circle") {
            ctx.arc(cx, cy, r * 0.92, 0, Math.PI * 2);
        } else if (kind === "pill") {
            const pw = r * 1.9;
            const ph = r * 1.08;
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
            ctx.lineTo(cx + r * 0.9, cy);
            ctx.lineTo(cx, cy + r);
            ctx.lineTo(cx - r * 0.9, cy);
            ctx.closePath();
        } else {
            ctx.moveTo(cx, cy - r);
            ctx.lineTo(cx + r * 0.96, cy + r * 0.84);
            ctx.lineTo(cx - r * 0.96, cy + r * 0.84);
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

    function refreshLockControls() {
        if (!quickStateProc.running) quickStateProc.running = true;
        if (!lockMprisProc.running) lockMprisProc.running = true;
    }

    function toggleBluetooth() {
        const nextState = root.btPowered ? "off" : "on";
        actionProc.command = ["sh", "-c", "bluetoothctl power " + nextState + " >/dev/null 2>&1"];
        actionProc.running = true;
        quickRefreshTimer.restart();
    }

    function toggleDnd() {
        const nextVal = !root.dndActive;
        root.dndActive = nextVal;
        actionProc.command = [
            "sh", "-c",
            "if command -v swaync-client >/dev/null 2>&1; then " +
            "  swaync-client -d " + (nextVal ? "true" : "false") + " >/dev/null 2>&1 || swaync-client -df >/dev/null 2>&1; " +
            "fi"
        ]
        actionProc.running = true;
        quickRefreshTimer.restart();
    }

    function toggleNightLight() {
        const nextVal = !root.nightLightActive;
        root.nightLightActive = nextVal;
        actionProc.command = [
            "sh", "-c",
            nextVal
                ? "pgrep -x hyprsunset >/dev/null 2>&1 || hyprsunset -t 3500 >/dev/null 2>&1 &"
                : "pkill -x hyprsunset >/dev/null 2>&1 || true"
        ]
        actionProc.running = true;
        quickRefreshTimer.restart();
    }

    function triggerPowerOff() {
        root.powerConfirmOpen = false;
        actionProc.command = ["sh", "-c", "systemctl poweroff"];
        actionProc.running = true;
    }

    function mediaAction(cmd) {
        actionProc.command = ["sh", "-c", "playerctl " + cmd + " >/dev/null 2>&1"];
        actionProc.running = true;
        mprisRefreshTimer.restart();
    }

    function seekMediaToFraction(frac, commitToPlayer) {
        if (root.mediaLenSec <= 0) return;
        const clampedFrac = Math.max(0, Math.min(1, frac));
        const targetSec = clampedFrac * root.mediaLenSec;
        root.mediaPosSec = targetSec;
        mediaLockWaveCanvas.requestPaint();

        if (commitToPlayer) {
            actionProc.command = [
                "sh", "-c",
                "playerctl position " + targetSec.toFixed(2) + " >/dev/null 2>&1"
            ];
            actionProc.running = true;
            mprisRefreshTimer.restart();
        }
    }

    function seekRelativeSeconds(deltaSec) {
        const sign = deltaSec >= 0 ? "+" : "-";
        const absSec = Math.abs(deltaSec);

        if (root.mediaLenSec > 0) {
            root.mediaPosSec = Math.max(0, Math.min(root.mediaLenSec, root.mediaPosSec + deltaSec));
            mediaLockWaveCanvas.requestPaint();
        }

        actionProc.command = [
            "sh", "-c",
            "playerctl position " + absSec + sign + " >/dev/null 2>&1"
        ];
        actionProc.running = true;
        mprisRefreshTimer.restart();
    }

    function lockSession() {
        if (sessionLock.locked) return;
        root.isUnlocking = false;
        root.failedAttempts = 0;
        root.powerConfirmOpen = false;
        root.generateAmbientShapes();
        root.clearSecret();
        root.isError = false;
        root.authInProgress = false;
        root.statusMsg = "INGRESA TU CONTRASEÑA";
        root.currentTime = new Date();
        root.refreshLockControls();
        sessionLock.locked = true;
    }

    function submitPassword() {
        if (!sessionLock.locked || root.authInProgress || root.isUnlocking || pam.active) return;
        if (root.secretBuffer.length === 0) {
            root.isError = true;
            root.statusMsg = "CAMPO VACÍO";
            return;
        }
        root.authInProgress = true;
        root.isError = false;
        root.statusMsg = "VERIFICANDO...";
        const ok = pam.start();
        if (!ok) {
            root.authInProgress = false;
            root.isError = true;
            root.statusMsg = "ERROR AL INICIAR PAM";
        }
    }

    Process {
        id: quickStateProc
        command: [
            "sh", "-c",
            "if command -v bluetoothctl >/dev/null 2>&1; then " +
            "  pwr=$(bluetoothctl show 2>/dev/null | awk '/Powered:/ {print $2}'); " +
            "  dev=$(bluetoothctl devices Connected 2>/dev/null | head -n1); " +
            "  mac=$(echo \"$dev\" | awk '{print $2}'); " +
            "  name=$(echo \"$dev\" | cut -d' ' -f3-); " +
            "  bat=''; " +
            "  if [ -n \"$mac\" ]; then " +
            "    bat=$(bluetoothctl info \"$mac\" 2>/dev/null | awk -F'[()]' '/Battery Percentage:/ {print $2}'); " +
            "  fi; " +
            "  echo \"BT_PWR:${pwr:-no}|BT_NAME:${name}|BT_BAT:${bat}\"; " +
            "fi; " +
            "if command -v swaync-client >/dev/null 2>&1; then " +
            "  dnd_st=$(swaync-client -D 2>/dev/null || echo 'false'); " +
            "  echo \"DND:${dnd_st}\"; " +
            "fi; " +
            "if pgrep -x hyprsunset >/dev/null 2>&1; then echo \"NL:1\"; else echo \"NL:0\"; fi"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                const txt = line.trim();
                if (txt === "") return;

                if (txt.indexOf("BT_PWR:") === 0) {
                    const parts = txt.split("|");
                    const pwrVal = (parts[0] || "").replace("BT_PWR:", "");
                    const nameVal = (parts[1] || "").replace("BT_NAME:", "").trim();
                    const batVal = (parts[2] || "").replace("BT_BAT:", "").trim();

                    root.btPowered = (pwrVal === "yes");
                    root.btDeviceName = (nameVal !== "") ? nameVal : "Sin dispositivo";
                    const parsedBat = parseInt(batVal, 10);
                    root.btBattery = (!isNaN(parsedBat) && parsedBat >= 0 && parsedBat <= 100) ? parsedBat : -1;
                } else if (txt.indexOf("DND:") === 0) {
                    const dndVal = txt.replace("DND:", "").trim().toLowerCase();
                    root.dndActive = (dndVal === "true" || dndVal === "1" || dndVal === "on");
                } else if (txt.indexOf("NL:") === 0) {
                    root.nightLightActive = (txt.replace("NL:", "").trim() === "1");
                }
            }
        }
    }

    Process {
        id: lockMprisProc
        command: [
            "sh", "-c",
            "if command -v playerctl >/dev/null 2>&1; then " +
            "  st=$(playerctl status 2>/dev/null || echo 'Stopped'); " +
            "  ti=$(playerctl metadata title 2>/dev/null || echo 'Sin reproducción'); " +
            "  ar=$(playerctl metadata artist 2>/dev/null || echo 'MPRIS'); " +
            "  pos=$(playerctl position 2>/dev/null || echo '0'); " +
            "  len=$(playerctl metadata mpris:length 2>/dev/null || echo '0'); " +
            "  art=$(playerctl metadata mpris:artUrl 2>/dev/null || echo ''); " +
            "  echo \"ART:${art}\"; " +
            "  echo \"STATUS:${st}\"; " +
            "  echo \"TITLE:${ti}\"; " +
            "  echo \"ARTIST:${ar}\"; " +
            "  echo \"POS:${pos}\"; " +
            "  echo \"LEN_US:${len}\"; " +
            "fi"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                const txt = line.trim();
                if (txt.indexOf("ART:") === 0) {
                    let rawArt = txt.replace("ART:", "").trim();
                    if (rawArt.indexOf("/") === 0) {
                        rawArt = "file://" + rawArt;
                    }
                    root.mediaArtUrl = rawArt;
                } else if (txt.indexOf("STATUS:") === 0) {
                    root.mediaStatus = txt.replace("STATUS:", "").trim() || "Stopped";
                } else if (txt.indexOf("TITLE:") === 0) {
                    root.mediaTitle = txt.replace("TITLE:", "").trim() || "Sin reproducción";
                } else if (txt.indexOf("ARTIST:") === 0) {
                    root.mediaArtist = txt.replace("ARTIST:", "").trim() || "MPRIS";
                } else if (txt.indexOf("POS:") === 0) {
                    if (!root.isSeeking) {
                        const p = parseFloat(txt.replace("POS:", "").trim());
                        if (!isNaN(p) && p >= 0) root.mediaPosSec = p;
                    }
                } else if (txt.indexOf("LEN_US:") === 0) {
                    const lUs = parseFloat(txt.replace("LEN_US:", "").trim());
                    if (!isNaN(lUs) && lUs > 0) root.mediaLenSec = lUs / 1000000.0;
                    else root.mediaLenSec = 0;
                }
            }
        }
    }

    Process { id: actionProc }

    Timer {
        id: quickRefreshTimer
        interval: 400
        repeat: false
        onTriggered: if (!quickStateProc.running) quickStateProc.running = true
    }

    Timer {
        id: mprisRefreshTimer
        interval: 250
        repeat: false
        onTriggered: if (!lockMprisProc.running) lockMprisProc.running = true
    }

    Timer {
        interval: 2500
        running: sessionLock.locked
        repeat: true
        onTriggered: if (!quickStateProc.running) quickStateProc.running = true
    }

    Timer {
        interval: 1000
        running: sessionLock.locked
        repeat: true
        onTriggered: {
            root.currentTime = new Date();
            if (!lockMprisProc.running) lockMprisProc.running = true;
        }
    }

    Component.onCompleted: {
        root.generateAmbientShapes();
        root.refreshLockControls();
        root.repaintLockVisuals();
    }

    PamContext {
        id: pam
        configDirectory: "/etc/pam.d"
        config: root.pamConfig

        onPamMessage: {
            if (pam.responseRequired) {
                pam.respond(root.secretBuffer);
            } else if (pam.message.length > 0) {
                root.statusMsg = pam.message.toUpperCase();
                root.isError = pam.messageIsError;
            }
        }

        onCompleted: result => {
            root.authInProgress = false;
            if (result === PamResult.Success) {
                root.failedAttempts = 0;
                root.powerConfirmOpen = false;
                root.clearSecret();
                root.isError = false;
                root.statusMsg = "DESBLOQUEADO";
                root.isUnlocking = true;
            } else {
                root.failedAttempts = Math.min(root.safeMaxAttempts, root.failedAttempts + 1);
                root.clearSecret();
                root.isError = true;
                if (root.failedAttempts >= root.safeMaxAttempts) {
                    root.statusMsg = "LÍMITE DE INTENTOS (" + root.failedAttempts + "/" + root.safeMaxAttempts + ")";
                } else {
                    root.statusMsg = "CONTRASEÑA INCORRECTA (" + root.failedAttempts + "/" + root.safeMaxAttempts + ")";
                }
            }
        }

        onError: error => {
            root.authInProgress = false;
            root.clearSecret();
            root.isError = true;
            root.statusMsg = "ERROR DE AUTENTICACIÓN";
        }
    }

    IpcHandler {
        target: "lockscreen"

        function lock() {
            root.lockSession();
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: false

        WlSessionLockSurface {
            id: lockSurface
            color: root.safeSurface

            function focusInput() {
                stage.forceActiveFocus();
                hiddenInput.forceActiveFocus();
            }

            function playEnterAnimation() {
                unlockAnim.stop();
                lockEnterAnim.stop();
                stage.opacity = 0.0;
                stage.scale = 0.96;
                lockEnterAnim.restart();
            }

            Component.onCompleted: {
                root.repaintLockVisuals();
                if (sessionLock.locked) {
                    Qt.callLater(() => {
                        lockSurface.playEnterAnimation();
                        lockSurface.focusInput();
                        root.refreshLockControls();
                    });
                }
            }

            Connections {
                target: sessionLock

                function onLockedChanged() {
                    if (sessionLock.locked) {
                        Qt.callLater(() => {
                            lockSurface.playEnterAnimation();
                            lockSurface.focusInput();
                            root.repaintLockVisuals();
                            root.refreshLockControls();
                        });
                    } else {
                        lockEnterAnim.stop();
                        unlockAnim.stop();
                        root.powerConfirmOpen = false;
                        stage.opacity = 1.0;
                        stage.scale = 1.0;
                    }
                }
            }

            Connections {
                target: root

                function onIsUnlockingChanged() {
                    if (root.isUnlocking) {
                        lockEnterAnim.stop();
                        unlockAnim.restart();
                    } else {
                        unlockAnim.stop();
                        stage.opacity = 1.0;
                        stage.scale = 1.0;
                    }
                }
            }

            ParallelAnimation {
                id: lockEnterAnim

                NumberAnimation {
                    target: stage
                    property: "opacity"
                    from: 0.0
                    to: 1.0
                    duration: 220
                    easing.type: Easing.OutCubic
                }

                NumberAnimation {
                    target: stage
                    property: "scale"
                    from: 0.96
                    to: 1.0
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }

            ParallelAnimation {
                id: unlockAnim

                NumberAnimation {
                    target: stage
                    property: "opacity"
                    to: 0.0
                    duration: 220
                    easing.type: Easing.OutCubic
                }

                NumberAnimation {
                    target: stage
                    property: "scale"
                    to: 0.96
                    duration: 220
                    easing.type: Easing.OutCubic
                }

                onStopped: {
                    if (root.isUnlocking) {
                        root.isUnlocking = false;
                        sessionLock.locked = false;
                        stage.opacity = 1.0;
                        stage.scale = 1.0;
                    }
                }
            }

            Item {
                id: stage
                anchors.fill: parent
                focus: true
                opacity: 1.0
                scale: 1.0

                // Fondo adaptable al tema activo (claro u oscuro)
                Rectangle {
                    anchors.fill: parent
                    z: -2
                    color: root.safeSurface
                }

                Item {
                    id: ambientShapesLayer
                    anchors.fill: parent
                    z: -1

                    Repeater {
                        model: root.ambientShapes

                        delegate: Canvas {
                            id: ambientGlyph
                            required property var modelData
                            readonly property real baseX: modelData
                                ? (stage.width * modelData.nx - width / 2)
                                : 0
                            readonly property real baseY: modelData
                                ? (stage.height * modelData.ny - height / 2)
                                : 0

                            width: modelData ? modelData.size : 56
                            height: modelData ? modelData.size : 56
                            x: baseX
                            y: baseY
                            opacity: root.safeAmbientOpacity
                            rotation: modelData ? modelData.angle : 0
                            antialiasing: true

                            SequentialAnimation {
                                running: sessionLock.locked && ambientGlyph.modelData !== undefined
                                loops: Animation.Infinite

                                ParallelAnimation {
                                    NumberAnimation {
                                        target: ambientGlyph
                                        property: "x"
                                        from: ambientGlyph.baseX
                                        to: ambientGlyph.baseX + (ambientGlyph.modelData ? ambientGlyph.modelData.driftX : 0)
                                        duration: ambientGlyph.modelData ? ambientGlyph.modelData.moveDuration : 7000
                                        easing.type: Easing.InOutSine
                                    }

                                    NumberAnimation {
                                        target: ambientGlyph
                                        property: "y"
                                        from: ambientGlyph.baseY
                                        to: ambientGlyph.baseY + (ambientGlyph.modelData ? ambientGlyph.modelData.driftY : 0)
                                        duration: ambientGlyph.modelData ? ambientGlyph.modelData.moveDuration : 7000
                                        easing.type: Easing.InOutSine
                                    }
                                }

                                ParallelAnimation {
                                    NumberAnimation {
                                        target: ambientGlyph
                                        property: "x"
                                        from: ambientGlyph.baseX + (ambientGlyph.modelData ? ambientGlyph.modelData.driftX : 0)
                                        to: ambientGlyph.baseX
                                        duration: ambientGlyph.modelData ? ambientGlyph.modelData.moveDuration : 7000
                                        easing.type: Easing.InOutSine
                                    }

                                    NumberAnimation {
                                        target: ambientGlyph
                                        property: "y"
                                        from: ambientGlyph.baseY + (ambientGlyph.modelData ? ambientGlyph.modelData.driftY : 0)
                                        to: ambientGlyph.baseY
                                        duration: ambientGlyph.modelData ? ambientGlyph.modelData.moveDuration : 7000
                                        easing.type: Easing.InOutSine
                                    }
                                }
                            }

                            NumberAnimation on rotation {
                                running: sessionLock.locked && ambientGlyph.modelData !== undefined
                                loops: Animation.Infinite
                                from: ambientGlyph.modelData ? ambientGlyph.modelData.angle : 0
                                to: (ambientGlyph.modelData ? ambientGlyph.modelData.angle : 0)
                                    + (ambientGlyph.modelData ? ambientGlyph.modelData.spinStep : 360)
                                duration: ambientGlyph.modelData ? ambientGlyph.modelData.spinDuration : 12000
                                easing.type: Easing.Linear
                            }

                            Component.onCompleted: requestPaint()

                            onPaint: {
                                if (width <= 0 || height <= 0 || !modelData) return;
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                root.drawSecretGlyph(ctx, width, height, modelData.kind);
                                ctx.fillStyle = root.ambientToneColor(modelData.tone);
                                ctx.fill();
                            }
                        }
                    }
                }

                TextInput {
                    id: hiddenInput
                    opacity: 0
                    width: 1
                    height: 1
                    echoMode: TextInput.Password
                    focus: sessionLock.locked
                    enabled: !root.authInProgress && !root.isUnlocking
                    text: root.secretBuffer

                    onTextEdited: {
                        root.secretBuffer = text;
                        root.syncSecretShapes(text);
                        if (text.length > 0 && !root.authInProgress) {
                            root.isError = false;
                            root.statusMsg = "PULSA ENTER PARA DESBLOQUEAR";
                        }
                    }

                    Keys.onReturnPressed: e => {
                        root.submitPassword();
                        e.accepted = true;
                    }

                    Keys.onEnterPressed: e => {
                        root.submitPassword();
                        e.accepted = true;
                    }
                }

                Connections {
                    target: root
                    function onSecretBufferChanged() {
                        if (hiddenInput.text !== root.secretBuffer) {
                            hiddenInput.text = root.secretBuffer;
                        }
                        if (root.secretBuffer.length === 0 && root.secretShapes.length > 0) {
                            root.secretShapes = [];
                        }
                    }
                    function onIsErrorChanged() {
                        lockRingCanvas.requestPaint();
                    }
                    function onFailedAttemptsChanged() {
                        lockRingCanvas.requestPaint();
                    }
                }

                // --- Centro: Reloj solar de 15 puntas + cápsula de contraseña ---
                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -42
                    spacing: 22

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 280
                        height: 280

                        Canvas {
                            id: lockRingCanvas
                            anchors.fill: parent
                            antialiasing: true

                            property real fillProgress: root.failedAttempts / root.safeMaxAttempts

                            Behavior on fillProgress {
                                NumberAnimation {
                                    duration: root.safeFillDuration
                                    easing.type: Easing.OutCubic
                                }
                            }

                            onFillProgressChanged: requestPaint()

                            Component.onCompleted: requestPaint()

                            RotationAnimation on rotation {
                                running: sessionLock.locked
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: root.authInProgress ? 4000 : 28000
                                direction: RotationAnimation.Clockwise
                            }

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
                                ctx.strokeStyle = root.safeLine.toString();
                                ctx.lineWidth = strokeWidth;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.stroke();

                                if (fillProgress > 0.001) {
                                    const hasArc = root.traceSineArc(
                                        ctx,
                                        cx,
                                        cy,
                                        baseRadius,
                                        root.safeRingWaves,
                                        waveAmp,
                                        0.0,
                                        fillProgress
                                    );
                                    if (hasArc) {
                                        ctx.strokeStyle = root.safeAccent.toString();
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
                            spacing: 5

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDateTime(root.currentTime, "h:mm AP")
                                font.family: root.fontFamily
                                font.pixelSize: 36
                                font.bold: true
                                color: root.safeText
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDateTime(root.currentTime, "ddd, d MMM")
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
                        border.width: 1.5
                        border.color: root.isError ? root.safeAccent : root.safeLine

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.IBeamCursor
                            onClicked: lockSurface.focusInput()
                        }

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 18
                            spacing: 12

                            Canvas {
                                id: lockCookieCanvas
                                anchors.verticalCenter: parent.verticalCenter
                                width: 30
                                height: 30
                                antialiasing: true

                                Component.onCompleted: requestPaint()

                                RotationAnimation on rotation {
                                    running: sessionLock.locked
                                    loops: Animation.Infinite
                                    from: 0
                                    to: 360
                                    duration: root.authInProgress ? 1600 : 9000
                                    direction: RotationAnimation.Clockwise
                                }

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

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(
                                    0,
                                    parent.width
                                    - lockCookieCanvas.width
                                    - (counterLabel.visible ? counterLabel.width + 12 : 0)
                                    - 12
                                )
                                height: 38
                                radius: 19
                                color: root.safeTile
                                clip: true

                                Text {
                                    visible: root.secretShapes.length === 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    text: "Contraseña"
                                    font.family: root.fontFamily
                                    font.pixelSize: 15
                                    color: root.safeSubText
                                }

                                Row {
                                    visible: root.secretShapes.length > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    spacing: 8

                                    Repeater {
                                        model: root.secretShapes

                                        delegate: Canvas {
                                            id: glyphDelegate
                                            required property var modelData
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 22
                                            height: 22
                                            scale: 0.65
                                            opacity: 0.4
                                            rotation: modelData ? modelData.angle : 0
                                            antialiasing: true

                                            Behavior on scale {
                                                NumberAnimation {
                                                    duration: 190
                                                    easing.type: Easing.OutBack
                                                    easing.overshoot: 1.25
                                                }
                                            }

                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: 120
                                                    easing.type: Easing.OutCubic
                                                }
                                            }

                                            NumberAnimation on rotation {
                                                running: sessionLock.locked && glyphDelegate.modelData !== undefined
                                                loops: Animation.Infinite
                                                from: glyphDelegate.modelData ? glyphDelegate.modelData.angle : 0
                                                to: (glyphDelegate.modelData ? glyphDelegate.modelData.angle : 0)
                                                    + (glyphDelegate.modelData ? glyphDelegate.modelData.spinStep : 360)
                                                duration: glyphDelegate.modelData ? glyphDelegate.modelData.spinDuration : 8000
                                                easing.type: Easing.Linear
                                            }

                                            Component.onCompleted: {
                                                requestPaint();
                                                Qt.callLater(() => {
                                                    glyphDelegate.scale = 1.0;
                                                    glyphDelegate.opacity = 1.0;
                                                });
                                            }

                                            onPaint: {
                                                if (width <= 0 || height <= 0 || !modelData) return;
                                                const ctx = getContext("2d");
                                                ctx.clearRect(0, 0, width, height);
                                                root.drawSecretGlyph(ctx, width, height, modelData.kind);
                                                ctx.fillStyle = root.safeAccent.toString();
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
                }

                // --- Abajo al centro: Reproductor multimedia MPRIS ---
                Rectangle {
                    id: lockMediaCard
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 24
                    width: Math.min(420, Math.max(280, stage.width * 0.34))
                    height: 118
                    radius: 24
                    color: root.safeTile
                    border.width: 1
                    border.color: root.safeLine

                    property real wavePhase: 0
                    property real thumbSpinAngle: 0

                    Timer {
                        interval: 55
                        running: sessionLock.locked && root.isPlaying
                        repeat: true
                        onTriggered: {
                            lockMediaCard.wavePhase += 0.18;
                            lockMediaCard.thumbSpinAngle = (lockMediaCard.thumbSpinAngle + 4.5) % 360;
                            mediaLockWaveCanvas.requestPaint();
                        }
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6

                        Row {
                            width: parent.width
                            spacing: 10

                            // Portada en galleta de 12 puntas giratoria con Image + máscara Canvas
                            Item {
                                id: lockArtCookieWrapper
                                width: 46
                                height: 46
                                anchors.verticalCenter: parent.verticalCenter

                                RotationAnimation on rotation {
                                    running: sessionLock.locked && root.isPlaying
                                    loops: Animation.Infinite
                                    from: 0
                                    to: 360
                                    duration: 9000
                                    direction: RotationAnimation.Clockwise
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    color: root.safeSurface
                                }

                                Image {
                                    id: lockAlbumArtImg
                                    anchors.fill: parent
                                    source: root.mediaArtUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    smooth: true
                                    visible: status === Image.Ready
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "♪"
                                    color: root.safeAccent
                                    font.pixelSize: 16
                                    font.bold: true
                                    visible: lockAlbumArtImg.status !== Image.Ready
                                }

                                Canvas {
                                    id: lockCookieMaskCanvas
                                    anchors.fill: parent
                                    antialiasing: true
                                    Component.onCompleted: requestPaint()

                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.reset();
                                        if (width <= 0 || height <= 0) return;

                                        const cx = width / 2;
                                        const cy = height / 2;
                                        const rOuter = Math.min(width, height) * 0.47;
                                        const rInner = rOuter * 0.80;

                                        ctx.fillStyle = root.safeTile.toString();
                                        ctx.fillRect(0, 0, width, height);

                                        ctx.save();
                                        ctx.globalCompositeOperation = "destination-out";
                                        ctx.beginPath();
                                        root.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52);
                                        ctx.fillStyle = "#000000";
                                        ctx.fill();
                                        ctx.restore();

                                        ctx.globalCompositeOperation = "source-over";
                                        ctx.beginPath();
                                        root.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52);
                                        ctx.strokeStyle = root.safeAccent.toString();
                                        ctx.lineWidth = 1.4;
                                        ctx.stroke();
                                    }
                                }
                            }

                            Column {
                                width: Math.max(40, parent.width - lockArtCookieWrapper.width - lockPlayCookieWrapper.width - 20)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: root.mediaTitle
                                    font.family: root.fontFamily
                                    color: root.safeText
                                    font.pixelSize: 13
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: root.mediaArtist
                                    font.family: root.fontFamily
                                    color: root.safeSubText
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            // Botón Play/Pausa en galleta de 12 puntas
                            Item {
                                id: lockPlayCookieWrapper
                                width: 42
                                height: 42
                                anchors.verticalCenter: parent.verticalCenter
                                scale: playLockArea.pressed ? 0.92 : (playLockArea.containsMouse ? 1.05 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                Canvas {
                                    id: lockPlayCookieCanvas
                                    anchors.fill: parent
                                    antialiasing: true

                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.reset();
                                        if (width <= 0 || height <= 0) return;

                                        const cx = width / 2;
                                        const cy = height / 2;
                                        const rOuter = Math.min(width, height) * 0.47;
                                        const rInner = rOuter * 0.78;

                                        ctx.beginPath();
                                        root.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52);
                                        ctx.fillStyle = root.safeAccent.toString();
                                        ctx.fill();

                                        ctx.fillStyle = root.safeAccentText.toString();
                                        if (root.isPlaying) {
                                            ctx.fillRect(cx - 4.8, cy - 5, 3.2, 10);
                                            ctx.fillRect(cx + 1.6, cy - 5, 3.2, 10);
                                        } else {
                                            ctx.beginPath();
                                            ctx.moveTo(cx - 3.5, cy - 5.5);
                                            ctx.lineTo(cx + 5.5, cy);
                                            ctx.lineTo(cx - 3.5, cy + 5.5);
                                            ctx.closePath();
                                            ctx.fill();
                                        }
                                    }
                                }

                                MouseArea {
                                    id: playLockArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.mediaAction("play-pause");
                                        Qt.callLater(lockSurface.focusInput);
                                    }
                                }
                            }
                        }

                        Item {
                            id: lockSeekContainer
                            width: parent.width
                            height: 24

                            readonly property real startX: 8
                            readonly property real endX: width - 8

                            Canvas {
                                id: mediaLockWaveCanvas
                                anchors.fill: parent
                                antialiasing: true

                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    if (width <= 0 || height <= 0) return;

                                    const cy = height / 2;
                                    const startX = lockSeekContainer.startX;
                                    const endX = lockSeekContainer.endX;
                                    const len = Math.max(10, endX - startX);
                                    const frac = root.mediaProgress;
                                    const curX = startX + len * frac;
                                    const amp = root.isPlaying ? 3.2 : 1.2;
                                    const step = 3;

                                    ctx.beginPath();
                                    ctx.moveTo(curX, cy);
                                    ctx.lineTo(endX, cy);
                                    ctx.lineWidth = 3.5;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = root.safeLine.toString();
                                    ctx.stroke();

                                    if (frac > 0) {
                                        ctx.beginPath();
                                        for (let x = startX; x <= curX; x += step) {
                                            const y = cy + Math.sin((x - startX) * 0.24 - lockMediaCard.wavePhase) * amp;
                                            if (x === startX) ctx.moveTo(x, y);
                                            else ctx.lineTo(x, y);
                                        }
                                        ctx.lineWidth = 4;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = root.safeAccent.toString();
                                        ctx.stroke();
                                    }

                                    const activeThumb = lockSeekArea.containsMouse || lockSeekArea.pressed;
                                    const rOuter = activeThumb ? 8.2 : 6.6;
                                    const rInner = rOuter * 0.72;

                                    ctx.save();
                                    ctx.translate(curX, cy);
                                    ctx.rotate(lockMediaCard.thumbSpinAngle * Math.PI / 180);
                                    ctx.beginPath();
                                    root.appendCookieSubpath(ctx, 0, 0, 8, rOuter, rInner, 0.52);
                                    ctx.fillStyle = root.safeText.toString();
                                    ctx.fill();
                                    ctx.restore();
                                }
                            }

                            MouseArea {
                                id: lockSeekArea
                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                cursorShape: root.mediaLenSec > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

                                function fracFromX(mouseX) {
                                    return (mouseX - lockSeekContainer.startX) / Math.max(1, lockSeekContainer.endX - lockSeekContainer.startX);
                                }

                                onPressed: function(mouse) {
                                    if (root.mediaLenSec <= 0) return;
                                    root.isSeeking = true;
                                    root.seekMediaToFraction(fracFromX(mouse.x), false);
                                }

                                onPositionChanged: function(mouse) {
                                    if (pressed && root.mediaLenSec > 0) {
                                        root.seekMediaToFraction(fracFromX(mouse.x), false);
                                    }
                                }

                                onReleased: function(mouse) {
                                    if (root.mediaLenSec > 0) {
                                        root.seekMediaToFraction(fracFromX(mouse.x), true);
                                    }
                                    root.isSeeking = false;
                                    Qt.callLater(lockSurface.focusInput);
                                }

                                onCanceled: {
                                    root.isSeeking = false;
                                }

                                onWheel: function(wheel) {
                                    if (root.mediaLenSec <= 0) return;
                                    const stepSec = wheel.angleDelta.y > 0 ? 5 : -5;
                                    const nextSec = Math.max(0, Math.min(root.mediaLenSec, root.mediaPosSec + stepSec));
                                    root.mediaPosSec = nextSec;
                                    mediaLockWaveCanvas.requestPaint();
                                    actionProc.command = [
                                        "sh", "-c",
                                        "playerctl position " + nextSec.toFixed(2) + " >/dev/null 2>&1"
                                    ];
                                    actionProc.running = true;
                                    mprisRefreshTimer.restart();
                                }
                            }
                        }

                        // Controles -5s / +5s con Canvas encima del hover
                        Item {
                            width: parent.width
                            height: 22

                            Row {
                                anchors.centerIn: parent
                                spacing: 16

                                Rectangle {
                                    width: 46
                                    height: 22
                                    radius: 11
                                    color: lockRew5Area.containsMouse ? root.safeSurface : "transparent"

                                    MouseArea {
                                        id: lockRew5Area
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onContainsMouseChanged: seekLockStepCanvas.requestPaint()
                                        onClicked: {
                                            root.seekRelativeSeconds(-5);
                                            Qt.callLater(lockSurface.focusInput);
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 46
                                    height: 22
                                    radius: 11
                                    color: lockFwd5Area.containsMouse ? root.safeSurface : "transparent"

                                    MouseArea {
                                        id: lockFwd5Area
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onContainsMouseChanged: seekLockStepCanvas.requestPaint()
                                        onClicked: {
                                            root.seekRelativeSeconds(5);
                                            Qt.callLater(lockSurface.focusInput);
                                        }
                                    }
                                }
                            }

                            Canvas {
                                id: seekLockStepCanvas
                                anchors.fill: parent
                                z: 2
                                antialiasing: true

                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    if (width <= 0 || height <= 0) return;

                                    const cy = height / 2;
                                    const cx = width / 2;
                                    const leftX = cx - 34;
                                    const rightX = cx + 34;

                                    ctx.font = "bold 12px sans-serif";
                                    ctx.textBaseline = "middle";

                                    ctx.fillStyle = lockRew5Area.containsMouse ? root.safeAccent.toString() : root.safeText.toString();
                                    ctx.textAlign = "right";
                                    ctx.fillText("5s", leftX - 4, cy);
                                    ctx.beginPath();
                                    ctx.moveTo(leftX + 7, cy - 4);
                                    ctx.lineTo(leftX + 1, cy);
                                    ctx.lineTo(leftX + 7, cy + 4);
                                    ctx.closePath();
                                    ctx.fill();

                                    ctx.fillStyle = lockFwd5Area.containsMouse ? root.safeAccent.toString() : root.safeText.toString();
                                    ctx.beginPath();
                                    ctx.moveTo(rightX - 7, cy - 4);
                                    ctx.lineTo(rightX - 1, cy);
                                    ctx.lineTo(rightX - 7, cy + 4);
                                    ctx.closePath();
                                    ctx.fill();

                                    ctx.textAlign = "left";
                                    ctx.fillText("5s", rightX + 4, cy);
                                }
                            }
                        }
                    }
                }

                // --- Abajo a la derecha: Bluetooth largo arriba, y abajo Do Not Disturb, Night Light y Apagado ---
                Column {
                    id: bottomRightControls
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 24
                    anchors.bottomMargin: 24
                    spacing: 10

                    Rectangle {
                        visible: root.powerConfirmOpen
                        anchors.right: parent.right
                        width: 240
                        height: 40
                        radius: 16
                        color: root.safeTile
                        border.width: 1
                        border.color: root.safeAccent

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 96
                                text: "¿Apagar PC?"
                                font.family: root.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: root.safeText
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: 40
                                height: 26
                                radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: confirmPowerYesArea.containsMouse ? root.safeAccent : root.safeSurface
                                border.width: 1
                                border.color: root.safeAccent

                                Text {
                                    anchors.centerIn: parent
                                    text: "Sí"
                                    font.family: root.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: confirmPowerYesArea.containsMouse ? root.safeAccentText : root.safeAccent
                                }

                                MouseArea {
                                    id: confirmPowerYesArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.triggerPowerOff()
                                }
                            }

                            Rectangle {
                                width: 40
                                height: 26
                                radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: confirmPowerNoArea.containsMouse ? root.safeLine : root.safeSurface

                                Text {
                                    anchors.centerIn: parent
                                    text: "No"
                                    font.family: root.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: root.safeText
                                }

                                MouseArea {
                                    id: confirmPowerNoArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.powerConfirmOpen = false;
                                        Qt.callLater(lockSurface.focusInput);
                                    }
                                }
                            }
                        }
                    }

                    // Fila superior: Bluetooth largo alineado a la derecha
                    Rectangle {
                        id: btWideButton
                        anchors.right: parent.right
                        width: Math.min(200, Math.max(200, btLabelText.implicitWidth + 56))
                        height: 50
                        radius: 20
                        color: root.btPowered
                            ? root.safeAccent
                            : (btLockArea.containsMouse ? root.safeLine : root.safeTile)
                        border.width: 1
                        border.color: root.btPowered ? root.safeAccent : root.safeLine
                        scale: btLockArea.pressed ? 0.97 : 1.0
                        Behavior on color { ColorAnimation { duration: 180 } }
                        Behavior on scale { NumberAnimation { duration: 90 } }

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 10

                            Canvas {
                                id: btLockCanvas
                                width: 16
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                antialiasing: true
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    ctx.strokeStyle = root.btPowered ? root.safeAccentText : root.safeText;
                                    ctx.lineWidth = 2;
                                    ctx.lineCap = "round";
                                    ctx.lineJoin = "round";
                                    ctx.beginPath();
                                    ctx.moveTo(8, 2);
                                    ctx.lineTo(8, 18);
                                    ctx.moveTo(8, 2);
                                    ctx.lineTo(13, 6.8);
                                    ctx.lineTo(3, 13.2);
                                    ctx.moveTo(8, 18);
                                    ctx.lineTo(13, 13.2);
                                    ctx.lineTo(3, 6.8);
                                    ctx.stroke();
                                }
                            }

                            Text {
                                id: btLabelText
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(40, parent.width - 42)
                                text: root.btLockLabel
                                font.family: root.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                                color: root.btPowered ? root.safeAccentText : root.safeText
                            }
                        }

                        MouseArea {
                            id: btLockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.toggleBluetooth();
                                Qt.callLater(lockSurface.focusInput);
                            }
                        }
                    }

                    // Fila inferior: Do Not Disturb, Night Light y Apagado
                    Row {
                        id: quickButtonsRow
                        anchors.right: parent.right
                        spacing: 10

                        // 1. Do Not Disturb
                        Rectangle {
                            width: 54
                            height: 54
                            radius: 20
                            color: root.dndActive
                                ? root.safeAccent
                                : (dndLockArea.containsMouse ? root.safeLine : root.safeTile)
                            border.width: 1
                            border.color: root.dndActive ? root.safeAccent : root.safeLine
                            scale: dndLockArea.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: 180 } }
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            Rectangle {
                                width: 16
                                height: 3.5
                                radius: 1.8
                                anchors.centerIn: parent
                                color: root.dndActive ? root.safeAccentText : root.safeText
                            }

                            MouseArea {
                                id: dndLockArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.toggleDnd();
                                    Qt.callLater(lockSurface.focusInput);
                                }
                            }
                        }

                        // 2. Night Light
                        Rectangle {
                            width: 54
                            height: 54
                            radius: 20
                            color: root.nightLightActive
                                ? root.safeAccent
                                : (nlLockArea.containsMouse ? root.safeLine : root.safeTile)
                            border.width: 1
                            border.color: root.nightLightActive ? root.safeAccent : root.safeLine
                            scale: nlLockArea.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: 180 } }
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            Canvas {
                                id: nlLockCanvas
                                width: 20
                                height: 20
                                anchors.centerIn: parent
                                antialiasing: true
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    const cx = width / 2;
                                    const cy = height / 2;
                                    ctx.fillStyle = root.nightLightActive ? root.safeAccentText.toString() : root.safeText.toString();
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, 7.2, Math.PI * 0.25, Math.PI * 1.45, false);
                                    ctx.arc(cx + 3.4, cy - 2.2, 5.8, Math.PI * 1.35, Math.PI * 0.35, true);
                                    ctx.closePath();
                                    ctx.fill();
                                }
                            }

                            MouseArea {
                                id: nlLockArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.toggleNightLight();
                                    Qt.callLater(lockSurface.focusInput);
                                }
                            }
                        }

                        // 3. Apagado
                        Rectangle {
                            width: 54
                            height: 54
                            radius: 20
                            color: root.powerConfirmOpen
                                ? root.safeAccent
                                : (powerLockArea.containsMouse ? root.safeLine : root.safeTile)
                            border.width: 1
                            border.color: root.powerConfirmOpen ? root.safeAccent : root.safeLine
                            scale: powerLockArea.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: 180 } }
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            Canvas {
                                id: powerLockCanvas
                                width: 20
                                height: 20
                                anchors.centerIn: parent
                                antialiasing: true
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    ctx.strokeStyle = root.powerConfirmOpen ? root.safeAccentText : root.safeAccent;
                                    ctx.lineWidth = 2.2;
                                    ctx.lineCap = "round";
                                    ctx.beginPath();
                                    ctx.arc(10, 11, 6, Math.PI * 1.25, Math.PI * 1.75, true);
                                    ctx.stroke();
                                    ctx.beginPath();
                                    ctx.moveTo(10, 2.5);
                                    ctx.lineTo(10, 9.5);
                                    ctx.stroke();
                                }
                            }

                            MouseArea {
                                id: powerLockArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.powerConfirmOpen = !root.powerConfirmOpen;
                                    Qt.callLater(lockSurface.focusInput);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
