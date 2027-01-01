---
updated: 2026-12-11
tags: [runbook, staging, ddl, owner]
---

# Runbook — las tres migraciones de staging

> ## ✅ APLICADAS Y VERIFICADAS EL 2026-09-08
>
> Las tres están dentro. **Este documento queda como registro de cómo se hizo y de qué comprobar si
> hay que repetirlo**, no como trabajo pendiente. Lo que se midió al aplicarlas:
>
> | | Antes | Después |
> |---|---|---|
> | `join_group` — claves `changed` | 0 | 3 `true` + 1 `false` |
> | `join_group` — `yala_group_archived` | 0 | 2 |
> | `join_group` — md5 / chars | `9653d591…` / 4510 | **`4982b50de23df93ed8f9c8bc369e9e17`** / **5365** |
> | `split_groups.budget_limit_amount` | no existía | **`bytea`** |
> | `apply_group_delta` (functiondef) | — | **`61c38595cdd8b7b0ab043437f49a7f2c`** |
> | `groups_pull_rows_split_groups` | — | **`2cac864c6b67ab6da941601e8e53cf2c`** |
>
> Los tres md5 son los que el repo declaraba como esperados ⇒ **staging quedó byte a byte igual que
> producción**. El punto de partida cuadraba con el `c_before` de la guarda de `g14_01`
> (`d2e748320da4f2eca82b19a0048e84ab`), así que ninguna abortó.
>
> **Una desviación del fichero, y por qué:** a `g14_01` se le quitaron su `begin;`/`commit;` propios
> porque el applier (`apply_migration`) ya envuelve en transacción y anidarlos habría cerrado la
> externa antes de tiempo. La atomicidad la puso el applier, igual que en las otras dos, y las
> guardas de md5 fueron dentro intactas.
>
> **Lo que NO se verificó como se esperaba:** los goldens completos dieron 15/25, y **no por las
> migraciones** — son timeouts, y los mismos tests pasan en 1,3 s al correrlos solos. Ver
> `tickets/done/goldens-de-staging-solo-pasan-a-trozos.md`.
>
> **Causa de esos timeouts, cerrada el 2026-10-12:** el corpus de grupos de A y B crecía con cada corrida
> y el pull cuesta 5 peticiones por grupo. Ahora los goldens relevan sus grupos a un usuario custodio al
> terminar y lo acumulado se purgó por la misma vía. Antes de culpar a una migración por un timeout de
> los goldens de Grupos, cuenta los grupos de A y B: `qa/cloud/README.md` §«Corpus de Grupos de staging».

## 2.4 · las seis migraciones, aplicadas en staging y producción (2026-12-11, aplicado por Dan)

Dan las aplicó el 2026-12-11 en staging y en producción desde `origin/2.4` (`c7e1b5d316`), con el `apply` de cada
script `qa/cloud/<migración>-remote.sh`. Todas devolvieron `[]`; `g42_01` (`g42_01_claim_and_cutover_cas.sql`) ya estaba
aplicada y no se repitió.

| Migración | Fichero | Staging | Producción |
|---|---|---|---|
| `g43_01` | `qa/cloud/g43_01_group_activity_dates.sql` | aplicada 2026-12-11 (Dan) | aplicada 2026-12-11 (Dan) |
| `prestamos_2_4` | `qa/cloud/prestamos_2_4_loan_columns.sql` | aplicada 2026-12-11 (Dan) | aplicada 2026-12-11 (Dan) |
| `g44_01` | `qa/cloud/g44_01_budget_limit_rule.sql` (entrada abajo) | aplicada 2026-12-11 (Dan) | aplicada 2026-12-11 (Dan) |
| `cuotas_2_4` | `qa/cloud/cuotas_2_4_columns.sql` (entrada abajo) | aplicada 2026-12-11 (Dan) | aplicada 2026-12-11 (Dan) |
| `metas_2_4` | `qa/cloud/metas_2_4_tables.sql` (entrada abajo) | aplicada 2026-12-11 (Dan) | aplicada 2026-12-11 (Dan) |
| `ventas_cuotas_2_4` | `qa/cloud/ventas_cuotas_2_4_columns.sql` (entrada abajo) | aplicada 2026-12-11 (Dan) | aplicada 2026-12-11 (Dan) |
| `g42_01` | `qa/cloud/g42_01_claim_and_cutover_cas.sql` | ya estaba | ya estaba |

**Después de las migraciones:**

- **Worker de producción:** versión `e26ef88f`, manifest personal **v18** y de grupos **v5**.
- **iCloud (CloudKit):** esquema importado a Development y **Deploy a Production** a las 12:45 (Lima), solo altas, en los
  dos contenedores, `yala` y `yala.dev`.

Los pasos de cada entrada de abajo quedan como registro de cómo se hace; en esos dos entornos ya no hay nada pendiente.

## Cómo se hizo (registro)

**Para quién:** era para Jürgen. **Ya no.** ⚠️ **La premisa central de este runbook CADUCÓ el
2026-09-10**, y conviene saberlo antes de reusar cualquier frase de aquí:

> Este documento decía «no hay credencial de DDL de staging en el entorno del agente — el conector MCP
> de Supabase solo lista producción (`kefvaiymtgytemwbltlz`), no staging (`fostjbbwstyuunmmefuk`)».
> **Medido el 2026-09-10, era al revés en las dos mitades**: el MCP lista **staging**, y su
> `execute_sql` entra como `postgres` (DDL y DML completos). Producción ya **no** aparece listada y su
> `execute_sql` responde como `supabase_read_only_user`… pero **`apply_migration` sí escribe** allí, DDL
> incluido (verificado con control positivo: crear schema + tabla + fila, leerlos y borrarlos).

⇒ **El mapa de acceso cambia sin avisar: mídelo al empezar la sesión, no lo heredes de un documento.**
Cuestan dos llamadas — `list_projects` y un `select current_user` por proyecto— y esta premisa llevaba
cuatro días propagándose entre tickets como si fuera un hecho. Lo demás de este runbook —orden,
idempotencia, verificación, trampas— sigue medido y vigente.

**Cuánto lleva:** 10-15 minutos las tres, si las pegas seguidas.

**Qué pasa si no se hace:** producción está al día y verificada, así que la app no se rompe. Lo que
se rompe es *staging*: con `g14_01` sin aplicar, fijar un presupuesto de grupo contra staging deja
un **dead-letter permanente**, y un dead-letter **apaga el Merkle de ese grupo**. Hasta que alguien
fije un presupuesto ahí, no pasa nada — la bomba está armada, no detonada.

---

## Antes de empezar

**El orden importa y no es alfabético por casualidad.** `g13_05` es superset de `g13_04` (lleva sus
cuatro claves `changed` dentro), así que aplicarlas al revés deja el estado bueno igualmente — pero
entonces el bloque de verificación de `g13_04` mide un cuerpo que ya no es el suyo y te dará un
falso rojo. Aplícalas en este orden:

1. `qa/cloud/g13_04_join_group_reports_transition.sql`
2. `qa/cloud/g13_05_join_group_rejects_archived.sql`
3. `qa/cloud/g14_01_group_budget_limit.sql`

**Dos vías, elige una:**

- **(A) SQL Editor del dashboard de staging** — proyecto `fostjbbwstyuunmmefuk`. Pega el fichero
  entero. Es la vía canónica del repo y la que envuelve sola en transacción.
- **(B) `psql`** con la URI del pooler:
  ```bash
  psql -1 -f qa/cloud/<fichero>.sql "$SUPABASE_DB_URL"
  ```
  La URI se saca en *Dashboard → Project Settings → Database → Connection string → URI (session
  pooler, puerto 5432)*. La contraseña **no está en el repo ni en `~/Secrets/`**: es tuya.

> **El `-1` de `psql` no es opcional para las dos primeras.** Medido: `g13_04` y `g13_05` **no
> traen `begin;`/`commit;` propios** (0 ocurrencias de cada uno) — dependen de que quien las aplica
> las envuelva. `g14_01` **sí los trae** (`:99` y `:180`), así que ahí el `-1` es redundante pero
> inofensivo.

---

## 1 · `g13_04_join_group_reports_transition.sql`

**Qué arregla, en una frase:** volver a tocar un enlace de invitación al que ya perteneces deja de
avisar a los admins como si acabaras de entrar.

**Cómo:** añade el campo `changed` a las cuatro ramas de retorno de `public.join_group` — `false`
solo en la rama no-op. El gateway ya lo respeta (`gateway/src/groups/rpc.ts:262`:
`if (body.changed === false) return;`), así que **no hace falta desplegar el Worker para esto**.

**Idempotente:** sí. Es un `create or replace` con el cuerpo completo (`:44`); re-ejecutarla
converge al mismo estado. Sin rollback explícito porque no lo necesita.

**Verificar después:** el propio fichero trae el bloque en **`:150-176`** — cuatro comprobaciones
(3 ramas con `changed=true` + 1 con `false`; una aparición de `yala_group_deleted` y una de
`yala_invalid_invite`; grants intactos; y una llamada real contra la BD). Córrelo y mira que las
cuatro pasen.

> El comentario de `:171` remite a «la entrada g13_04 de este README» dentro de
> `qa/cloud/README.md`. **Esa entrada no existe** — medido: el README menciona `g13_04` una sola
> vez y no como sección. Este runbook es lo que había que leer ahí; queda ticket propio
> (`qa-cloud-readme-sin-entradas-g13-04-y-g13-05`).

---

## 2 · `g13_05_join_group_rejects_archived.sql`

**Qué arregla, en una frase:** un grupo archivado deja de aceptar a alguien que entra por un enlace
viejo.

**Cómo:** `join_group` lanza `yala_group_archived` (P0001) cuando el grupo tiene `is_archived=true`,
en dos puntos — la re-entrada desde estado terminal y el alta nueva. El rebind legacy y el re-tap de
un miembro activo siguen pasando, a propósito.

**Idempotente:** sí, mismo motivo (`create or replace` con cuerpo completo, `:65`).

**No hace falta desplegar el Worker:** el gateway propaga cualquier código `/^yala_[a-z_]+$/` como
400 sin allowlist, así que el error nuevo viaja solo.

**Verificar después:** bloque en **`:187`** en adelante — seis comprobaciones. La quinta es la que
vale la pena mirar dos veces: compara el **md5 del cuerpo** (`4982b50de23df93ed8f9c8bc369e9e17`,
5365 caracteres) para que staging quede **byte a byte** igual que producción. Si ese md5 no cuadra,
no sigas a la tercera: quiere decir que staging tenía drift previo.

---

## 3 · `g14_01_group_budget_limit.sql`

**Qué añade, en una frase:** la columna donde vive el tope de gasto de un grupo — la que hoy falta
en staging y arma la bomba del dead-letter.

**Cómo:** añade `split_groups.budget_limit_amount` como columna **cifrada** (`bytea`, patrón G7),
con grant de `update` por columna a `authenticated`; la mete en la lista de columnas cifradas de
`apply_group_delta` y la sirve descifrada en `groups_pull_rows_split_groups`.

**NO es idempotente, y eso es deliberado** (`:80-83`). No pasa nada: trae su propia transacción
(`begin;` en `:99`, `commit;` en `:180`) y **dos guardas de md5 que abortan** (`:110-111`):

- `c_before = d2e748320da4f2eca82b19a0048e84ab` — el cuerpo vivo que espera encontrar. Si no cuadra,
  aborta antes de tocar nada (`:119`).
- `c_after = ae78bce687ab00da0ae463e6525cc09c` — el resultado. Si no cuadra, aborta y revierte
  (`:135`).

⇒ **Es seguro intentarla**: o entra entera o no entra. Y si la ejecutas dos veces, la segunda aborta
diciendo el md5 de llegada — eso significa «ya estaba aplicada», no un error.

### Dos trampas que este fichero se sabe y tú no

- **El orden interno**: la función va **antes** que la columna (`:64-73`). Está así en el fichero;
  no lo reordenes. Al revés, un push de `budget_limit_amount` se guarda **en claro** dentro de una
  columna cifrada y el presupuesto desaparece para todo el grupo. En producción se aplicó al revés y
  salió bien por suerte; el fichero del repo ya está corregido.
- **Nunca re-apliques `qa/cloud/g7_02_encrypt_groups_cutover.sql` después de esta.** Sigue en el
  repo y recrea `apply_group_delta` con `array['name']`, lo que **reabre el agujero** que g14_01
  acaba de cerrar (lo avisa el propio `g14_01:72-73`).

**Verificar después:** las guardas ya lo hacen solas al aplicar. Si quieres el contraste externo:

```sql
select md5(pg_get_functiondef('public.apply_group_delta'::regproc));
-- esperado: 61c38595cdd8b7b0ab043437f49a7f2c
select md5(pg_get_functiondef('public.groups_pull_rows_split_groups'::regproc));
-- esperado: 2cac864c6b67ab6da941601e8e53cf2c
```

> Ojo: ese baremo es sobre `functiondef`, que **no** es el mismo texto que el `prosrc` de las
> guardas internas. Dos md5 distintos del mismo objeto, los dos correctos.

El `.ddl` de referencia del repo (`supabase-groups-staging.ddl`) **ya refleja el estado
post-`g14_01`**, así que no hay que regenerarlo: sirve tal cual como texto esperado.

---

## Verificación end-to-end de las tres (esto es lo que zanja)

Desde `gateway/`, contra staging real:

```bash
set -a; . ~/Secrets/yala-supabase-test/test-users.env; set +a
export GROUPS_ENC_KEY=$(cat ~/Secrets/yala-groups-enc/staging.key)
npm run sync:manifest                         # ← NO lo hace `npx vitest`: sin esto mides con el manifest viejo
npx vitest run test/groups.goldens.test.ts    # esperado: 25/25, ~5 min
```

**Qué significa hoy y qué significará después.** Hoy pasa 25/25 *porque nadie fija un presupuesto
contra staging*: la suite mide que un manifest con una columna que el server no tiene no rompe nada
mientras nadie la use. Tras aplicar `g14_01`, sigue en 25/25 pero ya sin la bomba debajo.

**Antes de creerte un rojo, mira estas dos cosas** (las dos costaron un día el 2026-09-08):

1. **`npm run sync:manifest`.** La copia `gateway/group_capability_manifest.json` está en
   `.gitignore` y sólo se refresca en `pretest`; `npx vitest` no lo dispara. Con la copia vieja el
   gateway calcula el Merkle con el contrato de columnas anterior. Desde hoy lo canta
   `test/manifest.sync.test.ts`, que es offline y tarda 2 ms — córrelo primero si algo huele raro.
2. **Si el rojo es un TIMEOUT sin aserción, probablemente no está roto: va justo de tiempo.** Un
   pull cuesta 5 peticiones por cada grupo del usuario, y el corpus de `i5-user-a/b` sólo crece
   (530 y 678 grupos el 2026-09-08; +20 y +15 por corrida). Medido ese día: la corrida entera son
   ~32 800 peticiones y 311 s, y el golden más ajustado (`G2 · 2`) consume el **55 %** de su
   timeout — se cae si el tiempo se multiplica por 1,8, sea por latencia o por corpus. Detalle y
   decisión pendiente en `corpus-de-test-de-staging-crece-sin-limite`.

---

## Lo que NO es parte de esto: el Worker

**Estado, medido hoy:** `group_capability_manifest.json:3` ya dice `"canon_version": "c2"` en el
repo, pero el Worker no se ha desplegado. Mientras tanto los clientes caen en el guard de canon y
**saltan la verificación Merkle de Grupos** — a propósito y sin daño. Vuelve encendido cuando
despliegues y el parque converja.

**El bloqueo NO es de credencial, y hasta hoy la documentación decía lo contrario.**
`gateway/README.md` afirmaba «`wrangler deploy` no está autenticado en este entorno». Medido con
`wrangler whoami`: **sí lo está** — OAuth de `admin@yala-app.pe`, con `workers (write)` y
`workers_scripts (write)`. Corregido en ese README en este mismo cambio.

**Entonces por qué no lo despliego yo:** porque el último deploy de staging es del **2026-08-12** y
arrastra commits ajenos (`eb6593ce`, `6bf0f588`). Desplegar hoy subiría trabajo de otros que nadie
ha revisado. Eso es decisión tuya, no falta de acceso.

```bash
cd gateway && npm run deploy:staging      # el predeploy copia los manifests
cd gateway && npm run deploy:production
```

**Orden recomendado: SQL primero, Worker después** (lo dice `g13_04:29-31`). Ningún orden pierde un
aviso legítimo; solo ese hace que el arreglo entre en vigor de una vez.

---

## `mcp0_01_readonly_role.sql` — conector de Claude, fase 0 (solo staging, 2026-09-26)

**Aplicada en staging** con `apply_migration` el 2026-09-26. **Producción: no**, hasta la fase 1.

Crea el rol `yala_mcp_reader` (miembro de `authenticator`, SELECT sobre 9 tablas y nada más), una política SELECT
para ese rol en cada tabla y la función `yala_mcp_access_token_hook`. Es **aditiva**: no toca ninguna política,
función ni GRANT existente, así que no choca con las migraciones de la cola A. Marcha atrás:
`qa/cloud/mcp0_01_rollback.sql`, **después** de apagar el hook (si no, falla todo login).

Verificado en SQL como `yala_mcp_reader` con el `sub` de A: lee sus 69 filas de `accounts` y 1291 de `tx_items` (lápidas incluidas), y 0 de B;
`UPDATE`, `INSERT`, `delete_personal_account` y `apply_delta` dan `42501`; `claim_account` y
`migration_progress` (las dos que PUBLIC puede ejecutar) también. El hook cambia el rol solo si hay `client_id`.

**Y la configuración de Auth, que no es DDL**, también se aplicó el mismo día por la Management API, en este
orden: hook, Site URL y servidor OAuth con DCR. El antes y el después, y cómo se revierte, están en
`tickets/done/claude-mcp-activate-oauth-in-staging.md`. **El orden importa:** con OAuth encendido y el hook
apagado, Supabase emite a los clientes OAuth tokens que escriben. Para revertir, primero OAuth y luego el hook.

---

## `mcp0_02_oauth_client_allowlist.sql` — el token de Claude deja de ser de Supabase (solo staging, 2026-09-26)

**Aplicada en staging** con `apply_migration` el 2026-09-26, por la tarde. **Producción: no**, hasta la fase 1 y con
otro id de cliente (`claude-mcp-production-auth-hardening`).

Va con un cambio de arquitectura. El Worker `mcp/` pasa a ser el servidor OAuth de Claude y consigue la sesión de
Supabase como su propio cliente confidencial. Lo explica el ADR «El conector de Claude emite sus propios tokens»
(`docs/DECISIONS.md`). La migración cambia UNA función: el hook solo da tokens OAuth a ese cliente
(`65fb5767-59a5-4f50-b77c-7970e67589c5`), con `role = yala_mcp_reader`; a cualquier otro `client_id` le devuelve un
error 403. Lleva una guarda: solo se aplica sobre el cuerpo de `mcp0_01` o sobre sí misma.

Verificado:

- En SQL, antes de aplicarla, con una copia en `pg_temp` y cinco casos: login sin `client_id` intacto; cliente del
  Worker → lector; cliente de la fase 0 → error 403; `client_id` en la raíz del evento → 403; `client_id` vacío →
  intacto.
- Tras aplicarla: md5 `ab0f247643cc82fa54a18079579f733a`, el que el fichero predecía, y los mismos GRANTs.
- De punta a punta, con `mcp/test/e2e/oauth.e2e.test.ts`: un cliente de la fase 0, aprobado por el propio usuario,
  recibe 403 y ningún token.

**Estado de staging, antes → después:**

| Qué | Antes | Después |
|---|---|---|
| Worker `yala-mcp-staging` | versión `ecd32b4f-79e2-4280-84cb-600cb445ba85` | versión `c597b9cc-04d6-4260-9eed-ccbe60e85b44` |
| KV `OAUTH_KV` | — | `yala-mcp-staging-oauth`, id `9705886913ee4d1fb7217ef6e3ecdef7` |
| Secreto `SUPABASE_OAUTH_CLIENT_SECRET` | — | cargado; copia en `~/Secrets/yala-mcp-staging/supabase-oauth-client.json` |
| Cliente OAuth «Yala para Claude (staging)» | — | `65fb5767-59a5-4f50-b77c-7970e67589c5`, confidencial, `client_secret_basic` |
| Hook (md5 de `prosrc`) | `5a048417a612be4ceea44ee89ce969f6` | `ab0f247643cc82fa54a18079579f733a` |
| `oauth_server_allow_dynamic_registration` | `true` | `false` |
| `security_update_password_require_reauthentication` | `false` | `true` |
| `security_update_password_require_current_password` | `false` | `true` |

Los tres campos de Auth se cambiaron con un `PATCH` a `/v1/projects/fostjbbwstyuunmmefuk/config/auth` y el token de
gestión de `~/Secrets/yala-supabase-mgmt/`. Nada más de la configuración de Auth cambió: `site_url`, hook y
servidor OAuth siguen como los dejó `mcp0_01`.

**Marcha atrás, en este orden.** Va al revés que la subida, para no abrir nunca una ventana con tokens que cambian
la cuenta:

1. **El Worker vuelve a la fase 0:** `cd mcp && npx wrangler rollback ecd32b4f-79e2-4280-84cb-600cb445ba85`.
   Ojo: desde ese momento Claude vuelve a recibir tokens de Supabase, es decir, el hueco de
   `claude-mcp-oauth-token-can-change-the-account`.
2. **El hook:** `qa/cloud/mcp0_02_rollback.sql`, que vuelve al md5 `5a048417…`.
3. **La configuración de Auth:** el mismo `PATCH` con los valores de «Antes». Con el DCR encendido, Claude puede
   volver a registrarse directamente en Supabase.
4. **El cliente, el KV y el secreto** pueden quedarse: sin el Worker nuevo, no los usa nadie.

**Lo que queda en staging y no molesta:**

- **Seis clientes OAuth registrados.** Cinco ya no reciben tokens: los cuatro públicos de la fase 0 y un «Claude»
  que registró el primer e2e antes de apagar el DCR. Borrarlos exige `service_role`.
- Ningún cliente tiene consentimientos ni sesiones vivas (medido tras el e2e).

---

## `mcp0_03_hook_keys_on_session.sql` — el hook decide por la sesión, no por el claim (solo staging, 2026-09-26)

**Aplicada en staging** el 2026-09-26, por la tarde, tras la review adversarial. **Producción: no.**

**Por qué.** Con `mcp0_02` el hook miraba el claim `client_id`. GoTrue reemite un token para la MISMA sesión al
verificar un factor MFA (`updateMFASessionAndClaims`, `internal/api/token.go:380`) y esa reemisión NO lleva `client_id`,
así que salía con `role = authenticated`: escribía toda la base. Con un Worker comprometido —que tiene la sesión de solo
lectura— alguien haría enroll+verify de un TOTP y tendría un token que borra las finanzas. `mcp0_03` decide por
`auth.sessions.oauth_client_id`: todo token de la sesión del Worker es de solo lectura, MFA incluido.

**El hook pasa a leer `auth.sessions`.** Es aceptable: GoTrue ya lee esa tabla en cada petición autenticada, y
`supabase_auth_admin` (quien lo invoca) tiene SELECT. Si la lectura fallara, el hook falla y no se emite el token
(cerrado). El `session_id` siempre es un uuid; se comprueba su forma antes de castear.

Verificado (SQL, en una transacción que se revierte): una sesión sintética del cliente del Worker con un token SIN
`client_id` (la forma del MFA) → `yala_mcp_reader`; una sesión normal sin `client_id` → intacto; otro cliente → 403;
login sin `session_id` → intacto; `session_id` con forma rara → no rompe. md5 del cuerpo desplegado = `0a03fb94…`, el que
el fichero predice.

**Y MFA apagado en staging** (la app no lo usa): `mfa_totp_enroll_enabled` y `mfa_totp_verify_enabled` pasaron de `true`
a `false`, por el mismo `PATCH` de la Management API. Es defensa en profundidad; el cierre real es `mcp0_03`.

**Marcha atrás:** `qa/cloud/mcp0_03_rollback.sql` (vuelve a `mcp0_02`, md5 `ab0f2476…`), y reencender MFA con el
`PATCH` inverso. Solo tiene sentido si se revierte también el Worker.

---

## `mcp0_04_sweep_connector_sessions.sql` — barrido diario de las sesiones huérfanas del conector (solo staging, 2026-11-05)

**Aplicada en staging** el 2026-11-05, de madrugada. **Producción: no** (con el id del cliente de producción, lo aplica
Jürgen; ver el ticket `claude-mcp-production-auth-hardening`).

**Qué hace.** Instala `pg_cron` (1.6.4) y programa `yala-mcp-sweep-connector-sessions` a las 04:17 UTC. El job llama a
`public.yala_mcp_sweep_connector_sessions()`, que borra de `auth.sessions` las sesiones del cliente OAuth del Worker
sin refrescar en 31 días o creadas hace más de 91. Sus refresh tokens se van en cascada. Las sesiones de la app (sin
cliente OAuth) no se tocan.

**Por qué.** Desconectar desde Claude ya cierra la sesión (Worker, `mcp/src/revoke.ts`). Quedan dos casos sin
credencial con que cerrarla: reconectar la misma app de Claude, y el grant que caduca en el KV (30 días sin uso o 90
desde autorizar, `mcp/src/tokens.ts`). Los umbrales son esos topes más un día.

**Verificado** (SQL en un bloque que se revierte, contra staging): cinco sesiones sintéticas → se borran la del Worker
sin uso en 32 días y la de 95 días; se quedan la refrescada hace 2 días, la de la app de 60 días y la nueva del Worker.
Tras aplicar: el job existe y está activo, `anon` y `authenticated` no pueden ejecutar la función (PostgREST publica
`public`), y la primera ejecución a mano barrió 0 (no había sesiones del conector).

**Marcha atrás:** `qa/cloud/mcp0_04_rollback.sql` (quita el job y la función; deja `pg_cron` instalado).

---

## `g17_01_reverse_claim_keeps_reverted_at.sql` — «Volver a iCloud» se puede reintentar en el 2.º dispositivo (PENDIENTE, 2026-10-09)

**Estado: preparada y probada en local; NO aplicada en ningún entorno.** Autorizada por Jürgen el 2026-10-09 14:01. La
sesión que la preparó no tenía acceso de escritura a ninguna de las dos bases: el token de gestión
(`~/Secrets/yala-supabase-mgmt/pat`) da **401** en los dos proyectos, el conector de Supabase pedía OAuth y no hay URI de
base en `~/Secrets`. Ticket: `reverse-exit-on-a-reverted-account-rejects-the-retry`.

**Qué arregla.** En una cuenta que ya volvió a iCloud desde otro teléfono, el claim de la vuelta borraba `reverted_at`, y
con él la mitad del guard de `g15_02` que deja pasar al segundo dispositivo. Medido en staging el 2026-10-09 con el golden
16-ter (función viva, sin tocarla): tras el claim de B, `reverted_at` queda a null y **el tercer dispositivo, el re-claim
del mismo B y el reintento tras salir reciben `not_complete`**. La migración cambia cada `reverted_at = null` por
`reverted_at = case when kind = 'complete' then null else reverted_at end`: igual que hoy en una cuenta `complete`,
conservado en una `groups_only`. **Sin cambio de Worker ni de app**: mismos códigos y misma forma de respuesta.

**Probado en local** (`bash qa/cloud/g17_01-local-test.sh`, Postgres 17 desechable) contra **el cuerpo real**
(`qa/cloud/fixtures/migration_progress.g15_02.functiondef.sql`, exportado de staging el 2026-10-09, md5 `14fc5e2c…`; la
migración corre sin tocar) y contra una réplica con un espacio por escritura: el §3 de conducta falla con el cuerpo viejo
en los cuatro caminos del ticket y deja verdes los cuatro controles; la migración pasa 11/11; re-aplicar es no-op; el
rollback vuelve al md5 de partida; un cuerpo divergido, una cuarta escritura o una cuarta con otra grafía (mayúsculas,
`nullif`) abortan sin tocar nada. Dos mutantes de la sustitución (solo la primera escritura; no borrar nunca) los caza el
§3, y uno que no conserve el espaciado lo caza la comprobación de inversa exacta del §1.

**El espaciado** (2026-10-09). En el cuerpo vivo las tres escrituras están alineadas con sus vecinas del `SET`: dos
`reverted_at          = null` (10 espacios) y una `reverted_at           = null` (11). La primera versión de la guarda
buscaba el literal con un espacio y abortó en staging con `aparece 0 vez/veces` sin tocar nada; el banco no lo vio porque
solo tenía la réplica. Ahora cuenta y sustituye por patrón (`\mreverted_at(\s*)=(\s*)null\M`), conserva el espaciado de
cada una (la inversa es exacta) y sigue exigiendo 3. **md5 nuevo esperado**: `776dac35d585393fabeabedf8eafee82`
(`md5(prosrc)`; `md5(pg_get_functiondef)` = `4171f5f401ff4cd19ace1e7995f1e340`), medido en el banco sobre el cuerpo real.

**Repara también a quien el bug ya atascó** (§1-bis, añadido por la review): las filas `groups_only` con
`personal_claimed_at` y sin `reverted_at` —solo las deja una vuelta completada a la que un claim posterior le borró
`reverted_at`— recuperan `reverted_at`. Sin eso, el arreglo de la función no curaría a quien ya recibe «tu cuenta no
lo permitía», ni el canario `cloudReverseClaimRejected|not_complete` llegaría a cero.

### Los pasos, en orden

Desde la raíz del repo. `$STAGING_DB_URL` y `$PROD_DB_URL` son la URI del pooler de cada proyecto (*Dashboard → Project
Settings → Database → Connection string → URI, session pooler, puerto 5432*); la contraseña no está en el repo. Con el
conector de Supabase autenticado, cada `psql -1 -f` equivale a `apply_migration` con el contenido del fichero.

1. **Medir antes, en staging** (`fostjbbwstyuunmmefuk`). Tiene que salir `14fc5e2c54766dd7c5706966c7381f51` (el final de
   `g15_02`, medido en producción el 16-sep). Si sale otro, para: la migración abortaría igual.
   ```bash
   psql "$STAGING_DB_URL" -At -c "select md5(prosrc), md5(pg_get_functiondef(p.oid)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='migration_progress' and p.pronargs=2"
   psql "$STAGING_DB_URL" -At -c "select pg_get_functiondef('public.migration_progress(text,text)'::regprocedure)" > /tmp/migration_progress.staging.antes.sql
   psql "$STAGING_DB_URL" -At -c "select (select count(*) from regexp_matches(prosrc, '\mreverted_at\s*=\s*null\M', 'g')), (select count(*) from regexp_matches(prosrc, 'reverted_at\s*=\s*null', 'gi')) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='migration_progress' and p.pronargs=2"   # tiene que dar 3|3; si no, la migración aborta
   psql "$STAGING_DB_URL" -At -c "select count(*) from public.profiles where kind='groups_only' and personal_claimed_at is not null and reverted_at is null"   # cuentas ya atascadas
   ```
2. **Aplicar en staging.** El §3 corre dentro y aborta todo si un escenario falla.
   ```bash
   psql -1 -v ON_ERROR_STOP=1 -f qa/cloud/g17_01_reverse_claim_keeps_reverted_at.sql "$STAGING_DB_URL"
   ```
   Esperado: `g17_01: 3 sustitución(es)`, `g17_01: K cuenta(s) ya revertida(s) recuperan reverted_at` (K = el
   recuento del paso 1), `g17_01: md5 nuevo de migration_progress: 776dac35d585393fabeabedf8eafee82.` y
   `g17_01 OK · 11/11 escenarios`. Apunta K y comprueba el md5 nuevo con el comando del paso 1.
3. **Goldens contra staging**, desde `gateway/`:
   ```bash
   set -a; . ~/Secrets/yala-supabase-test/test-users.env; set +a
   npm run sync:manifest && npx vitest run test/account.goldens.test.ts -t "I11-3"
   ```
   Esperado: 11/11, **con el 16-ter en verde** (hoy, sin la migración, es el único rojo).
4. **Producción** (`kefvaiymtgytemwbltlz`): el paso 1 (mismo md5 de partida), el paso 2 con `$PROD_DB_URL`, y el md5
   nuevo tiene que ser **el mismo** que en staging (`776dac35…`). El §3 usa usuarios sintéticos dentro de savepoints: no deja filas ni
   toca a nadie real.
5. **Humo en producción** sin datos de usuarios: re-aplicar el fichero (rama no-op: corre el §3 otra vez contra el cuerpo
   ya cambiado; prueba el camino nuevo y, con sus controles `complete`, `born-cloud`, solo grupos y la ida abandonada, que
   el viejo sigue igual), y `POST /account/migration` sin JWT → el mismo 401 de antes.
6. **Apuntar** el antes → después (md5 de los dos entornos, N, resultado del §3 y de los goldens) aquí, en el ticket y en
   el PR que lo cierre.

**Marcha atrás:** `psql -1 -v ON_ERROR_STOP=1 -f qa/cloud/g17_01_rollback.sql "$..._DB_URL"` — devuelve el cuerpo al md5
`14fc5e2c…` y aborta si el vivo no es el de g17_01. No reescribe filas.

**Después del deploy**, cinco textos describen el reset como vigente y se corrigen cuando deje de serlo (hoy son
verdad): el residual de `MigrationStateMachine.swift` (rama `reverseClaimRejected`), «`reverted_at` queda null» en
`MigrationWorkExecutor.swift` (`.reverseRollback`) y `CloudSyncEngine.swift` (docblock del rastro `reverseRollback`), el apartado
«Reversa server-side» de `qa/cloud/README.md` y la lista de residuales de la regla «El claim de la reversa tampoco
puede quedarse sin salida» en `.claude/rules/datos-y-nube/nube-vuelta.md`. Y se mira el canario
`cloudReverseClaimRejected` con detalle `not_complete`: tiene que caer a cero.

---

## `hlc01_cap_future_hlc.sql` — tope a un HLC del futuro (staging y producción, 2026-10-07)

**Aplicada en staging (`fostjbbwstyuunmmefuk`) y en producción (`kefvaiymtgytemwbltlz`) el 2026-10-07.** Verificado:
**22** triggers `cap_future_hlc` y la sonda `qa/cloud/hlc01-cap-staging-probe.sh` **4/4**. No constan en el repo la
hora, el número de filas normalizadas ni quién la corrió. Lo de abajo queda como registro de cómo se aplica y de qué
comprobar si hay que repetirlo.

La escribió una sesión nocturna sin credencial de escritura: el token de
gestión de `~/Secrets/yala-supabase-mgmt/pat` daba **401** en los dos proyectos y el conector Supabase de Claude
pedía OAuth. Tickets `personal-clock-ahead-wins-every-conflict-until-real-time-catches-up` y
`groups-clock-ahead-wins-every-conflict-until-real-time-catches-up`; las decisiones, en el Paso 0 del encargo
`encargos/lanzados/2026-10-07-clock-ahead-wins-every-conflict-server-cap.md`.

Pone un trigger `cap_future_hlc` en las 22 tablas sincronizadas (17 personales + 5 de Grupos) que guarda todo HLC
acotado a `now() + 60 s`, y normaliza lo que ya estuviera por encima. **No toca ningún RPC ni ninguna respuesta**:
el cliente viejo sigue igual. Es transaccional (`begin`/`commit`) e idempotente, y aborta sin tocar nada si falta
alguna de las 22 tablas.

**Orden: staging → sonda → producción.**

1. **Staging.** Supabase → proyecto `fostjbbwstyuunmmefuk` → *SQL Editor* → *New query* → pega el fichero entero →
   *Run*. Deben salir los avisos `hlc01: tope aplicado a 22 tablas; N filas normalizadas` y, en staging,
   `hlc01: tablas con columna hlc que NO reciben el tope: spike_…` (las `spike_*` no sincronizan; es esperado).
   Con `apply_migration` del MCP, **quita antes el `begin;` y el `commit;`**: ese applier ya envuelve en
   transacción (la trampa de `g14_01`, arriba).
2. **Sonda**, desde el repo: `bash qa/cloud/hlc01-cap-staging-probe.sh` → `hlc01-staging: 4/4 PASS`. Antes de
   aplicar da **1/4** (medido el 2026-10-07: el HLC de un mes se guardaba entero y el otro dispositivo perdía con
   `all_units_stale`).
3. **Producción.** Lo mismo en `kefvaiymtgytemwbltlz`. No hay usuarios de test ahí; se verifica con
   `select count(*) from pg_trigger where tgname = 'cap_future_hlc' and not tgisinternal;` → **22**.
4. ✅ **Hecho el 2026-10-08:** el trigger y sus funciones están en los dos snapshots (`supabase-staging.ddl`, al
   final, y `supabase-groups-staging.ddl` §10). El banco local (`bash qa/cloud/hlc01-cap-test.sh`) sigue en 33/33:
   retira el tope antes de sembrar.

**Marcha atrás:** `qa/cloud/hlc01_rollback.sql` (quita los 22 triggers y las 3 funciones). La normalización no se
deshace y no hace falta: solo acotó HLC por encima de `now() + 60 s`, nunca un valor.

## `migration_in_progress` en `/account/exists` — solo Worker, sin SQL (staging y producción, 2026-10-09)

Ticket `settings-migrate-blocks-a-second-device-before-its-marker` (opción A de Jürgen, deploy autorizado el 2026-10-09
14:01). `/account/exists` añade `migration_in_progress: true|false` cuando la fila existe; la app instalada lo ignora
(decodifica sin claves estrictas) y la nueva lo lee para el aviso de «otro de tus dispositivos».

**No hay migración SQL.** Los grants de `profiles` son a nivel tabla (`qa/cloud/g15_01_account_kind.sql:25-28`), así que el
`select` con el JWT del usuario ya podía leer la columna. Medido antes de desplegar, por PostgREST con la clave anónima y
`limit=0` (no devuelve filas): `select=id,kind,migration_in_progress` da **200** en los dos proyectos, y el control con una
columna inexistente da **400 / 42703**. El token de gestión (`~/Secrets/yala-supabase-mgmt/pat`) seguía dando
`Invalid access token`, así que no se leyeron los `md5` de funciones: ninguna cambió.

| Paso | Antes | Después | Resultado |
|---|---|---|---|
| Worker staging (`npm run deploy:staging`) | `de51aa1b-cb70-4911-9f83-c5f8eef4c4fc` (2026-10-08 00:01Z) | `47b02439-ab1f-4ef6-9604-3b15f4b53675` | goldens de `account.goldens.test.ts` con el código local: 34 en verde, 3 saltados por fixture, 1 rojo (el 20 falla igual en `HEAD`: `account-goldens-freeze-read-test-times-out`); el Worker desplegado, con el usuario B: `false` → (ida en curso por PATCH) `true` → (limpia) `false` |
| Worker producción (`npm run deploy:production`) | `4e93d41f-c01c-469c-b601-d602bf741dfb` (2026-10-08 00:03Z) | `c2b95bd0-43f9-4ff9-9d53-2331b1b3ea1b` | humo: `/account/exists` sin JWT → 401 `yala_attest_required` y con JWT inválido → 401 `yala_attest_invalid`, como antes; `/config` → 200. Sin usuario de test en producción, el campo nuevo no se pidió ahí: lo prueban los goldens contra staging con el mismo código |

Entre el deploy anterior y este no cambió nada más de `gateway/src`, `wrangler.toml` ni los manifiestos (medido con
`git diff b4b988ea9 HEAD`): el deploy llevó solo este cambio.

**Marcha atrás:** `npx wrangler rollback 4e93d41f-c01c-469c-b601-d602bf741dfb --env production` (y `de51aa1b-…` en staging).
La app nueva sin el campo cae al aviso de siempre, que sigue bloqueando.

---

## `g18_01_account_parent_account_id.sql` — tarjeta con varias divisas (staging 2026-10-18, producción 2026-10-22)

> **Producción: aplicada el 2026-10-22** (Frank, con el token de gestión por `/database/query`, rol `postgres`). Antes:
> backup físico del día `2037455155` (07:50 UTC) y foto de `accounts` (0 filas). Después: la consulta del paso 1 da `1`,
> `authenticated` hereda UPDATE, y PostgREST sirve la columna (`select=parent_account_id` → 200; una columna inventada →
> 400). Worker de producción `ea8206c8` → `2e2c05c4` (manifest v3, que incluye v2). Lo de abajo queda como registro.

**Staging: aplicada el 2026-10-18** (`fostjbbwstyuunmmefuk`, con el token de gestión, que esta vez sí respondía 200) y
re-aplicada para comprobar que es idempotente. Worker de staging desplegado el mismo día: `914f5402` → `0207e3eb` →
`af424141` (este último con el guard de despliegue y `sync.manifestVersion` en `/config`). Sonda
`bash qa/cloud/g18_01-staging-probe.sh` **10/10** y goldens `test/sync.goldens.test.ts` **13/13** contra staging.
**Producción: pendiente, la hace Jürgen** (card «Aplicar en producción el DDL de parentAccountID de Modo Nube»). Medido
ese día en producción, solo lectura: `accounts` tiene 21 columnas y ninguna es `parent_account_id`.

Qué es: `accounts.parent_account_id uuid` nullable, sin FK, para enlazar una línea en otra divisa con la cuenta principal
de su tarjeta. Va con el Worker de `manifest_version: 2` (`qa/cloud/README.md`, entrada g18_01, explica por qué).

### Los pasos en producción, en orden (`kefvaiymtgytemwbltlz`)

1. **Medir antes.** Supabase → proyecto de producción → *SQL Editor* → *New query*:
   ```sql
   select count(*) from information_schema.columns
    where table_schema = 'public' and table_name = 'accounts' and column_name = 'parent_account_id';
   ```
   Tiene que dar `0`. Si da `1`, ya está aplicada: salta al paso 3.
2. **Aplicar.** *New query* → pega `qa/cloud/g18_01_account_parent_account_id.sql` entero → *Run*. Tiene que salir el
   aviso `g18_01 OK · accounts.parent_account_id uuid nullable, grants heredados`. Si sale un error, no se aplicó nada
   (va en transacción): para y avisa a Frank. Con `apply_migration` del MCP, quita antes el `begin;` y el `commit;`.
3. **Comprobar.** Repite la consulta del paso 1: ahora da `1`.
4. **Desplegar el Worker de producción, SOLO después del paso 3**, desde `2.2` ya con este PR mergeado:
   `cd gateway && npm ci && npm run deploy:production`. Antes de subir, el `predeploy` comprueba que el manifest no
   es más viejo que el desplegado (`check-manifest-not-older: OK (desplegado v1, este árbol v2)`). Apunta el
   `Current Version ID` que imprime y el anterior (`npx wrangler deployments list --env production`). Ese deploy lleva
   también lo que `gateway/RUNBOOK.md` tenga pendiente (hoy, el contador de uso de «Eliminar mi cuenta»).
5. **Comprobar el Worker.** `curl -s -A yala https://yala-gateway-production.misty-surf-6866.workers.dev/config`: tiene
   que traer `"sync":{"manifestVersion":2}`. **Ojo: con solo teléfonos 2.1 en producción, un DDL que no entró no da
   ningún error** (los 2.1 piden `v1`, que no incluye la columna). Lo que lo prueba es el paso 3; si dudas, repítelo.
   Con un iPhone con un build 2.2 en la nube, `npx wrangler tail --env production` no debe enseñar
   `[sync-merkle] … 502`; si lo enseña, vuelve al Worker anterior (marcha atrás) y repite los pasos 2 y 3.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior> --env production`. Columna: `g18_01_rollback.sql`, que aborta
si alguna cuenta ya tiene un enlace. **Cuidado con desplegar después el Worker desde `2.1`** (o desde cualquier rama sin
`manifest_version: 2`): con `v2`, TODA alta de cuenta de un 2.2 lleva la columna (a NULL), y un Worker viejo la rechaza
entera (`unknown_column`); el teléfono la aparta para siempre, también lo que tuviera en cola sin red. Desde esta rama el
`predeploy` lo impide (`gateway/scripts/check-manifest-not-older.mjs`), pero **2.1 no trae ese guard hasta que se mezcle
2.2 en 2.1**: hasta entonces, el Worker de producción no se despliega desde 2.1.

## `g21_01_cashflow_line_amount_changes.sql` — cambios «desde este mes» del flujo de caja (aplicada en los dos entornos el 2026-10-22)

> **Aplicada el 2026-10-22 en staging y producción** (Frank, misma vía que g18_01), re-aplicada en staging para comprobar
> que es idempotente. Staging: Worker `af424141` → `043cdff6`, `/config` anuncia `manifestVersion 3`, sonda g21 de un
> solo uso **10/10** (push v3 entra; pull v3 baja la columna; pull v1/v2 la podan; Merkle 200 en v1/v2/v3; un push v2 no
> la borra) y goldens `test/sync.goldens.test.ts` **13/13**. Producción: DDL tras g18_01, Worker `ea8206c8` →
> `2e2c05c4` con `manifestVersion 3`, PostgREST sirve la columna. **Sin medir con tráfico real**: en 3 min de
> `wrangler tail` no entró ninguna petición de teléfonos. Marcha atrás de producción: `npx wrangler rollback ea8206c8
> --env production` **solo** junto con los dos `*_rollback.sql` (ver el guard de manifest).
>
> **La sonda `qa/cloud/g18_01-staging-probe.sh` da ahora 7/10 en staging, y no es un fallo:** sus tres rojos son la
> aserción literal `manifest_version == 2`, y el Worker anuncia 3. Las siete comprobaciones funcionales pasan.

**Ni staging ni producción.** La sesión que lo escribió no lo aplicó en staging a propósito: con el Worker de staging en
`manifest_version: 2`, el DDL solo es inocuo, pero desplegar ahí el Worker v3 que lo necesita habría cambiado lo que
prueban otras sesiones a la vez. **Lo aplica Jürgen** (card «Aplicar el DDL g21_01 y desplegar el Worker v3»).

Qué es: `cashflow_lines.amount_changes_raw text` nullable, con los cambios de monto «este mes y los siguientes» de una
línea del plan (`yyyy-MM=monto,…`). Va con el Worker de `manifest_version: 3` (`qa/cloud/README.md`, entrada g21_01).

**Depende de g18_01.** El Worker v3 sirve también la columna de la v2 (`accounts.parent_account_id`): en un entorno sin
g18_01, el Merkle de `accounts` de cualquier teléfono que pida `v2` o `v3` da 502. Si g18_01 sigue pendiente en ese
entorno, va primero (su sección, arriba).

### Los pasos, en orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir antes.** *SQL Editor* → *New query*:
   ```sql
   select column_name from information_schema.columns
    where table_schema = 'public'
      and ((table_name = 'accounts' and column_name = 'parent_account_id')
        or (table_name = 'cashflow_lines' and column_name = 'amount_changes_raw'));
   ```
   Tiene que salir `parent_account_id`. Si falta, aplica antes g18_01. Si ya sale `amount_changes_raw`, salta al paso 4.
2. **Aplicar.** *New query* → pega `qa/cloud/g21_01_cashflow_line_amount_changes.sql` entero → *Run*. Tiene que salir el
   aviso `g21_01 OK · cashflow_lines.amount_changes_raw text nullable, grants heredados`. Con un error no se aplicó nada
   (va en transacción): para y avisa a Frank.
3. **Comprobar.** Repite la consulta del paso 1: salen las dos columnas.
4. **Desplegar el Worker, SOLO después del paso 3**, desde `2.2` con este PR mergeado: `cd gateway && npm ci && npm run
   deploy:staging` (staging) o `npm run deploy:production`. El `predeploy` tiene que decir `check-manifest-not-older: OK
   (desplegado v…, este árbol v3)`. Apunta el `Current Version ID` y el anterior.
5. **Comprobar el Worker.** `curl -s -A yala <url del gateway>/config` trae `"sync":{"manifestVersion":3}`. Con un iPhone
   con esta build en la nube, `npx wrangler tail` (con `--env production` en producción) no debe enseñar
   `[sync-merkle] … 502`.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>`. Columna: `g21_01_rollback.sql`, idempotente, que aborta si
alguna línea ya tiene cambios. Tras volver el Worker atrás, un teléfono que ya apuntó «backend = 3» manda la columna hasta
su siguiente pull, y el Worker v2 rechaza esas filas enteras (`unknown_column`) en ese hueco.

## `bandeja_2_4_sugerido_ia.sql` — lo que propuso Yala IA en un pendiente (PENDIENTE, 2026-12-31)

**Estado:** **PENDIENTE en staging y en producción.** Lo despliega Dan. Este SQL no frena la app ni la web: sin él, el iPhone
guarda la marca y la sube al llegar la v21, y la web sigue con las 50 últimas de la preferencia (YAL-937). **Lo que sí frena
TestFlight es el esquema de iCloud**: `CD_InboxDraft.CD_aiSuggestionRaw` (`STRING`, sin índices) está en
`pendingProductionDeploy` y se despliega a Production antes de subir la build.

Qué es: `inbox_drafts.ai_suggestion_raw text`, nullable, sin CHECK. Manifest personal **v21**. Lee la columna solo la web
(`grant select (ai_suggestion_raw)` a `yala_web`); el conector de IA (`yala_mcp_reader`) no.

### Orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

0. **Antes, `devoluciones_2_4_refund_bag.sql`** (entrada siguiente): el Worker v21 lleva también la columna de la v20. Los
   dos SQL pueden ir seguidos y con un solo despliegue del Worker.
1. **Medir.** `bash qa/cloud/bandeja_2_4_sugerido_ia-remote.sh staging state`. Con la fila `text YES` ya está: salta al 3.
2. **Aplicar.** `bash qa/cloud/bandeja_2_4_sugerido_ia-remote.sh staging apply`. Responde `[]` y luego el estado. Aborta
   entera si la columna existe con otro tipo, si `authenticated` no hereda los grants, si el conector pudiera leerla o si la
   web pudiera escribirla. Repetir 1 y 2 con `production`.
3. **Worker, SOLO después del paso 2 en ese entorno**, desde `2.4` con este cambio mergeado:
   `cd gateway && npm ci && npm run deploy:staging` y, tras el paso 2 en producción, `npm run deploy:production`. Al revés, la
   verificación de los teléfonos que hablen la v21 daría 502.
4. **Comprobar.** `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` y el de producción traen
   `"manifestVersion":21`.
5. **Esquema de iCloud, antes de subir a TestFlight** (independiente de los pasos 1 a 4). En los dos contenedores,
   `iCloud.com.jurgenschmidt.yala` y `.dev`: añadir en Development `CD_aiSuggestionRaw` (`STRING`, sin índices) a
   `CD_InboxDraft`, desplegar a Production, volver a exportar los `*-production.ckdb` y retirar su línea de
   `pendingProductionDeploy`. Pasos en `docs/cloudkit-schema-diff-2.1.md` §3-§6.
6. **La app y después la web.**

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (con `--env production` en producción). Columna:
`bash qa/cloud/bandeja_2_4_sugerido_ia-remote.sh <entorno> rollback`, que aborta si algún pendiente ya tiene la marca.

## `devoluciones_2_4_refund_bag.sql` — la unión entre un gasto y sus devoluciones (PENDIENTE, 2026-12-31)

**Estado:** **PENDIENTE en staging y en producción.** Lo despliega Dan. Este SQL no frena la app: con el servidor en la v19,
el iPhone guarda la unión, la apunta y la sube al llegar la v20 (YAL-920). **Lo que sí frena TestFlight es el esquema de
iCloud**: `CD_TransactionItem.CD_refundBagID` (`STRING`, sin índices) está en `pendingProductionDeploy` y se despliega a
Production antes de subir la build.

Qué es: `tx_items.refund_bag_id text`, nullable, sin CHECK. Manifest personal **v20**. Medido el 2026-12-31: los dos Workers
anuncian la v19.

### Orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/devoluciones_2_4_refund_bag-remote.sh staging state`. Con la fila `text YES` ya está: salta al 3.
2. **Aplicar.** `bash qa/cloud/devoluciones_2_4_refund_bag-remote.sh staging apply`. Responde `[]` y luego el estado. Aborta
   entera si la columna existe con otro tipo, si `authenticated` no hereda los grants o si el conector o la web pudieran
   escribirla. Repetir 1 y 2 con `production`.
3. **Worker, SOLO después del paso 2 en ese entorno**, desde `2.4` con este cambio mergeado:
   `cd gateway && npm ci && npm run deploy:staging` y, tras el paso 2 en producción, `npm run deploy:production`. Al revés, la
   verificación de los teléfonos que hablen la v20 daría 502.
4. **Comprobar.** `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` y el de producción traen
   `"manifestVersion":20`.
5. **Esquema de iCloud, antes de subir a TestFlight** (independiente de los pasos 1 a 4). En los dos contenedores,
   `iCloud.com.jurgenschmidt.yala` y `.dev`: añadir en Development `CD_refundBagID` (`STRING`, sin índices) a
   `CD_TransactionItem`, desplegar a Production, volver a exportar los `*-production.ckdb` y vaciar
   `pendingProductionDeploy`. Pasos en `docs/cloudkit-schema-diff-2.1.md` §3-§6. `scripts/asc-preflight.sh` frena la subida
   mientras falte.
6. **La app y la web**, después.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (con `--env production` en producción). Columna:
`bash qa/cloud/devoluciones_2_4_refund_bag-remote.sh <entorno> rollback`, que aborta si algún registro ya tiene la unión.

## `ventas_cuotas_2_4_columns.sql` — ventas en cuotas (APLICADA en staging y producción el 2026-12-11, aplicado por Dan)

**Estado:** **PENDIENTE en staging y en producción.** Nada aplicado ni desplegado: la sesión que la escribió no despliega.
Lo despliega Dan. **Bloquea la subida a TestFlight** solo por el esquema de iCloud (los cinco `CD_sale*` en
`pendingProductionDeploy`); para la nube no es bloqueante: la app declara la versión más baja entre la suya y la del
Worker, así que sin este despliegue las ventas viajan por iCloud y en Modo Nube se apuntan por columna y se suben al
llegar la v18.

Qué es: `scheduled_payments.sale_total numeric(18,4)`, `sale_installment_count integer`, `sale_first_due_date
timestamptz`, `sale_counts_as text` (`repayment` o NULL = ingreso) y `sale_person_zone_id text`. Todas nullable, sin
CHECK, grants de tabla heredados. Manifest personal **v18**. La v16 es la de las cuotas (`cuotas_2_4_columns.sql`, #1431) y la v17 la
de Metas 2.4 (`metas_2_4_tables.sql`, entrada siguiente, #1434): el Worker v18 lleva también sus columnas, así que **los DDL de la v16 y la v17 se aplican antes
que este Worker**. Si al mergear otra columna ya tomó la 18, esta pasa a la siguiente libre: cambian `since`,
`manifest_version` y `SyncCapability.ventasCuotasSince` juntos.

### Orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/ventas_cuotas_2_4-remote.sh staging state`. Con las cinco filas (`numeric`, `integer`,
   `timestamp with time zone`, `text`, `text`, todas `YES`) ya está: salta al paso 3.
2. **Aplicar.** `bash qa/cloud/ventas_cuotas_2_4-remote.sh staging apply`. Responde `[]` y luego el estado. Aborta entera
   si una columna existe con otro tipo o si `authenticated` no hereda los grants. Repetir 1 y 2 con `production`.
3. **Worker, SOLO después del paso 2 en ese entorno** (y de las v16 y v17), desde `2.4` con este cambio mergeado:
   `cd gateway && npm ci && npm run deploy:staging` y, tras el paso 2 en producción, `npm run deploy:production`.
   El `predeploy` corre `check-manifest-not-older`.
4. **Comprobar.** `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` y el de producción
   traen `"manifestVersion":18`.
5. **La app** puede ir antes o después: con un Worker anterior apunta los cambios por columna y los sube al llegar la v18.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (con `--env production` en producción). Columnas:
`bash qa/cloud/ventas_cuotas_2_4-remote.sh <entorno> rollback`, que aborta si alguna fila ya tiene valor en ellas.

## `metas_2_4_tables.sql` — metas de ahorro, TREA de la cuenta y marca de meta (APLICADA en staging y producción el 2026-12-11, aplicado por Dan)

**Estado:** **PENDIENTE en staging y en producción.** Nada aplicado ni desplegado: la sesión que la escribió no despliega.
Lo despliega Dan. **Bloquea la subida a TestFlight** solo por el esquema de iCloud (los `CD_` de `CD_SavingsGoal`,
`CD_annualYieldRate`, `CD_termDepositMaturity` y `CD_metaRef` en `pendingProductionDeploy`); para la nube no es
bloqueante: la app declara la versión más baja entre la suya y la del Worker, así que sin este despliegue las metas viajan
por iCloud y en Modo Nube se apuntan y se suben al llegar la v17. **La app funciona con un servidor sin la tabla.**

Qué es: la **primera tabla personal nueva** desde el lanzamiento (`savings_goals`, con la forma de las otras 16: PK
`(user_id, sync_id)`, `server_seq`, `field_hlcs`, tombstone, RLS, `stamp_server_seq` y `cap_future_hlc`), más
`accounts.annual_yield_rate numeric(18,8)`, `accounts.term_deposit_maturity timestamptz` y `tx_items.meta_ref text`, todas
nullable y sin CHECK. Añade `savings_goals` a la lista cerrada de `apply_delta` y de `claim_account` (§3 del fichero,
reescritura desde `pg_get_functiondef` con una sustitución comprobada). Manifest personal **v17**. Si al mergear otra
columna ya tomó la 17, esta pasa a la siguiente libre: cambian `since`, `manifest_version` y `SyncCapability.metasSince`
juntos.

### Orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/metas_2_4-remote.sh staging state`. Con la tabla, las tres columnas y `apply_delta`
   aceptando `savings_goals`, ya está: salta al paso 3.
2. **Aplicar.** `bash qa/cloud/metas_2_4-remote.sh staging apply`. Aborta entera si algo no es lo esperado (§4). Repetir
   1 y 2 con `production`.
3. **Worker, SOLO después del paso 2 en ese entorno**, desde `2.4` con este cambio mergeado:
   `cd gateway && npm ci && npm run deploy:staging` y, tras el paso 2 en producción, `npm run deploy:production`. Al
   revés, el pull y el Merkle de un teléfono v17 piden `savings_goals` a PostgREST sin la tabla: 502 en cada ciclo.
4. **Comprobar.** `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` y el de producción
   traen `"manifestVersion":17`. El Worker que sale de `2.4` lleva también la regla del límite (v15, `g44_01`) y las
   cuotas (v16, `cuotas_2_4_columns.sql`): pide las TRES migraciones aplicadas en ese entorno antes del paso 3.
5. **La app** puede ir antes o después: con un Worker v16 no emite ni hashea la tabla, apunta lo que cambia y lo sube al
   llegar la v17.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (con `--env production` en producción). Tabla y columnas:
`bash qa/cloud/metas_2_4-remote.sh <entorno> rollback`, que aborta si hay metas o valores en las columnas nuevas.

## `g44_01_budget_limit_rule.sql` — la regla del límite de un presupuesto (APLICADA en staging y producción el 2026-12-11, aplicado por Dan)

**Estado:** **PENDIENTE en staging y en producción.** Nada aplicado ni desplegado: la sesión que la escribió no despliega.
Lo despliega Dan. No es bloqueante: la app declara la versión más baja entre la suya y la del Worker, así que sin este
despliegue todo sigue como hoy (la regla viaja por iCloud, no por la nube).

Qué es: `budgets.limit_rule text` y `budgets.limit_rule_percent numeric(18,4)`, nullables y sin CHECK. NULL en la regla es
«fijo» y NULL en el porcentaje es 0: la app emite NULL para esos valores, así que los presupuestos de antes cuadran en el
Merkle sin reescribir ninguna fila. Grants de tabla heredados para `authenticated`. Manifest personal **v15**. Medido el
2026-12-10: los dos gateways anuncian `manifestVersion: 14` en `/config`.

### Orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/g44_01-remote.sh staging state`. Con las dos columnas (`text YES` y `numeric YES`) ya está:
   salta al paso 3.
2. **Aplicar.** `bash qa/cloud/g44_01-remote.sh staging apply`. Responde `[]` y luego el estado de las dos columnas. Aborta
   entera si una existe con otro tipo o escala, o si `authenticated` no hereda los grants. Repetir 1 y 2 con `production`.
3. **Worker, SOLO después del paso 2 en ese entorno**, desde la rama `2.4` con este cambio mergeado:
   `cd gateway && npm ci && npm run deploy:staging` y, tras aplicar el paso 2 en producción, `npm run deploy:production`.
   El `predeploy` corre `check-manifest-not-older`.
4. **Comprobar.** `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` y
   `curl -s -A yala https://yala-gateway-production.misty-surf-6866.workers.dev/config` traen `"manifestVersion":16`: desde
   2026-12-10 `2.4` lleva también las cuotas (v16, entrada `cuotas_2_4_columns.sql`), así que el Worker que sale de `2.4`
   pide las DOS migraciones aplicadas antes del paso 3.
5. **La app** puede ir antes o después: con un Worker v14 apunta los cambios de regla y los sube al llegar la v15 o la v16.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (con `--env production` en producción). Columnas:
`bash qa/cloud/g44_01-remote.sh <entorno> rollback`, que aborta si algún presupuesto ya tiene una regla guardada.

## `cuotas_2_4_columns.sql` — compras en cuotas y préstamos del banco (APLICADA en staging y producción el 2026-12-11, aplicado por Dan)

**Estado:** **PENDIENTE en staging y en producción.** Nada aplicado ni desplegado: la sesión que la escribió no despliega.
Lo despliega Dan. **Bloquea la subida a TestFlight** solo por el esquema de iCloud (los siete `CD_` en
`pendingProductionDeploy`); para la nube no es bloqueante: la app declara la versión más baja entre la suya y la del
Worker, así que sin este despliegue las cuotas y los préstamos viajan por iCloud y en Modo Nube se apuntan y se suben al
llegar la v16.

Qué es: `tx_items.installment_count integer`, `installment_annual_rate numeric(18,8)`, `installment_first_due_date
timestamptz` y `scheduled_payments.loan_principal numeric(18,4)`, `loan_annual_rate numeric(18,8)`, `loan_installment_count
integer`, `loan_first_due_date timestamptz`. Todas nullable, sin CHECK, grants de tabla heredados. Manifest personal
**v16**. La v15 es la del límite de presupuestos (PR #1429, `budgets.limit_rule*`): si ya está en `2.4`, el Worker v16
lleva también sus columnas, así que su DDL se aplica antes que el Worker. Si al mergear otra columna ya tomó la 16, esta pasa a la siguiente libre: cambian `since`,
`manifest_version` y `SyncCapability.cuotasSince` juntos.

### Orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/cuotas_2_4-remote.sh staging state`. Con las siete filas (`integer`, `numeric`,
   `timestamp with time zone`, todas `YES`) ya está: salta al paso 3.
2. **Aplicar.** `bash qa/cloud/cuotas_2_4-remote.sh staging apply`. Responde `[]` y luego el estado. Aborta entera si una
   columna existe con otro tipo o si `authenticated` no hereda los grants. Repetir 1 y 2 con `production`.
3. **Worker, SOLO después del paso 2 en ese entorno**, desde `2.4` con este cambio mergeado:
   `cd gateway && npm ci && npm run deploy:staging` y, tras el paso 2 en producción, `npm run deploy:production`.
   El `predeploy` corre `check-manifest-not-older`.
4. **Comprobar.** `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` y el de producción
   traen `"manifestVersion":16`.
5. **La app** puede ir antes o después: con un Worker v14 apunta los cambios por columna y los sube al llegar la v16.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (con `--env production` en producción). Columnas:
`bash qa/cloud/cuotas_2_4-remote.sh <entorno> rollback`, que aborta si alguna fila ya tiene valor en ellas.

## `g41_01_scheduled_payment_brand_logo.sql` — el logo del catálogo elegido a mano en un pago planificado (PENDIENTE, 2026-12-06)

**Estado:** **PENDIENTE en staging y en producción.** Nada aplicado ni desplegado: la sesión que la escribió no despliega.
Lo despliega Dan. No es bloqueante: la app declara la versión más baja entre la suya y la del Worker, así que sin este
despliegue todo sigue como hoy (el logo elegido viaja por iCloud, no por la nube).

Qué es: `scheduled_payments.brand_logo_id text` nullable, con el id del comercio del catálogo elegido a mano, `none`
(«Sin logo» o foto propia) o NULL (automático). Grants de tabla heredados para `authenticated`; `yala_mcp_reader` la lee
por su grant de tabla, como `custom_logo_ref`. Manifest personal **v14**. Medido el 2026-12-06: los dos gateways anuncian
`manifestVersion: 13` en `/config`, así que la v13 ya está fuera y esta es la única pieza pendiente.

### Orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/g41_01-remote.sh staging state`. Con `brand_logo_id text YES` ya está: salta al paso 3.
2. **Aplicar.** `bash qa/cloud/g41_01-remote.sh staging apply`. Responde `[]` y luego el estado
   (`[{"column_name":"brand_logo_id","data_type":"text","is_nullable":"YES"}]`). Aborta entera si la columna existe con
   otro tipo o si `authenticated` no hereda los grants. Repetir 1 y 2 con `production`.
3. **Worker, SOLO después del paso 2 en ese entorno**, desde la rama `2.3.1` con este cambio mergeado:
   `cd gateway && npm ci && npm run deploy:staging` y, tras aplicar el paso 2 en producción, `npm run deploy:production`.
   El `predeploy` corre `check-manifest-not-older`.
4. **Comprobar.** `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` y
   `curl -s -A yala https://yala-gateway-production.misty-surf-6866.workers.dev/config` traen `"manifestVersion":14`.
5. **La app** puede ir antes o después: con un Worker v13 apunta los cambios y los sube al llegar la v14.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (con `--env production` en producción). Columna:
`bash qa/cloud/g41_01-remote.sh <entorno> rollback`, que aborta si algún pago ya tiene un logo elegido.

## `g40_01_inbox_draft_chosen_group.sql` — el grupo elegido de un borrador de la Bandeja (PENDIENTE, 2026-12-05)

**Estado:** **PENDIENTE en staging y en producción.** Nada aplicado ni desplegado: la sesión que la escribió no despliega.
Hay que hacerlo **antes de publicar 2.3.1**.

Qué es: `inbox_drafts.chosen_group_id text` nullable, con el UUID del grupo elegido en un borrador de la Bandeja dejado
para después (decisión A de Jürgen del 4-dic-2026). Grants de tabla heredados para `authenticated`; el rol de lectura web
no la ve. Manifest personal **v13**.

### Orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/g40_01-remote.sh <staging|production> state`. Con `chosen_group_id text YES` ya está: salta al
   paso 3.
2. **Aplicar.** `bash qa/cloud/g40_01-remote.sh <staging|production> apply`. Responde `[]` y luego el estado. Aborta entera
   si la columna existe con otro tipo, si `authenticated` no hereda los grants o si `yala_mcp_reader` la puede leer.
3. **Worker, SOLO después del paso 2**, desde la rama con este cambio: `cd gateway && npm ci && npm run deploy:staging` y,
   tras aplicar el paso 2 en producción, `npm run deploy:production`. El `predeploy` corre `check-manifest-not-older`.
4. **Comprobar.** `curl -s -A yala <url del gateway>/config` trae `"manifestVersion":13`.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>`. Columna: `bash qa/cloud/g40_01-remote.sh <entorno>
rollback`, que aborta si algún borrador ya tiene un grupo elegido.

## `g37_01_group_is_person.sql` — una persona es un grupo de dos (STAGING, 2026-11-26; producción PENDIENTE)

**Estado:** **APLICADA en staging el 2026-11-26** (`g37_01-remote.sh staging state`: `boolean/NO/false`, reader con la
columna al final, 0 personas marcadas). **Producción NO**: Jürgen aprobó solo staging. El Worker v4 no está desplegado
en ningún entorno (`/config` sigue en `groupsManifestVersion: 3`).

Qué es: `split_groups.is_person boolean NOT NULL DEFAULT false`, en claro, con su grant de UPDATE por columna y el reader
de `split_groups` recreado con la columna al final (lote 1 de Compartido). `apply_group_delta` y `create_group` no
cambian. NOT NULL con default a propósito: así toda fila de antes hashea `false` en el servidor, igual que en el teléfono.

### Orden (staging `fostjbbwstyuunmmefuk`; producción `kefvaiymtgytemwbltlz`, cuando Jürgen lo decida)

1. **Medir.** `bash qa/cloud/g37_01-remote.sh <staging|production> state`. Con `columna: boolean/NO/false` y `reader: true`
   ya está: salta al paso 3.
2. **Aplicar.** `bash qa/cloud/g37_01-remote.sh <staging|production> apply`. Responde `[]` y luego el estado. Aborta entera
   si el reader no está en la versión medida (md5 `dff883b4…`, §1 del fichero).
3. **Worker, SOLO después del paso 2**, desde `2.3` con este cambio: `cd gateway && npm ci && npm run deploy:<entorno>`. El
   `predeploy` corre además `check-groups-columns-applied.mjs`, que **para** si la base no tiene alguna columna del
   manifest de Grupos (medido el 2026-11-26: producción para con `split_groups.is_person`).
4. **Comprobar.** `curl -s -A yala <url del gateway>/config` trae `"groupsManifestVersion":4`.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>`. Columna y reader: `bash qa/cloud/g37_01-remote.sh <entorno>
rollback` (se pierde la marca: las personas vuelven a verse como grupos).

## `g29_01_group_change_author.sql` — quién hizo cada cambio de un grupo (APLICADA, 2026-11-02)

**Estado:** **APLICADA en staging y en producción el 2026-11-02**, con el Worker del manifest de Grupos **v3** en los dos
(`g29_01-remote.sh … state`: las dos columnas `text` y los dos readers con la columna al final; `/config` de los dos da
`"sync":{"manifestVersion":6,"groupsManifestVersion":3}`). Worker de staging `925a42da…` → `453090c6-70d6-42cd-ba77-1d32ecac83b2`;
producción `d0737d7a…` → `9b651957-c662-40d5-ad21-b6ef870d5a85`. Sonda de staging `g29_01-staging-probe.sh`, 12/12.

Qué es: `split_expenses.last_edited_by_member_key` y `split_settlements.recorded_by_member_key`, `text` nullable en claro,
con su grant de UPDATE por columna (en Grupos no se hereda) y los dos readers del pull recreados con la columna al final.
`apply_group_delta` no cambia. Card xi74.

### Si hay que repetirla (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/g29_01-remote.sh <staging|production> state`. Con las dos columnas `text` y los readers en
   `true` ya está: salta al paso 3.
2. **Aplicar.** `bash qa/cloud/g29_01-remote.sh <staging|production> apply`. Responde `[]` y luego el estado. Aborta entera
   si un reader no está en la versión medida (md5 en §1 del fichero).
3. **Worker, SOLO después del paso 2**, desde `2.2` con este cambio: `cd gateway && npm ci && npm run deploy:staging` o
   `npm run deploy:production`. El `predeploy` dice `check-manifest-not-older: OK (… grupos desplegado v2, este árbol v3)`.
4. **Comprobar.** `curl -s -A yala <url del gateway>/config` trae `"groupsManifestVersion":3`. En staging, además,
   `GROUPS_ENC_KEY="$(cat ~/Secrets/yala-groups-enc/staging.key)" bash qa/cloud/g29_01-staging-probe.sh` → `12/12 PASS`.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (último recurso: un teléfono con «backend = 3» apuntado
manda las columnas a un Worker v2 hasta su siguiente pull, `unknown_column`). Columnas y readers:
`bash qa/cloud/g29_01-remote.sh <entorno> rollback` (no aborta con datos: solo se pierde quién hizo cada cambio).

## `g28_01_tx_items_split_lines.sql` — las líneas de tu parte de un gasto de grupo (APLICADA, 2026-11-01)

**Estado:** **APLICADA en staging y en producción el 2026-11-01**, con el Worker v6 en los dos (medido con `g28_01-remote.sh … state`: `text`, nullable, grant heredado; `/config` de los dos da `"sync":{"manifestVersion":6,"groupsManifestVersion":2}`). Worker de staging `0d84adaf…` → `925a42da-8047-4150-8293-691e78a4aa03`; producción `36fc05ae…` → `d0737d7a-2964-4463-b70d-e7a10f37cb6f`. La sonda de staging, 15/15.

Qué es: `tx_items.split_lines_raw text`, nullable, con la receta de tu parte en líneas. Va con el Worker de
`manifest_version: 6` (`qa/cloud/README.md`, entrada g28_01). La aplicó la sesión de la card 1 de Grupos B por la
Management API, sin pasar por el *SQL Editor*.

### Si hay que repetirla (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir.** `bash qa/cloud/g28_01-remote.sh <staging|production> state`. Con `"tipo":"text"` ya está: salta al paso 3.
2. **Aplicar.** `bash qa/cloud/g28_01-remote.sh <staging|production> apply`. Responde `[]` y luego el estado con
   `"tipo":"text","nullable":"YES","grant_update":true`. Con un error no se aplicó nada (va en transacción, con
   `lock_timeout` de 5 s: si choca con tráfico, se relanza).
3. **Worker, SOLO después del paso 2**, desde `2.2` con este cambio: `cd gateway && npm ci && npm run deploy:staging` o
   `npm run deploy:production`. El `predeploy` dice `check-manifest-not-older: OK (personal desplegado v5, este árbol v6 …)`.
   Apunta el `Current Version ID` y el anterior.
4. **Comprobar.** `curl -s -A yala <url del gateway>/config` trae `"manifestVersion":6`. En staging, además,
   `bash qa/cloud/g28_01-staging-probe.sh` → `15/15 PASS`.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>` (último recurso: en el hueco, un teléfono con «backend = 6»
apuntado pierde sus altas de movimientos con `unknown_column`; detalle en la cabecera de `g28_01_rollback.sql`). Columna:
`bash qa/cloud/g28_01-remote.sh <entorno> rollback`, que aborta si algún movimiento ya tiene receta.

## `g26_01_credit_card_cycle.sql` — el día de corte y el aviso de la tarjeta (aplicada según la card nmtk)

**Nombre:** se escribió como `g25_01` y se renombró a `g26_01` al rebasar sobre 2.2 (2026-10-30): `g25_01` ya era `groups_forget_user` (`g25_01_forget_user_keeps_an_admin.sql`) y los dos traían un `g25_01_rollback.sql`. **Estado:** la card nmtk dice que se aplicó con el Worker v5 el 2026-10-27; medido el 2026-10-30, `/config` de staging y de producción da `"sync":{"manifestVersion":5,"groupsManifestVersion":2}`. Re-aplicarla es un no-op (salvo el comentario de las columnas, que pasaría a decir g26_01).

**Ni staging ni producción.** La sesión que lo escribió (card nmtk) no despliega backend. **Lo aplica Jürgen** o una sesión
de despliegues autorizada. **Va después de g24_01**: el Worker v5 pide también la columna de g24_01.

Qué es: `accounts.credit_card_statement_day integer` y `accounts.credit_card_reminder_days_before integer`, nullable. Van
con el Worker de `manifest_version: 5` (`qa/cloud/README.md`, entrada g26_01).

### Los pasos, en orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir antes.** *SQL Editor* → *New query*:
   ```sql
   select column_name from information_schema.columns
    where table_schema = 'public' and table_name = 'accounts'
      and column_name in ('credit_card_statement_day', 'credit_card_reminder_days_before');
   ```
   Si ya salen las dos, salta al paso 4.
2. **Aplicar.** *New query* → pega `qa/cloud/g26_01_credit_card_cycle.sql` entero → *Run*. Tiene que salir el aviso
   `g26_01 OK · accounts.credit_card_statement_day y credit_card_reminder_days_before integer nullable, grants heredados`.
   Con un error no se aplicó nada (va en transacción): para y avisa a Frank.
3. **Comprobar.** Repite la consulta del paso 1: salen las dos.
4. **Desplegar el Worker, SOLO después del paso 3** (y de g24_01), desde `2.2` con este cambio mergeado: `cd gateway && npm
   ci && npm run deploy:staging` (staging) o `npm run deploy:production`. El `predeploy` tiene que decir
   `check-manifest-not-older: OK (desplegado v4, este árbol v5)` (o `v3` si g24_01 tampoco estaba). Apunta el
   `Current Version ID` y el anterior.
5. **Comprobar el Worker.** `curl -s -A yala <url del gateway>/config` trae `"sync":{"manifestVersion":5,"groupsManifestVersion":2}`. Con un iPhone
   con esta build en la nube, `npx wrangler tail` (con `--env production` en producción) no debe enseñar
   `[sync-merkle] … 502`.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>`. Columnas: `g26_01_rollback.sql`, idempotente, que aborta
si alguna cuenta ya tiene día de corte o días de aviso.

## `g24_01_favorite_destination.sql` — el destino de un favorito de transferencia (PREPARADA, sin aplicar)

**Ni staging ni producción.** La sesión que lo escribió (lote 12.2, card da5d) no despliega backend. **Lo aplica Jürgen**
o una sesión de despliegues autorizada (card da5d, en «blocked» hasta entonces).

Qué es: `favorite_payments.destination_account_ref uuid` nullable, con el `shortcutID` de la cuenta destino de un favorito
de transferencia. Va con el Worker de `manifest_version: 4` (`qa/cloud/README.md`, entrada g24_01). No depende de nada más
que de g18_01 y g21_01, ya aplicadas en los dos entornos.

### Los pasos, en orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir antes.** *SQL Editor* → *New query*:
   ```sql
   select column_name from information_schema.columns
    where table_schema = 'public' and table_name = 'favorite_payments' and column_name = 'destination_account_ref';
   ```
   Si ya sale `destination_account_ref`, salta al paso 4.
2. **Aplicar.** *New query* → pega `qa/cloud/g24_01_favorite_destination.sql` entero → *Run*. Tiene que salir el aviso
   `g24_01 OK · favorite_payments.destination_account_ref uuid nullable, grants heredados`. Con un error no se aplicó nada
   (va en transacción): para y avisa a Frank.
3. **Comprobar.** Repite la consulta del paso 1: sale la columna.
4. **Desplegar el Worker, SOLO después del paso 3**, desde `2.2` con este cambio mergeado: `cd gateway && npm ci && npm run
   deploy:staging` (staging) o `npm run deploy:production`. El `predeploy` tiene que decir `check-manifest-not-older: OK
   (desplegado v3, este árbol v4)`. Apunta el `Current Version ID` y el anterior.
5. **Comprobar el Worker.** `curl -s -A yala <url del gateway>/config` trae `"sync":{"manifestVersion":4}`. Con un iPhone
   con esta build en la nube, `npx wrangler tail` (con `--env production` en producción) no debe enseñar
   `[sync-merkle] … 502`.

**Marcha atrás.** Worker: `npx wrangler rollback <id anterior>`. Columna: `g24_01_rollback.sql`, idempotente, que aborta si
algún favorito ya tiene destino. Tras volver el Worker atrás, un teléfono que ya apuntó «backend = 4» manda la columna hasta
su siguiente pull, y el Worker v3 rechaza esas filas enteras (`unknown_column`) en ese hueco.

## `g22_01_set_member_role.sql` — hacer o quitar administrador en un grupo de la nube (aplicada en los dos entornos el 2026-10-22)

> **Aplicada el 2026-10-22 en staging y producción** (Frank, con el token de gestión por `/database/query`, envuelta en
> `begin;`/`commit;`, autorizado por Jürgen en el encargo). Antes, en los dos: `set_member_role` no existía y los md5 eran
> los de partida (`e716f203…` / `a4bbcff1…`). Después, en los dos: una fila con `prosecdef = true`,
> `proconfig = {search_path=public}`, `anon_puede = false`, `authenticated_puede = true`, y los md5 nuevos
> (`efce7084…` / `f4820b99…`). Workers: staging `043cdff6` → `2574d9e8`, producción `2e2c05c4` → `9769f3fd`; `/config`
> sigue anunciando `manifestVersion 3` en los dos. Sonda en staging con el usuario A de test: `set_member_role` sobre un
> grupo ajeno contesta `yala_not_authorized` (el RPC existe y decide) y el control `nonexistent_rpc_probe`, 404
> `unknown rpc`. Falta la prueba con dos teléfonos (paso 5): ticket `groups-set-member-role-deploy`, en `qa`.

Qué es: un RPC nuevo, `public.set_member_role(text, text, text)`, que un admin activo usa para hacer admin a otro miembro
activo o quitárselo, y dos RPC redefinidos: `remove_member` y `leave_group` dejan además `role = 'member'` (quien sale
deja de ser admin, también si vuelve a entrar) y `remove_member` toma el mismo candado que `set_member_role`. No toca
tablas ni columnas. Va con el Worker que lo tiene en la allowlist (`gateway/src/groups/rpc.ts`) y con la app 2.2 que lo
llama. El detalle de las reglas y del banco, en `qa/cloud/README.md` (entrada g22_01).

**La migración trae una guarda por md5** sobre los dos cuerpos que redefine, y sus md5 de partida salen del DDL del repo
(medidos en el banco), **no de staging ni de producción**: si el cuerpo vivo difiere aunque sea en un espacio, la
migración aborta sin tocar nada. Por eso el paso 1 los mide.

**Sin dependencias de otras migraciones pendientes**: lee `group_members`, `split_groups`, `is_group_admin` y
`server_hlc`, que están en los dos entornos desde el 2026-07-16.

### Los pasos, en orden (staging `fostjbbwstyuunmmefuk` primero; luego producción `kefvaiymtgytemwbltlz`)

1. **Medir antes.** *SQL Editor* → *New query*:
   ```sql
   select p.proname, p.prosecdef, p.proconfig,
          has_function_privilege('anon', p.oid, 'EXECUTE') as anon_puede,
          has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_puede
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'set_member_role';
   ```
   Tiene que salir vacío. Si ya sale una fila, está aplicada: salta al paso 3. Y los dos cuerpos que se redefinen:
   ```sql
   select p.proname, md5(p.prosrc)
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname in ('remove_member', 'leave_group');
   ```
   Tienen que salir `remove_member e716f203c405437c95c82e47deae61b5` y `leave_group a4bbcff1bca1ac1cec09f372d577d1cc`
   (o, si ya está aplicada, `efce7084cb5cb5c902948f156c09f148` y `f4820b999e862b2f0ee6192855982318`). **Si sale otro,
   para y avisa a Frank**: el cuerpo vivo no es el del molde, la guarda abortaría, y hay que exportar el vivo
   (`select pg_get_functiondef('public.remove_member(text,text)'::regprocedure)`) para rehacer la migración sobre él.
2. **Aplicar.** *New query* → pega `qa/cloud/g22_01_set_member_role.sql` entero → *Run*. El fichero no trae
   `begin;`/`commit;`: el *SQL Editor* lo envuelve en una transacción, igual que `apply_migration` del conector. Con
   `psql`, `psql -1 -v ON_ERROR_STOP=1 -f qa/cloud/g22_01_set_member_role.sql "$..._DB_URL"`. Tiene que salir el aviso
   `g22_01 OK · set_member_role creada; remove_member y leave_group dejan role = member; grants intactos`. Con un
   error no se aplicó nada: para y avisa a Frank.
3. **Comprobar.** Repite las dos consultas del paso 1: una fila con `prosecdef = true`, `proconfig = {search_path=public}`,
   `anon_puede = false` y `authenticated_puede = true`, y los md5 nuevos (`efce7084…`, `f4820b99…`).
4. **Desplegar el Worker, SOLO después del paso 3**, desde `2.2` con el PR de L19-3 mergeado: `cd gateway && npm ci &&
   npm run deploy:staging` (staging) o `npm run deploy:production`. Apunta el `Current Version ID` que imprime y el
   anterior (`npx wrangler deployments list`, con `--env production` en producción). Ese deploy lleva también lo que
   `gateway/RUNBOOK.md` y las secciones de arriba tengan pendiente para ese entorno: el Worker de `2.2` es el de
   `manifest_version: 3`, así que **si g18_01 o g21_01 siguen sin aplicar en ese entorno, van antes** (sus secciones,
   arriba), o el Merkle de los teléfonos 2.2 da 502.
5. **Comprobar el Worker** con un build de `Yala Dev` contra staging (en producción, con un build 2.2 de TestFlight): en
   un grupo de la nube con otra persona, hazla administradora y quítaselo; en su teléfono, tras sincronizar, la insignia
   cambia. `npx wrangler tail` no debe enseñar `[groups-rpc] set_member_role upstream 404` (DDL sin aplicar) ni
   `rejected: yala_bad_input` (la app manda un rol que el RPC no conoce).

**Marcha atrás.** Primero el Worker: `npx wrangler rollback <id anterior>` (con `--env production` en producción). Después
la función: `qa/cloud/g22_01_rollback.sql`, idempotente y con su propia guarda: borra `set_member_role` y devuelve
`remove_member` y `leave_group` a su cuerpo del DDL (md5 de partida). Los roles que ya se cambiaron se quedan como
están: son el estado real del grupo. Con la función retirada y la app 2.2 instalada, hacer o quitar administrador en un grupo de la nube da el
error genérico hasta que vuelva.

## `/sync/pull` y `/sync/merkle` consultan las tablas en paralelo — solo Worker, sin SQL (staging y producción, 2026-11-14)

Card «Conectar con la cuenta tarda 22–50 s». Medido en el iPhone 14 (jur211296, 7.221 filas): cada página del pull costaba
~2,5 s aunque viniera vacía, porque el handler consultaba las ~22 tablas en serie. Ahora van en paralelo (misma respuesta;
`gateway/test/sync.parallelFanout.test.ts`). Entrar con la cuenta: 55 s → 32 s con la app sola → 16 s con este Worker.

**Desplegado desde la Mini** con un wrangler limpio en `/tmp`, sobre el árbol que YA corría en cada entorno más este
parche, comprobado byte a byte antes contra el script descargado (`/workers/scripts/<w>/content/v2`):

| Entorno | Base (lo que corría) | Versión nueva | Humo |
|---|---|---|---|
| Staging | `9f2677a03` (2.3 con Yala web lote 3), versión `91ce70fc…` | `63c3ba2a-8695-48bf-8c25-0a35a36a205e` | medido en el iPhone: 16 s |
| Producción | `3b8529af1` (2.3 hasta el correo del banco; SIN el cupo de recibos de Grupos ni Yala web lote 3), versión `07a72c09…` | `307ce4f4-11e5-4a10-81ee-8bece4df1b5f` | `/config` 200; `/sync/pull` y `/sync/merkle` sin JWT → 401 `yala_attest_required`; script subido idéntico al verificado |

**Ojo al próximo despliegue de producción desde 2.3:** subirá también el cupo de recibos de Grupos (`8706398c4`) y Yala web
lote 3, que hoy NO están en producción.

## Referencias

- Detalle por migración y su historia: `qa/cloud/README.md` (la entrada de `g14_01` está en
  `:1558-1594`; las de `g13_04` y `g13_05` **no existen** — ver el ticket citado arriba).
- Tabla de accesos por entorno: `.claude/agent-memory/frank/reference_verificar_backend_yala.md`.
- Los tickets que dejaron esto pendiente: `tickets/done/rejoin-tap-renotifies-admins.md` (g13_04),
  `tickets/done/groups-archived-group-rejects-join.md` (g13_05), `tickets/done/groups-budget.md`
  (g14_01).
