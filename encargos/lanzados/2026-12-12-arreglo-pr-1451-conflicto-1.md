# Arreglar el conflicto del PR 1451 de Yala: Préstamo: el asistente y el formulario cambian cuando es un préstamo
---
toca: Yala/App/Logic/Cuotas24/PrestamoBancoLogic.swift, Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoEstado.swift, Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoLogica.swift, Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoView.swift, Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePasosPrestamo.swift, Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePrestamoCreador.swift, Yala/App/Views/Planning/Cuotas24/PrestamoBancoEditorView.swift, Yala/App/Views/Planning/ScheduledPaymentEditorView.swift, Yala/Resources/de.lproj/Localizable.strings, Yala/Resources/en-GB.lproj/Localizable.strings, Yala/Resources/en.lproj/Localizable.strings, Yala/Resources/es-419.lproj/Localizable.strings, Yala/Resources/es-AR.lproj/Localizable.strings, Yala/Resources/es-ES.lproj/Localizable.strings, Yala/Resources/es.lproj/Localizable.strings, Yala/Resources/fr.lproj/Localizable.strings, Yala/Resources/it.lproj/Localizable.strings, Yala/Resources/ja.lproj/Localizable.strings, Yala/Resources/nl.lproj/Localizable.strings, Yala/Resources/pl.lproj/Localizable.strings, Yala/Resources/pt-BR.lproj/Localizable.strings, Yala/Resources/pt-PT.lproj/Localizable.strings, Yala/Resources/pt.lproj/Localizable.strings, Yala/Resources/zh-Hans.lproj/Localizable.strings, Yala/Utils/L10n+PrestamoAsistente.swift, YalaTests/PrestamoAsistente/PrestamoAsistenteGuardadoTests.swift, YalaTests/PrestamoAsistente/PrestamoAsistenteLogicaTests.swift, YalaUITests/PrestamoAsistente/PrestamoAsistenteUITests.swift, encargos/lanzados/2026-12-11-prestamo-asistente-y-formulario.md, qa/coverage/cuotas-2-4.json, qa/coverage/scheduled-payment-creation-wizard.json
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1451 («Préstamo: el asistente y el formulario cambian cuando es un préstamo», https://github.com/jur211296/Yala/pull/1451) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en qa/coverage/cuotas-2-4.json. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1451 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-11-prestamo-asistente-y-formulario 2.4` y
   `git switch -C encargo/2026-12-11-prestamo-asistente-y-formulario --track origin/encargo/2026-12-11-prestamo-asistente-y-formulario`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya con `git reset --hard origin/encargo/2026-12-11-prestamo-asistente-y-formulario` y empuja con `HEAD:encargo/2026-12-11-prestamo-asistente-y-formulario`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos).
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-11-prestamo-asistente-y-formulario` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1451 --json autoMergeRequest`); si no,
   `gh pr merge 1451 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1451, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1451 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.
