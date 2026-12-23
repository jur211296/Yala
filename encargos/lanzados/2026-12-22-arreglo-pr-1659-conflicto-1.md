# Arreglar el conflicto del PR 1659 de Yala: Widgets: obedecen al ojo de ocultar montos y la curva de Saldo va en proporción
---
escrito: 2026-12-22
toca: .claude/rules/widgets.md, Yala/App/Logic/Helpers/WidgetInsightsLogic.swift, Yala/App/Services/AppPreferences.swift, Yala/Services/WidgetDataCache.swift, YalaTests/WidgetsOjoYCurva/CurvaDeSaldoEnProporcionTests.swift, YalaTests/WidgetsOjoYCurva/WidgetsOjoCerradoTests.swift, YalaWidgets/Resources/de.lproj/Localizable.strings, YalaWidgets/Resources/en-GB.lproj/Localizable.strings, YalaWidgets/Resources/en.lproj/Localizable.strings, YalaWidgets/Resources/es-419.lproj/Localizable.strings, YalaWidgets/Resources/es-AR.lproj/Localizable.strings, YalaWidgets/Resources/es-ES.lproj/Localizable.strings, YalaWidgets/Resources/es.lproj/Localizable.strings, YalaWidgets/Resources/fr.lproj/Localizable.strings, YalaWidgets/Resources/it.lproj/Localizable.strings, YalaWidgets/Resources/ja.lproj/Localizable.strings, YalaWidgets/Resources/nl.lproj/Localizable.strings, YalaWidgets/Resources/pl.lproj/Localizable.strings, YalaWidgets/Resources/pt-BR.lproj/Localizable.strings, YalaWidgets/Resources/pt-PT.lproj/Localizable.strings, YalaWidgets/Resources/pt.lproj/Localizable.strings, YalaWidgets/Resources/zh-Hans.lproj/Localizable.strings, YalaWidgets/Services/WidgetDataService.swift, YalaWidgets/Views/WidgetAmountPrivacy.swift, YalaWidgets/Views/WidgetAmountText.swift, YalaWidgets/Views/WidgetCardComponents.swift, YalaWidgets/Widgets/AccessoryWidgets.swift, YalaWidgets/Widgets/BalanceWidget.swift, YalaWidgets/Widgets/BudgetsWidget.swift, YalaWidgets/Widgets/CashFlowWidget.swift, YalaWidgets/Widgets/ExpenseWidget.swift, YalaWidgets/Widgets/GroupsWidget.swift, YalaWidgets/Widgets/ScheduledPaymentsWidget.swift, encargos/lanzados/2026-12-22-widgets-recorte-ojo-y-curva-saldo.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1659 («Widgets: obedecen al ojo de ocultar montos y la curva de Saldo va en proporción», https://github.com/jur211296/Yala/pull/1659) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: docs/DECISIONS.md choca y el driver no lo resolvió solo (los dos lados cambiaron lo mismo). La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1659 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-22-widgets-recorte-ojo-y-curva-saldo 2.4` y
   `git switch -C encargo/2026-12-22-widgets-recorte-ojo-y-curva-saldo --track origin/encargo/2026-12-22-widgets-recorte-ojo-y-curva-saldo`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-22-widgets-recorte-ojo-y-curva-saldo` y empuja con `HEAD:encargo/2026-12-22-widgets-recorte-ojo-y-curva-saldo`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-22-widgets-recorte-ojo-y-curva-saldo` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1659 --json autoMergeRequest`); si no,
   `gh pr merge 1659 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1659, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1659 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

---

## Paso 0

- **Qué chocaba:** solo la cabecera del índice de `docs/DECISIONS.md` (número de entradas y tamaño). El código no chocó y queda igual.
- **Cómo se resuelve:** el índice de la base más la línea nueva del PR. No se usa la salida entera de `scripts/indexar_doc.py`: reordena decenas de entradas de la misma fecha y haría chocar a los demás PR abiertos.
- **Asumido:** no se repite el revisor con checklist, porque el diff de código es el mismo que ya revisó la sesión que abrió el PR.
