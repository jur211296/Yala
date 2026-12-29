# Arreglar el conflicto del PR 1770 de Yala: feat(web): importar y conciliar sin descuadrar ni duplicar (YAL-822)
---
escrito: 2026-12-29
toca: .claude/agent-memory/frank/indice_simulador_y_capturas.md, .claude/agent-memory/frank/reference_capturar_una_hoja_de_la_webapp_aislada.md, Yala/App/Logic/ImportPreviewLogic.swift, Yala/App/Logic/Importar24/Importar24Guardado.swift, Yala/App/Views/Import/ImportPreviewSheet.swift, Yala/App/Views/Import/ImportarLote1Texto.swift, Yala/Resources/de.lproj/ImportarLote1.strings, Yala/Resources/de.lproj/Localizable.strings, Yala/Resources/en-GB.lproj/ImportarLote1.strings, Yala/Resources/en-GB.lproj/Localizable.strings, Yala/Resources/en.lproj/ImportarLote1.strings, Yala/Resources/en.lproj/Localizable.strings, Yala/Resources/es-419.lproj/ImportarLote1.strings, Yala/Resources/es-419.lproj/Localizable.strings, Yala/Resources/es-AR.lproj/ImportarLote1.strings, Yala/Resources/es-AR.lproj/Localizable.strings, Yala/Resources/es-ES.lproj/ImportarLote1.strings, Yala/Resources/es-ES.lproj/Localizable.strings, Yala/Resources/es.lproj/ImportarLote1.strings, Yala/Resources/es.lproj/Localizable.strings, Yala/Resources/fr.lproj/ImportarLote1.strings, Yala/Resources/fr.lproj/Localizable.strings, Yala/Resources/it.lproj/ImportarLote1.strings, Yala/Resources/it.lproj/Localizable.strings, Yala/Resources/ja.lproj/ImportarLote1.strings, Yala/Resources/ja.lproj/Localizable.strings, Yala/Resources/nl.lproj/ImportarLote1.strings, Yala/Resources/nl.lproj/Localizable.strings, Yala/Resources/pl.lproj/ImportarLote1.strings, Yala/Resources/pl.lproj/Localizable.strings, Yala/Resources/pt-BR.lproj/ImportarLote1.strings, Yala/Resources/pt-BR.lproj/Localizable.strings, Yala/Resources/pt-PT.lproj/ImportarLote1.strings, Yala/Resources/pt-PT.lproj/Localizable.strings, Yala/Resources/pt.lproj/ImportarLote1.strings, Yala/Resources/pt.lproj/Localizable.strings, Yala/Resources/zh-Hans.lproj/ImportarLote1.strings, Yala/Resources/zh-Hans.lproj/Localizable.strings, Yala/Utils/L10n+UXAudit22Lote7.swift, Yala/Utils/TransactionCSVImportService.swift
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1770 («feat(web): importar y conciliar sin descuadrar ni duplicar (YAL-822)», https://github.com/jur211296/Yala/pull/1770) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: conflicto de código real en webapp/src/client/app/Importar.tsx, webapp/src/client/app/apuntar/SelectorCategoria.tsx. La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1770 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-29-paridad-importar-conciliar 2.4` y
   `git switch -C encargo/2026-12-29-paridad-importar-conciliar --track origin/encargo/2026-12-29-paridad-importar-conciliar`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-29-paridad-importar-conciliar` y empuja con `HEAD:encargo/2026-12-29-paridad-importar-conciliar`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-29-paridad-importar-conciliar` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1770 --json autoMergeRequest`); si no,
   `gh pr merge 1770 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1770, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1770 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- **Montos al importar:** céntimos siempre (2.4) y sin color ni «+» de ingreso en el saldo inicial y las transferencias (este PR).
- **Selector de categoría:** se queda la opción `ninguna` de la 2.4; conciliar le pasa su texto «Elige categoría» y desaparece `vacia`.
- **Interfaz:** solo las dos clases de importar. Asumido: las demás que sugiere el selector no tienen relación con el conflicto.
