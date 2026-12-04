#!/usr/bin/env bash
# Bateria del mouse inalambrico (Meetion GW38) en porcentaje; imprime -1 si no se puede leer.
# Uso: mouse-battery.sh [--diag]      (--diag muestra que ve cada fuente, para depurar)
# Fuentes, en orden: sysfs (bateria HID) -> UPower -> BlueZ (bluetoothctl).
# Nota: por el receptor 2.4G la mayoria de mouses NO informan su bateria a Linux;
# en modo Bluetooth o cable depende de que el mouse la reporte.

MOUSE_MATCH="GW38|Meetion"   # texto (regex, sin distinguir mayusculas) que identifica al mouse
MOUSE_MAC=""                 # opcional: MAC fija del mouse (ver con: bluetoothctl devices)
PS_DIR="${PS_DIR:-/sys/class/power_supply}"

MATCH="$MOUSE_MATCH"
[ -n "$MOUSE_MAC" ] && MATCH="$MOUSE_MATCH|$MOUSE_MAC"

is_pct() { [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -le 100 ]; }

# 1) Bateria HID expuesta por el kernel (scope = Device -> perifericos)
from_sysfs() {
  local d name
  for d in "$PS_DIR"/*; do
    [ -r "$d/capacity" ] || continue
    [ "$(cat "$d/scope" 2>/dev/null)" = "Device" ] || continue
    name="$(basename "$d") $(cat "$d/model_name" 2>/dev/null)"
    if grep -qiE "$MATCH" <<< "$name"; then cat "$d/capacity"; return 0; fi
  done
  return 1
}

# 2) UPower (incluye dispositivos cuya ruta dice "mouse")
from_upower() {
  command -v upower >/dev/null 2>&1 || return 1
  local p info pct
  while IFS= read -r p; do
    info=$(upower -i "$p" 2>/dev/null)
    grep -qiE "$MATCH|mouse" <<< "$p $info" || continue
    grep -qiE "$MATCH" <<< "$p $info" || [[ "$p" == *mouse* ]] || continue
    pct=$(awk '/percentage:/ {gsub(/[^0-9]/, "", $2); print $2; exit}' <<< "$info")
    is_pct "$pct" && { echo "$pct"; return 0; }
  done < <(upower -e 2>/dev/null)
  return 1
}

# 3) BlueZ: "Battery Percentage: 0x50 (80)" (solo si el mouse esta conectado por Bluetooth)
from_bluez() {
  command -v bluetoothctl >/dev/null 2>&1 || return 1
  local macs mac info pct
  if [ -n "$MOUSE_MAC" ]; then macs="$MOUSE_MAC"
  else macs=$(bluetoothctl devices 2>/dev/null | awk '{print $2}'); fi
  for mac in $macs; do
    info=$(bluetoothctl info "$mac" 2>/dev/null)
    if [ -z "$MOUSE_MAC" ] && ! grep -qiE "$MOUSE_MATCH" <<< "$info"; then continue; fi
    grep -q 'Connected: yes' <<< "$info" || continue
    pct=$(awk -F '[()]' '/Battery Percentage/ {print $2}' <<< "$info")
    is_pct "$pct" && { echo "$pct"; return 0; }
  done
  return 1
}

main() {
  local f pct
  for f in from_sysfs from_upower from_bluez; do
    pct=$($f) && is_pct "$pct" && { echo "$pct"; return 0; }
  done
  echo -1
}

diag() {
  local d p mac
  echo "== sysfs ($PS_DIR): solo perifericos (scope=Device) =="
  for d in "$PS_DIR"/*; do
    [ "$(cat "$d/scope" 2>/dev/null)" = "Device" ] && \
      echo "  $(basename "$d") | modelo: $(cat "$d/model_name" 2>/dev/null) | capacidad: $(cat "$d/capacity" 2>/dev/null)"
  done
  echo "== upower =="
  if command -v upower >/dev/null 2>&1; then
    while IFS= read -r p; do
      echo "  $p"; upower -i "$p" 2>/dev/null | grep -E 'model|native-path|percentage' | sed 's/^/      /'
    done < <(upower -e 2>/dev/null)
  else echo "  (upower no instalado)"; fi
  echo "== bluetooth =="
  if command -v bluetoothctl >/dev/null 2>&1; then
    for mac in $(bluetoothctl devices 2>/dev/null | awk '{print $2}'); do
      echo "  $mac"; bluetoothctl info "$mac" 2>/dev/null | grep -E 'Name|Connected|Battery' | sed 's/^/      /'
    done
  else echo "  (bluetoothctl no instalado)"; fi
  echo "== coincidencia buscada: $MATCH =="
  echo "== RESULTADO: $(main)   (-1 = no se pudo leer) =="
}

case "${1:-}" in
  --diag) diag ;;
  *) main ;;
esac
