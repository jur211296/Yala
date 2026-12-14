---
id: 2026-12-14-avisos-de-grupo-con-su-tipo
status: backlog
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
