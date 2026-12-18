Yala
# Live Activity para gastos del correo del banco · Parte 2: app y aviso con pulsación larga
---
toca: Yala/App/Logic/LiveActivities24/LiveActivities24Atributos.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Correo.swift, Yala/App/Logic/LiveActivities24/LiveActivities24PushToken.swift, Yala/App/Intents/LiveActivities24/LiveActivities24Intents.swift, YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift, YalaWidgets/YalaWidgetsBundle.swift, YalaNotificacionAprobar/Info.plist, YalaNotificacionAprobar/NotificationViewController.swift, YalaNotificacionSinDuplicar/NotificationService.swift, Yala/App/Logic/Avisos24/Avisos24Envio.swift, Yala/App/Logic/LiveActivities24/LiveActivities24CorreoTextos.swift, YalaTests/LiveActivityCorreoBanco/, docs/propuestas/live-activity-correo-banco/app.md, tickets/backlog/2026-12-17-live-activity-correo-banco-app.md, tickets/done/2026-12-17-live-activity-correo-banco-app.md
cierre: cierra-sola
esfuerzo: high
card: YAL-561
escrito: 2026-12-17
pruebas-ui: si
---

Fecha: 2026-12-17

Escrito: 2026-12-17 14:25 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Pedido de Jürgen del 17-dic, 14:15 Lima, en el chat de Frank (decisión t2451u): «Los gastos que van a bandeja desde el correo, ¿pueden generar live activity como lo hace el de Apple Pay? Para permitir la aprobación rápida. Hay que meter eso en cola, y que cuando pasen los minutos se cambie el live activity por la notificación que tiene el Touch 3D, que permite también aprobar desde ahí.» Son dos partes que corren en paralelo: la 1 (servidor, YAL-560) y la 2 (app, YAL-561). Unas 2 h cada una.

## Contexto (lo que hay hoy en origin/2.4)
- **Apple Pay:** la tarjeta la abre la propia app desde el intent de Apple Pay (`Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift`, `LiveActivities24Gestor.swift`): «Registramos tu gasto», monto, comercio · tarjeta, cuenta y categoría sugeridas, con «Guardar» (lo guarda sin abrir Yala) y «Editar». Vive 5 minutos sin uso; luego sale la notificación de respaldo, que hoy programa el teléfono. El servidor solo la cambia o la cierra con el token de la actividad (`gateway/src/mail/liveactivity.ts`, tabla D1 `applepay_pendiente`, cron de cada minuto, bandera `LIVEACTIVITY_PUSH` aún en "off").
- **Correo del banco:** el gateway lee el correo, deja el borrador en la cola y manda un aviso visible al momento (`gateway/src/mail/notify.ts`, tokens en KV con `listMailPushTokens` de `gateway/src/mail/store.ts`). Ese aviso NO tiene categoría: al mantenerlo pulsado no ofrece aprobar. La extensión `YalaNotificacionSinDuplicar` puede cambiar su texto.
- **Aviso con pulsación larga («Touch 3D»):** existe para el pago automático: categorías `yala.avisos24.pagoListo / pagoIncompleto / pagoNoGuardado` (`Yala/App/Logic/Avisos24/Avisos24Envio.swift`) y la extensión de contenido `YalaNotificacionAprobar` (chips de cuentas y categorías, «Aprobar» con Face ID, «Cambiar en Yala»). Hoy dibuja una ficha que arma la app al programar el aviso local.
- **Lo que falta:** que el servidor pueda ABRIR una Live Activity con la app cerrada. Eso es ActivityKit push-to-start (iOS 17.2+; Yala pide iOS 26, así que siempre se puede). Hoy no hay ningún token de push-to-start en el repo.
- **Límites reales de iOS:** el token de push-to-start solo existe después de que el teléfono abrió Yala una vez (tras instalar o actualizar) con las Live Activities permitidas; iOS puede frenar inicios por push si son muchos; para cerrarla desde el servidor hace falta el token de la actividad, que iOS entrega a la app despertándola en segundo plano (si no llega, la tarjeta pasa a «vieja» a los 5 min con `stale-date` y el aviso de respaldo sale igual).

## Contrato entre las dos partes (fijo: no lo cambies sin anotarlo en «Decidido sin consultar»)
Las dos partes corren en paralelo y no se esperan; este contrato es el mismo en los dos encargos.

1. **Bandera:** `LIVEACTIVITY_CORREO = "off"` en `gateway/wrangler.toml` (staging y producción). Con ella apagada, o sin la llave de APNs, todo sigue como hoy.
2. **Rutas nuevas del gateway** (autenticadas igual que las otras `/mail/*`):
   - `POST /mail/liveactivity/inicio-token` · cuerpo `{ "token": "<hex>", "sandbox": bool, "plantilla": Plantilla }`. Guarda el token de push-to-start de ese teléfono con la plantilla (KV por usuario y token, TTL 60 días, como mucho 10 por cuenta, igual que los tokens del aviso del banco). Responde `{ "ok": true, "encendido": bool }`.
   - `POST /mail/liveactivity/actividad-token` · cuerpo `{ "draftId": "<id>", "token": "<hex>", "sandbox": bool }`. El token de esa actividad, para poder cerrarla.
   - `POST /mail/liveactivity/usada` · cuerpo `{ "draftId": "<id>", "resultado": "guardado" | "editado" }`. La tarjeta se usó: el servidor ya no manda cierre ni aviso de respaldo.
3. **Plantilla** (textos ya traducidos por la app en SU idioma, porque la tarjeta no traduce y el servidor tampoco): `{ "cabecera", "titulo", "guardar", "guardarAccesible", "editar", "editarAccesible", "aprobarEnYala", "elegirEnYala", "resumenAccesible", "avisoTitulo", "avisoCuerpo", "mascota": bool }`. `resumenAccesible` y `avisoCuerpo` llevan los huecos `{monto}` y `{comercio}`; el servidor los llena (monto con `formatNoticeAmount` de `notify.ts`).
4. **Push de inicio** (`apns-push-type: liveactivity`, topic `<bundle>.push-type.liveactivity`, prioridad 10): `aps.event = "start"`, `"attributes-type": "TarjetaBancoCorreoAtributos"`, `"attributes": { "referencia": "mail:<draftId>", "mascota": bool }`, `"content-state"` = un `TarjetaVivaEstado` (mismos nombres de campo que `Yala/App/Logic/LiveActivities24/LiveActivities24Atributos.swift`; `relojDesde` y `progreso` se omiten), `"stale-date"` = ahora + 5 min, `"input-push-token": 1` y `alert` con `avisoTitulo` / `avisoCuerpo` ya llenos.
   - Estado: `tono "accion"`, `icono` el mismo que la tarjeta de Apple Pay, `cifra` el monto, `detalle` el comercio, píldoras con la cuenta y la categoría sugeridas por la lectura (solo si superan el mismo umbral de confianza que ya usa la app; si no, una píldora `elegirEnYala` con tono `saber`), `compacto` el monto corto.
   - Botones: con cuenta sugerida, `guardar` (principal, `accion: "guardarCorreo"`) y `editar` (`accion: "abrir"`, `enlace: "yala://inbox/mail/<draftId>"`); sin cuenta sugerida, solo `aprobarEnYala` (principal, `abrir`, mismo enlace). `enlace` de la tarjeta entera, el mismo.
5. **Respaldo a los 5 minutos sin uso** (el cron de cada minuto que ya existe en `gateway/src/index.ts`): un `end` con retiro inmediato por el token de la actividad si lo hay, y el aviso de hoy del correo del banco (mismos `loc-key`, `thread-id` y `yala`) con `"category": "yala.avisos24.correoBanco"` y `mutable-content`.
6. **Sin tarjeta posible** (bandera apagada, sin token de inicio, ingreso en vez de gasto, o APNs rechaza el start): el aviso de hoy, en el acto, también con `"category": "yala.avisos24.correoBanco"`.
7. **Se mantiene igual:** solo gastos (los ingresos siguen con su aviso de hoy, sin categoría nueva); si el gasto ya llegó por Apple Pay o es el segundo correo del mismo pago (`hasRecentTwinDraft` y el emparejamiento de 2.4), no hay tarjeta ni aviso nuevo, como hoy. Nunca se loguea monto, comercio ni token.

## Qué se pide (solo app y extensiones)
1. **Atributos:** `TarjetaBancoCorreoAtributos` (`referencia`, `mascota`) en `LiveActivities24Atributos.swift`, con `ContentState = TarjetaVivaEstado`, y la acción `guardarCorreo` en `TarjetaVivaAccion`. Debe decodificar exactamente el JSON del contrato (prueba con un payload de ejemplo).
2. **Tarjeta:** su `ActivityConfiguration` en `YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift` (registro en `YalaWidgetsBundle.swift`), reusando la vista de la tarjeta de Apple Pay tal cual: mismo diseño índigo, logo, mascota, isla y textos de botones. Mobbin solo como referencia si algo visual queda sin decidir; no se inventa diseño nuevo.
3. **Token de push-to-start:** en `LiveActivities24PushToken.swift`, escuchar `Activity<TarjetaBancoCorreoAtributos>.pushToStartTokenUpdates` y registrarlo con la plantilla traducida (idioma de la app, `LanguageManager`) en `/mail/liveactivity/inicio-token`; volver a registrarlo si cambia el idioma, la preferencia de la mascota o el token. Solo con sesión iniciada y el correo del banco conectado.
4. **Token de la actividad:** para cada tarjeta abierta por push, escuchar `pushTokenUpdates` y mandarlo a `/mail/liveactivity/actividad-token` con el `draftId` de la referencia.
5. **Guardar sin abrir Yala:** el `LiveActivityIntent` de `guardarCorreo` trae el borrador del correo (si aún no está en la Bandeja) y lo aprueba con la cuenta y categoría sugeridas, igual que hace «Guardar» de Apple Pay; si la app no tiene su almacén abierto, deja el pedido en la cola del App Group y se aplica al abrir Yala (mismo patrón que `ApplePayDraftService.processPending`). La tarjeta enseña el resultado 2 minutos y se va; se avisa a `/mail/liveactivity/usada` con `guardado` (y con `editado` al tocar Editar). Si el borrador pide formulario, no se guarda solo: abre Yala en él.
6. **Aviso con pulsación larga:** categoría `yala.avisos24.correoBanco` registrada en `Avisos24Envio.todas()` con los botones Aprobar (Face ID con el teléfono bloqueado) y «Cambiar en Yala», y sumada a `UNNotificationExtensionCategory` de `YalaNotificacionAprobar`. La extensión `YalaNotificacionSinDuplicar` arma la ficha que necesita `YalaNotificacionAprobar` a partir del payload del aviso (monto, comercio, cuenta y categoría sugeridas) y de lo que la app ya deja en el App Group (cuentas y categorías más usadas; si hoy no lo deja, que la app lo apunte al ir a segundo plano). Aprobar aplica lo elegido con la misma cola que el pago automático. Sin ficha posible, el aviso se ve como hoy.
7. **Textos nuevos** (si hacen falta para la plantilla, la tarjeta o el aviso) en los 16 idiomas de la app, con su accesor en `LiveActivities24CorreoTextos.swift`.
8. **Pruebas** en `YalaTests/LiveActivityCorreoBanco/`: decodificación del payload del contrato, plantilla en dos idiomas, Guardar con y sin almacén abierto, aviso con y sin ficha, categoría registrada; y una de interfaz de la tarjeta con un estado simulado si el patrón de `LiveActivities24PruebaUI.swift` lo permite. Simular el start con `xcrun simctl push` en el simulador.
9. `docs/propuestas/live-activity-correo-banco/app.md`: qué se construyó y cómo probarlo.

## Qué NO hay que tocar
- El gateway (Parte 1). La tarjeta de Apple Pay, su intent y su lógica (solo reusar su vista). Las tarjetas de pago, presupuesto y voz. El aviso del pago automático, salvo sumar la categoría nueva a la extensión.
- Nada en el esquema de iCloud de producción (solo Development). Nada de App Store Connect. Datos reales de Jürgen.

## Cómo se sabe que está bien
- En el simulador, un push de start simulado abre la tarjeta con monto, comercio, cuenta y categoría; Guardar deja el gasto aprobado en la Bandeja, también con la app cerrada.
- El aviso del correo del banco, al mantenerlo pulsado, muestra los chips y Aprobar; Aprobar guarda el gasto.
- Sin Live Activities permitidas, todo sigue como hoy.
- Pruebas nuevas en verde y la suite completa de la app una sola vez antes del PR.
- Capturas antes y después (tarjeta en pantalla bloqueada e isla, y el aviso con pulsación larga), en claro y oscuro, en `capturas/`.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con la tarjeta, la isla y el aviso con pulsación larga en claro y oscuro, el antes y el después, y lo que falta para encenderlo (Parte 1 desplegada por Dan). El cierre lo enlaza.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido; después enciende, corre cada prueba filtrada con `test-without-building -only-testing:…` y apaga. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador y no reintentes en bucle. Reglas del iPhone 14 (cuenta real de Jürgen con TestFlight):
  - Nunca instales un build Debug encima del Yala de TestFlight: solo Debug-Dev.
  - No toques datos reales ni modifiques los existentes. Los datos de prueba se llaman «PRUEBA-…» y se borran antes de cerrar (la lista de lo creado y borrado va en el cierre).
  - Nada en Compartido ni en grupos. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight. No conectes ni desconectes integraciones reales. Ningún pago real.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
  - Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Las contraseñas y los códigos nunca van a un chat ni a un archivo.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o la más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Lo que pueda gastar dinero (API de pago, créditos de uso, servicios con cobro) NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Nada se despliega ni se aplica desde la sesión: ni gateway (Cloudflare), ni migraciones D1, ni Supabase, ni la bandera. Lo hace Dan después, con el visto bueno de Jürgen y la nota del cierre.
- Si algo de este encargo contradice la card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR (tampoco el de la otra parte).
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Part of YAL-561`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`qa/coverage/*.json`, `tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- Al empezar, crea `tickets/backlog/2026-12-17-live-activity-correo-banco-app.md` (card YAL-561); al cerrar, pásalo a `tickets/done/2026-12-17-live-activity-correo-banco-app.md` con qué se hizo, capturas, nota para Dan y «Decidido sin consultar».
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.
- Termina con /cerrar-total.

## Paso 0

Decisiones tomadas antes de escribir código (sin consultar; lo menor va también en el PR):

1. **Enlace de la tarjeta.** El servidor manda siempre `yala://inbox/mail/<id>`. La app no tiene ese destino y Yala Dev usa
   otro esquema. La tarjeta lo convierte al pintarla a `<esquema del build>://live?d=inbox/mail/<id>&r=mail:<id>`, el mismo
   enlace de las otras tarjetas. Así «Editar» y tocar la tarjeta siguen el camino del aviso, y `alTocar` la cierra.
2. **Guardar, con Yala arrancada.** Trae la cola del correo, busca el borrador y lo aprueba con
   `LiveActivities24ApplePay.aprobar`. Si pide formulario o le falta algo, la tarjeta pasa a «Aprobar en Yala».
3. **Guardar, con Yala cerrada.** El pedido queda en el App Group (7 días) y se cumple al abrir. La tarjeta dice
   «guardado» solo si traía cuenta y categoría; si no, pasa a «Aprobar en Yala».
4. **Traer la cola en segundo plano.** El push no la trae (decisión previa: el acuse borra del servidor). Aquí sí, porque lo
   pide la persona. Después se espera hasta 6 s el ciclo de nube para que el registro suba.
5. **`usada`** se avisa con `guardado` al guardar y con `editado` al tocar la tarjeta. Un fallo no se reintenta.
6. **Ficha del aviso.** El servidor manda NOMBRES. La extensión los casa con las cuentas y categorías que la app apunta en el
   App Group. Sin cuenta casada, sin opciones o con un ingreso, el aviso se ve como hoy.
7. **«Recordar en 1 hora»** no sale en el aviso del correo: el encargo pide solo Aprobar y «Cambiar en Yala».
8. **Aprobar el aviso** usa la cola del pago automático con clave `mail:<id>`. La app la traduce al borrador antes de aplicarla.
9. **Salir de la cuenta** borra lo nuevo del App Group (`clearDeliveredNotifications`). No hay ruta para borrar el token de
   inicio en el servidor: caduca a los 60 días. Se anota como pendiente del servidor.

Ficheros fuera del `toca:`: `Yala.xcodeproj/project.pbxproj` (ficheros compartidos con las extensiones),
`LiveActivities24Puente.swift` y `LiveActivities24Gestor.swift` (caso nuevo), `BankEmailClient.swift` (tres rutas),
`Yala/Services/NotificationService.swift` (Aprobar del correo), `AppBootstrapper.swift` (arrancar la escucha),
`Avisos24AprobarApp.swift` (opciones), `LiveActivities24.strings` y `YalaNotificacionAprobar`. Son ampliaciones puntuales.
