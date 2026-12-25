---
id: pago-personal-atrasado-unido-a-un-cargo-se-come-la-proxima-fecha
status: done
priority: medium
area: "scheduled-payments, inbox"
created: 2026-12-22
updated: 2026-12-24
card: YAL-748
source: "revisor con checklist de YAL-705"
---

# Un pago planificado personal atrasado que absorbe un cargo de otro día se salta la próxima fecha

Leído en el código, sin reproducir. En los gastos de grupo se arregló en YAL-705; los personales quedaron igual porque ese
encargo pedía no cambiarlos.

## Cómo pasa

1. «Netflix» vence el 20-nov. La persona lo descarta (la próxima fecha pasa al 20-dic) y lo devuelve a pendientes.
2. Llega el cargo con fecha 21-nov y se une: el borrador toma la fecha del banco.
3. Al aprobar, el 21-nov no es una fecha del pago, así que se avanza del 20-dic al 20-ene. Diciembre se pierde.

## Arreglo propuesto

En `ScheduledPaymentDraftService.recordPaidOccurrence`, quitar la condición `.groupScheduledExpense`: con un registro de unión
cuyo `holderIsPlanned`, la ocurrencia es `holderBefore.date` también en los personales. Moldes de prueba, en
`CruceCorreoGastoGrupoTests`: `atrasado_noAvanzaLaProxima` y `atrasadoConElCargoDeLaProximaFecha` (varios días por semana).

## Resuelto (2026-12-24, YAL-748)

La fecha que dice qué ocurrencia es un borrador sale de un solo sitio (`InboxDraft.scheduledOccurrenceDate`) en los personales y en
los de grupo. El detalle, en `grupos-y-saldo-de-tarjeta`.
