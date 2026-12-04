#!/bin/bash
# stills-encode.sh: capturas fijas a .webp de 660 px de ancho → Web/public/media/v4
S=${YALA_CAPTURA_TMP:-/tmp/yala-captura}
O=${OUT:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/Web/public/media/v4}
for P in $S/stills/*.png; do cwebp -quiet -q ${Q:-78} -resize 660 0 $P -o $O/$(basename $P .png).webp; done
