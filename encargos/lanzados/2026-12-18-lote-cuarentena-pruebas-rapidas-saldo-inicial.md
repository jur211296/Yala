Yala
# Lote nocturno 2.4: cerrar cuarentena vencida, pruebas-rapidas.sh con módulo vacío y estabilizar prueba UI de saldo inicial en cuotas
---
escrito: 2026-12-18
toca: qa/cuarentena.json, qa/scripts/pruebas-rapidas.sh, qa/scripts/pruebas-rapidas-test.sh, YalaTests/EficienciaVolverSinRecalcular/PanelVueltaSinRecalcularTests.swift, YalaTests/CuelguesHeroWidget/FotoWidgetPorEtapasTests.swift, YalaTests/CloudSync/GroupsSyncClientTests.swift, YalaUITests/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasUITests.swift, tickets/backlog/panel-vuelta-sin-recalcular-tests-rescued-daily-in-ci.md, tickets/done/panel-vuelta-sin-recalcular-tests-rescued-daily-in-ci.md, tickets/backlog/foto-widget-por-etapas-test-falls-under-load.md, tickets/done/foto-widget-por-etapas-test-falls-under-load.md, tickets/backlog/groups-sync-client-loop-that-dies-late-test-rescued-in-ci.md, tickets/done/groups-sync-client-loop-that-dies-late-test-rescued-in-ci.md, tickets/done/2026-12-18-lote-cuarentena-pruebas-rapidas-saldo-inicial.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Tanda nocturna sin choques del 18-dic-2026 sobre la rama `2.4`. Junta cinco tareas chicas de estabilidad y velocidad de pruebas que no requieren decisiones de producto ni de UI de Jürgen, no dependen de ningún PR abierto y tienen `toca:` completamente disjunto del barrido QA y de la subida a TestFlight de 2.4 build 6 (no se toca `Yala.xcodeproj/project.pbxproj`).

Cards de Linear incluidas en este lote (ciérralas al terminar con `/cerrar-total`):
1. **YAL-341** — `PanelVueltaSinRecalcularTests` en `qa/cuarentena.json` (vención 2026-12-17; ticket `tickets/backlog/panel-vuelta-sin-recalcular-tests-rescued-daily-in-ci.md`). Ya se arregló en PR #1365 el 7-dic; verificar el historial reciente de CI (sin rescates en la última semana), sacarla de `qa/cuarentena.json` y mover el ticket a `tickets/done/`. Si todavía tuvo algún rescate real, estabilizar la espera por condición con tope antes de sacarla.
2. **YAL-342** — `FotoWidgetPorEtapasTests` en `qa/cuarentena.json` (vención 2026-12-17; ticket `tickets/backlog/foto-widget-por-etapas-test-falls-under-load.md`). Misma verificación: revisar rescates recientes en CI, confirmar estabilidad (o ajustar si aún falla bajo carga), sacarla de `qa/cuarentena.json` y mover el ticket a `tickets/done/`.
3. **YAL-343** — `GroupsSyncClientTests/loopThatDiesLate_doesNotStealTheNewLoopsHandle()` en `qa/cuarentena.json` (vención 2026-12-17; ticket `tickets/backlog/groups-sync-client-loop-that-dies-late-test-rescued-in-ci.md`). Misma verificación: revisar rescates recientes en CI, confirmar estabilidad (o ajustar la carrera si persiste), sacarlo de `qa/cuarentena.json` y mover el ticket a `tickets/done/`.
4. **YAL-490** — `qa/scripts/pruebas-rapidas.sh`: usar el espejo de `qa/scripts/ci-swift-frontend.sh` (`SWIFT_DRIVER_SWIFT_FRONTEND_EXEC=$(bash qa/scripts/ci-swift-frontend.sh --espejo DIR)`, NO apuntando al script suelto porque el build en frío cae) para no emitir el módulo de `YalaTests` y bajar la recompilación al tocar una prueba de ~79 s a ~16 s. Agregar una opción/flag para apagarlo (depuración con `lldb`), ampliar `qa/scripts/pruebas-rapidas-test.sh`, comprobar que `-enumerate-tests` devuelve exactamente la misma lista de pruebas y medir el tiempo antes y después al tocar una prueba.
5. **YAL-613** — `YalaUITests/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasUITests.swift` (`test_pasarUnaParteDelSaldoInicial_aCuotas`): falla 3 de 5 en la línea 55 porque el toque sobre la fila «Saldo inicial, …» en la lista perezosa dispara «Invalid frame dimension (negative or non-finite)» y no abre el detalle. Medir el marco de la fila en el momento del toque y traerla a la vista con arrastres cortos hasta que su marco caiga dentro de la ventana (molde `openObservations` de `.claude/rules/testing.md`), y verificar 5/5 corridas seguidas en verde.

## Qué se pide
- Paso 0: revisa `git status`, la rama base `2.4` y los archivos exactos del `toca:`. No agregues archivos nuevos al proyecto de Xcode ni modifiques `Yala.xcodeproj/project.pbxproj`. No toques carpetas enteras de `Yala/`, `YalaTests/` ni `tickets/`.
- Resuelve las cinco tareas en orden (YAL-490 primero para aprovechar la compilación más rápida en el resto del lote, luego YAL-341/342/343 revisando logs/rescates de CI con `gh`, y finalmente YAL-613).
- Deja la nota de cierre del lote en `tickets/done/2026-12-18-lote-cuarentena-pruebas-rapidas-saldo-inicial.md` con las mediciones de antes y después (tiempos de `pruebas-rapidas.sh`, historial de rescates de las tres pruebas de cuarentena y 5/5 de `SaldoInicialEnCuotasUITests`).

## Reglas operativas obligatorias
- **Tanda nocturna autónoma:** nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar».
- **Compilación y pruebas:** compila una vez y corre los tests filtrados sin recompilar (`build-for-testing` + `test-without-building` / `qa/scripts/pruebas-rapidas.sh`).
- **Simuladores y seguridad del iPhone 14 / Yala Dev:** tienes permiso explícito para usar hasta un segundo simulador o el iPhone 14 de QA por DeviceMCP si hiciera falta (tope: 2 simuladores en la Max y 1 en la Mini). Si usas el iPhone 14 o Yala Dev, hazlo solo en modo prueba o con la cuenta de staging; nunca toques el dispositivo personal de Jürgen ni datos reales.
- **Sin firma de IA:** commits y PR van sin firma de IA (ni Co-Authored-By de IA); el hook la rechaza.
- **Auto-merge sin esperas:** sigue sobre la rama base `2.4` que haya, rebasa una sola vez antes de abrir el PR, deja el PR en auto-merge (`gh pr merge --auto`) y cierra apenas el PR quede abierto con el CI en marcha. Nunca esperes a que el CI termine ni a que entre otro PR.
- **Límite de compactaciones:** si la sesión pasa de 5 compactaciones, cierra con PR parcial limpio y deja un encargo de continuación listo.
- **Entregable visual y cierre:** termina con `/cerrar-total`, genera un **artifact visual de Claude** con el resumen del lote y sus mediciones (nunca solo Markdown), y asegúrate de que el cierre incluya las secciones **«Saltado o asumido sin preguntar»**, **«Decidido sin consultar»** y **«Lección»**.

