#!/bin/bash
# flow-boleta.sh <es|en> <light|dark>: Dividir una boleta sin grupo. Graba desde «¿Entre quiénes?» ya con los nombres.
source "$(dirname "$0")/lib.sh"; L=$1; T=$2
$(dirname "$0")/launch.sh $L $T grupos -uitest-deeplink groups -uitest-ai-consent -uitest-receipt-split boleta -userName Camila
tapi groups_dividir_boleta 2
guion <<'G'
T 108 258
Z 2.5
T 180 334
Z 0.8
W Carla
Z 0.4
T 360 334
Z 0.9
W Mart
I
W n
Z 0.4
T 360 334
Z 0.9
W Roc
I
W o
Z 0.4
T 360 334
Z 1.2
G
rec_start boleta-$L-$T
guion <<'G'
Z 1.2
T 201 806
Z 4.2
SW 200 620 200 300 0.9
Z 1.6
T 201 806
Z 3.0
SW 200 650 200 260 0.9
Z 2.4
G
rec_stop
