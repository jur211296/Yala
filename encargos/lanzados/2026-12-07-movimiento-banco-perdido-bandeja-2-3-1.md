Yala
# El movimiento del banco avisado por notificación nunca llega a la Bandeja: rastrearlo de punta a punta y arreglarlo (2.3.1)
---
toca: Yala/App/Views/Inbox/BandejaDesdeNotificacion/, Yala/App/Views/Inbox/InboxView.swift, Yala/App/Logic/AvisoBancoPush/, Yala/App/Logic/BankEmailDraftLogic.swift, Yala/Services/NotificationService.swift, Yala/App/AppBootstrapper.swift, Yala/Services/CloudSync/CloudSyncRuntime.swift, gateway/, YalaTests/BandejaDesdeNotificacion/, YalaTests/MovimientoBancoPerdido/, YalaUITests/BandejaDesdeNotificacion/, qa/coverage/bank-email-forwarding.json, capturas/2026-12-07-movimiento-banco-perdido/, tickets/backlog/2026-12-07-movimiento-banco-perdido-bandeja.md, tickets/done/2026-12-07-movimiento-banco-perdido-bandeja.md
esfuerzo: high
cierre: cierra-sola
card: tablero-el-movimiento-del-banco-avisado-por-noti-quf0
---

Pedido de Jürgen (7-dic, 12:58 Lima): arreglar esto **antes del barrido final** de 2.3.1. Va delante de `Yala/barrido-qa-2-3-1-final`, y el TestFlight definitivo espera a este PR.

## Qué vivió Jürgen (7-dic, ~12:50 Lima, build 4 de 2.3.1 en TestFlight, su teléfono personal)
Le llegó el correo del banco de un gasto de **10,68 USD** (lo ve en su correo) y la notificación de Yala. Tocó la notificación: se abrió la Bandeja con «Buscando el movimiento del banco…». Esperó y no apareció nada. Salió y volvió a entrar: el aviso ya no estaba y tampoco el movimiento. Cerró la app por completo y la abrió: nada. El movimiento se perdió.

El arreglo anterior (PR #1356, card «La Bandeja no muestra el movimiento del banco al abrirla desde la notificación hasta reiniciar la app», mergeado el 6-dic y dentro del build 4) solo agregó la búsqueda de ~30 s y el aviso. Supuso tres causas sin medirlas en el teléfono. Hoy quedó claro que el borrador **no llega nunca** a ese teléfono, o llega y no se muestra, o se descarta.

## Qué se pide
1. **Rastrear ese correo de punta a punta, solo leyendo**: que llegó al buzón, qué hizo el gateway (parseo, cola, push enviado, a qué teléfonos, quién confirmó la cola y si la vació), si el borrador se creó en algún teléfono y si se subió a la nube. Usa los registros del gateway y de la cola que puedas leer sin tocar nada en producción. Busca por fecha y hora y por monto (7-dic, 10,68 USD), no por datos personales. **No leas ni copies el contenido del correo más allá de lo necesario para identificarlo**, y nada del correo va al PR, a los tickets ni a los registros.
2. **Encontrar dónde se pierde**, con evidencia (línea del registro, estado de la cola, código). Mira en especial: que un teléfono confirme la cola y el gateway la vacíe sin que el borrador llegue a la nube (por ejemplo, el iPhone 14 de QA o un teléfono viejo con la misma cuenta que lo trae y no lo sube, o que lo descarta); un parseo que falle con ese formato o con USD; un borrador que se cree pero que la Bandeja filtre (moneda, cuenta, duplicado, fecha); que la búsqueda se rinda y lo que llegue después no se muestre.
3. **Arreglarlo en la causa raíz**, de modo que un movimiento avisado por notificación **siempre** termine en la Bandeja. Si no llega, la app debe decir con claridad que no llegó, sin borrar el aviso en silencio. Si el arreglo pide un cambio en el gateway, va en el PR, pero **el despliegue lo hace Dan, nunca la sesión**: déjalo anotado en el cierre como pendiente de despliegue y di si la app sola ya resuelve el caso mientras tanto.
4. **Recuperar el movimiento de hoy** si sigue en algún lado (cola, nube): explica en el cierre cómo aparecería en el teléfono de Jürgen. No lo inyectes a mano en su cuenta.
5. **Pruebas**: prueba de unidad o de interfaz que reproduzca el camino exacto en que se perdió (con el mutante que la haga caer sin el arreglo) en `YalaTests/MovimientoBancoPerdido/` o en las carpetas de `BandejaDesdeNotificacion/`. Verifica también el caso de dos teléfonos con la misma cuenta.
6. Si hace falta un texto nuevo, usa uno que ya exista. Si no alcanza, avisa con `BLOQUEANTE:`: los textos no están en el `toca:`.

## Reglas de datos y dispositivos
- El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) **no se usa nunca**.
- iPhone 14 de QA (cuenta real de Google con TestFlight): no modifiques ni borres datos existentes. Datos de prueba solo como `PRUEBA-…`, borrados antes de cerrar y listados en el cierre. Nada en Compartido ni grupos. No cierres sesión, no fuerces restauración y no desinstales ni reinstales TestFlight. **No actualices TestFlight.** Candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`.
- En Yala Dev, solo cuentas de staging (`test@yala-app.pe`). No pidas la contraseña de staging y no la busques.
- Tienes permiso para un segundo simulador o para el iPhone 14 por DeviceMCP. Tope: 2 simuladores en la Max y 1 en la Mini.
- Ningún despliegue (CloudKit, Supabase, Worker o gateway): eso lo hace Dan.
- No te saltes pasos ni inventes accesos. Si te falta un acceso de lectura a los registros del gateway, avisa con `BLOQUEANTE:` y sigue con lo que puedas reproducir en local.

## Cierre
- Worktree propio desde `origin/2.3.1`; PR contra `2.3.1` con auto-merge, y se cierra apenas el PR queda abierto con el CI en marcha, sin esperar el verde. Commits y PR sin firma de IA.
- Ticket en `tickets/backlog/2026-12-07-movimiento-banco-perdido-bandeja.md`, que pasa a `tickets/done/` al cerrar. Card enlazada con el PR.
- Capturas de antes y después en `capturas/2026-12-07-movimiento-banco-perdido/` si el cambio se ve.
- Informe como artifact visual de Claude, en lenguaje de usuario: dónde se perdía el movimiento, qué cambia para Jürgen, si el gateway necesita despliegue y cómo verlo en el TestFlight definitivo.
- Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en semi, sin consultar: menores y reversibles)

Medido antes de decidir (solo lectura, producción): el correo de 10,68 USD llegó al gateway el 7-dic a las 12:49:20
(Lima) y dejó su «visto» en `mail_seen`; su borrador ya no está en `mail_drafts` (no caduca hasta 30 días), así que un
teléfono lo confirmó y el gateway lo borró. La cuenta tiene dos teléfonos con aviso en el KV (`ios-prod`): uno renovó su
registro a las 05:53 y el otro a las 12:51:43, dos minutos después del correo (el de Jürgen al tocar). El gateway no
guarda registros de peticiones (sin `observability`), así que no se puede leer QUÉ teléfono confirmó; el iPhone 14 tiene
el mismo build 4. La copia del store del iPhone 14 la negó el sistema y no se buscó otra vía.

1. **Dónde se pierde**: un teléfono que el aviso despierta en segundo plano trae la cola, la confirma (el gateway la
   vacía) y no llega a subir el borrador a la nube (6 s de margen, la app se suspende, o el motor de la nube no corre en
   ese arranque). El teléfono donde se toca la notificación pregunta a una cola vacía, busca 30 s y se rinde en silencio.
2. **Arreglo en la causa**: el aviso en segundo plano deja de traer la cola (`AvisoBancoPush.traeLaCola`). La trae solo
   el teléfono donde la persona mira (el toque o el primer plano), que es el que la muestra. Descartado: confirmar solo
   tras comprobar la subida (toca `BankEmailDraftService`, fuera del `toca:`, y la señal «ya subió» no existe hoy).
   Descartado: cambiar el gateway para no borrar al confirmar (pide despliegue de Dan; la app sola lo resuelve).
3. **Dos teléfonos a la vez**: los dos crean el borrador con la misma identidad (`CorreoCompartido`) y el pull lo junta
   por ella. No hace falta código nuevo; se fija con test.
4. **Si la búsqueda se rinde**: la Bandeja deja de quitar el aviso en silencio. Sin el reloj girando, dice «Aparecerá
   aquí en cuanto llegue.» con «Reintentar», y lo quita cuando el movimiento llega por cualquier vía. Textos que ya
   existen (`inbox.bankSearch.message`, `action.retry`); un texto más explícito («No llegó…») pediría uno nuevo, fuera
   del `toca:`, y se deja como propuesta, no como bloqueo.
5. **Recuperar el de hoy**: no está en la cola. Si vive en el otro teléfono sin subir, abrir Yala ahí lo sube y llega al
   de Jürgen por la nube. No se inyecta nada a mano.
6. **Gateway**: sin cambios ni despliegue.
