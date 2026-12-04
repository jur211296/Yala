---
id: 2026-12-04-hallazgos-sueltos-favoritos-y-sentry
status: done
priority: medium
area: registro · sentry
created: 2026-12-04
updated: 2026-12-04
source: hallazgos h-aab0712352, h-9751c5cb17 y h-aaaf913798 (cierres de 2.3.1) · card tablero-favoritos-en-el-iphone-se-importe-sin-se-inf3
---

# Favoritos en el iPhone SE y la ciudad que llegaba a Sentry

Tres hallazgos sueltos que Jürgen encoló el 4-dic. Base `origin/2.3.1`.

## 1 · En el iPhone SE el favorito no dejaba el importe seleccionado — ya resuelto

Medido sin cambiar código: el caso `FavoritesAlRegistrar23UITests#test_f1_…` pasa 5 de 5 en el iPhone SE y la clase
entera en el 17 Pro. Detalle e inferencia de qué lo curó en `tickets/done/se-favorite-tap-does-not-select-the-amount.md`.

## 2 · La marca del favorito elegido se pierde con el teclado — fuera, espera decisión

La fila de favoritos se pliega con el teclado a propósito (ajuste 1 de la hoja B1) y al volver no recuerda qué favorito
se tocó. Arreglarlo es elegir diseño: card «Espera decisión» `tablero-nuevo-registro-al-tocar-un-favorito-la-f-emxc` con
tres opciones (A recomendada: vuelve marcada; B: no se pliega; C: sin marca) y capturas del antes en
`~/Claude/entregas/2026-12-04-favoritos-se-y-ciudad-sentry/evidencia/punto2-antes-tira.png`.

## 3 · Sentry recibía la ciudad aunque no guardara la IP — arreglado

**Medido (4-dic, API de Sentry):** los avisos de la app (`yala-ios`) llegaban con `ip_address: null` y
`user.geo = {city: Lima, country_code: PE}` hasta el 1-dic. Los del gateway (`yala-gateway`) solo con `country_code: US`,
el país del centro de datos de Cloudflare. Con tres eventos de prueba (entorno development) al mismo proyecto: sin
`user.geo`, Sentry rellena la ciudad desde la IP de quien envía **aunque el evento pida `infer_ip: never`**; con
`user.geo = {}` (o sus campos a `null`), el evento queda sin ubicación.

**Arreglo:** la limpieza de los avisos manda siempre un `geo` vacío.
- App: `ErrorReportingService.scrub` construye el usuario con solo el id anónimo de la instalación y `Geo()` vacío,
  también cuando no hay id (`Yala/Services/ErrorReporting/ErrorReportingService.swift`).
- Gateway: `scrubEvent` deja `event.user = { geo: {} }` en vez de borrarlo (`gateway/src/sentry.ts`). No desplegado: lo
  decide Jürgen.

**Pruebas:** `YalaTests/HallazgosSueltosFavoritosYSentry/SentrySinCiudadTests` (3 casos, serializa el evento real del
SDK: rojos antes, verdes después) y dos casos nuevos en `gateway/test/sentry.scrub.test.ts` (rojos antes, verdes
después; suite del gateway 960/960).

**Fuera de este cambio:** los eventos ya guardados en Sentry conservan «Lima». No hace falta tocar ningún ajuste del
proyecto de Sentry.
