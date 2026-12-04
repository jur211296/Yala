#!/bin/bash
# encode-all.sh: codifica los cinco clips × cuatro variantes con el mismo recorte y velocidad por pieza
cd "$(dirname "$0")"; S=${YALA_CAPTURA_TMP:-/tmp/yala-captura}
enc() { # pieza inicio recorte_final velocidad
  for L in es en; do for T in light dark; do
    N=$1-$L-$T; [ -f $S/raw/$N.mov ] || { echo "falta $N"; continue; }
    LEN=$(cat $S/raw/$N.len); END=$(python3 -c "print(round($LEN-$3,2))")
    ./encode.sh $N $2 $END $4
  done; done
}
enc hero-bandeja auto 0.1 1.35
enc boleta auto 0.1 1.7
enc anotar auto 0.1 1.8
enc fin-de-mes auto 0.1 1.25
enc saldos auto 0.1 1.2
