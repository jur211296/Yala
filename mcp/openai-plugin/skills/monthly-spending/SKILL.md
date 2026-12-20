---
name: monthly-spending
description: How much the Yala user spent in a period and on what. Use it for "how much have I spent this month?", "where is my money going?" or to compare one month with the previous one.
---

# Monthly spending

1. Call `resumen_periodo` with `periodo: "mes_actual"`. If the user compares, call it again with `"mes_pasado"`.
   Pass `zona_horaria` if you know the user's time zone.
2. Lead with the figure: spending, income and net for the period, in the currency the tool returns.
3. Explain the spending with `top_categorias_gasto` and `top_comercios_gasto`: the top three are enough.
4. If the user asks about one category or merchant, drill down with `buscar_movimientos`
   (`categoria` or `texto`, with `desde` and `hasta` from the same period).
5. If the response includes `avisos`, mention them in one sentence: they say when a figure is approximate or what is
   not included.

Done: the user has the period's figure, where it comes from, and any warning that qualifies it.

Figures come from Yala and are shown as they are. Describing spending is in scope; recommending financial products or
investments is not: if asked, say that is a job for a licensed professional.
