---
id: liveactivity-servidor-observabilidad-cierre
status: done
area: "gateway, live-activities"
created: 2026-12-20
updated: 2026-12-20
card: YAL-633
source: "auditoría de Live Activities y notificaciones (YAL-625), hallazgo H1, pieza P4 de YAL-628"
---

# El reloj de cierre ya no cuenta como cerrada una tarjeta del correo sin permiso de cierre

## Qué pasaba

Para retirar la tarjeta del gasto del correo, el servidor necesita el permiso de cierre de esa tarjeta: el token de push que manda el iPhone al abrirla. En producción no llegó ninguno (0 de 12 tarjetas en 24 h, auditoría YAL-625). A los 5 minutos el cron `cerrarTarjetasCorreoVencidas` no tenía a quién mandar el cierre, pero sumaba la tarjeta en `cerradas`. El registro decía «cerradas» mientras las tarjetas seguían en pantalla.

## Qué cambió

- `gateway/src/mail/liveactivityCorreo/tarjeta.ts`: una tarjeta vencida sin ningún token de cierre ya no suma en `cerradas`. Suma en un contador nuevo, `sinPermiso`, que sale en el resumen y en la línea `[correo-tarjeta] cron cerradas=… sinPermiso=… avisos=… reintentar=…`.
- La fila sigue quedando reclamada como antes. Si el token llega tarde, `registrarActividad` retira la tarjeta en el acto, igual que hoy.
- Una tarjeta con permiso que se cierra de verdad sigue contando en `cerradas`. El aviso de respaldo a los 5 minutos sale igual en los dos casos.
- Sin migración ni cambio de esquema. El registro no lleva importes, comercios ni tokens.

## Pruebas

- `gateway/test/liveactivity-correo.test.ts`: caso nuevo para la vencida sin permiso (no suma en `cerradas`, suma en `sinPermiso`, el aviso sale con el mismo token, cuerpo y categoría, la línea de registro exacta, nada se cuenta dos veces). En el mismo cron, una con permiso cuenta como cerrada y otra sin permiso como `sinPermiso`. Se actualizaron los resúmenes esperados de los casos existentes. El de «sin ningún teléfono a quien avisar» pasa de `cerradas: 1` a `sinPermiso: 1`: esa tarjeta tampoco tenía token.
- Mutante: si se vuelve a sumar en `cerradas` la tarjeta sin permiso, caen 2 tests.
- `npm run typecheck` y `npm test` del gateway en verde: 1368 pasan, 94 omitidos.

## Qué queda fuera

- **No se desplegó.** El contador se verá en `wrangler tail` cuando Jürgen despliegue el gateway.
- La causa de que no llegue el token (App Attest con el iPhone bloqueado) y el resto de los hallazgos van en sus propias piezas y en las 6 decisiones de YAL-625.
