#!/bin/bash
# guia-encode.sh <guia>: copias de trabajo a 720 px de ancho de los clips y capturas de una guía → docs/…/video-fuente/guias/<guia>/<tema>/
S=${YALA_CAPTURA_TMP:-/tmp/yala-captura}
D=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/docs/web-renovacion-2026-12/video-fuente/guias/$1
for T in light dark; do
  mkdir -p $D/$T
  for M in $S/guias/$1/$T/*.mov; do
    [ -f "$M" ] || continue; N=$(basename $M .mov); LEN=$(cat ${M%.mov}.len)
    # Buscar un botón por su identificador tarda 2-4 s con la pantalla quieta: ninguna pausa pasa de 1,8 s (`keep`, en
    # fotogramas), el arranque pierde 1 s y la pantalla final se queda 1 s más para leerla.
    ffmpeg -v error -y -i $M -vf "setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=30,fps=30,trim=end=$LEN,mpdecimate=keep=54,setpts=N/30/TB,trim=start=1.0,setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=1.0,fps=24,scale=720:-2:flags=lanczos,format=yuv420p" -an -c:v libx264 -preset veryslow -crf ${CRF:-31} -movflags +faststart $D/$T/$N.mp4
    echo "$1/$T/$N.mp4 $(ffprobe -v error -show_entries format=duration -of csv=p=0 $D/$T/$N.mp4)s $(stat -f%z $D/$T/$N.mp4)"
  done
  for P in $S/guias/$1/$T/*.png; do [ -f "$P" ] || continue; magick $P -resize 720x -quality 80 $D/$T/$(basename $P .png).jpg; done
done
du -sh $D
