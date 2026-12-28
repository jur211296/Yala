#!/bin/bash
# guia-conecta-tu-ia.sh <light|dark>: «Conecta tu IA», un clip y una captura por paso (español), con Claude.
# Un paso por cada pantalla de la guía de la app (Ajustes › Integraciones › Claude). La cuenta sale de
# `-uitest-conecta-tu-ia-demo`, que da Claude por conectado: por eso el camino hasta la guía va fuera de cámara. No se
# graba la app de otra empresa. La dirección que se ve es la de producción (por eso el esquema Yala, no Yala Dev).
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/conecta-tu-ia/$T; mkdir -p $G; RAW=$G
lanzar $T "${FLAGS_GUIA[@]}" -uitest-conecta-tu-ia-demo
a_integraciones; tapi integraciones_row_claude 1.8; tapi integracion_steps_again 2.4

paso paso1-elegir-ia
sleep 0.8; tapi integracion_guia_choice_chatgpt 1.0; tapi integracion_guia_choice_grok 1.0; tapi integracion_guia_choice_claude 1.6
fin
paso_guia paso2-direccion integracion_guia_fac_copiarDireccionIA
paso_guia paso3-conector
paso_guia paso4-permiso
paso_final paso5-pedir
