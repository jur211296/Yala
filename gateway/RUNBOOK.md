# Gateway · runbook de despliegues pendientes

El Worker no se despliega solo: `deploy:staging` y `deploy:production` los corre Jürgen a mano (`README.md`, «Deploy»).
Aquí se apunta lo que está mergeado y espera despliegue, con cómo comprobarlo. Lo desplegado se borra de aquí.

**Comparar lo desplegado con una rama (antes de desplegar, y cuando se dude de qué corre).** El mensaje del despliegue
(`npx wrangler deployments status [--env production]`) dice de qué se armó, pero es texto escrito a mano: se mide.
Solo lee, no sube nada:

    cd gateway   # con node_modules instalado y wrangler iniciado en la máquina
    python3 verificacion-produccion/comparar.py --env production --env staging \
        --ref <commit que nombra el mensaje> --ref origin/<rama de integración>

1. Baja el script vivo de cada entorno (`/workers/scripts/yala-gateway-<env>/content/v2`) e imprime el mensaje del
   despliegue vigente. Arma cada `--ref` con `git archive` + `wrangler deploy --dry-run --outdir`, copiando antes los
   manifiestos como `sync:manifest` (sin ellos el bundle falla: `gateway/` los importa y git los ignora).
2. Quita la única diferencia que no es código, las rutas de `node_modules` (`../../…/gateway/node_modules/` frente a
   `node_modules/`), y compara cada pareja: `IGUAL` o, si difiere, los módulos (`src/…`) con sus líneas y el diff entero.
3. Lectura: el entorno es `IGUAL` a un commit ⇒ un despliegue desde ese commit no le cambia el código. `DISTINTO` de la
   rama ⇒ los módulos listados son lo que subiría (o lo que quitaría): si alguno no es tuyo, no se despliega desde la
   rama sin el OK de Jürgen; se arma la base como dice el mensaje vigente y se añade solo lo tuyo.
4. Una versión anterior (para aislar qué cambió entre dos): `--version <uuid entero>` dos veces; sale de la API nueva
   de Workers con `?include=modules`, porque `content/v2` solo da la vigente. Los uuid: `npx wrangler versions list`.

Trampas medidas el 2026-12-03: el token bueno es el de `~/.wrangler/config/default.toml` (el script llama antes a
`wrangler whoami`, que lo refresca; el de `~/Library/Preferences/.wrangler` caduca y da 401); `deployments list` solo
enseña los 10 últimos; staging y producción pueden correr el mismo script (mismo `etag`). Esa medición: los dos
entornos = `acc384c18` (2.3, 1-dic) byte a byte; el parche sin commit de «cuenta sola» del 21-nov (`86849564`) está
en 2.3 desde `d389ca3c9d` y `400978c4d7`, y producción lo corre desde un commit desde el despliegue de `7002674db`
(22-nov, 15:05 UTC).

**Yala IA ampliada (`chat.explore`) en producción — EN 100 desde el 2026-11-22** (decisión 14 de la auditoría del 21-nov;
OK de producción de Jürgen, 21-nov 08:39). No es un pendiente: es la marcha atrás, que hay que tener a mano.
- **Cómo se encendió:** solo la variable `AI_CLOUD_EXPLORE_ROLLOUT_PERCENT`, escalones 1 → 10 → 50 → 100, sobre la versión
  que ya corría (`86849564`, con el parche sin commit de «cuenta sola», que desde el 22-nov ya sale de 2.3), con `PATCH
  /accounts/<cuenta>/workers/scripts/yala-gateway-production/settings`: los demás bindings van como `{"type":"inherit"}`,
  así que no cambia ni el código ni un secreto. Se eligió eso y no `deploy:production` porque desplegar desde una rama
  le habría cambiado el código a producción.
- **Volver atrás (segundos, sin release):** la misma llamada con `"0"`. El gateway deja de aceptar `chat.explore` en
  cuanto la variable no es > 0 (`src/ai/explore/index.ts`, `exploreEnabled`) y la app contesta por el camino de siempre;
  `/config` publica el 0 al instante (medido en staging el 22-nov: visible en menos de 10 s). Si hiciera falta volver
  también el código, `wrangler rollback --env production <versión>`. Desde el repo, poner `"0"` en `[env.production.vars]`
  y `npm run deploy:production` también lo apaga, pero sube el código de la rama.
- **Qué mirar si algo va mal:** errores del Worker (GraphQL `workersInvocationsAdaptive`, script `yala-gateway-production`)
  y `chat.explore` en `yala_ai_usage` (tokens y estado). Medido en staging: ~3.750 tokens de entrada (2.200 de caché) y
  ~60 de salida por pregunta, ≈ 0,0002 USD, ~4 s.

**Pendiente (2026-12-02, rama 2.3.1): la capa de IA liviana de la Bandeja** (lote L10). Dos cosas, sin migración de D1:
- **La lectura del correo devuelve `merchant_name`** (`src/mail/read.ts`): el nombre limpio va a la descripción del
  borrador y al aviso push. Sin interruptor: es la misma llamada. Un Worker viejo no lo manda y la app usa `merchant`.
- **La tarea `inbox.enrich`** (cubo `inbox`) **detrás de `BANDEJA_IA`**: `on` en staging, `off` en producción. Desplegar
  staging deja la capa viva para Yala Dev; producción puede desplegarse con ella apagada (403 `yala_feature_off`).
- **Encenderla en producción (lote Legal, cuando la política publicada en `1.0` diga qué viaja):** `BANDEJA_IA = "on"` en
  `[env.production.vars]` (rompe `config.test.ts` a propósito: cámbialo en el mismo commit) y despliegue, o la variable
  sola por la API de ajustes del Worker como `chat.explore`. La app la lee de `/config` en su siguiente refresco (6 h
  como mínimo). Apagarla es la misma llamada con `"off"`: el gateway corta al instante.
- **Comprobar:** `curl -s https://yala-gateway-staging.misty-surf-6866.workers.dev/config | jq .ai.bandejaIA` → `true`;
  en producción → `false`. Y en `yala_ai_usage`, filas `inbox.enrich` con ~700 tokens de entrada y ~70 de salida.

**Pendiente (2026-11-26, rama 2.3): Grupos v4, la marca de persona** (lote 1 de Compartido). El manifest de Grupos
pasa a v4 con `split_groups.is_person`. **Antes de desplegar este Worker en un entorno, su base tiene que tener la columna**
(`bash qa/cloud/g37_01-remote.sh <entorno> apply`; staging ya la tiene, producción no). Si no, el Merkle de Grupos de los
teléfonos v4 diverge en todos los grupos. Lo para `check-groups-columns-applied.mjs` en el `predeploy` (desde el
2026-11-26). Orden: SQL → Worker → app. Detalle en `docs/RUNBOOK-staging-ddl.md`, entrada g37_01.

**Pendiente (2026-11-05, rama 2.3): repartir un recibo en un grupo** (card «Grupos: repartir un recibo con IA»). Dos
tareas nuevas, `receipt.photo` (cubo `vision`, exige imagen) y `receipt.voice` (cubo `voice`, va con la nota), con el
esquema `RECEIPT_SPLIT_SCHEMA` y JSON estricto. Sin ellas desplegadas, «Desde un recibo» de Nuevo gasto de grupo contesta
400 (tarea desconocida) y la app enseña «No pude leer el recibo». Las versiones instaladas no las piden. Orden:
`deploy:staging` desde 2.3 → en Yala Dev, un grupo → «+» → «Desde un recibo» → foto de un recibo y «Ana el lomo, yo la
pizza» → la revisión sale con las líneas y los nombres → `deploy:production`. Se puede desplegar antes de publicar 2.3.
**Cuidado**: un despliegue posterior desde `2.2` o `1.0` las quita.

**Pendiente (2026-11-04, rama 2.3): correo del banco por reenvío** (`src/mail/`, encargo S2). Nada desplegado: sin
el OK de Jürgen al gasto (cierre del PR) no se toca producción. Orden, y cada paso se comprueba antes del siguiente:

1. **Migración D1** `0003_mail_forwarding.sql`: `npm run migrate:staging`, después `npm run migrate:production`. Sin
   ella, `/mail/address` da 500 y la entrada `email` rechaza todo (no encuentra la dirección).
2. **Worker**: `deploy:staging` y, tras probarlo, `deploy:production`. El `email` del export va en el mismo Worker.
3. **Email Routing** (card de Jürgen «Activar el buzón», dominio aparte decidido el 2026-11-10): en Cloudflare, zona
   **`yalainbox.com`** (no `yala-app.pe`) → Email → Email Routing → activar (crea los MX y el TXT de SPF; la zona tiene
   que tener su DNS en Cloudflare) → activar **Subaddressing** en sus ajustes, para que `auto+<código>@` llegue a la
   regla de `auto@` → regla `auto@yalainbox.com` con la acción «Send to a Worker» → `yala-gateway-production`, y regla
   `auto-staging@yalainbox.com` → `yala-gateway-staging`. Las dos direcciones ya están en `wrangler.toml`
   (`MAIL_ADDRESS_LOCAL` y `MAIL_ADDRESS_DOMAIN` de cada entorno; las fija `test/mail.wrangler.test.ts`): staging da
   `auto-staging+<código>@yalainbox.com` y producción `auto+<código>@yalainbox.com`.
4. **Comprobar**: en Yala Dev con la nube, Ajustes › Correo del banco da la dirección; un correo a ella deja
   `[mail] outcome=draft` en `wrangler tail` y el borrador sale en la Bandeja al volver a la app.

**La política de privacidad va antes que el paso 3 en producción**: la web de producción publica desde `1.0`. La
política publicada ya dice `auto+…@yalainbox.com` en español e inglés desde el 2026-11-12.

**Pendiente (2026-11-04, rama 2.3): registro de uso de tokens de IA y topes de salida** (sesión «Control del coste de
la IA»). El binding `AI_USAGE` → dataset `yala_ai_usage` (se crea solo con el primer punto) y los topes de `photo.read`,
`chat.intent`, `chat.suggestions` y de las filas passthrough. **Staging ya lo corre** (versión `f48d2794`, desplegada
desde la rama de la sesión sobre `origin/2.3`, que incluye también `paymentHint`). Producción: `npm run deploy:production`
desde 2.3 y, a los dos minutos, la consulta de `README.md` («Uso de tokens por llamada») sobre `yala_ai_usage` debe
devolver filas.

**Pendiente (2026-11-04, rama 2.3): `paymentHint` en el esquema de `text.parse`** (card v466, «Yala IA: detectar medio
de pago»). Solo cambia `TEXT_PARSE_SCHEMA` (`src/ai/schemas.ts`): un campo nuevo, nullable y obligatorio en modo estricto.
Sin él desplegado, el modelo no puede devolver el campo y la app nueva cae a buscar el medio de pago en la frase (un solo
movimiento, una sola mención). Las versiones instaladas ignoran el campo al decodificar. Orden: staging → probar en Yala Dev
«25 almuerzo yape» con una cuenta llamada Yape (el borrador sale con esa cuenta) → producción. Se puede desplegar antes de
publicar 2.3. **Cuidado**: un despliegue posterior desde `2.2` o `1.0` (sin este cambio) quita el campo otra vez.

**Antes de eso, nada pendiente** (2026-11-02). Los dos entornos corren el manifest de Grupos **v3** (g29_01, card xi74: el autor de
gastos y liquidaciones), desplegado desde la rama `encargo/2026-11-02-grupos-autor-del-gasto` sobre `origin/2.2`, sin
más cambios de gateway que ése: staging `453090c6`, producción `9b651957`. Personal sigue en v6. Detalle en
`docs/RUNBOOK-staging-ddl.md`, entrada g29_01.

**Sigue en pie el guard de `predeploy:*`** (`scripts/check-manifest-not-older.mjs`): para el despliegue si el árbol trae
un manifest más viejo que el desplegado. **`1.0` lo trae desde el 2026-11-04** (PR aparte de la sesión «Control del
coste de la IA»): desde `1.0`, con los manifests en v1, `npm run deploy:*` para. El Worker de producción no se despliega
desde ninguna rama sin `manifest_version: 3`. Forzar desde 2.2:
`ALLOW_MANIFEST_DOWNGRADE=1`, y solo junto con los `*_rollback.sql`.
