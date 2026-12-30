---
id: 2026-12-29-paridad-pagos-formulario
status: done
priority: medium
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/PagoDetalle.tsx
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/i18n/areas/pagos.ts
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/lecturas/pagos.ts
---
# Paridad app y web: Pagos: suscripción, monto estimado y etiquetas

**Qué gana la persona.** Los campos del formulario que faltan en la web.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-pagos-formulario`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede marcar un pago como suscripción en la web (PAGO-19, media)

- **En el iPhone:** Interruptor «¿Es una suscripción?».
- **En la web:** No existe: todo pago creado en la web es «Recurrente» y no sale en «Suscripciones».
- **Ejemplo, y prueba de cierre:** Creas Netflix en la web: no aparece en su filtro ni en el total mensual de suscripciones.
- **Arreglo:** Añadir el interruptor al formulario web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:675`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:575`, `webapp/src/client/app/Pagos.tsx:43-48`

### No se puede poner un monto estimado en la web (PAGO-20, media)

- **En el iPhone:** «Cambia cada vez»: el monto es estimado y se ajusta al pagarlo.
- **En la web:** No existe en el formulario; solo se ve la etiqueta «Estimado».
- **Arreglo:** Añadir el interruptor al formulario web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:544`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:574`, `webapp/src/client/app/PagoDetalle.tsx:141`

### No se pueden poner etiquetas a un pago planificado en la web (PAGO-23, media)

- **En el iPhone:** «Etiquetas» en «Más opciones».
- **En la web:** No existe, ni en el detalle.
- **Arreglo:** Añadir etiquetas al formulario y al detalle.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:957`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:440-535`

### La web deja elegir una moneda distinta a la de la cuenta (PAGO-27, media)

- **En el iPhone:** La moneda es la de la cuenta (solo un pago hecho desde un registro conserva la del registro).
- **En la web:** Se puede elegir cualquiera.
- **Ejemplo, y prueba de cierre:** Cuenta en soles, pago en dólares de 10: la web lo guarda en USD; al editarlo en la app pasa a la moneda de la cuenta.
- **Arreglo:** Quitar el selector o permitirlo en los dos.
- **Nota:** El cambio de moneda al guardar en la app se dedujo del código; no se probó.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1957`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:453-463`

### La web deja crear un pago sin categoría (PAGO-28, media)

- **En el iPhone:** Para guardar pide nombre, monto, categoría y cuenta.
- **En la web:** La subcategoría es opcional («Sin subcategoría»).
- **Arreglo:** Pedirla también en la web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1650-1789`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:481-486`, `webapp/src/client/app/PagoDetalle.tsx:308-316`

### Los límites de «Cada» y de los textos no coinciden (PAGO-30, baja)

- **En el iPhone:** Cada 1 a 30 días, 12 semanas, 12 meses o 5 años. Nombre y nota sin tope.
- **En la web:** Cada 1 a 99 en cualquier unidad. Nombre hasta 120 letras y nota hasta 500.
- **Ejemplo, y prueba de cierre:** Un pago cada 18 meses se puede crear en la web y no en la app.
- **Arreglo:** Mismos topes en los dos.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1006-1013`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:47-51`, `webapp/src/client/app/PagoDetalle.tsx:502`, `webapp/src/client/app/PagoDetalle.tsx:448`

### Al crear un pago, la web no dice cuándo es el primero (PAGO-52, baja)

- **En el iPhone:** «Listo. Primer pago: 5 ene» con «Ver»; además pide permiso para avisarte.
- **En la web:** «Pago creado».
- **Arreglo:** Decir la primera fecha en el aviso web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsView.swift:230-257`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:383-388`, `webapp/src/client/i18n/areas/pagos.ts:37`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-872)

- **PAGO-19 y 20:** interruptores «¿Es una suscripción?» y «Monto estimado». Netflix creado en la web sale en Suscripciones y en su total del mes.
- **PAGO-23:** etiquetas en el formulario y en el detalle.
- **PAGO-27:** sin selector de moneda; manda la de la cuenta. Un pago hecho desde un registro conserva la del registro mientras siga en su cuenta.
- **PAGO-28:** la subcategoría se pide. En uno compartido es opcional, como en la app.
- **PAGO-30:** los topes de la app (30 días, 12 semanas, 12 meses, 5 años). El nombre ya no se corta a 120: uno más largo necesita `web9_23` aplicado.
- **PAGO-52:** al crear, «Listo. Primer pago: 5 ene» con «Ver».
