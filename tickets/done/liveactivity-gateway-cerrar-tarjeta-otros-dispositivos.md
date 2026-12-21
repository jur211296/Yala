---
id: liveactivity-gateway-cerrar-tarjeta-otros-dispositivos
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-651
source: "encargo 2026-12-21-liveactivity-gateway-cerrar-tarjeta-otros-dispositivos (caso borde H13 de la auditoría de Live Activities, YAL-625; separado de YAL-628; Jürgen, t2493u)"
---

# Servidor: usar la tarjeta del correo en un aparato la cierra en los demás

Caso borde H13 de la auditoría de Live Activities y notificaciones
(`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`). El servidor abre la tarjeta del gasto del correo
del banco en todos los aparatos de la cuenta (hasta 10). Hasta hoy, al tocar «Guardar» o «Editar» en uno, el servidor
olvidaba los permisos de cierre de todas las tarjetas sin mandar el cierre: la de los otros aparatos seguía en pantalla.

## Qué cambia para quien usa Yala

Con Yala en dos aparatos (por ejemplo, el iPhone y el iPad), llega el correo del banco y sale la tarjeta en los dos. Si
guardas o editas el gasto en uno, la tarjeta se va también del otro, al momento. No sale ningún aviso: el gasto se usó.

## Qué se hizo

- `gateway/src/mail/liveactivityCorreo/rutas.ts`: `usarTarjeta`, que sirve a `POST /mail/liveactivity/usada`
  (por ahí llegan también el uso desde la tarjeta y el aviso de uso desde la Bandeja). Marca la tarjeta como usada y manda
  un `end` con retiro inmediato a cada tarjeta guardada de ese gasto, de todos los aparatos, antes de olvidar sus tokens.
  - Incluye la del aparato que la usó: la ruta no sabe cuál es, y a una tarjeta que ya cerró él mismo el `end` no le
    hace nada. Si APNs la da por terminada (410), el token se olvida y no se reintenta.
  - Si la tarjeta ya estaba usada o su aviso ya salió, no manda nada.
- `gateway/src/mail/liveactivityCorreo/guardado.ts`:
  - `marcarUsada` ya no borra los tokens de cierre: los olvida quien manda el cierre, uno a uno.
  - Lo pasajero queda guardado y lo reintenta el cron de cada minuto, como los demás cierres, hasta 30 minutos después de
    vencer. `filasVencidas` devuelve también las tarjetas usadas a las que les queda un token, y `reclamar` deja reclamar
    el cierre de una tarjeta usada (el aviso, no). El aviso no se repite: la fila usada ya no lo tiene.
- `gateway/test/liveactivity-otros-dispositivos/cierre-al-usar.test.ts`, 7 casos: dos tokens del mismo gasto, se usa en
  uno y sale el cierre a los dos (guardar y editar); lo pasajero lo termina el cron sin aviso; el reintento acaba a los
  30 minutos; el 410 del aparato que ya la cerró se olvida; usarla dos veces o después del aviso no manda nada; y la ruta
  de punta a punta. Mutante: cerrando solo el primer token caen 3 de los 7.
- `gateway/test/liveactivity-correo.test.ts`: la prueba «usada: ni cierre ni aviso» fijaba justo lo que esta pieza
  cambia. Ahora dice «sin aviso, y la tarjeta se retira también de los otros aparatos».
- Suite entera del gateway en verde (1410 casos) y `npm run typecheck` limpio. Sin migraciones D1 ni cambios en la app.

## Lo que queda fuera

- **El despliegue del Gateway a producción queda aparte, después del merge.** Esta sesión no desplegó nada.
- **Un token de cierre que llega después de usar la tarjeta no la retira.** Si un aparato tarda en mandar su permiso de
  cierre y la tarjeta ya se usó en otro, el servidor lo rechaza (`sin_tarjeta`) y la tarjeta de ese aparato se queda
  hasta que iOS la vence. El caso normal es el contrario: el permiso llega en segundos y el uso, después.
- La cabecera de `tarjeta.ts` sigue diciendo «Si se usó: ni cierre ni aviso». No estaba en el alcance.
