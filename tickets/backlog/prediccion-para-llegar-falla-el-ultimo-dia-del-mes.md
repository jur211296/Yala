---
id: prediccion-para-llegar-falla-el-ultimo-dia-del-mes
status: backlog
priority: low
area: "budgets, qa"
created: 2026-12-31
updated: 2026-12-31
source: Encontrado en YAL-915 al correr las pruebas de interfaz
---

# Una prueba de la predicción falla el último día del mes

## Qué pasa

`PrediccionGastoUITests.test_presupuesto_pasado_diceComoCierra_yCuantoPorDia` falla con «Falta «Para llegar…»» el 31 de diciembre
de 2026. Falla igual con la app anterior a YAL-915, así que no viene de ese cambio.

## Causa probable

Inferida, sin comprobar con otra fecha: `PrediccionGasto.porDiaParaLlegar` no da cifra cuando ya no queda cupo, y el último día el
presupuesto de la semilla «tres» ya se pasó. La app hace lo correcto; la prueba no lo contempla.

## Qué hacer

Saltar el caso el último día del mes, como ya hace antes del día 6, o fijar la fecha de la semilla. Comprobar también los días
anteriores al cierre.
