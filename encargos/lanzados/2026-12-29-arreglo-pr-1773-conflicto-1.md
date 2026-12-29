# Arreglar el conflicto del PR 1773 de Yala: fix(web): editar un gasto de grupo no cambia lo que debe cada uno (YAL-824)
---
escrito: 2026-12-29
toca: encargos/lanzados/2026-12-29-paridad-grupos.md, gateway/src/web/groupsWriter.ts, gateway/test/paridad-grupos/repartos.test.ts, shared-core/src/logic/groupBalances.ts, shared-core/src/logic/groupSplit.ts, webapp/README.md, webapp/src/client/app/DividirBoleta.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/api.ts, webapp/src/client/app/grupos-detalle.css, webapp/src/client/app/saldosDeGrupo.ts, webapp/src/client/i18n/areas/grupos-saldos.ts, webapp/src/worker/groups.ts, webapp/src/worker/lecturas/grupoEstadisticas.ts, webapp/supabase/web9_04_editar_gasto_con_quien_salio.sql, webapp/supabase/web9_04_editar_gasto_con_quien_salio_rollback.sql, webapp/test/idiomas.test.ts, webapp/test/paridad-grupos/repartos.test.ts, webapp/test/paridad-grupos/sql/quien_salio_casos.sql, webapp/test/paridad-grupos/sql/quien_salio_tras_rollback.sql, webapp/test/paridad/sql/grupos_gestion.sh
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1773 («fix(web): editar un gasto de grupo no cambia lo que debe cada uno (YAL-824)», https://github.com/jur211296/Yala/pull/1773) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en webapp/src/client/app/DividirBoleta.tsx. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1773 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-29-paridad-grupos 2.4` y
   `git switch -C encargo/2026-12-29-paridad-grupos --track origin/encargo/2026-12-29-paridad-grupos`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-29-paridad-grupos` y empuja con `HEAD:encargo/2026-12-29-paridad-grupos`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-29-paridad-grupos` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1773 --json autoMergeRequest`); si no,
   `gh pr merge 1773 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1773, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1773 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.
