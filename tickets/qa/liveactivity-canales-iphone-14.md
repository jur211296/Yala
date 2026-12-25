---
id: liveactivity-canales-iphone-14
status: qa
qa-status: needs-device-testing
priority: high
area: "live-activities, gateway, correo-del-banco"
created: 2026-12-24
updated: 2026-12-24
card: YAL-761
source: "Pieza 5 de docs/propuestas/live-activity-canales-ios18/propuesta.md; Jürgen, 24-dic-2026: «Quiero solucion definitiva, no parches» (t2566u)"
---

# QA en el iPhone 14: la tarjeta del correo se va sola, también con Yala cerrada

## Qué tiene que cumplirse

Llega un gasto del correo del banco con el iPhone bloqueado y Yala cerrada deslizándola. La tarjeta se va **a los 5 minutos**
y queda solo el aviso de siempre. Si la guardas en otro teléfono, se va también de este, sin aviso.

El simulador no recibe los push de Live Activities: solo vale un iPhone.

## Antes de empezar: staging (Dan)

Con la bandera apagada no se prueba nada nuevo. En `gateway/`, en este orden:

1. `npm run migrate:staging`, si falta la 0012, y `npm run deploy:staging`.
2. Medir los canales. La respuesta tiene que traer `ok: true`:

   ```sh
   curl -sS -X POST -H "X-Yala-Dev-Secret: $DEV_SHARED_SECRET" \
     https://yala-gateway-staging.misty-surf-6866.workers.dev/v1/debug/canales
   ```

   Si no, **para aquí**: qué significa cada fallo está en la propuesta, «Falta medir, y necesita staging desplegado».
3. En `wrangler.toml`, sección `[vars]` (la de staging, no la de producción), `LIVEACTIVITY_CORREO_CANAL = "on"`, y volver a
   desplegar staging. La prueba «encendida en los dos entornos…» de `gateway/test/liveactivity-correo.test.ts` espera `"off"`:
   se ajusta en el mismo cambio.
4. Dejar abierto `npx wrangler tail` para leer las líneas `[correo-tarjeta]`.

## Montaje del iPhone 14

1. Yala Dev instalada, con la cuenta de pruebas en la nube y el correo del banco conectado (dirección de staging).
2. Ajustes de iOS › Yala Dev › Actividades en vivo: encendido.
3. Las horas de silencio de Yala, apagadas o fuera de la hora de la prueba: de noche la tarjeta no se abre, a propósito.
4. Abre Yala Dev una vez y espera unos segundos: así el servidor sabe cómo abrir la tarjeta en este teléfono.
5. Ten a mano un correo de gasto de prueba para reenviar a la dirección que enseña Ajustes › Correo del banco. Cambia el
   importe en cada caso: dos correos del mismo gasto cuentan como uno.

## Caso 1 · Nadie la toca (el que fallaba)

1. Cierra Yala Dev **deslizándola** en el selector de apps. No la vuelvas a abrir hasta el final del caso.
2. Bloquea el iPhone.
3. Reenvía el correo de prueba y apunta la hora en que sale la tarjeta.
4. No toques el teléfono.
5. **Bien:** entre 5 y 6 minutos después la tarjeta desaparece y llega un solo aviso. **Mal:** la tarjeta sigue ahí al minuto 7.
6. En el registro: `abrir enviadas=1 … porCanal=1` al abrir, y `cron cerradas=1 sinPermiso=0 avisos=1` al cerrar.

Repítelo tres veces. Si `porCanal=0`, el canal no se creó y se está probando el camino viejo: busca `canal sin crear`.

## Caso 2 · Se guarda en otro teléfono

Pide un segundo iPhone con Yala Dev y la misma cuenta, abierta una vez.

1. En los dos, cierra Yala Dev deslizándola y bloquea.
2. Reenvía otro correo. La tarjeta sale en los dos, y el registro dice `porCanal=2`.
3. Antes de los 5 minutos, toca «Guardar» en el segundo iPhone.
4. **Bien:** la tarjeta se va también del iPhone 14 en unos segundos y no llega ningún aviso a los 5 minutos.

Sin segundo iPhone, este caso queda sin probar y se dice: ningún otro gesto de la app avisa al servidor de que se usó.

## Caso 3 · Sin red a los 5 minutos

Decide si el canal se puede borrar justo después del cierre. Apple dice que tras borrarlo «APNs may still deliver stored
messages»: puede, no promete.

1. Repite el caso 1 y, con la tarjeta ya en pantalla, pon el modo avión.
2. Espera a que pasen 8 minutos desde que salió. La tarjeta sigue ahí: es lo esperado sin red.
3. Quita el modo avión sin abrir Yala.
4. **Bien:** la tarjeta se va en menos de un minuto. **Mal:** se queda.

Si sale mal, el arreglo es conocido y chico: no borrar el canal al cerrar, sino pasadas las 8 horas que Apple guarda el mensaje
(`retirarTarjeta` y `limpiarCanales` en `gateway/src/mail/liveactivityCorreo/tarjeta.ts`).

## Caso 4 · Dos gastos seguidos

1. Reenvía dos correos de gastos distintos con dos minutos de diferencia.
2. **Bien:** cada tarjeta se va a sus 5 minutos. Cerrar la primera no se lleva la segunda.

## Al terminar

- El registro del cron deja de decir `canales=`: no quedó ningún canal vivo. Repetir `POST /v1/debug/canales` y mirar que
  `quedan` sea 0.
- Cómo cerraron las tarjetas del día:
  `SELECT cierre, COUNT(*) FROM correo_tarjeta WHERE cierre IS NOT NULL GROUP BY cierre;` Todas `enviado`.
- Borra los gastos de prueba.

## Después

Con los casos 1 a 4 bien, falta encender producción: migración 0012, `LIVEACTIVITY_CORREO_CANAL = "on"` en
`[env.production.vars]` y desplegar. No necesita un build nuevo de la app. La capacidad de difusión **no se desactiva nunca**
en el portal de Apple: borra todos los canales.
