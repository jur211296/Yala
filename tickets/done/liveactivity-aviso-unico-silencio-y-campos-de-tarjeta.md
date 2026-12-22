---
id: liveactivity-aviso-unico-silencio-y-campos-de-tarjeta
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-666, YAL-660
source: "encargo 2026-12-21-tanda-gateway-liveactivity-silencio-y-cuenta-2026-12-21"
---

# Servidor: el aviso único respeta el silencio, y la tarjeta trae su cuenta regresiva y la marca de unida

## Qué cambia para quien usa Yala (cuando se despliegue el servidor)

- Pagas con Apple Pay de noche y llega el correo del banco: el aviso ya no suena. Queda en el Centro de Notificaciones.
- La tarjeta del correo del banco dice «Se va en m:ss».
- La tarjeta de Apple Pay que el correo completó dice que el banco lo confirmó, con «Apple Pay + correo».

## Qué se hizo

- `gateway/src/mail/liveactivityCorreo/tarjeta.ts`: al mandar la notificación única mira si todos los teléfonos de la
  cuenta están en silencio a esa hora, y entonces la manda con `callado`.
- `gateway/src/mail/notify.ts`: el cuerpo de la notificación única ignoraba `callado`. El tipo lo admitía, el cuerpo no.
- `gateway/src/mail/liveactivityCorreo/contrato.ts`: `seVaEn` en los atributos, el mismo instante que `stale-date`.
- `gateway/src/mail/liveactivity.ts`: `unida: true` en `estadoApplePayCompletado`.

## Decisiones

- **Con varios teléfonos, calla solo si todos están en silencio.** El aviso va igual a todos y el servidor no sabe qué
  token de aviso es de qué teléfono. Uno que no mandó su horario cuenta como despierto.
- **Cuenta la hora en que sale el aviso**, no la del pago.

## Pruebas

Suite del gateway y `typecheck` en verde. Cinco mutantes, uno por cambio, tumban al menos una prueba cada uno.

## Queda fuera

- El despliegue del gateway lo hace Dan. Hasta entonces todo sigue como hoy.
- Mirarlo en el iPhone 14 después del despliegue.
