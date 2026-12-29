Yala
# Cerrar la Live Activity al unir o guardar como compartido un pendiente de la Bandeja
---
card: YAL-833
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Correo.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Puente.swift, Yala/App/Views/Inbox/InboxView.swift, Yala/Services/DraftService.swift, Yala/App/Services/InboxArrivalJoin.swift, gateway/src/mail/liveactivityCorreo/rutas.ts, gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/test/liveactivityUnirCompartido/, YalaTests/LiveActivityUnirCompartido/, tickets/done/2026-12-29-live-activity-no-cierra-al-unir.md
---

## Contexto

Escrito el 2026-12-29 a las 11:10 (hora de Lima). Trabaja sobre `origin/2.4`.

Jürgen lo reportó el 29-dic-2026 a las 11:04 (hora de Lima), en su iPhone personal con TestFlight 2.4:

1. Un gasto en Veterinaria Miraflores, S/ 168.00, con BCP, llegó por Apple Pay y también por el correo del banco.
2. En la Bandeja los unió con «Es el mismo».
3. Después lo guardó como gasto compartido, en el grupo «Jurpi ❤️». En Registros quedó el gasto de -168 («Salud veterinaria · BCP…») y una línea «Préstamo a grupos · Jurpi ❤️» por +84.
4. Aun así, en la pantalla bloqueada siguió la Live Activity «Registramos tu gasto · Veterinaria Miraflores · S/ 168.00 · Falta la cuenta · Falta la categoría · Se va en 3:09 · Aprobar en Yala». Jürgen: «No desapareció solo».

**Esperado:** al unir o al guardar el pendiente, se cierran todas sus tarjetas (Apple Pay y correo) y se cancela el respaldo.

Antecedente: «Bandeja: unir gastos limpia todas las tarjetas, avisos y servidor» (PR #1678, 23-dic) ya arregló un caso parecido: al unir y aprobar quedaba la tarjeta o el aviso del otro. Sus pruebas cubren unir y aprobar, descartar, borrar, lote y transferir, pero no unir y guardar como gasto compartido.

Lo leído en `origin/2.4` antes de escribir esto (pistas, no conclusiones):

- `InboxView.joinSameExpense` (`Yala/App/Views/Inbox/InboxView.swift`, ~1170) lee `liveCardKeys` antes de unir y llama a `LiveActivities24CierreBandeja.cerrar(deBorradores: liveCardKeys, aprobado: false)`.
- `DraftService.approveDraft` cierra las tarjetas con `closeLiveCards` (~1362). Guardar como gasto compartido no pasa por `approveDraft`: el botón «Compartido» de la hoja hace `saveDraft()` y abre el formulario de grupo; al crear el gasto, `InboxView.finalizeConvertedDraft` (~268) o `DraftGroupConversionFlow` (~233) llaman a `DraftService.handleDraftConvertedToGroupExpense`, que usa `closeAlertsOfResolvedDraft(keys:)` con `draftKeys([draft])`, y `draftKeys` incluye las claves de los absorbidos.
- `saveDraft()` retira avisos solo con la clave propia del borrador (`[ClaveBorrador.de(draft.createdAt)]`), sin las de los absorbidos.
- El cierre (`LiveActivities24CierreBandeja`, `LiveActivities24Gestor.swift` ~410) busca la tarjeta de Apple Pay por `VinculosDeAvisos.pendientes()` (lo apunta `ApplePayDraftService` tras guardar) y la del correo por `AvisoBancoPush.Localizador` (id del correo → instante de creación del borrador local). Si ninguna clave coincide, sale sin hacer nada (`guard !tarjetas.applePay.isEmpty || !tarjetas.correo.isEmpty`).
- `LiveActivities24CierreBandejaLogica.creadoEn` saca la fecha de la clave interpretándola como hexadecimal; las claves vecinas que agrega `ClavesDeAbsorbidos` para cubrir el redondeo de milisegundos dan fechas absurdas por ese camino (solo afecta a si se avisa al servidor).
- El servidor abre la tarjeta del correo con push-to-start (`gateway/src/mail/liveactivityCorreo/`) y la marca usada con `POST /mail/liveactivity/usada`. La retirada por canal de la tarjeta del correo está encendida en la configuración desde el 27-dic.

Hipótesis a comprobar, sin dar ninguna por buena:

- (a) Guardar como gasto compartido no cierra las tarjetas, o las cierra con claves que no encuentran la tarjeta.
- (b) Al unir, las claves del correo o de Apple Pay no se resuelven, porque el vínculo o el localizador no coinciden con las claves del par.
- (c) El servidor hizo push-to-start o update de la tarjeta del correo después de unir o de guardar, porque no se enteró de que se usó.
- (d) «Es el mismo» no llegó a cerrar (por ejemplo, la unión falló o el par no era el que se cree) y el guardado posterior tampoco.

## Qué se pide

1. **Reproducir primero con un test de la lógica.** Arma el caso de Jürgen: un pendiente de Apple Pay y uno del correo del mismo gasto, «Es el mismo», y guardar como gasto compartido. Comprueba qué claves llegan al cierre y qué tarjetas resuelve `LiveActivities24CierreBandejaLogica`. Los tests nuevos van en `YalaTests/LiveActivityUnirCompartido/`.
2. **Encontrar la causa raíz** y corregirla. Cubre todos los caminos: unir, guardar normal, guardar como compartido, descartar y borrar, también cuando el pendiente venía unido. En cada uno se cierran todas las tarjetas del gasto (Apple Pay y correo, incluidas las de los absorbidos) y se cancela su respaldo.
3. **Si la causa es el servidor (gateway), arréglalo también.** El deploy lo hace Dan cuando el PR ya esté en 2.4: dilo en «Despliegue» del PR. Tests del gateway en `gateway/test/liveactivityUnirCompartido/`.
4. **Pruebas en dispositivo.** Tienes permiso para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (nunca el iPhone personal de Jürgen). Tope: 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, sigue con un simulador. Si no se puede probar en físico, anótalo con evidencia. Compila una vez y corre las pruebas filtradas sin recompilar; la suite completa, una sola vez antes del PR.
5. **Otro cambio de Live Activities.** Hay un cambio aparte, «aviso clásico al momento si las Live Activities están apagadas», que toca archivos de Live Activities y del gateway. Esta sesión parte de la rama base y es independiente de ese cambio. Si al abrir tu PR choca con sus archivos, actualiza tu rama sobre la base una sola vez antes de abrirlo.
6. **Entrega.** Commits y PR sin firma de IA (el hook la rechaza). Deja la nota en `tickets/done/2026-12-29-live-activity-no-cierra-al-unir.md`. Si el cambio se ve, deja capturas de antes y después en `capturas/`.
7. **Preguntar, no saltar.** Si algo del encargo no se puede hacer o hay que decidir algo de producto, pregunta; no lo saltes ni lo asumas.
8. **Cierre.** El resumen de cierre trae las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», y la sesión termina con `/cerrar-total`. Al cerrar, apaga los simuladores que usó y borra el DerivedData de su worktree.

## Qué NO hay que tocar

El diseño de las tarjetas, los textos de las Live Activities, la lógica de cruce de duplicados y de «Son distintos», y los flags de producción. No despliegues el gateway. Ningún otro PR condiciona este trabajo: arranca en la rama base.

## Cómo se sabe que está bien

Con un gasto que llegó por Apple Pay y por el correo, al unirlos con «Es el mismo» y guardarlo como gasto compartido no queda ninguna Live Activity de ese gasto en la pantalla bloqueada ni respaldo programado, y el servidor queda avisado de que se usó. Lo mismo al unir y guardar normal, descartar o borrar. Hay un test que reproducía el fallo y ahora pasa, y el PR a 2.4 queda abierto.

## Paso 0 — decisiones

> Resueltas por la sesión en modo semi; lo que salía del `toca:` se consultó con el bot. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: una causa, pocos archivos.
Por qué: todos los caminos de la Bandeja pasan por la misma resolución de claves. Alternativa descartada: partir app y servidor, porque el servidor no interviene.

**D2 · ¿Cuál es la causa?** → La nube reescribe la fecha de creación del pendiente recortada a milisegundos.
Por qué: la tarjeta se apunta con los bits exactos de esa fecha (`ClaveBorrador`). El eco del propio cambio se aplica columna a columna y `created_at` viaja en milisegundos; con otra fecha, ninguna clave coincide y el cierre sale sin hacer nada. Alternativa descartada: que guardar como compartido no llame al cierre; sí lo llama, por los dos caminos.

**D3 · ¿Dónde se arregla dentro del `toca:`?** → En `LiveActivities24CierreBandejaLogica.tarjetas`, que usan todos los caminos: si una clave no tiene pareja exacta y su fecha está en milisegundos justos, vale la apuntada en ese mismo milisegundo.
Por qué: cubre los pendientes ya recortados y los que se unieron en otro teléfono. Alternativa descartada: tolerar siempre un milisegundo; dos pagos creados a la vez cerrarían la tarjeta del otro.

**D4 · ¿Gateway?** → Sin cambios.
Por qué: el servidor recibe el aviso de «usada» desde ese mismo cierre, que hoy no llega a ejecutarse.

**D5 · ¿Se arregla también la raíz, en `EntityApplyMap.swift`, que está fuera del `toca:`?** → Sí, opción A, confirmada en el chat.
Por qué: la misma clave decide qué avisos se retiran y qué gasto abre la tarjeta al tocarla. Al bajar un pendiente de la Bandeja se conserva la fecha local si es la misma al milisegundo. El `toca:` crece solo con ese archivo. Alternativa descartada: dejar la raíz en una card, que arreglaba solo el cierre de tarjetas.
