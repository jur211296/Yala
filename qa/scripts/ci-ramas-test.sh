#!/bin/bash
# Prueba qué ramas vigila el `push` de `.github/workflows/qa.yml` y, con `--rulesets`, que cada
# rama de integración tenga en GitHub un ruleset que exija los mismos checks que `2.3`.
#
# Por qué existe (2026-12-02, lote de ramas de la 2.4): al abrir `2.3.1` y `2.4` el push solo
# vigilaba `2.3` y `1.0`, y no había ruleset para ellas. Sin push no se guarda la caché de
# compilación que leen sus PR; sin ruleset, el auto-merge entra sin esperar `tests` ni
# `coverage-index`. Las dos cosas fallan en silencio: el PR sale verde igual.
#
# No copia la lista: la EXTRAE del workflow. La lista esperada vive aquí y se cambia a
# propósito al abrir o retirar una rama (`docs/FLUJO-RAMAS-Y-HOTFIX.md`).
#
#   bash qa/scripts/ci-ramas-test.sh              # solo el workflow (lo corre el CI)
#   bash qa/scripts/ci-ramas-test.sh --rulesets   # además los rulesets (necesita `gh` con acceso admin)

set -uo pipefail
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)" || exit 1

WF=".github/workflows/qa.yml"
[ -f "$WF" ] || { echo "no encuentro $WF"; exit 1; }

# Ramas que deben disparar el CI en push. `1.0` es producción; las demás, de integración. `2.3` salió
# el 2026-12-04: publicada, cerrada en `1.0` y borrada.
ESPERADAS=("2.3.1" "2.4" "1.0")
# Ramas de integración que deben exigir los mismos checks que `1.0` antes de mergear.
CON_RULESET=("2.3.1" "2.4")
CHECKS_EXIGIDOS=("tests" "coverage-index" "gateway")

fallos=0
ok()  { echo "  ok   $1"; }
mal() { echo "  MAL  $1"; fallos=$((fallos + 1)); }

# La línea `branches:` que sigue a `  push:` en el bloque `on:`.
linea=$(awk '/^  push:$/ {p=1; next} p && /^ *branches:/ {print; exit} p && /^  [a-z_]+:/ {exit}' "$WF")
[ -n "$linea" ] || { echo "no pude extraer on.push.branches de $WF"; exit 1; }
ramas=$(echo "$linea" | sed 's/.*\[//; s/\].*//; s/[" ]//g' | tr ',' '\n')

echo "push de qa.yml: $(echo "$ramas" | tr '\n' ' ')"
for r in "${ESPERADAS[@]}"; do
    if echo "$ramas" | grep -qx -- "$r"; then ok "push vigila $r"; else mal "push NO vigila $r"; fi
done
while read -r r; do
    [ -z "$r" ] && continue
    printf '%s\n' "${ESPERADAS[@]}" | grep -qx -- "$r" || mal "push vigila $r, que no está en la lista esperada"
done <<< "$ramas"

# `pull_request` sin filtro de ramas: cubre los PR contra cualquier base.
pr=$(awk '/^  pull_request:/ {print; getline; print; exit}' "$WF")
if echo "$pr" | grep -q "branches"; then mal "pull_request tiene filtro de ramas: los PR contra 2.3.1 o 2.4 podrían quedar sin CI"; else ok "pull_request sin filtro de ramas"; fi

if [ "${1:-}" = "--rulesets" ]; then
    command -v gh >/dev/null || { echo "falta gh"; exit 1; }
    ids=$(gh api "repos/{owner}/{repo}/rulesets" --jq '.[] | select(.target == "branch" and .enforcement == "active") | .id') \
        || { echo "la API de rulesets no respondió"; exit 1; }
    for r in "${CON_RULESET[@]}"; do
        encontrado=""
        for id in $ids; do
            json=$(gh api "repos/{owner}/{repo}/rulesets/$id") || continue
            if echo "$json" | jq -e --arg ref "refs/heads/$r" '.conditions.ref_name.include | index($ref)' >/dev/null; then
                checks=$(echo "$json" | jq -r '.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context')
                falta=""
                for c in "${CHECKS_EXIGIDOS[@]}"; do echo "$checks" | grep -qx -- "$c" || falta="$falta $c"; done
                [ -z "$falta" ] && encontrado="$id"
            fi
        done
        if [ -n "$encontrado" ]; then ok "ruleset de $r exige ${CHECKS_EXIGIDOS[*]}"; else mal "ningún ruleset activo de $r exige ${CHECKS_EXIGIDOS[*]}"; fi
    done
fi

if [ "$fallos" -gt 0 ]; then echo "$fallos fallo(s)"; exit 1; fi
echo "todo en verde"
