---
id: 2026-12-30-web-deleting-a-scheduled-payment-leaves-it-in-the-cash-flow-line
status: backlog
priority: low
area: "web, statistics"
created: 2026-12-30
updated: 2026-12-30
source: YAL-863, al portar los pagos de una línea a la web.
toca:
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/escrituraFlujo.ts
---
# Al eliminar un pago planificado en la web, su línea del Flujo de caja se queda sin ese monto

**Qué le pasa a la persona.** En el iPhone, eliminar un pago que suma en una línea del Flujo de caja lo saca de la línea y, si era el único, la deja en monto fijo con lo que tenía (`FlujoPagosDeLineaLogica.alBorrarPago`). En la web el pago se elimina y la línea lo conserva apuntado: sale como «Pago que ya no está» y el límite baja sin avisar.

**Arreglo.** Que `BORRAR_PAGO` suelte el pago de sus líneas, con `sinPagos` de `escrituraFlujo.ts`. Lo ideal es la misma escritura; `web_delete_scheduled_payment` (web6_01) no toca `cashflow_lines`.

**Cómo se sabe que está listo.** Una línea con un solo pago de S/ 45: al eliminarlo en la web queda en monto fijo de S/ 45, como en la app.
