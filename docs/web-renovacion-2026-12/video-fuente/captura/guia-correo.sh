#!/bin/bash
# guia-correo.sh <light|dark>: «Correos por reenvío», un clip y una captura por paso (español), con Gmail.
# Un paso por cada pantalla de la guía de la app (Ajustes › Integraciones › Correos › Empezar). La dirección y el enlace
# de Gmail son los de la semilla, y el permiso de notificaciones va como ya concedido para que su aviso no tape el final.
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/correo-banco/$T; mkdir -p $G; RAW=$G
lanzar $T "${FLAGS_GUIA[@]}" -uitest-bank-email -uitest-bank-email-gmail-link -uitest-bank-email-notify-granted
a_integraciones

paso paso1-remitentes
sleep 0.8; tapi integraciones_row_correos 1.8; tapi integracion_start 2.6
fin
paso_guia paso2-correo
paso_guia paso3-direccion integracion_guia_fac_copiarDireccionCorreo
paso_guia paso4-escritorio
paso_guia paso5-reenvio
paso_guia paso6-confirmar
paso_guia paso7-filtro
paso_final paso8-probar
