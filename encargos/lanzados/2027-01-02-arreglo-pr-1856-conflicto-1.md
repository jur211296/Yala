# Arreglar el conflicto del PR 1856 de Yala: Dividir una boleta sin foto en el iPhone: foto, dictar o escribir (YAL-942)
---
escrito: 2027-01-02
toca: .claude/agent-memory/frank/feedback_destrabe_mira_apilados_y_tandas_sin_correr.md, Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift, Yala/App/Views/DividirBoleta/DividirBoletaDictation.swift, Yala/App/Views/DividirBoleta/DividirBoletaFlowView.swift, Yala/App/Views/DividirBoleta/DividirBoletaLineaSheet.swift, Yala/App/Views/DividirBoleta/DividirBoletaModel.swift, Yala/App/Views/DividirBoleta/DividirBoletaReviewStep.swift, Yala/App/Views/DividirBoleta/DividirBoletaSteps.swift, Yala/Resources/de.lproj/DividirBoleta.strings, Yala/Resources/en-GB.lproj/DividirBoleta.strings, Yala/Resources/en.lproj/DividirBoleta.strings, Yala/Resources/es-419.lproj/DividirBoleta.strings, Yala/Resources/es-AR.lproj/DividirBoleta.strings, Yala/Resources/es-ES.lproj/DividirBoleta.strings, Yala/Resources/es.lproj/DividirBoleta.strings, Yala/Resources/fr.lproj/DividirBoleta.strings, Yala/Resources/it.lproj/DividirBoleta.strings, Yala/Resources/ja.lproj/DividirBoleta.strings, Yala/Resources/nl.lproj/DividirBoleta.strings, Yala/Resources/pl.lproj/DividirBoleta.strings, Yala/Resources/pt-BR.lproj/DividirBoleta.strings, Yala/Resources/pt-PT.lproj/DividirBoleta.strings, Yala/Resources/pt.lproj/DividirBoleta.strings, Yala/Resources/zh-Hans.lproj/DividirBoleta.strings, Yala/Utils/L10n+BoletaSinFoto.swift, YalaTests/BoletaSinFotoIphone/BoletaSinFotoTests.swift, YalaTests/RendimientoArreglosAlta/PresupuestosPorTramosTests.swift, YalaUITests/BoletaSinFotoIphone/BoletaSinFotoUITests.swift, capturas/boleta-sin-foto-iphone/antes-1-entrada.png, capturas/boleta-sin-foto-iphone/antes-2-revision.png, capturas/boleta-sin-foto-iphone/despues-1-entrada.png, capturas/boleta-sin-foto-iphone/despues-10-lista-dictada.png, capturas/boleta-sin-foto-iphone/despues-2-escribir-personas.png, capturas/boleta-sin-foto-iphone/despues-3-lista-vacia.png, capturas/boleta-sin-foto-iphone/despues-4-nueva-linea.png, capturas/boleta-sin-foto-iphone/despues-5-lista-escrita.png, capturas/boleta-sin-foto-iphone/despues-6-total.png, capturas/boleta-sin-foto-iphone/despues-7-reparto.png, capturas/boleta-sin-foto-iphone/despues-8-dictando.png, capturas/boleta-sin-foto-iphone/despues-9-dictado-personas.png
esfuerzo: high
cierre: cierra-sola
---

## Contexto
El vigía de PR (ADR-131 de casa) vio el PR 1856 («Dividir una boleta sin foto en el iPhone: foto, dictar o escribir (YAL-942)», https://github.com/jur211296/Yala/pull/1856) con auto-merge y en conflicto con
`2.4`, y no pudo resolverlo solo: tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md choca y el driver no lo resolvió solo (los dos lados cambiaron lo mismo). La sesión que lo abrió ya cerró. Es el relanzamiento
1 de 2 para este PR: si este tampoco lo destraba, el vigía deja una card para Jürgen.

## Qué se pide
0. Antes de nada, `gh pr view 1856 --json state,mergeable,mergeStateStatus`. Si el PR ya está MERGED o
   CLOSED, o `mergeable` es MERGEABLE (ya no choca), no hay nada que arreglar: no toques la rama y cierra con
   `/cerrar-total`, diciendo en el resumen que el PR ya estaba integrado o sin conflicto (ADR-136 de casa).
1. Trabaja sobre la rama del PR, sin abrir otro PR: `git fetch origin encargo/2026-12-31-iphone-boleta-sin-foto 2.4` y
   `git switch -C encargo/2026-12-31-iphone-boleta-sin-foto --track origin/encargo/2026-12-31-iphone-boleta-sin-foto`. Si git dice que esa rama está en otro worktree, quédate
   en la tuya, sin cambios pendientes, con `git checkout -B "$(git branch --show-current)" origin/encargo/2026-12-31-iphone-boleta-sin-foto` y empuja con `HEAD:encargo/2026-12-31-iphone-boleta-sin-foto`.
2. `python3 ~/.claude/scripts/turno_merge.py tomar`, `git rebase origin/2.4` y resuelve los conflictos
   conservando lo que quisieron los dos lados (los índices compartidos se resuelven solos). Si choca un
   `qa/coverage/<area>.json`, déjalo igual que en la base y pasa lo que agregaba el PR (escenarios, globs y texto) a
   `qa/coverage/<area>/<id-del-escenario>.json`: si editas el área, vuelve a chocar con el siguiente PR.
3. Gate del repo, `git push --force-with-lease` a `encargo/2026-12-31-iphone-boleta-sin-foto` y `turno_merge.py soltar`.
4. Comprueba que el PR sigue en auto-merge (`gh pr view 1856 --json autoMergeRequest`); si no,
   `gh pr merge 1856 --auto --merge`.
5. Cierra con `/cerrar-total`: tu PR es el 1856, no abras otro.

## Qué NO hay que tocar
Nada que el conflicto no pida. Nunca `--admin`, ni saltarse un check requerido, ni quitar el auto-merge para
mergear a mano.

## Cómo se sabe que está bien
`gh pr view 1856 --json mergeable,mergeStateStatus` ya no dice CONFLICTING ni DIRTY, y el PR sigue con
auto-merge.

## Paso 0

- El único choque es «Qué queda» de `tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md`: se queda el texto de la base (YAL-940 y YAL-941 hechos) y se marca NUEVO-58 como hecho (YAL-942).
- El merge intermedio de la rama no traía nada escrito a mano (`git show --remerge-diff` vacío): el rebase no pierde nada.
- Asumido: con esto las cinco piezas del ticket quedan hechas, pero no se mueve a `done`: el conflicto no lo pide.
- Asumido: de interfaz corren las 4 clases de la boleta, no las 18 del selector; el código del PR es idéntico al ya probado.
