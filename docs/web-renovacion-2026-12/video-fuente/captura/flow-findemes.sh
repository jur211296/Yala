#!/bin/bash
# flow-findemes.sh <es|en> <light|dark>: Panel → «Tu salud financiera» → su detalle
source "$(dirname "$0")/lib.sh"; L=$1; T=$2
$(dirname "$0")/launch.sh $L $T realista
rec_start fin-de-mes-$L-$T
guion <<'G'
Z 1.2
T 201 381
Z 2.6
SW 200 640 200 330 0.55
Z 2.0
SW 200 640 200 330 0.55
Z 2.6
G
rec_stop
