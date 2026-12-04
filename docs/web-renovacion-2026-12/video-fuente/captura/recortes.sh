#!/bin/bash
# Recortes de «Un día con Yala»: un trozo real de la app por parada, sacado de las grabaciones crudas de los clips.
#
#   bash docs/web-renovacion-2026-12/video-fuente/captura/recortes.sh <carpeta con los .mov crudos> [variante …]
#
# Cada recorte: grabación, fracción del clip (0-1), y0 del recorte en puntos de pantalla (402 de ancho) → 660×440 webp
# en Web/public/media/v4/dia-<parada>-<idioma>-<tema>.webp. Las fracciones se pueden corregir por variante con
# FRAC_<parada>_<idioma>_<tema>=0.xx en el entorno, si un clip regrabado cambia de ritmo.
set -u
RAW=${1:?carpeta de crudos}; shift
HERE=$(cd "$(dirname "$0")" && pwd); OUT=$(cd "$HERE/../../../../Web/public/media/v4" && pwd)
VARIANTES=("$@"); [ ${#VARIANTES[@]} -eq 0 ] && VARIANTES=(es-dark es-light en-dark en-light)
# parada | grabación | fracción | y0 (pt)
RECORTES="
cafe|hero-bandeja|0.30|440
almuerzo|anotar|0.995|168
compras|fin-de-mes|0.12|380
cena|boleta|0.995|262
mes|fin-de-mes|0.12|52
"
for V in "${VARIANTES[@]}"; do
  for L in $RECORTES; do
    IFS='|' read -r P G F Y <<< "$L"
    VAR="FRAC_${P}_${V//-/_}"; F=${!VAR:-$F}
    MOV="$RAW/$G-$V.mov"; [ -f "$MOV" ] || { echo "falta $MOV"; continue; }
    N=$(ffprobe -v error -count_packets -select_streams v:0 -show_entries stream=nb_read_packets -of csv=p=0 "$MOV")
    I=$(python3 -c "print(max(0, min($N - 2, int($N * $F))))")
    # 1206 px de ancho = 402 pt → ×3. El recorte es 1206×804 (3:2) y baja a 660×440.
    ffmpeg -v error -y -i "$MOV" -vf "select=eq(n\,$I),crop=1206:804:0:$((Y * 3)),scale=660:440:flags=lanczos" -frames:v 1 "/tmp/recorte-$$.png" \
      && magick "/tmp/recorte-$$.png" -quality 82 "$OUT/dia-$P-$V.webp" && echo "dia-$P-$V.webp (fotograma $I de $N)"
  done
done
rm -f "/tmp/recorte-$$.png"
