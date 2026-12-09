#!/usr/bin/env bash
# Dice contra qué rama de integración se compara la rama actual: la base real del lote, no `2.3` a
# ciegas (2026-12-03, lote D de hallazgos de 2.3.1). Una sola fuente para el `/gate`,
# `interfaz-de-lo-tocado.py` y `checklist-elegir.py`.
#
#   bash qa/scripts/base-de-la-rama.sh               # imprime p. ej. `origin/2.3.1`
#   bash qa/scripts/base-de-la-rama.sh --explicar    # además, por stderr, cómo lo eligió
#
# POR QUÉ. Desde el 2-dic hay tres ramas de integración vivas (`2.3`, congelada mientras Apple la
# revisa; `2.3.1`; `2.4`). Los scripts del gate comparaban siempre con `origin/2.3`: en un lote de
# 2.3.1 contaban como propios los commits de 2.3.1 que 2.3 no tiene (16 en el caso visto), elegían
# interfaz y revisor por ellos, y leían las reglas de la rama equivocada.
#
# CÓMO ELIGE, por orden:
#   1. `BASE_RAMA` si está puesta (a mano, o la sesión que ya sabe su base).
#   2. `GITHUB_BASE_REF` (el CI de un PR): `origin/<esa rama>`.
#   3. De las ramas de versión de `origin` (`origin/N.N`, `origin/N.N.N`), la más cercana a HEAD:
#      la que deja menos commits propios (`rama..HEAD`) y, a igualdad, menos commits ajenos
#      (`HEAD..rama`). Así gana `2.3.1` frente a `2.3` (que no tiene los de 2.3.1) y frente a `2.4`
#      (que los tiene, pero trae además los suyos).
#   4. Sin ninguna: `origin/HEAD`, con aviso.
# Sale 0 con la rama en stdout; 2 si no está en un repo git o no hay ninguna rama que proponer.
set -uo pipefail

explicar=0
[ "${1:-}" = "--explicar" ] && explicar=1
di() { [ "$explicar" = 1 ] && echo "base-de-la-rama: $*" >&2; return 0; }

git rev-parse --git-dir >/dev/null 2>&1 || { echo "base-de-la-rama: no estoy en un repo git" >&2; exit 2; }

if [ -n "${BASE_RAMA:-}" ]; then
  di "BASE_RAMA=${BASE_RAMA}"
  echo "$BASE_RAMA"; exit 0
fi
if [ -n "${GITHUB_BASE_REF:-}" ]; then
  di "GITHUB_BASE_REF=${GITHUB_BASE_REF}"
  echo "origin/${GITHUB_BASE_REF}"; exit 0
fi

mejor=""; mejor_propios=""; mejor_ajenos=""
while IFS= read -r rama; do
  propios=$(git rev-list --count "${rama}..HEAD" 2>/dev/null) || continue
  ajenos=$(git rev-list --count "HEAD..${rama}" 2>/dev/null) || continue
  di "${rama}: ${propios} propios, ${ajenos} ajenos"
  if [ -z "$mejor" ] || [ "$propios" -lt "$mejor_propios" ] \
     || { [ "$propios" -eq "$mejor_propios" ] && [ "$ajenos" -lt "$mejor_ajenos" ]; }; then
    mejor="$rama"; mejor_propios="$propios"; mejor_ajenos="$ajenos"
  fi
done < <(git for-each-ref --format='%(refname:short)' refs/remotes/origin/ | grep -E '^origin/[0-9]+(\.[0-9]+)+$')

if [ -n "$mejor" ]; then
  di "elegida ${mejor}"
  echo "$mejor"; exit 0
fi
if git rev-parse --verify -q origin/HEAD >/dev/null; then
  echo "base-de-la-rama: no hay ramas de versión en origin; uso origin/HEAD" >&2
  echo "origin/HEAD"; exit 0
fi
echo "base-de-la-rama: no hay ninguna rama base que proponer (ni ramas de versión ni origin/HEAD)" >&2
exit 2
