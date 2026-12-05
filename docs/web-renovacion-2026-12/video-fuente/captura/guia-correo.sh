#!/bin/bash
# guia-correo.sh <light|dark>: «Correo del banco por reenvío», un clip y una captura por paso (español).
# Los pasos que pasan en Gmail se ven con la guía de Gmail que trae la app; el código de Gmail es el de la semilla
# (`-uitest-bank-email-gmail-code`) y el permiso de notificaciones va como ya concedido, para que su aviso no tape el
# último paso. «Abrir Gmail» se toca fuera de cámara: abre Safari y la app se relanza sin reset.
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/correo-banco/$T; mkdir -p $G; RAW=$G
FLAGS=(-uitest-seed realista -uitest-bank-email -uitest-bank-email-gmail-code -uitest-bank-email-notify-granted -uitest-inbox-joined-draft)
lanzar $T "${FLAGS[@]}"
# Entra y sale una vez fuera de cámara: la lista queda quieta con la fila a la vista (tocar tras desplazar falla a veces).
tapi profile_avatar 2.4; aj_hasta profile_bank_email bank_email_copy; tap 38 100 1.8

paso paso1-ajustes
sleep 1.2; tapi profile_bank_email 3.0
fin

paso paso2-tu-direccion
sleep 1.0; tapi bank_email_copy 2.4
fin

paso paso3-guia-gmail
sleep 1.0; tapi bank_email_provider_gmail 3.2
fin

# Fuera de cámara: «Copiar dirección» de la guía (paso 1) y «Abrir Gmail» (paso 2), y vuelta a la app.
tapi step_guide_action 2.2; scrollto step_guide_action; sleep 1.5; tapi step_guide_action 3
relanzar $T "${FLAGS[@]}"
tapi profile_avatar 2.4; aj_hasta profile_bank_email bank_email_copy; tapi bank_email_provider_gmail 2.8

paso paso4-confirmar
sleep 0.6; swipe 200 640 200 360 1.4 0.7; tapi step_guide_secondary_action 2.0
fin

paso paso5-filtro
sleep 0.6; swipe 200 700 200 260 1.6 0.8; tapi step_guide_action 2.2
fin

# Fuera de cámara: de la guía al Panel.
tap 38 100 1.2; tap 38 100 1.2; tap 362 100 2

paso paso6-bandeja
guion <<'G'
Z 0.6
T 42 84
Z 2.0
T 201 573
Z 2.8
G
fin
