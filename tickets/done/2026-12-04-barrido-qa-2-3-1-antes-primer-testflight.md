---
id: 2026-12-04-barrido-qa-2-3-1-antes-primer-testflight
status: done
priority: high
area: "qa"
created: 2026-12-04
updated: 2026-12-04
source: "encargo encargos/lanzados/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md · card tablero-barrido-qa-de-2-3-1-en-el-iphone-14-ante-9h0p"
---

# Barrido de QA de 2.3.1 en el iPhone 14 antes del primer TestFlight

Hecho el 4-dic-2026 en la Mini, con el iPhone 14 por Device MCP y Yala Dev de `origin/2.3.1` (`a6e84f422`) contra
staging.

## Resultado

- Lo nuevo de 2.3.1 pasa en el iPhone 14: primer uso (L07), hoja «Cuenta» sin cuentas, el «+» único, Solo gastos lote D,
  Compartido con la categoría elegida, Dividir una boleta sin coma y la sugerencia en vivo de la Bandeja.
- Los flujos críticos pasan: entrar con Google, registrar, presupuestos, pagos planificados, Panel, vaciar datos y cerrar
  sesión.
- Dos hallazgos nuevos de gravedad baja, sin bloquear el primer TestFlight, con su card cada uno. Se arreglaron el
  mismo día (encargo `encargos/lanzados/2026-12-04-hallazgos-del-barrido-2-3-1.md`): ver «Hallazgos» abajo.
- La card del lote D de Solo gastos pasó a done.
- Antes de subir hacen falta dos cosas. Jürgen despliega el esquema de iCloud del campo de Compartido, porque sin él el
  preflight frena la subida. Y el encargo de subida pasa la versión de 2.3 a 2.3.1.

Informe: `docs/qa/barrido-2-3-1-antes-primer-testflight/lista.md` · Tanda: `docs/qa/barrido-2-3-1-antes-primer-testflight/tanda.md`.

## Hallazgos

### H1 · Yala IA con «Solo gastos» habla de ingresos y no da lo gastado

Card: `tablero-yala-ia-con-solo-gastos-la-presentacion-b8ca`.

**En lenguaje de usuario.** Uso Yala en «Solo gastos» y abro la presentación de Yala IA. En el paso del enfoque me ofrece
«Mira tanto los gastos como los ingresos por igual», y su vista previa dice «Tus ingresos cubren los gastos del mes.
Buen ritmo.». Yo no registro ingresos. Después le pregunto «¿Cuánto dinero tengo?»: me explica el modo, pero no me dice
cuánto llevo gastado.

**Lo medido.**

- Textos: `yalaAI.onboarding.step4.focusBalancedDescription` y `yalaAI.onboarding.step4.focusBalancedQuote`
  (`Yala/Resources/es.lproj/Localizable.strings:4130` y `:4133`).
- El lote D quitó los ingresos y saldos del contexto de Yala IA con el modo (PR #1292). Sin otra cifra, el modelo
  explica el modo y no responde lo gastado, que el guion del lote D esperaba.
- El PR #1304 (lote B, textos y marcas de Solo gastos) no toca la presentación de Yala IA.
- Capturas: `docs/qa/barrido-2-3-1-antes-primer-testflight/capturas/05-*` y `06-*`.

**Criterios de aceptación.**

- [x] Con «Solo gastos», la presentación de Yala IA no ofrece ni enseña nada sobre ingresos.
- [x] Con el modo, «¿Cuánto dinero tengo?» responde con lo gastado del período, o queda decidido por qué no.
- [x] Tests que fallan si vuelve el texto de ingresos con el modo encendido.

**Cómo quedó (4-dic-2026).** Con el modo, «Equilibrado» dice «Te cuenta en qué se va tu dinero, sin presionarte.» y su
vista previa «Este mes llevas un gasto parecido al del mes pasado. Buen ritmo.», en los 16 idiomas (tabla propia
`YalaIASoloGastos.strings`). Sin el modo, los textos de siempre. La regla del modo de Yala IA pide empezar por lo gastado
este mes (`periods.current_month.expense`) y luego explicar el modo. Tests: `YalaTests/HallazgosBarrido231/YalaIAPresentacionSoloGastosTests`
y `SoloGastosYalaIAContextTests.cuantoDineroTengo_laReglaPideLoGastadoYLaCifraViaja`. La respuesta real del modelo no se
midió (la contesta el modelo en staging): va en el guion del iPhone.

### H2 · «Crear mi primer grupo» llega a Grupos sin el formulario si la app no se relanza

Card: `tablero-crear-mi-primer-grupo-con-una-cuenta-com-raqp`.

**En lenguaje de usuario.** Instalo Yala, toco «Dividir gastos con amigos», entro con Google y elijo «Crear mi primer
grupo». Mi cuenta ya tenía Yala completo. Al reabrir, Yala me deja en Compartido, pero no me abre el formulario del
grupo nuevo: tengo que buscar «Nuevo grupo».

**Lo medido.**

- Recorrido: «Ya casi está» › reabrir › consentimiento de Grupos › Google se lanza solo › «Tus datos en tu cuenta de
  Yala» › «¡Tu cuenta está lista!» › Empezar › Compartido, sin formulario.
- El lote L07 (ticket `groups-organizer-intent-is-lost-on-relaunch`) guarda la marca en
  `adoptCompleteAccountFromGroups` (`Yala/App/ContentView.swift:1844`). Solo la consume el arranque tras un relanzamiento
  (`runReturningUserPostChecks`, `:3288`). Si el adopt termina en el mismo proceso, `welcomeCoverDidDismiss` la retira
  (`:3703`) y la persona queda en la pestaña Grupos sin formulario.
- No rompe el flujo: el grupo se crea con un toque más.

**Criterios de aceptación.**

- [x] Quien venía a crear su primer grupo ve el formulario con relanzamiento y sin él.
- [x] La marca sigue caducando y no reabre el formulario días después.
- [x] Un test cubre el camino sin relanzar.

**Cómo quedó (4-dic-2026).** El cierre de la bienvenida consume la marca cuando la persona entra en la app (onboarding
completo y ninguna otra pantalla de la bienvenida pedida) y abre Grupos con el formulario; si abandona, la retira. El
arranque tras relanzar la sigue consumiendo, y caduca a las 24 h. Tests: `YalaTests/HallazgosBarrido231/PrimerGrupoSinRelanzarTests`.

**Guion del iPhone 14 (Yala Dev contra staging, sin bloquear el merge).**

1. Borra Yala Dev e instálalo de nuevo.
2. Toca «Dividir gastos con amigos», entra con Google con una cuenta que ya tenga Yala completo y elige «Crear mi primer grupo».
3. Sigue hasta «¡Tu cuenta está lista!» y toca «Empezar».
4. Resultado esperado: Yala abre Compartido con el formulario «Nuevo grupo» ya abierto, sin reabrir la app.
5. Cierra el formulario, cierra Yala y vuelve a abrirla: no debe abrirse el formulario otra vez.
6. Para H1: activa «Solo gastos», abre Yala IA y pregúntale «¿Cuánto dinero tengo?». Debe empezar por lo gastado este mes.
