---
id: 2026-12-14-avisos-de-grupo-con-su-tipo
status: done
priority: medium
area: "inbox, groups, notifications"
created: 2026-12-14
updated: 2026-12-14
card: YAL-432
source: Hallazgo de las maquetas del chip Avisos (card YAL-430, sección «Hallazgo» de tickets/backlog/2026-12-14-bandeja-chip-avisos.md). Card YAL-432 (https://linear.app/yala-pe/issue/YAL-432/bandeja-los-avisos-de-grupo-que-piden-algo-llegan-con-su-tipo-y-no-en).
---
# Bandeja: los avisos de grupo que piden algo llegan como actividad en gris

Card: [YAL-432](https://linear.app/yala-pe/issue/YAL-432/bandeja-los-avisos-de-grupo-que-piden-algo-llegan-con-su-tipo-y-no-en). Pieza 2 de 3 del chip Avisos.

## Qué pasa hoy (medido en `origin/2.4`, 14-dic-2026)

`TipoAviso24` declara `grupoTeToca`, `grupoSolicitud` y `grupoAprobado`, con icono, color y sonido, pero ningún emisor
los manda. `GroupNotificationService` llama a `sendNotification` sin `tipo:` en sus dos envíos, y
`ClasificadorAvisos24` solo reconoce por el texto la deuda y el presupuesto de grupo: el resto de `groups/…` cae a
`grupoActividad`. Así, «Pia agregó 'sip' — te toca S/ 510.00», «Martín quiere unirse a Depa» y «Ya estás en «X»» se
guardan en gris, en «Para tu registro», y además **no suenan** (`grupoActividad.suena == false`).

## Hecho cuando

Los tres se guardan con su tipo, con pruebas en verde; la actividad sin pedido, la deuda y el presupuesto de grupo no
cambian.

## Resolución (2026-12-14)

Los dos envíos de `GroupNotificationService` pasan `tipo:` a `NotificationService.sendNotification`, que lo escribe en
el `userInfo`; lo decide `GroupNoticeTypeLogic` (pura, en el mismo fichero). `ClasificadorAvisos24` no se tocó: con
`tipo:` no se consulta, y al releer de iOS ya respeta el `tipo` del `userInfo`.

| Aviso | Tipo |
|---|---|
| Gasto nuevo o editado con tu parte > 0 | `grupoTeToca` |
| Solicitud para unirse (al admin) | `grupoSolicitud` |
| «Ya estás en «X»» | `grupoAprobado` |
| «N novedades», «X se unió», «X te pagó», gasto sin parte tuya | `grupoActividad` (sin cambio) |

**Decidido sin consultar** (Jürgen pidió decidirlo con lo recomendado, 14-dic 09:05 Lima):

- El tipo lo dice el emisor, como el resto de 2.4; reconocerlo por el texto en 16 idiomas sería frágil.
- «Te toca» solo con tu parte > 0. Hoy un gasto sin parte tuya ni se avisa (`expenseDecision`).
- «N novedades para revisar» sigue como actividad aunque dentro venga una solicitud o un gasto que te toca: el texto no
  lo dice. Queda en [YAL-435](https://linear.app/yala-pe/issue/YAL-435/grupos-una-solicitud-para-unirse-que-llega-junto-a-otro-cambio-se).
- «X te pagó» sigue como actividad: no era de los tres. Queda en
  [YAL-434](https://linear.app/yala-pe/issue/YAL-434/bandeja-el-aviso-x-te-pago-de-un-grupo-se-guarda-como-actividad-en).

Efecto además del color: los tres suenan (`TipoAviso24.suena`); antes, como actividad, no sonaban. Frecuencia y
destinatarios sin cambio.

**Pruebas:** `YalaTests/Avisos24/AvisosDeGrupo/AvisosDeGrupoConTipoTests` (10 casos: los tres con su tipo, el «antes»
sin tipo, el tipo del `userInfo` al releer, la actividad sin pedido, deuda y presupuesto de grupo sin cambio, y dos
source-scan del cableado). Mutante: quitar el `tipo:` y cruzar `.pendingMember` con `.newMember` pone en rojo los dos
source-scan. **Capturas** antes y después, claro y oscuro: `capturas/2026-12-14-avisos-de-grupo-con-su-tipo/` y
https://claude.ai/artifact/7ZVzj4idwdoTf2WYrfL9Md. Device-QA: no hace falta; el envío real lo cubre el cableado y la
Bandeja pinta lo que se guarda.
