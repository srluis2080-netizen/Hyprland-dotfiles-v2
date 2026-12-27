#!/usr/bin/env bash
state_file="${XDG_RUNTIME_DIR:-/tmp}/qs-notif-state.json"

if [ ! -r "$state_file" ]; then
  printf '{"text":"","alt":"none","class":"none"}\n'
  exit 0
fi

python3 - "$state_file" <<'PY'
import json, sys
try:
    with open(sys.argv[1], "r", encoding="utf-8") as f:
        data = json.load(f)
except Exception:
    data = {}

count = int(data.get("count") or 0)
dnd = bool(data.get("dnd") or False)
inhibited = bool(data.get("inhibited") or False)

if dnd and inhibited:
    alt = "dnd-inhibited-notification" if count > 0 else "dnd-inhibited-none"
elif dnd:
    alt = "dnd-notification" if count > 0 else "dnd-none"
elif inhibited:
    alt = "inhibited-notification" if count > 0 else "inhibited-none"
else:
    alt = "notification" if count > 0 else "none"

text = str(count) if count > 0 else ""
print(json.dumps({"text": text, "alt": alt, "class": alt}))
PY
