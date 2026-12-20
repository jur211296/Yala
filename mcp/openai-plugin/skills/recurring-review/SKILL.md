---
name: recurring-review
description: What the Yala user pays every month and every year in subscriptions and recurring payments, and which ones are worth reviewing. Use it for "what do I pay every month?", "how much goes to subscriptions?" or "what could I cancel?".
---

# Recurring payments to review

1. Call `listar_recurrentes`.
2. Give the total: `totales_gasto.total_mensual` and `total_anual`, separating subscriptions from other recurring
   payments.
3. List payments from highest to lowest monthly equivalent. For each one: name, amount, frequency and yearly cost.
4. Then the ones with something in `revisar`, with the fact behind it:
   - `sin_movimiento_reciente`: no transactions linked to this payment in more than two cycles.
   - `proximo_cobro_vencido`: the next charge date has passed and the app did not move it forward.
5. Close with the question only the user can answer: whether they still use those services.

Done: the user knows their monthly and yearly fixed spend, and which payments to review and why.

Yala knows what is paid, not whether it is used. That is why this skill talks about payments "to review" and lets the
user decide whether the service still serves them.
