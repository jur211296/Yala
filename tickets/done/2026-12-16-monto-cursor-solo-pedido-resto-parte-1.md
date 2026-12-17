---
id: 2026-12-16-monto-cursor-solo-pedido-resto-parte-1
status: done
priority: medium
area: "monto"
created: 2026-12-16
updated: 2026-12-16
card: YAL-517
source: "Encargo lanzado del 16-dic-2026, autorizado por Jürgen a las 17:58 («Encola todo lo que tengas en 2.4 que pueda salir ya»). Parte 1 de 2; la parte 2 es YAL-522."
---

# Monto: el cursor solo se mueve cuando se pide en diez pantallas más (parte 1 de 2)

Card: [YAL-517](https://linear.app/yala-pe/issue/YAL-517). Sigue en [YAL-522](https://linear.app/yala-pe/issue/YAL-522)
(grupos, planificación y flujo de caja).

## Qué cambia para quien usa la app

Si Yala se traba un instante mientras escribes un monto, tampoco se pierde ninguna tecla en estas pantallas: saldo inicial
y límite de crédito de una cuenta, saldo de una línea de la cuenta, asistente de cuenta, asistente y editor de favoritos,
edición de un borrador de la Bandeja, edición masiva, asistente de presupuesto, calculadora de partes y tipo de cambio. El
aspecto de los campos y el teclado no cambian.

## Qué se hizo

En los diez ficheros, cada campo de monto pasa `selection: $x.onlyWhenRequested`: SwiftUI deja de reescribir el cursor en
cada repintado. El `onChange` ya no guarda `reformatted.selection`, porque el cursor lo pone `reformatKeepingCaret` desde
el lote YAL-483. Se mantienen el `x = nil` al perder el foco y el paso de `selection:` al ayudante. Molde:
`NewTransactionView` y `TransferAmountInputView`.

| Fichero | Campos |
|---|---|
| `Accounts/AccountFormView.swift` | saldo inicial, límite de crédito |
| `Accounts/AccountLineBalanceEditor.swift` | saldo de la línea |
| `Accounts/AsistenteCuenta/AsistenteCuentaView.swift` | saldo |
| `Favorites/AsistenteFavorito/AsistenteFavoritoView.swift` | monto |
| `Favorites/FavoriteEditorView.swift` | monto |
| `Inbox/InboxDraftEditSheet.swift` | monto del borrador |
| `Records/BulkEditSheet.swift` | monto |
| `Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift` | tope |
| `Shared/SplitCalculatorSheet.swift` | total (las partes no son monto: siguen con `.constant(nil)`) |
| `Transactions/Components/ExchangeRateCapsule.swift` | tipo de cambio |

`SeleccionDelMontoSoloPedidaTests` (`YalaTests/BugsMontoEiPad/BugsMontoEiPadTests.swift`) pasa de 2 a 12 ficheros. Cuenta
los `selection: … .onlyWhenRequested` de cada fichero y exige que no quede ningún `selection: $x` a secas en un `TextField`
ni ninguna asignación de `reforma….selection`. Con `InboxDraftEditSheet` en su versión vieja, el caso cae.

## Medida

Guion `medir-monto` (axe por HID; la app congelada 0,25 s de cada 0,30 s; una tecla cada 0,15 s), iPhone 17 Pro simulado,
iOS 27.2, en la Mini. «Antes» es la rama del lote YAL-483, que ya trae el arreglo del texto; «después», esta rama.

| Pantalla | Caso | Antes | Después |
|---|---|---|---|
| Cuenta, saldo inicial | 1249.5 | 10/10 | 10/10 |
| Cuenta, saldo inicial | 1234567.25 | 14/15 (uno quedó en «123,456,765») | sin medir (ver abajo) |
| Bandeja, editar borrador | 1249.5 · 1234567.25 | 10/10 · 10/10 | 10/10 · 10/10 |
| Calculadora de partes | 1249.5 | 10/10 | 10/10 |

Con el arreglo del texto del lote, la pérdida por el cursor ya casi no se ve en estas pantallas. El único fallo medido fue
en el saldo de cuenta, con el número largo, antes del cambio. El «después» de ese caso no se pudo repetir: tras varias
tandas con la app congelada, la entrada del simulador dejó de llegar a esa pantalla (ni el foco ni las teclas, tampoco a
mano), y reiniciar el simulador no lo arregló ahí. Lo que fija el cambio es el test de cableado. Resultados en bruto:
`~/Claude/entregas/Yala-monto-cursor-solo-pedido-resto-parte-1/medir-monto/resultados-parte-1.txt`.

## Decidido sin consultar

- **Base:** `origin/2.4` no traía el molde. Se partió de `origin/encargo/2026-12-16-bugs-teclas-del-monto-y-ipad` (PR #1519,
  en auto-merge), como dice el encargo.
- **Calculadora:** solo el total es monto; las partes son personas y no se tocan.
- **Regla `.claude/rules/swiftui-ds.md`:** la frase «los demás llamadores siguen con la vía 2 abierta (card YAL-517)» pasa a
  decir qué pantallas quedan (YAL-522). Es una línea fuera del `toca:`.
- **Interfaz del gate:** el selector eligió sobre todo clases del lote base (BugsMontoEiPad, SettingsLote15). Se corrieron a
  mano las que tocan estas diez pantallas, dentro del tope de 30 min.

## Fuera

Las diez pantallas de la parte 2 (YAL-522): AsistentePagoPlanificado, FlujoCalculoMonto, FlujoPagosDeLinea,
GroupExpenseForm, GroupSplitEditorCard, SettlementForm, GroupSplitLineSheet, BudgetEditor, ScheduledPaymentPaidSheet y
ScheduledPaymentEditor. Fuera de las veinte, ningún llamador de `reformatKeepingCaret` sigue con la selección a secas.
