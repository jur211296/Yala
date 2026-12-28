#!/bin/bash
# guia-aviso.sh <light|dark>: «Avisos de apps: de la notificación a tu Bandeja», un clip y una captura por paso.
# Un paso por cada pantalla de la guía de la app (Ajustes › Integraciones › Avisos de apps › Empezar), con Yape. No se
# graba Atajos: en el simulador no llega la notificación de otra app. El gasto que llega es el de ejemplo de la app.
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/aviso-del-banco/$T; mkdir -p $G; RAW=$G
lanzar $T "${FLAGS_GUIA[@]}"; a_integraciones

paso paso1-elegir-app
sleep 0.8; tapi integraciones_row_avisos 1.8; tapi integracion_start 2.6
fin
paso_guia paso2-previsualizacion
paso_guia paso3-mas
paso_guia paso4-notificacion
paso_guia paso5-app-del-aviso
paso_guia paso6-accion integracion_guia_fac_copiarYala
paso_guia paso7-que-leer
paso_guia paso8-que-app-es
paso_final paso9-probar
