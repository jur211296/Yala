---
id: 2026-12-29-paridad-pagos-avisos-logo-y-grupo
status: done
priority: medium
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/PagoDetalle.tsx
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/app/PagosCalendario.tsx
  - webapp/src/worker/escrituraPlanificacion.ts
---
# Paridad app y web: Pagos: avisos, logo y compartido

**Qué gana la persona.** Eliges cuándo te avisa, sale el logo y se comparte con un grupo.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-pagos-avisos-logo-y-grupo`: ahí está cada diferencia con su captura.

## Arreglos

### No se pueden elegir los avisos de un pago en la web (PAGO-21, media)

- **En el iPhone:** Avisar el día del vencimiento y también 1, 2, 3, 5, 7, 14 o 30 días antes.
- **En la web:** Se ven en el detalle, sin poder cambiarlos.
- **Arreglo:** Añadir los dos avisos al formulario web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1391-1435`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:154-156`, `webapp/src/worker/escrituraPlanificacion.ts:576-577`

### Un pago creado en la web avisa menos que uno creado en la app (PAGO-22, media)

- **En el iPhone:** Por defecto avisa el día y 3 días antes.
- **En la web:** Por defecto avisa solo el día.
- **Ejemplo, y prueba de cierre:** Alquiler el 5 de enero: creado en la app avisa el 2 y el 5; creado en la web, solo el 5.
- **Arreglo:** Poner 3 días antes por defecto en la web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:134`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:576-577`

### No se puede crear un pago compartido con un grupo en la web (PAGO-24, media)

- **En el iPhone:** «¿Es un gasto compartido?»: grupo, moneda y división; suma solo tu parte y muestra «Compartido».
- **En la web:** No existe; un pago de grupo se ve, pero no se edita ni se distingue en la lista.
- **Ejemplo, y prueba de cierre:** Internet de S/ 120 entre 3: la app apunta S/ 40 tuyos y el gasto en el grupo.
- **Arreglo:** Llevar el reparto al formulario web; antes, mostrar la etiqueta «Compartido».
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:592`, `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:692-829`, `Yala/App/Views/Planning/ScheduledPaymentRowView.swift:75`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:475-476`, `webapp/src/client/app/PagoDetalle.tsx:435-436`

### Los pagos no llevan logo en la web (PAGO-25, media)

- **En el iPhone:** Logo del comercio o del banco automático, elegido a mano o una imagen propia; salen en la lista, el detalle y el calendario.
- **En la web:** Un ícono de la categoría.
- **Ejemplo, y prueba de cierre:** Netflix sale con su logo en la app y con un ícono genérico en la web.
- **Arreglo:** Servir los logos en la web; la imagen propia necesita guardarse en la nube.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:636`, `Yala/App/Views/Planning/MerchantLogoPicker.swift:1`, `Yala/App/Views/Planning/LogoPropio/PagoLogoPropio.swift:1`, `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:596-764`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:100-116`

### El asistente paso a paso para crear un pago no está en la web (PAGO-26, media)

- **En el iPhone:** Pregunta a pregunta: qué es, nombre, cuenta, monto, si se comparte, frecuencia, día y aviso; con resumen final.
- **En la web:** Un formulario directo, sin la frase que resume lo elegido.
- **Arreglo:** Como mínimo, la frase resumen («S/ 45 cada mes, el día 5. Primer pago: 5 ene») en el formulario web.
- **Código iPhone:** `Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoLogica.swift:20-80`, `Yala/App/Views/Planning/AsistentePagoPlanificado/NuevoPagoPlanificadoHoja.swift:28`, `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1703-1738`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:358-551`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-872)

- **PAGO-21 y 22:** aviso el día y de 1 a 30 días antes. Uno nuevo avisa el día y 3 días antes.
- **PAGO-24:** se comparte con un grupo desde la web (grupo, moneda, división y personas). Suma solo tu parte y lleva «Compartido». Cuando vence, «Apuntar en el grupo» crea el gasto entero y mueve la fecha. Necesita `web9_23` aplicado.
- **PAGO-25:** los logos son los de la app, por el nombre o elegidos a mano, en la lista, el detalle y el calendario. La foto propia sube al mismo sitio que usa el iPhone y se recorta al centro, sin ajustarla a mano. Subirla necesita `web9_23`.
- **PAGO-26:** la frase resumen en el formulario, que es el mínimo que pide el ticket. El asistente paso a paso no se hizo.
