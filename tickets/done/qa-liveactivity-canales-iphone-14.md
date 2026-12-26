**NO PASA** todavía: la tarjeta se va sola en las 7 de 7 veces que se probó y el aviso llega, pero falta contar que sea uno solo por gasto y el caso 2 está sin probar.

---
id: qa-liveactivity-canales-iphone-14
status: done
priority: high
area: "live-activities, gateway, correo-del-banco"
created: 2026-12-25
updated: 2026-12-25
card: YAL-774
source: "Guion tickets/qa/liveactivity-canales-iphone-14.md; Jürgen, 24-dic-2026: «Quiero solucion definitiva, no parches» (t2566u)"
---

# Prueba en el iPhone 14: la tarjeta del correo se va sola por canal

## Montaje

- iPhone 14 de pruebas, iOS 27.2.1, por cable en la Mini. La sesión corrió en la Max y lo condujo a través de la Mini.
- Yala Dev 2.4 (9), compilada de `6c63b3b8e`, con la cuenta de pruebas de staging y Correos conectado.
- `yala-gateway-staging`, versión `740980e3-dd18-42cb-b669-374559861512`, la misma al empezar y al terminar. No se desplegó nada.
- `POST /v1/debug/canales` a las 18:21: `ok: true`, `quedan: 0`.
- Actividades en vivo encendidas: la app subió su permiso de inicio a las 18:30, y solo lo sube si lo están. Horas de silencio de Yala: de 22:00 a 7:00.
- Pasadas A, B y C y casos 3 y 4: Yala Dev se cerró deslizándola a las 18:31, nadie la volvió a abrir y el iPhone siguió bloqueado.
- Pasada D: Jürgen desbloqueó el iPhone a las 21:45. Yala Dev se volvió a cerrar deslizándola y el iPhone se bloqueó antes del correo.
  El modo Descanso de iOS estaba encendido.
- Los correos son inventados y se mandaron a la dirección de staging de la cuenta.

## Resultado por caso (hora de Lima, 25-dic-2026)

| Caso | Qué se hizo | Sale → se cierra | Qué pasó | Registro `[correo-tarjeta]` | Resultado |
|---|---|---|---|---|---|
| 1, pasada A | Nadie toca nada | 18:31:20 → 18:37:08 (5 min 47 s) | La tarjeta se fue. El aviso no se vio en la pantalla bloqueada | `abrir enviadas=1 de=1 silencio=0 porCanal=1` · `cron cerradas=1 sinPermiso=0 avisos=1` | Tarjeta PASA · aviso en silencio, ver abajo |
| 1, pasada B | Igual, y además se terminó el proceso de Yala que iOS había despertado | 18:38:11 → 18:44:08 (5 min 56 s) | Igual | Igual | Tarjeta PASA · aviso en silencio, ver abajo |
| 1, pasada C | Nadie toca nada | 19:01:42 → 19:07:08 (5 min 25 s) | Igual | Igual | Tarjeta PASA · aviso en silencio, ver abajo |
| 1, pasada D | Nadie toca nada, con los avisos de Yala Dev permitidos en la pantalla de bloqueo | 21:49:55 → 21:55:08 (5 min 12 s) | La tarjeta se fue y llegó un aviso de Yala Dev, agrupado por el modo Descanso. Abrir el grupo pide el código | Igual | Tarjeta PASA · aviso llega, sin contar |
| 2 | No se hizo | — | No hay un segundo iPhone de pruebas | — | Sin probar |
| 3 | Modo avión a las 18:53, con la tarjeta en pantalla | 18:52:48 → 18:58:08 en el servidor | A las 19:01 seguía en pantalla, como se esperaba. La red volvió a las 19:01:17 y la tarjeta se fue entre 7 y 12 s después, sin abrir Yala | `porCanal=1` · `cron cerradas=1 sinPermiso=0 avisos=1` | PASA |
| 4 | Dos gastos con 2 minutos de diferencia | 18:44:44 → 18:50:08 (5 min 23 s) y 18:46:46 → 18:52:08 (5 min 21 s) | Cerrar la primera no se llevó la segunda | `porCanal=1` en las dos · `cerradas=1 … canales=1` y luego `cerradas=1` sin `canales` | PASA |

Capturas: `capturas/qa-liveactivity-canales-iphone-14/`. Las filas tapadas son avisos de otras apps.

## El aviso: llega, pero este iPhone lo entregaba en silencio

A las 21:46, con el iPhone desbloqueado, se vio la causa. Yala Dev tiene permiso de notificaciones, pero en los Ajustes de iOS solo
estaba marcado «Centro de notificaciones»: ni pantalla de bloqueo, ni tiras, ni sonidos. Por eso no salía nada con el teléfono
bloqueado. En el Centro de notificaciones estaba el de la pasada C (S/ 64.10), agrupado con otros de Yala Dev, y
iOS preguntaba «¿Quieres seguir recibiendo notificaciones de la app Yala Dev?».

La primera versión de este resultado decía que probablemente faltaba el permiso. Era falso.

No se sabe por qué estaba así. La app pide el permiso normal (`NotificationService.requestPermission`), no el provisional. En
«Permisos de Yala» sale «Permitido» también cuando iOS entrega en silencio, así que esa pantalla no lo delata.

Para la pasada D se marcó «Pantalla de bloqueo» en ese iPhone, y así quedó.

## Lo que falta

1. **Contar los avisos.** El servidor mandó uno por gasto (`avisos=1` las 7 veces). En el teléfono no se llegó a contar: el grupo se
   abre con el código, y a las 22:23 el iPhone seguía bloqueado.
2. **Caso 2 sin probar**, por falta de un segundo iPhone.
3. **Queda 1 gasto de prueba** en la Bandeja de la cuenta de staging: S/ 71.80, «FERRETERIA PRUEBA SIETE». Los otros 6 se borraron.

## Lo que se aprendió

- **Cierra el canal, no la app.** iOS despertó a Yala Dev en segundo plano al abrir cada tarjeta, aunque estaba cerrada
  deslizándola. En el caso 3 Yala estaba viva y sin red, y la tarjeta se quedó: solo se fue al llegar el mensaje del canal.
- **Borrar el canal justo después del cierre no pierde el mensaje** en este caso: llegó unos 3 minutos después de borrado.
  Es una sola medida, con unos 8 minutos sin red. No hace falta el arreglo que proponía el guion.
- **La tarjeta se va aunque la persona no conteste** a «¿Permitir actividades en directo?». La pregunta quedó sin contestar en
  todas las pasadas; con el permiso ya dado no se probó.
- **Borrar un borrador de la Bandeja sí avisa al servidor:** al eliminar los 6 gastos, la app llamó 6 veces a
  `/mail/liveactivity/usada`. El guion decía que solo lo hacía «Guardar» en la tarjeta.

## Al terminar

- El registro del cron dejó de decir `canales=` a las 19:07. Tras la pasada D, `POST /v1/debug/canales` volvió a dar `quedan: 0`.
- `SELECT cierre, COUNT(*) FROM correo_tarjeta WHERE cierre IS NOT NULL GROUP BY cierre;` → `enviado`, 7. Ninguna conserva canal.
- Producción no se tocó.

## Para terminar la prueba

1. Desbloquear el iPhone 14.
2. Abrir en el Centro de notificaciones el grupo de Yala Dev y ver que hay un solo aviso por gasto.
3. Borrar de la Bandeja el gasto de S/ 71.80.
4. Si aparece un segundo iPhone de pruebas, hacer el caso 2.
