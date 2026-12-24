---
id: liveactivity-app-sin-attest-bloqueado
status: qa
area: "live-activities"
created: 2026-12-22
updated: 2026-12-22
card: YAL-714
source: "encargo 2026-12-22-liveactivity-app-sin-attest-bloqueado (Jürgen, 22-dic); lado app de la decisión 6C, cuyo lado servidor es tickets/done/liveactivity-gateway-inicio-y-applepay-solo-sesion.md"
---

# App: con el iPhone bloqueado no se pide App Attest en las rutas que van solo con la sesión

## Qué cambia para quien usa Yala

Pagas con Apple Pay con el iPhone bloqueado y llega el correo del banco del mismo pago: queda una sola tarjeta en la pantalla bloqueada, no dos.

## La causa

El gateway aceptaba esas rutas solo con la sesión desde el 21-dic, pero la app seguía pidiendo el token de App Attest antes de cada envío. Con el teléfono bloqueado esa llave no se lee, pedirla arranca un registro nuevo y vencía el tope de 2,5 s: el aviso del pago no salía del teléfono, y el servidor abría otra tarjeta al llegar el correo.

## Qué se hizo

- `Yala/Services/BankEmail/BankEmailClient.swift`: `send` tiene `includeAttest` (por defecto `true`). Con `false` no llama a `attestProvider()` ni pone la cabecera. Van así el registro del pago, el token de la tarjeta de Apple Pay (`/mail/applepay-pendiente`) y los dos tokens de la tarjeta del correo (`inicio-token`, `actividad-token`).
- `usada`, `address`, `drafts`, `ack` y `context` siguen pidiendo y mandando App Attest.
- `YalaTests/LiveActivitySinAttestBloqueado/`: las 4 llamadas sin App Attest, las 5 con él, y un App Attest colgado que no frena el envío.
- Tres casos viejos fijaban lo contrario y se ajustaron: dos en `ApplePayPendienteServidorTests` y uno en `LiveActivities24PushTokenTests`.
- `.claude/rules/gateway-attest.md`: relajar una guard en el gateway obliga a mirar también su cliente.

## QA en el iPhone

El simulador no reproduce la llave ilegible con el teléfono bloqueado ni un pago real. Hace falta un build con este cambio, el correo del banco configurado y la nube activa.

1. Cierra Yala del todo y bloquea el iPhone unos minutos.
2. Paga con Apple Pay sin desbloquear para abrir Yala.
3. Espera el correo del banco de ese pago, con el teléfono todavía bloqueado.
4. **Bien:** hay una sola tarjeta de ese gasto. **Mal:** aparecen dos.
