Yala
# Servidor: abrir y cerrar la tarjeta del correo por canal de difusión
---
card: YAL-761
escrito: 2026-12-24
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/liveactivity-canales-base-y-retiro
toca: gateway/src/push/apns.ts, gateway/src/push/apnsCanales.ts, gateway/src/mail/liveactivityCorreo/contrato.ts, gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/src/mail/liveactivityCorreo/rutas.ts, gateway/src/mail/liveactivityCorreo/guardado.ts, gateway/src/index.ts, gateway/src/env.ts, gateway/wrangler.toml, gateway/test/liveactivity-correo.test.ts, gateway/test/apns-canales.test.ts, docs/propuestas/live-activity-canales-ios18/propuesta.md, tickets/done/liveactivity-canales-abrir-cerrar.md, tickets/qa/liveactivity-canales-iphone-14.md
---

Escrito: 2026-12-24. El 24-dic-2026 Jürgen vio otra vez en la build 8 dos tarjetas del correo del banco pegadas en la pantalla bloqueada pasados los 5 minutos, y pidió la solución definitiva con canales de difusión de iOS: «Quiero solucion definitiva, no parches» (t2566u). Dan confirmó que **Broadcast Capability** quedó activada en los dos App ID (`com.jurgenschmidt.yala.dev` y `com.jurgenschmidt.yala`). Esta es la **pieza 2 de 2**: va después de la pieza 1 (`Yala/liveactivity-canales-base-y-retiro`, card YAL-760), que deja el cliente de canales, la migración con `canal_id` y el `end` de respaldo corregido. La cola la hace esperar a que esa sesión termine.

## Contexto

- Propuesta: `docs/propuestas/live-activity-canales-ios18/propuesta.md`. Esta sesión cubre sus **piezas 3 y 4**. Lee también lo que la pieza 1 dejó anotado allí sobre la medición contra APNs (host de envío bueno, puerto 2195).
- Apple: un canal **no abre** una tarjeta. El `start` sigue yendo al token de inicio de cada teléfono, pero con `input-push-channel: <id>` en lugar de `"input-push-token": 1`, y la tarjeta queda suscrita al canal. Después, un `update` o un `end` al canal llega a todos los teléfonos suscritos sin necesitar nada del iPhone. Si el id no es un canal válido, la tarjeta no se abre.
- Diseño aprobado: un canal por tarjeta, creado con guardado `1` antes del `start`. Si crear el canal falla, se sigue por el camino de hoy con `input-push-token`: la tarjeta no se pierde por culpa del canal.

## Qué hay que hacer

1. **Abrir con canal (pieza 3), detrás de la bandera `LIVEACTIVITY_CORREO_CANAL`.** `apns.ts` (`liveActivityPayload` aprende `input-push-channel`), `contrato.ts` (`pushDeInicio`) y `tarjeta.ts` (`abrirTarjetaCorreo`): con la bandera encendida, crea el canal, guarda su `canal_id` en la fila y manda el `start` con el canal. Si crear el canal falla, vuelve solo al token de hoy. La bandera entra **apagada en producción**. Déjala **encendida en staging** si la pieza 1 dejó medido que la gestión y el envío por canal funcionan; si la medición quedó pendiente o falló, déjala apagada también en staging y dilo. Con la bandera apagada, el push de inicio tiene que ser byte a byte el de hoy.
2. **Cerrar por canal (pieza 4).** El cron (`cerrarTarjetasCorreoVencidas`) y `usarTarjeta` (`rutas.ts`): si la fila tiene `canal_id`, mandan un solo `end` al canal, con `content-state` y `dismissal-date` en el pasado (retiro inmediato), y borran el canal después. Si el `end` por canal falla de forma pasajera, se reintenta como hoy; si el canal ya no existe, se asienta como terminado. Registra el resultado del cierre en la columna que dejó la pieza 1. Las tarjetas sin canal (bandera apagada o respaldo por token) siguen cerrándose como hoy.
3. **Limpieza.** El cron reintenta borrar los canales de filas ya cerradas que no se pudieron borrar. Una vez al día compara `all-channels` con D1 y borra los canales huérfanos. Añade un contador `canales` en el registro del cron.
4. **Pruebas.** Unitarias y de integración de `gateway/`: bandera apagada igual a hoy; encendida, abre con canal; si crear el canal falla, vuelve al token; un `end` por canal en vez de uno por token; nada se cuenta dos veces; un canal que no se pudo borrar se reintenta; la limpieza diaria borra solo huérfanos.
5. **Guion de QA.** Escribe `tickets/qa/liveactivity-canales-iphone-14.md` con la pieza 5 de la propuesta: iPhone 14 con Yala Dev contra staging, Yala cerrada deslizándola, iPhone bloqueado y un correo de prueba; la tarjeta tiene que irse a los 5 minutos y también al guardarla desde otro teléfono. Esta sesión no hace esa QA: necesita staging desplegado y la hace otra sesión después.
6. Anota en la propuesta lo construido y deja la nota del trabajo en `tickets/done/liveactivity-canales-abrir-cerrar.md`.

## Qué NO hay que tocar

- La app y la extensión de widgets (con el canal no hace falta cambiarlas).
- La tarjeta de Apple Pay y `retirarApplePayRepetida`.
- La ruta `actividad-token`, que se queda para los builds que ya tiene la gente.
- No enciendas `LIVEACTIVITY_CORREO_CANAL` en producción.
- No despliegues nada (ni staging ni producción), no apliques migraciones a D1 remoto y no subas a TestFlight.
- No desactives nunca la capacidad de difusión en el portal de Apple: borra todos los canales.

## Cómo se sabe que está bien

- `gateway/`: verificación de tipos limpia y todas las pruebas en verde, incluidas las nuevas de abrir y cerrar por canal, el respaldo por token y la limpieza.
- Con la bandera apagada, el comportamiento es el de hoy.
- La bandera queda apagada en producción, y en staging como dice el punto 1.
- Existe el guion de QA del iPhone 14.
- PR contra `2.4` en auto-merge. Nada desplegado.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente y que la pieza 1 entró; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Esta sesión es del Gateway: no hace falta simulador. Si aun así necesitas uno, tienes permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 · decisiones antes de escribir

- **Base:** la pieza 1 (PR #1702) no había entrado al arrancar: estaba en el CI con auto-merge. La rama se apila encima; su
  merge conserva los commits. No se espera su CI.
- **Bandera en staging: apagada.** La pieza 1 dejó pendiente la medición (`POST /v1/debug/canales`), y el encargo manda
  apagarla en ese caso. El guion de QA dice cómo encenderla después de medir.
- **Un canal por tarjeta aunque la cuenta tenga teléfonos de dos entornos.** Apple no comparte canales entre sandbox y
  producción. El canal va al entorno de producción si hay algún teléfono suyo; los demás abren con token, como hoy. El cierre
  manda un `end` al canal y, si la fila guarda además algún token, el de siempre a ese token.
- **El entorno del canal se guarda en `canal_id`** con el prefijo `sandbox:`, igual que los tokens. Sin migración nueva.
- **Techo de 5 s por llamada a APNs en el cliente de canales.** Un puerto que no contesta no puede retener la tarjeta.
- **«El canal ya no existe»** es `ChannelNotRegistered` o `BadChannelId` (Apple, «Handling error responses from APNs»). Se da
  por terminado, sin reintento, y `cierre` queda en `fallido`: ningún `end` salió, y decir `enviado` falsearía la medición.
- **El canal se borra justo después del `end`**, como pide el diseño. Apple dice que tras borrar «may still deliver stored
  messages»: que un iPhone sin red reciba el cierre guardado no está garantizado por escrito. Va como caso propio en el guion.
- **Borrar huérfanos nunca toca una tarjeta que se está abriendo:** se lista en Apple, se espera 30 s y se lee D1 después. Si
  D1 o Apple no contestan, no se borra nada.
- **La limpieza de cada minuto** solo mira tarjetas cerradas hace más de 5 minutos, para no adelantarse a un `end` en curso.
