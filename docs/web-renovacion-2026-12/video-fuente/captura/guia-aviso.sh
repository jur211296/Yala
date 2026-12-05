#!/bin/bash
# guia-aviso.sh <light|dark>: «Aviso del banco: de la notificación a tu Bandeja», un clip y una captura por paso.
# Los pasos de Atajos se ven en la propia pantalla del banco (Ajustes › Avisos del banco › BCP), que trae los pasos
# para la versión de iOS del teléfono. No se graba Atajos: en el simulador no llega la notificación de un banco.
# El último paso es «Ya lo configuré» y el banco en «Activos · Esperando el primer aviso»: no hay borrador de aviso en
# la semilla y no se inventa.
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/aviso-del-banco/$T; mkdir -p $G; RAW=$G
lanzar $T -uitest-seed realista
# Entra y sale una vez fuera de cámara: la lista de Ajustes queda quieta con la fila a la vista.
tapi profile_avatar 2.4; aj_hasta profile_bank_notices bank_notices_root; tap 38 100 1.8

paso paso1-elegir-banco
sleep 0.8; tapi profile_bank_notices 2.2; tapi bank_notices_bank_bcp 2.6
fin

paso paso2-automatizacion
sleep 0.8; llevar_a bank_notice_guide_step_1 200 1.0; llevar_a bank_notice_guide_step_2 220 2.0
fin

paso paso3-notificacion
sleep 0.8; llevar_a bank_notice_guide_step_3 220 2.4
fin

paso paso4-accion
sleep 0.8; llevar_a bank_notice_guide_step_4 220 2.4
fin

paso paso5-que-leer
sleep 0.8; llevar_a bank_notice_guide_step_5 220 2.6
fin

paso paso6-ya-lo-configure
sleep 0.6; llevar_a bank_notice_confirm_setup 400 0.8; tapi bank_notice_confirm_setup 1.4; tap 38 100 2.4
fin
