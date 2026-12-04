#!/usr/bin/env bash
# Waybar KDE Connect module: shows the first reachable paired phone's battery
# level with a color-coded connection state. Device discovery uses
# kdeconnect-cli; battery is read over the session bus with gdbus (no qdbus /
# qttools dependency). Degrades quietly to an "offline" state when KDE Connect
# is not installed, not running, or no phone is paired/reachable. No jq needed.
set -u

ICON="󰄜"   # nf-md-cellphone
CHG="󱐋"    # nf-md-lightning_bolt

emit() { printf '%s\n' "$1"; }

# JSON-escape a string (quotes, backslashes, newlines).
jesc() {
    local s=$1
    s=${s//\\/\\\\}
    s=${s//\"/\\\"}
    s=${s//$'\n'/\\n}
    printf '%s' "$s"
}

offline() {
    emit "$(printf '{"text":"%s","tooltip":"%s","class":"disconnected"}' \
        "$ICON" "$(jesc "$1")")"
    exit 0
}

command -v kdeconnect-cli >/dev/null 2>&1 || offline 'KDE Connect not installed'

# First reachable + paired device id. `-a` lists available (reachable) devices.
dev=$(kdeconnect-cli -a --id-only 2>/dev/null | head -1)
if [ -z "$dev" ]; then
    # Paired but out of range? Surface the name if we have one.
    name=$(kdeconnect-cli -l 2>/dev/null | grep -oP '(?<=- ).*(?=:)' | head -1)
    offline "${name:-Phone} — unreachable"
fi

name=$(kdeconnect-cli -a --name-only 2>/dev/null | head -1)
[ -n "$name" ] || name="Phone"

# Battery over D-Bus. charge/isCharging are properties (not methods), so read
# them via Properties.Get; gdbus prints e.g. "(<67>,)" / "(<false>,)".
base="/modules/kdeconnect/devices/${dev}/battery"
iface="org.kde.kdeconnect.device.battery"
prop() {
    gdbus call --session --dest org.kde.kdeconnect \
        --object-path "$base" \
        --method org.freedesktop.DBus.Properties.Get "$iface" "$1" 2>/dev/null
}
cap=$(prop charge     | grep -o '[0-9-]\+' | head -1)
chg=$(prop isCharging | grep -o 'true\|false' | head -1)

# No battery plugin / value not yet reported: show connected without a percent.
if [ -z "$cap" ] || [ "$cap" -lt 0 ] 2>/dev/null; then
    emit "$(printf '{"text":"%s","tooltip":"%s","class":"good"}' \
        "$ICON" "$(jesc "${name} — connected")")"
    exit 0
fi

class="good"
if [ "$chg" = "true" ]; then
    class="charging"
    text="${ICON} ${CHG} ${cap}%"
    state="charging"
else
    if   [ "$cap" -le 15 ]; then class="critical"
    elif [ "$cap" -le 30 ]; then class="warning"
    fi
    text="${ICON} ${cap}%"
    state="discharging"
fi

tip="${name}"$'\n'"Battery ${cap}% (${state})"$'\n'"Click to open KDE Connect"

emit "$(printf '{"text":"%s","tooltip":"%s","class":"%s"}' \
    "$(jesc "$text")" "$(jesc "$tip")" "$class")"
