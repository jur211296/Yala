---
id: 2026-11-29-cursor-del-monto-campos-fuera-del-lote
status: done
priority: low
area: formularios
created: 2026-11-29
updated: 2026-11-30
card: tablero-el-cursor-del-monto-retrocede-con-la-com-qtrk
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

## Hecho (30-nov-2026)

Los diez campos pasan por `AmountInputHelper.reformatKeepingCaret` con su selección: formulario de cuenta (saldo y
límite de la tarjeta), asistente de cuenta, saldo de una línea de tarjeta, tasa de cambio, «Apuntarlo ahora» de un pago
hecho, reparto de Grupos (monto y porcentaje; las partes, enteras y sin miles, siguen con el cursor al final) y línea de
reparto, y los dos montos del flujo de caja. Nuevo registro borra su copia (`amountCaretOffset`, que leía el cursor con
`utf16Offset(in:)` sin guarda) y llama a la pieza común.

Pruebas: `CursorDelMontoEnLosDemasCamposTests` suma los once ficheros a su escaneo, comprueba que Nuevo registro ya no
tiene la copia sin guarda y barre `Yala/App` para que ningún campo nuevo reescriba el monto sin cursor. El XCUITest
`CursorDelMontoCamposFueraUITests` teclea 1, 0, 4, 9, 5, 0, 0 en el saldo del asistente y del formulario de cuenta, borra
dos, sigue y pone decimales.
