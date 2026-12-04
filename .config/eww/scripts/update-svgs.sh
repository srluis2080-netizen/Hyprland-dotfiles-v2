#!/usr/bin/env bash
set -euo pipefail

ENV_FILE="$HOME/.config/eww/scripts/svg-colors.env"
BASE_DIR="$HOME/.config/eww/svg-base/home/$USER/.config/eww"
TARGET_DIR="$HOME/.config/eww"

if [ -f "$ENV_FILE" ]; then
  # shellcheck disable=SC1090
  source "$ENV_FILE"
fi

SVG_BLACK="${SVG_BLACK:-#000000}"
SVG_SURFACE="${SVG_SURFACE:-#0e0e0e}"
SVG_TILE="${SVG_TILE:-#1a1a1a}"
SVG_LINE="${SVG_LINE:-#2a2a2a}"
SVG_MUTE="${SVG_MUTE:-#4a4a4a}"
SVG_GREY="${SVG_GREY:-#8c8c8c}"
SVG_WHITE="${SVG_WHITE:-#f2f2f2}"
SVG_ACCENT="${SVG_ACCENT:-#d71921}"

python3 - "$BASE_DIR" "$TARGET_DIR" \
  "$SVG_BLACK" "$SVG_SURFACE" "$SVG_TILE" "$SVG_LINE" \
  "$SVG_MUTE" "$SVG_GREY" "$SVG_WHITE" "$SVG_ACCENT" << 'PYEOF'
import os, re, shutil, sys

base_dir, target_dir = sys.argv[1], sys.argv[2]
black, surface, tile, line, mute, grey, white, accent = sys.argv[3:11]

replacements = {
    "#000000": black,
    "#0e0e0e": surface,
    "#1a1a1a": tile,
    "#2a2a2a": line,
    "#4a4a4a": mute,
    "#8c8c8c": grey,
    "#f2f2f2": white,
    "#d71921": accent,
    "#1a1110": tile,
    "#271d1c": line,
    "#f1dedc": white,
    "#ffb4a9": accent,
}

pattern = re.compile("|".join(re.escape(k) for k in replacements), re.IGNORECASE)

for root, _, files in os.walk(base_dir):
    for name in files:
        if not name.endswith(".svg"):
            continue
        src = os.path.join(root, name)
        rel = os.path.relpath(src, base_dir)
        dst = os.path.join(target_dir, rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(src, dst)

        with open(dst, "r", encoding="utf-8", errors="ignore") as f:
            content = f.read()

        new_content = pattern.sub(lambda m: replacements[m.group(0).lower()], content)

        with open(dst, "w", encoding="utf-8") as f:
            f.write(new_content)
PYEOF