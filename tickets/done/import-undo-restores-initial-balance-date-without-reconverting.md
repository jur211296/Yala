---
id: import-undo-restores-initial-balance-date-without-reconverting
status: done
priority: low
area: "fx, importar"
created: 2026-12-08
updated: 2026-12-08
source: detector de la card 6 del lote L18 (`EntradaDeConversionSinRecalcularTests`)
card: tablero-deshacer-una-importacion-devuelve-la-fec-cyka
---

# Deshacer una importación devuelve la fecha del saldo inicial sin volver a convertirlo

## Qué pasa

Al importar registros más antiguos que el saldo inicial de una cuenta, la importación retrasa la fecha de ese
saldo. «Deshacer importación» la devuelve a donde estaba (`ImportUndoService.performUndo`, paso 2), pero no vuelve
a convertir el importe a la divisa preferida. La fecha es una entrada de la conversión: el saldo inicial queda
convertido con la tasa del día al que lo movió la importación, y marcado como definitivo.

Solo se nota si la cuenta tiene una divisa distinta de la preferida y la tasa cambió entre las dos fechas.

## Cómo se encontró

Es el primer hallazgo vivo del detector nuevo de la card 6 (lote L18). Su gemelo, el mismo movimiento de fecha en
`InitialBalanceService.updateInitialBalanceDateIfNeeded`, ya recalcula desde el ticket
`initial-balance-date-move-leaves-converted-amount-stale`.

## Arreglo propuesto

Una línea tras `transaction.date = date`: `transaction.recalculatePreferredCurrency(context: context)`, como en
`InitialBalanceService`. Sin `save()` nuevo: el paso ya guarda. Al arreglarlo, retirar su exención de
`YalaTests/LoteL18Tasas/EntradaDeConversionSinRecalcularTests.swift` (el caso de igualdad lo pedirá).

## Criterio de hecho (AC)

- [x] El saldo inicial devuelto a su fecha se vuelve a convertir con la tasa de esa fecha.
- [x] Prueba con mutante: sin la línea, el importe convertido conserva la tasa de la fecha de la importación.
- [x] Exención retirada del detector.

## Hecho (lote restos de tasas 2.4, 2026-12-08)

Una línea tras `transaction.date = date` en `ImportUndoService.performUndo`: `recalculatePreferredCurrency(context:)`. Sin
`save()` nuevo. Exención retirada de `EntradaDeConversionSinRecalcularTests`: verde sin ella, rojo si se quita el arreglo.
Prueba: `YalaTests/LoteRestosTasas/DeshacerImportacionReconvierteElSaldoTests`, con mutante.
