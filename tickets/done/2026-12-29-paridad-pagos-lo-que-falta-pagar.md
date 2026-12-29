---
id: 2026-12-29-paridad-pagos-lo-que-falta-pagar
status: done
priority: high
area: "web, panel, scheduled-payments"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/app/panel/Tarjetas.tsx
  - webapp/src/worker/data.ts
  - webapp/src/worker/lecturas/pagos.ts
---
# Paridad app y web: «Por pagar» suma lo mismo en los dos lados

**Qué gana la persona.** El total incluye lo vencido y usa el mismo tramo en Panel y en Pagos.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-pagos-lo-que-falta-pagar`: ahí está cada diferencia con su captura.

## Arreglos

### La cifra grande del mes no incluye lo vencido en la web (PAGO-02, alta)

- **En el iPhone:** «Te falta pagar» suma todo lo que falta, también lo vencido.
- **En la web:** «Por pagar» deja fuera lo vencido, que va aparte en una línea pequeña.
- **Ejemplo, y prueba de cierre:** Un pago vencido de S/ 100 y otro que vence mañana de S/ 200. App: «Te falta pagar S/ 300». Web: «Por pagar S/ 200» y «Vencido S/ 100».
- **Arreglo:** En la web, sumar por pagar y vencido en la cifra grande y dejar lo vencido como detalle.
- **Nota:** En la vista Calendario de la app, las cápsulas sí van separadas como en la web.
- **Código iPhone:** `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:121-194`, `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:180-242`
- **Código Web:** `webapp/src/worker/lecturas/pagos.ts:248-255`, `webapp/src/client/app/Pagos.tsx:280-308`

### «Por pagar» suma cosas distintas (PANEL-03, alta)

- **En el iPhone:** Lo que falta pagar del mes a la vista, incluidos los vencidos sin pagar. Con «Mes pasado» enseña ese mes.
- **En la web:** Lo que vence en los próximos 30 días desde hoy, sin los vencidos. No cambia con el período.
- **Ejemplo, y prueba de cierre:** 29 de diciembre, con la luz de 120 vencida el día 10 y el alquiler de 1,500 el 5 de enero: el iPhone dice 120 por pagar; la web, 1,500.
- **Arreglo:** Web: calcular el pendiente del mes a la vista como la app, con vencidos, y traer los vencidos a la lista.
- **Nota:** La pantalla Pagos de la web usa la misma suma de 30 días.
- **Código iPhone:** `Yala/App/ViewModels/PanelViewModel.swift:4221`, `Yala/App/ViewModels/PanelViewModel.swift:4310`, `Yala/App/Views/Panel/ScheduledPaymentsWidget.swift:149`
- **Código Web:** `webapp/src/worker/data.ts:101`, `shared-core/src/logic/schedule.ts:272`, `webapp/src/client/app/panel/Tarjetas.tsx:622`

### La tarjeta de pagos no tiene filtro, avance ni vencidos (PANEL-25, media)

- **En el iPhone:** Eliges Todos, Recurrentes o Suscripciones, ves el anillo con lo ya pagado y las fechas como «Hoy», «Mañana» o «En 5 días», con los vencidos.
- **En la web:** Lista los cuatro próximos con día y mes. No dice cuánto pagaste, y si no hay pagos la tarjeta desaparece.
- **Ejemplo, y prueba de cierre:** Con 600 de 1,000 ya pagados, el iPhone dice «Ya pagaste 600»; la web no.
- **Arreglo:** Web: añadir el selector, lo ya pagado, los vencidos y el estado vacío.
- **Nota:** La cifra «por pagar» distinta va en PANEL-03.
- **Código iPhone:** `Yala/App/Views/Panel/ScheduledPaymentsWidget.swift:276`, `Yala/App/Views/Panel/ScheduledPaymentsWidget.swift:127`
- **Código Web:** `webapp/src/client/app/panel/Tarjetas.tsx:588`, `webapp/src/client/app/panel/Tarjetas.tsx:616`

### Falta el avance del mes en la web (PAGO-36, baja)

- **En el iPhone:** Barra con «Pagaste S/ X de S/ Y».
- **En la web:** Solo las cifras de pagado, vencido y por cobrar.
- **Arreglo:** Añadir la barra con los totales que ya llegan.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:203-242`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:280-308`

### La web no marca con «≈» los pagos de monto estimado (PAGO-48, baja)

- **En el iPhone:** «≈ -S/ 90.00» en la fila y en los totales que lo suman.
- **En la web:** Solo la etiqueta «Estimado» en el detalle.
- **Ejemplo, y prueba de cierre:** Luz estimada en S/ 90: la app marca la fila y «Te falta pagar»; la web no.
- **Arreglo:** Enviar si es estimado en la lista y marcar fila y total.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentRowView.swift:188-199`, `Yala/App/Views/Planning/Components/ScheduledPaymentStatusViews.swift:40`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:118-128`, `webapp/src/client/app/PagoDetalle.tsx:141`

### La web marca «≈» en el total por cualquier cambio de moneda, aunque pese muy poco (PAGO-49, baja)

- **En el iPhone:** Solo si la parte aproximada pesa en la cifra.
- **En la web:** Con cualquier tasa que no sea la exacta de hoy.
- **Ejemplo, y prueba de cierre:** Un pago de US$ 1 entre S/ 3,000: la web pone «≈»; la app no.
- **Arreglo:** Aplicar el mismo umbral en la web.
- **Código iPhone:** `Yala/App/Views/Planning/Components/BudgetRemainingViews.swift:23`, `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:121-194`
- **Código Web:** `webapp/src/worker/lecturas/pagos.ts:215-224`, `webapp/src/client/app/Pagos.tsx:306`

### Los gastos de la lista no llevan signo menos en la web (PAGO-50, baja)

- **En el iPhone:** «-S/ 45.00» y «+» en un ingreso.
- **En la web:** «S/ 45.00»; solo el ingreso lleva signo.
- **Arreglo:** Unificar.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentRowView.swift:191-199`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:124`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-823)

- **PAGO-02.** «Por pagar» incluye lo vencido: 100 vencidos y 200 para mañana son 300. Lo vencido queda como detalle.
- **PANEL-03.** La tarjeta del Panel lee lo mismo que Pagos (`/api/pagos/mes`), con el mes del período: con la luz vencida y el alquiler de enero dice 120.
- **PANEL-25.** Selector Todos, Recurrentes y Suscripciones, barra con lo pagado, vencidos primero, «Mañana» o «En 5 días», y su estado vacío.
- **PAGO-36.** Barra con «Pagaste X de Y» en Pagos.
- **PAGO-48.** «≈» en la fila de un monto estimado y en los totales que lo suman. Pagado, ya no.
- **PAGO-49.** Por cambio de moneda, solo si pesa el 5 % de la cifra, como la app.
- **PAGO-50.** Los gastos de la lista llevan «−».

Pruebas: `webapp/test/paridad-pagos/por-pagar.test.ts`.
