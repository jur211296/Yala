---
id: 2026-12-29-paridad-pagos-detectar-y-calendario-1
status: done
priority: medium
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/worker/lecturas/pagos.ts
---
# Paridad app y web: Pagos: detectar repetidos y ver el calendario (1 de 2)

**Qué gana la persona.** Propone los pagos que se repiten, avisa si subieron y enseña cada día.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-pagos-detectar-y-calendario-1`: ahí está cada diferencia con su captura.

## Arreglos

### La web no propone los pagos que detecta como repetidos (PAGO-33, media)

- **En el iPhone:** Aviso «Pagos que se repiten»: crear, «Ahora no» o descartar, con sus ajustes y lo descartado.
- **En la web:** No existe.
- **Ejemplo, y prueba de cierre:** Tres meses pagando el gimnasio: la app propone crearlo; la web, nada.
- **Arreglo:** Llevar la detección al servidor y mostrar las propuestas.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsView.swift:42`, `Yala/App/Views/Planning/PagosRecurrentes/RecurringProposalsListSheet.swift:78-120`, `Yala/App/Views/Planning/PagosRecurrentes/RecurringProposalsSettingsView.swift:43-77`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:383-457`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-873)

- **PAGO-33:** la web propone los pagos que se repiten, con las reglas de la app: crear (con el formulario ya lleno), «Ahora no», «No es fijo», lo descartado y el interruptor. Tres meses de gimnasio dan una propuesta. Las respuestas se guardan en ese navegador, igual que el iPhone las guarda en el teléfono: descartar en uno no descarta en el otro.
