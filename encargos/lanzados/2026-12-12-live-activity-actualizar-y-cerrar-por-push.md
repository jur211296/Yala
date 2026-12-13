Yala
# Live Activity de Apple Pay: que el servidor la actualice cuando el banco confirma el pago y la retire al vencer sus 5 minutos
---
toca: Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift, Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift, Yala/App/Logic/LiveActivities24/LiveActivities24PushToken.swift, Yala/Services/BankEmail/BankEmailClient.swift, Yala/Resources/*.lproj/LiveActivities24.strings, YalaWidgets/Resources/*.lproj/LiveActivities24.strings, YalaTests/LiveActivities24/PushDelServidor/, gateway/src/mail/liveactivity.ts, gateway/src/mail/applepay-pendiente.ts, gateway/src/mail/email.ts, gateway/src/push/apns.ts, gateway/src/index.ts, gateway/wrangler.toml, gateway/test/liveactivity-push.test.ts, tickets/backlog/2026-12-12-live-activity-actualizar-y-cerrar-por-push.md, tickets/done/2026-12-12-live-activity-actualizar-y-cerrar-por-push.md, capturas/2026-12-12-live-activity-actualizar-y-cerrar-por-push/
esfuerzo: high
cierre: cierra-sola
card: YAL-408
depende: Yala/live-activity-cuenta-categoria-y-cierre, Yala/apple-pay-banco-sin-doble-aviso-servidor
---

Pedido de Jürgen (12-dic, 08:10 Lima, t2379u), puntos 2 y 5, y su decisión de las 08:24 (t2381u): el doble aviso y el cierre de la tarjeta se resuelven **desde el servidor**. Es la pieza 2b de 3, **encadenada** tras la pieza de cuenta/categoría y cierre (P1) y tras la 2a (registro y emparejamiento en el gateway). Arranca cuando las dos hayan cerrado. Antes de empezar, lee en `origin/2.4` lo que dejaron: las notas de cierre de `tickets/done/2026-12-12-live-activity-cuenta-categoria-y-cierre.md` (en especial su Paso 0 y su «Para Dan») y de `tickets/done/2026-12-12-apple-pay-banco-sin-doble-aviso.md`, y la tabla `applepay_pendiente` y la ruta `POST /mail/applepay-pendiente` del gateway. Si alguna no llegó a mergearse, avisa con `BLOQUEANTE:`.

## Lo que quiere Jürgen
- Si el banco confirma el pago mientras la tarjeta sigue en pantalla, la **misma tarjeta** pasa a «el banco lo confirmó» (o no se muestra nada más): nada de otra notificación ni de otra tarjeta.
- Si nadie toca la tarjeta en 5 minutos, **la tarjeta se va** y queda solo la notificación de siempre (hoy la tarjeta se queda hasta que la app vuelve a abrir, porque con la app suspendida no corre código; ver el comentario de cabecera de `LiveActivities24Gestor.swift`).

## Qué se pide
**App**
1. Abrir la tarjeta de Apple Pay con `pushType: .token` y, cuando iOS entregue el token de esa actividad (`pushTokenUpdates`, puede tardar y rotar), mandarlo al gateway junto con `estado_confirmado` y `estado_vencido`: dos `TarjetaVivaEstado` **ya traducidos** al idioma de la app (los textos llegan resueltos; el servidor no traduce ni inventa texto) y `vence_en`. El registro usa el mismo `id` de la 2a. La lógica de token y envío va en un archivo nuevo (`LiveActivities24PushToken.swift`); en `LiveActivities24Gestor.swift` y `LiveActivities24ApplePay.swift` solo los cambios mínimos y rebasa justo antes de cerrar (la pieza P1 también los tocó).
2. Texto nuevo para la tarjeta confirmada (por ejemplo «El banco lo confirmó») en los 16 idiomas de `LiveActivities24.strings` (el de la app y el de `YalaWidgets`), sin tocar otros `.strings`. Si basta con un texto que ya existe, úsalo y dilo en «Decidido sin consultar». **No cambies el diseño, el logo ni el texto de los botones**: eso lo decide Jürgen con las maquetas.
3. Sin sesión de nube, sin correo del banco o con el gateway caído: la tarjeta funciona exactamente como hoy, con su `staleDate`, `barrer()` y la notificación de respaldo a los 5 minutos.
4. **No lo que P1 decidió dejar:** si P1 consiguió retirar la tarjeta sin servidor, deja ese camino y usa el push solo como refuerzo; si no, el push de cierre es el camino principal.

**Gateway**
5. `apns.ts`: soporte de `apns-push-type: liveactivity`, topic `<bundle>.push-type.liveactivity`, `apns-priority` según Apple (5 o 10), `apns-expiration` y el payload `aps` con `timestamp`, `event` (`update` o `end`), `content-state` y `dismissal-date`. Respeta sandbox y producción como hoy.
6. En `processIncomingMail` (la parte de la 2a que ya marca el pendiente como confirmado): si el pendiente tiene token de actividad, manda un `update` con `estado_confirmado` (y un `end` con `dismissal-date` a 2 minutos). Sin token, no manda nada, como en la 2a.
7. **Cierre al vencer:** el Worker hoy no tiene tareas programadas. Añade un manejador `scheduled` (en `index.ts`, que `worker.ts` ya reexporta) y un cron de cada minuto (`wrangler.toml`, **sin desplegarlo**) que recorra los pendientes vencidos, con token y sin `cerrado_en`, y mande el `end` con `estado_vencido`, marcando `cerrado_en`. Idempotente y a prueba de reintentos; ignora los token inválidos (`BadDeviceToken`, `Unregistered`) borrándolos. Dentro del silencio de noche la notificación de respaldo ya sale aplazada y sin sonar: el cierre sigue igual.
8. Tests: tabla de eventos (update, end, expirado, token inválido), el payload y las cabeceras exactas, el cron con un reloj controlado, el token que llega tarde o rota, y que nada de importes ni comercios se loguea. Pruebas Swift filtradas en `YalaTests/LiveActivities24/PushDelServidor/` (cuerpo del registro, estados ya traducidos, comportamiento sin sesión).

## Que NO hay que tocar
Diseño, logo y textos de botones de la tarjeta y la isla; la regla de emparejamiento (`match.ts`) y la lógica de no avisar de la 2a, salvo para enganchar el `update`; la extensión `YalaNotificacionSinDuplicar`; `project.pbxproj`; el despliegue de cualquier cosa.

## Como se sabe que esta bien
- [ ] Con la tarjeta en pantalla y el correo del banco del mismo pago, la tarjeta pasa a «confirmado» y no sale otra notificación (probado con pushes simulados en el simulador, p. ej. `xcrun simctl push` con el payload de Live Activity, y con las pruebas del gateway).
- [ ] A los 5 minutos sin tocarla, el gateway manda el cierre y la tarjeta se retira, y queda la notificación de siempre (por prueba del cron y del payload; la prueba de punta a punta con el servidor real es un guion «Para Jürgen o Dan»).
- [ ] Sin servidor, todo igual que hoy.
- [ ] `npm run typecheck` y las pruebas de `gateway/` pasan; las de Swift filtradas, también.
## Reglas
- Base `origin/2.4` (worktree propio, PR contra `2.4`). Compila UNA vez con `xcodebuild build-for-testing` (simulador por su id, `-derivedDataPath` propio, `-jobs 2` en la Mini sin simulador encendido) y corre solo los tests filtrados de lo tuyo con `test-without-building -only-testing:…`; la suite completa, una sola vez antes del PR. Los tests nuevos van en su propia subcarpeta (la que dice «Pruebas»).
- Permiso para un segundo simulador (tope: 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP. Pruebas solo en Yala Dev con `test@yala-app.pe`; no pidas ni busques su contraseña.
- **iPhone 14 (si lo usas):** tiene la cuenta REAL de Jürgen con TestFlight. No modifiques ni borres datos que ya existan. Todo dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre. Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, restaures, desinstales, reinstales ni actualices TestFlight. No conectes ni desconectes integraciones reales. **Ningún pago real** con Apple Pay: para abrir la tarjeta usa los ganchos de prueba (`LiveActivities24PruebaUI`, el intent a mano). Si el iPhone 14 está ocupado («el iPhone 14 está ocupado por …»), sigue con el simulador y no reintentes en bucle. El iPhone 18 Pro Max personal de Jürgen **no se usa nunca**.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales. Si algo vital te bloquea, déjalo como checkpoint o `BLOQUEANTE:`; no lo saltes.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. No toques nada fuera de la lista ni los archivos de las otras sesiones (préstamo, cuotas, fondo de formularios).
- **Ningún despliegue** (gateway, migraciones de D1, Worker, Supabase, CloudKit, push, crons): lo hace Dan. Implementas y pruebas la app y el gateway (en `gateway/`: `npm run typecheck` y `npx vitest run` de lo tuyo), y dejas en el ticket y en el cierre una sección **«Para Dan»** con los pasos exactos de despliegue y migración (comandos, orden y cómo comprobar). La app tiene que seguir funcionando si el gateway aún no está desplegado: cualquier fallo del servidor termina en el aviso de hoy. Lo que exija el portal de Apple va como «Para Jürgen o Dan».
- Antes de las pruebas finales mira si hay otro PR de 2.4 todavía en CI; si lo hay, espera a que entre y rebasa una sola vez con el simulador apagado; si ese CI falla, no esperes: rebasa con lo que haya y sigue. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra **sin esperar el CI ni otros PR**.
- Commits y PR **sin firma de IA**. Un solo PR.
- Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga y limpia los simuladores que abriste.
- Si pasas de 5 compactaciones, cierra con PR parcial (solo lo estable) y deja la continuación escrita en «lista para lanzar».
- Cada ticket nuevo crea o enlaza su card: la de arriba ya existe; coméntala con `tablero comentar` y no crees otras.
- Entregable visual: **artifact de Claude** con el antes y el después (capturas), en lenguaje de usuario, con el link al PR. Nunca Markdown ni PDF como entregable para Jürgen.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección» (cada sección con su motivo o «Nada»), más lo que quede «Para Dan» o «Para Jürgen o Dan».
- Termina con `/cerrar-total`.


## Cierre
Ticket de backlog y nota en `tickets/done/`, con **«Para Dan»** (el cron en `wrangler.toml`: cómo activarlo, que no hay migración nueva porque las columnas ya vinieron en la `0009` de la 2a, orden de despliegue, y cómo comprobar un cierre real con un pago de prueba) y **«Para Jürgen o Dan»** (guion de punta a punta con un pago real de Apple Pay). Artifact visual con el antes y el después. Card a «in qa» a nombre de Jürgen.

## Paso 0 — decisiones (resueltas en semi; la 1 la confirmó el bot dueño)

1. **Tarjeta terminada vs. push.** La pieza P1 da la tarjeta de Apple Pay por terminada al abrirla (retiro a los 5 min sin
   servidor) e iOS no cambia el contenido de una tarjeta terminada, así que el push no podría ni pasarla a «confirmado» ni
   cerrarla. **Decidido B (mixto, confirmado por el bot):** la tarjeta se abre viva con `pushType: .token`, espera su token
   ~2 s y lo registra; solo si el servidor contesta `cierre_por_push: true` queda viva (isla dinámica, «confirmado» y
   cierre por push). Sin token, sesión, servidor o bandera, se termina en el acto como hoy. `barrer()` al abrir Yala cierra
   cualquier tarjeta vencida. Dan enciende bandera `LIVEACTIVITY_PUSH` y cron juntos.
2. **Confirmado = un solo push `end`** con `estado_confirmado` y `dismissal-date` a 2 min (un `end` con contenido cambia y
   cierra a la vez); `apns.ts` soporta `update` y `end`.
3. **Token sandbox/producción** sin migración: se guarda en `activity_push_token` con prefijo `sandbox:` (la app manda
   `activity_push_sandbox`, igual que `ios-sandbox` del token de avisos: DEBUG = sandbox).
4. **Bandera en `wrangler.toml`** (`LIVEACTIVITY_PUSH = "off"` en los dos entornos) y cron `* * * * *`: con la bandera
   apagada el cron no toca D1 y la ruta contesta `false`.
5. **Si el banco confirmó antes de llegar el token**, la ruta contesta `false` y la app cierra la tarjeta sola.
6. **Idempotencia:** `cerrado_en` se reclama con `UPDATE … WHERE cerrado_en IS NULL` antes de mandar; un fallo pasajero
   lo suelta (reintento cada minuto, hasta 30 min tras vencer); token muerto (`BadDeviceToken`, `Unregistered`, 410) se
   borra.
7. **Texto nuevo** «El banco lo confirmó» (título de la tarjeta confirmada), en los 16 idiomas de los dos
   `LiveActivities24.strings`; botones y diseño iguales a la propuesta.
