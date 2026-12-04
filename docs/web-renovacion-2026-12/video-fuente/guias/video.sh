#!/bin/bash
# Monta el video de una guía a partir de los clips por paso (paso<n>-*.mp4) de <carpeta>/<tema>/.
#
#   bash docs/web-renovacion-2026-12/video-fuente/guias/video.sh <carpeta de la guía> <nombre de salida>
#   p. ej.  video.sh boleta dividir-una-boleta   →  Web/public/guias/dividir-una-boleta-es-{dark,light}.{mp4,webm} y su póster
#
# Cada paso lleva arriba, donde va la isla del iPhone, una pastilla negra con «n/total»: es lo único horneado en el
# video, y no tiene idioma. El texto de cada paso vive en la página (Web/src/content/guides.ts).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); SRC="$HERE/$1"; NAME=$2
OUT=$(cd "$HERE/../../../../Web/public" && pwd)/guias; mkdir -p "$OUT"
TMP=$(mktemp -d); FONT=/System/Library/Fonts/SFNSRounded.ttf
for TEMA in dark light; do
  CLIPS=("$SRC/$TEMA"/paso*.mp4); N=${#CLIPS[@]}; : > "$TMP/lista.txt"; I=0
  for C in $(printf '%s\n' "${CLIPS[@]}" | sort -V); do
    I=$((I + 1))
    magick -size 132x40 xc:none -fill black -draw "roundrectangle 0,0 131,39 20,20" -fill white -font "$FONT" -pointsize 21 -gravity center -annotate +0+0 "$I/$N" "$TMP/pastilla.png"
    # Cada paso se queda quieto 0,9 s al final para que dé tiempo a leerlo.
    ffmpeg -v error -y -i "$C" -i "$TMP/pastilla.png" -filter_complex "[0:v]scale=450:978:flags=lanczos,fps=30,tpad=stop_mode=clone:stop_duration=0.9[v];[v][1:v]overlay=(W-w)/2:13,format=yuv420p[o]" -map "[o]" -an -c:v libx264 -preset slow -crf 20 "$TMP/p$I.mp4"
    echo "file '$TMP/p$I.mp4'" >> "$TMP/lista.txt"
  done
  ffmpeg -v error -y -f concat -safe 0 -i "$TMP/lista.txt" -an -c:v libx264 -preset slow -crf 29 -pix_fmt yuv420p -movflags +faststart "$OUT/$NAME-es-$TEMA.mp4"
  ffmpeg -v error -y -i "$OUT/$NAME-es-$TEMA.mp4" -an -c:v libvpx-vp9 -crf 38 -b:v 0 -row-mt 1 "$OUT/$NAME-es-$TEMA.webm"
  ffmpeg -v error -y -ss 0.5 -i "$OUT/$NAME-es-$TEMA.mp4" -frames:v 1 "$TMP/poster.png" && magick "$TMP/poster.png" -quality 80 "$OUT/$NAME-es-$TEMA-poster.webp"
  echo "$NAME-es-$TEMA: $(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/$NAME-es-$TEMA.mp4") s · mp4 $(du -k "$OUT/$NAME-es-$TEMA.mp4" | cut -f1) KB · webm $(du -k "$OUT/$NAME-es-$TEMA.webm" | cut -f1) KB"
done
