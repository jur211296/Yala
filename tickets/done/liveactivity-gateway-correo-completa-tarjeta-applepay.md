---
id: liveactivity-gateway-correo-completa-tarjeta-applepay
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-647
source: "encargo 2026-12-21-liveactivity-gateway-correo-completa-tarjeta-applepay (decisiones 1B, 2A y 5A de la auditoría de Live Activities, YAL-625; pieza de unión en el servidor separada de YAL-628; Jürgen, t2493u)"
---

# Servidor: el correo completa la tarjeta de Apple Pay en vez de abrir otra

Pieza de unión en el servidor de la auditoría de Live Activities y notificaciones
(`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`). Hasta hoy, cuando el correo del banco casaba con
un pago de Apple Pay ya registrado, el servidor callaba el aviso y, solo con `LIVEACTIVITY_PUSH` encendida (en producción
está apagada), terminaba la tarjeta de Apple Pay con «el banco lo confirmó».

## Qué cambia para quien usa Yala

Pagas con Apple Pay y sale la tarjeta. Si en esos mismos 5 minutos llega el correo del banco del mismo pago, la tarjeta
que ya tienes en pantalla se completa con lo que trae el correo: el nombre limpio del comercio, la cuenta y la categoría.
Queda un solo botón, «Aprobar en Yala». No aparece una segunda tarjeta ni otro aviso. La tarjeta se sigue yendo a los 5
minutos del pago.

Si el correo llega cuando la tarjeta ya se fue, no pasa nada visible: el gasto queda en la cola y la Bandeja lo une al de
Apple Pay en silencio.

## Qué se hizo

- `gateway/src/mail/liveactivity.ts`:
  - `actualizarTarjetaApplePay` manda un `update` a la tarjeta de Apple Pay, sin terminarla, si se cumplen tres cosas:
    la fila tiene token, no está cerrada y el correo llega antes de `paid_at + 5 min`. No mira `LIVEACTIVITY_PUSH`, solo
    la llave de APNs. Un token muerto se olvida. No reclama `cerrado_en`: el cierre de los 5 minutos sigue siendo el de
    siempre.
  - `estadoApplePayCompletado`, la parte pura, arma el estado. Parte del `estado_confirmado` que la app ya tradujo, del
    que conserva la cabecera, el icono y el título. Cambia cifra, detalle, píldoras, compacto, enlace y resumen, y deja
    un solo botón, «Aprobar en Yala», que abre el gasto del correo en la Bandeja.
  - El `update` lleva `stale-date` al fin de los 5 minutos y caduca en APNs a la vez.
- `gateway/src/mail/email.ts`:
  - `processIncomingMail` intenta completar la tarjeta (`completarTarjetaApplePay`) cuando el correo casa con un pago de
    Apple Pay. Si el `update` no sale, sigue como hoy: con la bandera encendida va el `end` de «el banco lo confirmó».
  - En ningún caso se abre la tarjeta del correo para ese pago.
  - `datosDelCorreo` saca los textos de la plantilla que el teléfono guardó con su token de inicio. Sin plantilla no se
    manda nada: el servidor no traduce.
- `gateway/src/mail/applepay-pendiente.ts`: solo la cabecera.
- `gateway/test/liveactivity-correo-completa-applepay/completa.test.ts`, 18 casos:
  - un `update` a la misma tarjeta con los datos del correo y un solo botón, con la bandera apagada y encendida; encendida,
    el `update` sustituye al `end`;
  - a los 5 y a los 6 minutos del pago: ni tarjeta ni aviso, y el borrador queda en la cola;
  - sin token, sin plantilla, sin llave de APNs, con el token muerto, con APNs caído y con un envío que lanza: todo como
    hoy;
  - nada de importes, comercios ni tokens en los logs.
  - Mutante: sin la llamada a completar, caen 8 de los 18 casos.
- Suite entera del gateway en verde (1403 casos) y `npm run typecheck` limpio. Sin migraciones D1.

## Lo que queda fuera

- **La píldora «Apple Pay + correo»** de la maqueta no sale. La plantilla de hoy no trae ese texto y el servidor no
  traduce. Para que salga, la app tiene que mandarlo en la plantilla y el contrato aceptarlo.
- **Con `LIVEACTIVITY_PUSH` apagada, la app termina la tarjeta de Apple Pay en cuanto la abre** (con retiro a los 5
  minutos; `LiveActivities24PushToken.swift`). Una Live Activity ya terminada no acepta un `update`, así que el cambio
  probablemente no se vea hasta que la tarjeta quede viva: con la bandera encendida, o con una pieza de la app que la
  mantenga viva. Está inferido de la documentación de ActivityKit, no medido en un iPhone.

## Despliegue

El despliegue del Gateway a producción queda aparte, después del merge, y no lo hizo esta sesión. `LIVEACTIVITY_PUSH`
sigue en `off` y `wrangler.toml` no cambió.
