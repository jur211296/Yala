#!/bin/bash
# guia-boleta.sh <light|dark>: «Dividir una boleta» paso a paso (español). Un clip y una captura por paso, a resolución
# completa, en $S/guias/boleta/<tema>/pasoN-<nombre>.{mov,png,len}
source "$(dirname "$0")/lib.sh"; L=es; T=$1
G=$S/guias/boleta/$T; mkdir -p $G; RAW=$G
paso() { PASO=$1; rec_start $1; }            # paso <N-nombre> … fin
fin() { rec_stop; shot $G/$PASO.png; }
$(dirname "$0")/launch.sh es $T grupos -uitest-deeplink groups -uitest-ai-consent -uitest-receipt-split boleta -userName Camila
XY=$(python3 $(dirname "$0")/ui.py "|groups_dividir_boleta|" | grep -m1 "|groups_dividir_boleta|" | sed 's/.*@//')
paso paso1-entrada
guion <<G
Z 1.4
T ${XY%,*} ${XY#*,}
Z 2.6
G
fin
paso paso2-foto
guion <<'G'
Z 0.8
T 108 258
Z 3.0
G
fin
paso paso3-entre-quienes
guion <<'G'
Z 0.6
T 180 334
Z 0.7
W Car
Z 0.15
W la
Z 0.5
T 360 334
Z 0.9
W Mar
Z 0.15
W t
I
W n
Z 0.5
T 360 334
Z 0.9
W Ro
Z 0.15
W c
I
W o
Z 0.5
T 360 334
Z 1.8
G
fin
paso paso4-repartir
guion <<'G'
Z 0.8
T 201 806
Z 4.4
SW 200 620 200 300 0.6
Z 2.2
G
fin
paso paso5-reparto
guion <<'G'
Z 0.8
T 201 806
Z 3.4
G
fin
paso paso6-imagen
guion <<'G'
Z 0.8
SW 200 650 200 260 0.6
Z 2.6
G
fin
paso paso7-a-la-bandeja
guion <<'G'
Z 0.8
T 201 813
Z 3.0
G
fin
