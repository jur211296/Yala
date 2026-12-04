#!/bin/bash
# flow-anotar.sh <es|en> <light|dark>: «+» → Manual → nota con !categoría y @cuenta → importe → Guardar
source "$(dirname "$0")/lib.sh"; L=$1; T=$2
# La cuenta principal sale segunda en español («Cuenta Principal») y primera en inglés («Main Account»).
if [ "$L" = es ]; then P1="Almu"; P2="erzo"; CY=259; else P1="Lun"; P2="ch"; CY=221; fi
$(dirname "$0")/launch.sh $L $T realista
rec_start anotar-$L-$T
guion <<G
Z 0.8
T 351 753
Z 1.0
T 68 693
Z 1.3
T 201 316
Z 0.5
W $P1
Z 0.12
W $P2
Z 0.25
W  !
Z 0.5
W r
Z 0.15
W e
Z 0.15
W s
Z 0.6
T 170 225
Z 0.6
A
Z 0.7
T 170 $CY
Z 0.5
T 236 415
Z 0.3
W 2
Z 0.2
W 4
Z 0.6
T 275 790
Z 3.2
G
rec_stop
