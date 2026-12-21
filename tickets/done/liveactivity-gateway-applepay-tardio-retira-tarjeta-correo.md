---
id: liveactivity-gateway-applepay-tardio-retira-tarjeta-correo
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-648
source: "encargo 2026-12-21-liveactivity-gateway-applepay-tardio-retira-tarjeta-correo (decisiones 1B y 2A de la auditoría de Live Activities, YAL-625; pieza de unión en el servidor separada de YAL-628; Jürgen, t2493u)"
---

# Servidor: si el registro de Apple Pay llega después, retira su tarjeta repetida

Pieza de unión en el servidor de la auditoría de Live Activities y notificaciones
(`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`). Es el orden contrario al de
`liveactivity-gateway-correo-completa-tarjeta-applepay`: aquí el correo del banco llega primero y abre su tarjeta, y el
registro del pago de Apple Pay llega al servidor después, con la tarjeta de Apple Pay ya abierta en el teléfono.

## Qué cambia para quien usa Yala

Pagas con Apple Pay y el correo del banco del mismo pago llega antes de que el teléfono avise al servidor. Hasta hoy podías
quedarte con dos tarjetas del mismo gasto. Ahora, al llegar el registro del pago, el servidor retira la tarjeta de Apple
Pay y deja la del correo, que ya trae los datos completos. La del correo se va a la misma hora de siempre: sus 5 minutos
no se reinician.

Si hay cualquier duda sobre si es el mismo gasto, no se toca ninguna tarjeta.

## Qué se hizo

- `gateway/src/mail/liveactivityCorreo/tarjeta.ts`: `retirarApplePayRepetida`. Busca entre las tarjetas del correo vivas
  de la cuenta (sin usar, sin cerrar, dentro de sus 5 minutos) las que casan con el pago con la regla fuerte de siempre
  (`esMismoPago`). Solo actúa si casa exactamente una y ningún otro pago vivo de la cuenta casa con ese correo; si no,
  devuelve `duda` o `sin_pareja` y no toca nada. Exige además la tarjeta de Apple Pay viva: token guardado, sin cerrar ni
  confirmar y dentro de sus 5 minutos desde el pago. Reclama el pago (`cerrado_en`, uno a uno; no `confirmado_en`, que haría preparar otro aviso con los datos del correo) y manda
  un `end` sin contenido, que iOS retira en el acto. Si el push no sale por algo pasajero, desmarca el pago y todo queda
  como antes; un token muerto se olvida. Con `LIVEACTIVITY_CORREO` apagada no lee D1. Nunca lanza ni loguea importe,
  comercio ni token.
- `gateway/src/mail/applepay-pendiente.ts`: la ruta `POST /mail/applepay-pendiente` la llama cuando el cuerpo trae el
  token de la tarjeta y el pago quedó registrado, antes de `cierrePorPushListo`. Si se retiró, la respuesta dice
  `cierre_por_push: false`, porque el pago ya está cerrado.
- La tarjeta del correo no se toca: ni su `vence_en`, ni su aviso, ni su cierre del cron.

## Pruebas

`gateway/test/liveactivity-applepay-tardio/retira.test.ts`, 15 casos: la ruta con la guard real retira la de Apple Pay
con un solo `end` y deja la del correo idéntica; a los 5 minutos del correo su aviso sale una vez y el cron de Apple Pay
no manda otro cierre; sin token, sin tarjeta del correo, con dos correos o con otro pago que casa, nada; importe o últimos
4 distintos, tarjeta del correo usada o vencida, tarjeta de Apple Pay vencida o ya confirmada, nada; push pasajero,
desmarcado; token muerto, olvidado; un segundo intento no repite el `end`; bandera apagada, ni una lectura. Dos mutantes
medidos: sin la guarda de duda caen los dos casos de duda; sin la llamada en la ruta caen los dos de la ruta. Suite del
gateway entera en verde.

## Qué queda fuera

- **El despliegue del Gateway a producción queda aparte, después del merge.** Esta sesión no desplegó nada.
- La notificación que el teléfono programa para la tarjeta de Apple Pay la gestiona la app (decisión 3B, pieza de la app):
  este cambio solo retira la tarjeta.
