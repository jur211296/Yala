---
id: 2026-12-19-lote-nocturno-planificados-x100-curva-ventas
status: done
priority: medium
area: "scheduled-payments, accounts-crud, fx-conversion-persistence, projected-flow"
created: 2026-12-19
updated: 2026-12-19
card: "YAL-401, YAL-381, YAL-382, YAL-132"
source: "Lote nocturno del 19-dic-2026 (encargo 2026-12-19-lote-nocturno-planificados-x100-curva-ventas)"
---

# Lote nocturno 2.4: planificados con inicio futuro, ×100 al editar saldo y borradores, curva de ventas en cuotas

Cuatro arreglos chicos de fechas y montos. Ninguno toca pantallas: cambian las cifras y las fechas que ya se pintan.

## YAL-401 · Un pago que empieza el mes que viene ya no sale hoy como «Vence hoy»

- **Antes:** un préstamo creado el 19 con la primera cuota el 19 del mes siguiente salía hoy como «Vence hoy». El
  límite del inicio (`applyPostFilters`) dejaba pasar todo lo que fuera hoy o antes, para no esconder una fecha que
  `processDuePayments` ya procesó por un movimiento enlazado (avanza la próxima fecha sin escribir `lastPaidDate`).
- **Ahora:** la fecha de HOY anterior al inicio solo sale si tiene un movimiento enlazado al pago (misma ventana que
  `processDuePayments`, del día anterior al siguiente). `PaymentParams.hasLinkedTransactionOn` lo pregunta, y el puente
  del modelo lo contesta con `ScheduledPayment.hasLinkedTransaction(around:)` (un `fetchCount` con límite 1, que solo
  corre en ese caso). Las fechas ya pasadas siguen como antes.
- **Pruebas** (`ScheduledPaymentDateCalculatorTests`, hoy fijo 19-dic-2026): préstamo creado hoy sin señal y con señal
  negativa (diciembre vacío, enero con su cuota), pago de hoy ya procesado (sale), fecha pasada antes del inicio (sigue
  saliendo) y el puente real con un contexto (sin movimiento no sale; con uno enlazado, sí).

## YAL-381 · «Cambiar saldo inicial» sin tocar ya no multiplica por 100

- **Antes:** el campo se rellenaba con `String(format: "%.2f")` («1000.00») y se leía con la región del teléfono. En
  es-ES, pt-BR o de-DE el punto se tomaba por separador de miles y guardar sin tocar dejaba el saldo inicial ×100.
- **Ahora:** se rellena con `MontoEditableLocal.texto` («1000,00» en esas regiones) y se lee con la misma región
  (`AccountFormViewModel.locale`, por defecto la del teléfono). Los dos rellenos (al abrir y al cambiar de modo).
- **Pruebas** (`AccountFormViewModelTests`): es_ES, pt_BR, de_DE, es_PE y en_US leen 1000 y no piden ajuste; el relleno
  usa la coma de la región. La prueba vieja del cambio de modo fija `en_US` (esperaba «0.00»).

## YAL-382 · El monto de un borrador del chat ya no se multiplica por 100

- **Medido:** sí reproducía. El borrador que se abre desde Yala IA («Editar» en la tarjeta del chat,
  `prefill(fromChatDraft:)`) escribía «12.50» y `amount` lo leía con la región: en es-ES, 1250. El teclado de Nuevo
  registro es el del sistema (no el teclado propio, que ya no tiene llamadores) y escribe la coma de la región.
- **Ahora:** se rellena con `MontoEditableLocal.texto` y `amount` lee con la misma región
  (`NewTransactionViewModel.amountLocale`, por defecto la del teléfono).
- **Pruebas** (`NewTransactionViewModelTests`): 1234,5 se lee igual en las cinco regiones; el relleno usa la coma.

## YAL-132 · La curva proyectada lleva cada cuota de una venta, no un ingreso fijo

- **Antes:** Panel, Estadísticas y widgets proyectaban la venta como un pago mensual con el `amount` del pago
  planificado, que es lo que falta de la cuota EN CURSO: tras cobrar una parte, todas las cuotas siguientes salían con
  ese resto. Y «Me están devolviendo» contaba como ingreso.
- **Ahora:** `ProjectedFlowBuilder` deja las ventas fuera de los pagos genéricos (`VentasEnFlujo.sinVentas`) y las suma
  cuota a cuota con `VentasEnFlujo.ocurrencias`, la pieza del Flujo de caja: lo que falta de cada una, en su día, o
  mañana si venció sin cobrarse. Respetan el filtro de cuenta y categoría de los pagos. Las cuotas de «Me están
  devolviendo» entran al saldo y se restan de la curva de Ingresos (`Result.repaymentIncome`, `flows(for:)`).
- **Pruebas** (`ProjectedFlowBuilderPlanTests`, hoy fijo 6-nov-2026): venta de 900 en 3 con 300 + 100 cobrados (200 el
  20-nov, 300 el 20-dic, total 500); «Me están devolviendo» (900 al saldo, 0 a ingresos, la cuota vencida mañana); venta
  como ingreso (900 a ingresos).

## Corridas (Max, iPhone 17 Pro, iOS 27.2)

- **Filtradas** (`pruebas-rapidas.sh`, una compilación): 154 casos en las 6 suites tocadas, verdes.
- **Mutante**: con la lógica vieja de los cuatro arreglos y las pruebas nuevas, caen `yal401_*` (3), `yal381_*` (2),
  las dos de YAL-382 y `yal132_*` (3). Las dos que protegen lo de siempre (fecha procesada hoy, fecha pasada) siguen
  verdes con el mutante, como deben.
- **Gate**: build `Yala` y `Yala Dev` verdes, sin avisos en lo tocado; `YalaTests` entera, 19.754 casos con 3 rojos
  ajenos en `VolverAProSandboxTests` (pasa sola 3/3; ticket
  `tickets/backlog/2026-12-19-volver-a-pro-sandbox-cae-en-suite-completa.md`); interfaz de lo tocado, 21 clases,
  82 casos, 0 fallos (46 saltados por diseño: capturas, iPad, grabaciones), centinela 0, 17 min; `gate-ci-checks`
  39/39 (pidió `@Suite(.serialized)` en `ScheduledPaymentDateCalculatorTests`, que ahora usa `makeTestContext`).
- **Revisor con checklist**: no aplica (el selector no disparó ningún ítem).

## Fuera de este lote (encontrado)

- Por lectura, sin medir: el Flujo de caja (`VentasEnFlujo.ocurrencias`) proyecta las cuotas de «Me están devolviendo»
  como ingreso; el saldo cuadra. La foto de los widgets de inicio lee `ProjectedFlowBuilder.Result.flows` (el del saldo)
  y recibe esa devolución como ingreso del día.
- `NewTransactionViewModel.appendDigit` / `deleteLastDigit` / `clearAmount` (el teclado numérico propio) ya no tienen
  llamadores en la app: solo las pruebas.
