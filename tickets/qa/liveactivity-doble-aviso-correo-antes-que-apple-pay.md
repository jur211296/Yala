---
id: liveactivity-doble-aviso-correo-antes-que-apple-pay
status: qa
area: "live-activities"
created: 2026-12-24
updated: 2026-12-24
card: YAL-661
source: "encargo 2026-12-24-doble-aviso-correo-antes-que-apple-pay (Jürgen, 24-dic: pagó en Wong y sonaron dos avisos); continúa tickets/done/liveactivity-gateway-applepay-tardio-retira-tarjeta-correo.md"
---

# Un solo aviso cuando el correo del banco llega antes que el registro de Apple Pay

## Qué cambia para quien usa Yala

Pagas con Apple Pay y el correo del banco gana la carrera por un instante: suena un solo aviso del gasto, con los datos del correo. Antes sonaban dos seguidos.

## La causa

El servidor ya retiraba la tarjeta repetida de Apple Pay, pero el aviso del correo salía con otro identificador y el teléfono no sabía que el suyo sobraba.

## Qué se hizo

- **Servidor** (`gateway/src/mail/liveactivityCorreo/tarjeta.ts`): al retirar la tarjeta de Apple Pay, el aviso del correo queda apuntado con el identificador del aviso del teléfono (`aviso_unico`). Sale a su hora de siempre, y también si la app ya se llevó el correo de la cola.
- **Ruta** (`gateway/src/mail/applepay-pendiente.ts`): contesta `retirada_por_correo: true` en la llamada que retira y en las rotaciones del token. En los demás casos el campo no va.
- **App**: con esa respuesta, el aviso del teléfono se aplaza a 10 minutos de abrirse la tarjeta (antes, 5). No se cancela a propósito: la extensión solo deja sonar el del correo si es ella quien cancela el del teléfono. Si el correo no llega, suena el del teléfono.
- Pruebas: `gateway/test/doble-aviso-correo-antes-applepay/` y `YalaTests/DobleAvisoCorreoAntesApplePay/`.

## Lo que se acepta

- Si el aviso del correo tarda más de 10 minutos, suena el del teléfono y el del correo lo reemplaza sin sonar.
- Si la respuesta del servidor se pierde (el intent espera 2,5 s), el aviso del teléfono sigue a los 5 minutos y el del correo lo reemplaza: suena uno igual.
- Este aviso no trae los botones de aprobar al mantenerlo pulsado: es la notificación única (decisión 1B), que se aprueba en Yala.

## QA en el iPhone

Hace falta el servidor desplegado, un build con este cambio, el correo del banco configurado y la nube activa. El simulador no recibe el correo ni el pago real.

1. Paga con Apple Pay y no toques ninguna tarjeta ni aviso.
2. Si quedan dos tarjetas o queda solo la del correo, espera 10 minutos con el iPhone bloqueado.
3. **Bien:** suena una vez, a los 5 o 6 minutos, con el nombre limpio del comercio, y en el Centro de notificaciones hay un solo aviso. **Mal:** suenan dos, no suena ninguno o quedan dos avisos.

El orden depende del banco: si llega primero Apple Pay, es el caso de siempre y también suena uno.
