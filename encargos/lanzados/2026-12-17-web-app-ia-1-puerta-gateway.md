Yala
# Yala web IA: puerta de IA en gateway y Worker con sesión web, plan Pro y cuota compartida (6/9)
---
toca: gateway/src/web/aiGateway.ts, gateway/src/index.ts, gateway/src/ai/handler.ts, gateway/test/web-ai-gateway.test.ts, webapp/wrangler.toml, webapp/src/worker/env.ts, webapp/src/worker/ia.ts, webapp/src/worker/app.ts, webapp/test/ia/puerta.test.ts, tickets/backlog/2026-12-17-web-app-ia-1-puerta-gateway.md, tickets/done/2026-12-17-web-app-ia-1-puerta-gateway.md
depende: Yala/web-app-escritura-directa-5-planificacion
cierre: cierra-sola
esfuerzo: high
card: YAL-578
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 6 de 9 — inicio de los bloques de IA para la app web oficial (autorizado por Jürgen en `t2458u`). Card YAL-578 (https://linear.app/yala-pe/issue/YAL-578). Depende de la parte 5 (`web-app-escritura-directa-5-planificacion`). Unas 2 h.

## Contexto
- Hoy todas las tareas de IA (`chat.explore`, `photo.read`, `voice.transcribe`, `text.parse`, `insights.*`, `trends.summary`, `budgets.suggest`, etc.) viven en `gateway/src/ai/`, pero sus rutas públicas `/v1/chat/completions` y `/v1/audio/transcriptions` exigen App Attest + StoreKit (exclusivo de iOS).
- Para Grupos, la web ya usa un service binding interno del Worker hacia un `WorkerEntrypoint` del gateway (`WebGroupsWriter` en `gateway/src/web/groupsWriter.ts`).
- Necesitamos el mismo patrón limpio para IA (`WebAIGateway`), autenticando al usuario con su JWT `yala_web`, validando su plan Pro desde Supabase (`gateway/src/sync/entitlement.ts`) y compartiendo el mismo bucket de cuota por cuenta (`sub:<user_id>` en `RateLimiter`) sin debilitar ni romper App Attest ni StoreKit para iOS.

## Qué se pide
1. **Gateway (`gateway/src/web/aiGateway.ts`, `gateway/src/index.ts`, `gateway/src/ai/handler.ts`):**
   - Crea `WebAIGateway` (`WorkerEntrypoint<Env>`) y expórtalo en `gateway/src/index.ts`.
   - Valida el JWT del usuario (`verifyUserToken`) exigiendo rol `yala_web` (si trae el rol viejo, devuelve `{ ok: false, error: "role" }` para que la web renueve una vez).
   - Resuelve el entitlement Pro/Free desde Supabase (`gateway/src/sync/entitlement.ts`) y aplica la misma política y cuota compartida por usuario (`sub:<user_id>` en `RateLimiter` / `gateAIRequest`, con `refundQuota` si el proveedor falla y soporte de `notePairing` para voz).
   - Expone métodos tipados para invocar tareas de chat (`runChatTask`) y transcripción (`runTranscriptionTask`) sobre las tareas permitidas de `gateway/src/ai/tasks.ts` (`chat.explore`, `chat.suggestions`, `photo.read`, `voice.transcribe`, `text.parse`, `receipt.photo`, `receipt.transcribe`, `receipt.voice`, `insights.cards`, `insights.cashflow`, `insights.deviation`, `trends.summary`, `insights.ants`, `budgets.suggest`), reutilizando la lógica de `handler.ts`/`routes.ts`/`explore/loop.ts`/`usage.ts` sin duplicar proveedores ni romper las rutas `/v1/*` de iOS.
2. **Webapp Worker (`webapp/wrangler.toml`, `webapp/src/worker/env.ts`, `webapp/src/worker/ia.ts`, `webapp/src/worker/app.ts`):**
   - Declara el service binding `GATEWAY_WEB_AI` (staging y producción) en `webapp/wrangler.toml` y `env.ts`.
   - Crea `webapp/src/worker/ia.ts` con el cliente de invocación, renovación de token `yala_web` (1 intento), y mapeo HTTP limpio (`pro_required` → 403, `rate` → 429, `too_large` → 413, `invalid` → 400, `disabled`/`upstream` → 503).
   - Deja conectado el despachador `handleIA` en `webapp/src/worker/app.ts` para que las partes 7 a 9 agreguen sus rutas sin chocar.
3. **Pruebas (`gateway/test/web-ai-gateway.test.ts` y `webapp/test/ia/puerta.test.ts`):**
   - Usando solo stubs/mocks locales (cero llamadas reales pagas): auth `yala_web`, verificación Pro vs Free, cuota compartida + reembolso en fallo de proveedor, rechazo de tareas no permitidas, y verificación de que las rutas `/v1/*` de iOS siguen intactas.

## Cómo se sabe que está bien
- `npm run typecheck` y `npm test` en `gateway/` en verde.
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Nota clara en el PR y en el cierre para Dan sobre el orden de despliegue (desplegar `gateway` con `WebAIGateway` antes de desplegar `webapp` con el binding `GATEWAY_WEB_AI`).

## Qué NO hay que tocar
- No toques App Attest ni la verificación StoreKit de las rutas `/v1/*` de iOS.
- No hagas llamadas reales a OpenAI, Anthropic, Gemini ni xAI.
- No toques `Yala/`, `YalaTests/`, `webapp/supabase/` ni despliegues.

## Reglas operativas
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-578`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · Tamaño** → cabe en un PR: ~12 ficheros, unas 2 h. Sin continuación.
Por qué: la lógica cara (proveedores, cuota, reembolso, registro de uso) ya existe; solo se separa su núcleo y se envuelve.

**D1 · Dónde vive la clase `WebAIGateway`** → en `gateway/src/worker.ts` (el `main` de wrangler), con la lógica en `src/web/aiGateway.ts`; `index.ts` no cambia.
Por qué: `WebGroupsReader`/`WebGroupsWriter` viven ahí porque `cloudflare:workers` no existe en Node y los tests importan `index.ts`; `worker-exports.test.ts` exige que todo entrypoint de un binding salga de `worker.ts`. Alternativa descartada: exportarla en `index.ts`, como dice el encargo (rompería los tests y no publicaría nada que `worker.ts` no reexporte). Contradicción con el encargo anotada en el cierre.

**D2 · Cómo se reutiliza `handler.ts` sin duplicar** → se separa el núcleo de `/v1/chat/completions` y `/v1/audio/transcriptions` en `runChatCompletion`/`runAudioTranscription(env, claims, headers, bytes, opts)`; las rutas del iPhone resuelven su sesión (App Attest) y llaman a ese núcleo igual que antes.
Por qué: un solo camino de proveedor, cuota, reembolso y registro de uso. Alternativa descartada: copiar el flujo en `aiGateway.ts` (dos sitios que divergen).

**D3 · De dónde sale Pro/Free** → de `account_entitlements` en el D1 del gateway (`getAccountEntitlementConReintento` + `isAccountProActive`), la fila que escribe `POST /account/entitlement`.
Por qué: es el único derecho por CUENTA que existe; el encargo dice «desde Supabase», pero esa tabla vive en D1 (contradicción anotada). Sin fila viva, Free. D1 ilegible → `upstream`.

**D4 · ¿La cuota se aplica con `ENFORCE = "observe"` (staging)?** → sí, siempre: el núcleo recibe una copia del env con `ENFORCE: "enforce"`.
Por qué: sin App Attest el límite por cuenta es parte de lo que lo sustituye (molde `withinHardLimit` de la escritura de Grupos), y cada llamada cuesta dinero. Alternativa descartada: respetar `observe` (una web de staging sin techo de gasto).

**D5 · Cubo** → `sub:<user_id>` (`accountQuotaBucket`), con la política de `policy.ts` tal cual. Free en la web: 5 notas y 5 fotos de prueba por CUENTA, recibos 5/día; chat/insights/suggestions → `pro_required`.
Por qué: lo pide el encargo y es el cubo de cuenta que ya usan las rutas `requireUser`. Nota: el iPhone cuenta la IA por dispositivo (keyId de App Attest), así que web e iPhone no comparten contador; se dice en el cierre.

**D6 · Interruptor** → `WEB_AI_GATEWAY` en `gateway/wrangler.toml`: `"on"` en staging, `"off"` en producción. Apagado → `disabled` (503 en la web).
Por qué: encender en producción gasta dinero y es de Jürgen; el despliegue de Dan no enciende nada solo. Toca `gateway/wrangler.toml` y `gateway/src/env.ts`, fuera del `toca:` (dos líneas).

**D7 · Tareas** → lista cerrada de las 14 del encargo, siempre por `X-Yala-Task` (nunca deducidas), comprobada antes de la cuota y otra vez en el núcleo (`onlyTasks`). Fuera: `chat.answer`, `chat.intent`, `chat.rewrite`, `inbox.enrich`, `insights.hero`, `legacy.passthrough`.

**D8 · Transcripción** → la web manda el audio crudo (+ tipo, idioma, términos) y el gateway arma el multipart con `model=whisper-1` (lo único que el núcleo acepta; el modelo real lo pone la fila).

**D9 · Errores** → `pro_required` (también la prueba agotada, `detail: "trial"`), `rate`, `too_large`, `invalid` (tarea, cuerpo, 4xx del proveedor), `disabled`, `upstream` (5xx/429/408 del proveedor, ya reembolsados), `token`, `role`. Web: 403/429/413/400/503/401; `role` renueva una vez.

**D10 · Despachador de la web** → `webapp/src/worker/ia.ts` con un mapa `RUTAS_DE_IA` (vacío en esta parte) y `handleIA` en `app.ts`, molde `rutasEscritura.ts`: las partes 7-9 añaden una línea al mapa sin tocar `app.ts`. Cada ruta declara alcance (viva/completa) y tope de cuerpo propio (el JSON general de 4 KB no basta para una foto).
