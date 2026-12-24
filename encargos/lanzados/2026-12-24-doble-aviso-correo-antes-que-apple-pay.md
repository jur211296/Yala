Yala
# Un solo aviso cuando el correo del banco llega antes que el registro de Apple Pay
---
card: YAL-661
escrito: 2026-12-24
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
toca: gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/src/mail/applepay-pendiente.ts, gateway/test/doble-aviso-correo-antes-applepay, Yala/Services/BankEmail/BankEmailClient.swift, Yala/App/Logic/LiveActivities24/LiveActivities24PushToken.swift, Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift, YalaTests/DobleAvisoCorreoAntesApplePay
---

Escrito: 2026-12-24. El 24-dic-2026 Jürgen pagó S/ 179.31 en Wong con Apple Pay (build 8) y le sonaron dos avisos seguidos: primero «Pago de S/ 179.31 en Wong Baja…» y al minuto «Nuevo movimiento del banco». Lo reportó con una captura («Bug») y aprobó este arreglo: «Si» (t2570u). Es la card [Apple Pay tardío: al retirar su tarjeta, que no suene también su notificación](https://linear.app/yala-pe/issue/YAL-661/apple-pay-tardio-al-retirar-su-tarjeta-que-no-suene-tambien-su), abierta desde el 21-dic.

## Contexto

- Qué pasó: el correo del BCP llegó al servidor un cuarto de segundo antes que el registro de Apple Pay del iPhone. El servidor vio que eran el mismo gasto y retiró la tarjeta repetida de Apple Pay (`retirarApplePayRepetida`, `gateway/src/mail/liveactivityCorreo/tarjeta.ts`, YAL-648), pero no hizo dos cosas:
  1. No marcó el aviso de la tarjeta del correo para que reemplazara en silencio a la notificación de respaldo de Apple Pay. La notificación única (`aviso_unico`, YAL-649) solo se prepara en `prepararAvisosUnicos` para pagos con `confirmado_en`, y `retirarApplePayRepetida` no marca `confirmado_en` a propósito.
  2. No le dijo al iPhone que cancelara su respaldo local (`LiveActivities24Respaldo`), que el teléfono programó a los 5 minutos al abrir la tarjeta de Apple Pay.
- Orden de las llamadas en el iPhone (míralo en `Yala/App/Intents/QuickExpenseIntent.swift` y `LiveActivities24ApplePay.abrirConRespaldo`): el intent manda primero el registro sin token (`ApplePayPendienteServidor.registrar` → `registerApplePayPending`), en paralelo con la tarjeta; después la tarjeta manda su token en una segunda llamada a la misma ruta (`LiveActivities24PushToken.cierrePorServidor` → `registerLiveActivityToken`), y iOS puede repetirla si rota el token; el respaldo local se programa **después** de que vuelve la llamada del token. Hoy `retirarApplePayRepetida` solo corre en la llamada con token.
- La extensión del iPhone (`YalaNotificacionSinDuplicar`) ya sabe reemplazar en silencio la notificación de respaldo cuando el push trae `yala.reemplaza` = `draft-<referencia>`, que es lo que manda `sendBankMailNotice` con `unico`.

## Qué hay que hacer

1. **Servidor, `retirarApplePayRepetida`** (`gateway/src/mail/liveactivityCorreo/tarjeta.ts`): cuando retira la tarjeta de Apple Pay porque la del correo ya cubre el mismo gasto, guardar `aviso_unico: { referencia: pagoId.toLowerCase(), mail_draft_id: <draft_id de la tarjeta del correo emparejada> }` dentro del JSON `aviso` de esa fila `correo_tarjeta`. Así, cuando el cron mande el aviso del correo, sale como notificación única y la extensión reemplaza en silencio (mismo identificador) la de Apple Pay si ya salió, o la cancela si aún no salió. Conserva las reglas de hoy: solo pareja sin duda, uno a uno, sin marcar `confirmado_en`, y la hora de salida de la tarjeta del correo no se adelanta. Cuida que `movimientoDe` y `leerAviso` sigan leyendo bien el aviso con ese campo, y que no se pise un `aviso_unico` ya puesto.
2. **Servidor, `POST /mail/applepay-pendiente`** (`gateway/src/mail/applepay-pendiente.ts`): devolver además `retirada_por_correo: true` cuando ese registro fue absorbido o retirado por la tarjeta del correo del mismo gasto. Cubre los casos reales: la retirada ocurre en la llamada con token (la segunda), puede repetirse en una rotación de token posterior (el pago ya quedó `cerrado_en`), y revisa si conviene detectarlo también en el registro sin token. Sin ese caso, la respuesta queda como hoy (campo ausente o `false`). No cambies el significado de `cierre_por_push`.
3. **App iOS**: cuando el cliente recibe `retirada_por_correo: true` de `POST /mail/applepay-pendiente` (`Yala/Services/BankEmail/BankEmailClient.swift`, `Yala/App/Logic/LiveActivities24/LiveActivities24PushToken.swift`), cancelar `LiveActivities24Respaldo` de ese gasto para que no suene el aviso local de Apple Pay. Como el respaldo se programa después de la respuesta del token, la cancelación tiene que ganar también si llega antes de programarlo (por ejemplo, recordar ese gasto como retirado por el correo y no programar su respaldo, o cancelarlo justo después de programarlo, en `LiveActivities24ApplePay.abrirConRespaldo`). Si hace falta tocar otro archivo de la app para esto, que sea uno solo y dilo en el cierre.
4. **Pruebas**:
   - `gateway/test/doble-aviso-correo-antes-applepay/` (carpeta nueva): orden inverso, correo antes que el registro de Apple Pay; la fila de la tarjeta del correo queda con `aviso_unico` y el aviso que manda el cron lleva `reemplaza` con el identificador del respaldo de Apple Pay; la ruta devuelve `retirada_por_correo: true` en la llamada que retira y en la posterior; con duda o sin pareja no cambia nada; el orden normal (Apple Pay antes que el correo) sigue igual.
   - `YalaTests/DobleAvisoCorreoAntesApplePay/` (carpeta nueva): con la bandera, el respaldo local de ese gasto queda cancelado, tanto si la respuesta llega antes como después de programarlo; sin la bandera, el respaldo sigue como hoy.
5. Compila una vez con `xcodebuild build-for-testing` y corre las pruebas filtradas con `test-without-building`; la suite completa de la app y la de `gateway/` una sola vez antes del PR.

## Qué NO hay que tocar

- La extensión `YalaNotificacionSinDuplicar` ni la de widgets: ya reemplazan por identificador.
- El cierre por canales de difusión de la tarjeta del correo, sus banderas y `wrangler.toml`.
- El orden normal (Apple Pay primero y el correo después) y la notificación única de ese orden.
- Sin migraciones nuevas de D1.
- No despliegues nada (ni staging ni producción) y no subas a TestFlight.

## Cómo se sabe que está bien

- Con el correo del banco antes que el registro de Apple Pay, al vencer los 5 minutos queda una sola notificación del gasto, con los datos del correo, y el respaldo local de Apple Pay no suena.
- `gateway/`: verificación de tipos limpia y todas las pruebas en verde, incluidas las nuevas del orden inverso.
- App: build limpio y pruebas en verde, incluidas las nuevas de la cancelación del respaldo.
- PR contra `2.4` en auto-merge. Nada desplegado.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- El PR #1703 (abrir y cerrar la tarjeta del correo por canal de difusión) estaba abierto al escribir esto y también toca `gateway/src/mail/liveactivityCorreo/tarjeta.ts`. No lo esperes ni esperes su CI: trabaja sobre `origin/2.4` y, justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`; si choca, resuelve tú los choques conservando lo que ya entró.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Simuladores: tienes permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Pipeline: limpiar, build con `-jobs 2` sin simulador encendido, encender 1 simulador, pruebas, apagar y limpiar ese simulador. Borra tu DerivedData al terminar.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **Sigue vigente.** En `origin/2.4` `retirarApplePayRepetida` cerraba la tarjeta sin apuntar `aviso_unico` y la ruta no decía nada al teléfono.
- **Punto 3 sustituido (Frank, 24-dic): el respaldo se APLAZA a 10 minutos, no se cancela.** La extensión solo deja sonar el aviso del correo si encuentra el del teléfono todavía programado; cancelado, el gasto quedaba mudo. Los 10 minutos se cuentan desde que se abrió la tarjeta de Apple Pay.
- **`aviso_unico` en una fila de tarjeta del correo no es la notificación única de siempre.** El cron adelanta un minuto las filas con ese campo y no las manda si la app ya se llevó el correo. Las dos reglas quedan solo para la fila propia (`draft_id` distinto de `mail_draft_id`).
- **Se apunta después de que el cierre salió**, solo si el aviso sigue igual, sin usar y sin mandar.
- **Rotación del token:** `cerrado_en` no basta (también lo pone el cron de los 5 minutos); se reconoce por el `aviso_unico` de la tarjeta del correo.
- **Registro sin token: no se detecta.** Sale antes de que haya tarjeta que retirar y no retira nada; su respuesta no cambia.
- **Archivo extra de la app:** `LiveActivities24Gestor.swift`, donde vive el respaldo.
