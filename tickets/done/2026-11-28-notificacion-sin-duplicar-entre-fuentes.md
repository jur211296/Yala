---
id: 2026-11-28-notificacion-sin-duplicar-entre-fuentes
status: done
priority: high
area: "bandeja, notificaciones, gateway"
created: 2026-11-28
updated: 2026-12-01
source: "decisión de Jürgen del 28-nov-2026 12:35 Lima (t2048u), entra en 2.3"
qa-status: needs-testing
qa-notes: falta la prueba en el iPhone 14 con un push real del correo; en el simulador no se pudo conceder el permiso de avisos
card: tablero-notificacion-sin-duplicar-si-el-gasto-ya-y81t
---
# Notificación sin duplicar entre Apple Pay, correo y aviso del banco

Cuando el mismo consumo entra por Apple Pay y por el correo del banco, la Bandeja ya lo une en un borrador, pero llegaban
dos avisos de «tienes un gasto». Desde este lote el segundo aviso dice «También te llegó por correo el gasto de S/ 69.00 en
Benino, ya está unido.» (título «Ya está en tu Bandeja»).

## Qué se hizo

- **Extensión de notificaciones** `YalaNotificacionSinDuplicar` (target nuevo, mismo App Group, sin el permiso de filtrado):
  lee el push del correo, lo empareja con `InboxMatchLogic` (compartido sin tocar) contra un resumen de la Bandeja y, solo
  con coincidencia FUERTE, cambia el texto. Lo dudoso, lo que no calza, la misma fuente, otra moneda o un resumen ilegible
  dejan el aviso tal cual.
- **Resumen de la Bandeja en el App Group** (`ResumenBandeja`, JSON): lo escribe la app tras cada guardado y al volver a
  primer plano (`AvisosDeBandeja`). Por consumo pendiente: importe, moneda, fecha, cuenta (id), últimos 4 y comercio de cada
  fuente; nada de saldos, notas ni nombres de cuenta. Se borra en las fronteras de cuenta junto con las notificaciones
  entregadas. Medido en el simulador: tras abrir la app el archivo aparece con los pendientes de la semilla.
- **Por qué no se lee el almacén desde la extensión:** medido que vive en el App Group (`YalaModel-UITest.store` en el
  contenedor compartido del simulador), pero leerlo exige otro `ModelContainer` con los 21 modelos en otro proceso, que ya
  dejó la app vacía con los atajos de Apple Pay y Siri; y la extensión tiene ~24 MB de techo.
- **La cuenta del correo:** la extensión no ve las cuentas. El resumen lleva los últimos 4 del número de cuenta de cada
  pendiente solo si la escalera de la app (`DraftBuilder.findAccount`) los lleva a esa misma cuenta.
- **Gateway** (`notify.ts`): el push sale con `mutable-content: 1` y `yala.match` (importe, tipo, moneda, comercio, últimos 4,
  fecha), solo en el payload; sin cambios de texto, `loc-key`, `thread-id` ni enlace.
- **Segundo aviso del mismo consumo:** la extensión apunta lo que unió; otro correo igual es otro cargo y sale normal; el
  mismo correo repetido vuelve a decir «ya está unido».
- **Sentido inverso:**
  - Apple Pay avisa hoy desde el atajo («Pago de S/ X en Y por revisar · Tócalo para aprobarlo»). Ahora el atajo lee el mismo
    resumen y, si el pago ya está pendiente por el correo o el aviso del banco, el aviso sale con el texto de unión. Para saber
    la cuenta del pago, la app recuerda qué tarjeta de Wallet llevó a qué cuenta (`TarjetasConocidas`). Sin tarjeta recordada
    la coincidencia queda dudosa y el aviso sale como siempre.
  - El aviso del banco (`BankNoticeDraftService`) **no manda ninguna notificación de Yala** (la del banco ya está en
    pantalla): no se inventó una.
- **Textos** en `YalaNotificacionSinDuplicar/NotificacionSinDuplicar.xcstrings`, 16 idiomas, compilados en la extensión y en
  la app (el atajo); paridad con test propio.
- **Permiso de filtrado:** texto y pasos para pedirlo en `docs/apple-filtrado-notificaciones/README.md`. No se pidió ni se
  tocaron los entitlements de producción.

## Pruebas

- `YalaTests/NotificacionSinDuplicar/` (calza fuerte, dudoso, sin resumen, ilegible, misma fuente, dos avisos seguidos, otra
  moneda, sentido inverso, lectura del push igual que la app, textos en 16 idiomas, resumen que escribe la app).
- `gateway/test/notificacion-sin-duplicar.test.ts` (payload con `mutable-content`, nada guardado ni logueado).

## Guion de QA en el iPhone 14 (Yala Dev, staging)

1. Ten configurado el reenvío del correo del banco y permitidas las notificaciones de Yala Dev.
2. Pon en la cuenta de la tarjeta su número (al menos los últimos 4) si no lo tiene.
3. Paga algo con Apple Pay con esa tarjeta (el atajo deja el aviso «Pago de … por revisar»). No abras Yala.
4. Cuando llegue el correo del banco de ese pago: el aviso debe decir «Ya está en tu Bandeja · También te llegó por correo
   el gasto de … en …, ya está unido.»
5. Reenvía otro correo de un gasto distinto: debe llegar el aviso de siempre («Nuevo movimiento del banco»).
6. Abre la Bandeja: un solo borrador del pago con sus dos fuentes.

## Cierre de QA (2026-12-01)

Pasó. Evidencia: QA guiado de la 2.3 build 13 en el iPhone 14 (30-nov-2026, Jürgen tocando y Frank midiendo; `~/Claude/entregas/2026-11-30-qa-guiado-2-3-build-13/qa-guiado-2-3-build-13.md`), prueba 3: un gasto, un aviso con Apple Pay y el correo del mismo pago. Pasó.
