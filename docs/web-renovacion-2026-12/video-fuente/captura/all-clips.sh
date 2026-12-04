#!/bin/bash
# all-clips.sh: los cinco clips en las cuatro variantes
cd "$(dirname "$0")"
for L in es en; do for T in light dark; do for f in ${FLOWS:-hero boleta anotar findemes saldos}; do ./flow-$f.sh $L $T; done; done; done
