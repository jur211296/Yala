---
id: 2026-12-07-movimiento-banco-perdido-bandeja
status: done
priority: high
area: "inbox, bank-email, notifications"
created: 2026-12-07
updated: 2026-12-07
card: tablero-el-movimiento-del-banco-avisado-por-noti-quf0
source: "Jürgen, 7-dic-2026 ~12:50 (Lima), build 4, cuenta real: 10,68 USD"
---

# El movimiento del banco avisado por notificación nunca llega a la Bandeja

> Llegó la notificación de un gasto de 10,68 USD. La toqué, la Bandeja dijo «Buscando…» y no apareció nada, ni
> cerrando y abriendo la app.

## Qué se midió (solo lectura, por fecha, hora e importe; nada del correo)

1. **El gateway recibió el correo y creó el movimiento**: la tabla de correos vistos tiene una fila de las 12:49:20 (Lima).
   Borrador y «visto» se escriben en el mismo lote, así que el borrador existió.
2. **La cola ya no lo tiene**: la fila no está en `mail_drafts` y la cola caduca a los 30 días. Solo la saca el `ack` de
   un teléfono de la cuenta. Algún teléfono lo trajo y lo confirmó.
3. **La cuenta tiene dos teléfonos con aviso** (tokens en KV). El push salió a los dos.
4. **El teléfono de Jürgen no lo encontró ni en la cola ni en la nube**, tampoco tras reabrir: el que lo confirmó no lo
   subió a la nube.

Qué teléfono fue no se puede saber: el gateway no guarda registros y el token de Wrangler no tiene permiso de
Analytics. La copia del almacén del iPhone 14 por `devicectl` se denegó y no se intentó otra vía.

## Por qué se perdía

El push despierta a la app en segundo plano y `syncBankEmailFromPush` traía la cola. **Traer la cola es confirmarla**, y
el gateway borra lo confirmado. Ese teléfono tiene unos segundos antes de que iOS lo suspenda: crea el borrador en local
y puede no llegar a subirlo. Desde ahí los demás teléfonos no lo ven nunca: la cola ya está vacía y la nube no lo tiene.
La búsqueda de la Bandeja (ticket `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`) preguntaba bien, pero no
quedaba nada que encontrar. Y al rendirse a los ~30 s quitaba «Buscando…» sin decir nada.

## Qué se cambió

- **El aviso en segundo plano ya no trae la cola** (`AvisoBancoPush.traeLaCola`, guarda al principio de
  `AppBootstrapper.syncBankEmailFromPush`). El movimiento se queda en la cola hasta que lo trae el teléfono donde se toca
  el aviso o se abre la app, que es el que lo enseña. Si dos teléfonos lo traen a la vez, los dos crean el mismo borrador
  (misma identidad, `CorreoCompartido.identidad`) y la nube los junta (`EntityApplyMap.findInboxDraft(bySyncID:)`).
- **Si la búsqueda se acaba sin encontrarlo, la Bandeja lo dice**: sin la rueda, «Aparecerá aquí en cuanto llegue.» y
  «Reintentar» (`BusquedaAvisoBanco.sinLlegar` / `reintentar()`). El aviso se quita cuando ese movimiento llega por otra
  vía, con un toque nuevo o al reintentar. La petición de abrirlo sigue puesta: si llega tarde, se abre.
- **Sin cambio en el gateway**: no hace falta desplegar nada.

Descartado: confirmar la cola solo tras subir a la nube (toca código fuera del alcance y no hay señal de «subido»), y
cambiar el gateway para que no borre al confirmar (despliegue y más superficie).

## Cómo se recupera el de hoy

No se inyecta a mano. El borrador vive en el dispositivo que lo confirmó, que no es el iPhone de Jürgen (si lo fuera, la
búsqueda lo habría encontrado en local). **Abrir Yala en primer plano en los otros dispositivos con esa cuenta** (el iPad,
el iPhone 14 si tiene la cuenta real abierta) lo sube a la nube, y en un minuto llega a la Bandeja del iPhone. Si ninguno
lo tiene, el dispositivo que lo confirmó ya no conserva la app y el movimiento no se puede recuperar desde Yala: se apunta
a mano.

## Pruebas

- `YalaTests/MovimientoBancoPerdido/MovimientoBancoPerdidoTests`: el camino exacto con dos teléfonos (dos almacenes y una
  cola falsa que borra al confirmar): el despertado en segundo plano no se lo lleva y el que toca lo tiene; dos a la vez
  crean el mismo borrador; la guarda va antes de traer la cola; la Bandeja dice que no llegó, reintenta y olvida el aviso
  solo de ese movimiento.
- Mutantes, los tres en rojo (exit 65): `traeLaCola` siempre `true` (2 casos), sin la guarda en `AppBootstrapper` (1) y
  sin apuntar `sinLlegar` al rendirse (3).
- `YalaUITests/BandejaDesdeNotificacion/BandejaDesdeNotificacionUITests#test_noLlega_laBandejaLoDiceYOfreceReintentar`.
- Capturas antes y después: `capturas/2026-12-07-movimiento-banco-perdido/`.

## Prueba en el iPhone (Jürgen, cuando pueda)

1. Con dos dispositivos con Yala y sesión en la misma cuenta, deja los dos con la app cerrada.
2. Reenvía un correo del banco a tu dirección de Yala.
3. Toca la notificación en UNO de los dos. Esperado: la Bandeja dice «Buscando…» y abre el movimiento.
4. Abre Yala en el otro. Esperado: el mismo movimiento aparece una sola vez.

## Residual

Un teléfono que trae la cola en primer plano, la confirma y se cierra antes de subir sigue pudiendo dejarlo solo en local.
Ya existía y es mucho menos probable: la persona lo está mirando.
