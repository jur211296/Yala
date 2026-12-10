---
id: cash-flow-month-end-ignores-person-loans-dated-this-month
status: backlog
priority: low
area: cash-flow
created: 2026-12-10
updated: 2026-12-10
card: tablero-flujo-de-caja-el-prestamo-con-persona-en-1ga0
source: "Encargo prestamos-personas-2-4 (10-dic-2026), criterio 7. Hijo de 2026-12-07-maquetas-prestamos-personas-2-4"
---

# El Flujo de caja enseña los préstamos con fecha, pero tres piezas quedaron fuera

El lote de préstamos con personas puso en el Flujo de caja lo que Diego te devuelve en su fecha, y lo quita al
saldarse (`PrestamosEnFlujo`, sumado en `CashFlowPlanViewModel`). Tres piezas quedaron fuera porque sus ficheros no
estaban en el `toca:` del encargo:

1. **«Al 30» del mes en curso.** `MonthEndBalanceLogic` no suma el préstamo fechado este mes, así que el saldo de
   fin de mes del Flujo y el del Panel pueden diferir mientras el préstamo esté abierto.
2. **La línea propia.** El importe entra en el total del mes pero no tiene fila: en la captura
   `capturas/2026-12-09-prestamos-personas-2-4/11-flujo-mes-oscuro.png` «Ingresos» suma S/ 2,044.60 y la única fila es
   «Ingresos no considerados» con S/ 1,694.60; los S/ 350 de Diego no se ven. La maqueta pide una fila «Diego te
   devuelve S/ 350.00». Las filas las pintan las vistas del Flujo, que se agrupan por línea del plan.
3. **Sin fecha.** La maqueta lo pone al final del mes, en gris y fuera del «te queda». Hoy no se proyecta. La regla
   ya está en `PrestamosLogic` (con su prueba); falta que la pinte la vista.

Toca: `MonthEndBalanceLogic`, las vistas del mes del Flujo de caja (`ProjectedFlowBuilder` si la etiqueta viaja en la
ocurrencia).
