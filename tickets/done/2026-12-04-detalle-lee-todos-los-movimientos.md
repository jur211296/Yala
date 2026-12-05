---
id: 2026-12-04-detalle-lee-todos-los-movimientos
status: done
priority: low
area: "statistics, performance"
created: 2026-12-04
updated: 2026-12-04
card: tablero-pulido-2-3-1-favorito-marcado-al-cerrar-xrcy
source: "encargo pulido 2.3.1 (barrido de QA de 2.3.1)"
---

# El detalle (Estadísticas) lee todos los movimientos en cada carga

## Hecho cuando

Predicado en el `FetchDescriptor`, test de equivalencia y medida antes/después. Si comparte el modelo con una vista que necesita todo, se limita el cambio y se explica.

## Resolución

No se puso predicado. `DetailContainerViewModel.allTransactions` lo comparten todas las pestañas del detalle: Registros (todo el historial), Tendencias y la comparación con el período anterior. Recortar la lectura a un período les quitaría datos. Lo que sí se puede hacer sin cambiar lo que ve nadie es leer por tramos y ceder el hilo, como el Panel (`PanelViewModel.fetchTransactionsInSlices`): queda en `2026-12-04-detalle-lectura-por-tramos`.
