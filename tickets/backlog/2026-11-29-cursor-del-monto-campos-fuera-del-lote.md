---
id: 2026-11-29-cursor-del-monto-campos-fuera-del-lote
status: backlog
priority: low
area: formularios
created: 2026-11-29
updated: 2026-11-29
source: hallazgo de la sesión resumen-aproximados-y-estabilidad (PR #1237)
---
# El cursor del monto retrocede con la coma de miles en los campos que quedaron fuera del lote

El PR #1237 llevó la pieza común `AmountInputHelper.reformatKeepingCaret` a los doce campos del encargo. Siguen
reformateando con `AmountInputHelper.filterAmountInput` sin recolocar el cursor (medido con grep el 29-nov-2026):

- `Accounts/AccountFormView.swift` (dos campos) y `Accounts/AsistenteCuenta/AsistenteCuentaView.swift`;
- `Accounts/AccountLineBalanceEditor.swift`;
- `Transactions/Components/ExchangeRateCapsule.swift` (la tasa);
- `Planning/Components/ScheduledPaymentPaidSheet.swift`;
- `Groups/GroupSplitEditorCard.swift` (monto y porcentaje por persona) y `Groups/SplitLines/GroupSplitLineSheet.swift`;
- `Reports/CashFlow/CalculoMonto/FlujoCalculoMontoSheet.swift` y `Reports/CashFlow/PagosDeLinea/FlujoPagosDeLineaCard.swift`.

Además, la copia de Nuevo registro (`NewTransactionView.amountCaretOffset`) lee el cursor con `utf16Offset(in:)` sin
comparar antes el índice con el final del texto: con un índice del texto de antes, más largo, cierra la app («String
index is out of bounds», medido en prueba). La pieza común ya lo guarda; Nuevo registro debería llamarla.

Hecho cuando: en cada campo, teclear 1, 0, 4, 9, 5, 0, 0 da «1,049,500», también borrando y con decimales, y el
escaneo de `CursorDelMontoEnLosDemasCamposTests` incluye los ficheros nuevos.
