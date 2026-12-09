---
id: account-currency-migration-posts-rates-notice-twice
status: done
priority: medium
area: currency
created: 2026-12-08
updated: 2026-12-08
source: «Encontrado» del lote L18 (PR #1395), fuera de su toca; encolado en el lote restos de tasas 2.4
card: tablero-cambiar-la-divisa-de-una-cuenta-avisa-do-6wjf
---

# Cambiar la divisa de una cuenta avisa dos veces que llegaron tasas nuevas

## Qué pasaba

Al cambiar la divisa de una cuenta, `AccountCurrencyMigrationService.prepareRates` trae antes las tasas que hacen falta
con `ExchangeRateService.fetchRates` y después posteaba a mano `.yalaExchangeRatesUpdated`. Desde el lote L18,
`fetchRates` ya avisa solo (`announceRatesPersisted`) cuando guarda alguna fila, así que el aviso salía doble: el Panel,
Estadísticas y el conversor recalculaban dos veces por el mismo guardado. Y sin filas nuevas se avisaba igual.

## Arreglo (lote restos de tasas 2.4)

Se quita el aviso manual: queda el de `fetchRates`, uno por guardado y ninguno si no se guardó nada. `prepareRates` gana
un parámetro `service:` (por defecto `ExchangeRateService.shared`) para poder probarlo con un proveedor falso.

Prueba: `YalaTests/LoteRestosTasas/CambioDeDivisaDeCuentaAvisaUnaVezTests` (un guardado = un aviso; sin filas = ninguno).
Mutante: reponer el aviso manual → los dos casos en rojo.

## Criterio de hecho (AC)

- [x] Un guardado de tasas durante el cambio de divisa de una cuenta da un solo aviso.
- [x] Prueba con mutante.
