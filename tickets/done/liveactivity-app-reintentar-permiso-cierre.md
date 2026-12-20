---
id: liveactivity-app-reintentar-permiso-cierre
status: done
area: "live-activities"
created: 2026-12-20
updated: 2026-12-20
card: YAL-634
source: "encargo 2026-12-20-liveactivity-app-reintentar-permiso-cierre (pieza P5 de la auditoría de Live Activities, YAL-625; Jürgen, t2488u)"
---

# App: guardar y reintentar el permiso de cierre de la tarjeta del correo

Sale de los hallazgos H1 y H12 de la auditoría de Live Activities y notificaciones (`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`). En producción, 0 de 12 tarjetas del correo tenían su permiso de cierre: Yala lo mandaba una sola vez y, si fallaba, el servidor ya no podía cerrar la tarjeta, que se quedaba en pantalla hasta 8 h.

## Qué cambia para quien usa Yala

Si Yala no logra mandar el permiso de cierre (por ejemplo, con el iPhone bloqueado), ya no se pierde. Queda guardado y Yala lo vuelve a mandar en cuanto puede: al desbloquear el teléfono, al volver a abrir Yala o con el siguiente token. Así el servidor puede cerrar la tarjeta a tiempo.

## Qué se hizo

- `Yala/App/Logic/LiveActivities24/LiveActivities24Correo.swift`:
  - `PermisosCierreCorreo`, un almacén en el App Group con lo pendiente (borrador → token, sandbox y hora) y lo ya enviado (solo un resumen SHA-256 del token, nunca el token en claro).
  - `seguir` ya no manda el token directo: pasa por `mandarPermisoCierre`. Ese método guarda el token antes de enviarlo, para que sobreviva aunque iOS cierre Yala a mitad. Después llama a `reintentarPermisosCierre`.
  - `reintentarPermisosCierre` descarta lo que tiene más de 24 h y lo de tarjetas que ya terminaron. Lo demás lo manda y lo quita solo si el servidor contesta `ok: true` y el token guardado sigue siendo el enviado. Un conjunto en memoria impide dos envíos a la vez del mismo borrador. Si mientras salía llegó un token nuevo, también lo manda.
  - Cuándo se reintenta: al arrancar (`escuchar()`), al volver a primer plano (`didBecomeActive`), al desbloquear (`protectedDataDidBecomeAvailable`) y con cada token nuevo. Todo vive dentro del mismo fichero, porque el `toca:` no incluía `AppBootstrapper`.
  - Si la sesión no permite hablar con el servidor, el token se guarda y no se manda. Antes, en ese caso, el token se perdía.
  - `borrarTodo` (al irse la cuenta) borra también lo pendiente y lo enviado.
- `YalaTests/LiveActivityReintentoPermiso/PermisoCierreReintentoTests.swift`: 14 casos. Cubren que un envío fallido queda guardado (también si el servidor contesta que no), que sobrevive a un relanzamiento, que un reintento con éxito lo quita y ya no lo repite, que un envío correcto no deja nada pendiente y que el mismo token no se reenvía. Cubren también los descartes (pasadas 24 h, tarjeta terminada), el caso sin permiso para hablar con el servidor, el reemplazo por un token nuevo, dos reintentos a la vez, el borrado y que el token no se guarda en claro. Se probó un mutante sin el candado de envíos en curso y la prueba de concurrencia lo pone en rojo.

## Qué quedó fuera

- El servidor y el sello de App Attest (decisión 6 de YAL-625). Esta pieza solo guarda y reintenta desde la app.
- Si con el iPhone bloqueado iOS no le da a Yala tiempo de volver a intentarlo, el reintento espera al desbloqueo o al siguiente arranque. Para entonces la tarjeta puede haber durado más de 5 minutos. Eso solo se arregla del lado del servidor (decisión 6).

## QA en el dispositivo

Opcional y no bloquea. En el iPhone 14 con Yala Dev, con el correo del banco conectado:

1. Bloquea el teléfono y reenvía un correo de gasto a la dirección de Yala.
2. Espera a que salga la tarjeta en la pantalla bloqueada.
3. Desbloquea. En staging, la fila de la tarjeta debería tener ahora su token de actividad, y el servidor debería poder cerrarla a los 5 minutos.
