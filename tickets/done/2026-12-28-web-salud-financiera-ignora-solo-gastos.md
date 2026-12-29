---
id: 2026-12-28-web-salud-financiera-ignora-solo-gastos
status: done
priority: medium
area: web
created: 2026-12-28
updated: 2026-12-29
source: Encontrado al rediseñar Estadísticas (YAL-810).
---
# App web: la salud financiera no se entera de «Solo gastos»

**Qué ve la persona.** Con «Solo gastos» activado, la nota de la web sigue contando «Lo que te queda» y sigue hablando del dinero en sus cuentas.

**Causa, medida en el código.** `webapp/src/worker/lecturas/saludFinanciera.ts` lee `cal.prefs.get("expensesOnlyMode")`, pero `loadPrefs` (`shared-core/src/toolCore.ts`) solo pide `defaultCurrencyCode`, `firstWeekday` y `timeZoneIdentifier`. El valor nunca llega y `solo_gastos` sale siempre `false`. Se reprodujo con el arnés local, no contra staging.

**Qué falta.** Que la lectura reciba esa preferencia, con una prueba que la siembre y espere `solo_gastos: true`. Ninguna prueba lo cubre hoy.

**Mientras tanto.** El texto de «Para decidir hoy» en Estadísticas ya usa la preferencia de la pantalla; la nota, no.

## Resolución

Terminado el 2026-12-29 (YAL-827), junto con PANEL-04. `saludFinanciera.ts` lee la preferencia aparte, sin tocar `loadPrefs`, que comparten el conector y el gateway. Una prueba la siembra y espera `solo_gastos: true`.
