#!/usr/bin/env bash
# Hook `Stop` de `.claude/settings.json`: al terminar un turno, guarda en GitHub los commits sin subir.
#
#   bash qa/scripts/stop-subir-rama.sh
#
# NO SUBE SI LA RAMA TIENE UN PR EN AUTO-MERGE (2026-12-24, ticket stop-hook-pushes-branches-before-the-tests).
# El hook corre en cada turno, no al cerrar: con el auto-merge puesto, un commit a medias entraba en la rama de
# trabajo en cuanto pasara el CI, sin las pruebas locales (las de interfaz solo corren ahí y en la nocturna).
# Pasó el 23-dic con el PR 1674. Ahí la rama la sube la sesión, con el turno de merge, cuando sus pruebas pasan.
#
# Todo lo demás sigue igual: una rama nueva, o con un PR sin auto-merge, se sube al terminar el turno.
#
# Se pregunta con `gh pr list --head`, no con `gh pr view`: sin argumento, `gh pr view` mira la rama que se SIGUE,
# y las de `lanzar-sesion` nacen siguiendo a `origin/2.4`; y un PR ya cerrado de la misma rama saldría también.
# Si GitHub no contesta, no sube y lo dice: el commit sigue en local y el siguiente turno lo reintenta.
#
# Nunca frena el cierre del turno: siempre sale 0. `GH` cambia el binario (banco: stop-subir-rama-test.sh).
set -uo pipefail

GH="${GH:-gh}"
avisa() { printf '{"systemMessage": "%s"}\n' "$1"; exit 0; }

pendientes="$(git rev-list --count '@{u}..HEAD' 2>/dev/null)" || exit 0   # sin rama que seguir, nada
[ "$pendientes" -gt 0 ] || exit 0
rama="$(git symbolic-ref --quiet --short HEAD)" || exit 0
# Las ramas de `lanzar-sesion` siguen a `origin/2.4`, así que «sin subir» se mira también contra su propia copia.
git merge-base --is-ancestor HEAD "refs/remotes/origin/$rama" 2>/dev/null && exit 0

if ! prs="$("$GH" pr list --head "$rama" --state open --json number,autoMergeRequest,isCrossRepository \
     --jq '[.[] | select(.autoMergeRequest != null and (.isCrossRepository | not)) | .number] | join(", ")' 2>/dev/null)"; then
  avisa "No subí la rama $rama: GitHub no dijo si tiene un PR en auto-merge. Los commits siguen en local."
fi
if [ -n "$prs" ]; then
  avisa "No subí la rama $rama: su PR $prs está en auto-merge y entraría sin las pruebas locales. Súbela tú cuando pasen."
fi
git push origin HEAD 2>&1 || true
exit 0
