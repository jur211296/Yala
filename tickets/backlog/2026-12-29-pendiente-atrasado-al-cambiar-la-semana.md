---
id: 2026-12-29-pendiente-atrasado-al-cambiar-la-semana
status: backlog
priority: low
area: "app, web, inbox, scheduled-payments"
created: 2026-12-29
updated: 2026-12-29
source: Revisor con checklist del gate de YAL-823.
toca:
  - Yala/App/Logic/ScheduledDraftOccurrenceLogic.swift
  - Yala/Services/DraftService.swift
  - Yala/App/Services/ScheduledPaymentDraftService.swift
  - webapp/src/worker/bandejaPagos.ts
---
# Un pendiente atrasado pierde su fecha si cambia el primer día de la semana

**A quién le pasa.** Solo a quien tiene un pago cada 2 semanas o más, en varios días y con domingo, con un pendiente atrasado en la Bandeja, justo cuando cambia el día en que empieza la semana: al cambiar el ajuste, o al pasar a la 2.4 en un teléfono cuyo país empieza en domingo.

**Ejemplo.** Cada 2 semanas, domingo y miércoles, con la semana en domingo: el pendiente es del 30-dic y la próxima fecha, el 10-ene. Con la semana en lunes, el 30-dic ya no cuadra con el 10-ene y el pendiente se lee como el del 10-ene. Aprobarlo avanza el pago y el 10-ene se pierde sin pagar. Leído en el código, no ejecutado.

**Por qué no se arregló en YAL-823.** Aceptar las dos semanas lo cura, pero confunde un adelanto con un atrasado: con la próxima el 13-ene, adelantar el domingo 10 no avanzaría y el pago se podría apuntar dos veces. Hay que distinguirlos con `PagoYaRegistradoLogic.marcaDeAdelanto` en los 12 sitios que preguntan por la fecha que retiene un pendiente.

**Arreglo.** Regla estricta para lo marcado como adelanto y las dos semanas para el resto, en la app y en la web. Prueba: el 30-dic retiene su fecha con la próxima el 10-ene, y el adelanto del 10-ene avanza del 13 al 17-ene.
