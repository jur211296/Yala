---
id: liveactivity-canales-abrir-cerrar
status: done
priority: high
area: "live-activities, gateway, correo-del-banco"
created: 2026-12-24
updated: 2026-12-24
card: YAL-761
source: "Jürgen, 24-dic-2026: dos tarjetas del correo pegadas pasados los 5 minutos en la build 8; «Quiero solucion definitiva, no parches» (t2566u)"
---

# Servidor: abrir y cerrar la tarjeta del correo por canal de difusión

Pieza 2 de 2, sobre `liveactivity-canales-base-y-retiro` (YAL-760). Diseño y mediciones:
`docs/propuestas/live-activity-canales-ios18/propuesta.md`.

## Qué cambia para quien usa Yala

Nada todavía: `LIVEACTIVITY_CORREO_CANAL` entra apagada en staging y en producción. Encendida, la tarjeta del correo del banco se
va a los 5 minutos aunque Yala esté cerrada deslizándola, y guardarla en un teléfono la retira de los demás.

## Qué se hizo

- **Abrir:** el servidor crea un canal por tarjeta, lo anota en su fila y manda el push de inicio con ese canal. Si no se puede
  crear o anotar, la tarjeta se abre como hoy, con el token de cada teléfono.
- **Cerrar:** a los 5 minutos o al usarla, un solo `end` al canal, con retiro inmediato, y el canal se borra. Lo pasajero se
  reintenta hasta 30 minutos. Un canal que ya no existe se da por terminado.
- **Limpieza:** cada minuto se reintentan los canales de tarjetas cerradas que no se pudieron borrar. Una vez al día, a las 4:17
  de Lima, se borran los que Apple tiene y ninguna tarjeta recuerda.
- **Registro:** `abrir … porCanal=N` y `cron … canales=N`, los que siguen vivos. Si `canales` no baja, hay una fuga.
- Una llamada de canales que no contesta se corta a los 5 segundos.

## Lo que hay que saber

- **Apagar la bandera no deja tarjetas pegadas:** las abiertas por canal se cierran por él igual. La limpieza diaria sí para.
- **Un canal es de un solo entorno de Apple.** Si la cuenta tiene un teléfono con la app de la tienda y otro con un build de
  desarrollo, el canal es el de la tienda y el otro va por token. En `canal_id`, los de desarrollo llevan `sandbox:` delante.

## Falta

- Medir los canales en staging y la QA del iPhone 14: `tickets/qa/liveactivity-canales-iphone-14.md`.
