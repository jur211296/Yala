---
id: loans-show-as-group-expense-share-in-month-detail
status: backlog
priority: low
area: cash-flow
created: 2026-12-22
updated: 2026-12-22
source: "Encargo 2026-12-22-arreglos-chicos-app-2212 (YAL-698)"
---

# En el detalle del mes, un préstamo sale como «Parte de gastos de grupo que no es tuya»

Con los grupos fuera del saldo, prestar S/ 500 baja el cierre del mes y el Flujo de caja lo explica en la fila «Parte de
gastos de grupo que no es tuya». No es un gasto de grupo. Pasa con lo ya prestado (`FlujoPartidaDeSaldo.explicadoPorMes`, rama
`suprimida`) y, desde YAL-698, con lo que tiene fecha por delante, que usa el mismo motivo para no cambiar de nombre al pasar.

Falta: un motivo propio («Préstamos con personas») en los 16 idiomas, para los dos casos. Leído en el código, sin captura.
