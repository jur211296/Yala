#!/bin/bash
# encode.sh <nombre> [inicio_s] [fin_s] [velocidad] [poster_s]  → mp4 + webm + póster webp en Web/public/media/v4
S=${YALA_CAPTURA_TMP:-/tmp/yala-captura}
OUT=${OUT:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/Web/public/media/v4}
N=$1; SS=${2:-auto}; LEN=$(cat $S/raw/$N.len); TO=${3:-$LEN}; SP=${4:-1}; PS=${5:-0.2}
# «auto»: simctl solo escribe un fotograma cuando cambia la pantalla, así que el segundo fotograma es el primer toque.
if [ "$SS" = auto ]; then
  SS=$(ffprobe -v error -select_streams v -show_entries frame=pts_time -of csv=p=0 $S/raw/$N.mov | awk 'NR==1{t0=$1} NR>1 && ($1-t0)>0.4 {print ($1-t0)-0.9; exit}')
  SS=$(python3 -c "print(max(0,round(${SS:-0},2)))")
fi
VF="setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=30,fps=30,trim=start=$SS:end=$TO,setpts=(PTS-STARTPTS)/$SP,fps=${FPS:-30},scale=450:-2:flags=lanczos,format=yuv420p"
ffmpeg -v error -y -i $S/raw/$N.mov -vf "$VF" -an -c:v libx264 -preset veryslow -crf ${CRF:-27} -profile:v high -movflags +faststart $OUT/$N.mp4
ffmpeg -v error -y -i $S/raw/$N.mov -vf "$VF" -an -c:v libvpx-vp9 -b:v 0 -crf ${VCRF:-37} -row-mt 1 -deadline good -cpu-used 2 $OUT/$N.webm
ffmpeg -v error -y -ss $PS -i $OUT/$N.mp4 -frames:v 1 $S/raw/$N-poster.png && magick $S/raw/$N-poster.png -quality 80 $OUT/$N-poster.webp
echo "$N: $(ffprobe -v error -show_entries format=duration -of csv=p=0 $OUT/$N.mp4)s mp4=$(stat -f%z $OUT/$N.mp4) webm=$(stat -f%z $OUT/$N.webm) poster=$(stat -f%z $OUT/$N-poster.webp)"
