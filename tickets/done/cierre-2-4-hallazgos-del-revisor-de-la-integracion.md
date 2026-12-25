---
id: cierre-2-4-hallazgos-del-revisor-de-la-integracion
status: done
priority: medium
area: "inbox, scheduled-payments, groups, conciliador"
created: 2026-12-23
updated: 2026-12-24
card: YAL-748
source: "revisor con checklist sobre la integración de 15 PR del cierre de 2.4 (YAL-735)"
---

# Cuatro casos que salieron al juntar los PR del cierre de 2.4

Leídos en el código, sin reproducir. Ninguno borra un registro ni cuenta dinero dos veces; por eso no frenaron la build 8.

1. **Descartar un gasto de grupo atrasado y ya unido a un cargo se salta la próxima fecha.** #1671 lo corrigió al aprobar;
   `DraftService` (rama de descarte) sigue leyendo `draft.date`, que tras unir es la fecha del banco. Ejemplo: vence el 20-nov, se
   descarta, vuelve a pendientes, absorbe el cargo del 21-nov y se descarta otra vez: diciembre no sale ni avisa. Arreglo: una
   función común «fecha de la ocurrencia del borrador» para aprobar, descartar, `restoreScheduledOccurrence` y
   `archiveDraftsOfDismissedOccurrences`. Va con `pago-personal-atrasado-unido-a-un-cargo-se-come-la-proxima-fecha`.
2. **Guardar un gasto de grupo que absorbió un cargo no quita la tarjeta ni el aviso del cargo.**
   `ScheduledPaymentDraftService.handleGroupScheduledExpenseApproved` y `DraftService.handleDraftConvertedToGroupExpense` no
   pasan por el cierre de #1678. Arreglo: leer `DraftService.draftKeys([draft])` antes de guardar y cerrar como en `approveDraft`.
3. **La pantalla «Listo» del conciliador enseña sin «≈» un saldo que la anterior marcó como aproximado**, cuando el total de una
   compra en cuotas se calculó. `ConciliadorListoView.monto`: guardar `esAproximado` en `Resumen` y `ResumenLinea`.
4. **Si falla la primera lectura de las ventas, el Flujo de caja llama «Lo que te devuelven de una venta» a cualquier cobro con pago
   enlazado**, hasta la siguiente lectura buena. `PrestamosEnEstadisticas`, el respaldo.

## Resuelto (2026-12-24, YAL-748)

Los cuatro, con prueba. El detalle, en `grupos-y-saldo-de-tarjeta`.
