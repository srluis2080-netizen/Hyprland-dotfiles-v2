import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: dashWidget

    // Paleta oscura Material You (compatible con Matugen)
    property color surfaceColor: "#141414"
    property color tileColor: "#1D1D1D"
    property color lineColor: "#2A2A2A"
    property color textColor: "#F2F2F2"
    property color subTextColor: "#8E8E8E"
    property color accentColor: "#D71921"
    property color accentTextColor: "#F2F2F2"
    property string paletteFontFamily: "Ndot 57"

    // Nombre de usuario en sesión (se actualiza automáticamente al iniciar)
    property string sessionUser: "usuario"

    // Estado del sistema, volumen, bluetooth, DND, recorder, night light, energía y MPRIS
    property int cpuPercent: 6
    property int cpuTempC: 0
    property int ramPercent: 21
    property real ramUsedGb: 0.0
    property int diskPercent: 35
    property real diskUsedGb: 0.0

    property real visualCpuPercent: cpuPercent
    property real visualRamPercent: ramPercent
    property real visualDiskPercent: diskPercent

    property int volumePercent: 50
    property real visualVolumePercent: volumePercent
    property bool muted: false

    property bool btPowered: false
    property string btDeviceName: "Sin dispositivo"
    property int btBattery: -1 // -1 si no reporta batería
    property bool btMenuOpen: false
    property var btPairedDevices: [] // [{ mac, name, connected, battery }]

    property bool palettePopupOpen: false
    property bool powerPopupOpen: false
    property string pendingPowerAction: "" // "", "lock", "suspend", "reboot", "poweroff"

    property bool dndActive: false
    property bool recordingActive: false
    property bool nightLightActive: false
    property string powerProfile: "balanced" // "power-saver", "balanced", "performance"

    property string mediaStatus: "Stopped" // Playing, Paused, Stopped
    property string mediaTitle: "Sin reproducción"
    property string mediaArtist: "MPRIS"
    property string mediaArtUrl: ""
    property real mediaPosSec: 0
    property real mediaLenSec: 0
    property bool isSeeking: false

    // Variables internas para cálculo delta de CPU
    property real prevIdle: 0
    property real prevTotal: 0

    readonly property int btMenuExpandedHeight: {
        if (!dashWidget.btMenuOpen) return 0
        const count = Math.max(1, dashWidget.btPairedDevices.length)
        return Math.min(186, 14 + count * 38)
    }

    implicitWidth: 276
    implicitHeight: 793 + btMenuExpandedHeight

    readonly property bool isPlaying: mediaStatus === "Playing"
    readonly property real mediaProgress: (mediaLenSec > 0)
        ? Math.max(0, Math.min(1, mediaPosSec / mediaLenSec))
        : 0

    readonly property string powerProfileLabel: {
        if (dashWidget.powerProfile === "power-saver") return "Eco"
        if (dashWidget.powerProfile === "performance") return "Perf"
        return "Bal"
    }

    readonly property string pendingPowerPrompt: {
        if (dashWidget.pendingPowerAction === "lock") return "¿Bloquear sesión?"
        if (dashWidget.pendingPowerAction === "suspend") return "¿Suspender PC?"
        if (dashWidget.pendingPowerAction === "reboot") return "¿Reiniciar PC?"
        if (dashWidget.pendingPowerAction === "poweroff") return "¿Apagar PC?"
        return ""
    }

    function appendCookieSubpath(ctx, cx, cy, lobes, rOuter, rInner, ctrlRatio) {
        const n = Math.max(3, lobes)
        const rCtrl = (rOuter + rInner) * ctrlRatio
        const step = (Math.PI * 2) / n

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

    onPowerPopupOpenChanged: {
        if (!dashWidget.powerPopupOpen) {
            dashWidget.pendingPowerAction = ""
        } else {
            dashWidget.palettePopupOpen = false
        }
    }

    onPalettePopupOpenChanged: {
        if (dashWidget.palettePopupOpen) {
            dashWidget.powerPopupOpen = false
        }
        paletteTriIcon.requestPaint()
    }

    onVisualCpuPercentChanged: ringsCanvas.requestPaint()
    onVisualRamPercentChanged: ringsCanvas.requestPaint()
    onVisualDiskPercentChanged: ringsCanvas.requestPaint()
    onCpuTempCChanged: ringsCanvas.requestPaint()
    onRamUsedGbChanged: ringsCanvas.requestPaint()
    onDiskUsedGbChanged: ringsCanvas.requestPaint()

    onAccentColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        mediaWaveCanvas.requestPaint()
        btIconCanvas.requestPaint()
        btChevronCanvas.requestPaint()
        nlIconCanvas.requestPaint()
        ppIconCanvas.requestPaint()
        albumArtCanvas.requestPaint()
        playCookieCanvas.requestPaint()
        seekStepCanvas.requestPaint()
        powerIconCanvas.requestPaint()
        userIconCanvas.requestPaint()
        camIconCanvas.requestPaint()
        paletteTriIcon.requestPaint()
    }
    onAccentTextColorChanged: {
        btIconCanvas.requestPaint()
        btChevronCanvas.requestPaint()
        nlIconCanvas.requestPaint()
        ppIconCanvas.requestPaint()
        playCookieCanvas.requestPaint()
        camIconCanvas.requestPaint()
        paletteTriIcon.requestPaint()
    }
    onLineColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        mediaWaveCanvas.requestPaint()
        albumArtCanvas.requestPaint()
        paletteTriIcon.requestPaint()
    }
    onTextColorChanged: {
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        mediaWaveCanvas.requestPaint()
        btIconCanvas.requestPaint()
        btChevronCanvas.requestPaint()
        nlIconCanvas.requestPaint()
        ppIconCanvas.requestPaint()
        seekStepCanvas.requestPaint()
        powerIconCanvas.requestPaint()
        userIconCanvas.requestPaint()
        camIconCanvas.requestPaint()
        paletteTriIcon.requestPaint()
    }
    onSubTextColorChanged: {
        paletteTriIcon.requestPaint()
        albumArtCanvas.requestPaint()
    }
    onVisualVolumePercentChanged: volumeCanvas.requestPaint()
    onMutedChanged: volumeCanvas.requestPaint()
    onBtPoweredChanged: {
        btIconCanvas.requestPaint()
        btChevronCanvas.requestPaint()
    }
    onBtMenuOpenChanged: btChevronCanvas.requestPaint()
    onNightLightActiveChanged: nlIconCanvas.requestPaint()
    onPowerProfileChanged: ppIconCanvas.requestPaint()
    onRecordingActiveChanged: camIconCanvas.requestPaint()
    onMediaProgressChanged: mediaWaveCanvas.requestPaint()
    onMediaStatusChanged: {
        mediaWaveCanvas.requestPaint()
        playCookieCanvas.requestPaint()
    }
    onMediaArtUrlChanged: {
        albumArtCanvas.artReady = false
        if (dashWidget.mediaArtUrl !== "") {
            albumArtCanvas.loadImage(dashWidget.mediaArtUrl)
        }
        albumArtCanvas.requestPaint()
    }

    Behavior on visualCpuPercent {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    Behavior on visualRamPercent {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    Behavior on visualDiskPercent {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    Behavior on visualVolumePercent {
        NumberAnimation {
            duration: 120
            easing.type: Easing.OutCubic
        }
    }

    // --- Reloj y fecha ---
    SystemClock {
        id: dashClock
        precision: SystemClock.Seconds
    }

    readonly property string formattedClock: {
        const d = dashClock.date
        const rawHours = d.getHours()
        const ampm = rawHours >= 12 ? "PM" : "AM"
        const h12 = rawHours % 12 || 12
        const hh = String(h12).padStart(2, "0")
        const mm = String(d.getMinutes()).padStart(2, "0")
        return hh + ":" + mm + " " + ampm
    }

    readonly property string formattedDate: {
        const days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        const d = dashClock.date
        return days[d.getDay()] + ", " + d.getDate() + " of " + months[d.getMonth()]
    }

    readonly property string btSubtitle: {
        if (!btPowered) return "Apagado"
        if (btDeviceName === "Sin dispositivo" || btDeviceName === "") return "Conectado"
        return btBattery >= 0 ? (btDeviceName + " · " + btBattery + "%") : btDeviceName
    }

    // --- Lectura del usuario en sesión ---
    Process {
        id: userProc
        command: ["sh", "-c", "printf '%s' \"${USER:-$(id -un 2>/dev/null || echo usuario)}\""]
        stdout: SplitParser {
            onRead: function(line) {
                const u = line.trim()
                if (u !== "") dashWidget.sessionUser = u
            }
        }
    }

    // --- Lectura de CPU (+ temp), RAM (+ GB), Disco (+ GB), Volumen, Bluetooth, SwayNC, Recorder, Night Light y Energía ---
    Process {
        id: statsProc
        command: [
            "sh", "-c",
            "awk '/^cpu / {print $2+$3+$4+$5+$6+$7+$8, $5+$6}' /proc/stat; " +
            "awk '/MemTotal:/ {t=$2} /MemAvailable:/ {a=$2} END {if(t>0) {u=(t-a)/1048576; p=((t-a)/t)*100; printf \"%.1f %.0f\\n\", u, p}}' /proc/meminfo; " +
            "df -PB1 / | awk 'NR==2 {used=$3/1073741824; gsub(/%/,\"\",$5); printf \"%.1f %s\\n\", used, $5}'; " +
            "temp_c=''; " +
            "for z in /sys/class/thermal/thermal_zone2/temp; do " +
            "  [ -r \"$z\" ] || continue; " +
            "  raw=$(cat \"$z\" 2>/dev/null); " +
            "  if [ -n \"$raw\" ] && [ \"$raw\" -gt 0 ] 2>/dev/null; then " +
            "    if [ \"$raw\" -gt 1000 ]; then temp_c=$((raw / 1000)); else temp_c=$raw; fi; " +
            "    break; " +
            "  fi; " +
            "done; " +
            "if [ -z \"$temp_c\" ] && command -v sensors >/dev/null 2>&1; then " +
            "  temp_c=$(sensors 2>/dev/null | awk '/(Package id 0|Tctl|Tdie|CPU)/{gsub(/[+°C]/,\"\",$0); for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\\.[0-9]+)?$/){printf \"%.0f\\n\", $i; exit}}'); " +
            "fi; " +
            "echo \"CPU_TEMP:${temp_c:-0}\"; " +
            "if command -v wpctl >/dev/null 2>&1; then " +
            "  wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null; " +
            "elif command -v pactl >/dev/null 2>&1; then " +
            "  pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null; pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null; " +
            "fi; " +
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
            "if pgrep -x wf-recorder >/dev/null 2>&1; then echo \"REC:1\"; else echo \"REC:0\"; fi; " +
            "if pgrep -x hyprsunset >/dev/null 2>&1; then echo \"NL:1\"; else echo \"NL:0\"; fi; " +
            "if command -v powerprofilesctl >/dev/null 2>&1; then " +
            "  pp=$(powerprofilesctl get 2>/dev/null || echo 'balanced'); " +
            "  echo \"PP:${pp}\"; " +
            "elif [ -r /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor ]; then " +
            "  gov=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null); " +
            "  case \"$gov\" in " +
            "    powersave) echo \"PP:power-saver\" ;; " +
            "    performance) echo \"PP:performance\" ;; " +
            "    *) echo \"PP:balanced\" ;; " +
            "  esac; " +
            "fi"
        ]
        onExited: function() {
            statsStdout.lineIdx = 0
        }
        stdout: SplitParser {
            id: statsStdout
            property int lineIdx: 0
            onRead: function(line) {
                const txt = line.trim()
                if (txt === "") return

                if (txt.indexOf("CPU_TEMP:") === 0) {
                    const tc = parseInt(txt.replace("CPU_TEMP:", "").trim(), 10)
                    if (!isNaN(tc) && tc > 0 && tc < 130) dashWidget.cpuTempC = tc
                    return
                }

                if (txt.indexOf("BT_PWR:") === 0) {
                    const parts = txt.split("|")
                    const pwrVal = (parts[0] || "").replace("BT_PWR:", "")
                    const nameVal = (parts[1] || "").replace("BT_NAME:", "").trim()
                    const batVal = (parts[2] || "").replace("BT_BAT:", "").trim()

                    dashWidget.btPowered = (pwrVal === "yes")
                    dashWidget.btDeviceName = (nameVal !== "") ? nameVal : "Sin dispositivo"
                    const parsedBat = parseInt(batVal, 10)
                    dashWidget.btBattery = (!isNaN(parsedBat) && parsedBat >= 0 && parsedBat <= 100) ? parsedBat : -1
                    return
                }

                if (txt.indexOf("DND:") === 0) {
                    const dndVal = txt.replace("DND:", "").trim().toLowerCase()
                    dashWidget.dndActive = (dndVal === "true" || dndVal === "1" || dndVal === "on")
                    return
                }

                if (txt.indexOf("REC:") === 0) {
                    if (!recordProc.running) {
                        dashWidget.recordingActive = (txt.replace("REC:", "").trim() === "1")
                    }
                    return
                }

                if (txt.indexOf("NL:") === 0) {
                    dashWidget.nightLightActive = (txt.replace("NL:", "").trim() === "1")
                    return
                }

                if (txt.indexOf("PP:") === 0) {
                    const ppVal = txt.replace("PP:", "").trim()
                    if (ppVal === "power-saver" || ppVal === "balanced" || ppVal === "performance") {
                        dashWidget.powerProfile = ppVal
                    }
                    return
                }

                if (lineIdx === 0) {
                    const parts = txt.split(/\s+/)
                    if (parts.length >= 2) {
                        const total = parseFloat(parts[0])
                        const idle = parseFloat(parts[1])
                        if (dashWidget.prevTotal > 0 && total > dashWidget.prevTotal) {
                            const dTotal = total - dashWidget.prevTotal
                            const dIdle = idle - dashWidget.prevIdle
                            dashWidget.cpuPercent = Math.max(0, Math.min(100, Math.round(((dTotal - dIdle) / dTotal) * 100)))
                        }
                        dashWidget.prevTotal = total
                        dashWidget.prevIdle = idle
                    }
                } else if (lineIdx === 1) {
                    const parts = txt.split(/\s+/)
                    const gb = parseFloat(parts[0])
                    const r = parseInt(parts[1], 10)
                    if (!isNaN(gb) && gb >= 0) dashWidget.ramUsedGb = gb
                    if (!isNaN(r)) dashWidget.ramPercent = Math.max(0, Math.min(100, r))
                } else if (lineIdx === 2) {
                    const parts = txt.split(/\s+/)
                    const gb = parseFloat(parts[0])
                    const dk = parseInt(parts[1], 10)
                    if (!isNaN(gb) && gb >= 0) dashWidget.diskUsedGb = gb
                    if (!isNaN(dk)) dashWidget.diskPercent = Math.max(0, Math.min(100, dk))
                } else {
                    if (txt.indexOf("Volume:") === 0) {
                        if (!volSetProc.running && !volArea.pressed) {
                            const m = txt.match(/Volume:\s*([0-9.]+)/)
                            if (m) dashWidget.volumePercent = Math.max(0, Math.min(100, Math.round(parseFloat(m[1]) * 100)))
                            dashWidget.muted = txt.indexOf("[MUTED]") !== -1
                        }
                    } else if (txt.indexOf("%") !== -1) {
                        if (!volSetProc.running && !volArea.pressed) {
                            const pm = txt.match(/([0-9]+)%/)
                            if (pm) dashWidget.volumePercent = Math.max(0, Math.min(100, parseInt(pm[1], 10)))
                        }
                    } else if (txt.indexOf("Mute:") === 0) {
                        if (!volSetProc.running && !volArea.pressed) {
                            dashWidget.muted = txt.indexOf("yes") !== -1
                        }
                    }
                }
                lineIdx += 1
            }
        }
    }

    // --- Lectura de dispositivos Bluetooth vinculados ---
    Process {
        id: btDevicesProc
        command: [
            "sh", "-c",
            "if command -v bluetoothctl >/dev/null 2>&1; then " +
            "  conn_macs=$(bluetoothctl devices Connected 2>/dev/null | awk '{print $2}'); " +
            "  bluetoothctl devices Paired 2>/dev/null | while read -r _ mac rest; do " +
            "    [ -z \"$mac\" ] && continue; " +
            "    is_c=0; echo \"$conn_macs\" | grep -qx \"$mac\" && is_c=1; " +
            "    bat=$(bluetoothctl info \"$mac\" 2>/dev/null | awk -F'[()]' '/Battery Percentage:/ {print $2}'); " +
            "    echo \"${mac}|${is_c}|${bat}|${rest}\"; " +
            "  done; " +
            "fi"
        ]
        stdout: SplitParser {
            property var tempList: []
            onRead: function(line) {
                const txt = line.trim()
                if (txt === "") return
                const parts = txt.split("|")
                if (parts.length >= 4) {
                    const mac = parts[0].trim()
                    const conn = parts[1].trim() === "1"
                    const parsedBat = parseInt((parts[2] || "").trim(), 10)
                    const bat = (!isNaN(parsedBat) && parsedBat >= 0 && parsedBat <= 100) ? parsedBat : -1
                    const name = parts.slice(3).join("|").trim() || mac
                    tempList.push({ mac: mac, connected: conn, battery: bat, name: name })
                }
            }
        }
        onExited: function() {
            dashWidget.btPairedDevices = stdout.tempList.slice()
            stdout.tempList = []
        }
    }

    // --- Lectura MPRIS vía playerctl ---
    Process {
        id: mprisProc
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
                const txt = line.trim()
                if (txt.indexOf("ART:") === 0) {
                    let rawArt = txt.replace("ART:", "").trim()
                    if (rawArt.indexOf("/") === 0) {
                        rawArt = "file://" + rawArt
                    }
                    dashWidget.mediaArtUrl = rawArt
                } else if (txt.indexOf("STATUS:") === 0) {
                    dashWidget.mediaStatus = txt.replace("STATUS:", "").trim() || "Stopped"
                } else if (txt.indexOf("TITLE:") === 0) {
                    dashWidget.mediaTitle = txt.replace("TITLE:", "").trim() || "Sin reproducción"
                } else if (txt.indexOf("ARTIST:") === 0) {
                    dashWidget.mediaArtist = txt.replace("ARTIST:", "").trim() || "MPRIS"
                } else if (txt.indexOf("POS:") === 0) {
                    if (!dashWidget.isSeeking) {
                        const p = parseFloat(txt.replace("POS:", "").trim())
                        if (!isNaN(p) && p >= 0) dashWidget.mediaPosSec = p
                    }
                } else if (txt.indexOf("LEN_US:") === 0) {
                    const lUs = parseFloat(txt.replace("LEN_US:", "").trim())
                    if (!isNaN(lUs) && lUs > 0) dashWidget.mediaLenSec = lUs / 1000000.0
                    else dashWidget.mediaLenSec = 0
                }
            }
        }
    }

    function setSystemVolume(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)))
        dashWidget.volumePercent = clamped
        dashWidget.muted = clamped === 0
        volumeCanvas.requestPaint()

        volSetProc.command = [
            "sh", "-c",
            "if command -v wpctl >/dev/null 2>&1; then " +
            "  wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " + (clamped / 100).toFixed(2) + "; " +
            "elif command -v pactl >/dev/null 2>&1; then " +
            "  pactl set-sink-mute @DEFAULT_SINK@ 0; pactl set-sink-volume @DEFAULT_SINK@ " + clamped + "%; " +
            "fi"
        ]
        volSetProc.running = true
    }

    function seekMediaToFraction(frac, commitToPlayer) {
        if (dashWidget.mediaLenSec <= 0) return
        const clampedFrac = Math.max(0, Math.min(1, frac))
        const targetSec = clampedFrac * dashWidget.mediaLenSec
        dashWidget.mediaPosSec = targetSec
        mediaWaveCanvas.requestPaint()

        if (commitToPlayer) {
            actionProc.command = [
                "sh", "-c",
                "playerctl position " + targetSec.toFixed(2) + " >/dev/null 2>&1"
            ]
            actionProc.running = true
            mprisRefreshTimer.restart()
        }
    }

    function seekRelativeSeconds(deltaSec) {
        const sign = deltaSec >= 0 ? "+" : "-"
        const absSec = Math.abs(deltaSec)

        if (dashWidget.mediaLenSec > 0) {
            dashWidget.mediaPosSec = Math.max(0, Math.min(dashWidget.mediaLenSec, dashWidget.mediaPosSec + deltaSec))
            mediaWaveCanvas.requestPaint()
        }

        actionProc.command = [
            "sh", "-c",
            "playerctl position " + absSec + sign + " >/dev/null 2>&1"
        ]
        actionProc.running = true
        mprisRefreshTimer.restart()
    }

    function mediaAction(cmd) {
        actionProc.command = ["sh", "-c", "playerctl " + cmd + " >/dev/null 2>&1"]
        actionProc.running = true
        mprisRefreshTimer.restart()
    }

    function toggleBluetooth() {
        const nextState = dashWidget.btPowered ? "off" : "on"
        actionProc.command = ["sh", "-c", "bluetoothctl power " + nextState + " >/dev/null 2>&1"]
        actionProc.running = true
        refreshTimer.restart()
        btDevicesRefreshTimer.restart()
    }

    function toggleBtMenu() {
        dashWidget.btMenuOpen = !dashWidget.btMenuOpen
        if (dashWidget.btMenuOpen) {
            btDevicesProc.running = true
        }
    }

    function connectBtDevice(mac, alreadyConnected) {
        const subcmd = alreadyConnected ? "disconnect" : "connect"
        actionProc.command = ["sh", "-c", "bluetoothctl " + subcmd + " " + mac + " >/dev/null 2>&1"]
        actionProc.running = true
        refreshTimer.restart()
        btDevicesRefreshTimer.restart()
    }

    function togglePalettePopup() {
        dashWidget.palettePopupOpen = !dashWidget.palettePopupOpen
    }

    function togglePowerPopup() {
        dashWidget.powerPopupOpen = !dashWidget.powerPopupOpen
    }

    function requestPowerAction(mode) {
        dashWidget.pendingPowerAction = mode
    }

    function cancelPowerAction() {
        dashWidget.pendingPowerAction = ""
    }

    function confirmPowerAction() {
        const mode = dashWidget.pendingPowerAction
        dashWidget.pendingPowerAction = ""
        dashWidget.powerPopupOpen = false

        let cmd = ""
        if (mode === "lock") {
            cmd = "if command -v hyprlock >/dev/null 2>&1; then hyprlock; else loginctl lock-session; fi"
        } else if (mode === "suspend") {
            cmd = "systemctl suspend"
        } else if (mode === "reboot") {
            cmd = "systemctl reboot"
        } else if (mode === "poweroff") {
            cmd = "systemctl poweroff"
        }
        if (cmd !== "") {
            actionProc.command = ["sh", "-c", cmd]
            actionProc.running = true
        }
    }

    function toggleDnd() {
        const nextVal = !dashWidget.dndActive
        dashWidget.dndActive = nextVal
        actionProc.command = [
            "sh", "-c",
            "if command -v swaync-client >/dev/null 2>&1; then " +
            "  swaync-client -d " + (nextVal ? "true" : "false") + " >/dev/null 2>&1 || swaync-client -df >/dev/null 2>&1; " +
            "fi"
        ]
        actionProc.running = true
        refreshTimer.restart()
    }

    function toggleScreenRecord() {
        if (!dashWidget.recordingActive) {
            dashWidget.recordingActive = true
            const ts = Math.floor(Date.now() / 1000)
            const outFile = "$HOME/Videos/rec_" + ts + ".mp4"
            recordProc.command = [
                "sh", "-c",
                "mkdir -p \"$HOME/Videos\"; exec wf-recorder --audio=\"bluez_output.41_42_A1_D3_17_7B.1.monitor\" -f \"" + outFile + "\""
            ]
            recordProc.running = true
        } else {
            dashWidget.recordingActive = false
            actionProc.command = [
                "sh", "-c",
                "pkill -INT -x wf-recorder >/dev/null 2>&1 || true"
            ]
            actionProc.running = true
            refreshTimer.restart()
        }
    }

    function toggleNightLight() {
        const nextVal = !dashWidget.nightLightActive
        dashWidget.nightLightActive = nextVal
        actionProc.command = [
            "sh", "-c",
            nextVal
                ? "pgrep -x hyprsunset >/dev/null 2>&1 || hyprsunset -t 3500 >/dev/null 2>&1 &"
                : "pkill -x hyprsunset >/dev/null 2>&1 || true"
        ]
        actionProc.running = true
        refreshTimer.restart()
    }

    function cyclePowerProfile() {
        const order = ["power-saver", "balanced", "performance"]
        const idx = order.indexOf(dashWidget.powerProfile)
        const nextProfile = order[(idx + 1) % order.length]
        dashWidget.powerProfile = nextProfile

        const sysfsGov = (nextProfile === "power-saver")
            ? "powersave"
            : (nextProfile === "performance" ? "performance" : "schedutil")

        actionProc.command = [
            "sh", "-c",
            "if command -v powerprofilesctl >/dev/null 2>&1; then " +
            "  powerprofilesctl set " + nextProfile + " >/dev/null 2>&1; " +
            "elif command -v cpupower >/dev/null 2>&1; then " +
            "  cpupower frequency-set -g " + sysfsGov + " >/dev/null 2>&1; " +
            "fi"
        ]
        actionProc.running = true
        refreshTimer.restart()
    }

    Process { id: volSetProc }
    Process { id: actionProc }

    Process {
        id: recordProc
        onExited: function() {
            dashWidget.recordingActive = false
        }
    }

    Timer {
        id: refreshTimer
        interval: 400
        repeat: false
        onTriggered: statsProc.running = true
    }

    Timer {
        id: btDevicesRefreshTimer
        interval: 900
        repeat: false
        onTriggered: {
            if (dashWidget.btMenuOpen) btDevicesProc.running = true
        }
    }

    Timer {
        id: mprisRefreshTimer
        interval: 250
        repeat: false
        onTriggered: mprisProc.running = true
    }

    Component.onCompleted: {
        userProc.running = true
        statsProc.running = true
        mprisProc.running = true
        if (dashWidget.mediaArtUrl !== "") {
            albumArtCanvas.loadImage(dashWidget.mediaArtUrl)
        }
        ringsCanvas.requestPaint()
        volumeCanvas.requestPaint()
        mediaWaveCanvas.requestPaint()
        btIconCanvas.requestPaint()
        btChevronCanvas.requestPaint()
        nlIconCanvas.requestPaint()
        ppIconCanvas.requestPaint()
        albumArtCanvas.requestPaint()
        playCookieCanvas.requestPaint()
        seekStepCanvas.requestPaint()
        powerIconCanvas.requestPaint()
        userIconCanvas.requestPaint()
        camIconCanvas.requestPaint()
        paletteTriIcon.requestPaint()
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: {
            statsProc.running = true
            if (dashWidget.btMenuOpen) btDevicesProc.running = true
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: mprisProc.running = true
    }

    // --- Tarjeta contenedora principal ---
    Rectangle {
        id: dashBg
        anchors.fill: parent
        radius: 28
        color: dashWidget.surfaceColor
        border.width: dashHover.hovered ? 1.5 : 1
        border.color: dashHover.hovered
            ? Qt.rgba(dashWidget.accentColor.r, dashWidget.accentColor.g, dashWidget.accentColor.b, 0.55)
            : dashWidget.lineColor

        Behavior on color { ColorAnimation { duration: 400 } }
        Behavior on border.color { ColorAnimation { duration: 220 } }

        HoverHandler {
            id: dashHover
        }

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 11

            // 1. Reloj y fecha
            Column {
                width: parent.width
                spacing: 2

                Text {
                    text: dashWidget.formattedClock
                    color: dashWidget.textColor
                    font.pixelSize: 48
                    font.bold: true
                    font.letterSpacing: 1.5
                    Behavior on color { ColorAnimation { duration: 400 } }
                }

                Text {
                    text: dashWidget.formattedDate
                    color: dashWidget.subTextColor
                    font.pixelSize: 12
                }
            }

            // 2. Tres anillos grandes: CPU (+°C), RAM (+GB), Disco (+GB)
            Rectangle {
                width: parent.width
                height: 100
                radius: 25
                color: dashWidget.tileColor
                border.width: 1
                border.color: dashWidget.lineColor

                Canvas {
                    id: ringsCanvas
                    anchors.fill: parent
                    antialiasing: true

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    function drawRingItem(ctx, cx, cy, r, pct, title, subLine) {
                        const thick = 6.5
                        const startAng = -Math.PI / 2
                        const frac = Math.max(0, Math.min(1, pct / 100))

                        ctx.beginPath()
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                        ctx.lineWidth = thick
                        ctx.strokeStyle = dashWidget.lineColor
                        ctx.stroke()

                        if (frac > 0) {
                            ctx.beginPath()
                            ctx.arc(cx, cy, r, startAng, startAng + Math.PI * 2 * frac, false)
                            ctx.lineWidth = thick
                            ctx.lineCap = "round"
                            ctx.strokeStyle = dashWidget.accentColor
                            ctx.stroke()
                        }

                        ctx.fillStyle = dashWidget.textColor
                        ctx.font = "bold 13px sans-serif"
                        ctx.textAlign = "center"
                        ctx.textBaseline = "middle"
                        ctx.fillText(title, cx, cy)

                        ctx.fillStyle = dashWidget.subTextColor
                        ctx.font = "bold 10px sans-serif"
                        ctx.fillText(subLine, cx, cy + r + 15)
                    }

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        if (width <= 0 || height <= 0) return

                        const colW = width / 3
                        const cy = height * 0.41
                        const r = 29

                        const cpuPctInt = Math.round(dashWidget.visualCpuPercent)
                        const ramPctInt = Math.round(dashWidget.visualRamPercent)
                        const dskPctInt = Math.round(dashWidget.visualDiskPercent)

                        const cpuSub = dashWidget.cpuTempC > 0
                            ? (cpuPctInt + "% · " + dashWidget.cpuTempC + "°C")
                            : (cpuPctInt + "%")
                        const ramSub = dashWidget.ramUsedGb.toFixed(1) + "G · " + ramPctInt + "%"
                        const dskSub = dashWidget.diskUsedGb.toFixed(1) + "G · " + dskPctInt + "%"

                        drawRingItem(ctx, colW * 0.5, cy, r, dashWidget.visualCpuPercent, "CPU", cpuSub)
                        drawRingItem(ctx, colW * 1.5, cy, r, dashWidget.visualRamPercent, "RAM", ramSub)
                        drawRingItem(ctx, colW * 2.5, cy, r, dashWidget.visualDiskPercent, "DSK", dskSub)
                    }
                }
            }

            // 3. Barra de volumen estilo píldora con esquinas asimétricas y divisor vertical
            Rectangle {
                id: volCard
                width: parent.width
                height: 54
                radius: 18
                color: dashWidget.tileColor
                border.width: 1
                border.color: dashWidget.lineColor

                readonly property real barStartX: 8
                readonly property real barEndX: width - 38

                function roundRectCorners(ctx, x, y, w, h, tl, tr, br, bl) {
                    const maxR = Math.min(w / 2, h / 2)
                    const rTL = Math.max(0, Math.min(tl, maxR))
                    const rTR = Math.max(0, Math.min(tr, maxR))
                    const rBR = Math.max(0, Math.min(br, maxR))
                    const rBL = Math.max(0, Math.min(bl, maxR))

                    ctx.beginPath()
                    ctx.moveTo(x + rTL, y)
                    ctx.lineTo(x + w - rTR, y)
                    if (rTR > 0) ctx.quadraticCurveTo(x + w, y, x + w, y + rTR)
                    else ctx.lineTo(x + w, y)

                    ctx.lineTo(x + w, y + h - rBR)
                    if (rBR > 0) ctx.quadraticCurveTo(x + w, y + h, x + w - rBR, y + h)
                    else ctx.lineTo(x + w, y + h)

                    ctx.lineTo(x + rBL, y + h)
                    if (rBL > 0) ctx.quadraticCurveTo(x, y + h, x, y + h - rBL)
                    else ctx.lineTo(x, y + h)

                    ctx.lineTo(x, y + rTL)
                    if (rTL > 0) ctx.quadraticCurveTo(x, y, x + rTL, y)
                    else ctx.lineTo(x, y)
                    ctx.closePath()
                }

                Canvas {
                    id: volumeCanvas
                    anchors.fill: parent
                    antialiasing: true

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        if (width <= 0 || height <= 0) return

                        const cy = height / 2
                        const trackH = 34
                        const trackY = cy - trackH / 2
                        const startX = volCard.barStartX
                        const endX = volCard.barEndX
                        const trackW = Math.max(24, endX - startX)
                        const frac = dashWidget.muted ? 0 : Math.max(0, Math.min(1, dashWidget.visualVolumePercent / 100))
                        const activeW = trackW * frac
                        const activeEndX = startX + activeW
                        const divX = Math.min(endX - 3, activeEndX + 5)
                        const remStartX = Math.min(endX - 4, divX + 5)
                        const remW = Math.max(0, endX - remStartX)

                        if (remW > 2) {
                            volCard.roundRectCorners(ctx, remStartX, trackY, remW, trackH, 3, 12, 12, 3)
                            ctx.fillStyle = dashWidget.surfaceColor
                            ctx.fill()
                        }

                        if (activeW > 2) {
                            volCard.roundRectCorners(ctx, startX, trackY, activeW, trackH, 14, 3, 3, 14)
                            ctx.fillStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.accentColor
                            ctx.fill()

                            ctx.beginPath()
                            ctx.moveTo(divX, trackY - 3)
                            ctx.lineTo(divX, trackY + trackH + 3)
                            ctx.lineWidth = 2.5
                            ctx.lineCap = "round"
                            ctx.strokeStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.accentColor
                            ctx.stroke()
                        }

                        const iconX = width - 20
                        ctx.strokeStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.textColor
                        ctx.fillStyle = dashWidget.muted ? dashWidget.subTextColor : dashWidget.textColor
                        ctx.lineWidth = 1.6
                        ctx.lineCap = "round"

                        ctx.beginPath()
                        ctx.moveTo(iconX - 5, cy - 3.5)
                        ctx.lineTo(iconX - 1.5, cy - 3.5)
                        ctx.lineTo(iconX + 3, cy - 7.5)
                        ctx.lineTo(iconX + 3, cy + 7.5)
                        ctx.lineTo(iconX - 1.5, cy + 3.5)
                        ctx.lineTo(iconX - 5, cy + 3.5)
                        ctx.closePath()
                        ctx.fill()

                        if (dashWidget.muted) {
                            ctx.beginPath()
                            ctx.moveTo(iconX + 5, cy - 3.5)
                            ctx.lineTo(iconX + 9.5, cy + 3.5)
                            ctx.moveTo(iconX + 9.5, cy - 3.5)
                            ctx.lineTo(iconX + 5, cy + 3.5)
                            ctx.stroke()
                        } else {
                            ctx.beginPath()
                            ctx.arc(iconX + 4, cy, 4.2, -0.65, 0.65, false)
                            ctx.stroke()
                        }
                    }
                }

                MouseArea {
                    id: volArea
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor

                    function applyFromX(mouseX) {
                        const pct = ((mouseX - volCard.barStartX) / Math.max(1, volCard.barEndX - volCard.barStartX)) * 100
                        dashWidget.setSystemVolume(pct)
                    }

                    onPressed: function(mouse) {
                        if (mouse.x >= volCard.barEndX) {
                            dashWidget.muted = !dashWidget.muted
                            volumeCanvas.requestPaint()
                            volSetProc.command = [
                                "sh", "-c",
                                "if command -v wpctl >/dev/null 2>&1; then " +
                                "  wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; " +
                                "elif command -v pactl >/dev/null 2>&1; then " +
                                "  pactl set-sink-mute @DEFAULT_SINK@ toggle; " +
                                "fi"
                            ]
                            volSetProc.running = true
                        } else {
                            applyFromX(mouse.x)
                        }
                    }

                    onPositionChanged: function(mouse) {
                        if (pressed) applyFromX(mouse.x)
                    }

                    onWheel: function(wheel) {
                        const delta = wheel.angleDelta.y > 0 ? 5 : -5
                        dashWidget.setSystemVolume(dashWidget.volumePercent + delta)
                    }
                }
            }

            // 4. Fila Bluetooth expandida
            Rectangle {
                id: btCard
                width: parent.width
                height: 64
                radius: 22
                color: dashWidget.btPowered ? dashWidget.accentColor : dashWidget.tileColor
                border.width: 1
                border.color: dashWidget.btPowered ? dashWidget.accentColor : dashWidget.lineColor
                scale: (btMainArea.pressed || btTabArea.pressed) ? 0.97 : 1.0
                Behavior on color { ColorAnimation { duration: 220 } }
                Behavior on scale { NumberAnimation { duration: 90 } }

                Item {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: btTabArea.left

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 6
                        spacing: 10

                        Canvas {
                            id: btIconCanvas
                            width: 18
                            height: 22
                            anchors.verticalCenter: parent.verticalCenter
                            antialiasing: true
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = dashWidget.btPowered ? dashWidget.accentTextColor : dashWidget.textColor
                                ctx.lineWidth = 2
                                ctx.lineCap = "round"
                                ctx.lineJoin = "round"
                                ctx.beginPath()
                                ctx.moveTo(9, 2.5)
                                ctx.lineTo(9, 19.5)
                                ctx.moveTo(9, 2.5)
                                ctx.lineTo(14.5, 7.5)
                                ctx.lineTo(3.5, 14.5)
                                ctx.moveTo(9, 19.5)
                                ctx.lineTo(14.5, 14.5)
                                ctx.lineTo(3.5, 7.5)
                                ctx.stroke()
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 34
                            spacing: 2

                            Text {
                                text: "Bluetooth"
                                color: dashWidget.btPowered ? dashWidget.accentTextColor : dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                                width: parent.width
                            }

                            Text {
                                text: dashWidget.btSubtitle
                                color: dashWidget.btPowered ? dashWidget.accentTextColor : dashWidget.subTextColor
                                opacity: dashWidget.btPowered ? 0.88 : 1.0
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    MouseArea {
                        id: btMainArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.toggleBluetooth()
                    }
                }

                Rectangle {
                    id: btTabArea
                    width: 28
                    height: parent.height - 14
                    radius: 14
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    color: btTabMouse.containsMouse
                        ? (dashWidget.btPowered ? dashWidget.surfaceColor : dashWidget.lineColor)
                        : "transparent"
                    Behavior on color { ColorAnimation { duration: 160 } }

                    Canvas {
                        id: btChevronCanvas
                        width: 14
                        height: 14
                        anchors.centerIn: parent
                        antialiasing: true
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            const cx = width / 2
                            const cy = height / 2
                            ctx.strokeStyle = dashWidget.btPowered ? dashWidget.accentTextColor : dashWidget.textColor
                            ctx.lineWidth = 2
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            ctx.beginPath()
                            if (dashWidget.btMenuOpen) {
                                ctx.moveTo(cx - 4, cy + 2)
                                ctx.lineTo(cx, cy - 2)
                                ctx.lineTo(cx + 4, cy + 2)
                            } else {
                                ctx.moveTo(cx - 4, cy - 2)
                                ctx.lineTo(cx, cy + 2)
                                ctx.lineTo(cx + 4, cy - 2)
                            }
                            ctx.stroke()
                        }
                    }

                    MouseArea {
                        id: btTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.toggleBtMenu()
                    }
                }
            }

            // 4b. Mini menú desplegable de dispositivos Bluetooth vinculados
            Rectangle {
                id: btDropdownCard
                width: parent.width
                height: dashWidget.btMenuExpandedHeight
                visible: height > 0
                clip: true
                radius: 18
                color: dashWidget.tileColor
                border.width: height > 0 ? 1 : 0
                border.color: dashWidget.lineColor
                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Column {
                    width: parent.width - 14
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 7
                    spacing: 4

                    Repeater {
                        model: dashWidget.btPairedDevices

                        Rectangle {
                            width: parent.width
                            height: 34
                            radius: 12
                            color: modelData.connected
                                ? dashWidget.accentColor
                                : (devMouse.containsMouse ? dashWidget.lineColor : dashWidget.surfaceColor)
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 96
                                    text: modelData.name
                                    font.pixelSize: 12
                                    font.bold: modelData.connected
                                    elide: Text.ElideRight
                                    color: modelData.connected ? dashWidget.accentTextColor : dashWidget.textColor
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.connected
                                        ? (modelData.battery >= 0 ? ("Conectado: " + modelData.battery + "%") : "Conectado")
                                        : "Conectar"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: modelData.connected ? dashWidget.accentTextColor : dashWidget.subTextColor
                                }
                            }

                            MouseArea {
                                id: devMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashWidget.connectBtDevice(modelData.mac, modelData.connected)
                            }
                        }
                    }

                    Text {
                        visible: dashWidget.btPairedDevices.length === 0
                        width: parent.width
                        height: 28
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: dashWidget.btPowered ? "Sin dispositivos vinculados" : "Bluetooth apagado"
                        font.pixelSize: 11
                        color: dashWidget.subTextColor
                    }
                }
            }

            // 5. Fila de utilidades: Do Not Disturb (SwayNC) + Recorder (wf-recorder)
            Row {
                width: parent.width
                height: 64
                spacing: 10

                Rectangle {
                    width: (parent.width - parent.spacing) * 0.64
                    height: parent.height
                    radius: 22
                    color: dashWidget.dndActive ? dashWidget.accentColor : dashWidget.tileColor
                    border.width: 1
                    border.color: dashWidget.dndActive ? dashWidget.accentColor : dashWidget.lineColor
                    scale: dndArea.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            width: 42
                            height: 42
                            radius: 14
                            anchors.verticalCenter: parent.verticalCenter
                            color: dashWidget.dndActive ? dashWidget.surfaceColor : dashWidget.lineColor

                            Rectangle {
                                width: 14
                                height: 3
                                radius: 1.5
                                anchors.centerIn: parent
                                color: dashWidget.dndActive ? dashWidget.accentColor : dashWidget.textColor
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 62
                            spacing: 1

                            Text {
                                width: parent.width
                                text: "Do Not Disturb"
                                color: dashWidget.dndActive ? dashWidget.accentTextColor : dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: dashWidget.dndActive ? "On" : "Off"
                                color: dashWidget.dndActive ? dashWidget.accentTextColor : dashWidget.subTextColor
                                opacity: dashWidget.dndActive ? 0.9 : 1.0
                                font.pixelSize: 11
                            }
                        }
                    }

                    MouseArea {
                        id: dndArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.toggleDnd()
                    }
                }

                Rectangle {
                    width: (parent.width - parent.spacing) * 0.36
                    height: parent.height
                    radius: 22
                    color: dashWidget.recordingActive ? dashWidget.accentColor : dashWidget.tileColor
                    border.width: 1
                    border.color: dashWidget.recordingActive ? dashWidget.accentColor : dashWidget.lineColor
                    scale: recArea.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Canvas {
                        id: camIconCanvas
                        width: 28
                        height: 20
                        anchors.centerIn: parent
                        antialiasing: true

                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            const c = dashWidget.recordingActive ? dashWidget.accentTextColor : dashWidget.textColor
                            ctx.fillStyle = c

                            ctx.beginPath()
                            ctx.moveTo(4, 4)
                            ctx.lineTo(15, 4)
                            ctx.quadraticCurveTo(17, 4, 17, 6)
                            ctx.lineTo(17, 14)
                            ctx.quadraticCurveTo(17, 16, 15, 16)
                            ctx.lineTo(4, 16)
                            ctx.quadraticCurveTo(2, 16, 2, 14)
                            ctx.lineTo(2, 6)
                            ctx.quadraticCurveTo(2, 4, 4, 4)
                            ctx.closePath()
                            ctx.fill()

                            ctx.beginPath()
                            ctx.moveTo(18, 7.5)
                            ctx.lineTo(25, 4.5)
                            ctx.lineTo(25, 15.5)
                            ctx.lineTo(18, 12.5)
                            ctx.closePath()
                            ctx.fill()
                        }
                    }

                    MouseArea {
                        id: recArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.toggleScreenRecord()
                    }
                }
            }

            // 6. Fila entre utilidades y mediaCard: Night Light (hyprsunset) + Perfil de energía
            Row {
                width: parent.width
                height: 64
                spacing: 10

                Rectangle {
                    width: (parent.width - parent.spacing) * 0.64
                    height: parent.height
                    radius: 22
                    color: dashWidget.nightLightActive ? dashWidget.accentColor : dashWidget.tileColor
                    border.width: 1
                    border.color: dashWidget.nightLightActive ? dashWidget.accentColor : dashWidget.lineColor
                    scale: nlArea.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            width: 42
                            height: 42
                            radius: 14
                            anchors.verticalCenter: parent.verticalCenter
                            color: dashWidget.nightLightActive ? dashWidget.surfaceColor : dashWidget.lineColor

                            Canvas {
                                id: nlIconCanvas
                                width: 20
                                height: 20
                                anchors.centerIn: parent
                                antialiasing: true
                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.reset()
                                    const cx = width / 2
                                    const cy = height / 2
                                    ctx.fillStyle = dashWidget.nightLightActive ? dashWidget.accentColor : dashWidget.textColor
                                    ctx.beginPath()
                                    ctx.arc(cx, cy, 7.2, Math.PI * 0.25, Math.PI * 1.45, false)
                                    ctx.arc(cx + 3.4, cy - 2.2, 5.8, Math.PI * 1.35, Math.PI * 0.35, true)
                                    ctx.closePath()
                                    ctx.fill()
                                }
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 62
                            spacing: 1

                            Text {
                                width: parent.width
                                text: "Night Light"
                                color: dashWidget.nightLightActive ? dashWidget.accentTextColor : dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: dashWidget.nightLightActive ? "On" : "Off"
                                color: dashWidget.nightLightActive ? dashWidget.accentTextColor : dashWidget.subTextColor
                                opacity: dashWidget.nightLightActive ? 0.9 : 1.0
                                font.pixelSize: 11
                            }
                        }
                    }

                    MouseArea {
                        id: nlArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.toggleNightLight()
                    }
                }

                Rectangle {
                    width: (parent.width - parent.spacing) * 0.36
                    height: parent.height
                    radius: 22
                    color: dashWidget.powerProfile === "performance"
                        ? dashWidget.accentColor
                        : (ppArea.containsMouse ? dashWidget.lineColor : dashWidget.tileColor)
                    border.width: 1
                    border.color: dashWidget.powerProfile === "performance" ? dashWidget.accentColor : dashWidget.lineColor
                    scale: ppArea.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        Canvas {
                            id: ppIconCanvas
                            width: 18
                            height: 18
                            anchors.horizontalCenter: parent.horizontalCenter
                            antialiasing: true
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                const isPerf = dashWidget.powerProfile === "performance"
                                const col = isPerf ? dashWidget.accentTextColor : dashWidget.accentColor
                                ctx.strokeStyle = col
                                ctx.fillStyle = col
                                ctx.lineWidth = 1.8
                                ctx.lineCap = "round"
                                ctx.lineJoin = "round"

                                if (dashWidget.powerProfile === "power-saver") {
                                    ctx.beginPath()
                                    ctx.moveTo(4, 14)
                                    ctx.quadraticCurveTo(4, 4, 15, 4)
                                    ctx.quadraticCurveTo(15, 13, 4, 14)
                                    ctx.stroke()
                                    ctx.beginPath()
                                    ctx.moveTo(4, 14)
                                    ctx.lineTo(12, 6.5)
                                    ctx.stroke()
                                } else if (isPerf) {
                                    ctx.beginPath()
                                    ctx.moveTo(10.5, 2)
                                    ctx.lineTo(4.5, 10)
                                    ctx.lineTo(9.2, 10)
                                    ctx.lineTo(7.5, 16)
                                    ctx.lineTo(13.5, 8)
                                    ctx.lineTo(8.8, 8)
                                    ctx.closePath()
                                    ctx.fill()
                                } else {
                                    ctx.beginPath()
                                    ctx.moveTo(9, 3)
                                    ctx.lineTo(9, 15)
                                    ctx.moveTo(4, 6)
                                    ctx.lineTo(14, 6)
                                    ctx.stroke()
                                    ctx.beginPath()
                                    ctx.arc(4.5, 9.5, 2.2, 0, Math.PI, false)
                                    ctx.stroke()
                                    ctx.beginPath()
                                    ctx.arc(13.5, 9.5, 2.2, 0, Math.PI, false)
                                    ctx.stroke()
                                }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: dashWidget.powerProfileLabel
                            color: dashWidget.powerProfile === "performance" ? dashWidget.accentTextColor : dashWidget.textColor
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: ppArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.cyclePowerProfile()
                    }
                }
            }

            // 7. Reproductor MPRIS con carátula en galleta de 12 puntas giratoria y botón play en galleta de 12 puntas
            Rectangle {
                id: mediaCard
                width: parent.width
                height: 118
                radius: 22
                color: dashWidget.tileColor
                border.width: 1
                border.color: dashWidget.lineColor

                property real wavePhase: 0
                property real thumbSpinAngle: 0

                Timer {
                    interval: 55
                    running: dashWidget.isPlaying
                    repeat: true
                    onTriggered: {
                        mediaCard.wavePhase += 0.18
                        mediaCard.thumbSpinAngle = (mediaCard.thumbSpinAngle + 4.5) % 360
                        mediaWaveCanvas.requestPaint()
                    }
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    Row {
                        width: parent.width
                        spacing: 10

                        // Portada del álbum en galleta de 12 puntas con rotación
                        Item {
                            id: artCookieWrapper
                            width: 48
                            height: 48
                            anchors.verticalCenter: parent.verticalCenter

                            Canvas {
                                id: albumArtCanvas
                                anchors.fill: parent
                                antialiasing: true

                                property bool artReady: false

                                RotationAnimation on rotation {
                                    running: dashWidget.isPlaying
                                    loops: Animation.Infinite
                                    from: 0
                                    to: 360
                                    duration: 9000
                                    direction: RotationAnimation.Clockwise
                                }

                                onImageLoaded: function() {
                                    artReady = true
                                    requestPaint()
                                }

                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.reset()
                                    if (width <= 0 || height <= 0) return

                                    const cx = width / 2
                                    const cy = height / 2
                                    const rOuter = Math.min(width, height) * 0.47
                                    const rInner = rOuter * 0.80

                                    ctx.save()
                                    ctx.beginPath()
                                    dashWidget.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52)
                                    ctx.clip()

                                    ctx.fillStyle = dashWidget.lineColor
                                    ctx.fillRect(0, 0, width, height)

                                    const artUrl = dashWidget.mediaArtUrl
                                    const canDrawArt = artUrl !== ""
                                        && !isImageError(artUrl)
                                        && (isImageLoaded(artUrl) || artReady)

                                    if (canDrawArt) {
                                        ctx.drawImage(artUrl, 0, 0, width, height)
                                    } else {
                                        ctx.strokeStyle = dashWidget.accentColor
                                        ctx.fillStyle = dashWidget.accentColor
                                        ctx.lineWidth = 2
                                        ctx.beginPath()
                                        ctx.moveTo(cx - 2, cy + 5)
                                        ctx.lineTo(cx - 2, cy - 6)
                                        ctx.lineTo(cx + 5, cy - 4)
                                        ctx.lineTo(cx + 5, cy + 3)
                                        ctx.stroke()
                                        ctx.beginPath()
                                        ctx.arc(cx - 4.5, cy + 5, 2.8, 0, Math.PI * 2, false)
                                        ctx.arc(cx + 2.5, cy + 3, 2.8, 0, Math.PI * 2, false)
                                        ctx.fill()
                                    }
                                    ctx.restore()

                                    ctx.beginPath()
                                    dashWidget.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52)
                                    ctx.strokeStyle = dashWidget.accentColor
                                    ctx.lineWidth = 1.4
                                    ctx.stroke()
                                }
                            }
                        }

                        Column {
                            width: parent.width - artCookieWrapper.width - playCookieWrapper.width - 20
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                text: dashWidget.mediaTitle
                                color: dashWidget.textColor
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: dashWidget.mediaArtist
                                color: dashWidget.subTextColor
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        // Botón Play/Pausa en galleta de 12 puntas con ícono Canvas
                        Item {
                            id: playCookieWrapper
                            width: 42
                            height: 42
                            anchors.verticalCenter: parent.verticalCenter
                            scale: playCookieArea.pressed ? 0.92 : (playCookieArea.containsMouse ? 1.05 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                            Canvas {
                                id: playCookieCanvas
                                anchors.fill: parent
                                antialiasing: true

                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.reset()
                                    if (width <= 0 || height <= 0) return

                                    const cx = width / 2
                                    const cy = height / 2
                                    const rOuter = Math.min(width, height) * 0.47
                                    const rInner = rOuter * 0.78

                                    ctx.beginPath()
                                    dashWidget.appendCookieSubpath(ctx, cx, cy, 12, rOuter, rInner, 0.52)
                                    ctx.fillStyle = dashWidget.accentColor
                                    ctx.fill()

                                    ctx.fillStyle = dashWidget.accentTextColor
                                    if (dashWidget.isPlaying) {
                                        ctx.fillRect(cx - 4.8, cy - 5, 3.2, 10)
                                        ctx.fillRect(cx + 1.6, cy - 5, 3.2, 10)
                                    } else {
                                        ctx.beginPath()
                                        ctx.moveTo(cx - 3.5, cy - 5.5)
                                        ctx.lineTo(cx + 5.5, cy)
                                        ctx.lineTo(cx - 3.5, cy + 5.5)
                                        ctx.closePath()
                                        ctx.fill()
                                    }
                                }
                            }

                            MouseArea {
                                id: playCookieArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashWidget.mediaAction("play-pause")
                            }
                        }
                    }

                    Item {
                        id: seekContainer
                        width: parent.width
                        height: 24

                        readonly property real startX: 8
                        readonly property real endX: width - 8

                        Canvas {
                            id: mediaWaveCanvas
                            anchors.fill: parent
                            antialiasing: true

                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                if (width <= 0 || height <= 0) return

                                const cy = height / 2
                                const startX = seekContainer.startX
                                const endX = seekContainer.endX
                                const len = Math.max(10, endX - startX)
                                const frac = dashWidget.mediaProgress
                                const curX = startX + len * frac
                                const amp = dashWidget.isPlaying ? 3.2 : 1.2
                                const step = 3

                                ctx.beginPath()
                                ctx.moveTo(curX, cy)
                                ctx.lineTo(endX, cy)
                                ctx.lineWidth = 3.5
                                ctx.lineCap = "round"
                                ctx.strokeStyle = dashWidget.lineColor
                                ctx.stroke()

                                if (frac > 0) {
                                    ctx.beginPath()
                                    for (let x = startX; x <= curX; x += step) {
                                        const y = cy + Math.sin((x - startX) * 0.24 - mediaCard.wavePhase) * amp
                                        if (x === startX) ctx.moveTo(x, y)
                                        else ctx.lineTo(x, y)
                                    }
                                    ctx.lineWidth = 4
                                    ctx.lineCap = "round"
                                    ctx.strokeStyle = dashWidget.accentColor
                                    ctx.stroke()
                                }

                                const activeThumb = seekArea.containsMouse || seekArea.pressed
                                const rOuter = activeThumb ? 8.2 : 6.6
                                const rInner = rOuter * 0.72

                                ctx.save()
                                ctx.translate(curX, cy)
                                ctx.rotate(mediaCard.thumbSpinAngle * Math.PI / 180)
                                ctx.beginPath()
                                dashWidget.appendCookieSubpath(ctx, 0, 0, 8, rOuter, rInner, 0.52)
                                ctx.fillStyle = dashWidget.textColor
                                ctx.fill()
                                ctx.restore()
                            }
                        }

                        MouseArea {
                            id: seekArea
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: dashWidget.mediaLenSec > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

                            function fracFromX(mouseX) {
                                return (mouseX - seekContainer.startX) / Math.max(1, seekContainer.endX - seekContainer.startX)
                            }

                            onPressed: function(mouse) {
                                if (dashWidget.mediaLenSec <= 0) return
                                dashWidget.isSeeking = true
                                dashWidget.seekMediaToFraction(fracFromX(mouse.x), false)
                            }

                            onPositionChanged: function(mouse) {
                                if (pressed && dashWidget.mediaLenSec > 0) {
                                    dashWidget.seekMediaToFraction(fracFromX(mouse.x), false)
                                }
                            }

                            onReleased: function(mouse) {
                                if (dashWidget.mediaLenSec > 0) {
                                    dashWidget.seekMediaToFraction(fracFromX(mouse.x), true)
                                }
                                dashWidget.isSeeking = false
                            }

                            onCanceled: {
                                dashWidget.isSeeking = false
                            }

                            onWheel: function(wheel) {
                                if (dashWidget.mediaLenSec <= 0) return
                                const stepSec = wheel.angleDelta.y > 0 ? 5 : -5
                                const nextSec = Math.max(0, Math.min(dashWidget.mediaLenSec, dashWidget.mediaPosSec + stepSec))
                                dashWidget.mediaPosSec = nextSec
                                mediaWaveCanvas.requestPaint()
                                actionProc.command = [
                                    "sh", "-c",
                                    "playerctl position " + nextSec.toFixed(2) + " >/dev/null 2>&1"
                                ]
                                actionProc.running = true
                                mprisRefreshTimer.restart()
                            }
                        }
                    }

                    // Controles: -5s / +5s con triángulos en Canvas por encima del hover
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
                                color: rew5Area.containsMouse ? dashWidget.lineColor : "transparent"

                                MouseArea {
                                    id: rew5Area
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onContainsMouseChanged: seekStepCanvas.requestPaint()
                                    onClicked: dashWidget.seekRelativeSeconds(-5)
                                }
                            }

                            Rectangle {
                                width: 46
                                height: 22
                                radius: 11
                                color: fwd5Area.containsMouse ? dashWidget.lineColor : "transparent"

                                MouseArea {
                                    id: fwd5Area
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onContainsMouseChanged: seekStepCanvas.requestPaint()
                                    onClicked: dashWidget.seekRelativeSeconds(5)
                                }
                            }
                        }

                        Canvas {
                            id: seekStepCanvas
                            anchors.fill: parent
                            z: 2
                            antialiasing: true

                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                if (width <= 0 || height <= 0) return

                                const cy = height / 2
                                const cx = width / 2
                                const leftX = cx - 34
                                const rightX = cx + 34

                                ctx.font = "bold 12px sans-serif"
                                ctx.textBaseline = "middle"

                                // 5s + triángulo izquierda
                                ctx.fillStyle = rew5Area.containsMouse ? dashWidget.accentColor : dashWidget.textColor
                                ctx.textAlign = "right"
                                ctx.fillText("5s", leftX - 4, cy)
                                ctx.beginPath()
                                ctx.moveTo(leftX + 7, cy - 4)
                                ctx.lineTo(leftX + 1, cy)
                                ctx.lineTo(leftX + 7, cy + 4)
                                ctx.closePath()
                                ctx.fill()

                                // Triángulo derecha + 5s
                                ctx.fillStyle = fwd5Area.containsMouse ? dashWidget.accentColor : dashWidget.textColor
                                ctx.beginPath()
                                ctx.moveTo(rightX - 7, cy - 4)
                                ctx.lineTo(rightX - 1, cy)
                                ctx.lineTo(rightX - 7, cy + 4)
                                ctx.closePath()
                                ctx.fill()

                                ctx.textAlign = "left"
                                ctx.fillText("5s", rightX + 4, cy)
                            }
                        }
                    }
                }
            }

            // 8. Fila inferior: Botón de paleta (tri-círculo) + Nombre de usuario en sesión + Botón de Apagado
            Row {
                id: bottomRow
                width: parent.width
                height: 54
                spacing: 8

                readonly property real paletteBtnW: 52
                readonly property real powerBtnW: 88
                readonly property real userBadgeW: Math.max(70, width - paletteBtnW - powerBtnW - spacing * 2)

                // Botón de selector de paleta con círculo partido en 3 (mitad arriba + 2 cuartos abajo)
                Rectangle {
                    id: paletteBtn
                    width: bottomRow.paletteBtnW
                    height: parent.height
                    radius: 20
                    color: dashWidget.palettePopupOpen
                        ? dashWidget.accentColor
                        : (paletteArea.containsMouse ? dashWidget.lineColor : dashWidget.tileColor)
                    border.width: 1
                    border.color: dashWidget.palettePopupOpen ? dashWidget.accentColor : dashWidget.lineColor
                    scale: paletteArea.pressed ? 0.96 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Canvas {
                        id: paletteTriIcon
                        width: 24
                        height: 24
                        anchors.centerIn: parent
                        antialiasing: true

                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            const r = width / 2
                            const c1 = dashWidget.palettePopupOpen ? dashWidget.accentTextColor : dashWidget.textColor
                            const c2 = dashWidget.palettePopupOpen ? dashWidget.accentTextColor : dashWidget.accentColor
                            const c3 = dashWidget.palettePopupOpen ? dashWidget.accentTextColor : dashWidget.subTextColor
                            const gap = dashWidget.palettePopupOpen ? dashWidget.accentColor : dashWidget.tileColor

                            function slice(a0, a1, col) {
                                ctx.beginPath()
                                ctx.moveTo(r, r)
                                ctx.arc(r, r, r - 1, a0, a1, false)
                                ctx.closePath()
                                ctx.fillStyle = col
                                ctx.fill()
                            }

                            slice(Math.PI, 2 * Math.PI, c1)
                            slice(Math.PI / 2, Math.PI, c2)
                            slice(0, Math.PI / 2, c3)

                            ctx.strokeStyle = gap
                            ctx.lineWidth = 1.6
                            ctx.beginPath()
                            ctx.moveTo(1, r)
                            ctx.lineTo(width - 1, r)
                            ctx.moveTo(r, r)
                            ctx.lineTo(r, height - 1)
                            ctx.stroke()
                        }
                    }

                    MouseArea {
                        id: paletteArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.togglePalettePopup()
                    }

                    PopupWindow {
                        id: palettePopup
                        anchor.item: paletteBtn
                        anchor.edges: Edges.Top
                        anchor.gravity: Edges.Top
                        anchor.margins.bottom: 8
                        visible: dashWidget.palettePopupOpen
                        implicitWidth: 290
                        implicitHeight: 162
                        color: "transparent"

                        Item {
                            anchors.fill: parent

                            Rectangle {
                                id: paletteSlidePanel
                                width: parent.width
                                height: parent.height
                                y: dashWidget.palettePopupOpen ? 0 : 14
                                opacity: dashWidget.palettePopupOpen ? 1.0 : 0.0
                                radius: 28
                                color: dashWidget.surfaceColor
                                border.width: 1
                                border.color: dashWidget.lineColor

                                Behavior on y { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 160 } }

                                MatugenPaletteSelector {
                                    anchors.fill: parent
                                    bgColor: dashWidget.surfaceColor
                                    tileColor: dashWidget.tileColor
                                    lineColor: dashWidget.lineColor
                                    textColor: dashWidget.textColor
                                    subTextColor: dashWidget.subTextColor
                                    accentColor: dashWidget.accentColor
                                    accentTextColor: dashWidget.accentTextColor
                                    fontFamily: dashWidget.paletteFontFamily
                                }
                            }
                        }
                    }
                }

                // Módulo del nombre de usuario en sesión
                Rectangle {
                    id: userBadge
                    width: 135
                    height: parent.height
                    radius: 20
                    color: dashWidget.tileColor
                    border.width: 1
                    border.color: dashWidget.lineColor

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        spacing: 10

                        Canvas {
                            id: userIconCanvas
                            width: 18
                            height: 18
                            anchors.verticalCenter: parent.verticalCenter
                            antialiasing: true
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = dashWidget.accentColor
                                ctx.fillStyle = dashWidget.accentColor
                                ctx.lineWidth = 1.9

                                ctx.beginPath()
                                ctx.arc(9, 6, 3.2, 0, Math.PI * 2, false)
                                ctx.fill()

                                ctx.beginPath()
                                ctx.arc(9, 16.5, 5.5, Math.PI, 0, false)
                                ctx.stroke()
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 2
                            spacing: 1

                            Text {
                                width: parent.width
                                text: dashWidget.sessionUser
                                color: dashWidget.textColor
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: "sesión activa"
                                color: dashWidget.subTextColor
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                // Botón de Apagado / Energía que abre el PopupWindow
                Rectangle {
                    id: powerBtn
                    width: 105
                    height: parent.height
                    radius: 20
                    color: dashWidget.powerPopupOpen
                        ? dashWidget.accentColor
                        : (powerArea.containsMouse ? dashWidget.lineColor : dashWidget.tileColor)
                    border.width: 1
                    border.color: dashWidget.powerPopupOpen ? dashWidget.accentColor : dashWidget.lineColor
                    scale: powerArea.pressed ? 0.96 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Canvas {
                            id: powerIconCanvas
                            width: 18
                            height: 18
                            anchors.verticalCenter: parent.verticalCenter
                            antialiasing: true
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = dashWidget.powerPopupOpen ? dashWidget.accentTextColor : dashWidget.accentColor
                                ctx.lineWidth = 2.1
                                ctx.lineCap = "round"
                                ctx.beginPath()
                                ctx.arc(9, 10, 5.5, Math.PI * 1.25, Math.PI * 1.75, true)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(9, 2.5)
                                ctx.lineTo(9, 9)
                                ctx.stroke()
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Apagado"
                            color: dashWidget.powerPopupOpen ? dashWidget.accentTextColor : dashWidget.textColor
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: powerArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dashWidget.togglePowerPopup()
                    }

                    PopupWindow {
                        id: powerPopup
                        anchor.item: powerBtn
                        anchor.edges: Edges.Top
                        anchor.gravity: Edges.Top
                        anchor.margins.bottom: 8
                        visible: dashWidget.powerPopupOpen
                        implicitWidth: 210
                        implicitHeight: 158
                        color: "transparent"

                        Rectangle {
                            anchors.fill: parent
                            radius: 20
                            color: dashWidget.surfaceColor
                            border.width: 1
                            border.color: dashWidget.lineColor
                            focus: true
                            Keys.onEscapePressed: {
                                if (dashWidget.pendingPowerAction !== "") {
                                    dashWidget.cancelPowerAction()
                                } else {
                                    dashWidget.powerPopupOpen = false
                                }
                            }

                            Column {
                                visible: dashWidget.pendingPowerAction === ""
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 5

                                Text {
                                    width: parent.width
                                    leftPadding: 6
                                    text: "Energía del sistema"
                                    color: dashWidget.subTextColor
                                    font.pixelSize: 10
                                    font.bold: true
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 28
                                    radius: 10
                                    color: popLockArea.containsMouse ? dashWidget.lineColor : dashWidget.tileColor

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        text: "Bloquear sesión"
                                        color: dashWidget.textColor
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: popLockArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dashWidget.requestPowerAction("lock")
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 28
                                    radius: 10
                                    color: popSuspArea.containsMouse ? dashWidget.lineColor : dashWidget.tileColor

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        text: "Suspender"
                                        color: dashWidget.textColor
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: popSuspArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dashWidget.requestPowerAction("suspend")
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 28
                                    radius: 10
                                    color: popRebArea.containsMouse ? dashWidget.lineColor : dashWidget.tileColor

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        text: "Reiniciar"
                                        color: dashWidget.textColor
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: popRebArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dashWidget.requestPowerAction("reboot")
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 30
                                    radius: 10
                                    color: popOffArea.containsMouse ? dashWidget.accentColor : dashWidget.tileColor
                                    border.width: 1
                                    border.color: dashWidget.accentColor

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Apagar PC"
                                        color: popOffArea.containsMouse ? dashWidget.accentTextColor : dashWidget.accentColor
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: popOffArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dashWidget.requestPowerAction("poweroff")
                                    }
                                }
                            }

                            Column {
                                visible: dashWidget.pendingPowerAction !== ""
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "Confirmar acción"
                                    color: dashWidget.subTextColor
                                    font.pixelSize: 10
                                    font.bold: true
                                }

                                Item {
                                    width: parent.width
                                    height: 54

                                    Text {
                                        anchors.centerIn: parent
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap
                                        text: dashWidget.pendingPowerPrompt
                                        color: dashWidget.textColor
                                        font.pixelSize: 15
                                        font.bold: true
                                    }
                                }

                                Row {
                                    width: parent.width
                                    height: 36
                                    spacing: 8

                                    Rectangle {
                                        width: (parent.width - parent.spacing) / 2
                                        height: parent.height
                                        radius: 12
                                        color: confirmNoArea.containsMouse ? dashWidget.lineColor : dashWidget.tileColor
                                        border.width: 1
                                        border.color: dashWidget.lineColor

                                        Text {
                                            anchors.centerIn: parent
                                            text: "No"
                                            color: dashWidget.textColor
                                            font.pixelSize: 13
                                            font.bold: true
                                        }

                                        MouseArea {
                                            id: confirmNoArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dashWidget.cancelPowerAction()
                                        }
                                    }

                                    Rectangle {
                                        width: (parent.width - parent.spacing) / 2
                                        height: parent.height
                                        radius: 12
                                        color: confirmYesArea.containsMouse
                                            ? dashWidget.accentColor
                                            : (dashWidget.pendingPowerAction === "poweroff" ? dashWidget.tileColor : dashWidget.accentColor)
                                        border.width: 1
                                        border.color: dashWidget.accentColor

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Sí"
                                            color: (confirmYesArea.containsMouse || dashWidget.pendingPowerAction !== "poweroff")
                                                ? dashWidget.accentTextColor
                                                : dashWidget.accentColor
                                            font.pixelSize: 13
                                            font.bold: true
                                        }

                                        MouseArea {
                                            id: confirmYesArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dashWidget.confirmPowerAction()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- Componente interno del selector de paletas Matugen (--source-color-index 0..3) ---
    component MatugenPaletteSelector: Item {
        id: palRoot
        implicitWidth: 290
        implicitHeight: palCol.implicitHeight + 25

        property color bgColor: "#141414"
        property color tileColor: "#1E221D"
        property color lineColor: "#2E352D"
        property color textColor: "#EAEFE8"
        property color subTextColor: "#9BA698"
        property color accentColor: "#B7DF9E"
        property color accentTextColor: "#121810"
        property string fontFamily: "Ndot 57"
        property bool showLabels: true

        property int selectedIndex: 1
        property string colorMode: "dark"
        property var palettes: [null, null, null, null]
        property bool _dirty: false
        property string _wallSig: ""

        Component.onCompleted: refresh()

        Process {
            id: applyPalProc
            property string cmd: ""
            command: ["sh", "-c", cmd]
        }

        function applyPalette(idx, mode) {
            selectedIndex = idx
            colorMode = mode
            applyPalProc.cmd =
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
            applyPalProc.running = true
        }

        function setMode(mode) {
            if (mode === colorMode) return
            applyPalette(selectedIndex, mode)
            refresh()
        }

        Process {
            id: palFetchProc
            property string runMode: "dark"
            stdout: StdioCollector {
                onStreamFinished: palRoot.parsePalettes(text, palFetchProc.runMode)
            }
            onExited: {
                if (palRoot._dirty) {
                    palRoot._dirty = false
                    palRoot.refresh()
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

        function refresh() {
            if (palFetchProc.running) {
                _dirty = true
                return
            }
            palFetchProc.runMode = colorMode
            palFetchProc.command = ["bash", "-c", listScript(colorMode)]
            palFetchProc.running = true
        }

        Process {
            id: palWatchProc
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
                    if (sig === "" || sig === palRoot._wallSig) return
                    const first = palRoot._wallSig === ""
                    palRoot._wallSig = sig
                    if (!first) palRoot.refresh()
                }
            }
        }

        Timer {
            interval: 250
            running: true
            repeat: true
            onTriggered: if (!palWatchProc.running) palWatchProc.running = true
        }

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
                                  || palRoot.tileColor,
                            onPrimary: pick(j, "on_primary", mode) || palRoot.accentTextColor
                        }
                    }
                } catch (e) {
                    p = null
                }
                out.push(p)
            }
            palettes = out
        }

        Column {
            id: palCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 12

            Row {
                width: parent.width
                spacing: (width - 4 * 56) / 3

                Repeater {
                    model: 4

                    delegate: Item {
                        id: sw
                        required property int index
                        readonly property var pal: palRoot.palettes[index]
                        readonly property bool selected: palRoot.selectedIndex === index

                        width: 56
                        height: 56 + (palRoot.showLabels ? 20 : 0)

                        Rectangle {
                            id: tile
                            width: 56
                            height: 56
                            radius: sw.selected ? width / 2 : 18
                            color: sw.pal ? sw.pal.surface : palRoot.tileColor
                            border.width: sw.selected ? 2 : 0
                            border.color: sw.pal ? sw.pal.primary : palRoot.accentColor
                            scale: mArea.pressed ? 0.93 : (mArea.containsMouse ? 1.06 : 1.0)

                            Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 200 } }
                            Behavior on border.color { ColorAnimation { duration: 200 } }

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
                                    const c1 = pal ? pal.primary : "" + palRoot.subTextColor
                                    const c2 = pal ? pal.secondary : "" + palRoot.lineColor
                                    const c3 = pal ? pal.tertiary : "" + palRoot.lineColor
                                    const gap = pal ? "" + pal.surface : "" + palRoot.tileColor

                                    function slice(a0, a1, color) {
                                        ctx.beginPath()
                                        ctx.moveTo(r, r)
                                        ctx.arc(r, r, r, a0, a1, false)
                                        ctx.closePath()
                                        ctx.fillStyle = color
                                        ctx.fill()
                                    }

                                    slice(Math.PI, 2 * Math.PI, c1)
                                    slice(Math.PI / 2, Math.PI, c2)
                                    slice(0, Math.PI / 2, c3)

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

                            Canvas {
                                id: palCheckCanvas
                                width: 14
                                height: 14
                                anchors.horizontalCenter: pie.horizontalCenter
                                anchors.verticalCenter: pie.top
                                anchors.verticalCenterOffset: pie.height * 0.26
                                antialiasing: true
                                opacity: sw.selected ? 1 : 0
                                scale: sw.selected ? 1 : 0.4
                                Behavior on opacity { NumberAnimation { duration: 160 } }
                                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.reset()
                                    ctx.strokeStyle = sw.pal ? sw.pal.onPrimary : palRoot.accentTextColor
                                    ctx.lineWidth = 2
                                    ctx.lineCap = "round"
                                    ctx.lineJoin = "round"
                                    ctx.beginPath()
                                    ctx.moveTo(2.5, 7.5)
                                    ctx.lineTo(6, 11)
                                    ctx.lineTo(11.8, 3.5)
                                    ctx.stroke()
                                }
                            }

                            MouseArea {
                                id: mArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: palRoot.applyPalette(sw.index, palRoot.colorMode)
                            }
                        }

                        Text {
                            visible: palRoot.showLabels
                            anchors.top: tile.bottom
                            anchors.topMargin: 6
                            anchors.horizontalCenter: tile.horizontalCenter
                            text: "Color " + (sw.index + 1)
                            font.family: palRoot.fontFamily
                            font.pixelSize: 11
                            color: sw.selected ? palRoot.textColor : palRoot.subTextColor
                            Behavior on color { ColorAnimation { duration: 160 } }
                        }
                    }
                }
            }

            Rectangle {
                id: modePill
                width: parent.width
                height: 38
                radius: height / 2
                color: palRoot.tileColor
                border.width: 1
                border.color: palRoot.lineColor

                Rectangle {
                    width: modePill.width / 2 - 4
                    height: modePill.height - 8
                    y: 4
                    x: palRoot.colorMode === "dark" ? 4 : modePill.width / 2
                    radius: height / 2
                    color: palRoot.accentColor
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
                                font.family: palRoot.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: palRoot.colorMode === modelData.mode ? palRoot.accentTextColor : palRoot.subTextColor
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: palRoot.setMode(modelData.mode)
                            }
                        }
                    }
                }
            }
        }
    }
}
