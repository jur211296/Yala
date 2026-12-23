---
id: widget-projection-counts-loans-from-excluded-accounts
status: backlog
priority: low
area: "widgets, cash-flow"
created: 2026-12-22
updated: 2026-12-22
source: "Revisor con checklist de YAL-698 (22-dic-2026)"
---

# El widget puede proyectar como gasto un préstamo de una cuenta excluida

`WidgetDataCache` guarda por día un solo ingreso y un solo gasto proyectados, sin restar lo de los préstamos
(`repaymentIncome` / `repaymentExpense`), y los usan el widget de Saldo y el de Gasto. Casi siempre da igual: el registro de tu
cuenta y el de la cuenta de Grupos se anulan. Si tu cuenta está excluida de las estadísticas, queda solo el de Grupos y el
widget de Gasto lo pintaría como gasto. Leído en el código, sin reproducir. Ya pasaba con las devoluciones (YAL-126).
