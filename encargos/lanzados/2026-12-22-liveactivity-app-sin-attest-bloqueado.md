Yala
# Evitar doble Live Activity: no pedir App Attest con el teléfono bloqueado
---
card: YAL-714
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-22
pruebas-ui: no
toca: Yala/Services/BankEmail/BankEmailClient.swift, YalaTests/LiveActivitySinAttestBloqueado/
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Si»).

## Contexto

Con el iPhone bloqueado, al pagar con Apple Pay y llegar después el correo del banco, a veces aparecen dos Live Activities del mismo gasto en la pantalla bloqueada.

Causa raíz verificada en producción el 22-dic-2026:

- El **aviso del correo** sí llegó al servidor, pero el **aviso previo de Apple Pay nunca llegó**.
- El 21-dic el gateway pasó las rutas que se llaman con el teléfono bloqueado a **solo sesión** (`requireUser`, sin App Attest): `POST /mail/applepay-pendiente` (`gateway/src/mail/applepay-pendiente.ts`) y `POST /mail/liveactivity/inicio-token` y `POST /mail/liveactivity/actividad-token` (`gateway/src/mail/liveactivityCorreo/rutas.ts`). `POST /mail/liveactivity/usada` y las demás rutas de `/mail/*` siguen con `requireUserAndAttest`.
- Pero `Yala/Services/BankEmail/BankEmailClient.swift` sigue llamando `attestProvider()` dentro de `send(...)` antes de enviar cualquier ruta. Con el teléfono bloqueado, el Keychain de App Attest (`WhenUnlockedThisDeviceOnly`) devuelve `nil`, eso dispara `AppAttestClient.runRegister()`, supera el tope de 2,5 s de `ApplePayPendienteServidor.limite` y cancela el envío antes de que salga del teléfono.
- Como el servidor no vio ningún pago de Apple Pay pendiente, abrió la segunda tarjeta al llegar el correo. El cruce de nombres entre el comercio de Apple Pay y el del correo funciona bien; no es la causa.

Confirmado en `origin/2.4`: `send(method:path:body:timeout:)` siempre hace `if let attest = await attestProvider()` y pone `X-Yala-Attest-Session`; `registerApplePayPending`, `registerLiveActivityToken` y `avisarTarjetaCorreo` pasan por ese `send`.

## Qué se pide

1. En `Yala/Services/BankEmail/BankEmailClient.swift`, agrega `includeAttest: Bool = true` a `send(...)`. Cuando sea `false`, `send` **no llama** a `attestProvider()` y no pone la cabecera `X-Yala-Attest-Session`.
2. Pasa `includeAttest: false` en:
   - `registerApplePayPending` (`POST /mail/applepay-pendiente`)
   - `registerLiveActivityToken` (`POST /mail/applepay-pendiente`)
   - `avisarTarjetaCorreo` para `.inicio` (`POST /mail/liveactivity/inicio-token`) y para `.actividad` (`POST /mail/liveactivity/actividad-token`)
3. Mantén `includeAttest: true` en `avisarTarjetaCorreo(.usada, …)` y en el resto de rutas (`address`, `drafts`, `ack`, `uploadContext`), que siguen exigiendo App Attest en el gateway.
4. Actualiza los comentarios del archivo que dicen que las rutas llevan attest, para que reflejen qué rutas van solo con sesión.
5. **Pruebas unitarias** en la subcarpeta nueva `YalaTests/LiveActivitySinAttestBloqueado/`, con un `URLProtocol` de prueba y un `attestProvider` que cuente sus llamadas (como en `YalaTests/BankEmail/ApplePayPendienteServidor/ApplePayPendienteServidorTests.swift`):
   - las 4 rutas de arriba **no** invocan `attestProvider` y **no** mandan `X-Yala-Attest-Session`;
   - `avisarTarjetaCorreo(.usada, …)` y al menos otra ruta normal **sí** invocan `attestProvider` y mandan la cabecera;
   - con un `attestProvider` que tarda más que el límite (simula el teléfono bloqueado), `registerApplePayPending` igual envía la petición.

## Qué NO hay que tocar

- `gateway/`: el cambio del servidor ya está hecho y desplegado; esta sesión es solo de la app.
- El tope `ApplePayPendienteServidor.limite` ni la lógica de cruce o de tarjetas de `LiveActivities24*`.
- Las rutas que siguen exigiendo App Attest.
- Nada de datos reales de pagos ni de correos en pruebas.

## Cómo se sabe que está bien

Con el teléfono bloqueado, el aviso de Apple Pay y los tokens de inicio y actividad de la tarjeta del correo salen del teléfono solo con la sesión, sin esperar App Attest, y el servidor ya no abre una segunda tarjeta cuando llega el correo. Las rutas que siguen exigiendo App Attest lo siguen mandando. Pruebas nuevas en verde y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN») por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Si un PR abierto toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques. No esperes el CI ni el merge de ningún PR ajeno.
- Gate después del CI del PR anterior: justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **¿Sigue vigente?** Sí: en `origin/2.4` `send` pedía App Attest en todas las rutas, y el gateway ya usa `requireUser` en las tres rutas relajadas.
- **¿Basta con no mandar la cabecera?** No: lo que gasta el límite es pedir el token. `includeAttest: false` no llama al proveedor.
- **¿Quién decide el attest de cada ruta de la tarjeta?** `RutaTarjetaCorreo.exigeAttest`, con un `switch` sin `default`: una ruta nueva obliga a decidirlo.
- **Pruebas viejas fuera del `toca:`.** Tres casos fijaban el comportamiento que se retira (`ApplePayPendienteServidorTests`, dos; `LiveActivities24PushTokenTests`, uno). Se ajustan solo esos.
- **Regla durable.** Una viñeta en `.claude/rules/gateway-attest.md`: relajar una guard en el gateway obliga a mirar su cliente.
