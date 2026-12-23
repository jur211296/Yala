# Arreglar el conflicto del PR 1669 de Yala: Pruebas: las siete apartadas que vencieron vuelven a contar
---
escrito: 2026-12-23
toca: Yala/Seed/DevSeedAccountLines.swift, Yala/Seed/DevSeedAccountRemoval.swift, Yala/Seed/DevSeedCuentas24.swift, YalaTests/DevSeedStatementSubcategoryTests.swift, encargos/lanzados/2026-12-22-pruebas-apartadas-vencidas-2212.md, qa/cuarentena.json
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1669 («Pruebas: las siete apartadas que vencieron vuelven a contar», https://github.com/jur211296/Yala/pull/1669) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en qa/cuarentena.json. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1669 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-22-pruebas-apartadas-vencidas-2212 2.4` y
   `git switch -C encargo/2026-12-22-pruebas-apartadas-vencidas-2212 --track origin/encargo/2026-12-22-pruebas-apartadas-vencidas-2212`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-22-pruebas-apartadas-vencidas-2212` y empuja con `HEAD:encargo/2026-12-22-pruebas-apartadas-vencidas-2212`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-22-pruebas-apartadas-vencidas-2212` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1669 --json autoMergeRequest`); si no,
   `gh pr merge 1669 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1669, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1669 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- **Qué queda en `qa/cuarentena.json`:** solo la entrada de «Guardar» de la tarjeta de Apple Pay, que entró en `2.4` el 22-dic. Las siete vencidas salen, que es lo que pide el PR. El cuerpo del PR 1669 ya preveía este choque y esta salida.
- **Código de las semillas:** se queda igual que en el PR; el rebase no chocó ahí.
- **La prueba de Apple Pay apartada:** no se arregla aquí. Tiene su propio ticket y plazo hasta el 5-ene-2027.
- **Decisiones vitales:** ninguna.
