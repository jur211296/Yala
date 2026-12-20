---
name: budget-check
description: How the Yala user's budgets are doing in their current period. Use it for "how am I doing with my budget?", "am I overspending this month?" or "how much is left for food?".
---

# Budget check

1. Call `estado_presupuestos`. Pass `zona_horaria` if you know the user's time zone.
2. Start with budgets marked `excedido` (over) and `en_riesgo` (at risk): name, spent vs. limit and days left.
3. Summarize the rest in one line ("the other N are on track").
4. For a budget at risk, split what is left over the remaining days (`restante / dias_restantes`) and say it as a
   daily pace.
5. If the user wants to know where the money went, use `buscar_movimientos` with the budget's `periodo` dates.
6. If the response includes `avisos`, mention them in one sentence.

Done: the user knows which budgets need attention, how much is left in each and at what pace.

Keep the tone descriptive: report how each budget is doing with Yala's numbers.
