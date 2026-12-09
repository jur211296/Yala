#!/bin/bash
# guia-apple-pay.sh <light|dark>: «Apple Pay: que el pago llegue solo», un clip y una captura por paso (español).
# Los pasos de Atajos se ven con la guía que trae la app (Ajustes › Tutoriales › Registrar con Apple Pay): cada paso
# y su imagen de «Lo que vas a ver». No se graba Atajos: en iOS 27 ya no se ve como esos pasos y en el simulador no se
# puede comprobar que un pago dispare la automatización. «Abrir Atajos» (paso 1) se toca fuera de cámara.
# El último paso es la Bandeja con el borrador sembrado de Starbucks, llegado por Apple Pay.
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/apple-pay/$T; mkdir -p $G; RAW=$G
FLAGS=(-uitest-seed realista -uitest-inbox-joined-draft)
a_tutoriales() { tapi profile_avatar 2.4; aj_hasta profile_help_tutorials tutorial_row_createTags
  swipe 200 750 200 250 1.5 0.8; quieto tutorial_row_applePay; }
a_la_imagen() { swipe 200 720 200 300 1.6 1.0; }
# Sube hasta el botón del paso activo. Nunca un tirón hacia abajo con la lista arriba: cierra la hoja.
arriba() { scrollto step_guide_action; quieto step_guide_action; }

lanzar $T "${FLAGS[@]}"
a_tutoriales

paso paso1-abrir
sleep 1.0; tapi tutorial_row_applePay 2.4; a_la_imagen; sleep 1.0
fin

# Fuera de cámara: «Abrir Atajos» abre la app y la guía pasa al paso 2; se vuelve a Yala relanzando (sin reset).
arriba; tapi step_guide_action 3
relanzar $T "${FLAGS[@]}"
a_tutoriales; tapi tutorial_row_applePay 2.6

paso paso2-automatizacion
sleep 1.0; a_la_imagen; sleep 1.0
fin

for P in paso3-atajo-de-yala paso4-parametros paso5-tarjeta; do
  arriba
  paso $P
  sleep 0.8; tapi step_guide_action 2.0; a_la_imagen; sleep 1.0
  fin
done

# Fuera de cámara: el último «Hecho» y de la guía al Panel.
arriba; tapi step_guide_action 2; tap 38 100 1.2; tap 38 100 1.2; tap 362 100 2

paso paso6-bandeja
guion <<'G'
Z 0.6
T 42 84
Z 2.0
T 201 573
Z 2.8
G
fin
