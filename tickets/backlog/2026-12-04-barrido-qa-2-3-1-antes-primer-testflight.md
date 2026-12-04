---
id: 2026-12-04-barrido-qa-2-3-1-antes-primer-testflight
status: backlog
priority: low
area: "yala-ia, solo-gastos, onboarding, groups"
created: 2026-12-04
updated: 2026-12-04
source: "barrido de QA de 2.3.1 en el iPhone 14 antes del primer TestFlight (4-dic-2026) · informe docs/qa/barrido-2-3-1-antes-primer-testflight/lista.md"
---

# Hallazgos del barrido de QA de 2.3.1 antes del primer TestFlight

Dos hallazgos de gravedad baja. Ninguno bloquea el primer TestFlight. Cada uno tiene su card y se cierra por separado.
Medidos en el iPhone 14 con Yala Dev de `origin/2.3.1` (`a6e84f422`) contra staging.

## H1 · Yala IA con «Solo gastos» habla de ingresos y no da lo gastado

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

- [ ] Con «Solo gastos», la presentación de Yala IA no ofrece ni enseña nada sobre ingresos.
- [ ] Con el modo, «¿Cuánto dinero tengo?» responde con lo gastado del período, o queda decidido por qué no.
- [ ] Tests que fallan si vuelve el texto de ingresos con el modo encendido.

## H2 · «Crear mi primer grupo» llega a Grupos sin el formulario si la app no se relanza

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

- [ ] Quien venía a crear su primer grupo ve el formulario con relanzamiento y sin él.
- [ ] La marca sigue caducando y no reabre el formulario días después.
- [ ] Un test cubre el camino sin relanzar.
