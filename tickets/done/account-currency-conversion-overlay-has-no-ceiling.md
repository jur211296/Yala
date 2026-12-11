---
id: account-currency-conversion-overlay-has-no-ceiling
status: done
priority: medium
area: "accounts, currency, fx, ux"
created: 2026-09-09
updated: 2026-12-10
source: review adversarial de changing-an-account-currency-orphans-its-whole-history (2026-09-09)
---

# Convertir una cuenta con años de histórico puede dejar la pantalla tapada varios minutos sin salida

## Qué le pasa al usuario

Confirma la conversión de una cuenta con tres años de movimientos y con mala cobertura. La pantalla
se tapa con un indicador que **da vueltas sin decir cuánto queda**, no hay botón de cancelar, el
gesto de cerrar está desactivado y el aspa de la barra queda debajo del velo. La única salida es
matar la app.

Matarla ahí no corrompe nada —la conversión aún no se ha guardado— pero el usuario no lo sabe.

## Lo medido (2026-09-09)

`Yala/Services/AccountCurrencyMigrationService.prepareRates` pide una fecha por fila y se las pasa a
`ExchangeRateService.fetchRates` (`:317-336`), que agrupa en rangos contiguos y lanza **una petición
HTTP secuencial por rango**, con `Task.sleep(0.3)` entre cada una y timeouts de 30-60 s
(`ExchangeRateAPIService.swift:86,177`). Con ~150 días sueltos son ~150 peticiones en serie.

Tampoco hay guard de red antes de empezar.

El contraste lo invoca el propio código: el overlay del cambio de divisa **preferida**
(`CurrencySettingsView.swift:83-105`), que este espeja, usa `ProgressView(value:total:)`
**determinado**. Aquí no hay ni progreso ni cota porque `fetchRates` no reporta ninguno.

## Criterio de hecho (AC)

- [x] La conversión enseña progreso real, o una cota, o se puede cancelar. (Decidir cuál.) — las tres: progreso por
  pasos, tiempo que falta y «Cancelar» (decisión de Jürgen del 2026-12-09, punto 7 de las maquetas de cuentas 2.4).
- [x] Si no hay red, se dice antes de empezar en vez de tapar la pantalla y agotar timeouts.

## Relacionados

- `changing-an-account-currency-orphans-its-whole-history` — de donde sale.

## Medido en 2.1 (triage 2026-10-08)

- El velo sigue indeterminado: `ProgressView()` sin valor en `currencyConversionOverlay` (`Yala/App/Views/Accounts/AccountFormView.swift:337-343`), sin cancelar, con `.interactiveDismissDisabled` (`:273`).
- `confirmCurrencyConversion` (`AccountFormViewModel.swift:790-810`) entra directo a `AccountCurrencyMigrationService.prepareRates` (`:76-100`) sin guard de red; `ExchangeRateService.fetchRates` (`:317-334`) sigue secuencial por rango con `Task.sleep(0.3)`, timeouts en `ExchangeRateAPIService.swift:86,177`.
- El PR #400 (`4ec6f0c5e`) añadió fechas a pedir (`RateNeeds` de programados, favoritos y borradores), no progreso ni cota.

Triage 2026-10-08: abierto · medium → medium · el velo sigue sin progreso, sin cancelar y sin guard de red; el PR #400 solo añadió fechas a la misma espera.

## Resuelto (cuentas 2.4, 2026-12-10)

Punto 7 de `tickets/backlog/2026-12-07-maquetas-cuentas-2-4.md` (card `tablero-cambiar-la-divisa-de-una-cuenta-con-much-6hkk`).

- **Pantalla nueva** (`Yala/App/Views/Accounts/CambioDeDivisa/`): porcentaje, barra, los tres pasos con su cifra (tasas
  por días, registros, guardar), «Quedan unos N s» y «Cancelar». Al terminar, el resumen; al cancelar, «No se cambió
  nada»; sin conexión y con tasas que faltan, no empieza y lo dice.
- **Cancelar no deja nada a medias**: la conversión se parte en bajar tasas y calcular los importes nuevos sin escribir
  (los dos cancelables) y escribir + guardar de una vez, sin `await` entre la última comprobación y el `save`
  (`AccountCurrencyMigrationService.planHistoryInSteps` / `applyHistory`). Lo único que queda de una conversión
  cancelada son las tasas bajadas.
- `ExchangeRateService.fetchRates` informa del avance por días y corta entre rangos si la tarea se cancela.
- Pruebas: `YalaTests/CambioDeDivisa24/` (14 casos, 9 mutantes) y `YalaUITests/CambioDeDivisa24/`.
