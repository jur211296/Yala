Yala
# Legal en nl, pl, ja y zh con el cambio de política de 2.3.1, y manifiesto de privacidad al día
---
toca: Yala/App/Logic/AvisoBancoIA/ApplePayIASugerencia.swift, YalaTests/LegalPrivacidad/, Yala/Utils/AppConstants.swift, Yala/Resources/PrivacyInfo.xcprivacy, YalaWidgets/PrivacyInfo.xcprivacy, YalaTests/LegalPrivacidad/, Web/src/i18n/, Web/src/components/PrivacyPage.astro, Web/src/components/TermsPage.astro, Web/src/pages/nl/, Web/src/pages/pl/, Web/src/pages/ja/, Web/src/pages/zh-Hans/
depende: Yala/bandeja-capa-de-ia-liviana
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Lote L17 del roadmap de Jürgen (2-dic), puesto 11 de 2.3.1, más la card del manifiesto de privacidad que Jürgen pidió el 2-dic (t2178u) en 2.3.1.
Versión de trabajo: **2.3.1** (decisión de Jürgen, 2-dic: 2.3.1 sale primero y se integra en la rama `2.3.1`, creada desde el tag `v2.3`; al publicar se mergea a `2.4`). Parte de `origin/2.3.1` y abre el PR con destino `2.3.1`. NADA entra en `2.3` ni en `1.0` (Apple aún revisa 2.3). Antes de mergear, el PR debe pasar tests y coverage-index; si el ruleset de `2.3.1` todavía no existe, verifica tú esos dos checks a mano antes de mergear y no actives auto-merge sin ellos. Orden y criterio: `docs/roadmap/2.4/README.md` en `origin/2.4`.
Este lote va después de la capa de IA liviana de la Bandeja (L10) porque esa deja la política del histórico de comercios anónimo (card «Política de privacidad: histórico de comercios anónimo que mejora las sugerencias de la IA»); parte de `origin/2.3.1` ya con L10 mergeado y lleva ese texto a los cuatro idiomas.
Cards del lote: «Al publicar 2.3: llevar a neerlandés, polaco, japonés y chino los cambios de la política 2.3, y traer a 2.3 sus páginas legales»; «Enlaces legales de nl, pl, ja y zh-Hans a sus páginas propias en vez de /en/»; «La invitación de yala-app.pe sale en español a quien tiene el navegador en chino»; «Manifiesto de privacidad de la app: declarar correos, fallos y rendimiento que ya declara la etiqueta de App Store».
Decidido por Jürgen el 2-dic (t2178u): NO habrá revisión nativa de japonés ni chino; la card de revisión nativa ya está cerrada. No pidas ni propongas lector nativo ni dejes cards a su nombre por eso.

## Qué se pide
1. Páginas legales de nl, pl, ja y zh-Hans: salen de `origin/1.0` (se publicaron el 1-dic) y no están en 2.3.1. Tráelas a la rama de trabajo (sin tocar 1.0 ni 2.3) y traduce a los cuatro idiomas las claves legales que 2.3 cambia o añade (por ejemplo `privacyCommonMerchantsText`, que hoy no tienen y dejaría la sección vacía) y el texto nuevo del histórico de comercios de L10. Usa los rótulos reales de la app.
2. Enlaces legales de la app: apunta nl, pl, ja y zh-Hans a sus páginas propias en `webLocalePath` (zh va a zh-Hans), actualiza el comentario que dice que daban 404 y `EnlacesLegalesPorIdiomaTests`.
3. `detectLanguage` en `Web/src/i18n/translations.ts`: mapea zh, zh-CN, zh-SG y zh-Hans* a zh-Hans (hoy /invite cae al español para quien tiene el navegador en chino). Con test. Va en 2.3.1; no abras PR contra 1.0.
4. Manifiesto de privacidad (`Yala/Resources/PrivacyInfo.xcprivacy` y el del widget): hoy declaran nombre, correo, ID de usuario, contenido, fotos, audio, ID de dispositivo, compras, interacción y otros diagnósticos, pero no el contenido de correos (reenvío del correo del banco), ni los datos de fallos ni los de rendimiento que la etiqueta de App Store sí declara. Compara contra lo que declara la etiqueta (docs de release y `docs/propuestas/2026-11-22-historico-comercios/`) y contra lo que el código realmente recoge; alinea manifiesto de la app y del widget con propósito y si va vinculado, y añade un test que fije la lista. No toques App Store Connect (eso lo lleva Dan): si la etiqueta de ASC necesita cambiar, déjalo anotado en el cierre en una línea.

## Hallazgo nuevo: Apple Pay con Pro manda datos a OpenAI sin mirar el permiso de IA (3-dic)
Confirmado leyendo el tag `v2.3` y `origin/2.3.1`: `ApplePayIASugerencia.lanzar` solo exige Pro (`FeatureGateService.shared.isProUser`) y `sugerir` llama a `TranscriptionParserService.parseMultiple` (proxy, tarea `text.parse`) sin comprobar `AppPreferences.Keys.aiDataConsentAccepted`. En cambio Siri/atajo de gasto rápido (`QuickExpenseIntent`) sí lo respeta («sin el consentimiento de IA el texto no sale del teléfono»). Lo que sale: la frase `Apple Pay: <importe> en <comercio>, pagado con <tarjeta>` (`AvisoBancoIALogica.applePayFrase`; la tarjeta es el texto que el atajo entrega en `payload.card`, tal cual, y el código también lo usa como últimos 4 dígitos), más los nombres de subcategorías de gasto y de las cuentas candidatas (nombre, clase y divisa). Solo corre si falta cuenta o categoría tras la lectura local.
Qué hacer, en este mismo PR:
1. Corregir el flujo: sin `aiDataConsentAccepted` (y con la misma versión de consentimiento que exige el resto, `AIConsentRevision.processing`) no se llama a la IA en `ApplePayIASugerencia`; el borrador queda como lo dejó la lectura local. Test que lo pruebe con el permiso apagado y con el encendido.
2. Revisa si hay otros llamadores de IA en segundo plano sin esa comprobación (aviso del banco, correo del banco de la capa de IA liviana si ya está en la rama) y repórtalos en el cierre.
3. Política y términos (incluidos los 16 idiomas): describir este envío concreto (importe, comercio y el texto de la tarjeta que entrega el atajo, solo con Pro y con el permiso de IA aceptado), y que sin permiso no sale nada.
4. Medir el envío real: con el simulador o el iPhone 14, un pago de prueba por el atajo, capturar la petición saliente (o el registro de uso del proxy) y anotar en el cierre exactamente qué trae «tarjeta» con un atajo real y que con el permiso apagado no hay ninguna llamada.
5. Anota en el cierre si el mismo problema está en la build 2.3 pública, para que Jürgen decida si hace falta una corrección urgente fuera de 2.3.1.

## Cómo trabajar
- Primero lee las cards del lote en el tablero (`tablero.py ver`), con su contexto, y el roadmap en `docs/roadmap/2.4/README.md` (rama `origin/2.4`). Lo que ya esté resuelto en el código, ciérralo con evidencia sin reescribirlo.
- Pruébate sola al máximo, como en /barrido-qa: simulador, tests y capturas antes y después (`capturas/antes.png` y `capturas/despues.png` en el worktree; lista esas rutas en el cierre). Puedes usar un segundo simulador si hace falta (en la Max el tope es 2; en la Mini 1) o el iPhone 14 por Device MCP con su candado. Compila la web y revisa las cuatro páginas por idioma. Solo pasa a «in qa» a nombre de Jürgen lo que sí o sí necesita un iPhone real, con un guion corto; lo demás va a done con evidencia.
- Presupuesto de pruebas de interfaz: solo las que toca el cambio y la suite completa una vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope de 30 min en pruebas de interfaz; ninguna espera de más de 3 min sin escribir avance; antes de compilar mira la carga de la máquina.
- Textos nuevos en español neutro latinoamericano, con todas las localizaciones que ya tenga la app. Los tests nuevos van en `YalaTests/LegalPrivacidad/`.
- Cada cambio con su test que fije el comportamiento. Las cards del lote ya existen: enlázalas y muévelas con `tablero`; cualquier ticket nuevo lleva su card. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.
- Si aparece una decisión vital, déjala como card «Espera decisión» a nombre de Jürgen según el modo de la sesión.

## Cierre
Cierra sola con /cerrar-total cuando el trabajo esté completo. Incluye en el cierre las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0 — decisiones (resueltas en semi; la de la capa de IA de la Bandeja, preguntada al bot)

1. **Base.** El worktree nació en `origin/2.3`; se movió con `reset --keep` a `origin/2.3.1` antes de tocar nada.
2. **Páginas de nl, pl, ja y zh-Hans.** Se trae `origin/1.0` entero con un merge (paso 5 del flujo de hotfix): 1.0 ya
   tiene, desde el 2-dic, la política y los términos de 2.3 reescritos en los 11 idiomas de la web, con «Comercios en
   común». No se traduce de nuevo lo que ya está. Conflictos: textos legales e invitación de 1.0; `Layout.astro` junta
   los dos lados (páginas de funciones de 2.3 + 11 idiomas de 1.0).
3. **«16 idiomas».** La política y los términos viven en la web, en 11 idiomas; las 5 variantes regionales de la app
   (es-419, es-AR, es-ES, en-GB, pt-BR) abren la de su idioma. El texto nuevo va a los 11.
4. **Apple Pay sin permiso de IA.** Se exige `AIConsentRevision.hasCurrentProcessingConsent()` en `lanzar` y otra vez en
   `sugerir`. El texto del permiso en la app no cambia ni sube de versión: «Yala lo apunta por ti» ya cubre mandar lo
   que hay que apuntar; lo concreto de Apple Pay lo cuenta la política.
5. **Capa de IA de la Bandeja (L10, PR abierto).** Tampoco mira el permiso y, encendida, sustituye a Apple Pay con Pro.
   Decisión de privacidad: preguntada al bot (A: exige permiso, recomendada; B: no lo pide; C: el párrafo entra con
   L10). Mientras, se avanza con el resto.
6. **Enlaces legales.** `webLocalePath` lleva nl, pl, ja y zh-Hans a su página (zh → `zh-Hans`).
7. **`detectLanguage`.** zh, zh-CN, zh-SG y zh-Hans* → zh-Hans; zh-TW/zh-HK/zh-Hant siguen sin página propia y caen
   como hoy. El test va en la web (no hay runner de tests en `Web/`: un script de node que el CI no corre se anota).
8. **Manifiesto.** Se alinea con lo que la etiqueta de App Store declara y el código recoge; un test lee los dos plist.
9. **Medición real de Apple Pay.** Con el simulador y el atajo de prueba; si el envío real exige Pro de producción o el
   proxy, se mide con el registro de uso del gateway o se anota qué no se pudo medir.
