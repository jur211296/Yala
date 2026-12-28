# Canales de difusión de iOS 18 para la tarjeta del correo: propuesta

> Card YAL-645 · decisión 6C de Jürgen (21-dic-2026), segunda parte · sale de la auditoría de Live Activities
> y notificaciones (YAL-625, `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/`).
> Esta pieza solo mide y prepara: no cambia código ni despliega nada.
> Código leído en la rama 2.4, punta del 21-dic-2026 (merge del PR #1632). Documentación de Apple leída el 21-dic-2026.

> **Estado, 24-dic-2026 (YAL-760):** Jürgen decidió ir directo a los canales, sin medir antes si bastaba el permiso de
> cierre: «Quiero solucion definitiva, no parches». La capacidad de difusión está activada en los dos App ID (pieza 0,
> confirmado por Dan). Las piezas 1 a 4 están en el código, sin desplegar (YAL-760 y YAL-761), con la bandera
> `LIVEACTIVITY_CORREO_CANAL` apagada en staging y en producción: la medición contra APNs sigue pendiente. Lo medido y lo que
> falta medir: «Medición del 24-dic-2026». Lo construido: «Construido en YAL-761».

> **Estado, 27-dic-2026 (YAL-761):** encendida. Jürgen dio el OK (t2581u) tras la QA del iPhone 14 contra staging: la tarjeta
> se fue sola las 7 veces y `POST /v1/debug/canales` respondió `ok: true`
> (`tickets/done/qa-liveactivity-canales-iphone-14.md`). `LIVEACTIVITY_CORREO_CANAL` queda en `"on"` en los dos entornos y la
> migración 0012 está aplicada en las dos bases. Staging ya la usaba; **producción la usa desde que Dan despliegue el Gateway**.
> Sin probar: guardar el gasto desde otro teléfono, porque no hay un segundo iPhone de pruebas.

## En una frase

Con un canal por tarjeta, el servidor puede cerrar la tarjeta del correo en todos los teléfonos de la cuenta sin
esperar a que el iPhone le mande nada. Apple lo permite desde iOS 18, y Yala exige iOS 26. Hace falta un permiso en
la cuenta de desarrollador que solo puede activar Jürgen. Antes conviene medir si la primera parte de 6C ya basta.

## Qué problema resuelve

Hoy la tarjeta del correo se abre por push. El servidor solo puede cerrarla con el **permiso de cierre** de esa
tarjeta: el token de push que iOS le da a Yala al abrirla y que Yala sube a `POST /mail/liveactivity/actividad-token`.

- En producción, 0 de 12 tarjetas tenían ese permiso (auditoría, 20-dic-2026).
- La primera parte de 6C ya está en 2.4. La ruta acepta solo la sesión (YAL-643 y YAL-644), la app reintenta el
  envío (YAL-634) y el reloj distingue «sin permiso» de «cerrada» (YAL-633).
- **Lo que esas piezas no cubren:** el token solo llega si iOS despierta a Yala. Si la persona cerró Yala
  deslizándola, iOS no la despierta y el permiso no sale nunca. La auditoría lo dejó como «No garantizable».

Con un canal, el permiso de cierre deja de hacer falta: el servidor sabe por dónde cerrar desde antes de abrir.

## Lo que dice Apple, medido

Todas las páginas se leyeron el 21-dic-2026. Las citas son literales.

### El canal

| Dato | Valor | Fuente |
|---|---|---|
| Crear | `POST /1/apps/<bundleId>/channels`, cuerpo `{"message-storage-policy": 0\|1, "push-type": "LiveActivity"}`; responde 201 con la cabecera `apns-channel-id` | [Sending channel management requests to APNs](https://developer.apple.com/documentation/usernotifications/sending-channel-management-requests-to-apns) |
| Hosts de gestión | Desarrollo `api-manage-broadcast.sandbox.push.apple.com:2195`; producción `api-manage-broadcast.push.apple.com:2196` | misma página |
| Leer, listar y borrar | `GET` y `DELETE /1/apps/<bundleId>/channels` con `apns-channel-id`; `GET /1/apps/<bundleId>/all-channels` lista todos. El borrado responde 204 y no se deshace | misma página |
| El id | Lo genera APNs: «you can’t request a channel with a specific ID». Va en base64 y sin tamaño fijo: «don’t make assumptions on the channel ID size» | misma página |
| **Límite** | «you can maintain up to **10,000 channels** for your app in the development and production environment, respectively» | misma página |
| Entornos | «Channels can’t be shared across environments»: los canales de sandbox y de producción son distintos | misma página |
| Guardado de mensajes | `0` no guarda nada y «allows a higher publishing budget». `1` guarda el último mensaje «for a maximum duration of 8 hours» para el teléfono sin red. No se cambia después | misma página |
| Borrar no corta lo guardado | «APNs may still deliver stored messages after you delete the channel» | misma página |
| Ciclo de vida | El canal y la tarjeta viven por separado: un canal sigue existiendo aunque nadie lo escuche | misma página |

### El envío por canal

| Dato | Valor | Fuente |
|---|---|---|
| Ruta | `POST /4/broadcasts/apps/<bundleId>` | [Sending broadcast push notification requests to APNs](https://developer.apple.com/documentation/usernotifications/sending-broadcast-push-notification-requests-to-apns) |
| Host | La tabla dice `api.sandbox.push.apple.com:443` y `api.push.apple.com:443`; el ejemplo de la misma página usa `api-broadcast.sandbox.push.apple.com`. **Es una contradicción y se mide en la pieza 1** | misma página |
| Cabeceras | `apns-channel-id`, `apns-push-type: liveactivity`, `apns-priority` (10, 5 o 1), `apns-expiration` y `authorization` | misma página |
| Caducidad | En un canal con guardado `0`, un `apns-expiration` distinto de cero hace que APNs rechace el mensaje | misma página |
| Tamaño | El cuerpo del envío admite hasta 5 KB, pero el contenido de una Live Activity tiene su propio tope de 4 KB | misma página y [Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities) |
| Qué admite | `update` y `end`. **No abre**: «You can’t use broadcast push notifications to start a Live Activity» | [Starting and updating Live Activities with ActivityKit push notifications](https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications) |
| Cupo | Solo «a certain budget of ActivityKit push notifications per hour» para prioridad 10. Apple no da cifras, ni por token ni por canal | misma página |

### Abrir una tarjeta suscrita a un canal

- El push-to-start sigue yendo al **token de inicio** de cada teléfono, como hoy. Lo nuevo es un campo:
  «For devices running iOS 18 and iPadOS 18 or later, you can add `input-push-channel` with the appropriate channel
  ID to start a Live Activity and listen for updates on a channel». Sustituye a `"input-push-token": 1`, que es lo
  que manda hoy `pushDeInicio` ([fuente](https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications)).
- Si el id no es un canal válido, la tarjeta no se abre: «If the channel ID isn’t a valid channel, the Live Activity
  fails to start» (misma página).
- En la app, `PushType.channel(_:)` existe desde iOS 18.0
  ([fuente](https://developer.apple.com/documentation/activitykit/pushtype/channel(_:))). Una tarjeta lleva **un solo
  tipo**: «You can only specify one PushType» ([fuente](https://developer.apple.com/documentation/activitykit/pushtype)).
  Una tarjeta en canal no tiene token de actualización, y una con token no escucha ningún canal.

### La cuenta de desarrollador

- Se activa a mano en el portal: «Certificates, Identifiers & Profiles > Identifiers > [topic] > Enable Broadcast
  Capability under Push Notifications». No se puede desde Xcode: «You can’t enable broadcast capability through
  Xcode» ([Setting up broadcast push notifications](https://developer.apple.com/documentation/usernotifications/setting-up-broadcast-push-notifications)).
- Desactivarla después borra todos los canales y no se deshace (misma página).
- Sirve la misma autenticación que ya usa el Gateway, la llave `.p8` (`APNS_KEY_ID = "7H6BUZWKKS"`): «You will use the
  same authentication method you use to connect to APNs, certificate or token based»
  ([WWDC24, Broadcast updates to your Live Activities](https://developer.apple.com/videos/play/wwdc2024/10069/)).
- No hace falta nada en CloudKit. La Push Notifications Console sirve para probar a mano. Sus métricas solo cuentan
  producción y no se muestran para canales con muy pocos suscriptores (página de configuración).

### La advertencia de Apple que pesa en contra

> «When Live Activity updates impact only one person, such as for an order delivery or a ride share, send push
> notifications directly to the device token.» ([Setting up broadcast push notifications](https://developer.apple.com/documentation/usernotifications/setting-up-broadcast-push-notifications))

Apple recomienda un canal por evento con muchos suscriptores, como un partido o un vuelo
([WWDC24](https://developer.apple.com/videos/play/wwdc2024/10069/)). Un gasto de Yala es de una sola persona, pero
llega a todos sus teléfonos, hasta 10 por cuenta (`TOKEN_INICIO_MAX`). Es una recomendación, no una regla: ninguna
página prohíbe un canal por tarjeta. El riesgo real es que Apple limite el cupo de envío a canales con pocos
suscriptores, y no publica cifras.

### Lo que no se encontró

- Cifras del cupo, por canal o por app.
- Qué hace `pushTokenUpdates` en una tarjeta abierta con canal. Lo esperable es que no emita nada, pero no está escrito.
- Cuál de los dos hosts de envío es el bueno.

## Medición del 24-dic-2026

### Medido, desde la Max y sin credenciales

Con `curl` y un token falso contra los hosts de Apple. No se creó ningún canal.

| Qué | Resultado |
|---|---|
| Gestión, sandbox `:2195` y producción `:2196` | Contestan por HTTP/2: `403 InvalidProviderToken`, en unos 0,5 s |
| Los mismos hosts por HTTP/1.1 | No contestan: APNs exige HTTP/2 también en esos puertos |
| `api.sandbox.push.apple.com` y `api-broadcast.sandbox.push.apple.com` | Los dos contestan `403 InvalidProviderToken` a `POST /4/broadcasts/apps/<bundleId>` |
| DNS de esos dos hosts | Los dos son alias de `api-sand-vs.push-apple.com.akadns.net` |

**Host de envío:** en sandbox los dos nombres llevan al mismo servidor, así que la contradicción de la documentación no
cambia nada. El código usa `api.sandbox.push.apple.com` y `api.push.apple.com`, los que ya usa `sendPush`. El `403` llega
antes de que APNs mire la ruta y el canal: que acepten un envío de verdad se confirma con la medición de abajo.

### Falta medir, y necesita staging desplegado

La llave `.p8` solo vive en Cloudflare, así que lo siguiente no se puede medir desde un Mac:

1. Que un Worker negocia HTTP/2 en el puerto 2195. En el 443 ya se comprobó (spike G0).
2. Que la capacidad está activa para `com.jurgenschmidt.yala.dev`: 201 al crear, 200 al leer y listar, 204 al borrar.
3. Que el envío por canal responde 200, y cuánto tarda cada llamada.

Se mide con una sola petición, tras desplegar el Gateway en staging:

```sh
curl -sS -X POST -H "X-Yala-Dev-Secret: $DEV_SHARED_SECRET" \
  https://yala-gateway-staging.misty-surf-6866.workers.dev/v1/debug/canales
```

La ruta crea un canal en sandbox, lo lee, lista, manda un `end` por los dos hosts, lo borra y vuelve a listar. El canal nace
sin suscriptores: ningún teléfono recibe nada. No enseña ids. En producción responde 404.

| Lo que sale | Qué significa |
|---|---|
| `ok: true` | Todo respondió como Apple documenta y el canal se borró. La pieza 2 se puede desplegar. `quedan` debería ser 0 |
| `crear.transportError` | El Worker no llega o no negocia HTTP/2 en 2195. La gestión necesita otro sitio: decisión nueva, no se improvisa |
| `crear.status` 403 o 400, con `reason` | La capacidad o la llave no valen para ese App ID |
| `enviar.ok: false` y `enviarAlterno.ok: true` | El host bueno es el otro: se cambia `hostDeEnvio` en `apnsCanales.ts` |
| `borrar.ok: false` | Quedó un canal de prueba sin borrar: repetir y mirar `quedan` |

### Cuántas tarjetas se quedan sin permiso

Con la migración 0012 aplicada, `correo_tarjeta.cierre` dice cómo terminó cada tarjeta que nadie usó: `enviado`,
`sin_permiso`, `enviado_tarde` o `fallido`. Las filas se borran a las 24 h de vencer, así que la consulta cuenta el último día:

```sql
SELECT cierre, COUNT(*) FROM correo_tarjeta WHERE cierre IS NOT NULL GROUP BY cierre;
```

## Lo que hay hoy en el código

| Dónde | Qué hace hoy | Qué cambiaría |
|---|---|---|
| `Gateway/src/push/apns.ts` | `sendPush` manda a `/3/device/<token>` con la llave `.p8` y un JWT en caché de 50 min. `liveActivityPayload` arma `start`, `update` y `end`, con `input-push-token` | Un cliente nuevo para gestionar canales y enviar por canal, con el mismo JWT. `liveActivityPayload` aprende `input-push-channel` |
| `Gateway/src/mail/liveactivityCorreo/contrato.ts:200-227` | `pushDeInicio` pide `inputPushToken: true` | Con canal, pide `input-push-channel: <id>` en su lugar |
| `Gateway/src/mail/liveactivityCorreo/tarjeta.ts` | `abrirTarjetaCorreo` escribe la fila en D1 y manda el `start` a cada token de inicio (KV). `cerrarTarjetasCorreoVencidas` cierra con los tokens de `correo_tarjeta_actividad`; sin token, cuenta `sinPermiso` | Crear el canal antes del `start`. Cerrar con un solo envío al canal y borrarlo después |
| `Gateway/src/mail/liveactivityCorreo/rutas.ts` | `usarTarjeta` manda un `end` a cada token guardado de la tarjeta (YAL-651) | Un `end` al canal llega a todos los teléfonos a la vez |
| `Gateway/src/mail/liveactivityCorreo/guardado.ts` y `Gateway/migrations/0010_correo_tarjeta.sql` | Una fila por tarjeta en `correo_tarjeta` y los tokens de cierre en `correo_tarjeta_actividad` | Una columna nueva con el id del canal |
| `Gateway/wrangler.toml` | `LIVEACTIVITY_CORREO = "on"` en staging y producción; `compatibility_date = "2026-06-01"` | Una bandera nueva para el canal, apagada al entrar |
| `Yala/App/Logic/LiveActivities24/LiveActivities24Correo.swift:392-431` | Escucha `pushToStartTokenUpdates` (el token de inicio) y, por cada tarjeta, `pushTokenUpdates` para subir el permiso de cierre | **Nada obligatorio.** La tarjeta la abre iOS con el campo del push, y la app no llama a `Activity.request` para esta tarjeta. El seguidor del permiso de cierre no recibirá token |
| Mínimo de iOS | `IPHONEOS_DEPLOYMENT_TARGET = 26.0` en todos los targets | iOS 18 está cubierto en todos los teléfonos |
| Bundles | `com.jurgenschmidt.yala.dev` (staging) y `com.jurgenschmidt.yala` (producción) | La capacidad se activa en los dos App ID, cada uno con su entorno |

**Medido:** la app no elige el tipo de push de esta tarjeta, porque la abre el servidor.
`LiveActivities24Gestor.swift:59` solo pide `.token` para las tarjetas que abre la propia app.

**Inferido, a medir:** que Cloudflare Workers deja llamar a los puertos 2195 y 2196. La bandera
`allow_custom_ports` viene de serie desde la fecha de compatibilidad 2024-09-02
([Compatibility flags](https://developers.cloudflare.com/workers/configuration/compatibility-flags/)), y el Gateway
está en 2026-06-01. Falta comprobar que en esos puertos `fetch` negocia HTTP/2, que APNs exige. En el puerto 443 ya
se comprobó en el spike G0 (cabecera de `Gateway/src/push/apns.ts`).

## Diseño

### Un canal por tarjeta, no por cuenta

- **Por tarjeta** (recomendado): el servidor crea un canal al llegar el correo y lo borra al cerrar la tarjeta. Un
  `end` cierra solo esa tarjeta, y en todos los teléfonos de la cuenta a la vez.
- **Por cuenta** (descartado): un `end` cerraría todas las tarjetas abiertas de la cuenta, y dos gastos seguidos se
  pisarían. Además ocuparía un canal por persona para siempre: con 10.000 personas con la tarjeta encendida, se
  llegaría al tope.

### El recorrido

1. **Llega el correo.** El servidor crea el canal con guardado `1` y anota su id en la fila de la tarjeta. Si la
   creación falla (red, tope o capacidad apagada), sigue por el camino de hoy, con `input-push-token`. La tarjeta no
   se pierde por culpa del canal.
2. **Abre la tarjeta.** El `start` va a cada token de inicio, como hoy, con `input-push-channel: <id>`.
3. **Si se guarda o se edita** (`/mail/liveactivity/usada`): un `end` al canal, con retiro inmediato. Después se
   borra el canal.
4. **A los 5 minutos sin usar** (el cron de cada minuto): un `end` al canal y el aviso de siempre, como hoy. Después
   se borra el canal. El caso «sin permiso» deja de existir para estas tarjetas.
5. **Limpieza.** El cron borra los canales de filas cerradas que no se pudieron borrar. Una vez al día compara
   `all-channels` con D1 y borra los huérfanos.

### Por qué guardado `1`

Con `1`, un iPhone sin red a los 5 minutos recibe el cierre cuando vuelve a tener red, hasta 8 horas después. Es el
caso de Smart Fit, la tarjeta que se quedó 54 minutos en pantalla. El precio es un cupo de envío menor que con `0`,
y Apple no publica cifras. Con una tarjeta cada varios minutos por cuenta no debería notarse, pero es lo primero que
se mira en staging.

### Cuántos canales hacen falta

Un canal vive lo que vive su tarjeta: 5 minutos, más la limpieza. Lo que cuenta es cuántas tarjetas hay abiertas **a
la vez** en todo Yala, no cuántas personas la usan. En producción hubo 12 tarjetas en 24 h (auditoría, 20-dic). El
tope de 10.000 solo se rozaría con miles de correos del banco en los mismos minutos, o con una fuga de canales sin
borrar. Para la fuga están la limpieza del paso 5 y un contador en el registro del cron.

### Qué no cambia

- Las reglas de Jürgen: una tarjeta y una notificación por gasto; 5 minutos y, si no se guardó, una notificación;
  si se guardó, nada.
- La tarjeta de Apple Pay. La abre la app con `.token`, y su cierre a los 5 minutos ya lo garantiza iOS con `.after`.
  Pasarla a canal exigiría pedir el id al servidor antes de abrirla, con el iPhone bloqueado: queda fuera. Lo mismo
  vale para `retirarApplePayRepetida` (`tarjeta.ts`, entró en 2.4 el 21-dic con el PR #1631), que retira esa tarjeta
  con su propio token cuando el registro de Apple Pay llega después del correo.
- La unión de Apple Pay y el correo (decisiones 1B y 2A), que cambia la tarjeta desde el teléfono.
- La ruta `actividad-token`, que se queda para los builds que ya tiene la gente. Se puede retirar cuando el canal
  lleve un tiempo en producción.

## Riesgos

| Riesgo | Qué pasa | Cómo se acota |
|---|---|---|
| Apple limita el envío a canales con pocos suscriptores | El `end` llega tarde o no llega | Guardado `1`, prioridad 10 solo para el cierre, y el barrido de la app al abrirse, que ya existe |
| Workers no negocia HTTP/2 en 2195 o 2196 | No se pueden crear canales desde el Gateway | Se mide en la pieza 1, antes de construir nada más. Si falla, la gestión de canales necesita otro sitio, y eso es una decisión nueva |
| El host de envío no es el bueno | El `end` no sale | Se prueban los dos en la pieza 1 |
| Un canal no se borra | Se acerca el tope de 10.000 | Limpieza diaria contra `all-channels`, contador en el registro y vuelta al token si la creación falla |
| Crear el canal añade una llamada antes del `start` | La tarjeta tarda algo más en salir | Se mide la latencia en staging. Si molesta, el canal se crea en paralelo al resto del proceso del correo |
| Alguien desactiva la capacidad en el portal | Se borran todos los canales, sin vuelta atrás | Solo Jürgen toca el portal, y queda escrito aquí |
| Privacidad | Todo lo que va por el canal lo reciben todos sus suscriptores | Solo se suscriben los teléfonos de la cuenta, porque el id solo viaja en su `start`. El `end` no lleva contenido nuevo. Publicar en el canal exige la llave del Gateway |

## Piezas para construirlo

Cada pieza es un encargo propio, chico y con su prueba. Ninguna empieza sin la respuesta a la pregunta 1.

| # | Pieza | Archivos | Cómo se prueba |
|---|---|---|---|
| 0 | **Jürgen** activa la capacidad de difusión en el App ID `com.jurgenschmidt.yala.dev`, y en `com.jurgenschmidt.yala` cuando pase staging | Portal de Apple, sin archivos | Que `POST /1/apps/com.jurgenschmidt.yala.dev/channels` responda 201 |
| 1 | **Medir el transporte.** Un cliente de canales para crear, leer, borrar, listar y enviar, con el JWT de `apns.ts`, y una ruta de diagnóstico solo en staging, como `/v1/debug/push` | `Gateway/src/push/apnsCanales.ts` (nuevo), `Gateway/src/index.ts` (la ruta de diagnóstico), `Gateway/test/apns-canales.test.ts` (nuevo) | Tests con `fetch` simulado. En staging: HTTP/2 en el puerto 2195, qué host de envío responde 200 y cuánto tarda crear y borrar |
| 2 | **Guardar el canal de cada tarjeta.** Una columna `canal_id` en `correo_tarjeta` | `Gateway/migrations/0012_correo_tarjeta_canal.sql` (nuevo; el número se mira al construir), `Gateway/src/mail/liveactivityCorreo/guardado.ts` y sus tests | Tests de guardado. La migración va primero a staging, y a producción antes de desplegar la pieza 3 |
| 3 | **Abrir con canal**, detrás de la bandera `LIVEACTIVITY_CORREO_CANAL`, apagada | `Gateway/src/push/apns.ts` (`input-push-channel`), `Gateway/src/mail/liveactivityCorreo/contrato.ts` (`pushDeInicio`), `Gateway/src/mail/liveactivityCorreo/tarjeta.ts` (`abrirTarjetaCorreo`), `Gateway/wrangler.toml`, `Gateway/test/liveactivity-correo.test.ts` | Con la bandera apagada, el push es byte a byte el de hoy. Encendida, lleva el canal y no el token. Si crear el canal falla, vuelve al token |
| 4 | **Cerrar por canal.** El cron y `usarTarjeta` mandan el `end` al canal y lo borran. Limpieza diaria de huérfanos y contador `canales` en el registro del cron | `Gateway/src/mail/liveactivityCorreo/tarjeta.ts`, `Gateway/src/mail/liveactivityCorreo/rutas.ts`, `Gateway/src/index.ts` (`scheduled`) y sus tests | Un `end` por canal en vez de uno por token. Nada se cuenta dos veces. Un canal que no se pudo borrar se reintenta |
| 5 | **QA en el iPhone 14 con Yala Dev contra staging.** El caso que hoy no tiene arreglo: Yala cerrada deslizándola, iPhone bloqueado y un correo de prueba. La tarjeta tiene que irse a los 5 minutos, y también al guardarla desde otro teléfono | Un ticket en `tickets/qa/` con su guion | En el teléfono: el simulador no reproduce los push de Live Activities |
| 6 | **Encender en producción.** Jürgen despliega con la bandera en `on`. Una semana después se mide en D1 cuántas tarjetas cerraron a tiempo | `Gateway/wrangler.toml` | Una consulta de solo lectura, como la de la auditoría |

La app no tiene pieza: con el canal no hace falta cambiarla (ver «Lo que hay hoy en el código»). Si en la pieza 5 el
seguidor de `pushTokenUpdates` diera problemas, saldría una pieza chica en `LiveActivities24Correo.swift`.

## Construido en YAL-761

Las piezas 3 y 4, como en «El recorrido», con estas concreciones:

| Tema | Cómo quedó |
|---|---|
| Entornos | Un canal es de sandbox o de producción. Si la cuenta tiene teléfonos de los dos, el canal es de producción y los demás abren con token. `canal_id` guarda el entorno con el prefijo `sandbox:`, como los tokens |
| Respaldo | Se abre con token si crear el canal falla, si tarda más de 5 s o si no se puede anotar en D1 |
| Canal sin nadie | Si solo abrieron teléfonos con token, el canal se borra en el acto: cerrarlo contaría como `enviado` sin retirar nada |
| Cierre | `end` con el último estado, `dismissal-date` una hora atrás, prioridad 10 y guardado de 8 h. Después se borra el canal |
| Reintentos | Sin respuesta, 429 o 5xx: el cron, cada minuto, hasta 30 min. `ChannelNotRegistered` o `BadChannelId`: terminado, y `cierre` queda en `fallido` |
| Limpieza de cada minuto | Canales de tarjetas cerradas hace más de 5 min, para no cruzarse con un `end` en curso |
| Limpieza diaria | 9:17 UTC. Lista en Apple, espera 30 s y lee D1, para no borrar el canal de una tarjeta que se está abriendo. Hasta 400 por entorno |
| Registro | `abrir … porCanal=N`; `cron … canales=N` con los que siguen vivos; `huerfanos …` una vez al día |
| Apagar la bandera | Las tarjetas ya abiertas por canal se cierran por él. La limpieza diaria para |

**Por confirmar en el iPhone:** borrar el canal justo después del `end` es lo acordado, pero Apple solo dice que «may still
deliver stored messages». Si un iPhone sin red a los 5 minutos no recibe el cierre al volver, el canal tiene que vivir las 8 h
del guardado. Es el caso 3 de `tickets/qa/liveactivity-canales-iphone-14.md`.

## Preguntas para Jürgen

**Contestadas el 24-dic-2026:** 1B (construir los canales ya), 2B (la capacidad, en los dos App ID) y 3A (ir por canal). Se
dejan como registro.

**1. ¿Medimos primero si la primera parte de 6C ya basta?** Las piezas de solo sesión y del reintento ya están en
2.4. Si con ellas casi todas las tarjetas reciben su permiso de cierre, los canales solo cubren el caso de Yala
cerrada deslizándola.

- **A (recomendada):** después del próximo despliegue del Gateway y de un TestFlight con el reintento, una semana de
  medición de solo lectura en D1: tarjetas con permiso frente a `sinPermiso`. Con eso se decide si seguir.
- **B:** construir los canales ya, sin medir.
- **C:** dejar los canales en el backlog.

**2. ¿Activas la capacidad de difusión en el App ID de Yala Dev?** Solo tú puedes hacerlo, y sin ella la pieza 1 no
se puede medir.

- **A (recomendada):** solo en `com.jurgenschmidt.yala.dev`, y en producción cuando staging pase la QA. Pasos:
  1. Entra en [developer.apple.com/account](https://developer.apple.com/account).
  2. Ve a Certificates, IDs & Profiles → Identifiers.
  3. Abre `com.jurgenschmidt.yala.dev`.
  4. En Push Notifications, marca «Broadcast Capability».
  5. Pulsa Save. No la desactives después: eso borra todos los canales.
- **B:** en los dos App ID a la vez.
- **C:** todavía no.

**3. ¿Aceptas ir contra la recomendación de Apple?** Apple sugiere tokens cuando el contenido es de una sola
persona. Aquí se usa el canal porque el token depende de que iOS despierte a Yala, y eso no se puede garantizar.

- **A (recomendada):** sí, con la bandera, con el token como respaldo y mirando el cupo en staging.
- **B:** no. Quedarse con el token y la primera parte de 6C.
