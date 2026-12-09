#!/bin/bash
# guia-conecta-tu-ia.sh <light|dark>: «Conecta tu IA», un clip y una captura por paso (español).
# Ajustes › Tu IA con el conector de mentira de `-uitest-conecta-tu-ia-demo` (Claude y ChatGPT conectados, sin red) y la
# Bandeja con los dos borradores sembrados como apuntados por una IA (`-uitest-inbox-ai-drafts`). Los pasos que pasan
# en Claude, ChatGPT o Grok se ven con las instrucciones que la pantalla trae para cada uno: no se graba la app de otra
# empresa ni se inicia sesión en ella. La dirección que se ve es la de producción (por eso el esquema Yala, no Yala Dev).
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/conecta-tu-ia/$T; mkdir -p $G; RAW=$G
lanzar $T -uitest-seed realista -uitest-conecta-tu-ia-demo -uitest-inbox-ai-drafts
# Entra y sale una vez fuera de cámara: la lista de Ajustes queda quieta con la fila a la vista.
tapi profile_avatar 2.4; aj_hasta profile_conecta_tu_ia conecta_ia_copy; tap 38 100 1.8

paso paso1-abrir
sleep 0.8; tapi profile_conecta_tu_ia 3.0
fin

paso paso2-copiar
sleep 0.8; tapi conecta_ia_copy 2.4
fin

# Las pestañas de «Cómo conectarla»: ChatGPT, Grok y de vuelta a Claude.
paso paso3-anadir
guion <<'G'
Z 0.8
T 200 380
Z 1.8
T 312 380
Z 1.8
T 90 380
Z 2.2
G
fin

paso paso4-conectar
sleep 0.8; llevar_a conecta_ia_disconnect_demoClaude01 520 2.6
fin

# Fuera de cámara: de Tu IA al Panel.
tap 38 100 1.2; tap 362 100 2

paso paso5-pedir
sleep 0.6; tapi panel_inbox_button 2.0; tapi inbox_filter_fromAI 1.8; tapi "inbox_draft_row_Almuerzo equipo" 3.0
fin
