Yala
# Apple Pay y banco sin doble aviso: la app registra el gasto en el servidor y el gateway no manda la notificación del banco si es el mismo pago
---
toca: Yala/App/Intents/QuickExpenseIntent.swift, Yala/Services/BankEmail/BankEmailClient.swift, YalaTests/BankEmail/ApplePayPendienteServidor/, gateway/src/mail/applepay-pendiente.ts, gateway/src/mail/match.ts, gateway/src/mail/notify.ts, gateway/src/mail/email.ts, gateway/src/push/apns.ts, gateway/src/index.ts, gateway/migrations/0009_applepay_pendiente.sql, gateway/test/applepay-pendiente.test.ts, gateway/test/mail.fakeD1.ts, gateway/test/aviso-banco-push.test.ts, tickets/backlog/2026-12-12-apple-pay-banco-sin-doble-aviso.md, tickets/done/2026-12-12-apple-pay-banco-sin-doble-aviso.md, capturas/2026-12-12-apple-pay-banco-sin-doble-aviso/
esfuerzo: high
cierre: cierra-sola
card: YAL-406
---

Pedido de Jürgen (12-dic, 08:10 Lima, t2379u) y decisión suya de las 08:24 (t2381u): **el doble aviso se resuelve en el servidor, no en el teléfono.** Es la pieza 2a de 3 del refinamiento urgente de las Live Activities (las otras: cuenta/categoría y cierre de la tarjeta, ya encolada, y maquetas del rediseño; no las hagas). Le sigue la 2b (`live-activity-actualizar-y-cerrar-por-push`), que usa lo que dejes aquí.

## Lo que vio Jürgen
Pagó S/ 954.00 con Apple Pay en «El Pv Miraflores». Con la tarjeta de Apple Pay todavía en pantalla llegó el movimiento del banco (BCP) de ese mismo pago: saltó una notificación inmediata («Nuevo movimiento del banco: S/ 954.00 en El PV. Tócalo para revisarlo»), llegaron **dos**, y después salió la de Apple Pay. El mismo gasto se ve dos o tres veces. Lo que quiere: que si el banco avisa de un pago que Yala ya conoce por Apple Pay, **no salga la notificación del banco**.

## Qué ya existe y por qué no bastó (hechos de `origin/2.4`)
- La regla fija «¿es el mismo consumo?» ya existe (no es IA): `Yala/App/Logic/InboxMatchLogic.swift`, importe ±0,01 con la misma moneda, hasta 6 h con hora en los dos (con solo el día, ese día o el siguiente), comercio parecido por palabras (vacío no resta), cuenta o últimos 4, una sola vez por fuente. La Bandeja la usa al abrir la app para unir los borradores, y la extensión `YalaNotificacionSinDuplicar` solo reescribe el texto del push.
- El correo del banco llega al Worker (`gateway/src/mail/email.ts`, `processIncomingMail`), se lee con IA, se deja en la cola D1 (`insertDraftOnce`) y **justo después** `notifyBankMailDraft` (`gateway/src/mail/notify.ts`) manda una alerta APNs a cada token de la cuenta (`listMailPushTokens`, KV). En ese momento el gateway **no sabe nada del pago de Apple Pay**, que vive solo en el teléfono (cola `ApplePayPendingStore`) hasta que la app abre.
- `apns.ts` (`sendPush`) no manda `apns-collapse-id`; `notify.ts` solo usa `thread-id`. Dos avisos iguales llegan como dos.
- El intent de Apple Pay es `ApplePayTransactionIntent` en `Yala/App/Intents/QuickExpenseIntent.swift`: encola con `ApplePayPendingStore.append`, calcula el monto y la moneda del aviso (`notifAmount`, `notifCurrency`) y abre la tarjeta con `LiveActivities24ApplePay.abrirConRespaldo`. Esa última pieza es de la otra sesión (P1): **no edites `Yala/App/Logic/LiveActivities24/` ni `ApplePayDraftService.swift`**.
- El cliente del gateway ya autentica con sesión y attest: `Yala/Services/BankEmail/BankEmailClient.swift` (`send`, mismas rutas que `/mail/*`, guard `requireUserAndAttest`).

## Qué se pide
**Servidor (`gateway/`)**
1. **Registrar el gasto pendiente.** Ruta nueva `POST /mail/applepay-pendiente` (con `requireUserAndAttest`, igual que `/mail/context`), cuerpo: un `id` (el de la entrada de la cola, `NotificacionesQueSeLimpian.referenciaApplePay`), importe con signo, moneda (si es ambigua, `null`), comercio (como lo manda Apple Pay, recortado a 40), tarjeta o últimos 4, y la hora exacta. Guárdalo en una tabla D1 nueva `applepay_pendiente` (migración `0009_applepay_pendiente.sql`; D1 y no KV porque la lectura tiene que ser consistente al segundo) con caducidad de 6 h (la ventana fuerte del emparejador) y limpieza de lo caducado. Idempotente por `id`. Mínimo de datos, sin logs de importe ni comercio, y se borra con `deleteMailData` (borrado de cuenta).
2. **Dejar el canal listo para la pieza 2b** (que depende de esta): la tabla ya trae las columnas, sin usarlas, para el token de la Live Activity (`activity_push_token`), el estado ya traducido que la app quiere mostrar al confirmar el banco (`estado_confirmado`, JSON), el estado final de la tarjeta al vencer (`estado_vencido`, JSON), `vence_en` (epoch ms), `confirmado_en` y `cerrado_en`. Así Dan aplica **una sola migración**. La ruta acepta esos campos opcionales y los guarda tal cual, sin interpretarlos.
3. **Emparejar al llegar el correo del banco.** Un módulo `match.ts` que reproduce **solo la parte fuerte** de `InboxMatchLogic` (gasto con gasto; importe ±0,01 y misma moneda dicha en los dos; ≤ 6 h con hora, o ese día o el siguiente si el correo solo trae el día; comercio parecido con las mismas palabras de ruido y la regla de «una palabra compartida o de 4+ letras contenida»; últimos 4 si los dos los traen y se contradicen, no casa; uno a uno: un pendiente casa con **un** correo). Un correo de ingreso nunca casa. Lo dudoso **no** suprime nada. Para que no se desfase del original, deja una tabla de casos compartida (los mismos casos en una prueba del gateway y en una de Swift) y cita la fuente en el comentario.
4. **Si casa, no mandar la notificación del banco.** En `processIncomingMail`, tras guardar el borrador en la cola (la Bandeja debe seguir recibiéndolo y uniéndolo como hoy) y **antes** de `notifyBankMailDraft`: busca un pendiente que case; si lo hay, márcalo `confirmado_en`, no mandes el aviso y no mandes nada más (la actualización de la Live Activity por push es la pieza 2b). Cualquier error o duda: el aviso sale como hoy.
5. **`apns-collapse-id`:** añade `collapseId` opcional a `ApnsPushRequest`/`sendPush` (máx. 64 bytes) y úsalo en el aviso del banco con un id derivado del movimiento (importe, comercio normalizado y día, con hash) para que dos avisos iguales de un mismo teléfono se junten. Averigua además por qué llegaron dos y deja la causa en el ticket: ¿dos tokens del mismo teléfono (`ios-prod` e `ios-sandbox`, o uno viejo; `MAIL_PUSH_MAX_TOKENS` es 10) o dos correos del banco por el mismo pago? Si hay tokens repetidos, desduplícalos por valor al mandar; si son dos correos, que el segundo mismo-importe-mismo-comercio dentro de unos minutos no vuelva a avisar.
6. Tests del gateway: ruta nueva (guard, validación, idempotencia, caducidad), emparejamiento (casa; importe distinto; comercio distinto; más de 6 h; ingreso; dos correos para un pendiente), que el correo que casa deja el borrador y **no** manda push, que el que no casa manda como hoy, el collapse-id y la desduplicación de tokens, y que ni el importe ni el comercio se loguean. Extiende `mail.fakeD1.ts` y `aviso-banco-push.test.ts`.

**App**
7. Tras `ApplePayPendingStore.append` y antes de abrir la tarjeta, el intent registra el pago en el gateway con un método nuevo de `BankEmailClient` (con tiempo límite corto: el intent tiene poco presupuesto y **nunca** debe retrasar la tarjeta ni el aviso de hoy). **Paso 0:** mide si el intent, con la app cerrada y el teléfono bloqueado, puede obtener el token de sesión y el attest (Llavero, `AttestSessionProvider`). Si puede, registra en el acto. Si no, deja el registro en el App Group y envíalo en la próxima ejecución (y dilo en el cierre: en ese caso la deduplicación solo vale cuando la app ya había corrido, y el respaldo de la extensión sigue como hoy). Sin sesión de nube, sin correo del banco configurado o con el gateway caído: no se registra nada y todo sigue igual.
8. Pruebas Swift en `YalaTests/BankEmail/ApplePayPendienteServidor/`: el cuerpo que se manda (importe con signo, moneda ambigua = null, últimos 4), el límite de tiempo, el comportamiento sin sesión y la tabla de casos compartida del emparejador.

## Que NO hay que tocar
La Live Activity y su diseño, `Yala/App/Logic/LiveActivities24/`, `ApplePayDraftService.swift`, la extensión `YalaNotificacionSinDuplicar` (queda como respaldo, fuera de esta pieza), `InboxMatchLogic.swift` (solo se lee), `project.pbxproj`, `worker.ts`, `wrangler.toml` y todo lo que no esté en `toca:`.

## Como se sabe que esta bien
- [ ] Con Apple Pay registrado, un correo del banco del mismo pago (importe, comercio parecido, dentro de la ventana) deja su borrador en la cola, **no manda notificación**, y al abrir la app la Bandeja muestra un solo gasto con sus dos fuentes.
- [ ] Un correo de otro gasto, de ingreso, con otro importe o fuera de ventana avisa exactamente como hoy.
- [ ] Dos avisos iguales no llegan dos veces (collapse-id y desduplicación), y la causa de los dos pushes queda escrita.
- [ ] Sin sesión, sin gateway o con la migración sin aplicar, la app y el gateway se comportan como hoy.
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
Ticket de backlog y nota en `tickets/done/` con los nombres de `toca:`, con la sección **«Para Dan»** (migración `0009` con su comando de D1 para producción y staging, orden: migración primero y Worker después, cómo probar con un correo de ejemplo y qué mirar en los logs sin ver datos) y **«Para Jürgen»** (guion de prueba real con un pago suyo y su correo del banco). Artifact visual con el antes y el después (qué recibe quien paga con Apple Pay y le llega el banco). Card YAL-406 a «in qa» a nombre de Jürgen. Di en el cierre que la pieza 2b queda desbloqueada.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

Medido en `origin/2.4` (e499e9ec56), Mini:

1. **¿Puede el intent conseguir sesión y attest con el teléfono bloqueado?** Medido en código, no en device:
   - Sesión de nube: el refresh token vive con `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`
     (`CloudAuthKeychainStorage.swift:43`) ⇒ se lee bloqueado, tras el primer desbloqueo. Refrescar el access token
     pide red, nada más.
   - Attest: el `keyId` de App Attest vive en `KeychainService` con `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`
     (`KeychainService.swift:82`) ⇒ **bloqueado y sin token en memoria, no hay attest**; producción (`enforce`)
     respondería 401. Desbloqueado (lo normal tras pagar con Face ID) o con el token aún en memoria, sí.
   - ⇒ Las dos cosas: **registra en el acto** con tiempo límite corto (2,5 s, en una tarea aparte que no retrasa la
     tarjeta ni el aviso) y, si falla por algo que se puede reintentar (red, attest, 5xx), **deja el registro en el
     App Group** y lo manda la siguiente ejecución del intent. El envío al abrir la app queda fuera: el servicio que
     corre al abrir (`BankEmailDraftService`) no está en `toca:`. Sin sesión de nube, sin correo del banco configurado
     o con la nube apagada: no se registra nada.
2. **Fecha del correo**: la lectura solo da el día (`YYYY-MM-DD`). El día del pago se cuenta con el huso del teléfono,
   que la app manda (`utc_offset_min`). Sin fecha en la lectura, cuenta la hora de llegada del correo (≤ 6 h).
3. **Cuenta**: el servidor no conoce la cuenta de la app; solo los últimos 4. Contradichos ⇒ no casa; si falta alguno,
   no resta (lo dice el encargo, más laxo que `InboxMatchLogic`, que con cuenta desconocida queda en dudoso).
4. **Comercio vacío no resta** (como el original). Lo dudoso no suprime nada.
5. **Dos correos del mismo pago**: antes de avisar se mira si hay otro borrador de la cuenta de los últimos 10 min con
   el mismo tipo, importe (±0,01), moneda, comercio normalizado y día. Si lo hay, no se avisa (se haya avisado el
   primero o se haya callado por Apple Pay). Precio: dos cafés iguales en el mismo sitio en 10 min avisan una vez (los
   dos llegan a la Bandeja).
6. **`apns-collapse-id`**: `bm-` + 32 hex de SHA-256 de `tipo|importe|moneda|comercio normalizado|día`.
7. **Tokens repetidos**: en el KV ya no pueden repetirse por valor (la clave es el token en minúsculas). Se desduplica
   igual al mandar, por si acaso. La causa de los dos avisos no se puede medir sin los logs de producción: se deja
   inferida en el ticket con cómo confirmarla (canario `bankMailPushDelivered`).
8. **Fuera del `toca:`, a sabiendas**: una línea en `gateway/src/mail/store.ts` (`deleteMailData` llama al borrado del
   pendiente, como pide el encargo) y `qa/coverage/bank-email-forwarding.json` (índice obligatorio al tocar `Yala/`).
   La tabla de casos compartida va en `YalaTests/BankEmail/ApplePayPendienteServidor/casos-emparejador.json` y la lee
   también la prueba del gateway.
9. **Migración sin aplicar**: cada lectura y escritura de `applepay_pendiente` va en `try/catch`; un error = el aviso
   sale como hoy. La ruta responde 503 y la app lo trata como pasajero.
