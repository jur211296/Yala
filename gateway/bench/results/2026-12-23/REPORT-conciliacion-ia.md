# Casar cobros del banco con registros (`statement.match`) — 2026-12-23

`gpt-6-luna` en `low`, tres lecturas por caso, datos inventados. Pasa el caso si los pares son exactamente los correctos.

| Instrucción | Casos | Acierto | Pares inventados | Pares perdidos | p50 / p95 | USD por 1 000 |
|---|---|---|---|---|---|---|
| Primera («ante la duda, no lo propongas») | 20 | 83,3 % (50/60) | 0 | 10 | 1,5 / 2,4 s | 0,09 |
| La de hoy («tú propones y la persona confirma») | 32 | 97,9 % (94/96) | 0 | 2 | 1,4 / 2,8 s | 0,11 |

- Un par perdido acaba en un gasto duplicado; uno inventado, en una pregunta de más. Por eso la instrucción pide proponer.
- Los 12 casos `v2-` se escribieron junto con la segunda instrucción, antes de medirla: 35 de 36.
- Fallos que quedan, uno de tres lecturas cada uno: un abono de una persona y un hotel con consumo extra.
- Sin medir: otros modelos y estados de cuenta reales.

Repetir: `cd gateway && npm run bench -- --task statement.match --only openai:gpt-6-luna --efforts low --reps 3 --max-usd 0.30`.
