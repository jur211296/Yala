---
id: 2026-12-05-pago-de-varios-dias-ventana-del-arranque-toma-el-registro-de-otro-dia
status: done
priority: medium
area: "pagos planificados"
created: 2026-12-05
updated: 2026-12-06
card: tablero-un-pago-de-varios-dias-lunes-y-jueves-sa-p8g6
source: "revisor con checklist del lote de pruebas y pulido del 5-dic (ítem ocurrencia-de-pago-planificado)"
---

# Pago de varios días: el arranque da el jueves por pagado con el registro del lunes

## Qué pasa

Pago planificado de lunes y jueves. La persona paga la clase del lunes con uno o dos días de retraso (miércoles o
viernes) y, desde «Ya lo pagué» o aprobando el pendiente con esa fecha, enlaza ese registro al lunes. La próxima fecha
avanza bien al jueves y la fecha de pago queda por debajo (lotes nocturno A y de pruebas del 5-dic).

En el arranque siguiente, `ScheduledPaymentDraftService.processDuePayments` pregunta `hasLinkedTransaction(for:on:)`
por el jueves. Su ventana va del miércoles a las 00:00 al sábado a las 00:00 y encuentra ese registro, que pagó el
lunes: el jueves se da por pagado y la próxima fecha salta al lunes siguiente sin dejar pendiente.

No lo introdujo ningún lote reciente: la ventana de ±1 día existe para que un pago hecho un día antes o después cuente
como el de su fecha. Lo que falla es que en un pago de varios días por semana esa ventana alcanza a otra ocurrencia.

## Arreglo propuesto (sin hacer)

- Apuntar en el registro la ocurrencia que pagó y mirar esa marca en lugar de la fecha, o
- descartar en la ventana los registros que ya se asignaron a una ocurrencia anterior.

Descartado: «solo cuenta un registro más cerca de la próxima fecha que de otra ocurrencia». No resuelve los dos casos:
el miércoles está a 1 día del jueves y a 2 del lunes, y el viernes a 1 del jueves y a 3 del lunes siguiente.

Va con dos pruebas en el molde de `YalaTests/PruebasYPulido5Dic/AsociarConFechaPosteriorNoSeComeElJuevesTests`: un
registro del miércoles y otro del viernes asociados al lunes; el arranque tiene que dejar el pendiente del jueves.
Revisar también el camino de aprobar (`handleDraftApproved`), que comparte la ventana.

## Qué se hizo (lote de estabilidad 2.3.1, 2026-12-06)

- **Descarte en la ventana, sin campo nuevo** (`ScheduledPaymentDraftService.transactionPaidByPreviousOccurrence`): en un
  pago semanal de varios días, si la ocurrencia anterior quedó pagada (la fecha de pago llega a ella y no está saltada),
  su registro es el primero enlazado desde su víspera, y ese no cuenta para la siguiente. Apuntar la ocurrencia en el
  registro habría sido un campo nuevo del modelo (migración y sincronización).
- Vale para el arranque (`processDuePayments`) y para aprobar (`recordPaidOccurrence`), que comparten
  `hasLinkedTransaction`. Asociar mira el mismo día, no la ventana, y no cambia.
- Solo semanales de varios días: con un día por semana o mensual las ventanas no se cruzan, y el diario no cambia.
- Pruebas: `YalaTests/Estabilidad231/PagoDeVariosDiasNoSeComeElJuevesTests` (miércoles y viernes asociados al lunes,
  aprobar con fecha del miércoles, y el control del jueves adelantado con el lunes al día). Con el arreglo quitado caen
  las tres primeras y el control sigue verde.
