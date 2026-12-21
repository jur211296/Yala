---
id: liveactivity-una-notificacion-con-datos-de-los-dos
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-649
source: "encargo 2026-12-21-liveactivity-una-notificacion-con-datos-de-los-dos (decisión 3B de la auditoría de Live Activities, YAL-625; Jürgen, t2493u)"
---

# Una sola notificación por gasto, con los datos de Apple Pay y del correo

Decisión 3B de la auditoría de Live Activities y notificaciones (`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`).
Hasta hoy, cuando Apple Pay abría su tarjeta y el correo del banco del mismo gasto llegaba después, el servidor callaba el
aviso del banco y a los 5 minutos salía la notificación de respaldo del teléfono, con lo que sabía Apple Pay: el comercio
crudo y una cuenta adivinada.

## Qué cambia para quien usa Yala

- Apple Pay y correo del mismo gasto, sin guardar: a los 5 minutos del pago sale **una** notificación, con el monto, el
  nombre limpio del comercio y, debajo, la cuenta y la categoría que leyó el correo. Suena una vez.
- Si guardaste o tocaste la tarjeta (incluido «Aprobar en Yala»), no sale ninguna (decisión 4A).
- Solo Apple Pay, solo correo, o el correo cuando la tarjeta de Apple Pay ya se fue (decisión 5A): igual que antes.

## Cómo funciona

- **Servidor** (`gateway/src/mail/liveactivityCorreo/tarjeta.ts`, `gateway/src/mail/notify.ts`). El cron de cada minuto
  busca los pagos de Apple Pay con tarjeta (`vence_en`) que un correo confirmó antes de que venciera, encuentra el borrador
  de ese correo en la cola (regla fuerte de `match.ts`) y deja una fila en `correo_tarjeta` con el uuid del pago y el aviso.
  La manda un minuto antes de que venza la tarjeta (`AVISO_UNICO_ADELANTO_MS`), para que llegue antes que la del teléfono,
  con el mismo identificador que ella (`draft-applepay:<uuid>`) como `apns-collapse-id` y en `yala.reemplaza`. Sin `match`
  (la extensión la cambiaría a «ya está unido») y sin la categoría de aprobar al mantenerla pulsada (decisión 1B). No toca
  `email.ts` (es de la pieza que actualiza la tarjeta de Apple Pay) ni hace falta migración. Depende de
  `LIVEACTIVITY_CORREO = "on"`, como la tarjeta del correo.
- **Extensión de notificaciones** (`YalaNotificacionSinDuplicar/NotificationService.swift`). Al llegar la única, antes que
  nada: si la de respaldo del teléfono sigue programada, la cancela y suena la del servidor; si ya salió, la reemplaza en
  el sitio sin sonar; si ya no estaba (se tocó la tarjeta), llega sin sonar.
- **App** (`LiveActivities24ApplePay.swift`, una línea en `LiveActivities24Puente.swift`). «Guardar» y tocar la tarjeta de
  Apple Pay (también como gemela) llaman a `/mail/liveactivity/usada` con el uuid del pago: el servidor ya no la manda.
- **La tarjeta completada por el correo** (YAL-647, entró en la base durante esta pieza) abre la Bandeja por
  `inbox/mail/<borrador>`, que no pasa por `/usada`. Por eso, justo antes de mandar, el servidor mira si el borrador sigue
  en la cola: si la app ya se lo llevó, la única no sale (y, si quedaba, suena la del teléfono, como hoy).

## Qué se probó

- Gateway: `gateway/test/liveactivity-notificacion-unica/` (15 casos, tres de ellos con mutante comprobado) y los de la tarjeta del correo, Apple Pay y push.
- App: `YalaTests/LiveActivityNotificacionUnica/NotificacionUnicaTests` (lo puro, paridad de la decisión entre app y
  extensión, contrato con el servidor y cableado).

## Qué queda fuera

- **El despliegue del Gateway a producción queda aparte**, después del merge. Esta pieza no lo hace.
- **Que no suene dos veces se comprueba en el iPhone 14**: el simulador no recibe pushes de APNs reales. Guion:
  1. Con Yala Dev en el iPhone 14 (staging), Live Activities encendidas y la dirección del correo del banco activa, paga
     con Apple Pay algo de prueba y deja que se abra la tarjeta.
  2. Reenvía (o espera) el correo del banco de ese mismo pago antes de 4 minutos.
  3. No toques la tarjeta. Entre el minuto 4 y el 5 debe llegar **una** notificación, con un solo sonido, con el nombre
     limpio del comercio y la cuenta · categoría debajo. En el Centro de Notificaciones debe quedar una sola.
  4. Repite tocando «Aprobar en Yala» en la tarjeta antes de los 4 minutos: no debe llegar ninguna.
  5. Si la tarjeta ya se completó con los datos del correo, repite el paso 4 sobre ella: tampoco debe llegar ninguna.
- Residuales aceptados: si se toca la tarjeta en el minuto que va del correo al siguiente cron, el servidor no se entera y
  su notificación llega sin sonar (la extensión la calla porque la del teléfono ya no estaba). `/usada` exige App Attest:
  con el iPhone bloqueado puede no llegar, igual que en la tarjeta del correo. Un build anterior sin la extensión nueva
  oiría dos sonidos (la del servidor y luego la del teléfono con el mismo identificador): 2.4 aún no está publicada.
- Llega hasta un minuto antes de los 5 minutos: sin ese adelanto, la del teléfono saldría primero y la del servidor solo
  podría reemplazarla en silencio, con el banner de Apple Pay.
