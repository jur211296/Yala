---
id: 2026-12-10-cuotas-escenarios-fuera-de-p04
status: backlog
priority: low
area: planning
created: 2026-12-10
updated: 2026-12-10
source: Lote P04 de Cuotas 2.4 (encargo 2026-12-10-cuotas-2-4-construir), Paso 0, decisión 8. Escenarios del mapa del artifact https://claude.ai/artifact/PEFrKAsposvrs8jDtEcade que el lote no construyó. Ticket padre tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md
---
# Cuotas: los escenarios que P04 dejó fuera

P04 construyó la compra en cuotas con tarjeta (campos del gasto) y el préstamo del banco (campos del pago planificado).
Estos escenarios del artifact piden un modelo o un flujo propio y no entraron. Cada uno se decide antes de construirlo.

## Qué falta, para la persona

1. **Pagar por adelantado o cancelar toda la deuda** de una compra en cuotas: hoy la compra sigue facturando cuotas
   hasta la última.
2. **Devolución** de una compra en cuotas: el gasto se puede borrar, pero no hay «devuelta a medias».
3. **Editar el monto de una cuota concreta** (el banco cobró otra cifra un mes): hoy el plan es uno para todas.
4. **Importar «cuota 3/10» desde el correo del banco**: la captura no reconoce que el cargo es una cuota de una compra
   ya registrada.
5. **Adelanto parcial y refinanciación de un préstamo del banco**: cambian el calendario a mitad.
6. **Aviso del planificado «Pagar Visa» duplicado** cuando además hay cuotas dentro del pago de la tarjeta.
7. **«Préstamo recibido»**: registrar la entrada del dinero del préstamo junto con el préstamo.
8. **El interés de una cuota de tarjeta** anotado cada corte como propuesta en la Bandeja (pide `InboxDraft`).
9. **La fila «En cuotas, por venir» en la ficha de la tarjeta** (`HojaCuentaTarjetaEstado`): el dato ya lo calcula
   `CreditCardStatementLogic.Statement.upcomingInstallments`.

## Criterio

Cada punto, cuando se construya, con su prueba y su mutante en rojo como en `YalaTests/Cuotas24/`.
