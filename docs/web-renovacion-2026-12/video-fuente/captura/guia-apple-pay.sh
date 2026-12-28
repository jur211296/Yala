#!/bin/bash
# guia-apple-pay.sh <light|dark>: «Apple Pay: que el pago llegue solo», un clip y una captura por paso (español).
# Un paso por cada pantalla de la guía de la app (Ajustes › Integraciones › Apple Pay › Empezar). No se graba Atajos: en
# el simulador no se puede comprobar que un pago dispare la automatización. El gasto que llega es el de ejemplo de la app.
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/apple-pay/$T; mkdir -p $G; RAW=$G
lanzar $T "${FLAGS_GUIA[@]}"; a_integraciones

paso paso1-mas
sleep 0.8; tapi integraciones_row_applePay 1.8; tapi integracion_start 2.6
fin
paso_guia paso2-cartera
paso_guia paso3-accion integracion_guia_fac_copiarYala
paso_guia paso4-monto
paso_guia paso5-comercio
paso_guia paso6-tarjeta
paso_final paso7-probar
