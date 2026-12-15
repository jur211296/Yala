---
id: 2026-12-15-mascota-avisos-remitente-yala-ia
status: backlog
priority: low
area: notifications
created: 2026-12-15
updated: 2026-12-15
source: Punto 26 de las maquetas de la mascota, fuera de la pieza 4 (YAL-450). Card YAL-461 (https://linear.app/yala-pe/issue/YAL-461/avisos-de-yala-ia-con-la-cara-de-la-mascota-como-remitente-punto-26).
---
# Avisos de Yala IA con la cara de la mascota como remitente

Card: [YAL-461](https://linear.app/yala-pe/issue/YAL-461/avisos-de-yala-ia-con-la-cara-de-la-mascota-como-remitente-punto-26).
Viene de la pieza 4 de la mascota, [YAL-450](https://linear.app/yala-pe/issue/YAL-450).

## Qué pide

El punto 26 de las maquetas: que los avisos de Yala IA (un presupuesto cerca del límite, un gasto del banco) lleguen
con la cara de la Gota como remitente, como llega un mensaje de una persona.

## Por qué no entró en la pieza 4

iOS solo pone una cara de remitente en una notificación de **comunicación**. Hace falta:

1. La capacidad «Communication Notifications» en el target (entitlement nuevo, `project.pbxproj`).
2. `NSUserActivityTypes` con `INSendMessageIntent` en `Info.plist`.
3. Donar un `INSendMessageIntent` con un `INPerson` que lleve la imagen de la Gota y actualizar el contenido con
   `content.updating(from:)`, en `NotificationService` o en una extensión de servicio de notificaciones.

El encargo de la pieza 4 decía: si exige una capacidad nueva o tocar `Info.plist` o `project.pbxproj`, no se hace.

## Qué decidir

Si vale una capacidad nueva para esto. Ojo: iOS presenta estos avisos como mensajes (con «Silenciar» de la
conversación y el filtro de Concentración de mensajes), y Apple pide que sean comunicación entre personas; un aviso de
presupuesto puede no encajar en la revisión.

## Hecha cuando

Un aviso de Yala IA llega en el iPhone con la cara de la Gota como remitente, y se apaga con Ajustes › Personalización ›
Yala IA como el resto de la mascota.
