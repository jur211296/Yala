Yala
# Servidor: preparar los canales de difusión y que la tarjeta del correo se retire al vencer
---
card: YAL-760
escrito: 2026-12-24
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
toca: gateway/src/push/apnsCanales.ts, gateway/src/push/apns.ts, gateway/src/index.ts, gateway/src/env.ts, gateway/src/mail/liveactivity.ts, gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/src/mail/liveactivityCorreo/rutas.ts, gateway/src/mail/liveactivityCorreo/guardado.ts, gateway/migrations/0012_correo_tarjeta_canal.sql, gateway/src/mail/read.ts, gateway/src/mail/email.ts, gateway/test/apns-canales.test.ts, gateway/test/liveactivity-correo.test.ts, gateway/test/mail.test.ts, docs/propuestas/live-activity-canales-ios18/propuesta.md, tickets/done/liveactivity-canales-base-y-retiro.md
---

Escrito: 2026-12-24. El 24-dic-2026 Jürgen vio otra vez en la build 8 dos tarjetas del correo del banco (Pvea, S/ 66.68 y S/ 513.65) pegadas en la pantalla bloqueada pasados los 5 minutos. Pidió la solución definitiva, sin parches: «Quiero solucion definitiva, no parches» (t2566u), y que Dan activara el permiso. Dan confirmó que **Broadcast Capability** quedó activada y guardada en Push Notifications de los dos App ID: `com.jurgenschmidt.yala.dev` (ID `F2Q8543H9X`) y `com.jurgenschmidt.yala` (ID `UU8QTAGS6Q`). Esta es la **pieza 1 de 2**. La pieza 2 (`Yala/liveactivity-canales-abrir-cerrar`, card YAL-761) abre y cierra las tarjetas por canal y espera en la cola a que esta termine.

## Contexto

- Propuesta de partida: `docs/propuestas/live-activity-canales-ios18/propuesta.md` (YAL-645, PR #1633). Léela entera antes de tocar código, sobre todo «Lo que dice Apple, medido», «Diseño» y «Piezas para construirlo». Esta sesión cubre sus **piezas 1 y 2**, más dos arreglos del camino actual.
- Hoy la tarjeta del correo se abre por push-to-start. El servidor solo puede retirarla con el **permiso de cierre**: el token que iOS le da a Yala al abrirla y que Yala sube a `POST /mail/liveactivity/actividad-token`. Si Yala estaba cerrada deslizándola, iOS no la despierta y el permiso no llega nunca. En el cron (`cerrarTarjetasCorreoVencidas`, `gateway/src/mail/liveactivityCorreo/tarjeta.ts`) esas filas suman `sinPermiso` y la tarjeta se queda en pantalla. Con un canal por tarjeta el servidor sabe por dónde cerrarla desde antes de abrirla.
- Segundo fallo encontrado hoy: el `end` de respaldo por token de la tarjeta del correo manda `estadoJson: null` (`cerrarActividades` en `tarjeta.ts`, `usarTarjeta` en `rutas.ts`), así que sale **sin `content-state`**, y con `dismissal-date` igual a `now`. Apple pide `content-state` en todo evento, y una `dismissal-date` en el pasado para retirar la tarjeta en el acto. Compáralo con el cierre de Apple Pay en `gateway/src/mail/liveactivity.ts`, que sí manda `estado_vencido`.
- Tercer fallo, aparte: en el gasto de S/ 66.68 de Pvea la IA leyó que el correo era de Sip, pero dejó la cuenta vacía (`suggested_account: null`, confianza 0) y salió «Elige en Yala». 40 segundos después, con el de S/ 513.65, sí la asoció. En `gateway/src/mail/read.ts`, `account` solo sale si la IA copia exacto un nombre de la lista de cuentas (`pickListed`), y `email.ts` lo pasa a `suggested_account`.

## Qué hay que hacer

1. **Cliente de canales (pieza 1 de la propuesta).** Crea `gateway/src/push/apnsCanales.ts`: crear (`POST /1/apps/<bundleId>/channels`, guardado `1`), leer, borrar y listar (`all-channels`) canales, y enviar `update`/`end` por canal (`POST /4/broadcasts/apps/<bundleId>` con `apns-channel-id`), reutilizando el JWT de `gateway/src/push/apns.ts`. Hosts de gestión: sandbox `api-manage-broadcast.sandbox.push.apple.com:2195`, producción `api-manage-broadcast.push.apple.com:2196`. Añade una ruta de diagnóstico **solo en staging** (como `/v1/debug/push`, con su mismo control de acceso; en producción responde 404) en `gateway/src/index.ts`. Tests con `fetch` simulado en `gateway/test/apns-canales.test.ts`.
2. **Medición real contra APNs sandbox.** Mide: si la gestión de canales responde (201 al crear, lista, borrado 204) para `com.jurgenschmidt.yala.dev`; si la llamada desde un Worker negocia lo que APNs exige en el puerto 2195; y cuál de los dos hosts de envío es el bueno (`api.sandbox.push.apple.com:443` o `api-broadcast.sandbox.push.apple.com`). Borra al final todo canal que hayas creado. La llave `.p8` de APNs está subida como secret del Gateway y **no está en la Max** (`~/Secrets/yala-apns/` no existe ahí): no la busques en otras máquinas, no la saques de Cloudflare ni la imprimas. Si no puedes medir sin desplegar, deja lista la ruta de diagnóstico, anota en la propuesta y en el cierre qué falta medir y **no despliegues**: la medición real se hace cuando Dan despliegue staging. Si mides y algo falla (HTTP/2 en 2195, capacidad no reconocida), no inventes otro sitio para gestionar canales: déjalo como `BLOQUEANTE:` con lo medido.
3. **Guardar el canal y medir el cierre (pieza 2 de la propuesta).** Migración D1 nueva en `gateway/migrations/` (hoy la última es `0011_conciliador_web_uso.sql`; mira el número al construir): columna `canal_id` en `correo_tarjeta`, y una columna para dejar asentado por tarjeta cómo terminó su cierre (con permiso de cierre y `end` enviado, o `sin_permiso`), para poder contar en D1 cuántas tarjetas se quedan sin permiso. Escríbelo desde el cron y desde `registrarActividad` cuando un token tardío la retira. Funciones de lectura y escritura en `guardado.ts` con sus tests. La migración es aditiva: no borra ni cambia columnas existentes.
4. **Arreglar el `end` de respaldo por token.** En `tarjeta.ts`, `rutas.ts`, `liveactivity.ts` y, si hace falta, `apns.ts`: el `end` de la tarjeta del correo lleva su `content-state` (el último estado de la tarjeta, o el estado vencido si se guarda) y una `dismissal-date` claramente en el pasado, para que iOS la retire en el acto. No cambies el cierre de la tarjeta de Apple Pay salvo que compartan el mismo fallo; si lo tocas, dilo.
5. **Cuenta Sip.** Cuando el lector detecta un `bank` que coincide claramente con el nombre de **una sola** cuenta de la persona (por ejemplo «Sip» y una cuenta «Sip»), y la IA dejó `account` vacío, usa esa cuenta como `suggested_account` con una confianza que pase el umbral de `notify.ts` (0.5). Si hay varias cuentas que encajan, o el tipo o los últimos 4 dígitos contradicen, déjalo como hoy. Hazlo en `read.ts` o `email.ts`, donde sea más limpio, con pruebas del caso S/ 66.68 y de los casos que no deben cambiar.
6. Anota en `docs/propuestas/live-activity-canales-ios18/propuesta.md` lo medido (o lo que queda por medir) y deja la nota del trabajo en `tickets/done/liveactivity-canales-base-y-retiro.md`.

## Qué NO hay que tocar

- La app, la extensión de widgets y las Live Activities de Apple Pay.
- No abras ni cierres todavía tarjetas por canal, y no añadas la bandera `LIVEACTIVITY_CORREO_CANAL`: eso es la pieza 2.
- `gateway/wrangler.toml`, salvo que la ruta de diagnóstico lo exija; si lo exige, dilo.
- No despliegues nada (ni staging ni producción), no apliques migraciones a D1 remoto y no subas a TestFlight.
- No desactives nunca la capacidad de difusión en el portal de Apple: borra todos los canales.

## Cómo se sabe que está bien

- `gateway/`: verificación de tipos limpia y todas las pruebas en verde, con pruebas nuevas del cliente de canales, del guardado del canal y del resultado del cierre, del `end` con `content-state` y `dismissal-date` en el pasado, y de la cuenta Sip.
- Existe la migración aditiva con `canal_id` y la columna del resultado del cierre, y `guardado.ts` las lee y escribe.
- La ruta de diagnóstico de canales solo responde fuera de producción.
- La medición real contra APNs sandbox queda anotada con sus resultados; si no se pudo hacer sin desplegar, queda escrito qué falta y cómo medirla con la ruta de diagnóstico en staging.
- PR contra `2.4` en auto-merge. Nada desplegado.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Esta sesión es del Gateway: no hace falta simulador. Si aun así necesitas uno, tienes permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

Decisiones tomadas al empezar (sin decisión vital pendiente):

- **Sigue vigente.** En `origin/2.4` el `end` de la tarjeta del correo va con `estadoJson: null` y `dismissal-date` = ahora, no hay columna de canal y `account` solo sale si la IA copia el nombre.
- **Medición real.** La llave solo vive en Cloudflare, así que crear canales de verdad exige desplegar staging: no se hace aquí. No se usa `wrangler dev --remote`, que sube código a Cloudflare. Se mide sin credenciales lo que se puede (HTTP/2, puertos y hosts) y queda la ruta de diagnóstico.
- **Estado del `end`.** No se guarda una copia más del importe: se rehace con el `aviso` de la fila mientras existe. Si ya se borró, va un estado sin datos.
- **`dismissal-date`.** Una hora antes de ahora: cubre relojes desajustados.
- **Apple Pay.** Comparte el fallo en dos sitios (`retirarApplePayRepetida` y el cron `cerrarTarjetasVencidas`): se arreglan los dos. El `end` de «el banco lo confirmó» no cambia.
- **Migración sin aplicar.** Lo nuevo de D1 se escribe aparte y no tumba el cierre ni el aviso si faltan las columnas.
- **Cuenta por banco.** Solo si una única cuenta lleva el nombre del banco; con dos, no se elige por tipo.
