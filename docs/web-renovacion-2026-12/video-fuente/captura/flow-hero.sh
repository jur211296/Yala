#!/bin/bash
# flow-hero.sh <es|en> <light|dark>: Panel → Bandeja → «Guardar los 2 listos» → guardados
source "$(dirname "$0")/lib.sh"; L=$1; T=$2
$(dirname "$0")/launch.sh $L $T realista -uitest-inbox-joined-draft -uitest-inbox-ai-drafts
rec_start hero-bandeja-$L-$T
guion <<'G'
Z 1.0
T 42 84
Z 2.6
T 201 359
Z 1.4
T 275 507
Z 7.5
G
rec_stop
