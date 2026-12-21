---
id: liveactivity-gateway-dos-pagos-iguales-con-correos
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-652
source: "encargo 2026-12-21-liveactivity-gateway-dos-pagos-iguales-con-correos (caso borde H10 de la auditoría de Live Activities, YAL-625; separado de YAL-628; Jürgen, t2493u)"
---

# Servidor: dos pagos iguales con sus correos se unen uno a uno

Caso borde H10 de la auditoría de Live Activities y notificaciones
(`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`).

## Qué cambia para quien usa Yala

Pagas dos veces lo mismo seguido con Apple Pay (dos cafés iguales) y el banco manda un correo por cada pago. Cada correo
se une con su pago, el más cercano en el tiempo, y ningún pago se queda con dos correos. Si un correo llega tan a mitad
de camino entre los dos pagos que no se sabe de cuál es (menos de un minuto de diferencia), no se une con ninguno: sigue
su camino de siempre (su tarjeta o su aviso) y el gasto se ve en la Bandeja.

## Qué se hizo

- `gateway/src/mail/applepay-pendiente.ts`, `confirmarPagoApplePay`: ya era uno a uno (un pago solo se marca si nadie lo
  marcó antes, y cada correo se queda con un pago). Se añade la duda: si los dos mejores candidatos quedan a menos de
  `APPLEPAY_EMPATE_LLEGADA_MS` (60 s) tanto en la distancia del emparejador como en la de llegada del correo, devuelve
  `null` sin marcar nada y deja en el log solo `[applepay] sin unir motivo=empate`.
- Más correos que pagos registrados: el correo de más no encuentra un pago sin confirmar y sigue el camino normal. No
  hizo falta código nuevo; queda fijado por test.
- La regla fuerte del emparejador (`match.ts`) y `email.ts` no cambian.

## Pruebas

`gateway/test/liveactivity-dos-pagos-iguales/uno-a-uno.test.ts`, 7 casos: dos pagos con dos correos, cada uno con el suyo
(con fecha en el correo y sin ella, y en orden cambiado); dos pagos y un solo registro, el segundo correo no se une al
pago ya confirmado y su confirmación no cambia; correo igual de cerca de dos pagos, ninguno se marca; el umbral exacto
(un minuto) ya no es duda; el correo dudoso entero por `processIncomingMail`: borrador en la cola, su tarjeta y su aviso,
sin completar ninguna de Apple Pay y sin importe ni comercio en el log. Mutante medido: sin la regla de duda caen los dos
casos de duda. Suite del gateway entera en verde (1432 casos).

## Qué queda fuera

- **El despliegue del Gateway a producción queda aparte, después del merge.** Esta sesión no desplegó nada.
- Con dos pagos y un solo registro, el segundo correo ya no se toma por gemelo del primero: desde la pieza hermana
  `liveactivity-gateway-dos-compras-iguales-por-correo` (YAL-653) dos correos de contenido distinto son dos compras, así
  que el segundo abre su tarjeta o avisa. Esta pieza no toca esa regla.
