---
id: 2026-12-12-live-activity-actualizar-y-cerrar-por-push
status: done
priority: high
area: "live-activities-2-4, bank-email-forwarding, gateway"
created: 2026-12-12
updated: 2026-12-12
source: "encargo 2026-12-12-live-activity-actualizar-y-cerrar-por-push · card YAL-408 · pieza 2b tras la 2a (2026-12-12-apple-pay-banco-sin-doble-aviso)"
---

# Live Activity de Apple Pay: el servidor la actualiza cuando el banco confirma y la retira al vencer

**Qué cambia para quien usa la app.** Con el reenvío del correo del banco puesto, la nube y la sesión iniciada, la tarjeta
de Apple Pay ya no se da por terminada al abrirla: **vuelve la isla dinámica** mientras dura. Cuando llega el correo del
banco del mismo pago, la tarjeta cambia a **«El banco lo confirmó»** (mismos botones, «Editar» y «Guardar» siguen
sirviendo) y se va a los 2 minutos. Si el banco no confirma en sus 5 minutos, el servidor la retira. Sin reenvío, sin nube,
sin sesión, sin respuesta del servidor o con la bandera apagada, todo igual que hoy: la tarjeta se termina al abrirla y
iOS la quita a los 5 minutos. El diseño, el logo y el texto de los botones no cambian.

## Qué se tocó

- **App** (`LiveActivities24PushToken.swift`, nuevo): con `ApplePayPendienteServidor.debeRegistrarAhora()`, la tarjeta se
  abre con `pushType: .token`, espera el token como mucho 2 s (`pushTokenUpdates`), y lo manda al gateway en el MISMO
  `POST /mail/applepay-pendiente` de la 2a (mismo `id`) con `estado_confirmado`, `estado_vencido` (los dos ya traducidos,
  codificados como ActivityKit lee un `content-state`) y `vence_en` (ms). Solo si la respuesta trae `cierre_por_push: true`
  la tarjeta se queda viva; si no, se termina en el acto con su retiro a los 5 minutos. Si el token rota mientras el
  proceso vive, el nuevo se reenvía.
- `LiveActivities24Gestor`: `abrir(…, push:)` (si iOS no da token, se abre sin él) y `abrirConRetiro(…, cierrePorServidor:)`.
  Si mientras se pregunta al servidor un botón ya cambió la tarjeta, se respeta lo que enseña.
- `LiveActivities24ApplePay.abrir`: pasa el cierre. `BankEmailClient.registerLiveActivityToken` (mismo `send`, attest y
  límite de 2,5 s; nunca lanza; cualquier fallo es `false`).
- Texto nuevo `liveActivities24.applePay.confirmado.titulo` («El banco lo confirmó») en los 16 idiomas de los dos
  `LiveActivities24.strings` (app y YalaWidgets).
- **Gateway**: `apns.ts` sabe mandar `liveactivity` (topic `<bundle>.push-type.liveactivity`, prioridad, expiración, cuerpo
  `aps {timestamp, event, content-state, dismissal-date}`, tope 4 KB). La ruta guarda el token (prefijo `sandbox:` para
  builds de desarrollo) y contesta `cierre_por_push`. `processIncomingMail`, al callar el aviso del banco por Apple Pay,
  manda un `end` con el estado confirmado y retiro a +2 min. Un manejador `scheduled` (cron de cada minuto) cierra las
  vencidas: reclama la fila antes de mandar (idempotente aunque dos crons se crucen), borra el token si APNs dice que ya no
  vale (410, BadDeviceToken, Unregistered, ExpiredToken) y reintenta un fallo pasajero hasta 30 min después del vencimiento.
  Todo detrás de `LIVEACTIVITY_PUSH` (`"off"` en los dos entornos). Los logs no llevan importes ni comercios.

## Pruebas

- Gateway, `gateway/test/liveactivity-push.test.ts` (41 casos): cabeceras APNs, tabla de eventos, payload exacto, cuerpo
  demasiado grande, token sandbox, la ruta (`cierre_por_push` solo con token; sin token la respuesta de la 2a no cambia),
  el correo que confirma, el cron con reloj controlado (idempotencia, concurrencia, reintento 30 min, token inválido),
  `scheduled` y logs sin datos. Suite entera: 1160 verdes, `typecheck` limpio.
- App, `YalaTests/LiveActivities24/PushDelServidor/LiveActivities24PushTokenTests`: sin a quién preguntar o sin importe no
  hay cierre por servidor; el cuerpo (2a + token en hex + sandbox + estados + `vence_en`); el estado vuelve igual con el
  decoder por defecto (fechas en segundos desde 2001); los dos estados; la respuesta (solo `true` cierra); la red colgada no
  pasa del límite; el par de transporte del attest.
- Lo que el simulador no prueba: `simctl push` solo manda pushes de aplicación, no de Live Activity. El push real va en el
  guion de abajo.

## Para Dan

Nada está desplegado. **No hay migración nueva**: las columnas (`activity_push_token`, `estado_confirmado`,
`estado_vencido`, `vence_en`, `confirmado_en`, `cerrado_en`) vinieron en la `0009` de la pieza 2a.

Orden:
1. La pieza 2a desplegada antes (su migración `0009` y su Worker), como dice su ticket.
2. Este Worker con la bandera apagada: `npm run deploy:staging`. El cron queda registrado (`[triggers] crons = ["* * * * *"]`
   en `wrangler.toml`, y `[env.production.triggers]` en producción) pero no hace nada con `LIVEACTIVITY_PUSH = "off"`.
3. **Bandera y cron van juntos**: para encender, `LIVEACTIVITY_PUSH = "on"` en `[vars]` (staging) o
   `[env.production.vars]` (producción) y otro deploy. Con la bandera encendida y sin cron, una tarjeta sin confirmar se
   quedaría viva hasta que la persona abra Yala (`barrer()`); por eso no se enciende uno sin el otro. Comprueba que el cron
   salió: `npx wrangler triggers deploy` no hace falta, el `deploy` lo registra; en el panel de Cloudflare, Worker →
   Triggers → Cron Triggers.
4. La llave de APNs es la de siempre (`APNS_AUTH_KEY`, `APNS_KEY_ID`, `APNS_TEAM_ID`): no hace falta otra para Live
   Activities. Staging manda a `com.jurgenschmidt.yala.dev.push-type.liveactivity` y producción a
   `com.jurgenschmidt.yala.push-type.liveactivity`.
5. Producción igual: `npm run deploy:production`, y la bandera cuando staging funcione.

Cómo comprobar un cierre real:
- `npx wrangler tail` (o `--env production`): `[liveactivity] confirmado resultado=enviado` cuando el banco confirma;
  `[liveactivity] cron enviadas=1 invalidas=0 reintentar=0 descartadas=0` al vencer. `invalidas` = tokens borrados.
- En D1: `npx wrangler d1 execute yala-gateway-staging --remote --command "SELECT id, confirmado_en IS NOT NULL AS confirmado, cerrado_en IS NOT NULL AS cerrado, activity_push_token IS NOT NULL AS con_token FROM applepay_pendiente ORDER BY rowid DESC LIMIT 5"`.

## Para Jürgen o Dan: guion de punta a punta con un pago real

Requisitos: build con este cambio en el iPhone, el Worker desplegado con `LIVEACTIVITY_PUSH = "on"` y el cron en el mismo
entorno (Yala Dev → staging; TestFlight → producción), reenvío del correo del banco configurado, nube y sesión iniciada.

1. Con el teléfono desbloqueado, paga algo pequeño con Apple Pay con la tarjeta cuyos correos reenvías.
2. Mira la isla dinámica: debe salir el importe (antes de este cambio no salía). Bloquea: la tarjeta enseña «Registramos tu
   gasto» con sus botones.
3. Cuando llegue el correo del banco (suele tardar menos de un minuto), la tarjeta cambia a **«El banco lo confirmó»** y se
   va a los 2 minutos. No sale «Nuevo movimiento del banco» (eso es la pieza 2a).
4. Segundo pago, esta vez con la tarjeta física o sin correo del banco que llegue en 5 minutos: a los 5 minutos la tarjeta
   se va sola (el cron), sin abrir Yala.
5. Tercer pago: toca «Guardar» en la tarjeta antes de que llegue el correo. Pasa a «Guardado» y se va a los 2 minutos; el
   correo que llega después no la vuelve a enseñar.
6. Control: con la bandera apagada, la tarjeta se comporta como antes (sin isla, se va a los 5 minutos).

## Paso 0 — decisiones

Viven en el encargo (`encargos/lanzados/2026-12-12-live-activity-actualizar-y-cerrar-por-push.md`) y en el PR. La
principal: **B, mixta con bandera** (confirmada por el bot y por Jürgen). Una tarjeta terminada no cambia de contenido
(medido en la pieza P1), así que la tarjeta solo se queda viva cuando el servidor dice que la cerrará él.

## Fuera de esta pieza

- Si el proceso que abrió la tarjeta muere y luego iOS rota el token, el cron manda al token viejo, APNs lo rechaza y el
  token se borra: la tarjeta queda viva hasta que la persona abra Yala (`barrer()` la retira). No medido cuánto rota iOS el
  token de una Live Activity de 5 minutos.
- El push real a un iPhone no se probó: no hay forma desde el simulador, y en este encargo no se despliega nada.
