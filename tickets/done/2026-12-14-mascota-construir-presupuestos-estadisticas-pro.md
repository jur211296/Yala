---
id: 2026-12-14-mascota-construir-presupuestos-estadisticas-pro
status: done
priority: medium
area: design-system
created: 2026-12-15
updated: 2026-12-15
card: YAL-453
source: "Pieza 7 de 11 de la construcción de la mascota Yala IA (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Decisiones finales de Jürgen del 14-dic-2026, 20:40."
---

# Mascota Yala IA en presupuestos, estadísticas, hitos y Yala Pro

Card: [YAL-453](https://linear.app/yala-pe/issue/YAL-453). Construcción completa: `tickets/backlog/2026-12-14-mascota-yala-construir.md`.
Maquetas: `docs/propuestas/2026-12-14-mascota-yala-fiel/` (puntos 11, 13, 14, 16, 17 y 18).

## Hecho cuando

- Punto 11: «Presupuestos para ti» a todo el ancho, con el radio de las tarjetas de presupuesto y Yala IA a la izquierda.
- Punto 13: el resumen de la IA en Estadísticas › Resumen lleva la cara de Yala IA en lugar de la chispa.
- Punto 14: en los hitos de 10, 50 y 100 registros Yala IA celebra asomada al anillo, sin «¡increíble!» ni comparaciones.
- Punto 16: tarjeta serena arriba de la lista al cruzar el 90 % o el 100 %, una vez por presupuesto y período, sin rojo.
- Puntos 17 y 18: Yala IA en el sitio de la estrella de la oferta Pro y junto al icono de la función Pro.
- Textos en los 16 idiomas (tabla `MascotaPresupuestos`), pruebas en `YalaTests/MascotaPresupuestos/` y capturas reales.

Decisiones de construcción: `## Paso 0` del encargo (viaja al PR).

## Qué se hizo (2026-12-15)

- **Punto 11 · «Presupuestos para ti»**: a todo el ancho, con el radio de las tarjetas de presupuesto y Yala IA
  («propone») a la izquierda. Con Pro dice la primera propuesta local («Te propongo S/ 450.00 al mes para Supermercado.»,
  un presupuesto nuevo antes que un ajuste); sin Pro o sin propuesta, el texto de siempre; con «Ocultar montos», «Tengo
  una propuesta para X.». Se calcula un cuadro después de pintar y se guarda por versión de datos. Apagada, como era.
- **Punto 13 · Estadísticas › Resumen**: el resumen de la IA lleva la Gota en lugar de la chispa y VoiceOver lo lee
  «Yala IA: …» (`InsightCard(firmaYalaIA:)`).
- **Punto 14 · hitos**: la Gota «hito» asomada arriba a la derecha del anillo (la única animada de la hoja). Con la
  mascota, el texto de 50 pierde «¡Impresionante!» y el de 100 «Eres un experto en finanzas»; el de 10 no cambia.
- **Punto 16 · presupuesto cerca y pasado**: tarjeta a todo el ancho arriba de la lista con la Gota serena: «Movilidad
  pasó por S/ 2,935.00. ¿Lo ajustamos o lo dejas así este mes?» / «QA 90 va por el 90 % de lo planeado. …», con
  «Ajustar» (abre su editor) y «Dejar así». Una vez por presupuesto, período y nivel (90 % y más de 100 %), primero el
  que más se pasó, sin «Único», inactivos ni períodos cerrados, y nunca con la página oculta. Sin rojo ni vidrio.
  Lógica y vista en archivos propios (`MascotaPresupuestoAvisoLogic`, `MascotaPresupuestoAvisoTarjeta`); no se tocó la
  lógica de avisos ni de límites.
- **Punto 17 · oferta Pro**: la Gota «insigniaPro» en el sitio de la estrella del paywall, la oferta de prueba y la
  oferta de Primeros pasos, y «Te aviso 2 días antes de que termine la prueba.» solo si ese aviso se agenda de verdad
  (permiso de avisos, plan con prueba y fecha futura).
- **Punto 18 · función Pro**: la Gota junto al icono de la función en la hoja de la función Pro; lo que hace lo dice el
  ejemplo que ya tenía (voz, foto).
- Textos en la tabla `MascotaPresupuestos` de los 16 idiomas; pruebas en `YalaTests/MascotaPresupuestos/` (13).

## Capturas

`~/Claude/entregas/2026-12-15-mascota-construir-presupuestos-estadisticas-pro/evidencia/` (antes = mascota apagada,
después = encendida; tema Claro y Oscuro), y en el artifact del cierre. La tarjeta del punto 16 se comprobó en la app:
cuatro lanzamientos seguidos enseñaron Movilidad, QA 118, QA 100 y QA 90, una vez cada uno, y el quinto ninguna.

## Decidido sin consultar

- **Banner con monto solo con Pro**: sin Pro el asistente pide Pro y no se le promete una cifra que no abre.
- **La tarjeta del punto 16 va arriba del banner**, y el banner se queda (la maqueta los superponía).
- **«Cerca» usa la Gota en reposo**: el componente no tiene estado «presupuesto cerca». «Pasado», la cara serena.
- **Lo visto se guarda en este dispositivo** (`mascota.presupuestos.avisosVistos`, tope de 200 claves) y se marca al
  aparecer, no al contestar: «una vez» es una vez aunque no se toque.
- **«este mes / esta semana / este año»** según el tipo del presupuesto.
- **Tamaños**: 36 pt en la tarjeta y el banner, 48 en el hito, 32 en la estrella de la oferta y 40 junto a la función.
- **Hitos**: los textos sobrios solo con la mascota; con ella apagada, los de siempre.
- **Punto 18 en la hoja de la función (`UpgradePromptSheet`)**, que es lo que dibuja la maqueta. `OfertaProBeneficiosCard`
  y `OfertaProTodosLosBeneficiosPage` (del `toca`) no cambian: ya dicen qué hace cada función y una Gota por fila sería
  ruido.

## Saltado o asumido

- **Ampliaciones fuera del `toca`**: `InsightsTabView.swift` (una línea), `ProPurchaseComponents.swift` (cabecera del
  paywall), `SetupCompleteTrialOfferSheet.swift` (estrella de la oferta de Primeros pasos), `UpgradePromptSheet.swift`
  (punto 18), archivos nuevos `Logic/MascotaPresupuestos/`, `Views/Planning/MascotaPresupuestos/`,
  `Views/Subscription/MascotaPro/` y `qa/coverage/mascota-yala-ia.json`.
- `AIInsightCardComponents.swift` (del `toca`) no hizo falta: el resumen se pinta con `InsightCard`.
- Rachas: llegan con la 2.5, no se construyeron.
- «Vaciar datos» no borra `mascota.presupuestos.avisosVistos` (las claves llevan el id del presupuesto: tras vaciar no
  vuelven a casar con nada).
- iPhone 14: no se usó; todo se verificó en el simulador.

## Encontrado

- `-uitest-seed-budget-states` vuelve a crear sus cuatro presupuestos en cada arranque sin `-uitest-reset` (ids nuevos,
  duplicados): no es idempotente como `-uitest-seed`.
- La oferta de prueba no sale lanzando con `simctl` sin `-uitest-fake-prices` (sin StoreKit no se sabe si hay prueba).

## Lección

Un `.task` colgado de una vista cuyo `body` es un `if` falso no corre: la línea del aviso de la oferta medía el permiso
ahí y no salía nunca. La medición va en el contenedor que siempre existe (`midePermisoDeAvisos`).
