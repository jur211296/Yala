#!/bin/bash
# guia-bandeja.sh <light|dark>: «La Bandeja: revisar y guardar» paso a paso (español). Un clip y una captura por paso.
source "$(dirname "$0")/lib.sh"; source "$(dirname "$0")/lib-video-guias.sh"; L=es; T=$1
G=$S/guias/bandeja/$T; mkdir -p $G; RAW=$G
lanzar $T -uitest-seed realista -uitest-inbox-joined-draft -uitest-inbox-ai-drafts
paso paso1-abrir
guion <<'G'
Z 1.4
T 42 84
Z 3.0
G
fin
paso paso2-revisar
guion <<'G'
Z 0.8
T 180 533
Z 3.0
G
fin
paso paso3-categoria
guion <<'G'
Z 0.8
T 201 446
Z 2.4
T 153 541
Z 2.6
G
fin
paso paso4-guardar
guion <<'G'
Z 0.8
T 293 790
Z 3.4
G
fin
paso paso5-guardar-los-listos
guion <<'G'
Z 0.8
T 301 783
Z 2.6
T 201 806
Z 1.6
T 275 507
Z 6.0
G
fin
