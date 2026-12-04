#!/bin/bash
# flow-saldos.sh <es|en> <light|dark>: Compartido → Viaje a Cusco → Saldos → Saldar (sin confirmar)
source "$(dirname "$0")/lib.sh"; L=$1; T=$2
$(dirname "$0")/launch.sh $L $T grupos -uitest-deeplink groups -userName Camila
GC=$(python3 $(dirname "$0")/ui.py "|group_card|" | grep -m1 "|group_card|" | sed 's/.*@//')   # la primera tarjeta: «Viaje a Cusco»
# Pasada previa sin grabar: entra al grupo para medir dónde cae la pestaña Saldos en este idioma, y vuelve.
tap 120 ${GC#*,} 2.2
XY=$(python3 $(dirname "$0")/ui.py "|group_detail_tab_balances|" | grep -m1 "|group_detail_tab_balances|" | sed 's/.*@//')
tapi group_detail_back 1.8
rec_start saldos-$L-$T
guion <<G
Z 1.2
T 120 ${GC#*,}
Z 2.6
T ${XY%,*} ${XY#*,}
Z 1.0
G
# El orden de las filas de «Para quedar a mano» cambia de una visita a otra: se busca la de Ana con la pantalla ya puesta.
AY=$(python3 $(dirname "$0")/ui.py "StaticText|Ana|" | grep -m1 "StaticText|Ana|" | sed 's/.*,//')
SY=$((AY + 43)); MY=$((SY - 50))
guion <<G
T 331 $SY
Z 1.3
T 182 $MY
Z 3.0
G
rec_stop
