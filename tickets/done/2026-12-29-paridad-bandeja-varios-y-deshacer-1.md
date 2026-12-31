---
id: 2026-12-29-paridad-bandeja-varios-y-deshacer-1
status: done
priority: medium
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/bandejaMotor.ts
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/lecturas/bandeja.ts
---
# Paridad app y web: Bandeja: varios a la vez y deshacer (1 de 2)

**Qué gana la persona.** Eliges varios, deshaces un descarte y lo haces recurrente.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-varios-y-deshacer-1`: ahí está cada diferencia con su captura.

## Arreglos

### La web no tiene selección de varios pendientes (BAN-14, media)

- **En el iPhone:** Seleccionas varios o todos y les cambias cuenta o categoría, los guardas, descartas, eliminas o devuelves a pendientes.
- **En la web:** Solo «Guardar los completos».
- **Ejemplo, y prueba de cierre:** Diez gastos sin categoría que son del mismo tipo: en la app se arreglan de una vez; en la web, uno por uno.
- **Arreglo:** En la web: casillas y barra de acciones, como en Registros.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxBulkActionsSheet.swift:74`, `Yala/App/Views/Inbox/InboxView.swift:337`, `Yala/App/Views/Inbox/InboxView.swift:800`
- **Código Web:** `webapp/src/client/app/Bandeja.tsx:263`

### No se pueden poner ni cambiar cuotas en la web (BAN-17, media)

- **En el iPhone:** En cualquier gasto con tarjeta de crédito eliges, cambias o quitas las cuotas.
- **En la web:** Solo conserva y enseña las que trajo el estado de cuenta.
- **Ejemplo, y prueba de cierre:** Una laptop de S/ 3,600 en 12 cuotas llega por Apple Pay: en la web se guarda como un solo pago.
- **Arreglo:** En la web: añadir el selector de cuotas al detalle del pendiente. Nuevo registro de la web tampoco lo tiene, así que conviene hacer uno que sirva para los dos.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1302`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1320`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:247`, `webapp/src/worker/escrituraBandeja.ts:192`, `webapp/src/worker/lecturas/bandeja.ts:208`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-877)

- **BAN-14:** «Seleccionar» en Pendientes y Archivados, con barra para poner cuenta o categoría, guardar, descartar, volver a pendientes y eliminar. Diez gastos sin categoría se completan de una vez.
- **BAN-17:** fila «Cuotas» en el detalle de un gasto con tarjeta de crédito, con la misma hoja que «Nuevo registro». La laptop de S/ 3,600 se guarda en 12 cuotas de S/ 300.

Pruebas: `webapp/test/paridad3-bandeja/`. Capturas: `capturas/2026-12-30-paridad3-bandeja/`.
