# Arreglar el conflicto del PR 1823 de Yala: Registros en el iPhone: filtrar por transferencias y por lo archivado, y más datos en el detalle (YA
---
escrito: 2027-01-01
toca: .claude/rules/session-filters.md, Yala/App/AppBootstrapper.swift, Yala/App/Logic/RecordsFiltersDraftLogic.swift, Yala/App/Logic/TransactionDetailSheetLogic.swift, Yala/App/Models/RecordsModels.swift, Yala/App/ViewModels/RecordsFiltersViewModel.swift, Yala/App/ViewModels/RecordsViewModel.swift, Yala/App/Views/Filters/Components/CategorySelectorSheet.swift, Yala/App/Views/Filters/FilterControlBar.swift, Yala/App/Views/Records/Components/RecordsQuickFilterBar.swift, Yala/App/Views/Records/QuickFilters/RecordsQuickAccountSheet.swift, Yala/App/Views/Records/RecordsFiltersView.swift, Yala/App/Views/Records/RecordsStandaloneView.swift, Yala/App/Views/Records/TransactionDetailSheet.swift, Yala/App/Views/Statistics/DetailContainerView.swift, Yala/App/Views/Statistics/RecordsTabView.swift, Yala/Resources/de.lproj/RegistrosFiltros24.strings, Yala/Resources/en-GB.lproj/RegistrosFiltros24.strings, Yala/Resources/en.lproj/RegistrosFiltros24.strings, Yala/Resources/es-419.lproj/RegistrosFiltros24.strings, Yala/Resources/es-AR.lproj/RegistrosFiltros24.strings, Yala/Resources/es-ES.lproj/RegistrosFiltros24.strings, Yala/Resources/es.lproj/RegistrosFiltros24.strings, Yala/Resources/fr.lproj/RegistrosFiltros24.strings, Yala/Resources/it.lproj/RegistrosFiltros24.strings, Yala/Resources/ja.lproj/RegistrosFiltros24.strings, Yala/Resources/nl.lproj/RegistrosFiltros24.strings, Yala/Resources/pl.lproj/RegistrosFiltros24.strings, Yala/Resources/pt-BR.lproj/RegistrosFiltros24.strings, Yala/Resources/pt-PT.lproj/RegistrosFiltros24.strings, Yala/Resources/pt.lproj/RegistrosFiltros24.strings, Yala/Resources/zh-Hans.lproj/RegistrosFiltros24.strings, Yala/Seed/DevSeedParidad4Registros.swift, Yala/Services/FilterService.swift, Yala/Utils/L10n+RegistrosFiltros24.swift, YalaTests/Paridad3RegistrosFiltros/Paridad3RegistrosFiltrosTests.swift, YalaTests/Paridad4Registros/Paridad4RegistrosTests.swift, YalaUITests/Paridad4Registros/Paridad4RegistrosUITests.swift, capturas/YAL-887/02-detalle-Gimnasio-abajo-antes-despues.jpg, capturas/YAL-887/03-detalle-Cajero-antes-despues.jpg
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1823 («Registros en el iPhone: filtrar por transferencias y por lo archivado, y más datos en el detalle (YA», https://github.com/jur211296/Yala/pull/1823) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en Yala/App/Views/Records/TransactionDetailSheet.swift. La sesión que lo abrió ya cerró. Es el relanzamiento
2 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1823 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-30-paridad4-registros 2.4` y
   `git switch -C encargo/2026-12-30-paridad4-registros --track origin/encargo/2026-12-30-paridad4-registros`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-30-paridad4-registros` y empuja con `HEAD:encargo/2026-12-30-paridad4-registros`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-30-paridad4-registros` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1823 --json autoMergeRequest`); si no,
   `gh pr merge 1823 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1823, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1823 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- **Único choque:** la fila de categoría del detalle de un registro. La base la cambia a «Devolución» cuando el registro es la devolución de un gasto; el PR la enseña siempre, con «Sin categoría» si falta. Quedan las dos: devolución primero, y si no lo es, la fila de siempre.
- **Interfaz (asumido):** 8 clases, 22 pruebas, las del detalle, los filtros y las devoluciones. La lista automática (43 clases) ya corrió ayer sobre este mismo código del PR.
- **Revisor con checklist:** ningún ítem aplica.
