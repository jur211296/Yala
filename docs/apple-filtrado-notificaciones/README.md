# Pedir a Apple el permiso de filtrar notificaciones

**Qué es:** el permiso `com.apple.developer.usernotifications.filtering`. Con él, la extensión de notificaciones de Yala
(`YalaNotificacionSinDuplicar`) puede **esconder** un aviso en vez de solo cambiarle el texto. Apple lo aprueba caso por
caso; sin él, Yala ya funciona: el segundo aviso de un mismo gasto dice «ya está unido» en vez de repetir «tienes un
gasto».

**Para qué lo queremos:** cuando el mismo pago llega por Apple Pay y por el correo del banco, la persona recibe dos
avisos del mismo gasto. Con el permiso, el segundo no se enseña.

**Qué NO cambia este documento:** nada del código ni de los entitlements de producción. Si Apple lo aprueba, activarlo
es otro paso (abajo, «Después de la aprobación»).

## Pasos para Jürgen

1. Entra en <https://developer.apple.com/contact/request/notification-service> con la cuenta del equipo de Yala
   (Team ID `3WKFFVD66J`). Si el enlace cambió, busca en developer.apple.com «Notification Service Extension filtering
   entitlement request».
2. En el formulario:
   - **App name:** Yala
   - **Bundle ID of the app:** `com.jurgenschmidt.yala`
   - **Bundle ID of the Notification Service Extension:** `com.jurgenschmidt.yala.NotificacionSinDuplicar`
   - **App Store URL:** el de la ficha de Yala en la App Store.
   - **Explanation:** pega el texto de la sección siguiente, tal cual.
3. Envía. Apple contesta por correo a la cuenta del equipo; suele tardar de días a semanas.
4. Guarda la respuesta en este directorio (`respuesta-apple.md`, sin datos personales) y avisa a Frank.

## Texto para Apple (en inglés)

> **What the app does.** Yala is a personal finance app. People can capture expenses automatically from three sources:
> an Apple Pay automation in the Shortcuts app, the push notification their bank sends, and the bank's email forwarded
> to a Yala address. Each capture becomes a draft in the app's Inbox for the person to review.
>
> **The problem.** The same purchase usually arrives through two or three of those sources within minutes. The app
> already merges them into a single draft on the device, but the person still receives a second Yala notification for
> an expense that is already in the Inbox. That duplicate notification is noise and makes people turn notifications off.
>
> **What we want to do with the entitlement.** Our Notification Service Extension receives the push for the bank email.
> It compares the amount, currency, date, card's last four digits and merchant with a small summary of the pending
> drafts that the app writes to its own App Group container. When the expense is already in the Inbox (a strong match,
> the same rule the app uses to merge drafts), we would like to suppress that second notification instead of showing it.
> Today, without the entitlement, we change its text to "This expense is already in your Inbox".
>
> **What we do not do.** The extension only processes Yala's own notifications. It never reads notifications from other
> apps, never reads the content of emails or messages, and never sends anything off the device: the comparison happens
> locally and the summary never leaves the App Group container. The amount and merchant travel only inside the APNs
> payload and are not stored or logged by our server. Notifications that do not match are always shown unchanged, and
> notifications about groups, reminders or errors are never filtered.
>
> **Why it matters to users.** One purchase, one notification. People keep notifications on, which is how they review
> their expenses on time.

## Después de la aprobación (no hacer antes)

1. En el portal de Apple, el App ID `com.jurgenschmidt.yala.NotificacionSinDuplicar` gana la capacidad.
2. En `YalaNotificacionSinDuplicar/YalaNotificacionSinDuplicar.entitlements` se añade
   `com.apple.developer.usernotifications.filtering` = `true` (solo la extensión; `Yala-Release.entitlements` no cambia).
3. En `YalaNotificacionSinDuplicar/NotificationService.swift`, en la rama `.unido`, se entrega un contenido vacío
   (`UNNotificationContent()`) para esconder el aviso. Con el permiso concedido iOS lo trata como «no mostrar».
4. Prueba en el iPhone de pruebas antes de subir: Apple Pay y luego el correo del mismo gasto → un solo aviso.
