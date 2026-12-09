---
id: 2026-12-04-pago-semanal-varios-dias-avanza-una-semana
status: done
priority: medium
area: planning
created: 2026-12-04
updated: 2026-12-05
source: encontrado en el encargo de pagos planificados atrasados (4-dic); card tablero-un-pago-planificado-de-lunes-y-jueves-av-lr0k
---

# Un pago planificado de lunes y jueves avanza de lunes en lunes

## Qué ve quien usa Yala

Un pago semanal con varios días elegidos (lunes y jueves) solo deja pendiente en la Bandeja, y avisos, el primero de los
días: la próxima fecha va de lunes en lunes. El calendario de Planificación sí pinta los jueves, y «Pagar ahora» los
puede crear a mano.

## Causa (medida)

`ScheduledPaymentDraftService.advanceToNextDueDate`, rama `.weekly`, suma `recurrenceInterval` semanas a la próxima
fecha sin mirar `selectedWeekdays`. `processDuePayments` solo materializa la próxima fecha.

## Qué haría falta

Que el avance semanal vaya al siguiente día elegido con la regla de `ScheduledPaymentDateCalculator.weeklyDates`, y que
la vuelta atrás de `ScheduledDraftOccurrenceLogic` (que desde el 4-dic ya conoce los días) siga casando. Pasa por el
revisor con checklist (ítem `ocurrencia-de-pago-planificado`). Ojo con lo guardado: los pagos ya creados tienen la
próxima fecha en el primer día; avanzar bien a partir del siguiente vencimiento no necesita migración.

## Del mismo tramo (revisor con checklist, 4-dic), anteriores a este arreglo

- `ScheduledPaymentDraftService.recordPaidOccurrence` (aprobar un pendiente) da por cubierta una ocurrencia atrasada si
  hay OTRO registro enlazado a ±1 día. Con un pago diario, o semanal de días seguidos (lunes y martes), el registro del
  día de al lado cuenta y la próxima fecha avanza de más. Asociar ya mira solo el mismo día.
- `RecurringFromRecordService.link` escribe `lastPaidDate` con la fecha del registro; si queda por encima de la próxima
  fecha, el arranque siguiente salta la vigente sin pendiente (`processDuePayments`, «ya pagado ese día o después»).
- Asociar la fecha VIGENTE con un registro tardío (la hoja ofrece registros hasta 15 días después) deja la fecha de pago
  en la del registro: con un pago semanal, el 7 asociado con un registro del 15 avanza al 14 y el arranque siguiente
  salta el 14. Mismo arreglo que el de arriba: la fecha de pago no puede quedar por encima de la próxima fecha.


## Hecho (lote nocturno A, 5-dic)

- `advanceToNextDueDate`, rama semanal: con varios días elegidos va al siguiente día elegido
  (`ScheduledPaymentDateCalculator.nextMultiWeekdayDate`, la regla de `weeklyDates` con el intervalo por semanas
  ancladas). Con un solo día, o sin días, sigue saltando `recurrenceInterval` semanas. Sin migración: los pagos ya
  guardados corrigen desde su próximo vencimiento.
- `ScheduledDraftOccurrenceLogic` no se tocó: `isMultiWeekdayOccurrence` ya ancla en la semana de la próxima fecha y
  casa con el avance nuevo (lo comprobó el revisor con checklist).
- **Hallazgo del revisor (ronda 1), arreglado en el camino de aprobar.** Con la próxima fecha a 3-4 días, aprobar el
  lunes con la fecha cambiada al viernes dejaba la fecha de pago por encima del jueves, y el arranque siguiente saltaba el
  jueves sin pendiente. Ahora, si al avanzar la fecha de pago quedara en la próxima fecha o después, queda en la
  ocurrencia resuelta (`ScheduledPaymentDraftService.paidDateBelowNextDue`).
- **El mismo hallazgo en «Ya lo pagué → elegir el registro» (`ScheduledPaymentsViewModel.associateTransaction`) queda
  abierto**: ese fichero está fuera del `toca:` del lote. No es una regresión: antes del arreglo el jueves tampoco dejaba
  pendiente. Se arregla con la misma función (`paidDateBelowNextDue`) tras su `advanceToNextDueDate`. Va en
  «Del mismo tramo».

Pruebas: `YalaTests/LoteNocturnoA/PagoSemanalVariosDiasTests` (calculador, paridad con el calendario de Planificación,
servicio, un solo día) y `PagoSemanalVariosDiasAprobarTests` (aprobar con fecha posterior deja el jueves; la regla de la
fecha de pago).
