---
id: scheduled-payment-start-date-is-ignored-by-the-calendar
status: backlog
priority: medium
area: "scheduled-payments, dates"
created: 2026-10-14
updated: 2026-11-29
source: "auditoría UX 2.2 · lote 10 (pagos planificados)"
---

# La «Fecha de inicio» de un pago no limita su calendario: la lista enseña fechas anteriores

Visto por la review adversarial del lote 10 (2026-10-14), en el código: el calendario de un pago (`ScheduledPaymentDateCalculator.applyPostFilters`) solo descarta las fechas anteriores a `createdAt`, no a la fecha de inicio, que no se guarda aparte (es el primer `nextDueDate`). Un pago creado hoy con inicio el 1 de enero enseña en la lista y en los totales las fechas de noviembre y diciembre, que nunca generan borrador. Relacionado: si la fecha de fin cae antes de la primera fecha del pago, el editor guarda la de inicio como primer vencimiento y nace un borrador ese día. Arreglarlo bien pide guardar la fecha de inicio (campo nuevo, migración y sync).

## Hecho cuando

Las fechas anteriores a la de inicio no salen en la lista, el calendario ni los totales, con test.

## Arreglo parcial (2026-11-29, encargo del calendario opción A)

Hecho sin campo nuevo: mientras un pago no tiene pagos ni saltos, su próxima fecha (`nextDueDate`) es la de inicio, y
ninguna fecha **futura** anterior a ella sale en el calendario, la lista ni los totales (`ScheduledPayment.knownStartDate`
→ `PaymentParams.startDate` en `ScheduledPaymentDateCalculator`; mismo port en `shared-core/src/logic/schedule.ts`, que
usan Yala web y el conector de Claude). Tests: `YalaTests/CalendarioPagosOpcionA/FechaDeInicioTests`.

Por qué solo las futuras: `processDuePayments` avanza la próxima fecha sin escribir `lastPaidDate` cuando ya hay un
movimiento enlazado a esa fecha (`hasLinkedTransaction`). Una fecha que ya pasó y quedó antes de la próxima puede ser un
pago hecho; quitarla lo escondía (medido con la semilla de desarrollo: Internet, iCloud+ y Seguro desaparecían del mes).
Una fecha futura no se procesa nunca sin pagarla o saltarla, y eso apaga el límite.

**Lo que queda (residual):** un pago creado hace tiempo con inicio más allá de su primera fecha tras crearlo (creado el
1-oct, inicio el 1-dic) sigue enseñando como vencidas las fechas ya pasadas entre su creación y hoy (el 1-nov). Los
campos actuales no distinguen esa fecha de un pago hecho con movimiento enlazado. Cerrarlo pide guardar la fecha de inicio
(decisión de Jürgen del 26-oct: campo nuevo en CloudKit, migración y sync). Por eso el ticket y la card siguen abiertos.
