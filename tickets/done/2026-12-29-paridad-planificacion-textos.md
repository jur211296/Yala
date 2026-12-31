---
id: 2026-12-29-paridad-planificacion-textos
status: done
priority: low
area: "web, app, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/ViewModels/ScheduledPaymentsViewModel.swift
  - Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/Cuotas.tsx
  - webapp/src/client/i18n/areas/mascota.ts
  - webapp/src/client/i18n/areas/pagos.ts
  - webapp/src/client/i18n/es.ts
---
# Paridad app y web: Planificación: los mismos nombres

**Qué gana la persona.** Pagos y Cuotas nombran y ordenan igual.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-planificacion-textos`: ahí está cada diferencia con su captura.

## Arreglos

### Los pagos del mismo día salen en otro orden (PAGO-51, baja)

- **En el iPhone:** Dentro del día, en el orden en que se leen.
- **En la web:** Dentro del día, por nombre.
- **Arreglo:** Ordenar por nombre también en la app.
- **Código iPhone:** `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:632`
- **Código Web:** `webapp/src/worker/lecturas/pagos.ts:284`

### Los mismos conceptos se llaman distinto en Planificados (PAGO-54, baja)

- **En el iPhone:** «Te falta pagar», «Saltados», «Categoría», «Editar pago planificado», «Eliminar pago», «Cuándo».
- **En la web:** «Por pagar», «Fechas saltadas», «Subcategoría», «Editar pago», «Borrar», «Se repite». La nota al pie sobre usar el iPhone es solo suya.
- **Arreglo:** Usar los textos de la app en la web.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings:1491-1505`, `Yala/Resources/es.lproj/Localizable.strings:7395-7400`
- **Código Web:** `webapp/src/client/i18n/areas/pagos.ts:12-46`, `webapp/src/client/app/Pagos.tsx:284`

### El mensaje sin pagos es distinto (PAGO-55, baja)

- **En el iPhone:** «Aún no tienes pagos planificados. Crea recordatorios para tus pagos recurrentes y suscripciones».
- **En la web:** «Anota una vez lo que pagas cada mes. Con tus pagos fijos te recuerdo antes de cada vencimiento».
- **Arreglo:** Unificar el texto.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings:1481-1482`, `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:850-900`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:245-251`, `webapp/src/client/i18n/areas/mascota.ts:20`

### La fila de una compra muestra otros datos (PAGO-66, baja)

- **En el iPhone:** A la derecha, lo que queda después de este pago y cuándo termina.
- **En la web:** A la derecha, la cuota «al mes»; abajo, lo que queda del total y el interés.
- **Ejemplo, y prueba de cierre:** Compra de S/ 6,000 en la cuota 3 de 12: la app destaca S/ 4,500; la web, S/ 500.
- **Arreglo:** Decidir qué cifra manda.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CuotasListView.swift:211-305`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:166-195`

### No se pueden ver solo las compras de una tarjeta en la pantalla Cuotas de la web (PAGO-67, baja)

- **En el iPhone:** Desde la hoja de la tarjeta se abre su lista con «Este corte bajan».
- **En la web:** El detalle de la cuenta enumera sus compras y abre cada una; no hay lista filtrada ni ese total.
- **Arreglo:** Añadir el total del corte en el detalle de la cuenta.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CuotasListView.swift:29-32`, `Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta/HojaCuentaTarjetaEstado.swift:148`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:233-250`

### La web pone topes a una compra que la app no tiene (PAGO-75, baja)

- **En el iPhone:** Cualquier fecha hasta hoy; descripción y tasa sin tope.
- **En la web:** Hasta 10 años atrás, descripción de 120 letras y TEA de 1000 % como máximo.
- **Arreglo:** Mismos topes en los dos.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift:171`, `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift:424-434`
- **Código Web:** `webapp/src/worker/escrituraCuotas.ts:62-66`, `webapp/src/worker/escrituraCuotas.ts:125`, `webapp/src/client/app/Cuotas.tsx:690`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-873)

- **PAGO-51:** el mismo día, la app también ordena por nombre.
- **PAGO-54:** la web usa los textos de la app («Te falta pagar», «Una sola vez», «Repetir») y ya no lleva la nota al pie.
- **PAGO-55:** el vacío dice lo mismo que en la app.
- **PAGO-66:** manda lo que queda, como en la app: «queda S/ 4,500» y debajo «Cuota 3 de 12 · S/ 500» (D9).
- **PAGO-67:** el detalle de una tarjeta en la web tiene la fila «Este corte bajan».
- **PAGO-75:** los topes de la web también en el iPhone: hasta 3650 días atrás, descripción de 500 letras y TEA de 1000 % (D10). Una compra ya guardada con fecha más antigua se puede seguir editando.
