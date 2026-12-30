---
id: 2026-12-29-rendimiento-lote-3
status: backlog
priority: medium
area: "transactions, panel, performance"
created: 2026-12-29
updated: 2026-12-29
source: Análisis de rendimiento en el iPhone 14 (YAL-845).
toca: Yala/Services/Spotlight/SpotlightIndexService.swift, Yala/App/Logic/FotoWidgetsArranque/, Yala/App/Views/Reports/FinancialReportView.swift, Yala/App/Views/Panel/PanelView.swift, Yala/App/ViewModels/NewTransactionViewModel.swift, YalaTests/, qa/coverage/
---
# Guardar un gasto: el Panel se congela justo mientras el gasto vuela a su fila

**Decidido por Jürgen (30-dic-2026).** Los seis arreglos de fluidez se hacen en dos sesiones. Este va en la segunda sesión, con los otros cuatro (lotes 3 a 6).

**Qué ve la persona.** Guarda un gasto, la fila vuela a «Últimos registros» y se ve bien, pero durante más de medio segundo la app no responde al dedo.

La medición: `docs/rendimiento/2026-12-29-iphone14/` (iPhone 14, iOS 27.2, Yala Dev en Release-Dev, 3.100 movimientos de muestra, 29-dic-2026, todo por Wi-Fi). Las cifras son «peor congelamiento» del hilo principal.

**Medido.**

| Momento | Ahora | Sin las animaciones nuevas |
|---|---|---|
| Tocar «Guardar» | 380 ms | 239 ms |
| El vuelo y lo que sigue | **687 ms** | 788 ms |
| Abrir el formulario | 436 ms | – |

El vuelo no se traba porque lo mueve Core Animation; lo que se traba es el resto. Una muestra por lado.

**Causas (trazas `con3-guardar` y `con3-formulario`).**
- Spotlight vuelve a leer todos los movimientos en el hilo principal (`SpotlightIndexService.readSlice`, `:250`, llamado desde `desiredEntries`, `:232`): ~294 ms, 2 s después de guardar, encima del vuelo y de la recarga del Panel. Va por tramos, pero cede solo 1 ms entre uno y otro.
- Reportes, montada y oculta, evalúa su `body` (`FinancialReportView.swift:173`): ~96 ms.
- Al abrir el formulario: `NewTransactionViewModel.loadData` (`:437-451`), ~64 ms, y el Panel de debajo cuenta sus movimientos en cada `body` (`PanelView.userRecordCount`, `:198`, para «Empieza con tu último mes»).

**Propuesta.** Spotlight espera a que la app esté quieta o lee en un contexto de segundo plano; si solo cambió un registro, indexa ese. Reportes oculta no se evalúa (`PaginaOcultaEspera`). El recuento del Panel se guarda con la carga y no se repite en el `body`.

**Listo cuando**, en el iPhone 14 con la misma semilla y mediana de 3: el tramo del vuelo ≤ 350 ms y abrir el formulario ≤ 300 ms, y un gasto nuevo sigue saliendo en la búsqueda de iOS (test de Spotlight en verde).
