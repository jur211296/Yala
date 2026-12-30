---
id: 2026-12-29-paridad-pagos-pagado-y-saltar-1
status: done
priority: high
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/PagoDetalle.tsx
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/i18n/areas/pagos.ts
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/rutasEscritura.ts
---
# Paridad app y web: Pagos: marcar pagado y saltar una fecha (1 de 2)

**Qué gana la persona.** Marcas un pago como pagado, saltas un mes y lo puedes deshacer desde la web.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-pagos-pagado-y-saltar-1`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede marcar un pago como pagado en la web (PAGO-04, alta)

- **En el iPhone:** «Ya lo pagué» deja apuntarlo ahora, con el monto editable, o elegir un registro que ya tenías («Ya lo apunté»). «Pagar ahora» adelanta el siguiente. También en el menú de cada fecha.
- **En la web:** No existe. Un aviso pide usar el iPhone.
- **Ejemplo, y prueba de cierre:** Pagaste la luz: en la app, dos toques y queda pagado con su registro. En la web sigue por pagar.
- **Arreglo:** Escritura en la web para crear el registro enlazado o enlazar uno existente, y avanzar la próxima fecha igual que la app.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift:428-525`, `Yala/App/Views/Planning/Components/ScheduledPaymentPaidSheet.swift:126-310`, `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:777-816`, `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:892`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:214`, `webapp/src/client/i18n/areas/pagos.ts:41`

### No se puede saltar una fecha ni deshacerlo en la web (PAGO-05, alta)

- **En el iPhone:** «Saltar este mes» y, en el menú de cada fecha, «Saltar», con «Deshacer».
- **En la web:** Solo se ven las fechas saltadas.
- **Ejemplo, y prueba de cierre:** Este mes no pagas el gimnasio: en la app lo saltas y deja de sumar; en la web sigue en «Por pagar».
- **Arreglo:** Escribir la fecha saltada en la web (y descartar su borrador pendiente en la Bandeja).
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift:634-761`, `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:268-300`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:183-188`, `webapp/src/client/i18n/areas/pagos.ts:41`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-851)

- **PAGO-04.** «Ya lo pagué» está arriba del detalle y en el menú de cada fecha. Se apunta ahora, con el monto editable, o se elige un registro
  que ya estaba. «Pagar ahora» adelanta la siguiente. La próxima fecha avanza con las reglas del iPhone, el pendiente de la Bandeja se guarda
  o se descarta, y el aviso «Apuntaste S/ 120.00 en BCP» trae «Deshacer».
- **PAGO-05.** «Saltar este mes» arriba y «Saltar» en cada fecha, con «Deshacer» en el aviso y «No saltar» en el menú. Descarta su pendiente.
- **Queda fuera, porque la base no lo deja:** mover un pago de un grupo o elegir un registro que es de un grupo.
