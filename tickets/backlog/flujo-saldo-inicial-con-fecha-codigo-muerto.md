---
id: flujo-saldo-inicial-con-fecha-codigo-muerto
status: backlog
area: cashflow
priority: low
created: 2026-12-07
updated: 2026-12-07
source: encargo 2026-12-07-pulido-2-3-1
---

# El saldo inicial con fecha del Flujo de caja es código muerto

## Qué pasa

El lote de pulido de 2.3.1 iba a corregir el texto de ayuda de la fecha del saldo inicial
(`cashFlowPlan.startingBalanceDateHelper`). No se reproduce: esa parte de la hoja nunca se ve.

- `CashFlowStartingBalanceSheet` solo enseña la tarjeta de fecha con `showsDate == true`.
- Su único llamador, `CashFlowSetupView.swift:178`, pasa `showsDate: false`.
- `CashFlowPlanViewModel.updateStartingBalance(_:date:)` (:951) no tiene llamadores.

## Qué decidir

Retirar la rama de fecha (la tarjeta, el parámetro `showsDate`, `updateStartingBalance` y la clave de los 16
`.strings`) o volver a ofrecerla. Si vuelve, el texto de ayuda tiene que decir lo que la app haga entonces.
