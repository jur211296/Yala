Yala
# Live Activity para gastos del correo del banco · Parte 1: servidor
---
toca: gateway/src/mail/liveactivityCorreo/, gateway/src/mail/notify.ts, gateway/src/mail/email.ts, gateway/src/mail/routes.ts, gateway/src/push/apns.ts, gateway/src/index.ts, gateway/wrangler.toml, gateway/migrations/0010_correo_tarjeta.sql, gateway/test/liveactivity-correo.test.ts, docs/propuestas/live-activity-correo-banco/servidor.md, tickets/backlog/2026-12-17-live-activity-correo-banco-servidor.md, tickets/done/2026-12-17-live-activity-correo-banco-servidor.md
cierre: cierra-sola
esfuerzo: high
card: YAL-560
escrito: 2026-12-17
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

## Qué se pide (solo servidor)
1. Las tres rutas del contrato (código nuevo en `gateway/src/mail/liveactivityCorreo/`; en `routes.ts` / `index.ts` solo el registro), con validación de cuerpo y topes de tamaño como las demás rutas de `/mail`.
2. `gateway/src/push/apns.ts`: `LiveActivityEvent` suma `"start"` y `liveActivityPayload` acepta `attributes-type`, `attributes`, `stale-date`, `input-push-token` y `alert`, sin romper lo que usa la tarjeta de Apple Pay. Respeta el tope de 4 KB: si el estado no cabe, sin tarjeta y aviso de hoy.
3. Al entrar un gasto del correo del banco (donde hoy se llama al aviso), si la bandera está encendida y la cuenta tiene token de inicio: arma el estado con la plantilla, manda el start a cada token de inicio y guarda la fila en una tabla D1 nueva (`gateway/migrations/0010_correo_tarjeta.sql`: usuario, borrador, abierta, vence, token de la actividad, usada, cerrada, aviso enviado). Si ningún start sale, el aviso de hoy en el acto (punto 6 del contrato). Tokens que APNs da por muertos (410, `BadDeviceToken`, `Unregistered`) se borran.
4. En el cron de cada minuto (junto a `cerrarTarjetasVencidas`, sin tocarlo): las filas vencidas sin usar mandan el `end` y el aviso de respaldo con la categoría, una sola vez, reclamando la fila antes de mandar (mismo patrón idempotente de `liveactivity.ts`: `UPDATE … WHERE … IS NULL`, reintento si falla algo pasajero, hasta 30 min).
5. `/usada` marca la fila y cancela el respaldo; si llega después del aviso, no hace nada.
6. Bandera `LIVEACTIVITY_CORREO = "off"` en las dos secciones de `wrangler.toml`; el cron no toca D1 con ella apagada.
7. Pruebas en `gateway/test/liveactivity-correo.test.ts`: payload del start exacto (contrato), plantilla con huecos llenos, sin cuenta sugerida, estado demasiado grande, vencida → end + aviso con categoría una sola vez, usada → nada, bandera apagada → aviso de hoy con categoría, ingreso → aviso de hoy sin categoría, token muerto borrado, Apple Pay o segundo correo → nada nuevo.
8. `docs/propuestas/live-activity-correo-banco/servidor.md`: el contrato tal como quedó y la nota para Dan.

## Qué NO hay que tocar
- La app iOS, el widget y las extensiones (Parte 2). La tarjeta de Apple Pay, `applepay_pendiente` y su cierre por push. El emparejamiento con Apple Pay y la regla del segundo correo. Los ingresos. La lectura del correo y la propuesta de cuenta/categoría.
- Producción y despliegues: nada se despliega, ni se aplica la migración, ni se enciende la bandera. Ningún push real a teléfonos reales desde la sesión.
- Datos reales de Jürgen.

## Cómo se sabe que está bien
- Las pruebas nuevas y la suite del gateway en verde (`npm test` en `gateway/`), y `tsc` sin errores.
- Con la bandera apagada, el comportamiento es el de hoy salvo la categoría en el aviso de gastos (probado).
- Nota para Dan en el cierre, en el cuerpo del PR y en `servidor.md`: migración 0010 (staging y luego producción), bandera `LIVEACTIVITY_CORREO` por entorno, que el cron ya existe, que la Parte 2 debe estar en un build de TestFlight antes de encender en producción, y el orden de despliegue.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el flujo: correo → tarjeta → 5 min → aviso con pulsación larga, los payloads de ejemplo (sin datos reales) y la nota para Dan. El cierre lo enlaza.
- No hay cambio visual en esta parte: no hacen falta capturas.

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
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Part of YAL-560`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`qa/coverage/*.json`, `tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- Al empezar, crea `tickets/backlog/2026-12-17-live-activity-correo-banco-servidor.md` (card YAL-560); al cerrar, pásalo a `tickets/done/2026-12-17-live-activity-correo-banco-servidor.md` con qué se hizo, capturas, nota para Dan y «Decidido sin consultar».
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.
- Termina con /cerrar-total.
