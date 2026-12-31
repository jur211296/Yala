---
id: 2026-12-29-paridad-a-la-app-cuentas-y-planes-3
status: backlog
priority: medium
area: "app, scheduled-payments"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/ViewModels/ScheduledPaymentsViewModel.swift
  - Yala/App/Views/Planning/Cuotas24/CompraEnCuotasDetailView.swift
  - Yala/App/Views/Planning/Cuotas24/CuotasListView.swift
  - Yala/App/Views/Planning/ScheduledPaymentDetailView.swift
  - Yala/App/Views/Planning/ScheduledPaymentsView.swift
---
# Paridad app y web: ¿Lo llevamos al iPhone? Cuentas y planificación (3 de 3)

**Qué gana la persona.** Hoy solo en la web: el total de tus presupuestos, el costo de tus suscripciones, abrir los registros de una cuenta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-cuentas-y-planes-3`: ahí está cada diferencia con su captura.

## Estado al 31-dic-2026 (YAL-890)

**Hecho en el iPhone:**

- **PAGO-42:** en Suscripciones, bajo «Te falta pagar», «Tus suscripciones equivalen a S/ X al mes». La anual de S/ 120 cuenta como S/ 10.
- **PAGO-44:** el detalle de un pago enseña su nota y cuándo avisa. Los registros que lo pagaron y las fechas saltadas ya estaban en su historial.
- **PAGO-74, el impacto:** «¿Quitar las cuotas?» dice cuántas quedan y cuánto suman.

**Propuesto, espera a que Jürgen elija** (https://claude.ai/artifact/7h6s9DiBy31d8wKVi6R3xB):

- **PAGO-43:** una línea «Por cobrar» (recomendada), un cuarto filtro «Ingresos» o no llevarlo.
- **PAGO-42, la lista completa de suscripciones:** no llevarla (recomendada), las de otros meses debajo o una pantalla aparte.
- **PAGO-69:** no llevar los préstamos a Cuotas (recomendada), un enlace al pie o la sección de la web.
- **PAGO-74, la compra que termina antes:** una frase bajo el total (recomendada), un aviso de la Gota o no llevarla.

## Arreglos

### La lista de suscripciones con su costo al mes solo está en la web (PAGO-42, media)

- **En el iPhone:** El filtro «Suscripciones» muestra las que caen en el mes, sin total mensual equivalente.
- **En la web:** Lista con próximo cobro y «Equivalen a S/ X al mes».
- **Ejemplo, y prueba de cierre:** Suscripción anual de S/ 120: la web la cuenta como S/ 10 al mes; la app solo la muestra en su mes.
- **Arreglo:** Llevar el total mensual a la app.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsView.swift:165-178`
- **Código Web:** `webapp/src/worker/lecturas/pagos.ts:259-282`, `webapp/src/client/app/Pagos.tsx:343-349`

### El filtro «Ingresos» y el total «Por cobrar» solo están en la web (PAGO-43, baja)

- **En el iPhone:** Filtros Todos, Recurrentes y Suscripciones. Los ingresos se ven, pero no hay filtro ni suma.
- **En la web:** Añade «Ingresos» y «Por cobrar».
- **Arreglo:** Añadirlos a la app o quitarlos de la web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsView.swift:165-178`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:43-48`, `webapp/src/client/app/Pagos.tsx:300-304`

### La web enseña datos del pago que la app no muestra en su detalle (PAGO-44, baja)

- **En el iPhone:** El detalle no muestra la nota ni el aviso, ni la lista de registros que lo pagaron.
- **En la web:** Muestra nota, aviso, fechas saltadas y «Registros que lo pagaron».
- **Arreglo:** Añadir nota y aviso al detalle de la app.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift:570-612`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:154-207`

### La lista de préstamos, con los terminados, solo está en la web (PAGO-69, baja)

- **En el iPhone:** Los préstamos se ven en Planificados, en su mes; Cuotas no los lista.
- **En la web:** Cuotas tiene una sección «Préstamos» con activos, pausados y terminados.
- **Arreglo:** Añadir la sección a Cuotas en la app.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CuotasListView.swift:44-60`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:1068-1077`, `webapp/src/worker/lecturas/cuotas.ts:250-267`

### La frase sobre qué compra termina antes y el impacto al quitar cuotas solo están en la web (PAGO-74, baja)

- **En el iPhone:** No lo dice.
- **En la web:** Una frase con la compra que termina antes y cuánto queda libre; al quitar cuotas, «Quedan 9 cuotas por S/ 4,500: dejan de repartirse».
- **Arreglo:** Llevar el impacto a la alerta de la app.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasDetailView.swift:58-65`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:300-306`, `webapp/src/client/app/Cuotas.tsx:786-839`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
