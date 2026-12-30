---
id: 2026-12-29-paridad-prestamos-del-banco
status: done
priority: high
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Cuotas.tsx
  - webapp/src/client/app/PagoDetalle.tsx
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/worker/escrituraCuotas.ts
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/lecturas/pagos.ts
---
# Paridad app y web: Préstamos del banco en la web

**Qué gana la persona.** Crear, editar, terminar antes y eliminar un préstamo del banco.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-prestamos-del-banco`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede crear, editar ni eliminar un préstamo del banco en la web (PAGO-13, alta)

- **En el iPhone:** Se crea desde «Agregar préstamo» o el asistente: monto, TEA, cuotas (1 a 360), día de pago, primera cuota, cuántas llevas, cuota del banco y desembolso como ingreso.
- **En la web:** Se ve su calendario, pero al editar dice que se cambia en el iPhone.
- **Arreglo:** Formulario de préstamo en la web con el mismo cálculo, que ya está en el servidor.
- **Nota:** El detalle de Planificados de la web sí ofrece «Borrar» en un préstamo o una venta: borra el pago sin preguntar por los cobros.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsView.swift:112`, `Yala/App/Views/Planning/ScheduledPaymentsView.swift:183-200`, `Yala/App/Views/Planning/Cuotas24/PrestamoBancoEditorView.swift:160-390`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:435-436`, `webapp/src/worker/escrituraPlanificacion.ts:475-476`, `webapp/src/client/app/Cuotas.tsx:449-510`

### No se puede terminar un préstamo antes de tiempo en la web (PAGO-14, media)

- **En el iPhone:** «Terminar el préstamo» registra hoy un gasto por lo que debes, lo apaga y dice cuánto interés te ahorras.
- **En la web:** No existe.
- **Arreglo:** Añadir la acción en la web con el mismo plan.
- **Código iPhone:** `Yala/App/Views/Planning/PrestamoPantalla/PrestamoPantallaView.swift:276-294`, `Yala/App/Logic/PrestamoTerminar/PrestamoTerminarLogic.swift:35-47`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:449-510`

### Un préstamo sale como un pago normal en Planificados de la web (PAGO-68, media)

- **En el iPhone:** La fila dice «Cuota 9 de 24 · Debes S/ 6,200», con etiqueta «Préstamo» y barra, y abre su pantalla propia.
- **En la web:** Fila y detalle corrientes; el calendario del préstamo solo está en Cuotas, sin enlace.
- **Arreglo:** Mostrar el avance en la fila y llevar al préstamo de Cuotas.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentRowView.swift:86-98`, `Yala/App/Views/Planning/ScheduledPaymentRowView.swift:168-184`, `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift:174-258`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:118-128`, `webapp/src/client/app/PagoDetalle.tsx:137-222`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-856)

- **PAGO-13:** en Cuotas se crea, se edita y se elimina un préstamo, con el desembolso como ingreso si se pide. Eliminar pregunta antes y los registros de las cuotas pagadas se quedan. El detalle de Planificados ya no ofrece «Borrar» en un préstamo ni en una venta: lleva a Cuotas.
- **PAGO-14:** «Terminar el préstamo» registra hoy un gasto por lo que debes, lo apaga y dice el interés que te ahorras.
- **PAGO-68:** la fila de Planificados dice «Cuota 9 de 24 · Debes S/ 6,200.00», con etiqueta y barra, y abre el préstamo en Cuotas.
- **Pruebas:** `webapp/test/paridad2-prestamos-banco/` (pantallas, Worker y SQL), con el ejemplo de `PrestamoFilaLogicTests` de la app.
- **Para que funcione en producción:** Dan aplica `webapp/supabase/web9_17_paridad_prestamos.sql` antes de desplegar la web.
