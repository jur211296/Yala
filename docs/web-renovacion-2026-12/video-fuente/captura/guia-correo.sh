#!/bin/bash
# guia-correo.sh <light|dark>: «Correo del banco por reenvío» — solo capturas (los pasos 2 a 4 ocurren en Gmail, fuera de la app).
source "$(dirname "$0")/lib.sh"; L=es; T=$1
G=$S/guias/correo-banco/$T; mkdir -p $G
$(dirname "$0")/launch.sh es $T realista -uitest-bank-email -uitest-inbox-joined-draft
tapi profile_avatar 2.4
scrollto profile_bank_email; sleep 2; scrollto profile_bank_email; sleep 1
shot $G/paso1-ajustes.png
tapi profile_bank_email 2.6; shot $G/paso2-tu-direccion.png
tap 201 510 2.4; shot $G/paso3-guia-gmail.png           # Gmail
tap 180 460 2.2; shot $G/paso4-gmail-paso-2.png         # «Copiar dirección» → paso 2 de 5
