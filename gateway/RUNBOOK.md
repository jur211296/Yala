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

**Pendiente (2026-12-05, rama 2.3.1): el código de Gmail con direcciones de muchas cifras y el reintento de D1 en el
attest, el conector y Comercios en común** (lote nocturno C). Sin migración de D1, sin variables nuevas y sin cambio de
contrato con la app. Desplegar desde `2.3.1` sube también lo de la capa de IA liviana (arriba), que va apagada en
producción.
- **El código de Gmail no se pierde por la dirección** (`src/mail/gmail.ts`): antes de buscar el código se quitan las
  direcciones de correo, así que las cifras de `auto+<código>@yalainbox.com` ya no cuentan como segundo número ni se
  cuelan tras un rótulo.
- **Reintento ante D1 saturada** (`src/db.ts`, `src/connector/store.ts`, `src/comercios-comun/routes.ts`): las
  sentencias del attest (`/v1/attest/register` y `/assert`, el webhook de App Store, el borrado de cuenta), del conector
  y de la edad del teléfono de Comercios en común se repiten hasta 3 veces (≈300 ms en el peor caso) antes de fallar.
- **Orden:** `cd gateway && npm run deploy:staging` → comprobar → `cd gateway && npm run deploy:production`.
- **Comprobar:** en local, `npm test -- d1-overloaded mail.gmail` en verde. En staging, confirmar una dirección de reenvío
  nueva de Gmail con Yala Dev: la guía enseña el código. En los logs (`npx wrangler tail [--env production]`) una
  saturación aparece como `[d1-reintento] db-…`, `connector-…` o `comercios-device-age` en vez de un 503 directo.
- **Marcha atrás:** volver a desplegar el commit anterior; nada que deshacer en D1.

**Ya desplegado, comprobado el 2026-12-04** (salen de la lista de pendientes). Los dos entornos corren el código de 2.3
del 1-dic (`acc384c18`, medido byte a byte el 2026-12-03, arriba), y ese commit trae los cinco cambios que estaban aquí
apuntados como pendientes. Lo que no es código se midió aparte:
- **Grupos v4, la marca de persona:** `/config` de staging y de producción anuncia `groupsManifestVersion: 4`, y
  `node scripts/check-groups-columns-applied.mjs production` dice que producción tiene todas las columnas de v4
  (`split_groups.is_person` incluida). El orden SQL → Worker → app sigue en `docs/RUNBOOK-staging-ddl.md`, entrada g37_01.
- **Repartir un recibo en un grupo:** `receipt.photo` y `receipt.voice` están en `src/ai/routes.ts` del código desplegado.
- **Correo del banco por reenvío:** `wrangler d1 migrations list` da «No migrations to apply» en staging y en producción
  (`0003_mail_forwarding.sql` aplicada); `yalainbox.com` tiene los MX de Email Routing de Cloudflare, y Email Routing
  entregó correos reales al Worker de producción el 2026-11-24 (`tickets/done/2026-11-24-gmail-buscar-codigo-sin-respuesta.md`).
- **Registro de uso de tokens de IA y topes de salida:** el binding `AI_USAGE` de los dos entornos está en el
  `wrangler.toml` desplegado.
- **`paymentHint` en el esquema de `text.parse`:** está en `src/ai/schemas.ts` del código desplegado.

Desde que 2.3 está en `1.0` (2026-12-04), un despliegue desde `1.0` ya no quita ninguno de estos cambios.

**Sigue en pie el guard de `predeploy:*`** (`scripts/check-manifest-not-older.mjs`): para el despliegue si el árbol trae
un manifest más viejo que el desplegado. **`1.0` lo trae desde el 2026-11-04** (PR aparte de la sesión «Control del
coste de la IA»): desde `1.0`, con los manifests en v1, `npm run deploy:*` para. El Worker de producción no se despliega
desde ninguna rama sin `manifest_version: 3`. Forzar desde 2.2:
`ALLOW_MANIFEST_DOWNGRADE=1`, y solo junto con los `*_rollback.sql`.
