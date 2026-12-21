---
id: liveactivity-app-applepay-completa-tarjeta-correo
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-646
source: "encargo 2026-12-21-liveactivity-app-applepay-completa-tarjeta-correo (pieza de unión de la auditoría de Live Activities, YAL-625; decisiones 1B y 2A de Jürgen, t2493u)"
---

# Apple Pay no abre otra tarjeta si ya hay una del correo del mismo gasto

Sale del caso Granja Azul de la auditoría de Live Activities y notificaciones (`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`). El correo del BCP llegaba en el mismo minuto que el pago con Apple Pay, o antes, y el atajo de Apple Pay abría su propia tarjeta sin mirar la del correo: dos tarjetas y, a los 5 minutos, dos notificaciones del mismo gasto.

## Qué cambia para quien usa Yala

Si la tarjeta del correo de un gasto ya está en la pantalla bloqueada y llega el pago con Apple Pay del mismo gasto, no aparece una segunda tarjeta. La del correo se completa: sigue enseñando el monto, el comercio con su nombre limpio y la cuenta y la categoría que leyó el correo, suma la etiqueta «Apple Pay» y deja un solo botón, «Aprobar en Yala», que abre ese gasto en la Bandeja. Se va a los 5 minutos de haberse abierto la del correo, no a los 5 minutos del pago. Si nadie la toca, sale una sola notificación, la del correo.

Si no hay tarjeta del correo, o no está claro que sea el mismo gasto, Apple Pay abre su tarjeta como siempre.

## Qué se hizo

- **El atajo de Apple Pay mira primero la tarjeta del correo** (`QuickExpenseIntent`). Va después de arrancar el registro del pago en el servidor, que no cambia, y antes del aviso de «ya está unido» y de abrir la tarjeta de Apple Pay. Si completa la del correo, no abre tarjeta ni programa la notificación de respaldo.
- **Qué tarjeta es la pareja** (`UnionApplePayCorreo.tarjetaDelCorreo`, en `LiveActivities24Correo.swift`): la regla de gemelas de la pieza P3, con el pago nuevo como candidato y las tarjetas de Apple Pay que ya están en pantalla. El pago acaba de entrar en la cola y todavía no tiene borrador, así que no hay borrador compartido que mirar: decide la regla fuerte (mismo importe, la misma moneda dicha en las dos y comercio parecido), uno a uno. Si otra tarjeta de Apple Pay casa con el mismo correo, o hay dos correos iguales, hay duda y el pago abre la suya.
- **Una tarjeta del correo completa a un solo pago.** Se apunta en el App Group durante una hora; un segundo pago igual abre su propia tarjeta. Al borrar la cuenta se borra el apunte.
- **Los 5 minutos no se reinician.** La tarjeta se cambia conservando su hora de retiro; no pasa por `LiveActivities24Gestor.actualizar`, que la reinicia.
- **Solo cuenta una tarjeta del correo viva**: activa, sin resultado y antes de su hora de retiro.
- **Sin textos nuevos.** «Aprobar en Yala» es el botón que ya existe (`boton.completar`) y «Apple Pay» es el nombre de la marca.

## Pruebas

- `YalaTests/LiveActivityUnionApplePay/UnionApplePayCorreoTests`: la pareja (Granja Azul, sin correo, otro gasto, sin importe o sin moneda, dos correos iguales, otra tarjeta de Apple Pay que casa, una tarjeta del correo ya completada), lo que enseña la tarjeta completada, la hora de retiro conservada, cuándo cuenta una tarjeta como viva, la caducidad del apunte y el orden del atajo (registro → completar → aviso de unión → abrir la suya).

## Qué quedó fuera

- **La notificación lleva solo los datos del correo.** La manda el servidor al vencer la tarjeta del correo; juntar en ella los datos de Apple Pay (decisión 3B) exige tocar el gateway, que este encargo deja fuera. El correo ya trae la cuenta, la categoría y el nombre limpio, que es lo que más pesa.
- **El caso contrario** (Apple Pay primero y el correo después, que completa la tarjeta de Apple Pay) lo decide el servidor y no se toca aquí.

## QA en el iPhone

Tarjeta real en la pantalla bloqueada; el simulador no recibe el push que abre la tarjeta del correo.

1. En el iPhone 14 de pruebas con Yala Dev, con el reenvío del banco activo y las Live Activities encendidas, paga con Apple Pay en un comercio cuyo correo del banco llegue rápido, o espera primero a que salga la tarjeta del correo de un gasto y después corre el atajo de Apple Pay de ese mismo gasto.
2. Comprueba que en la pantalla bloqueada hay una sola tarjeta, la del correo, con la etiqueta «Apple Pay» y un único botón «Aprobar en Yala».
3. Sin tocarla, comprueba que se va a los 5 minutos de haberse abierto la del correo y que sale una sola notificación.
4. Repite tocando «Aprobar en Yala»: abre el gasto en la Bandeja y no sale ninguna notificación.
