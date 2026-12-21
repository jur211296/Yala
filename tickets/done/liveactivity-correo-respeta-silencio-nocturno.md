---
id: liveactivity-correo-respeta-silencio-nocturno
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-654
source: "encargo 2026-12-21-liveactivity-correo-respeta-silencio-nocturno (caso borde H14 de la auditoría de Live Activities, YAL-625; separado de YAL-628; Jürgen, t2493u)"
---

# Tarjeta del correo del banco: de noche no se abre y el aviso sale en silencio

Caso borde H14 de la auditoría de Live Activities y notificaciones
(`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`). De noche (silencio de 22:00 a 7:00 de fábrica)
la tarjeta de Apple Pay no se abre, pero la del correo del banco la abría el servidor, que no conocía el silencio del
teléfono.

## Qué cambia para quien usa Yala

Si llega el correo del banco de un gasto mientras tu iPhone está en sus horas de silencio, ya no aparece la tarjeta en la
pantalla bloqueada. Llega el aviso de siempre, pero sin sonar: queda en el Centro de Notificaciones y el gasto te espera
en la Bandeja. De día todo sigue igual: la tarjeta sale y el aviso espera sus 5 minutos.

Si tienes dos iPhone en husos distintos, cada uno respeta su propio silencio: el que duerme no recibe la tarjeta y el
despierto sí.

## Qué se hizo

- **App** (`Yala/App/Logic/LiveActivities24/LiveActivities24Correo.swift`): el permiso de inicio (`inicio-token`) lleva,
  al lado de la plantilla, `silencio = {encendido, desde, hasta, huso}`, leído de los ajustes de avisos (`Silencio24`
  del App Group) y del huso del iPhone. Va en la firma del registro: cambiar el silencio en Ajustes o viajar a otro huso
  vuelve a registrar en la siguiente vuelta a primer plano.
- **Servidor** (`gateway/src/mail/liveactivityCorreo/`):
  - `guardado.ts`: `parseSilencio` valida lo que manda la app y `enSilencio` mira la hora en el huso del teléfono con la
    regla de `Silencio24.contiene` (22:00 sí, 7:00 no; cruza la medianoche). Se guarda en la metadata KV del token de
    inicio, sin migración D1. Apagado, ilegible o ausente = sin silencio: como hoy.
  - `rutas.ts`: `inicio-token` guarda el silencio junto al token. Un horario ilegible no rechaza el token.
  - `tarjeta.ts`: `abrirTarjetaCorreo` no manda la tarjeta a un teléfono en silencio. Si todos los que la admiten están en
    silencio, manda el aviso en el acto, callado, y no crea fila (el cron no manda un segundo aviso).
- `gateway/src/mail/notify.ts`: el aviso acepta `callado`: sin `sound` y con `interruption-level: passive`, como el push de
  Grupos que la extensión calla de noche (un push no se puede aplazar).

## Decisiones tomadas sin consultar

- **Aviso pasivo en el acto, no aplazado.** Un push del servidor no se puede programar para las 7:00; el patrón que ya
  usa la extensión de notificaciones para Grupos de noche es bajarlo a pasivo. Es lo más cercano a lo que hace la app.
- **Teléfonos mezclados** (uno en silencio, otro despierto): la tarjeta va solo al despierto y el aviso sale a los 5
  minutos como hoy, con sonido. El servidor no sabe qué token de aviso es de qué teléfono; la extensión del iPhone ya baja
  a pasivo el aviso del banco de noche (`SilencioEnLaExtension.debeCallar` lo trata como de Grupos porque lleva `yala`).
- **Si el aviso callado no sale**, no se repite con sonido: el gasto ya está en la Bandeja.
- **El interruptor general de avisos** no se manda: el encargo pide solo el silencio.

## Pruebas

- Gateway: `test/liveactivity-silencio-nocturno/silencio.test.ts`, 12 casos (parseo, bordes en Lima, husos, la ruta, de
  noche sin tarjeta y aviso pasivo de punta a punta, aviso que no sale, dos teléfonos, de día, app anterior, silencio
  apagado, sin teléfono con tarjeta). Dos mutantes (no saltar el teléfono en silencio; el aviso callado con sonido) los
  tumban. Suite completa del gateway en verde.
- App: `YalaTests/LiveActivitySilencioNocturno/LiveActivitySilencioNocturnoTests.swift` (nombres del servidor, apagado,
  valores por defecto, firma, bordes de `Silencio24` iguales a los del servidor).

## Queda fuera

- **El despliegue del Gateway a producción queda aparte, después del merge.** Esta sesión no desplegó nada. Hasta que se
  despliegue, el servidor ignora el horario que mande la app y todo sigue como hoy.
- Device-QA en el iPhone 14 tras el despliegue: poner el silencio a la hora actual, reenviar un correo del banco y ver que
  no sale la tarjeta y el aviso llega sin sonar.
