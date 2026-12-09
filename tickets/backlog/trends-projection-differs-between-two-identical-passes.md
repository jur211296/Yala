---
id: trends-projection-differs-between-two-identical-passes
status: backlog
area: "statistics"
priority: low
created: 2026-12-07
updated: 2026-12-07
source: lote de ajustes 2.3.1 (2026-12-07-lote-ajustes-2-3-1)
---

# La proyección de la tarjeta de tendencia cambia entre dos pasadas idénticas

Medido el 7-dic en el simulador, con la semilla de volumen (3.100 registros, una cuenta en dólares) y los mismos datos
en memoria: dos pasadas de cálculo de Estadísticas de una vez (`StatisticsRecalculation.run`), una tras otra y sin nada
que escriba entre medias, dieron una `projection` distinta 3 de 16 veces (Este mes y Este año). También cambia el orden
de algunas listas de Resumen (`InsightData.ruleBasedInsights` y otras que salen de recorrer diccionarios).

No lo introduce el lote de ajustes: pasa sin tramos de por medio, y el cálculo de la proyección (`calculateProjection`,
`calcularProyeccionPendiente`) no se tocó.

## Qué mirar

- Si la proyección lee algo que cambia entre pasadas: la memoria de filas de tasas de `CurrencyConverter` (se retira en
  la siguiente vuelta del hilo principal) o el `now` que cada pasada toma por su cuenta.
- Si el orden de Resumen sale de un `Dictionary` o un `Set` sin ordenar: la pantalla puede reordenar tarjetas entre dos
  recálculos con los mismos datos.

Para reproducirlo: `YalaTests/LoteAjustes231/EstadisticasPorTramosTests`, comparando `projection` de dos `run` seguidos
(el test lo dejó fuera de la paridad por esto).
