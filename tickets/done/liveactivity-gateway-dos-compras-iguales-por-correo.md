---
id: liveactivity-gateway-dos-compras-iguales-por-correo
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-653
source: "encargo 2026-12-21-liveactivity-gateway-dos-compras-iguales-por-correo (caso borde H11 de la auditoría de Live Activities, YAL-625; separado de YAL-628; Jürgen, t2493u)"
---

# Servidor: dos compras reales iguales por correo en 10 minutos avisan las dos

Caso borde H11 de la auditoría de Live Activities y notificaciones
(`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`).

## Qué cambia para quien usa Yala

Si compras dos veces lo mismo en el mismo sitio en menos de 10 minutos (dos cafés de S/ 12.50, uno tras otro) y solo te
llega el correo del banco, ahora Yala te avisa de las dos compras. Hasta hoy la segunda se tomaba por el mismo correo
repetido y no avisaba, aunque sí llegaba a la Bandeja.

El correo repetido de verdad sigue avisando una sola vez:

- el mismo correo otra vez, con el mismo Message-ID: ni se vuelve a leer (como antes);
- el mismo correo con otro Message-ID pero el mismo remitente, asunto y cuerpo (un reenvío doble, el banco que lo manda
  dos veces): entra a la Bandeja y no avisa.

## Cómo lo distingue

- Al leer el correo, el servidor guarda en el borrador la **huella SHA-256 del contenido** (remitente + asunto + cuerpo),
  `content_hash`. Nunca el texto. El banco escribe en cada aviso la hora o el número de operación, así que dos compras
  reales dan huellas distintas y el mismo correo reenviado, la misma.
- `hasRecentTwinDraft` (`gateway/src/mail/notify.ts`) solo calla el aviso si, además de la misma huella de movimiento
  (tipo, importe, moneda, comercio y día) en 10 min, el contenido del correo es el mismo.
- Lo encolado antes del cambio no trae huella: sigue contando como gemelo, como antes. Solo afecta a los 10 min
  posteriores al despliegue.
- El `apns-collapse-id` del aviso incluye la huella del contenido: así la segunda compra no reemplaza a la primera en el
  centro de notificaciones. El mismo aviso a dos tokens del mismo teléfono sigue dando el mismo id.
- La app no cambia: decodifica el borrador con sus claves y deja pasar el campo nuevo.

## El precio, a sabiendas

Si un banco manda **dos correos de redacción distinta por el mismo pago** (por ejemplo, «consumo aprobado» y «cargo en tu
cuenta»), ahora avisan los dos; antes avisaba uno. No está medido que algún banco lo haga: la causa del doble aviso del
12-dic quedó inferida, no medida (`tickets/done/2026-12-12-apple-pay-banco-sin-doble-aviso.md`). Los dos siguen llegando
a la Bandeja, que los une. Si se pagó con Apple Pay y la app registró el pago, el primer correo casa con él y calla; el
segundo, de otra redacción, avisaría. Es la definición del encargo: dos correos distintos del mismo importe y comercio
son dos compras.

## Pruebas

- `gateway/test/liveactivity-compras-iguales/compras-iguales.test.ts` (9): dos compras distintas avisan las dos; el
  reenvío con otro Message-ID no avisa; el mismo Message-ID no crea borrador; compra + repetido + compra + repetido = dos
  avisos; lo viejo sin huella sigue siendo gemelo; collapse-id distinto por compra; el borrador no guarda el texto.
- Mutante: quitando la condición nueva de `hasRecentTwinDraft` caen 3 de los 9.
- `gateway/test/mail.test.ts`: el borrador esperado ahora lleva `content_hash` (exigido como hex de 64), una línea.
- Suite del gateway entera: 1412 en verde, `tsc --noEmit` limpio.

## Despliegue

**El despliegue del Gateway a producción queda aparte, después del merge, y no lo hizo esta sesión.** Sin migración D1,
sin cambios en `wrangler.toml` ni en la app.
