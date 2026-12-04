#!/usr/bin/env bash
# Genera anillos de progreso con puntas REDONDEADAS (estilo Material You) para eww.
# Uso: gen-rings.sh [carpeta_destino]   (por defecto ~/.config/eww/images/rings)
# Archivos: ring-0.svg ... ring-100.svg (64x64; empiezan arriba y avanzan en sentido horario)

OUT="${1:-$HOME/.config/eww/images/rings}"
mkdir -p "$OUT"

TRACK="#2A2A2A"    # pista
COLOR="#D71921"    # progreso
SIZE=64            # tamano del lienzo
STROKE=7           # grosor (igual que el thickness 7 del circular-progress)

for v in $(seq 0 100); do
  awk -v v="$v" -v size="$SIZE" -v sw="$STROKE" -v track="$TRACK" -v color="$COLOR" 'BEGIN {
    pi = 3.14159265358979
    c  = size / 2
    r  = (size - sw) / 2
    circ = 2 * pi * r
    printf "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 %d %d\" width=\"%d\" height=\"%d\">", size, size, size, size
    printf "<circle cx=\"%g\" cy=\"%g\" r=\"%g\" fill=\"none\" stroke=\"%s\" stroke-width=\"%g\"/>", c, c, r, track, sw
    if (v >= 100) {
      printf "<circle cx=\"%g\" cy=\"%g\" r=\"%g\" fill=\"none\" stroke=\"%s\" stroke-width=\"%g\"/>", c, c, r, color, sw
    } else if (v > 0) {
      printf "<circle cx=\"%g\" cy=\"%g\" r=\"%g\" fill=\"none\" stroke=\"%s\" stroke-width=\"%g\" stroke-linecap=\"round\" stroke-dasharray=\"%.3f %.3f\" transform=\"rotate(-90 %g %g)\"/>", c, c, r, color, sw, circ * v / 100, circ, c, c
    }
    print "</svg>"
  }' > "$OUT/ring-$v.svg"
done
echo "Listo: $(ls "$OUT" | wc -l) archivos en $OUT"
