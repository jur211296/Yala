---
id: 2026-12-04-detalle-lectura-por-tramos
status: backlog
priority: low
area: "statistics, performance"
created: 2026-12-04
updated: 2026-12-04
source: "encargo pulido 2.3.1"
---

# El detalle de Estadísticas lee todos los movimientos de una vez

`DetailContainerViewModel.loadData` lee la tabla entera en el hilo principal. No se le puede poner un predicado de período porque Registros, Tendencias y la comparación necesitan todo el historial. Con un historial grande, eso bloquea la pantalla.

## Hecho cuando

La carga va por tramos y cede el hilo entre uno y otro, con el molde de `PanelViewModel.fetchTransactionsInSlices` (tramos de 1.500 por fecha + instante de creación, `<=` en el borde, descarte por identidad). Hay un test de que el resultado es el mismo que la lectura de una vez y una medida antes/después en el iPhone 14 con 16 k movimientos.
