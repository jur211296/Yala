Yala
# Arreglar los dos hallazgos bajos del barrido de 2.3.1: Yala IA con «Solo gastos» y «Crear mi primer grupo» sin formulario
---
toca: Yala/Resources/, Yala/App/ContentView.swift, Yala/App/Views/Chat/, Yala/Services/, YalaTests/, tickets/backlog/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md, tickets/done/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md, docs/qa/barrido-2-3-1-antes-primer-testflight/, encargos/lanzados/2026-12-04-hallazgos-del-barrido-2-3-1.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/subida-testflight-2-3-1
card: tablero-yala-ia-con-solo-gastos-la-presentacion-b8ca
---

Pedido de Jürgen (4-dic, 11:01 Lima): después de la subida a TestFlight, un encargo con los dos hallazgos del barrido de QA de 2.3.1 (PR #1321, https://github.com/jur211296/Yala/pull/1321). Un solo PR y un solo cierre. Es la tercera sesión de la cadena: arranca cuando la subida de 2.3.1 cerró.

## Contexto
Los dos hallazgos son de gravedad baja y no frenaron la primera build. Se midieron en el iPhone 14 con Yala Dev de `origin/2.3.1` (`a6e84f422`) contra staging. El detalle, con rutas y líneas, está en `tickets/backlog/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md` y las capturas en `docs/qa/barrido-2-3-1-antes-primer-testflight/capturas/` (05 y 06 para H1). Confirma cada uno contra el código actual de `origin/2.3.1` antes de tocar nada (otra sesión pudo resolverlo); lo que ya no pase, anótalo como «ya resuelto» con la evidencia.

- **H1 · Yala IA con «Solo gastos»** (card `tablero-yala-ia-con-solo-gastos-la-presentacion-b8ca`). Con el modo encendido, la presentación de Yala IA ofrece «Mira tanto los gastos como los ingresos por igual» con la vista previa «Tus ingresos cubren los gastos del mes. Buen ritmo.» (`yalaAI.onboarding.step4.focusBalancedDescription` y `focusBalancedQuote`), y a «¿Cuánto dinero tengo?» Yala IA explica el modo pero no da lo gastado.
- **H2 · «Crear mi primer grupo»** (card `tablero-crear-mi-primer-grupo-con-una-cuenta-com-raqp`). Con una cuenta que ya tenía Yala completo, el camino sin relanzar deja a la persona en Compartido sin el formulario de grupo nuevo: el lote L07 guarda la marca en `adoptCompleteAccountFromGroups` y solo la consume el arranque tras un relanzamiento; si el adopt termina en el mismo proceso, `welcomeCoverDidDismiss` la retira.

## Qué se pide
1. **H1:** con «Solo gastos», quita o reescribe el enfoque equilibrado de la presentación y su vista previa para que no mencionen ingresos (en todos los idiomas que tengan esas claves), y dale a Yala IA lo gastado del período para que responda «¿Cuánto dinero tengo?» con eso. Si crees que lo segundo no conviene, deja escrito por qué en el PR y en el cierre; es lo único que puedes decidir sin preguntar. Tests que fallan si vuelve el texto de ingresos con el modo encendido y que fijan la respuesta con lo gastado.
2. **H2:** que quien venía a crear su primer grupo vea el formulario con relanzamiento y sin él (consumir la marca al cerrar la bienvenida en vez de retirarla). La marca sigue caducando y no reabre el formulario días después. Un test del arranque cubre el camino sin relanzar.
3. Un solo PR contra `2.3.1` en auto-merge, con los dos arreglos y los dos tickets/cards al día. Un solo rebase sobre `origin/2.3.1` justo antes de empujar; el PR de la subida a TestFlight ya entró o está en CI: si sigue en CI, espera a que entre y rebasa una sola vez, con el simulador apagado; si su CI falla, no esperes: rebasa con lo que haya.
4. Lo que toque dinero, nube, fechas o formularios pasa por el revisor con checklist. El cambio de textos y de arranque es visible: `capturas/antes.png` y `capturas/despues.png` por hallazgo, listadas en el cierre.
5. No cierres con el PR abierto: espera a verlo mergeado en `2.3.1`; si hay conflicto o el CI falla, arréglalo tú (rebase o fix) y vuelve a esperar. Si pasados ~90 min sigue en CI de macOS sin fallo, cierra y di la hora estimada.
6. Pruebas de interfaz: solo las de estos dos flujos.

## Qué NO hay que tocar
- Solo lo de `toca:`. No toques la versión ni el número de build (la subida ya los fijó) ni nada de producción (iCloud, Supabase, Worker, web). Sin otros hallazgos ni refactors.
- No subas a TestFlight: si Jürgen quiere una build con estos arreglos, lo pide aparte.
- Sin firma de IA.

## Cómo se sabe que está bien
- Con «Solo gastos», la presentación de Yala IA no ofrece ni enseña nada sobre ingresos y «¿Cuánto dinero tengo?» responde con lo gastado (o queda explicado por qué no), fijado con tests.
- Quien venía a crear su primer grupo ve el formulario con y sin relanzamiento, fijado con tests, y la marca sigue caducando.
- El PR está mergeado en `2.3.1` con CI verde, las dos cards están en done (o con la causa) y el ticket del barrido pasó a `done/`.

## Cómo trabajar (común)
- Sin firma de IA en commits ni en el PR. No toques los `.ckdb` sin commitear del árbol principal de ~/Yala (trabaja siempre en tu worktree; si el trabajo choca con ellos, para y avisa con `BLOQUEANTE:`). Todo texto en español neutro latinoamericano.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; si el iPhone 14 está ocupado (candado de flota), sigue con otra cosa o con un simulador y nunca reintentes en bucle. Apaga y borra los simuladores que usaste.
- Pipeline serial en la Mini: limpia sims muertos y DerivedData de sesiones ya cerradas, build con `xcodebuild -jobs 2` sin simulador booteado, después arranca 1 simulador, corre las pruebas y apágalo. Nada de build con el simulador ya booteado ni de pruebas mientras compila. Un solo DerivedData de esta sesión, sin caché de compilación, borrado al cerrar, y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Pruebas de interfaz: solo las que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable y sigue. Tope total de 30 min en pruebas de interfaz. Ninguna espera de más de 3 min sin escribir avance (qué corre y cuánto lleva). Antes de compilar mira la carga: si otra sesión compila con xcodebuild y la carga pasa los núcleos, espera en tramos cortos, no en paralelo.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Si creaste una clave o secreto en el Llavero, al cerrar va a 1Password (vault Yala); no lo dejes solo en el Llavero.
- Al cerrar deja la Mini limpia: apaga los simuladores que usaste, borra su data, quita el worktree y las cachés de XcodeBuildMCP si el PR ya entró.

## Cierre
Cierra sola con `/cerrar-total` cuando el trabajo esté completo y mergeado (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. Enlázalo en «Qué salió».

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **¿Siguen pasando los dos hallazgos en `origin/2.3.1` (6ac14e13e)?** Sí, los dos. H1: los textos con ingresos siguen en `Localizable.strings` y `YalaAIPersonalizeForm` no mira el modo. H2: `welcomeCoverDidDismiss` sigue llamando a `GroupsOrganizerRelaunchIntent.clear()`.
2. **H1, ¿quitar «Equilibrado» o reescribirlo con el modo?** Reescribirlo: es el estilo por defecto y quitarlo dejaría una preferencia guardada sin opción. Con «Solo gastos», descripción y vista previa salen de una tabla propia (`YalaIASoloGastos.strings`, 16 idiomas) sin ingresos; sin el modo, los textos de siempre.
3. **H1, ¿dar a Yala IA lo gastado?** El contexto con el modo ya trae lo gastado del período (`periods.current_month.expense`, la redacción solo quita ingresos y saldos). Lo que faltaba es que la regla del modo lo pida: ante «¿Cuánto dinero tengo?» responde primero con lo gastado este mes, nombrando el campo, y después aclara el modo. Sin campo nuevo en el contexto (sería duplicar la cifra y pagarla en cada pregunta).
4. **H1, textos fuera de `Localizable.strings`:** tabla propia y lector en `Yala/App/Views/Chat/` (molde `SoloGastosPulidoText`), para no salir del `toca:` (`Yala/Utils/` no está) ni chocar con otros lotes.
5. **H2, ¿cuándo se consume la marca al cerrar la bienvenida?** Solo si la persona entra en la app (onboarding completo en disco y ninguna otra pantalla del Welcome pedida). Si abandona, se retira como antes. `consume` conserva la caducidad de 24 h.
6. **H2, ¿dónde vive la decisión?** Un `enum` pequeño al final de `ContentView.swift` (único fichero de app de H2 en el `toca:`), con test de lógica y de cableado.
7. **Capturas «antes»:** las del barrido (05 y 06 de H1, del mismo `origin/2.3.1`) valen como antes; H2 no tiene captura del antes en el barrido y el adopt real contra una cuenta completa no se monta en el simulador: queda fijado por test y el guion de iPhone va al ticket.
