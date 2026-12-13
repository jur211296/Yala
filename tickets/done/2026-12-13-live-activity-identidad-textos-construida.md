---
id: 2026-12-13-live-activity-identidad-textos-construida
status: done
area: "live-activities, l10n"
priority: medium
created: 2026-12-13
updated: 2026-12-13
card: YAL-420
source: "pieza 1 de 2 de la identidad de la Live Activity (YAL-407); maquetas docs/propuestas/live-activity-identidad-yala/"
---

# Live Activity: textos «Aprobar en Yala» y monto corto de la isla (pieza 1 de 2)

Card: [YAL-420](https://linear.app/yala-pe/issue/YAL-420) · Part of [YAL-407](https://linear.app/yala-pe/issue/YAL-407).
La cara índigo y el logo son la pieza 2 (YAL-421); el ticket de backlog
`tickets/backlog/2026-12-12-live-activity-identidad-yala.md` lo cierra esa pieza.

## Qué cambia para la persona

- El botón de un gasto de Apple Pay al que le falta la cuenta o la categoría dice **«Aprobar en Yala»** (antes
  «Completar»); sin monto, **«Poner el monto en Yala»** (antes «Completar en Yala»; en es-ES, «Poner el importe en Yala»).
- Las etiquetas de lo que falta dicen **«Falta la cuenta»** y **«Falta la categoría»** (antes «Sin cuenta» / «Sin
  categoría»), en Apple Pay y en el pago planificado. «Elegir cuenta» del pago planificado sigue igual: es un botón.
- En la isla compacta, el monto va **sin «S/»** y **sin decimales desde 1 000**: 42.90, 954.50, 1,255, 12,480. Un pago en
  otra moneda lleva su código delante («USD 42.90»), porque «$» es el símbolo de seis monedas. La pantalla bloqueada y la
  isla expandida siguen con el monto entero. Vale para Apple Pay y el pago planificado; el presupuesto ya enseña su
  porcentaje («91 %») y no cambia.
- Los 16 idiomas traducidos; el botón sin monto tiene su propia etiqueta de VoiceOver (antes compartía la de
  «Completar»).

## Cómo

- `LiveActivities24Logica.montoCompacto(_:moneda:principal:locale:)`: función pura. La moneda principal es
  `CurrencyDefaults.currentPreferred`.
- Apple Pay: la tarjeta guarda `importe` y `moneda` (opcionales, para leer lo guardado antes). El intent solo pasa el texto
  formateado, así que `LiveActivities24ApplePay.importeYMoneda` los rederiva del pago crudo con las mismas piezas que el
  intent (`ApplePayAmountParser` + `ApplePayCurrencyHint.notificationCurrency`). Sin ellos, la isla enseña el monto entero,
  como antes.
- Pago planificado: `Datos` lleva `importe` y `moneda` del pago.
- Gancho nuevo `-uitest-live-demo applepay-monto-grande` (S/ 12,480.00).

## Pruebas

- `YalaTests/LiveActivities24/IdentidadTextos/LiveActivities24IdentidadTextosTests`: monto corto (42.90, 954.50,
  1,254.90, 12,480.00, US$, el borde de 1 000, otro idioma), botones y etiquetas por estado (sin monto, falta cuenta, falta
  categoría, completo, guardado), pago planificado, claves en los 16 idiomas y paridad.
- Mutantes: «Sin cuenta» de vuelta en `es` y el monto con decimales siempre ⇒ 6 tests rojos (monto, isla de Apple Pay,
  claves por idioma, español). Restaurados.

## Queda

- `.frame(maxWidth: 64)` de la isla (`LiveActivities24Tarjetas.swift`, pieza 2): con el texto corto, «12,480» cabe;
  «USD 12,480» probablemente no. Quitarlo o subirlo lo decide la pieza 2.
- La isla no sale en las capturas del simulador: verla en el iPhone 14 con el gancho `applepay-monto-grande` (device-QA).
- Capturas «después»: en el simulador de la Mini la tarjeta no se abrió el 13-dic (`liveactivitiesd`: «No record for
  com.jurgenschmidt.yala.dev» tras instalar; la app no registra error). En `capturas/2026-12-13-live-activity-identidad-textos/`
  solo hay el «antes». El «después» va al device-QA en el iPhone 14: `-uitest-live-demo` con `applepay`,
  `applepay-sin-cuenta`, `applepay-sin-monto`, `applepay-guardado`, `pago-sin-cuenta` y `applepay-monto-grande`.
- XCUITest `LiveActivities24UITests.test_applePay_saveFromTheCard_takesTheExpenseOutOfTheInbox`: intermitente con este
  cambio (2 de 5 verdes; la base, 4 de 4), aunque su camino no ejecuta código nuevo. Card YAL-425.
