---
id: 2026-12-29-paridad-pagos-pagado-y-saltar-2
status: done
priority: medium
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/PagoDetalle.tsx
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/lecturas/pagos.ts
---
# Paridad app y web: Pagos: marcar pagado y saltar una fecha (2 de 2)

**Qué gana la persona.** Marcas un pago como pagado, saltas un mes y lo puedes deshacer desde la web.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-pagos-pagado-y-saltar-2`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede deshacer un pago marcado en la web (PAGO-06, media)

- **En el iPhone:** «Ya no está pagado» desvincula el registro y pregunta qué hacer con él; «Ver registro» lo abre.
- **En la web:** El historial dice con qué se pagó, sin acciones y sin abrir el registro.
- **Arreglo:** Añadir «Ya no está pagado» y enlazar cada fila del historial con su registro.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift:815-920`, `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:843-885`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:168-180`, `webapp/src/client/app/PagoDetalle.tsx:189-207`

### Un pago que vence hoy creado en la web llega a la Bandeja solo al abrir el iPhone (PAGO-53, media)

- **En el iPhone:** Al guardarlo, el borrador aparece al momento.
- **En la web:** El borrador lo crea el iPhone la próxima vez que se abre.
- **Ejemplo, y prueba de cierre:** Creas en la web un pago con fecha de hoy: la Bandeja de la web sigue vacía hasta que abras la app.
- **Arreglo:** Crear el borrador en el servidor al guardar.
- **Código iPhone:** `Yala/App/ViewModels/ScheduledPaymentEditorViewModel.swift:325-334`, `Yala/App/AppBootstrapper.swift:3809`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:569-590`

### Pausar con un toque solo está en la app (PAGO-32, baja)

- **En el iPhone:** «Pausar este pago» en el detalle y al mantener pulsada una fila.
- **En la web:** Hay que abrir Editar y apagar «Activo».
- **Arreglo:** Botón «Pausar»/«Reanudar» en el detalle web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:352-372`, `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift:579-612`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:534`

### El historial de la app sigue el mes elegido; el de la web, siempre hoy (PAGO-45, baja)

- **En el iPhone:** Mirando agosto, el historial va de mayo a agosto.
- **En la web:** Siempre los últimos 4 meses desde hoy.
- **Arreglo:** Pasar el mes elegido al detalle web.
- **Código iPhone:** `Yala/App/Logic/ScheduledPaymentDetailLogic.swift:34-50`
- **Código Web:** `webapp/src/worker/lecturas/pagos.ts:439-443`

### La web no dice de un vistazo cuándo vence el pago (PAGO-46, baja)

- **En el iPhone:** Una etiqueta arriba: «Vence en 3 días», «Vencido» o «diciembre ya está pagado».
- **En la web:** Solo «Próxima fecha» en la lista de datos.
- **Arreglo:** Añadir la etiqueta de estado.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift:300-375`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:137-153`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-851)

- **PAGO-06.** Cada fecha pagada ofrece «Ver registro» y «Ya no está pagado», que pregunta si se borra el registro o se deja suelto.
- **PAGO-53.** Un pago que vence hoy, o que ya venció, deja su pendiente en la Bandeja al guardarlo, y el número de la Bandeja cambia al
  momento. Necesita `webapp/supabase/web9_12_paridad_pagos.sql`; sin él, el pago se guarda igual y el pendiente lo crea el iPhone, como antes.
- **PAGO-32.** «Pausar este pago» y «Reanudar» en el detalle.
- **PAGO-45.** El historial termina en el mes elegido en la lista y mira los tres anteriores.
- **PAGO-46.** La etiqueta de arriba: «Vence en 3 días · 18 de enero», «Vencido · 12 de enero» o «Enero de 2027 ya está pagado».
