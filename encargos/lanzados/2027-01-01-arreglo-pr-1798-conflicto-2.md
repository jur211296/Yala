# Arreglar el conflicto del PR 1798 de Yala: Préstamos con personas en la web: apuntarlos, abonarlos y que no cuenten como gasto (YAL-857)
---
escrito: 2026-12-31
toca: .claude/rules/datos-y-nube/modelos-y-cloudkit.md, .claude/rules/gateway-attest.md, Yala/Models/SplitSettlement.swift, Yala/Services/CloudSync/Groups/GroupEntityEmissionMap.swift, Yala/Services/CloudSync/Groups/GroupsSyncCapability.swift, Yala/Services/CloudSync/Groups/GroupsSyncClient.swift, Yala/Services/Groups/GroupExpenseService.swift, YalaTests/Avisos24Deuda/Avisos24DeudaCanalTests.swift, YalaTests/CloudSync/GroupsChangeAuthorChannelTests.swift, YalaTests/CloudSync/GroupsNextColumnPiecesTests.swift, YalaTests/CloudSync/GroupsSyncCapabilityTests.swift, YalaTests/Paridad2PrestamosPersonas/PrestamosCanalTests.swift, capturas/2026-12-30-paridad2-prestamos-personas/antes-estadisticas.png, capturas/2026-12-30-paridad2-prestamos-personas/antes-persona.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-abonado.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-abono.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-alta-guardada.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-alta.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-estadisticas.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-fecha.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-movil-oscuro.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-persona.png, capturas/2026-12-30-paridad2-prestamos-personas/despues-sin-prestamos.png, encargos/lanzados/2026-12-30-paridad2-prestamos-personas.md, encargos/lanzados/2026-12-31-arreglo-pr-1798-conflicto-1.md, gateway/src/web/groupsWriter.ts, gateway/src/worker.ts, gateway/test/config.test.ts, gateway/test/groups.capability.test.ts, gateway/test/paridad2-prestamos-personas/escribir.test.ts, group_capability_manifest.json, shared-core/src/logic/groups.ts, shared-core/src/toolCore.ts, supabase-groups-staging.ddl, webapp/README.md, webapp/src/client/app/Personas.tsx, webapp/src/client/app/PrestamosPersona.tsx, webapp/src/client/app/Shell.tsx, webapp/src/client/app/Ventas.tsx, webapp/src/client/app/api.ts
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1798 («Préstamos con personas en la web: apuntarlos, abonarlos y que no cuenten como gasto (YAL-857)», https://github.com/jur211296/Yala/pull/1798) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en webapp/src/worker/escrituraPersonal.ts. La sesión que lo abrió ya cerró. Es el relanzamiento
2 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1798 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-30-paridad2-prestamos-personas 2.4` y
   `git switch -C encargo/2026-12-30-paridad2-prestamos-personas --track origin/encargo/2026-12-30-paridad2-prestamos-personas`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-30-paridad2-prestamos-personas` y empuja con `HEAD:encargo/2026-12-30-paridad2-prestamos-personas`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-30-paridad2-prestamos-personas` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1798 --json autoMergeRequest`); si no,
   `gh pr merge 1798 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1798, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1798 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- **Cálculo de Estadísticas** (`loadGroupAdjustment`): primero se apartan los préstamos y los cobros de ventas, después se restan las devoluciones. Es el orden que ya traía 2.4 para las ventas. *Resuelto.*
- **Tasas de las devoluciones**: se piden a la vez que los préstamos y las ventas; no cambia ninguna cifra. *Asumido.*
- **Versiones del canal** en `config.test.ts`: la personal de 2.4 (21) y la de Grupos del PR (6). *Resuelto.*
- **Funciones de escritura de la web**: las de los dos lados. *Resuelto.*
- **Revisor con checklist**: no se repite; el commit del iPhone es idéntico al que ya revisó en tres rondas. *Asumido.*
- **Interfaz del iPhone**: las cinco clases de la vez anterior (grupos, saldar, préstamos), porque ninguna pantalla cambia. *Asumido.*
