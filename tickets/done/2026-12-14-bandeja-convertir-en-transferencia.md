---
id: 2026-12-14-bandeja-convertir-en-transferencia
status: done
priority: medium
area: "inbox, transfers"
created: 2026-12-14
updated: 2026-12-14
card: YAL-362
linear: https://linear.app/yala-pe/issue/YAL-362/bandeja-poder-convertir-una-transaccion-en-una-transferencia
qa-status: passed
qa-date: 2026-12-14
qa-notes: simulador 17 Pro Debug-Dev, guardar de PEN a USD, saldos -42.50 y +11.97, sale de Pendientes; artifact https://claude.ai/artifact/8ei6ZGkrJgQRcWPk3aWbRY
source: "Jürgen, 10-dic-2026 («de la bandeja un gasto se pueda convertir a transferencia»), encolado el 14-dic"
---

# Bandeja: convertir un movimiento detectado en una transferencia entre cuentas

Un cargo o un abono que llega a la Bandeja y en realidad es dinero que pasa de una cuenta tuya a otra (traspaso a
ahorros, pago de la tarjeta desde la cuenta) solo se podía guardar como gasto o ingreso: inflaba los dos totales.

## Hecho cuando

Desde la edición del borrador se marca como transferencia, se eligen origen y destino y al guardar queda el mismo par que
crea Nuevo registro: no suma a gastos ni a ingresos y los saldos cuadran. Con las dos piernas en la Bandeja no queda
duplicada. Gasto e ingreso siguen igual.

## Resolución (2026-12-14)

- **Editor del borrador**: «Transferencia» en el menú del tipo (el de Nuevo registro), solo en un borrador personal
  pendiente y fuera de «solo gastos». La cuenta detectada es el origen de un cargo y el destino de un abono; la otra se
  elige con los chips Origen / Destino y la hoja de cuentas de Nuevo registro. Sin categoría, grupo ni cuotas.
- **Mismo camino que Nuevo registro**: la creación del par vive en `TransferPairFactory` y la usan Nuevo registro (crear y
  editar) y la Bandeja. El borrador queda aprobado con su pata.
- **La otra pierna** (regla conservadora, anotada): pendiente, no de grupo, en la cuenta de enfrente, el mismo día, signo
  opuesto e importe igual con la misma moneda (sobre `ImportTransferPairingLogic`), y solo si es única. El editor
  pregunta «¿Es la otra parte de esta transferencia?»; con «Sí» sale de Pendientes con la otra pata. Además avisa si
  alguna pata ya parece guardada.
- **Sin campo nuevo de iCloud**: la marca es la subcategoría de transferencia del borrador (campo que ya sincroniza) y la
  cuenta de enfrente vive en este teléfono (UserDefaults por la clave del borrador). En otro teléfono el borrador llega
  marcado sin la cuenta de enfrente: deslizar abre el editor para elegirla y el lote lo deja pendiente.
- **Deslizar y lote**: deslizar guarda directo si hay cuenta de enfrente y ninguna otra pierna; si no, abre el borrador.
  «Guardar los listos» y la selección múltiple guardan el marcado como transferencia y absorben su otra pierna del lote.
- **Fila**: «Transferencia entre cuentas • Origen → Destino».
- Pruebas: `YalaTests/BandejaATransferencia/`.

## Notas del encargo

- El ticket de backlog que nombraba el encargo no existía (ni en el árbol ni en `origin/2.4`): se creó directamente en
  `done`, enlazado a YAL-362.
- Toca ampliado, anotado: los 16 `Localizable.strings` y `L10n.swift` (5 claves `inbox.transfer.*`), `DraftService.swift`,
  `NewTransactionViewModel.swift` (usa la fábrica), `InboxView.swift` (deslizar), `InboxApproveSuccessView.swift`,
  `TransferPairFactory.swift`, `Logic/BandejaATransferencia/` y `YalaTests/ManualWriteRateQualityTests.swift` (su test de
  fuente seguía el código de la pata de la transferencia, que pasó a la fábrica).
- Esquema de iCloud: sin cambios.
- Residual (revisor del gate, fuera de la checklist): con monedas distintas y sin la otra pierna, el importe de la cuenta de
  enfrente se calcula con la tasa del día y esa calidad no se guarda. Si la tasa era de reserva, esa pata queda como exacta
  y la reparación de tasas solo recalcula la otra. Para arreglarlo: pasar la calidad a la fábrica o marcar la pata como
  provisional.
