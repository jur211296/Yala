Yala
# Boleta: la IA entiende nombres y productos del dictado, y descuento a toda la cuenta
---
card: YAL-908
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/Logic/ReceiptSplitLogic.swift, Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift, Yala/App/Services/ReceiptSplitService.swift, Yala/App/Views/DividirBoleta/DividirBoletaReviewStep.swift, Yala/App/Views/DividirBoleta/DividirBoletaExtraSheet.swift, Yala/App/Views/DividirBoleta/DividirBoletaModel.swift, Yala/App/Views/Groups/GroupReceiptSplitView.swift, Yala/Utils/L10n+ReceiptSplit.swift, Yala/Resources/es-419.lproj/DividirBoleta.strings, gateway/src/ai/schemas.ts, gateway/test/ai.receipt-split.test.ts, Web/src/i18n/translations.ts, YalaTests/BoletaIADictadoYDescuento/, tickets/done/boleta-ia-dictado-y-descuento.md
---

## Contexto

Escrito el 2026-12-30 a las 07:45 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4 y el PR va a la rama `2.4`. Card YAL-908.

Jürgen decidió el 30-dic-2026 a las 07:29 (hora de Lima), textualmente:

> Lo de llano no es un grupo, es simplemente una boleta libre, la IA debe poder identificarlo fonéticamente. Nada de recordar. Metamos IA con nombres, productos, todo lo que llegue del dictado completo. Y el descuento. Encola.

El caso: Jürgen dictó una boleta libre con 9 personas: Yo, Davico, Diego, Raqs, Gianno, Vale, Sofo, Mati y Sebas. La revisión dijo «No encontré a Raquel y Llano en el grupo. Sus líneas quedaron entre todos». «Llano» es como se oyó «Gianno» (se pronuncia parecido a «Yano»), y «Raquel» es Raqs. Antes había pedido expresamente que se use IA para interpretar las boletas.

Causa, medida en `origin/2.4`:
- En `Yala/App/Logic/ReceiptSplitLogic.swift`, `ReceiptPeopleMatcher` (desde la línea 464 aprox.) y `ReceiptNameTolerance`: el prompt de `Yala/App/Services/ReceiptSplitService.swift` le pide a la IA «copying the names EXACTLY as written or said», y Swift empareja con reglas fijas: nombre igual, primera palabra igual, apodos de una lista fija, diminutivo y una letra de diferencia. «Raquel» no está como apodo de Raqs, y «Llano» no se parece a «Gianno» por escrito.
- El comentario de `ReceiptPeopleMatcher` dice que así «los nombres del grupo no salen del teléfono», y `gateway/src/ai/schemas.ts` (comentario de `RECEIPT_SPLIT_SCHEMA`) dice «los nombres del grupo no viajan». Esa regla la puso una sesión anterior, no Jürgen, y él decidió cambiarla.
- Los descuentos solo existen si vienen en la boleta o en la frase (kind `.discount`, que resta). El botón de abajo de la revisión dice «Añadir propina o servicio» y abre `DividirBoletaExtraSheet`, que solo ofrece propina o servicio.
- Mira también `Yala/App/Logic/DividirBoleta/`, `Yala/App/Views/DividirBoleta/` y el esquema de IA en `gateway/src/ai/schemas.ts` (`receipt.photo` y `receipt.voice`).

La web usa el mismo esquema del gateway con su propio prompt (`webapp/src/worker/ia.ts`, `promptDeBoleta`) y empareja en el navegador (`webapp/src/worker/nombresDeBoleta.ts`). Este encargo es del iPhone; la web no debe romperse.

Frank revisó antes de encolar: no hay nada igual hecho ni en cola. El rediseño de Dividir una boleta del 21-dic (hoja de la línea, imagen compartida, boleta al céntimo) no cambió el emparejamiento de nombres. Un encargo en cola, «Llevar al iPhone importar eligiendo columnas, y revisar la captura de la web», declara `Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift`: si tocas ese archivo, haz el cambio mínimo y anótalo en el PR.

## Qué se pide

1. **Que la IA interprete el dictado completo, con los nombres de las personas.**
   - Al prompt y al esquema de la boleta se les pasan los nombres de las personas de la boleta, sea boleta libre o de grupo («Desde un recibo» en Grupos).
   - La IA devuelve, para cada línea, a quién corresponde, eligiendo solo entre esas personas (más «yo» y «todos», como hoy). Debe reconocer por cómo suena (Llano → Gianno), por apodo o forma corta (Raquel → Raqs) y por contexto, y también interpretar los productos y cualquier otra cosa que llegue en el dictado completo.
   - Swift solo valida que lo devuelto exista en la lista de personas. Lo que no exista se trata como hoy un nombre no encontrado. Las reglas actuales (`ReceiptPeopleMatcher`, `ReceiptNameTolerance`) quedan como respaldo para cuando no hay IA, no hay red o la respuesta viene del gateway anterior.
   - Si la IA no está segura, la línea queda para elegir a mano, como hoy.
   - NO se recuerdan elecciones entre boletas. No guardes asociaciones de nombres.
   - Todo va en la misma llamada a la IA que ya se hace: ningún pedido extra.
   - Actualiza los comentarios de privacidad del código (`ReceiptSplitLogic.swift`, `schemas.ts` y cualquier otro que diga que los nombres no salen del teléfono). Revisa si la política de privacidad (`Web/src/i18n/translations.ts`, sección de IA, punto «Dividir una boleta», que hoy dice que se envían la foto y la frase) o los textos de consentimiento de IA mencionan qué datos se envían. Si los mencionan, ajústalos: ahora también viajan los nombres de las personas de la boleta. Si cambias la política, no la publiques: sale con la 2.4.
   - Compatibilidad: el gateway desplegado y la app publicada conviven un tiempo. Un campo nuevo debe ser opcional para que la web y las versiones anteriores sigan funcionando, y la app debe aceptar la respuesta del gateway anterior usando el respaldo.
   - Pruebas en `YalaTests/BoletaIADictadoYDescuento/`: Llano → Gianno y Raquel → Raqs con la lista de 9 personas del caso, una persona que no está (queda sin asignar, para elegir), una respuesta con un nombre que no está en la lista (se rechaza), y el respaldo sin IA.

2. **Descuento a toda la cuenta.**
   - Junto a «Añadir propina o servicio», agrega un descuento a toda la cuenta, en porcentaje o en monto, que se reparte en proporción a lo que consumió cada uno. Sigue cómo funcionan hoy los extras y el kind `.discount` (resta, se muestra con «−»).
   - Respeta las reglas existentes: nadie queda en negativo (un descuento mayor que lo consumido se trata como hoy se trata un descuento mayor que lo suyo) y los céntimos cuadran con el total.
   - La UI sigue el patrón de la hoja de propina (`DividirBoletaExtraSheet`). Mobbin es referencia obligatoria para cualquier decisión visual. Si queda un detalle visual sin decidir, elige lo más coherente con la hoja de propina y anótalo en el PR.
   - Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas en el archivo de textos de su área.
   - Pruebas en `YalaTests/BoletaIADictadoYDescuento/`: descuento en porcentaje, descuento en monto, reparto proporcional con céntimos que cuadran, y descuento mayor que el consumo.

3. **Pruebas y simuladores.** Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos. Corre también las pruebas existentes de Dividir una boleta y `ReceiptSplitLogicTests`, y las del gateway si lo tocas. Prueba en el simulador el caso dictado de Jürgen si puedes simular la respuesta de la IA, y deja capturas de antes y después en `capturas/`.

4. **Entrega.** Arranca ya sobre `origin/2.4`. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Abre un solo PR hacia `2.4` con `Part of YAL-908` en el cuerpo y déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si tocaste `gateway/`, dilo en la sección «Despliegue» del PR y en el cierre: el despliegue del gateway se hace después del merge, y lo hace Frank con Dan. No despliegues nada tú.

5. **Preguntar, no saltar.** Si algo no se puede hacer como se pide, o hace falta una decisión de producto que no esté aquí, pregunta con `preguntar-bot`, dando 2 o 3 opciones y tu recomendación; no lo saltes ni lo asumas. Lo ya decidido por Jürgen se aplica sin volver a preguntar.

## Qué NO hay que tocar

- La web (`webapp/`), salvo que un cambio del esquema compartido la rompa; en ese caso, haz solo lo mínimo para que siga igual y anótalo.
- No agregues memoria de nombres entre boletas.
- No cambies cómo se reparte «Entre todos» ni el resto del cálculo de la boleta, salvo lo necesario para el descuento.
- No despliegues el gateway, la web ni publiques la política de privacidad. No uses datos reales de usuarios.

## Cómo se sabe que está bien

- Con la lista Yo, Davico, Diego, Raqs, Gianno, Vale, Sofo, Mati y Sebas, un dictado donde se oye «Raquel» asigna esa línea a Raqs y uno donde se oye «Llano» la asigna a Gianno; una persona que no está queda para elegir.
- La IA recibe los nombres en la misma llamada y solo puede devolver personas de la lista; Swift descarta cualquier otra.
- Sin IA o sin red, el emparejamiento funciona como hoy.
- No se guarda ninguna elección entre boletas.
- Se puede agregar un descuento a toda la cuenta en porcentaje o en monto, se reparte en proporción a lo consumido, nadie queda en negativo y los céntimos cuadran.
- Los comentarios de privacidad y, si correspondía, la política y los textos de consentimiento dicen que viajan los nombres de las personas.
- Las pruebas nuevas y las existentes de la boleta pasan, y el PR hacia `2.4` quedó abierto.

## Cierre

Deja la nota de cierre en `tickets/done/boleta-ia-dictado-y-descuento.md` y cierra la card YAL-908 con `tablero cerrar --evidencia <carpeta>`, con el PR y las capturas. Di expresamente si se tocó `gateway/` (despliegue después del merge, por Frank con Dan) y si cambió la política de privacidad o algún texto de consentimiento. El resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en una sesión?** → Sí: un PR con las dos partes. Por qué: comparten la revisión de la boleta y su motor. Alternativa descartada: dos PR, que chocarían en los mismos archivos.

**D2 · ¿Cómo dice la IA a quién corresponde cada línea?** → Un campo nuevo por línea, `assigned`, con nombres copiados de la lista, `@me`, `@all` o `?Nombre` si no está segura o no está; `people` sigue trayendo lo dicho. Por qué: con el gateway anterior el campo no llega y la app usa el respaldo con `people`. Alternativa descartada: cambiar el sentido de `people`, que dejaría a la app publicada y a la web sin saber qué recibe.

**D3 · ¿Qué hace Swift con `assigned`?** → Solo acepta un nombre igual a uno de la lista (sin mirar tildes ni mayúsculas) y que no esté repetido. Lo demás va a «No encontré a…» y la línea queda para elegir. No aplica las reglas de parecido sobre lo que la IA ya decidió. Por qué: es lo que pide el encargo. Alternativa descartada: pasar la duda por el respaldo, que asignaría justo lo que la IA no quiso asignar.

**D4 · ¿Cuándo viajan los nombres?** → Solo si hay frase o dictado que interpretar. Una foto sin frase no los manda. Por qué: sin frase no sirven para nada. Alternativa descartada: mandarlos siempre.

**D5 · ¿Y el permiso de quien aceptó el texto anterior?** → Respondido por Frank (opción A): con los datos en iCloud, se le pide una vez más al leer una boleta; si dice que no, se lee como hoy, sin nombres. Con los datos en su cuenta de Yala, viajan. `AIConsentRevision.processing` no sube. Alternativa descartada: subirla, que apagaría la voz, la foto y la Bandeja con IA.

**D6 · ¿Se toca `Web/src/i18n/translations.ts`?** → Respondido por Frank (opción A): solo el punto «Dividir una boleta», en todos los idiomas, sin publicar. El aviso de la rama de noviembre era viejo (PR 872, mergeado el 9-nov).

**D7 · ¿Cómo se añade el descuento?** → Botón «Añadir descuento» debajo de «Añadir propina o servicio» y la misma hoja, sin el selector Propina/Servicio, con 10 % y «Según lo que consumió cada uno» de fábrica. Por qué: es el patrón pedido. Alternativa descartada: un tercer segmento en el selector, que escondería el descuento tras un botón que dice «propina».

**D8 · ¿Descuento dictado?** → «Con 20 % de descuento» en la frase entra como línea de descuento, igual que hoy la propina dictada. Por qué: «todo lo que llegue del dictado completo». El aviso del total impreso lo descarta como ya descarta la propina pedida.

**D9 · ¿También en Grupos «Desde un recibo»?** → Los nombres, sí. El botón de descuento, no: ahí no existe la hoja de propina, solo un menú con atajos fijos. Queda anotado en el PR. Alternativa descartada: llevar la hoja a Grupos, que cambia un flujo que el encargo no describe.
