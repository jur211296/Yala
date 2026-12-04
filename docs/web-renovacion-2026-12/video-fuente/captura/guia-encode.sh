#!/bin/bash
# guia-encode.sh <guia>: copias de trabajo a 720 px de ancho de los clips y capturas de una guía → docs/…/video-fuente/guias/<guia>/<tema>/
S=${YALA_CAPTURA_TMP:-/tmp/yala-captura}
D=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/docs/web-renovacion-2026-12/video-fuente/guias/$1
for T in light dark; do
  mkdir -p $D/$T
  for M in $S/guias/$1/$T/*.mov; do
    [ -f "$M" ] || continue; N=$(basename $M .mov); LEN=$(cat ${M%.mov}.len)
    SS=$(ffprobe -v error -select_streams v -show_entries frame=pts_time -of csv=p=0 $M | awk 'NR==1{t0=$1} NR>1 && ($1-t0)>0.4 {print ($1-t0)-0.8; exit}')
    SS=$(python3 -c "print(max(0,round(${SS:-0},2)))")
    ffmpeg -v error -y -i $M -vf "setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=30,fps=30,trim=start=$SS:end=$LEN,setpts=PTS-STARTPTS,fps=24,scale=720:-2:flags=lanczos,format=yuv420p" -an -c:v libx264 -preset veryslow -crf ${CRF:-31} -movflags +faststart $D/$T/$N.mp4
    echo "$1/$T/$N.mp4 $(ffprobe -v error -show_entries format=duration -of csv=p=0 $D/$T/$N.mp4)s $(stat -f%z $D/$T/$N.mp4)"
  done
  for P in $S/guias/$1/$T/*.png; do [ -f "$P" ] || continue; magick $P -resize 720x -quality 80 $D/$T/$(basename $P .png).jpg; done
done
du -sh $D
