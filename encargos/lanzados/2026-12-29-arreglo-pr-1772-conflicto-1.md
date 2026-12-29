# Arreglar el conflicto del PR 1772 de Yala: feat(web): los pagos conservan sus días y «Por pagar» suma lo mismo que en el iPhone (YAL-823)
---
escrito: 2026-12-29
toca: .claude/agent-memory/frank/reference_servidor_de_ejemplo_con_el_worker_de_verdad.md, Yala/App/Logic/ScheduledDraftOccurrenceLogic.swift, Yala/Utils/ScheduledPaymentDateCalculator.swift, YalaTests/ParidadPagos/ParidadPagosFechasTests.swift, encargos/lanzados/2026-12-29-paridad-pagos.md, shared-core/src/logic/schedule.ts, webapp/README.md, webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/app/Pagos.tsx, webapp/src/client/app/Panel.tsx, webapp/src/client/app/api.ts, webapp/src/client/app/formulario.css, webapp/src/client/app/pagos.css, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/app/panel/panel.css, webapp/src/client/i18n/areas/pagos.ts, webapp/src/worker/data.ts, webapp/src/worker/escrituraPlanificacion.ts, webapp/src/worker/lecturas/flujo.ts, webapp/src/worker/lecturas/pagos.ts, webapp/src/worker/lecturas/saludFinanciera.ts, webapp/src/worker/paid.ts, webapp/test/escritura-personal/planificacion.test.ts, webapp/test/pagos-calendario.test.ts, webapp/test/panel-tarjetas.test.ts, webapp/test/paridad-pagos/fechas.test.ts, webapp/test/paridad-pagos/montaje.ts, webapp/test/paridad-pagos/por-pagar.test.ts
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1772 («feat(web): los pagos conservan sus días y «Por pagar» suma lo mismo que en el iPhone (YAL-823)», https://github.com/jur211296/Yala/pull/1772) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en webapp/src/client/app/Pagos.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/worker/data.ts. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1772 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-29-paridad-pagos 2.4` y
   `git switch -C encargo/2026-12-29-paridad-pagos --track origin/encargo/2026-12-29-paridad-pagos`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-29-paridad-pagos` y empuja con `HEAD:encargo/2026-12-29-paridad-pagos`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-29-paridad-pagos` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1772 --json autoMergeRequest`); si no,
   `gh pr merge 1772 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1772, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1772 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- **Dos lados que conservar.** De 2.4: «Solo gastos» sin ingresos, borrar con «Deshacer», dos decimales en cada pago y las
  tarjetas del Panel con sus nombres nuevos. Del PR: «Por pagar» con lo vencido, la barra de avance, «≈», el signo «−» y la
  tarjeta «Lo que viene» por mes.
- **Asumido:** la explicación de «Solo gastos» (11 textos) decía lo de antes sobre «Por pagar»; pasa a la del PR, sin la frase
  de «Por cobrar».
- **Asumido:** `flujo.ts` lo toca también la sesión de Reportes. El PR cambia ahí dos líneas y no chocan: se sigue.
- **Fuera del conflicto, necesario para el gate:** la sesión falsa de `webapp/test/paridad-pagos/montaje.ts` vencía el 29-dic
  por la tarde y sus 11 pruebas fallaban; ahora dura 100 años. El resto de la suite web tiene el mismo problema el
  15-ene-2027: card YAL-844.
