Yala
# Favoritos en el iPhone SE (importe sin seleccionar y bolita que se pliega) y la ciudad que sigue llegando a Sentry
---
toca: Yala/App/Views/Transactions/Components/FavoriteAmountSelection.swift, Yala/App/Views/Transactions/Components/FavoriteChipsRow.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/Services/ErrorReporting/ErrorReportingService.swift, Yala/App/Logic/ErrorReportScrubLogic.swift, gateway/src/sentry.ts, gateway/test/sentry.scrub.test.ts, YalaTests/HallazgosSueltosFavoritosYSentry/, YalaUITests/Flows/FavoritesAlRegistrar23UITests.swift, tickets/backlog/se-favorite-tap-does-not-select-the-amount.md, tickets/backlog/2026-12-04-hallazgos-sueltos-favoritos-y-sentry.md, tickets/done/2026-12-04-hallazgos-sueltos-favoritos-y-sentry.md, docs/TICKETS.md
esfuerzo: high
cierre: cierra-sola
pruebas-ui: si
---

## Contexto
Jürgen aprobó el 4-dic («Encola lo que recomiendes») estos hallazgos de cierres de 2.3.1:
1. (h-aab0712352) En el iPhone SE, tocar un favorito abre el teclado pero no deja el importe seleccionado, y lo que se escribe no lo reemplaza (en el iPhone 17 Pro sí). Ya tiene ticket: `tickets/backlog/se-favorite-tap-does-not-select-the-amount.md` (el caso `FavoritesAlRegistrar23UITests#test_f1_tappingAFavorite_opensTheKeyboardWithTheAmountSelected` cae 2 de 2 en el SE). Su siguiente paso está escrito ahí: fechar el fallo y mirar si la petición de selección llega antes de que el campo tenga el foco.
2. (h-9751c5cb17) Tocar una bolita de Favoritos la estira con su nombre, pero el formulario abre el teclado y la fila se pliega; al cerrar el teclado, la fila vuelve sin esa marca.
3. (h-aaaf913798) La geolocalización por ciudad («Lima») sigue llegando a Sentry aunque la IP ya no se guarda. Averigua por qué camino llega (SDK de la app, gateway, ajuste del proyecto de Sentry) y corta el que esté en el código.

## Qué se pide
0. Paso 0: localiza los archivos exactos (selección del importe, fila de favoritos, servicio de reporte de errores, `gateway/src/sentry.ts`) y compruébalos con `mirar` contra las sesiones vivas. Lista en el cierre las rutas exactas que tocaste.
1. Punto 1: corre primero el caso en el iPhone SE para confirmarlo en 2.3.1; arregla con lo mínimo y que el caso pase en el SE y en el 17 Pro.
2. Punto 2: arregla solo si el comportamiento esperado ya está decidido (maqueta, decisión o ticket) y se reduce a «la fila no se pliega al abrir el teclado y conserva la marca». Si hay que elegir entre opciones de diseño, no lo adivines: card «Espera decisión» con las dos opciones y capturas antes/después.
3. Punto 3: el cambio es solo de código (limpieza de la geolocalización antes del envío, en la app o en el gateway) con una prueba que fije que el evento no sale con la ciudad. Si hace falta cambiar un ajuste del proyecto de Sentry (no es código), NO lo cambies: déjalo escrito paso a paso para Jürgen en el cierre. No cambies el texto de la política de privacidad ni toques `Web/`: la política es decisión de Jürgen.

## Qué NO hay que tocar
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`.
- No toques el asistente «Crear un favorito con Yala IA» (tiene su propia card) ni los textos.
- No despliegues el gateway a staging ni producción: el cambio del gateway queda en el PR y su despliegue lo decide Jürgen.

## Cómo se sabe que esta bien
El caso de favoritos pasa en el iPhone SE y en el 17 Pro (solo ese caso y los de su clase; la suite de interfaz entera una vez al final); prueba nueva del punto 3 que falla antes y pasa después; `npm test` del gateway en verde si lo tocas; suite unitaria en verde.

## Cómo trabajar (común)
- Antes de tocar nada, confirma CADA punto contra el código actual de `origin/2.3.1` (revisa commits, PR mergeados y cards done: otra sesión pudo resolverlo). Lo que ya no pase, no lo toques: anótalo en el cierre como «ya resuelto» con la evidencia. Los hallazgos están en la bandeja: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos` (los ids van entre paréntesis).
- Cada punto que sí pase: ticket con su card (enlázala o créala con `tablero`; todo ticket nuevo lleva card), arreglo mínimo y una prueba que fije el comportamiento. Si un punto resulta grande o pide una decisión de producto, diseño o privacidad, déjalo fuera con una card «Espera decisión» (con las opciones) y dilo en el cierre; no lo adivines.
- Si un arreglo toca dinero, nube, migraciones, fechas o formularios, pasa por el revisor con checklist.
- Cualquier cambio visible: `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia del lote, listadas en el cierre.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala (si el trabajo choca con ellos: para y avisa con `BLOQUEANTE:`). Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Arranca sobre `origin/2.3.1`. Un solo rebase antes del PR, con el simulador apagado; un solo build y un solo arranque del simulador.
- Al cerrar deja la Mini limpia: apaga los simuladores que usaste, borra su data, quita el worktree y las cachés de XcodeBuildMCP si el PR ya entró.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la lista de puntos con su resultado (arreglado / ya resuelto / fuera con card) y el informe como Página.

## Paso 0 — decisiones

> Resueltas en autónomo (modo semi, bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

Hechos medidos antes de decidir (Max, 4-dic, sobre `origin/2.3.1`):
- Los tres hallazgos siguen abiertos en el código de `origin/2.3.1`; ningún PR mergeado los toca.
- Sentry (API, proyecto `yala-ios`): los eventos de la app llegan con `ip_address: null` y `user.geo.city = "Lima"` hasta el 1-dic. Los del gateway (`yala-gateway`) llegan solo con `country_code: US`: es el centro de datos de Cloudflare, no la persona.
- Tres eventos de prueba (entorno development) al mismo proyecto: sin `user.geo` → Sentry pone `Lima`; con `user.geo = {}` o con sus campos a `null` → `geo: None`. `infer_ip: never` (ya en la app y el gateway) no basta: Sentry geolocaliza la IP de quien envía si el evento no trae `geo`.
- La fila de favoritos se pliega con el teclado por decisión de la hoja B1 («ajuste 1», comentario en `NewTransactionView`): no es un descuido.

**D1 · Punto 3: ¿dónde se corta la ciudad?** → En el código: la limpieza del evento manda siempre `user.geo` vacío, en la app (`ErrorReportingService.scrub`) y en el gateway (`scrubEvent`).
Por qué: medido que con `geo` vacío Sentry no geolocaliza; es código y tiene prueba. Alternativa descartada: ajuste del proyecto de Sentry (no hace falta y no es código; queda como opción en el cierre).

**D2 · ¿El gateway también, si hoy solo da el país de Cloudflare?** → Sí, la misma línea y su prueba.
Por qué: es el mismo mecanismo y la misma promesa («sin geolocalización»); un centro de datos de Cloudflare en Lima daría la ciudad. No se despliega (lo decide Jürgen).

**D3 · Punto 2: ¿se arregla?** → No: card «Espera decisión» con opciones y capturas.
Por qué: «no plegar la fila con el teclado» deshace el ajuste 1 de B1, y «conservar la marca al volver» es una elección de diseño (¿la marca sigue si luego cambias el importe o la categoría?). El encargo pide no adivinar.

**D4 · Punto 1: alcance del arreglo** → Mínimo en `focusAndSelectAmount` / `SelectsAmountOnRequest` tras medir en el SE; sin tocar la fila de favoritos ni textos.
Por qué: el encargo lo pide así. Se mide primero (caso en SE y 17 Pro) y se fecha el fallo.

**D5 · Prueba del punto 3** → Swift Testing sobre la limpieza real del SDK (`ErrorReportingService.scrub` deja de ser `private`), serializando el evento; en el gateway, vitest sobre `scrubEvent`.
Por qué: fija lo que sale por el cable, que es lo que Sentry lee.

**D6 · Revisor con checklist** → Se corre en el gate si el selector lo dispara (formulario de registro).
