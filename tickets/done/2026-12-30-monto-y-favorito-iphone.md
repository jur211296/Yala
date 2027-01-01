---
id: 2026-12-30-monto-y-favorito-iphone
status: done
priority: low
area: "records, favorites"
created: 2026-12-30
updated: 2027-01-01
source: NUEVO-15 (opción A) y NUEVO-36 (opción B) de `2026-12-29-paridad-a-la-app-registros-2`, elegidas por Jürgen (YAL-940).
---
# Sumar y restar en el monto, y registrar un favorito deslizando la fila

Las dos cosas ya se podían en la web.

- **Monto:** con el teclado del monto abierto en Nuevo registro hay una fila con «+» y «−». Se ve la cuenta («12+8.50») y
  el resultado («= S/ 20.50»), que es lo que se guarda. Si da cero o menos no deja guardar y lo dice. Vale para gasto,
  ingreso, transferencia en la misma moneda y al editar: es el mismo campo.
- **Favoritos:** deslizar a la derecha un favorito completo muestra «Registrar», que lo guarda con fecha de hoy y avisa con
  «Deshacer». Completo es lo mismo que en la web: monto, cuenta y categoría (o cuenta de destino). Borrar sigue a la
  izquierda. La primera visita a la lista enseña una pista; VoiceOver tiene la acción «Registrar» en la fila.

## Otros campos de monto que aún aceptan un solo número

No se tocaron: el encargo pedía solo anotarlos. Transferencia entre monedas (`TransferAmountInputView`), borrador de la
Bandeja (`InboxDraftEditSheet`), crear y editar favorito, gasto de grupo (`GroupExpenseFormView`), pago de deuda
(`SettlementFormView`), edición en bloque (`BulkEditSheet`), pagos planificados, presupuestos y repartir
(`SplitCalculatorSheet`).

Capturas en `capturas/monto-y-favorito-iphone/`.
