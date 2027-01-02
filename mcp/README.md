# mcp/ — conector de Yala para tu IA (Claude, ChatGPT, Grok)

Un servidor MCP remoto. La IA lo usa para **leer** las finanzas de un usuario en la nube de Yala —cuentas y saldos,
categorías, movimientos, resumen de un periodo, presupuestos y pagos recurrentes— y para **apuntar** un gasto o un
ingreso como borrador en la Bandeja (`apuntar_movimiento`), que el usuario confirma en la app. Contexto, decisiones y
fases: `docs/exploracion/plugin-claude-mcp.md` (§7 y §8). Cómo conectar cada IA: `CONECTAR-TU-IA.md`.

- **Worker propio** (`yala-mcp-staging`), separado del gateway: no tiene `GROUPS_ENC_KEY`.
- **El servidor OAuth de la IA es este Worker** (`@cloudflare/workers-oauth-provider`), no Supabase. La IA recibe un
  token opaco, atado a `…/mcp`, que no sirve en Supabase. Por qué: el ADR «El conector de Claude emite sus propios
  tokens» (`docs/DECISIONS.md`). Con un token de Supabase en la mano, la IA podía cambiar la cuenta.
- **Supabase queda aguas arriba.** El Worker es un cliente OAuth confidencial de Supabase: el usuario inicia sesión
  allí, y el Worker recibe una sesión con `role = yala_mcp_reader` (hook de Supabase, `qa/cloud/mcp0_0*.sql`),
  que solo tiene SELECT sobre las filas del usuario. La guarda cifrada en KV y nunca la devuelve.
- **Nada del Worker puede escribir en los datos de la cuenta:** todas sus salidas a Supabase pasan por una lista
  cerrada (`src/egress.ts`). Lo único que «escribe» es `apuntar_movimiento`, y no lo hace en Supabase: deja el
  movimiento en la cola común de borradores del gateway (la del correo y la web, `source: "ai"`) por un service binding (`CONNECTOR_DRAFTS` → clase RPC `ConnectorDrafts`, sin ruta
  pública) y la app lo recoge como borrador (ADR «Tu IA registra en Yala», `docs/DECISIONS.md`). Sin ese binding la
  herramienta no se ofrece.
- **Vueltas OAuth:** las de Claude y las de ChatGPT, exactas (`src/authorize.ts`); las demás, por `EXTRA_REDIRECT_URIS`.

## Estructura

| Ruta | Qué hace |
|---|---|
| `src/index.ts` | El `OAuthProvider`: metadatos, registro, token, revocación y enrutado. Antes, la configuración y los límites por IP |
| `src/config.ts` | Comprueba la configuración: si está mal (producción contra staging, anon key de otro proyecto, algo PENDIENTE, sin límites), 503 a todo |
| `src/ratelimit.ts` | Límites de peticiones: por IP en las páginas y en registro/token, por usuario en `/mcp` |
| `src/authorize.ts` | El permiso por cliente (`/authorize`), el login (`/oauth/consent`) y la vuelta de Supabase |
| `src/pages.ts` | Las páginas HTML con la marca de la web (logo y botones de Apple y Google en SVG), en servidor y sin JavaScript |
| `src/connections.ts` | «Conecta tu IA»: `GET /connections` y `DELETE /connections/<id>`, solo con la sesión de la app |
| `src/webConnections.ts` | Lo mismo para Yala web (YAL-884): la entrada interna `WebConnections`, solo con el token `yala_web` y sin ruta pública |
| `src/upstream.ts` | El Worker como cliente OAuth de Supabase: canje, refresh, sesión viva, login de staging |
| `src/tokens.ts` | Qué se guarda en cada conexión, cómo se renueva y cuándo caduca |
| `src/mcp.ts` | `/mcp`: comprueba la sesión de Supabase y la retira si ya no existe |
| `src/egress.ts` | La lista cerrada de lo que el Worker puede pedir a Supabase |
| `src/auth.ts` | Verifica los tokens de Supabase (firma, cliente, rol, sesión) |
| `src/server.ts` | Servidor MCP sin estado, errores y auditoría por llamada |
| `src/tools.ts` | Las seis herramientas de lectura tal como las ve el SDK de MCP: el núcleo más su esquema de `zod` |
| `src/writeTool.ts` | `apuntar_movimiento`: valida, resuelve cuenta y subcategoría por nombre y encola en el gateway. Con `referencia` (id del correo, por ejemplo) no crea dos veces lo mismo; sin `forzar`, el gateway lo compara con lo que ya está y devuelve `posible_duplicado` |
| `src/refundTool.ts` | La devolución de un gasto (`devolucion_de` en `apuntar_movimiento`): encuentra el gasto que nombró la persona, por su id o con palabras. Con varios no crea nada y devuelve `elige_gasto`. Nunca lo deduce del monto ni de la fecha |
| `src/inboxTool.ts` | `ver_bandeja`: los pendientes de la Bandeja (columnas de Yala web, sin `raw_text`) y lo que espera en la cola del gateway (`ConnectorDrafts.pending`). Y lo que `apuntar_movimiento` manda al gateway para comparar: pendientes y movimientos de ±3 días. Sin Grupos |
| `src/toolCore.ts` | El núcleo de las seis (qué leen y qué calculan) y el punto de extensión Pro (`plan`). Lo comparte el gateway para Yala IA en la nube: sin dependencias, ver `gateway/src/ai/explore/` |
| `src/logic/` | Cálculos portados de Swift; cada fichero cita la función de origen |
| `plugin/` | Borrador del plugin: `.mcp.json` y tres skills. No publicado |
| `scripts/preflight-production.mjs` | Lo que comprueba `deploy:production` antes de desplegar |
| `scripts/sql-conector-produccion.py` | El SQL que le falta a producción (el id del conector en el hook vigente y su barrido), con guardas, ensayo y estado en solo lectura |
| `scripts/sql-produccion.py` | Los `mcp0_0*` con otro id. Ya no es para producción (los tiene desde el 16-nov): queda para el ensayo histórico de `webapp/supabase/ciclo_staging.py` |
| `RUNBOOK-produccion.md` | La salida a producción: pasos, lo que falta crear, coste y marcha atrás |

## Comandos

```bash
npm ci
npm run typecheck
npm test                 # unitarios, sin red (los corre el CI, job `mcp`): el baile OAuth entero con un Supabase falso
npm run deploy:staging   # wrangler deploy --env="" → https://yala-mcp-staging.misty-surf-6866.workers.dev
npm run deploy:production  # SOLO Dan, por RUNBOOK-produccion.md: preflight y luego wrangler deploy --env production

# E2E contra staging: el baile OAuth entero, las sondas de escritura en /auth/v1/*, las seis herramientas con A y B,
# refresh y revocación.
set -a; . ~/Secrets/yala-supabase-test/test-users.env; set +a
npm run test:e2e
```

Cada corrida del e2e registra un cliente en el Worker (caduca a los 90 días sin uso) y revoca al final los permisos
de A y B al cliente del Worker en Supabase.

### Lo que necesita el despliegue (ya hecho en staging)

- **KV** `OAUTH_KV` (`wrangler.toml`): clientes de Claude, grants y tokens (solo por hash) y transacciones de
  consentimiento.
- **Cliente del Worker en Supabase**, confidencial, con una sola vuelta: `<PUBLIC_URL>/oauth/supabase/callback`. Su id
  va en `wrangler.toml` (`SUPABASE_OAUTH_CLIENT_ID`) y en el hook (`mcp0_02` en staging; en producción, `conector01` de
  `scripts/sql-conector-produccion.py`).
- **Su secreto**, que no va en el repo. Se carga desde el fichero, sin pasar por pantalla:

  ```bash
  python3 -c "import json,os;print(json.load(open(os.path.expanduser('~/Secrets/yala-mcp-staging/supabase-oauth-client.json')))['client_secret'],end='')" \
    | npx wrangler secret put SUPABASE_OAUTH_CLIENT_SECRET
  ```

- **En Supabase:** Site URL = el Worker, y `oauth_server_authorization_path = /oauth/consent`. El DCR, apagado.
- **El barrido diario** de las sesiones de Supabase que el Worker ya no puede cerrar (reconectar, caducar):
  `qa/cloud/mcp0_04_sweep_connector_sessions.sql`, con `pg_cron`.

El antes → después de staging y la marcha atrás: `docs/RUNBOOK-staging-ddl.md`, sección `mcp0_02`.

## Conectar Claude a staging

- **Claude Code:** `claude mcp add --transport http yala-staging https://yala-mcp-staging.misty-surf-6866.workers.dev/mcp`,
  y luego `/mcp` → `yala-staging` → *Authenticate*. Si ya estaba añadido de la fase 0, basta con *Authenticate* otra
  vez: el servidor de autorización cambió.
- **claude.ai o Claude Desktop:** Ajustes → Conectores → *Añadir conector personalizado* → la misma URL.

En los dos casos se abre la pantalla de permiso del Worker (*Continuar*). Luego inicias sesión con **Apple o Google**,
la misma cuenta que usas en la app (login social de Supabase en PKCE; `authorize.ts`, paso 4). Si esa cuenta no usa la
nube de Yala (no tiene fila en `profiles`), no se conecta y la página explica cómo activarla. En staging hay además,
plegada, «Cuenta de prueba» con email y contraseña para los usuarios de prueba y el e2e; en producción no existe.

## Producción

`[env.production]` está en `wrangler.toml` y **no está desplegado**: lo despliega Dan con `npm run deploy:production`,
que se niega mientras quede algo PENDIENTE. Producción ya tiene casi todo lo de Supabase desde Yala web (16-nov); lo que
falta (gateway con `0004`, cliente OAuth, secreto, el id del conector en el hook, su barrido y `site_url`), en orden,
con comprobación y marcha atrás: `RUNBOOK-produccion.md`.
