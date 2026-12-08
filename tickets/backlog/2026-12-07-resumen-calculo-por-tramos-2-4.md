---
id: 2026-12-07-resumen-calculo-por-tramos-2-4
status: backlog
priority: low
area: "statistics, performance"
created: 2026-12-07
updated: 2026-12-07
owner: frank
card: tablero-resumen-de-estadisticas-partir-su-calcul-hxa0
source: "lote de ajustes 2.3.1 («Lo que queda») y lote de arreglos del barrido final de 2.3.1 para 2.4 (arreglo 5)"
---

# Resumen de Estadísticas: partir su cálculo por tramos

## Qué le pasa a quien usa Yala

Al entrar en Estadísticas, el tramo más largo de la primera pasada sigue siendo el cálculo de Resumen: mientras dura, el
hilo principal no pinta ni atiende toques. Con 3.100 registros son ~82-88 ms en el simulador; en un teléfono más lento o
con más historial, una pequeña traba al entrar.

## Qué se midió (lote de ajustes 2.3.1, 7-dic-2026)

- El lote partió Tendencias en cuatro tramos y Resumen en dos (sus datos; la Salud Financiera). El bloqueo más largo de
  la entrada bajó de 136-143 ms a 82-90 ms (`StatisticsRecalculation.runInSteps`).
- Lo que queda de una pieza es `InsightsViewModel.calculateInsightsData`, que llama a `InsightsCalculator.calculate`
  entero (filtro, intervalos, dos flujos de caja, variaciones, promedios y el resto de sus calculadoras).

No se volvió a medir en el lote del barrido final: la cifra es la del lote de ajustes.

## Por qué no entró en el lote del barrido final

El encargo pedía hacerlo solo si quedaba pequeño y seguro. Partirlo por dentro exige editar
`Yala/App/Logic/Calculators/InsightsCalculator.swift` (1.205 líneas), que no estaba en el `toca:` del lote; hacerlo desde
`InsightsViewModel` sin tocar el calculador no parte nada.

## Propuesta

1. Encargo propio con `InsightsCalculator.swift` en el `toca:`.
2. Separar `calculate` en tramos con el mismo orden (filtro e intervalos · flujos de caja y variaciones · promedios y
   resto) y ceder el hilo entre ellos, con el molde de `runInSteps` (cancelado a medias, no publica).
3. Prueba de igualdad con la pasada de una vez en Este mes, Mes pasado, Este año y Todo el tiempo, con mutante (molde
   `YalaTests/LoteAjustes231/EstadisticasPorTramosTests`).

## Hecho cuando

El tramo de Resumen cede el hilo entre sus calculadoras y una prueba con mutante muestra que las cifras de Resumen y la
Salud Financiera son iguales a las de antes.
