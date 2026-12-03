---
id: panel-vuelta-sin-recalcular-tests-rescued-daily-in-ci
status: backlog
priority: high
area: "pruebas, CI, Panel"
created: 2026-12-03
updated: 2026-12-03
source: "lote L06 de 2.3.1 (cuarentena de pruebas inestables), encargo 2026-12-03-ci-cuarentena-y-medicion-8-dic"
---

# `PanelVueltaSinRecalcularTests` falla en el CI y pasa al repetirla, todos los días

**Dueño:** Frank. **Por qué importa:** la cuarentena pasa a «bloquear» el 8-dic. Esta suite está en la lista desde el
2026-12-03 (`qa/cuarentena.json`), así que mientras tanto su rescate no pone a nadie en rojo. **Vence el
2026-12-17**: para entonces, arreglada (y fuera de la lista) o borrada con su porqué.

**Lo medido** (anotaciones «Rescate fuera de cuarentena» de los jobs de unit, 261 corridas de `qa.yml`
del 27-nov al 3-dic): 24 rescates, todos los días con CI, en 5 de sus 6 casos.

| Caso | Rescates |
|---|---|
| `dataVersionQueSubioFuera_recalcula()` | 9 |
| `unRecalculoDescartadoConLaAppFuera_seRehaceAlVolver()` | 6 |
| `unGuardadoMientrasEstabaFuera_recalcula()` | 4 |
| `unRecalculoEnVueloCortadoAlIrse_seRehaceAlVolver()` | 4 |
| `volverSinQueNadaCambie_noRecalcula()` | 1 |

Ninguno quedó rojo tras repetirlo. Nació con el arreglo «volver a Yala no recalcula lo que no cambió»
(26-nov).

**Inferido, sin medir:** la suite espera con relojes fijos (`settle` duerme 250 ms tras `isReady`;
`goAwayAndComeBack` duerme 400 ms y cuenta `debugCalculationRuns`). En un runner cargado, el recálculo
puede no haber terminado —o el de la carga inicial puede caer dentro de la ventana— y la cuenta sale
corrida. El arreglo probable es esperar a una condición (el recálculo terminado) con tope, no a un reloj.

**Hecha cuando:** la suite espera condiciones y no tiempos, una semana de CI sin rescatarla, y sale de
`qa/cuarentena.json` en el mismo PR del arreglo (o en uno propio a la rama de integración).
