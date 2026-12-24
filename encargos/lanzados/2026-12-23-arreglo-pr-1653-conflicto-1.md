# Arreglar el conflicto del PR 1653 de Yala: Build 7: ayuda de widgets sin desborde, × en «Presupuestos para ti» y logos reales de los asistentes
---
escrito: 2026-12-22
toca: .claude/agent-memory/frank/indice_simulador_y_capturas.md, .claude/agent-memory/frank/reference_matriz_de_hojas_con_prueba_unitaria.md, .claude/rules/swiftui-ds.md, Yala/App/Logic/Integraciones/IntegracionKind.swift, Yala/App/Views/Panel/InfoSheets/WidgetInfoContent.swift, Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift, Yala/App/Views/Panel/NeedTrendWidget.swift, Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift, Yala/App/Views/Settings/Integraciones/IntegracionComponentes.swift, Yala/App/Views/Statistics/InsightsTabView.swift, Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift, Yala/Resources/Assets.xcassets/IntegracionLogoChatGPT.imageset/Contents.json, Yala/Resources/Assets.xcassets/IntegracionLogoChatGPT.imageset/openai.svg, Yala/Resources/Assets.xcassets/IntegracionLogoClaude.imageset/Contents.json, Yala/Resources/Assets.xcassets/IntegracionLogoClaude.imageset/claude.svg, Yala/Resources/Assets.xcassets/IntegracionLogoGrok.imageset/Contents.json, Yala/Resources/Assets.xcassets/IntegracionLogoGrok.imageset/grok.svg, Yala/Resources/de.lproj/InsightsResumenOpcionB.strings, Yala/Resources/de.lproj/PresupuestosIAAvisos.strings, Yala/Resources/en-GB.lproj/InsightsResumenOpcionB.strings, Yala/Resources/en-GB.lproj/PresupuestosIAAvisos.strings, Yala/Resources/en.lproj/InsightsResumenOpcionB.strings, Yala/Resources/en.lproj/PresupuestosIAAvisos.strings, Yala/Resources/es-419.lproj/InsightsResumenOpcionB.strings, Yala/Resources/es-419.lproj/PresupuestosIAAvisos.strings, Yala/Resources/es-AR.lproj/InsightsResumenOpcionB.strings, Yala/Resources/es-AR.lproj/PresupuestosIAAvisos.strings, Yala/Resources/es-ES.lproj/InsightsResumenOpcionB.strings, Yala/Resources/es-ES.lproj/PresupuestosIAAvisos.strings, Yala/Resources/es.lproj/InsightsResumenOpcionB.strings, Yala/Resources/es.lproj/PresupuestosIAAvisos.strings, Yala/Resources/fr.lproj/InsightsResumenOpcionB.strings, Yala/Resources/fr.lproj/PresupuestosIAAvisos.strings, Yala/Resources/it.lproj/InsightsResumenOpcionB.strings, Yala/Resources/it.lproj/PresupuestosIAAvisos.strings, Yala/Resources/ja.lproj/InsightsResumenOpcionB.strings, Yala/Resources/ja.lproj/PresupuestosIAAvisos.strings, Yala/Resources/nl.lproj/InsightsResumenOpcionB.strings, Yala/Resources/nl.lproj/PresupuestosIAAvisos.strings, Yala/Resources/pl.lproj/InsightsResumenOpcionB.strings
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1653 («Build 7: ayuda de widgets sin desborde, × en «Presupuestos para ti» y logos reales de los asistentes», https://github.com/jur211296/Yala/pull/1653) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en .claude/rules/swiftui-ds.md. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1653 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-22-build7-lote1-ayuda-widgets-estadisticas-presupuestos-integraciones 2.4` y
   `git switch -C encargo/2026-12-22-build7-lote1-ayuda-widgets-estadisticas-presupuestos-integraciones --track origin/encargo/2026-12-22-build7-lote1-ayuda-widgets-estadisticas-presupuestos-integraciones`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-22-build7-lote1-ayuda-widgets-estadisticas-presupuestos-integraciones` y empuja con `HEAD:encargo/2026-12-22-build7-lote1-ayuda-widgets-estadisticas-presupuestos-integraciones`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-22-build7-lote1-ayuda-widgets-estadisticas-presupuestos-integraciones` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1653 --json autoMergeRequest`); si no,
   `gh pr merge 1653 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1653, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1653 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- **El conflicto:** la rama base partió `.claude/rules/swiftui-ds.md` en un índice y siete partes en `.claude/rules/diseno/`; el PR
  añadía una regla al archivo entero. Se conserva la partición y la regla del PR va a `diseno/gotchas-de-vistas.md`, detrás de la misma
  vecina que tenía. El índice se regenera con `scripts/reglas_partidas.py --apply`.
- **El código no chocaba:** ningún archivo de la app o de pruebas cambió en los dos lados. No se toca nada más.
- **Pruebas de interfaz (asumido):** solo las cuatro clases de lo que toca el PR, dentro del tope de 30 min; el resto, en la nocturna.
