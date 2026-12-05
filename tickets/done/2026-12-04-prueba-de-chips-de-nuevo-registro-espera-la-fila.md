---
id: 2026-12-04-prueba-de-chips-de-nuevo-registro-espera-la-fila
status: done
priority: low
area: "qa, transactions"
created: 2026-12-05
updated: 2026-12-05
card: tablero-la-prueba-de-chips-de-nuevo-registro-toc-epu1
source: "lote nocturno B de 2.3.1 (5-dic-2026)"
---

# La prueba de chips de Nuevo registro espera la fila antes de tocar

`ProductividadLote23UITests.test_newRecord_typingSuggestsPreviousDescriptions_andTappingFillsTheExactText` tocaba la
sugerencia justo después de `typeText`. En iOS 27 el teclado sigue entrando y la fila se recoloca debajo: el toque
puede caer en otro sitio (`.claude/rules/testing.md`, «Tocar algo justo después de `typeText`»).

## Hecho (5-dic-2026)

Espera a que la fila se asiente (`app.waitForSettledLayout(of: suggestion)`) antes de tocar, como
`BandejaSugerenciasChipsUITests`. La clase entera, verde (3 de 3 casos) en la Mini, iPhone 17 Pro, iOS 27.2.
