---
id: 2026-12-09-pagar-ahora-uitest-choca-con-duplicado-de-la-semilla
status: done
area: testing
priority: medium
created: 2026-12-09
updated: 2026-12-28
source: Gate del PR de Live Activities 2.4 (9-dic-2026). Medido dos veces ese día, aislado y en la tanda.
---

# «Pagar ahora» del XCUITest choca con un gasto de la semilla y sale «Posible duplicado»

`ScheduledPaymentsLoteP1UITests.test_payNow_savesAndReturnsToThePayment_withoutTheInboxSuccessScreen` cae en
`Guardar no cerró el formulario.` el 9-dic-2026: al guardar el pago «Teléfono» (S/ 60.00) sale la alerta «Posible
duplicado · Ya hay uno parecido: Electricista · S/ 60.00 · 8 dic», y el test no la espera.

**No lo causa el cambio que lo midió**: el gasto viene de `DevSeedTransactions` (notas de mantenimiento, fechadas por
días hacia atrás desde hoy) y la alerta del detector de duplicados; ninguno de los dos se tocó. Depende de la fecha en
que corre: la semilla pone un gasto del mismo monto el día anterior.

## Qué hacer

- O que el test conteste la alerta si aparece («Guardar de todas formas»), con el id del botón.
- O que la semilla de `scheduledSeedDay` no deje gastos de S/ 60.00 en los días cercanos a la fecha de prueba.

Criterio: el caso pasa 3 de 3 con `-test-iterations 3` cualquier día del mes.

## Resuelto (2026-12-28, lote YAL-789)

La prueba contesta «guardar de todas formas» si sale la alerta. Verde tres veces sin alerta (el 27-dic la semilla no
chocaba) y una con la alerta forzada por un cambio temporal en la app.
