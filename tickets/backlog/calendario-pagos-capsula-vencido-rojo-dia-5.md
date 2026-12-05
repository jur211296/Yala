---
id: calendario-pagos-capsula-vencido-rojo-dia-5
status: backlog
priority: medium
area: "scheduled-payments, testing"
created: 2026-12-05
updated: 2026-12-05
owner: frank
source: "gate del encargo Tirones 2.3.1 · 5 (5-dic-2026)"
---

# El test del calendario de pagos espera la cápsula «Vencido» y no sale (día 5)

`CalendarioPagosOpcionAUITests/test_calendar_monthInThreeCapsules_andTheDayListCarriesItsTotal` falla el 5-dic-2026 en el
simulador (`Yala Dev`, iPhone 17 Pro). Mensaje: «Con fechas vencidas falta su cápsula.»
(`YalaUITests/CalendarioPagosOpcionA/CalendarioPagosOpcionAUITests.swift:47`).

**No lo trae ningún cambio en curso.** Falla igual sobre `origin/2.3.1` limpio (`4ca8b52b27`), corrido aislado el mismo día.
Se encontró en el gate del PR de tirones 2.3.1 · 5, que no toca el calendario ni el cálculo de vencidos.

## Lo que se sabe

- El test siembra con `scheduledSeedDay: 1`. El primer pago de la semilla vence el día 3
  (`tickets/done/2026-12-01-ui-en-rojo-nueve-tandas-2-3.md`). Del día 5 en adelante afirma que existe
  `scheduled_calendar_total_overdue`.
- La cápsula sale solo si `ScheduledPaymentCalendarLogic.monthTotals` suma algo en `overdue`
  (`Yala/App/Views/Planning/ScheduledPaymentsListView.swift:543`). Pagado y por pagar sí aparecen.
- El arreglo del 1-dic se escribió un día 1: el caso «día 5 o más» no se había corrido con fecha real hasta hoy.
- Sin medir: si la semilla con día forzado deja el pago del día 3 como pendiente del mes (con su `createdAt` el día 1),
  o si `isOverdue` se calcula con otra fecha que la del sistema. `tickets/done/2026-12-04-pagos-planificados-atrasados-multi-dia.md`
  cambió hace un día cómo se cuentan los atrasados: es lo primero que hay que mirar.

## Hecho cuando

El test pasa un día 5 o posterior con la fecha real, o cambia su afirmación con el motivo escrito. Mientras tanto, cualquier
gate que lo elija lo verá en rojo: no es una regresión del PR que lo corra.
