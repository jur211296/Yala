#!/bin/bash
# stills.sh <es|en> <light|dark> [pieza…]: capturas fijas a pantalla completa → $S/stills/<pieza>-<idioma>-<tema>.png
source "$(dirname "$0")/lib.sh"; L=$1; T=$2; shift 2; ONLY=" $* "
ST=$S/stills; mkdir -p $ST
want() { [ "$ONLY" = "  " ] || [[ "$ONLY" == *" $1 "* ]]; }
cap() { sleep ${2:-0.3}; shot $ST/$1-$L-$T.png; echo "  $1-$L-$T"; }
ajustes() { tapi profile_avatar 2.4; }

if want panel || want bandeja || want bandeja-ia; then
  $(dirname "$0")/launch.sh $L $T realista -uitest-inbox-joined-draft -uitest-inbox-ai-drafts
  want panel && cap panel
  if want bandeja || want bandeja-ia; then
    tap 42 84 2.4; cap bandeja
    tap 255 312 1.6; cap bandeja-ia          # pestaña «De tu IA»
  fi
fi
if want tu-ia || want correo-banco || want apple-pay || want importar; then
  $(dirname "$0")/launch.sh $L $T realista -uitest-conecta-tu-ia-demo -uitest-bank-email
  ajustes
  if want correo-banco; then scrollto profile_bank_email; sleep 2; scrollto profile_bank_email; sleep 1; tapi profile_bank_email 2.4; cap correo-banco; tap 38 100 1.6; fi
  if want importar; then scrollto profile_import; sleep 2; scrollto profile_import; sleep 1; tapi profile_import 2.4; cap importar; tap 38 100 1.6; fi
  if want tu-ia; then scrollto profile_conecta_tu_ia; sleep 2; scrollto profile_conecta_tu_ia; sleep 1; tapi profile_conecta_tu_ia 2.6; swipe 200 660 200 200 1.0 0.5; swipe 200 660 200 200 1.2 0.5; cap tu-ia; tap 38 100 1.6; fi
  if want apple-pay; then scrollto profile_help_tutorials; sleep 2; scrollto profile_help_tutorials; sleep 1; tapi profile_help_tutorials 2.2; swipe 200 660 200 250 1 0.5; swipe 200 660 200 250 1.2 0.5; tapi tutorial_row_applePay 2.6; cap apple-pay; fi
fi
if want compartido || want persona || want grupo; then
  $(dirname "$0")/launch.sh $L $T grupos -uitest-deeplink groups -userName Camila -uitest-seed-compartido-persona
  want compartido && cap compartido
  if want persona; then tapi compartido_chip_personas 1.8; cap persona; tapi compartido_chip_grupos 1.6; fi
  if want grupo; then
    GC=$(python3 $(dirname "$0")/ui.py "|group_card|" | grep -m1 "|group_card|" | sed 's/.*@//'); tap 120 ${GC#*,} 2.4
    tapi group_detail_tab_balances 2.0; cap grupo
  fi
fi
if want yala-ia; then
  # `-uitest-chat-draft` sale traducido; `-uitest-chat-conversation` (pregunta y respuesta) solo existe en español.
  $(dirname "$0")/launch.sh $L $T realista -uitest-ai-consent -uitest-ai-chat-ready -uitest-chat-draft
  tap 351 753 1.4; tap 334 693 3.5; cap yala-ia
fi
if want yala-ia-pregunta && [ "$L" = es ]; then
  $(dirname "$0")/launch.sh $L $T realista -uitest-ai-consent -uitest-ai-chat-ready -uitest-chat-conversation
  tap 351 753 1.4; tap 334 693 3.5; cap yala-ia-pregunta
fi
if want modos; then
  # «Dónde viven tus datos». Ojo: la build Dev pinta debajo una fila «Modo Nube · Auth — Panel DEBUG»: recortar al publicar.
  $(dirname "$0")/launch.sh $L $T realista -uitest-bank-email -uitest-fake-attest-support
  ajustes; scrollto profile_bank_email; sleep 2      # la lista es perezosa: la fila no existe hasta acercarse
  scrollto storage_settings_row; sleep 2; scrollto storage_settings_row; sleep 1
  if [ -n "$(yof storage_settings_row)" ]; then tapi storage_settings_row 2.6; cap modos; else echo "  modos-$L-$T: no aparece la fila"; fi
fi
if want solo-gastos; then $(dirname "$0")/launch.sh $L $T realista -uitest-expenses-only; cap solo-gastos; fi
if want presupuestos; then $(dirname "$0")/launch.sh $L $T realista; tap 202 822 2.4; cap presupuestos; fi
if want voz-foto; then
  $(dirname "$0")/launch.sh $L $T realista -uitest-ai-consent -uitest-voice-result one -uitest-voice-live
  tap 351 753 1.4; tap 157 693 3.2; cap voz-foto
fi
if want nuevo-registro; then
  if [ "$L" = es ]; then P="Almuerzo"; CY=259; else P="Lunch"; CY=221; fi
  $(dirname "$0")/launch.sh $L $T realista
  guion <<G
T 351 753
Z 1.2
T 68 693
Z 1.6
T 201 316
Z 0.5
W $P !res
Z 0.8
T 170 225
Z 0.7
A
Z 0.8
T 170 $CY
Z 0.6
T 236 415
Z 0.4
W 24
Z 1.0
G
  cap nuevo-registro
fi
