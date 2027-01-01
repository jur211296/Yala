# qa/cloud — Modo Nube backend contract checks (I5)

<!-- INDICE:inicio — generado por scripts/indexar_doc.py, no editar a mano -->

## Índice (49 entradas)

> **No hace falta leer este fichero entero** — son 177 KB. Localiza la entrada
> aquí y salta a ella.

- `—` [Running the RLS gate](#running-the-rls-gate)
- `—` [Goldens de I7a (Worker `/account/*` contra staging)](#goldens-de-i7a-worker-account-contra-staging)
- `—` [IdentityRemap (§b.4, DIFERIDOS #29) — traducción client-side, op first-class diferido a v2](#identityremap-b4-diferidos-29--traduccin-client-side-op-first-class-diferido-a-v2)
- `—` [Reversa server-side (I11-3, §h) — columnas `reverse_*` + acciones del RPC](#reversa-server-side-i11-3-h--columnas-reverse--acciones-del-rpc)
- `—` [Heartbeat del lease (I14-pre) — acción `heartbeat` del RPC `migration_progress`](#heartbeat-del-lease-i14-pre--accin-heartbeat-del-rpc-migrationprogress)
- `—` [delete_personal_account (G5-D1) — borrado GDPR del corpus personal + verificación WIRE one-shot](#deletepersonalaccount-g5-d1--borrado-gdpr-del-corpus-personal--verificacin-wire-one-shot)
- `—` [g12_01 — delete_personal_account TAMBIÉN borra `auth.users` (gate §12, Bloque B2)](#g1201--deletepersonalaccount-tambin-borra-authusers-gate-12-bloque-b2)
- `—` [g12_02 — lockdown EXECUTE de `stamp_group_seq` (higiene advisor, molde i5_11) — APLICADA EN AMBOS EN](#g1202--lockdown-execute-de-stampgroupseq-higiene-advisor-molde-i511--aplicada-en-ambos-envs)
- `—` [G8-1 — APNs server-side: registro de tokens + fan-out de silent push](#g8-1--apns-server-side-registro-de-tokens--fan-out-de-silent-push)
- `—` [G8-3 — credencial de máquina `yala_push` (supersede el modelo de amenaza de G8-1)](#g8-3--credencial-de-mquina-yalapush-supersede-el-modelo-de-amenaza-de-g8-1)
- `—` [B1 (gate §12) — SIWA revoke 5.1.1(v): canje + revocación del refresh token de Apple](#b1-gate-12--siwa-revoke-511v-canje--revocacin-del-refresh-token-de-apple)
- `—` [Google revoke (sesión 3 Google Sign-In) — `disconnect()` del grant OAuth al borrar la cuenta](#google-revoke-sesin-3-google-sign-in--disconnect-del-grant-oauth-al-borrar-la-cuenta)
- `—` [Related repo artifacts](#related-repo-artifacts)
- `—` [Remote-config `GET /config` (DIFERIDOS #34 — kill-switch sin release, §j.1/§j.2)](#remote-config-get-config-diferidos-34--kill-switch-sin-release-j1j2)
- `—` [Vaciar (wipe masivo por filas) — caracterización del drain en `.cloud`](#vaciar-wipe-masivo-por-filas--caracterizacin-del-drain-en-cloud)
- `—` [Goldens de I6 (Worker `/sync/*` contra staging)](#goldens-de-i6-worker-sync-contra-staging)
- `—` [migrate_group (G6-1) — migración de grupos VIVOS de CloudKit al backend (§9 D7)](#migrategroup-g6-1--migracin-de-grupos-vivos-de-cloudkit-al-backend-9-d7)
- `—` [Sender e2e de I8e (`SyncPushClient` `/sync/push` contra staging)](#sender-e2e-de-i8e-syncpushclient-syncpush-contra-staging)
- `—` [I14 — UI real de migración + consent + claimAction + relaunch asistido + encendido de flags](#i14--ui-real-de-migracin--consent--claimaction--relaunch-asistido--encendido-de-flags)
- `—` [transfer_group_ownership (G10 / D10) — batch "salir de todos mis grupos" — APLICADA EN AMBOS ENVS ✅](#transfergroupownership-g10--d10--batch-salir-de-todos-mis-grupos--aplicada-en-ambos-envs)
- `—` [G7 — cifrado pgcrypto de columnas † de grupos (data-at-rest)](#g7--cifrado-pgcrypto-de-columnas--de-grupos-data-at-rest)
- `2026-11-26` [g37_01 — `split_groups.is_person`: una persona es un grupo de dos (2026-11-26)](#g3701--splitgroupsisperson-una-persona-es-un-grupo-de-dos-2026-11-26)
- `2026-11-21` [g33_01 — las cuatro columnas de los límites del flujo de caja con pagos y en otra moneda (2026-11-21](#g3301--las-cuatro-columnas-de-los-lmites-del-flujo-de-caja-con-pagos-y-en-otra-moneda-2026-11-21)
- `2026-11-20` [g32_01 — `scheduled_payments.custom_logo_ref` y el bucket de logos propios (2026-11-20)](#g3201--scheduledpaymentscustomlogoref-y-el-bucket-de-logos-propios-2026-11-20)
- `2026-11-16` [g31_01 — volver a pasar a la nube con la cuenta que volvió a iCloud (2026-11-16)](#g3101--volver-a-pasar-a-la-nube-con-la-cuenta-que-volvi-a-icloud-2026-11-16)
- `2026-11-03` [g30_01 — el autor de un gasto editado desde un teléfono que no lo conoce (2026-11-03)](#g3001--el-autor-de-un-gasto-editado-desde-un-telfono-que-no-lo-conoce-2026-11-03)
- `2026-11-02` [g29_01 — quién creó o editó un gasto y quién registró una liquidación viajan por el canal (2026-11-0](#g2901--quin-cre-o-edit-un-gasto-y-quin-registr-una-liquidacin-viajan-por-el-canal-2026-11-02)
- `2026-11-01` [g28_01 — `tx_items.split_lines_raw`: las líneas de tu parte de un gasto de grupo (2026-11-01)](#g2801--txitemssplitlinesraw-las-lneas-de-tu-parte-de-un-gasto-de-grupo-2026-11-01)
- `2026-10-27` [g26_01 — `accounts.credit_card_statement_day` y `credit_card_reminder_days_before`: el corte de la t](#g2601--accountscreditcardstatementday-y-creditcardreminderdaysbefore-el-corte-de-la-tarjeta-2026-10-27)
- `2026-10-25` [g24_01 — `favorite_payments.destination_account_ref`: el destino de un favorito de transferencia (20](#g2401--favoritepaymentsdestinationaccountref-el-destino-de-un-favorito-de-transferencia-2026-10-25)
- `2026-10-21` [g21_01 — `cashflow_lines.amount_changes_raw`: los cambios «desde este mes» del flujo de caja (2026-1](#g2101--cashflowlinesamountchangesraw-los-cambios-desde-este-mes-del-flujo-de-caja-2026-10-21)
- `2026-10-21` [g22_01 — `set_member_role`: hacer o quitar administrador en un grupo de la nube (2026-10-21)](#g2201--setmemberrole-hacer-o-quitar-administrador-en-un-grupo-de-la-nube-2026-10-21)
- `2026-10-18` [g18_01 — `accounts.parent_account_id`: la tarjeta con varias divisas (2026-10-18)](#g1801--accountsparentaccountid-la-tarjeta-con-varias-divisas-2026-10-18)
- `2026-10-12` [Corpus de Grupos de staging: relevo al custodio (2026-10-12)](#corpus-de-grupos-de-staging-relevo-al-custodio-2026-10-12)
- `2026-10-09` [g17_01 — el claim de la vuelta conserva `reverted_at` en una cuenta que ya volvió (2026-10-09)](#g1701--el-claim-de-la-vuelta-conserva-revertedat-en-una-cuenta-que-ya-volvi-2026-10-09)
- `2026-10-07` [hlc01 — tope a un HLC del futuro, canal personal + Grupos (2026-10-07)](#hlc01--tope-a-un-hlc-del-futuro-canal-personal--grupos-2026-10-07)
- `2026-09-24` [g16_04 — después del cutover no hay relevo: quien llega entra en la cuenta (2026-09-24)](#g1604--despus-del-cutover-no-hay-relevo-quien-llega-entra-en-la-cuenta-2026-09-24)
- `2026-09-24` [g16_03 — el claim que da el turno dice si la cuenta ya tiene datos personales (2026-09-24)](#g1603--el-claim-que-da-el-turno-dice-si-la-cuenta-ya-tiene-datos-personales-2026-09-24)
- `2026-09-24` [g16_02 — el reintento de un alta ya no siembra al lado de un teléfono que entró (2026-09-24)](#g1602--el-reintento-de-un-alta-ya-no-siembra-al-lado-de-un-telfono-que-entr-2026-09-24)
- `2026-09-24` [g16_01 — el reintento del mismo teléfono termina el alta si se perdió la respuesta (2026-09-24)](#g1601--el-reintento-del-mismo-telfono-termina-el-alta-si-se-perdi-la-respuesta-2026-09-24)
- `2026-09-10` [g15_01 — el tipo de cuenta: `complete` o `groups_only` (2026-09-10)](#g1501--el-tipo-de-cuenta-complete-o-groupsonly-2026-09-10)
- `2026-09-07` [g14_01 — presupuesto de grupo: UN límite por grupo (2026-09-07)](#g1401--presupuesto-de-grupo-un-lmite-por-grupo-2026-09-07)
- `2026-07-28` [Addendum 2026-07-28 — `migrate_group` queda INERTE (Fase 1 de simplificación de Grupos)](#addendum-2026-07-28--migrategroup-queda-inerte-fase-1-de-simplificacin-de-grupos)
- `2026-07-17` [Telemetría propia `POST /metrics` (2026-07-17 — sustituye TelemetryDeck)](#telemetra-propia-post-metrics-2026-07-17--sustituye-telemetrydeck)
- `2026-07-16` [Google Sign-In (sesión 1 — brief `BRIEF-GOOGLE-SIGNIN-V1`, 2026-07-16)](#google-sign-in-sesin-1--brief-brief-google-signin-v1-2026-07-16)
- `2026-07-11` [Entidades de SISTEMA — política v1 de merge determinista (residual NOTA-2 de I12-B, 2026-07-11)](#entidades-de-sistema--poltica-v1-de-merge-determinista-residual-nota-2-de-i12-b-2026-07-11)
- `2026-07-11` [Huérfano cross-device del cutover (DIFERIDOS #30) — adopt-reconcile v1 (DARK, 2026-07-11)](#hurfano-cross-device-del-cutover-diferidos-30--adopt-reconcile-v1-dark-2026-07-11)
- `2026-07-11` [Hallazgos de la corrida device de la reversa (2026-07-11): cierres pre-flags](#hallazgos-de-la-corrida-device-de-la-reversa-2026-07-11-cierres-pre-flags)
- `2026-07-11` [Proyecto Supabase de PRODUCCIÓN (DIFERIDOS #23 — creado 2026-07-11)](#proyecto-supabase-de-produccin-diferidos-23--creado-2026-07-11)

<!-- INDICE:fin -->

Scripts that validate the Supabase **staging** schema (`fostjbbwstyuunmmefuk`). They need network +
the two seeded test users, so they do **NOT** run in CI — run them by hand after any `i5_*` migration.

| File | What it does |
|------|--------------|
| `cross-user-rls-test.sh` | The cross-user RLS gate (§2.3). For each of the **18** tenant tables (16 domain + `user_preferences` + `attest_keys`; the `spike_*` tables are excluded — documented references without RLS), verifies with two user JWTs (never `service_role`): A can insert its own row; B cannot SELECT/UPDATE it; B cannot INSERT with `user_id = A` (WITH CHECK); DELETE is rejected even for A (REVOKE — tombstone = `UPDATE deleted=true`). Prints per-table PASS/FAIL and an overall `N/18`. |
| `dump-schema.sh` | Documents how to regenerate/verify `supabase-staging.ddl` (repo root) from the live schema (needs `SUPABASE_DB_URL` + `pg_dump`/psql). The committed `.ddl` is the offline mold. |

## Running the RLS gate

```bash
bash qa/cloud/cross-user-rls-test.sh      # expects 18/18
```

### Credenciales (obligatorio antes de correr nada)

**Las contraseñas de los usuarios de test NO están en el repo** y no tienen valor por defecto:
este repo es público y estuvieron en claro hasta el 2026-09-01 (ticket
`staging-test-credentials-in-public-repo`). Hay que exportarlas antes de correr la batería, los
goldens del gateway o los E2E de Swift:

```bash
export USER_A_PASS='…'      # i5-user-a@test.yala
export USER_B_PASS='…'      # i5-user-b@test.yala
export USER_C_PASS='…'      # opcional; solo cross-member-rls-test.sh (sin ella, ese sub-caso cae a B)
export USER_CUSTODIO_PASS='…'   # i5-goldens-custodio@test.yala — groups.goldens y push.fanout la EXIGEN
```

**El custodio** (2026-10-12) recibe al terminar cada corrida los grupos que crearon `groups.goldens` y
`push.fanout`, para que el pull de A y B no crezca. Sin su contraseña, esos dos ficheros fallan en su
`beforeAll` antes de crear nada. Ver [Corpus de Grupos de staging](#corpus-de-grupos-de-staging-relevo-al-custodio-2026-10-12).

Sin ellas, cada frente falla de forma explícita en vez de dar `invalid_credentials`: los `.sh`
mueren nombrando la variable que falta, los goldens del gateway lanzan en su `beforeAll`, y los
E2E de Swift aparecen **skipped** (su gate exige la contraseña además de `YALA_CLOUD_E2E=1`).

Para los tests de Swift, `xcodebuild` entrega las variables al runner con el prefijo
`TEST_RUNNER_`, que el runner retira:

```bash
TEST_RUNNER_YALA_CLOUD_E2E=1 TEST_RUNNER_USER_A_PASS="$USER_A_PASS" \
TEST_RUNNER_USER_B_PASS="$USER_B_PASS" bash qa/scripts/sim-lock.sh -- xcodebuild test -scheme Yala …
```

El `sim-lock.sh` de delante es la cola del simulador compartido: sin él, esta corrida y la de otra
sesión se derriban y las dos salen en rojo. Las variables pasan intactas al `xcodebuild`.

Las contraseñas vivas no están en el árbol ni en este documento — viven en
`~/Secrets/yala-supabase-test/test-users.env` (permisos 600), que se carga con
`set -a; source ~/Secrets/yala-supabase-test/test-users.env; set +a`.

**Y con ellas NO basta: la batería del gateway necesita dos secretos más**, y sin ellos tres
ficheros mueren en su `beforeAll` nombrando la variable que falta (que es el diseño correcto, pero
cuesta tres corridas descubrir que son tres cosas distintas y no una):

```bash
export PUSH_ROLE_JWT="$(cat ~/Secrets/yala-groups-enc/staging-push-role.jwt)"   # test/push.fanout
export GROUPS_ENC_KEY="$(cat ~/Secrets/yala-groups-enc/staging.key)"            # test/groups.goldens
```

Con las tres cosas cargadas, `npm test` en `gateway/` pasa de 242 a 286+ tests ejecutados. Medido el
2026-09-03.

**El usuario C existe en `auth.users` de staging** desde que lo creó g15_01 por SQL (el 2026-09-03 aún no
existía). Su contraseña va en el mismo `test-users.env`, y el golden 28 lo necesita. Medido el 2026-09-24. Los
**emails** sí conservan valor por defecto (cuentas sintéticas de staging, no son secreto) y se
pueden sobrescribir con `USER_A_EMAIL` / `USER_B_EMAIL` / `USER_C_EMAIL`.

El resto de valores por defecto apuntan a staging con la anon key (pública por diseño; nunca
`service_role`) y se pueden sobrescribir con `SUPABASE_URL` y `SUPABASE_ANON_KEY`.

The test leaves A's inserted rows behind (authenticated cannot DELETE by design). To clean them,
delete rows for the two test `user_id`s via the Supabase SQL editor / MCP (service context) — the
script itself never uses `service_role`.

## Goldens de I6 (Worker `/sync/*` contra staging)

`gateway/test/sync.goldens.test.ts` (vitest) ejerce el Worker end-to-end contra ESTE staging con los 2
JWTs de usuario (password grant, mismos `i5-user-a/b@test.yala`). Cubren: `user_id` siempre del JWT,
PATCH FATAL-2, gate `schema_version` por-columna, invariante de emisión (grupo parcial → 422),
delete-vs-upsert (ambos sentidos), convergencia orden-independiente (re-golden S-B6 G3), idempotencia de
batch, y prefs push/pull. Corren con `cd gateway && npm test` (network ON; NO en CI).

**Sin cleanup:** cada run usa `sync_id`s FRESCOS (UUID) — como `DELETE` está revocado (`REVOKE DELETE`),
las filas de prueba se ACUMULAN bajo los `user_id` de test. Para limpiarlas, borrar por `user_id` de los
2 usuarios de test vía el SQL editor / MCP (contexto service) — igual que con el RLS gate. Los goldens
nunca usan `service_role`.

## Goldens de I7a (Worker `/account/*` contra staging)

`gateway/test/account.goldens.test.ts` (vitest) ejerce `POST /account/claim` + `GET /account/exists`
end-to-end contra ESTE staging con los 2 JWTs de usuario (password grant). Cubren: dos claims
concurrentes del mismo sub → exactamente uno `created` y el otro `existing_stable` (serialización del
`ON CONFLICT`), `claiming_in_progress` con líder distinto, reclaim idempotente del mismo líder →
`created`, `exists` false→true, y el `sub` SIEMPRE del JWT (un `id`/`sub`/`user_id` ajeno en el body se
ignora). Corren con `cd gateway && npm test` (network ON; NO en CI).

**Estado previo REQUERIDO:** el test 1 exige que `profiles[subA]` NO preexista (para ver `created`);
`profiles` tiene 1 fila por sub (PK = `id`) y `DELETE` está revocado, así que la fila se ACUMULA entre
runs. Antes de correr, limpia los `profiles` de los 2 usuarios de test en contexto **service** (SQL
editor / MCP — el test nunca usa `service_role`):

```sql
DELETE FROM public.profiles WHERE id IN (
  SELECT id FROM auth.users WHERE email IN ('i5-user-a@test.yala','i5-user-b@test.yala')
);
```

Los tests que necesitan estado `migration_in_progress` lo fijan por un PATCH directo a PostgREST con el
JWT del propio dueño (RLS UPDATE lo permite) y lo revierten al terminar.

## Corpus de Grupos de staging: relevo al custodio (2026-10-12)

**El problema.** Un pull de Grupos cuesta 5 peticiones por grupo del usuario, y el DELETE está revocado: hasta el
2026-10-12 cada corrida completa de `groups.goldens` dejaba 19 grupos más en el pull de A y 14 en el de B (y
`push.fanout`, 3 en los dos), para siempre. Con A en 736 y B en 838 los goldens que hacen pull caían por timeout sin
línea de aserción, que no distingue «el código está roto» de «el corpus creció».

**El relevo.** El dueño de un grupo no puede salir por ninguna vía pública y `groups_forget_user` está prohibido en los
tests, así que una membresía se queda siempre. Se queda la del **custodio** (`i5-goldens-custodio@test.yala`), con quien
ningún golden hace pull. Al terminar, `groups.goldens` y `push.fanout` le traspasan los grupos de la corrida y A y B salen
(`gateway/test/corpusRelevo.ts`, con su test offline `corpusRelevo.unit.test.ts`). **El `afterAll` falla si algún grupo de
la corrida sigue en el pull de A o B**, nombrando el `gid` y el motivo. Un grupo borrado no admite traspaso: por eso
`3-quater` lo crea y lo borra el custodio, no A.

**Cuánto tiene cada uno**, con el predicado del pull (por SQL en staging o por el dry-run de abajo):

```sql
select u.email, count(*) from auth.users u join group_members gm on gm.user_id = u.id
where u.email in ('i5-user-a@test.yala','i5-user-b@test.yala') and not gm.deleted
  and gm.status in ('active','pendingApproval','rejected') group by 1;
```

| | A | B |
|---|---|---|
| 2026-10-12, antes | 736 | 838 |
| tras la purga | 49 | 39 |
| tras una corrida completa (22 grupos creados) | **49** | **39** |

Los 49 de A son 31 `g6-migrate-*`, 18 grupos de goldens ya BORRADOS (no admiten relevo) y nada más; los 39 de B, 26
`g6-migrate-*` y 13 `rls-*`. Ninguno lo crea hoy una corrida de goldens.

**Purgar lo acumulado** si vuelve a pasar (otra suite, un golden nuevo que cree grupos por fuera de los helpers), con las
credenciales cargadas, desde `gateway/`:

```bash
npx vite-node scripts/relevo-corpus-staging.ts                        # dry-run: cuenta y clasifica
npx vite-node scripts/relevo-corpus-staging.ts -- --aplicar --solo=<gid>,<gid>   # piloto
npx vite-node scripts/relevo-corpus-staging.ts -- --aplicar           # todo
```

Solo toca membresías de A y B en grupos `g2-goldens-*` y `g8-fanout-*`, solo con RPCs públicos y aborta si la URL no es
staging. El 2026-10-12 relevó 935 grupos en 20 min.

**El margen, medido el 2026-10-12 con A en 49 y B en 39** (34/34 en verde): `G2 · 7` 294 s de 360 (82 %), `3-ter` 85 s de
120, `g7-roundtrip` 58 s de 90, `3-bis` 43 s de 120, `G2 · 2` 36 s de 60. **Ya no lo marca el corpus sino el cliente**: el
`fetch` nativo de Node 26 (undici 8.5) serializa los POST al mismo origen —medido: 20 POST en paralelo tardan lo mismo que
en serie, ~180 ms cada uno— y un pull son 5 POST por grupo. Card aparte.

## IdentityRemap (§b.4, DIFERIDOS #29) — traducción client-side, op first-class diferido a v2

El remap de un UUID de identidad cableado como sync_id se traduce CLIENT-SIDE a `tombstone(old, reason
.remap)` + `upsert FULL(new)` + upserts FULL de las filas referenciantes (commit `54ccf391`) — CERO
cambios de wire/gateway/RPC: la PK `(user_id, sync_id)` hace las dos filas disjuntas, el batch es
conmutativo y HLC-idempotente. **Un op `remap` first-class server-side queda como candidato v2
multi-device** (compraría atomicidad cross-device del par y auditoría explícita; en v1 single-device no
aporta). Si se implementa: el RPC tendría que re-keyear la fila preservando server_seq/HLC y el applier
cliente ganar el case — revisar entonces la interacción con el sweep de la reversa (el tombstone(old)
de la traducción actual NO resuelve testigo en la reversa → skip correcto, §b.5).

## Reversa server-side (I11-3, §h) — columnas `reverse_*` + acciones del RPC

Migración `i11_reverse_progress_actions` (staging). `profiles` ganó 3 columnas ADITIVAS
(`reverse_in_progress boolean not null default false` — ya existía desde i10 —, `reverse_frozen_at
timestamptz`, `reverted_at timestamptz`) y el RPC `migration_progress(p_device_id, p_action)` se
EXTENDIÓ (los branches `cutover`/`complete` de la ida quedaron intactos) con 4 acciones, expuestas por
`POST /account/migration` (passthrough — toda la lógica vive en el RPC). El lease REUSA
`leader_device_id` + `migration_updated_at` (migración y reversa son mutuamente excluyentes; expiry
>60min, heartbeat NULL jamás expira — mismo idiom que `claim_account`):

- **`reverse_claim`** — guards: **`kind = 'complete'` O `reverted_at` no nulo** (si ninguna, `not_complete`); `mip=true` con lease
  VIGENTE → `migration_in_progress`, con lease EXPIRADO → **takeover de la migración ABANDONADA**
  (mip=false, rip=true, líder=caller — el modo de fallo real del device run 2026-07-10); re-claim del
  MISMO líder → ok idempotente SIN edad de lease; reversa ajena con lease expirado → takeover. El claim
  FRESCO (y todo takeover) resetea `reverse_frozen_at`/`reverted_at` del run anterior.

  **⚠️ El guard cambió el 2026-09-10 (`g15_02`): era `migrated_at` set, con born-cloud excluido.** Jürgen
  abrió la reversa a quien nació en la nube, y `migrated_at` dejó de servir de puerta: tras el fresh start
  de ese día **toda** cuenta nueva es born-cloud, así que el guard cerraba la fila E de la matriz de
  escenarios para la población entera. Manda `kind`, la columna que el ADR 2026-09-09 §11 puso para
  contestar «¿esta cuenta lleva finanzas personales?».

  **La disyunción con `reverted_at` no es cosmética, y casi se quedó fuera.** `reverse_complete` degrada a
  `groups_only`, así que un guard por `kind` a secas rechaza al **SEGUNDO dispositivo** de una cuenta que ya
  volvió a iCloud — un device que sigue en modo nube, con el backend congelado y `/sync/push` en 409, y que
  necesita recorrer su propia vuelta. Y el cliente **no tiene desatascador para un rechazo**: la fase se
  queda en `reverseClaimLeader` con la barra al 15 % y «Retomar» sin efecto, para siempre (`MigrationRunner`
  solo tiene salida para `other_leader`). Con el guard viejo ese device convergía. Lo cazó una review
  adversarial y está medido contra la función viva. ⇒ `reverted_at` no nulo dice «esta cuenta YA volvió», y
  quien llega detrás tiene derecho a seguirla. Lo que queda cerrado es la cuenta de solo grupos que **nunca**
  revirtió: antes recibía `not_migrated`, o sea acertaba por el motivo equivocado.

  Consecuencia de orden que hay que saber al escribir goldens: **`reverse_complete` degrada a
  `groups_only` y con eso CIERRA la reversa**, y `kind` no se puede PATCHear (lo veta el trigger
  `profiles_kind_guard`). La única vía de vuelta a `complete` es la **promoción** de `claim_account`, que
  exige `personal_claimed_at is null` — la ruta real de la fila F, «solo-grupos activa Yala completo».
- **`reverse_freeze`** — guard reverse-líder SIN edad de lease (el lease existe SOLO para que
  competidores usurpen) → `reverse_frozen_at=coalesce(...,now())` idempotente + heartbeat.
- **`reverse_complete`** — guard reverse-líder → `rip=false` + `reverted_at=now()`. **`migrated_at` NO
  se toca** (§h.4: el backend queda congelado como red; `reverted_at` es la señal para el diseño futuro
  de re-cutover — `claim_account` NO cambia hoy, diferido documentado). Idempotente tras el flip.
- **`reverse_abort`** — DES-congela (`rip=false`, `reverse_frozen_at=null`; `reverted_at` queda null).
  Acepta líder **o lease expirado** (abort de emergencia post-crash largo). Idempotente con rip ya false.

Cada acción del líder refresca `migration_updated_at` (heartbeat). Goldens 11-18 de
`account.goldens.test.ts` cubren las 4 acciones (incl. el takeover 1-bis y la acción inválida → 400).
El **11** pinnea que una cuenta born-cloud SÍ entra, y el **16-bis** las dos mitades del guard nuevo: el
2.º device de una cuenta ya revertida SÍ, la de solo grupos que nunca revirtió NO (`g15_02`).

**Camino nuevo SIN golden, anotado el 2026-09-10:** el takeover de una migración abandonada **antes** del
cutover (`mip=true`, lease vencido, `migrated_at` NULO y `kind='complete'` — una promoción de solo-grupos
que arrancó y no llegó a estampar). Con el guard viejo se rechazaba (`not_migrated`); ahora se acepta. El
resultado es sano —lo local está completo y es lo que sube a iCloud, y el backend queda con un corpus
parcial congelado— pero deja el estado `reverted_at IS NOT NULL AND migrated_at IS NULL`, que no existía
en el esquema. El golden 12 fija el caso POST-cutover, no éste.

**ASIMETRÍA CERRADA (2026-07-11, migración `i11_reverse_claim_cas`) — `reverse_claim` ya es CAS:**
el review adversarial de I11-3 documentó que `reverse_claim` era read-then-UPDATE (TOCTOU): dos
devices del MISMO usuario reclamando a la vez podían recibir ambos `ok:true` (dual-líder transitorio
que convergía por los guards de freeze/complete). Fix desplegado en staging: los 4 UPDATE de la rama
`reverse_claim` son CONDICIONALES sobre el estado leído (claim fresco: `AND reverse_in_progress=false
AND migration_in_progress=false`; takeovers de ida/reversa abandonada: `AND migration_updated_at =
<leído>`; re-claim mismo líder: `AND leader_device_id = p_device_id AND reverse_in_progress=true`) +
re-check de `FOUND` → `other_leader` si perdió la carrera (bajo READ COMMITTED el UPDATE perdedor
re-evalúa su WHERE sobre la fila comiteada por el ganador — EvalPlanQual — y no matchea). Los demás
branches del RPC quedaron VERBATIM (goldens 6-18 verdes lo prueban). **Golden 19 (test `22.` del
archivo): la carrera REAL** — dos `reverse_claim` concurrentes vía `Promise.all` (patrón del golden 1
de `claim_account`) → exactamente uno `ok:true`, el perdedor `other_leader`; el assert es determinista
post-fix en ambos interleavings. Nota: un golden FOUND-false SECUENCIAL no es representable — el read
y el UPDATE condicional viven dentro de la MISMA llamada al RPC; `patchProfile` solo pre-setea ANTES.

**CERRADO (2026-07-11) — enforcement del freeze en `/sync/push`:** el gateway RECHAZA con **409
`yala_account_reverting`** (request-level) los pushes de una cuenta con `reverse_frozen_at` set (el
backend dejó de ser fuente de verdad §h.1, y SIGUE congelado tras `reverse_complete` — red §h.4).
Diseño (handler `handleSyncPush`, `gateway/src/sync/routes.ts`):

- **Request-level, NO per-delta:** un `rejected` por-delta dead-letterearía en el cliente filas
  legítimas que deben sobrevivir en el outbox para la reversa/adopción de ese device (y el guard en
  `apply_delta` sería inevitablemente per-delta + migración SQL).
- **Costo CERO de pared** (el motivo original del diferido era "una query extra por request"): el check
  (1 GET a la fila propia de `profiles`, RLS/PK, por request) corre **EN PARALELO con el primer
  `apply_delta`** y se gatea antes del 2º delta y antes de responder. Medido contra el Worker staging
  desplegado (12-20 pushes noop de 1 delta): baseline p50 0.51s → secuencial 0.67s (+160ms, descartado)
  → paralelo **p50 0.512s** (sin delta medible).
- **Leak ACOTADO documentado:** el delta[0] puede aterrizar en el backend congelado (y el batch entero
  en el caso 1-delta, donde el gate queda al final). Benigno por diseño: apply HLC-idempotente, el
  backend congelado jamás vuelve a ser fuente de verdad (la reversa deja de pullear ANTES del freeze), y
  el 409 hace stop en el cliente SIN purgar. El freeze tiene TOCTOU inherente de todos modos (un push en
  vuelo cuando cae el freeze también aterriza).
- **La reversa NO se auto-bloquea:** todos sus pushes (`reverseDrainOnce`, fase `reverseDrainAll`)
  ocurren ANTES de `reverse_freeze` (el freeze solo se estampa tras `reverseVerify` OK); `reverseUpload`
  es CloudKit. Pull y Merkle NO se gatean (el re-drain y el sweep de zombies DEPENDEN de ellos post-freeze).
- **Cliente:** `SyncPushClient` mapea el 409-reverting → `.accountUnavailable` (misma semántica de stop:
  `SyncCadencePolicy` → `stopUntilRelaunch`, sin loop de reintentos, nada se purga) con breadcrumb
  (`pushAccountReverting`) y telemetría (`cloudAccountReverting`) PROPIOS para distinguirlo del 403 en
  diagnóstico. Un 409 sin ese `type` conserva el trato previo (`transient`). Sin case nuevo en
  `PushOutcome`: la cadencia es idéntica y un case nuevo tocaría todos los switches exhaustivos sin
  cambiar comportamiento; I14 detectará la reversa por estado de cuenta, no por el push outcome.
- **Fail-closed:** check upstream caído → 502 (cliente → transient/backoff; el batch aplicado se
  re-pushea noop-idempotente).
- **Goldens 19-21 + 19-bis** (`account.goldens.test.ts`, sub B — VIVEN ahí y no en sync.goldens porque
  vitest corre los archivos en paralelo y congelar a sub A rompería los pushes concurrentes de
  sync.goldens): 409 + type + leak item[0]/bloqueo item[1] en AMBAS rutas; pull/merkle/prefs-pull 200
  congelada; des-congelada → noop/applied.
- **`/prefs/push` TAMBIÉN gateado (2026-07-11, mismo patrón — cierra el residual):** check compartido
  (`beginFreezeCheck`) en la sombra del primer `apply_pref`, gate antes de la 2ª key y antes de
  responder; 409 mismo type. Latencia medida: p50 0.525s post-gate vs 0.524s baseline (costo cero).
  Cliente: `PrefsSyncClient` mapea 409-reverting → `.accountUnavailable` vía
  `GatewayErrorEnvelope.isAccountReverting` (helper compartido con `SyncPushClient`); el runtime NO
  purga el outbox de prefs en ese outcome (solo purga en `completed`) → nada se pierde, y el stop del
  ciclo lo impone el push de dominio del mismo ciclo. La reversa no drena prefs post-freeze (el sync de
  prefs solo corre en el runtime `.cloud`, gateado durante migración/reversa) → no se auto-bloquea.

**Estado POSTERIOR que dejan los goldens de `/sync/*` (gotcha cazado 2026-07-10):** `sync.goldens.test.ts`
re-crea en cada corrida filas PARCIALES de `budgets` (hand-crafted, `name` NULL — el golden de uuid[] `'{}'`
de DIFERIDOS #25) para el user A. Esas filas divergen PERMANENTE en el Merkle del e2e Swift
(`snapshotUpload_backfillThenVerify_datasetTablesConverge` espera `diverged == ["tx_items"]` ESTRICTO —
el cliente materializa `name` con default ≠ NULL server-side). Tras correr `npm test`, RE-TOMBSTONEARLAS
(mismo remedio que I12-A aplicó a las legacy) antes de correr el e2e Swift:

```sql
UPDATE public.budgets SET deleted=true, deleted_hlc = hlc
WHERE user_id = (SELECT id FROM auth.users WHERE email = 'i5-user-a@test.yala')
  AND deleted=false AND name IS NULL;
```

Alternativa SIN contexto service (verificada 2026-07-11): con el JWT del propio user A, `GET
/rest/v1/budgets?deleted=eq.false&name=is.null&select=sync_id` y por cada fila un `POST
/rest/v1/rpc/apply_delta` con `p_op:"tombstone"` y un `p_row_hlc` fresco (> los HLC T0 de los goldens)
— `apply_delta` tiene GRANT a `authenticated` y el tombstone es el mismo efecto.

## Heartbeat del lease (I14-pre) — acción `heartbeat` del RPC `migration_progress`

Residual pendiente #3. Un PASO monolítico largo (upload del snapshot: minutos con 1.1k filas, más en
corpus 10k+; drain de la reversa sobre una época nube grande) sólo refrescaba `migration_updated_at` en
claim/cutover/complete y en las acciones `reverse_*` → dejaba al líder **usurpable a mitad de trabajo**
(converge seguro por los guards de freeze/complete, pero sucio). Fix: el runner llama
`sendLeaseHeartbeatIfDue()` por PROGRESO (por página del snapshot, al cerrar `reverseDrainAll`, y en cada
re-poll de `reverseUpload`); el executor lo capa a **1 request/60s** (throttle in-memory) y es
**BEST-EFFORT ABSOLUTO** (nunca lanza, nunca altera el outcome del paso — un `other_leader` aquí NO corta,
el guard real vive en cutover/freeze/complete).

**Desde el 2026-09-24 la IDA ya no usa ese latido a ciegas** (ticket
`displaced-migration-leader-keeps-uploading-after-a-takeover`): la subida del snapshot y la verificación preguntan con la
MISMA acción `heartbeat` antes de cada página (`confirmMigrationLease`), y ahí la respuesta SÍ manda: `other_leader` y
`not_in_progress` sacan al líder desplazado sin subir nada más. El servidor no cambió. `sendLeaseHeartbeatIfDue` sigue igual
para la vuelta a iCloud.

Semántica de la acción (sirve a la ida Y a la reversa con UNA sola acción; `migration_in_progress OR
reverse_in_progress`, guard líder SIN edad de lease): líder de un run activo → `UPDATE
migration_updated_at=now()` → `ok:true`; líder distinto → `ok:false, reason:'other_leader'`; sin run
activo → `ok:false, reason:'not_in_progress'` (la fila AUSENTE la corta el guard pre-dispatch del propio
RPC con `no_profile`, inalcanzable para este branch). NO toca `migrated_at`/`reverse_frozen_at`/`reverted_at`/
`claim_account`.

**ESTADO: ✅ DESPLEGADO (2026-07-11, MCP reconectado).** Migración `i14_heartbeat_action` aplicada en
staging (`fostjbbwstyuunmmefuk`) como injerto server-side sobre la functiondef VIVA (un `DO` lee
`pg_get_functiondef`, inserta el `elsif` ante el marcador del bloque FORWARD y ejecuta el
`create or replace` — extensión verbatim, cero retipeo; idempotente si se re-aplica). El UPDATE del
branch es CONDICIONAL + `FOUND` (idiom CAS de `i11_reverse_claim_cas`: un takeover que comitea entre el
read y el write NO recibe el refresco del líder viejo). Worker redesplegado desde HEAD limpio (versión
`55d27bb0`) y verificado por curl contra el DESPLEGADO (acción inválida → 400; `heartbeat` sin run →
`not_in_progress` e2e). Gates post-deploy: goldens **130/130** (los 23-26 verdes, previos intactos) ·
budgets parciales re-tombstoneados (gotcha aplicado) · e2e Swift staging **11/11** (4 suites, Merkle
estricto). El artefacto `pending-heartbeat-action.sql` se retiró al aplicarse — el branch vivo se
inspecciona con `pg_get_functiondef` y la migración queda en el historial de Supabase con su nombre.

## delete_personal_account (G5-D1) — borrado GDPR del corpus personal + verificación WIRE one-shot

Función NUEVA `qa/cloud/g5_01_delete_personal_account.sql` (`security definer`, `set search_path = public`,
guard `auth.uid()` NULL → `yala_not_authorized`, grants REVOKE public/anon + GRANT authenticated). **HARD
DELETE** de todas las filas `user_id = auth.uid()` en las 16 tablas de dominio + `user_preferences` +
`sync_seq_counters` + `attest_keys` + `report_claims` + la fila `profiles` (PK `id`); devuelve counts por
tabla en jsonb. NO toca grupos (`groups_forget_user` lo hace aparte). ~~Ni `auth.users` (residual owner)~~
**SUPERSEDED por g12_01 (2026-07-16, §g12_01 abajo): el RPC ahora TAMBIÉN borra `auth.users` del caller** —
HARD DELETE **RATIFICADO por el owner (2026-07-16)**. Ruta `POST /account/delete` (`requireUserAndAttest` —
asimetría deliberada con el resto de `/account/*`, que usa `requireUser` sin attest).

**Aplicación (loop principal, MCP, contexto service):** aplicar el `.sql` verbatim como migración
`g5_01_delete_personal_account`. Registrar el md5 real tras aplicar:

```sql
select md5(pg_get_functiondef('public.delete_personal_account()'::regprocedure));
-- md5 esperado: f1ab01670a85d3d72860b5aeae6cfe2b  (aplicada 2026-07-16, migración g5_01_delete_personal_account)
```

**Regla anti-drift:** re-aplicar a prod (`kefvaiymtgytemwbltlz`) en el mismo cambio o anotar drift pendiente.

### Verificación WIRE one-shot (por qué NO hay golden network-ON, ver account.goldens.test.ts)

Destructivo + irreversible → jamás sobre los users compartidos A/B de la suite (borrar `sync_seq_counters`
resetea seq→1 sin re-seed; `profiles[A]` lo exige el golden 11; `profiles[B]` lo mutan los goldens 6-26).
Verificación one-shot con el JWT de **sub B** (aislado del push paralelo de sync.goldens, que es solo-A),
CORRIDA MANUAL DESPUÉS de `npm test` (no antes — dejaría a B sin fila para los goldens de reversa):

1. **Sembrar filas frescas** de B vía PostgREST con su JWT (o vía RPCs). El JWT de B:
   `POST {SUPABASE_URL}/auth/v1/token?grant_type=password` con `i5-user-b@test.yala` y la
   contraseña de `USER_B_PASS` (ver «Credenciales» arriba; mismo helper `login()` del test). Con ese `access_token` como Bearer + `apikey: ANON`:

   ```
   POST /rest/v1/tx_items       body: {"sync_id":"<uuid1>","user_id":"<subB>","note":"g5-wire","hlc":"<hlc>", ...cols NOT NULL...}
   POST /rest/v1/accounts       body: {"sync_id":"<uuid2>","user_id":"<subB>", ...}
   POST /rest/v1/user_preferences body: {"user_id":"<subB>","key":"g5-wire","value":"x","hlc":"<hlc>"}
   -- Alternativa robusta: un push real vía POST /sync/push (arma sync_seq_counters por el trigger) —
   -- basta con que haya ≥1 fila en varias tablas para probar el borrado.
   ```
   Confirmar `GET /account/exists` (Bearer B) → `{"exists": true}` (B ya tiene fila profiles de los goldens).

2. **Ejecutar el borrado** con el JWT de B (attest opcional en staging, `ENFORCE=observe`):
   ```
   POST {WORKER}/account/delete   headers: { Authorization: Bearer <jwtB> }
   → 200 { accounts, budgets, ..., tx_items, user_preferences, sync_seq_counters, attest_keys,
           report_claims, profiles }  (counts > 0 en las tablas sembradas + profiles:1)
   ```
   (O directo al RPC en contexto service para aislar del edge: `POST /rest/v1/rpc/delete_personal_account`
   Bearer B, body `{}`.)

3. **Verificar vacío** (Bearer B, RLS filtra a las filas de B):
   ```
   GET /rest/v1/tx_items?user_id=eq.<subB>&select=sync_id        → []
   GET /rest/v1/accounts?user_id=eq.<subB>&select=sync_id        → []
   GET /rest/v1/user_preferences?user_id=eq.<subB>&select=key    → []
   GET /rest/v1/sync_seq_counters?user_id=eq.<subB>&select=seq   → []
   GET {WORKER}/account/exists   Bearer B                        → { "exists": false }   (profiles borrada)
   ```

4. **Re-claim a estado estable** (para no dejar a B sin fila — la suite lo re-crea igual en su próxima
   corrida, pero se restaura explícitamente):
   ```
   POST {WORKER}/account/claim   Bearer B   body: {"device_id":"device-B-01","provider":"google"}
   → { "state": "created" }        (la fila renace limpia)
   ```
   Nota: los counters de B renacen en seq=1 tras el re-claim — igual que un usuario nuevo; los goldens de B
   fijan su estado por PATCH y no dependen del valor de seq, así que es inocuo.

**CORRIDA 2026-07-16 (G5-D1, loop principal vía MCP+curl): VERDE** — seed 201 → delete 200 con counts
reales (`tx_items:53, user_preferences:41, sync_seq_counters:1, profiles:1`) → verificación post-delete
`[]` en prefs/counters (Bearer B) → re-claim `{"state":"created"}`. Suite gateway re-corrida tras el WIRE
para confirmar B estable.

⚠️ **El runbook WIRE de arriba (pasos 1-4) queda SUPERSEDED por g12_01** — con el borrado de `auth.users`,
el paso 4 (re-claim con el mismo JWT) VIOLARÍA `profiles_id_fkey` (409 → 502) y el password grant del user
borrado MUERE permanentemente. El método vigente está en §g12_01 (sub DESECHABLE + restore por signup).

## g12_01 — delete_personal_account TAMBIÉN borra `auth.users` (gate §12, Bloque B2)

Migración `qa/cloud/g12_01_delete_account_auth_users.sql` (2026-07-16; HARD DELETE + dirección RATIFICADOS
por el owner; review adversarial PRE-aplicación: APLICAR CON AJUSTES, todos aplicados). `create or replace`
VERBATIM sobre g5_01 + `delete from auth.users where id = v_uid` AL FINAL + key `auth_users` en el jsonb.
Por qué esta vía (y no Admin API [service_role todo-o-nada en el Worker: DESCARTADA] ni rol de máquina
[borraría cualquier uuid: DESCARTADO]): el borrado queda atado al `auth.uid()` del caller POR CONSTRUCCIÓN,
cero credencial nueva, invariante intacto. Detalle completo (PoC, cascadas, supuesto load-bearing) en el
header del `.sql`.

**Supuesto LOAD-BEARING (assert al promover a CUALQUIER entorno):** `auth.users` tiene RLS habilitado con
CERO policies → el DELETE funciona SOLO porque `postgres` (owner de la función) tiene `rolbypassrls=true`:

```sql
select rolbypassrls from pg_roles where rolname='postgres';  -- debe ser true (verificado staging 2026-07-16)
```

Efectos verificados en vivo: `profiles` cascadea desde auth.users (el delete explícito queda como belt);
GoTrue cascadea identities/sessions/refresh_tokens/mfa/oauth/webauthn; sesión NO refrescable post-RPC (el
access token en vuelo vale hasta exp — suficiente para el paso 4a SIWA revoke, stateless); un re-`claim`
del JWT en vuelo ya NO puede renacer la cuenta (violaría la FK — cierre de la resurrección que g5 permitía).
Residual-owner documentado: `auth.audit_log_entries`/`auth.flow_state` (sin FK) sobreviven — mismo residual
que el Admin API.

**Aplicación (loop principal, MCP, contexto service):** aplicar el `.sql` verbatim como migración
`g12_01_delete_account_auth_users`. Registrar el md5 real tras aplicar:

```sql
select md5(pg_get_functiondef('public.delete_personal_account()'::regprocedure));
-- md5 esperado: 6bafd85a2f9349e98af30ca48c53bdd9  (aplicada 2026-07-16, migración g12_01_delete_account_auth_users;
-- ACL verificado {postgres,authenticated,service_role}; rolbypassrls(postgres)=true verificado)
```

**Verificación WIRE one-shot (método VIGENTE — sub DESECHABLE, A/B intactos):**
1. Sembrar un tercer usuario efímero C. ⚠️ GoTrue RECHAZA el signup de dominios no-reales
   (`email_address_invalid` para `@test.yala` — así se descubrió que A/B fueron sembrados, no
   registrados): crear C vía MCP (contexto service) con INSERT a `auth.users` (molde: copiar
   instance_id/aud/role/raw_app_meta_data de la fila de A; `encrypted_password = crypt('<pass>',
   gen_salt('bf'))`; email_confirmed_at now(); tokens '' ) + su fila `auth.identities` (provider
   'email', provider_id = id, identity_data con sub/email/email_verified). Password grant → JWT C.
2. Sembrar 1-2 filas con el JWT de C (PostgREST directo o `POST /sync/push`) + `POST /account/claim`.
3. `POST /rest/v1/rpc/delete_personal_account` (Bearer C) → 200 con counts y **assert `auth_users: 1`**
   (el ÚNICO observable de que el delete matcheó — un 0 aquí = el gap sigue abierto).
4. Verificar: password grant de C → FALLA (usuario muerto); `GET /account/exists` con el JWT C en vuelo →
   `{"exists": false}`; las filas de C → `[]`.
5. Sin restore: C era desechable. A/B jamás se tocan con este método.

**CORRIDA 2026-07-16 (g12_01, loop principal vía MCP+curl): VERDE** — C sembrado por SQL → login OK →
seed pref 201 + claim `created` → delete 200 con `auth_users: 1, profiles: 1, user_preferences: 1,
sync_seq_counters: 1` → re-login 400 (usuario MUERTO) · prefs `[]` · `exists:false` con el JWT en vuelo
(la verificación stateless post-delete confirmada — el paso 4a de B1 [SIWA revoke] funciona tras el RPC).

**Regla anti-drift:** re-aplicar a prod (`kefvaiymtgytemwbltlz`) en el mismo cambio o anotar drift
pendiente — CON el assert de `rolbypassrls` contra prod ANTES de aplicar.

## g12_02 — lockdown EXECUTE de `stamp_group_seq` (higiene advisor, molde i5_11) — APLICADA EN AMBOS ENVS ✅

Migración `qa/cloud/g12_02_lock_down_stamp_group_seq.sql` (2026-07-16; cierra el WARN de higiene del
security advisor anotado en el cierre del gate §12 Bloque A). `stamp_group_seq()` (trigger function
SECURITY DEFINER de los seq de grupos, g1_01/g1_01b) conserva el EXECUTE default a PUBLIC/anon/
authenticated — a diferencia de `stamp_server_seq`, que i5_11_lock_down_function_execute dejó
solo-service_role. Inofensivo en la práctica (Postgres rechaza invocar trigger functions fuera de
contexto de trigger), se cierra por paridad. Grants-only: la functiondef NO cambia (el md5 de paridad
33/33 staging↔prod queda intacto). Los 5 triggers de grupos siguen disparando: EXECUTE se chequea al
CREATE TRIGGER, no al fire — precedente empírico: los 17 triggers de `stamp_server_seq` estampan desde
i5_11 en ambos envs con el ACL cerrado. Detalle completo en el header del `.sql`.

**Aplicación (loop principal, MCP — el conector autoriza UNA org a la vez, re-conmutar para cubrir
staging `fostjbbwstyuunmmefuk` Y prod `kefvaiymtgytemwbltlz`):**

1. Pre-flight en el entorno: `select proname, proacl from pg_proc p join pg_namespace n on
   n.oid = p.pronamespace where n.nspname='public' and proname in
   ('stamp_group_seq','stamp_server_seq');` — esperado: `stamp_group_seq` CON EXECUTE para
   PUBLIC/anon/authenticated (el WARN; en prod era el default MATERIALIZADO explícito
   `{=X/postgres,postgres=X,anon=X,authenticated=X,service_role=X}`, no `NULL` — ambas formas son el
   mismo caso y el revoke las cubre igual) y `stamp_server_seq` =
   `{postgres=X/postgres,service_role=X/postgres}` (el molde). Si el pre-flight NO cuadra con esto,
   PARAR y reconciliar contra esta sección antes de aplicar.
2. Aplicar como migración `g12_02_lock_down_stamp_group_seq` con EXACTAMENTE los 2 statements del
   `.sql` (sin el header de comentarios — así se aplicó en prod; el texto idéntico es lo que hace
   matchear `md5(statements[1])` entre envs).
3. Post-check (misma query): `stamp_group_seq` = `{postgres=X/postgres,service_role=X/postgres}`,
   idéntica a `stamp_server_seq`. Advisors: el WARN desaparece.
4. Smoke funcional: cualquier write de grupos (golden o push real) sigue estampando `server_seq`.

```text
md5 del archivo .sql completo (referencia del repo): 70c7baea436f89958766eebac4e7cd8a
md5(statements[1]) del texto aplicado (los 2 statements): 5a8797bc95a9fe7bf4370011e270466b

-- prod    (kefvaiymtgytemwbltlz): ✅ APLICADA 2026-07-16, versión 20260716223038;
--   post-check proacl {postgres=X/postgres,service_role=X/postgres} (== stamp_server_seq);
--   functiondef md5 de stamp_group_seq intacto (2039dd2982e31a02661c62cce28b1169, grants-only);
--   advisors: el WARN de stamp_group_seq DESAPARECIDO (quedan solo los by-design).
-- staging (fostjbbwstyuunmmefuk): ✅ APLICADA 2026-07-16, versión 20260716223824;
--   md5(statements[1]) = 5a8797bc95a9fe7bf4370011e270466b (== prod, paridad byte-exacta);
--   pre-flight idéntico al de prod (mismo default materializado explícito);
--   post-check proacl {postgres=X/postgres,service_role=X/postgres} (== stamp_server_seq);
--   functiondef md5 2039dd2982e31a02661c62cce28b1169 (== prod);
--   advisors: el WARN de stamp_group_seq DESAPARECIDO (quedan los by-design + el WARN
--   preexistente auth_leaked_password_protection, ajeno a grupos).
```

**Regla anti-drift:** SATISFECHA — aplicada en ambos envs el 2026-07-16 (misma sesión, conector
re-conmutado prod→staging; orden atípico prod-primero porque el conector arrancó autorizado en la
org de prod). El WARN de higiene anotado en el cierre del gate §12 Bloque A queda CERRADO.

## migrate_group (G6-1) — migración de grupos VIVOS de CloudKit al backend (§9 D7)

Función NUEVA `qa/cloud/g6_01_migrate_group.sql` (`security definer`, `set search_path = public`, guard
`auth.uid()` NULL → `yala_not_authorized`, grants REVOKE public/anon + GRANT authenticated). Crea EN UNA
TRANSACCIÓN ATÓMICA `split_groups` con META HISTÓRICA (`created_at` del payload, NO `now()`) + los N
`group_members` migrados TAL CUAL (member_key legacy, status/role/joined_at históricos): el owner
(`is_owner=true`) con `user_id = auth.uid()`, el resto placeholders `user_id NULL` reclamables por el rebind
legacy de `join_group`. NO extiende `create_group` (que forzaría owner `member_key=sub` → rompería las FKs
del historial del owner, y `created_at=now()`). IDEMPOTENTE-SUAVE (el uploader one-shot reintenta): mismo
owner → `{already:true, group_id, owner_user_id, server_seq}` sin tocar nada (ignora `p_members` del
reintento; sin reconciliación de drift); otro owner → `yala_group_exists`. member_key duplicado en el payload
→ `yala_bad_input` ANTES del PK (evita el `unique_violation` crudo → 502 → retry-loop eterno) + cinturón
`exception when unique_violation`. Riesgo ACEPTADO documentado en el `.sql`: squat de group_id (DoS
insider-only). Los RPCs existentes (`create_group`/`join_group`) quedan INTACTOS (el rebind ya vive en
`join_group`, DDL L442-461).

**Aplicación (loop principal, MCP, contexto service):** aplicar el `.sql` verbatim como migración
`g6_01_migrate_group`. Registrar el md5 real tras aplicar:

```sql
select md5(pg_get_functiondef('public.migrate_group(text, jsonb, jsonb)'::regprocedure));
-- md5 esperado: e7863927e5cb58398ae1e36b84f268f9  (aplicada 2026-07-16: g6_01_migrate_group + g6_01b verbatim-comments; fix P2 de casts incluido)  (aplicada 2026-07-16, migración g6_01_migrate_group)
```

**Regla anti-drift:** re-aplicar a prod (`kefvaiymtgytemwbltlz`) en el mismo cambio o anotar drift pendiente.

**Goldens (`gateway/test/groups.goldens.test.ts`, describe G6):** 3 goldens (prefijo `g6-migrate-`) — (1)
migrate atómico + filas exactas + re-intento `already:true` + otro caller `yala_group_exists`; (2) E2E R10
server-side (push del historial con FKs legacy `*_member_key` = uuidStrings CloudKit-era → pull de B tras
join+approve las ve byte-idénticas); (3) rebind vía gateway (`join_group(legacy_member_key)` → `rebound:true`;
re-join de la fila ya reclamada → `rebound:false`, no re-bindea). **Marcados `describe.skip` hasta la
aplicación** (dejan la suite VERDE hoy). TRAS aplicar la migración: cambiar `describe.skip(` → `describe(` en
ese bloque y re-correr `npm test` (3/3 verdes). Usan solo los users A/B compartidos; sin cleanup (gid único
por corrida, DELETE revocado — las filas se acumulan, se limpian por `group_id` en contexto service si hace falta).

## transfer_group_ownership (G10 / D10) — batch "salir de todos mis grupos" — APLICADA EN AMBOS ENVS ✅

Función NUEVA `qa/cloud/g10_01_transfer_group_ownership.sql` (`security definer`, `set search_path = public`
— NO toca pgcrypto → NO va a `RPC_NEEDS_ENC_KEY`; guard `auth.uid()` NULL → `yala_not_authorized`; grants
REVOKE public/anon + GRANT authenticated). Transfiere el ownership de UN grupo backend al co-member elegible
más antiguo — **heredero VERBATIM de `groups_forget_user` loop1** (`(role='admin') desc, joined_at asc,
member_key asc`, `user_id not null`, `status='active'`, `<> caller`) — y NADA MÁS. Diferencias vs
`groups_forget_user`: opera sobre UN grupo (sin loop), NO anonimiza al caller (sin loop2), NO borra
push_tokens, y **JAMÁS tombstonea** cuando no hay heredero (invariante D10: nunca destruir datos de terceros)
→ `{transferred:false, reason:'no_eligible_owner'}`, el cliente lo manda a "necesitan tu decisión". El
caller (orquestador batch) llama `leave_group` justo después (ya pasa el guard `yala_owner_cannot_leave`
porque `owner_user_id` ya no es él). IDEMPOTENTE-SUAVE: grupo inexistente/deleted/owner distinto (ya
transferido o nunca fui owner o huérfano NULL) → `{already:true}` sin tocar nada → **retry-transient SEGURO**
(2º call tras 502 → ya no soy owner → already:true; NO está en `neverRetryTransient` del cliente).

**Aplicación (loop principal, MCP, contexto service):** aplicada en AMBOS envs. md5 real:

```sql
select md5(pg_get_functiondef('public.transfer_group_ownership(text)'::regprocedure));
-- md5 esperado: dd3a049c793f6fe2479552ac0c7fba3f
-- staging (fostjbbwstyuunmmefuk): ✅ APLICADA 2026-07-20, versión 20260720193200;
--   md5 dd3a049c793f6fe2479552ac0c7fba3f.
-- prod    (kefvaiymtgytemwbltlz): ✅ APLICADA 2026-07-21, versión 20260721212213;
--   md5 dd3a049c793f6fe2479552ac0c7fba3f (== staging, paridad byte-exacta).
```

**OJO — el `.sql` del repo NO es byte-idéntico a lo aplicado (y por diseño):** staging recibió el 2026-07-20
una variante con los COMENTARIOS CONDENSADOS (2741 car. vs 5616 B del archivo), y a prod se promovió ese
mismo texto byte-exacto extraído del historial de staging (método del gate §12: «SQL extraído BYTE-EXACTO
del historial»), justo para que el md5 de `pg_get_functiondef` — que SÍ incluye los comentarios del cuerpo —
cuadre en los dos envs. El CÓDIGO es idéntico al del archivo: normalizando ambos (quitar `--`, colapsar
whitespace) dan `5ac870418e96cfdd80ba024ad35c8c18`. Si algún día se quiere que archivo == DB, el molde es
`g6_01b_migrate_group_verbatim_comments` (re-crear con los comentarios del archivo en AMBOS envs a la vez),
y entonces el md5 contractual de arriba cambia y hay que actualizarlo en sus 4 registros (este README,
CLAUDE.md, `qa/coverage/` areas `groups-backend-g2-sync-channel`, y el doc del vault).

**Post-check de la promoción (endurecido — `md5(pg_get_functiondef)` NO basta):** la functiondef NO emite
`proowner` ni `proacl`. Como la función es SECURITY DEFINER y las policies de `split_groups`/`group_members`
están declaradas SOLO para el rol `authenticated`, un definer que no sea dueño de las tablas (ni
`rolbypassrls`) NO encajaría en ninguna policy → default deny → el `select owner_user_id into v_owner` no
devuelve fila → la RPC respondería **`{already:true}` EN SILENCIO**, con el md5 cuadrando perfectamente.
Verificado en prod el 2026-07-21, las 6 en OK: md5 == staging · `proowner=postgres` · `prosecdef=true` +
`proconfig={search_path=public}` · EXECUTE `anon`=false · EXECUTE `authenticated`=true · `proacl` =
`{postgres,authenticated,service_role}` sin PUBLIC (== staging). Precheck previo (39/39 OK): las 18 columnas
con tipo Y nullability, `server_hlc()`/`auth.uid()`/`stamp_group_seq()`, las 3 tablas, los 2 triggers stamp,
los 2 FKs a `auth.users`, `leave_group`+`groups_forget_user`, los 3 roles, **`owner=postgres` y FORCE RLS
apagado** en las 3 tablas, `rolbypassrls(postgres)=true`, event trigger `pgrst_ddl_watch` activo, y
`transfer_group_ownership` AUSENTE (aplicación puramente aditiva). Advisors post-aplicación: sin hallazgos
de clase nueva (el WARN `authenticated_security_definer_function_executable` es el by-design que comparte
con sus 15 hermanas). Funciones en `public`: 33 → **34**.

**Regla anti-drift (SQL):** SATISFECHA — aplicada en ambos envs (staging 2026-07-20, prod 2026-07-21; el
conector MCP se re-conmutó staging→prod para la promoción, precedente de g12_02). **Tejida en
`supabase-groups-staging.ddl` §7** (2026-07-21) con el texto APLICADO, no el del `.sql` — el molde offline
debe reflejar el schema VIVO; el `create…end $$;` de la §7 es byte-idéntico al aplicado. La cabecera del
`.ddl` deja anotado el lag conocido de `g12_02` (grants-only, no teje cuerpo de función). **Regla anti-drift (GATEWAY):
SATISFECHA — Worker de prod redesplegado el 2026-07-21**, Version ID `078bc707-768e-49b3-8a29-8eeb3c1a4d98`.
Sin él, la RPC existiría en la DB pero el gateway la habría rechazado con 404 `yala_bad_request: unknown rpc`
ANTES de llegar a PostgREST (`gateway/src/groups/rpc.ts` filtra por `PARAM_ALLOWLIST` — la entrada llegó en
`a9ed3785`, 2026-07-20, posterior al deploy vivo). Agravante que lo hacía obligatorio antes del encendido y
no después: ese 404 el cliente lo mapea a `.transient` (`GroupsMembershipClient`) ⇒ **reintento perpetuo sin
TTL**. **Gate usado (molde para el próximo redeploy):** el diff pendiente se deriva del ÚLTIMO DEPLOY REAL
(`wrangler deployments list --env production` → 2026-07-17T17:19Z), NUNCA de la fecha que digan los docs —
aquí resultó ser **4 líneas aditivas en un solo archivo**, no «todo lo acumulado desde el 2026-07-16» como
se había anotado por error (`/config` respondiendo 200 en prod ya delataba un deploy del 17-jul). Suite
OFFLINE del gateway como gate (13 ficheros, 140/140) — los 4 goldens network-ON se EXCLUYEN a propósito:
validan staging, no el artefacto que se despliega, y ensucian el corpus. Smoke post-deploy: `/config` 200
con `0×3` · 401 sin JWT en `/groups/pull|merkle` (GET), `/groups/push`, `/sync/push`,
`/groups/rpc/transfer_group_ownership` (POST) y `/account/exists` (**GET** — con POST da 404 y NO es
regresión). Nota: el 401 de la ruta RPC no prueba la allowlist (el handler autentica antes de mirarla); lo
que la garantiza es que el bundle se construyó desde el árbol con la entrada.

**Goldens (describe G10 — ACTIVOS desde el 2026-07-20, commit `a9ed3785`; primera corrida VERDE registrada
3/3 el 2026-07-21, `GROUPS_ENC_KEY=<staging.key> npx vitest run test/groups.goldens.test.ts -t "G10"`, 4.8s
— acotar con `-t "G10"` y NO correr `npm test` entero evita el efecto colateral conocido de re-crear filas
parciales de budgets que luego divergen en el e2e Swift):** 3 goldens — (1) owner con
co-member elegible → transfiere al heredero (promovido a admin), owner intacto (el leave lo hace el
cliente), retry → `already`; (2) owner sin heredero (co-member `user_id NULL`) → `no_eligible_owner` SIN
tombstone, tercero intacto; (3) caller no-owner → `already`, sin auto-promoción. **Limitación conocida:**
solo 2 users A/B → el tie-break admin-first+más-antiguo entre 2 herederos REALES no es E2E-testeable
(mitigado: ORDER BY byte-idéntico a `groups_forget_user`). **Corren contra STAGING con URL hard-codeada y
MUTAN datos** ⇒ `npm test` JAMÁS toca prod, y por tanto **no sirven como verificación de la promoción a
prod** (esa la cubren el precheck/post-check de arriba). La aplicación a prod no exige ninguna acción sobre
ellos.

**Residuales conocidos de la RPC (no bloquean, anotados al promover):** (a) sin `for update` entre el select
del heredero y el `update split_groups` — una salida concurrente del heredero en esa ventana de ms dejaría
el grupo con un `owner_user_id` que ya no es miembro activo, y como el guard exige ser owner, no se auto-cura
server-side; es NO destructivo y es EXACTAMENTE el patrón que ya corre en prod dentro de `groups_forget_user`
loop1, así que la promoción no introduce clase de riesgo nueva (cerrarlo obligaría a tocar ambas por simetría
y cambiaría el md5 contractual); (b) el cuerpo plpgsql no se resuelve al CREATE (`check_function_bodies` solo
valida sintaxis) — cubierto por el precheck de dependencias.

## G7 — cifrado pgcrypto de columnas † de grupos (data-at-rest)

Dos migraciones NUEVAS + un paso intermedio (la llave JAMÁS en schema_migrations — §6 del brief):
`qa/cloud/g7_01_encrypt_groups_columns.sql` (FASE A: columnas `<col>_enc bytea`, `g7_recrypt_corpus(p_key)`
SERVICE-ONLY, `yala_try_decrypt(p_c, p_key)`) y `qa/cloud/g7_02_encrypt_groups_cutover.sql` (FASE B: DROP
plaintext + RENAME `_enc`, column-UPDATE grants regenerados, 6 RPCs escritores re-creados con `p_key`, 5 RPCs
lectores `groups_pull_rows_<tabla>` que descifran, `yala_logging_settings()`). 8 columnas † cifradas:
split_groups.name · group_members.display_name · split_expenses.amount/expense_description/note ·
split_settlements.amount/note · split_shares.amount (las 2 últimas por modelo de amenaza — a RATIFICAR por el owner).
Amounts como `pgp_sym_encrypt(amount::text, p_key)` → el reader los sirve STRING decimal exacto escala-4 (C1).

**Aplicación (loop principal, MCP, contexto service):**
1. `g7_01_encrypt_groups_columns` verbatim (DDL, sin llave).
2. PASO INTERMEDIO (execute_sql directo, NO migración — para que la llave no toque schema_migrations/DDL log):
   `select public.g7_recrypt_corpus('<LLAVE_STAGING>');` (idempotente).
3. Re-ejecutar `select public.g7_recrypt_corpus('<LLAVE_STAGING>');` (cinturón m12) INMEDIATAMENTE antes de la
   fase B — cubre writes en la ventana entre fases.
4. `g7_02_encrypt_groups_cutover` verbatim (cutover DDL, sin llave).
La llave se guarda en `~/Secrets/yala-groups-enc/staging.key` + `gateway/.dev.vars` (JAMÁS commiteada; prod lleva
una llave DISTINTA que genera el owner). Regenerar el contrato `supabase-groups-staging.ddl` con `dump-schema.sh`
TRAS aplicar.

**Registrar los md5 reales tras aplicar (método g3_02):**

```sql
select md5(pg_get_functiondef('public.apply_group_delta(text, text, uuid, text, jsonb, jsonb, text, text, integer)'::regprocedure));
select md5(pg_get_functiondef('public.create_group(text, text, text, text, text, text, text, text, boolean, boolean, boolean)'::regprocedure));
select md5(pg_get_functiondef('public.join_group(text, text, text, text)'::regprocedure));
select md5(pg_get_functiondef('public.groups_forget_user(text)'::regprocedure));
select md5(pg_get_functiondef('public.update_member_display_name(text, text, text)'::regprocedure));
select md5(pg_get_functiondef('public.migrate_group(text, jsonb, jsonb, text)'::regprocedure));
select md5(pg_get_functiondef('public.yala_try_decrypt(bytea, text)'::regprocedure));
select md5(pg_get_functiondef('public.yala_logging_settings()'::regprocedure));
select md5(pg_get_functiondef('public.groups_pull_rows_split_groups(text, bigint, int, text)'::regprocedure));
select md5(pg_get_functiondef('public.groups_pull_rows_group_members(text, bigint, int, text)'::regprocedure));
select md5(pg_get_functiondef('public.groups_pull_rows_split_expenses(text, bigint, int, text)'::regprocedure));
select md5(pg_get_functiondef('public.groups_pull_rows_split_shares(text, bigint, int, text)'::regprocedure));
select md5(pg_get_functiondef('public.groups_pull_rows_split_settlements(text, bigint, int, text)'::regprocedure));
-- g7_recrypt_corpus se ejecuta y luego se puede dropear; su md5 no es contrato de runtime.
-- md5s esperados (aplicadas 2026-07-16, migraciones g7_01_encrypt_groups_columns + g7_02_encrypt_groups_cutover;
-- recrypt corrido ×2 [corpus: 336 names, 592 display_names, 239+59+3 amounts, 186+45+0 notes/descr; belt m12 en 0];
-- roundtrip verificado 239/239 pre-cutover):
--   apply_group_delta                    61c38595cdd8b7b0ab043437f49a7f2c
--   create_group                         3f2deb9df1eebdd2007fbb3cd79430b6
--   join_group                           059fae41dd79944a1326e3f5a56aab52
--   groups_forget_user                   22c36f83da343a53d2e53cd8f02005e8
--   update_member_display_name           90e39a22c4668ba257ddd6c074b7909d
--   migrate_group                        4a365198b45c5a1da52f055f417cb5d2
--   yala_try_decrypt                     4d366c7219d0b22ae25493140e559eea
--   yala_logging_settings                0cfd11692b7cb9ea08d591a16758032a
--   groups_pull_rows_split_groups        2cac864c6b67ab6da941601e8e53cf2c
--   groups_pull_rows_group_members       485dff02cffd237caaf96266918c1fd6
--   groups_pull_rows_split_expenses      b38c3e3c68f7fc49e7c30f0586fef21d
--   groups_pull_rows_split_shares        33edd4f26580ac66e62736403d35de15
--   groups_pull_rows_split_settlements   6d1f3456fc0d3a402ce87c9819b1f4a1
--   (g7_recrypt_corpus vive con md5 8a44c733e1fdcedc2491d69b8ec21886 — retenida, SERVICE-only, inofensiva)
```

**Regla anti-drift:** re-aplicar a prod (`kefvaiymtgytemwbltlz`) en el mismo cambio o anotar drift pendiente.

**Goldens (`gateway/test/groups.goldens.test.ts`):** describe G7 con `g7-logging-settings` (asserta
`{log_statement:"ddl", log_min_duration_statement:"-1", log_parameter_max_length_on_error:"0"}`) y `g7-roundtrip`
(push amount/note → pull plaintext byte-igual con amount STRING "30.0000" → columna física bytea ≠ plaintext →
merkle estable). Los goldens G2/G3/G6 que assertan † se adaptaron a leer vía los RPCs lectores con `p_key`
(`readGroupRowDecrypted`/`readMember`). **REQUIEREN `GROUPS_ENC_KEY` en el entorno** (`export GROUPS_ENC_KEY=<staging
key>` antes de `npm test`; fail-fast en beforeAll). `cross-member-rls-test.sh` también exige `GROUPS_ENC_KEY` y arma
las siembras positivas vía `apply_group_delta` (las negativas con columnas NO-†). Todos corren SOLO tras aplicar las
migraciones (contra el schema viejo pegarían ciphertext/errores).

## G8-1 — APNs server-side: registro de tokens + fan-out de silent push

> ⚠️ **SUPERSEDED por g8_02 (G8-3, decisión owner 2026-07-16) — ver §G8-3 abajo.** El MODELO DE AMENAZA de
> abajo ("cualquier co-member puede enumerar los device_tokens de sus co-members bajo demanda") YA NO APLICA:
> g8_02 movió los 2 RPCs a un rol de máquina `yala_push` (REVOKE de `authenticated`) → un cliente authenticated
> recibe 403+42501. La ENUMERACIÓN muere; el griefing del prune muere; el residual multi-device del autor se
> cierra (exclusión por DEVICE emisor). El registro/unregister (`/push/register`, `/push/unregister`) y la
> mecánica del fan-out siguen VIGENTES; solo cambió CÓMO el fan-out autentica los 2 RPCs (JWT de máquina, no del
> autor) y su FIRMA. Lo de esta sección se conserva como historia; la postura vigente es §G8-3.

Un `.sql` NUEVO (`qa/cloud/g8_01_push_fanout.sql`, 2 RPCs) + gateway TS (registro + fan-out). `push_tokens` YA
EXISTE en el DDL contrato (:247-260, PK `(user_id, device_token)`, RLS per-user, limpiada por
`groups_forget_user`) — el `.sql` NO la recrea.

**Los 2 RPCs** (`security definer`, `set search_path = public`, guard `auth.uid()` NULL → `yala_not_authorized`,
grants REVOKE public/anon + GRANT authenticated):
- `get_group_push_tokens(p_group_id)` → `table(user_id, device_token, platform)`. Valida `is_group_member` del
  CALLER; devuelve los device tokens de los co-members `status='active'` del grupo, EXCLUYENDO al caller
  (`gm.user_id <> auth.uid()`). **`pendingApproval` EXCLUIDO** (no es writer → un push de contenido le
  dispararía un pull que su RLS no materializa = ruido/batería; la meta la cubre la cadencia).
- `prune_push_token(p_user_id, p_device_token)` → borra el PAR EXACTO (best-effort del fan-out ante
  `BadDeviceToken`/`Unregistered`). SECURITY DEFINER bypassa la RLS delete → **guard de radio**: solo el dueño
  del token, o un co-member de un grupo activo compartido con `p_user_id`.

**⚠️ MODELO DE AMENAZA (decisión de sesión — RATIFICAR por owner):** PostgREST expone toda función
EXECUTE-a-authenticated en `/rest/v1/rpc/` ⇒ **cualquier co-member puede enumerar los device_tokens de sus
co-members bajo demanda** (acotado a grupos compartidos). Estructural con el invariante "el Worker jamás usa
service_role". Impacto ACOTADO: un token APNs es inerte sin la Auth Key del developer (secret server-side); el
único abuso práctico es el prune de un token co-member (griefing menor, auto-sanado por el re-registro de boot).
Divulgación aceptada y documentada en el header del `.sql`. **RESIDUAL v1:** `gm.user_id <> auth.uid()` excluye
TODOS los devices del autor → su segundo device espera a la cadencia (en CloudKit el push era per-device).

**Gateway TS:**
- `POST /push/register` (`src/push/register.ts`) — auth `requireUserAndAttest` (REUSADA de `groups/routes.ts`,
  exportada — sin 3ª copia). Body `{device_token, platform}` (hex-64 + `ios-sandbox|ios-prod`). Upsert a
  PostgREST con `Prefer: resolution=merge-duplicates` (PK compuesta basta, sin `on_conflict` param);
  `user_id = auth.sub` lo pone el WORKER (jamás del body; RLS with-check lo re-valida); `updated_at` EXPLÍCITO
  (el default `now()` no re-dispara en la rama conflict-update). 200 `{registered:true}`.
- `POST /push/unregister` — body `{device_token}` → `DELETE push_tokens?user_id=eq.<sub>&device_token=eq.<tok>`.
  200 `{unregistered:true}`.
- **Fan-out** (`src/groups/routes.ts::fanOutGroupPush`): `handleGroupsPush` recolecta el `Set<group_id>` de los
  deltas APPLIED (zip por índice — `SyncDeltaResult` no porta group_id) y dispara
  `c.executionCtx.waitUntil(fanOutGroupPush(...))` SIN esperar. El fan-out: short-circuit sin
  `APNS_KEY_ID/APNS_AUTH_KEY`; `get_group_push_tokens` por grupo con el JWT del AUTOR; dedup por device_token
  cross-grupo; cap 50; `sendPush` silent (`content-available:1`, `yala:{kind:"groups-sync"}`, background/prio 5);
  `BadDeviceToken`/`Unregistered` → `prune_push_token`; otros fallos → `console.log("[canary]
  groupApnsSendFailed …")` (token SOLO prefijo ≤8 chars). Best-effort TOTAL: un fallo JAMÁS afecta la respuesta.

**⚠️ AJUSTE #1 (crítico) del brief:** `c.executionCtx` LANZA en Hono si `app.fetch` se llama sin 3er arg. El
helper `push()` de `groups.goldens.test.ts` ahora pasa `{ waitUntil(){}, passThroughOnException(){} }` (ctx
no-op) — sin él los ~10 goldens de escritura reventarían a 500 al tocar el fan-out. El golden nuevo usa su
propio ctx COLECTOR de promesas.

**Aplicación (loop principal, MCP, contexto service):** aplicar el `.sql` verbatim como migración
`g8_01_push_fanout`. Registrar los md5 reales tras aplicar:

```sql
select md5(pg_get_functiondef('public.get_group_push_tokens(text)'::regprocedure));
select md5(pg_get_functiondef('public.prune_push_token(uuid, text)'::regprocedure));
-- md5 esperados (aplicada 2026-07-16, migración g8_01_push_fanout; con el notify pgrst añadido post-review):
--   get_group_push_tokens  067d9db70c85a26494d0e2ca15da770f
--   prune_push_token       eeba6e5658a15dcd7fc801e91dce670e
```

**Regla anti-drift:** re-aplicar a prod (`kefvaiymtgytemwbltlz`) en el mismo cambio o anotar drift pendiente.

**Tests:**
- `gateway/test/push.fanout.unit.test.ts` — units OFFLINE (fetch stubbeado, CI-safe): fan-out short-circuit sin
  APNs, happy path (host/headers/payload), dedup cross-grupo, cap 50, `BadDeviceToken`→prune, upstream error
  sin crash, `/push/register` 401 sin JWT.
- `gateway/test/push.fanout.test.ts` — semi-WIRE (network ON, users A/B):
  - Bloque `/push/register`+`/push/unregister` **NO-skip** (los endpoints solo tocan `push_tokens`, que ya
    existe → verde HOY sin g8_01): 401 sin JWT, 400 no-hex, 400 platform inválida, upsert idempotente
    (2 registros mismo par → 1 fila), aislamiento per-user.
  - Bloque fan-out `describe.skip` HASTA aplicar g8_01 (usa los 2 RPCs nuevos). Interceptor SELECTIVO de fetch
    (`*.push.apple.com` → mock; el resto → staging real; teardown restaura el fetch original en afterEach).
    Env extendido con PEM ES256 (molde `makeKeys`) + `APPLE_TEAM_ID/BUNDLE_IDS/APNS_KEY_ID`. **TRAS aplicar
    g8_01: cambiar `describe.skip(` → `describe(` y re-correr `npm test`** (2/2 verdes).

**Pendiente-owner:** cargar `APNS_KEY_ID` + secret `APNS_AUTH_KEY` en el bloque `[env.production]` de
`wrangler.toml` — sin ellos el fan-out es no-op silencioso en prod (log 1 vez). El canario TelemetryDeck
`groupApnsSendFailed` del §12 es server-side aquí (log del Worker en `wrangler tail`); el lado cliente va en G8-2.

## G8-3 — credencial de máquina `yala_push` (supersede el modelo de amenaza de G8-1)

Un `.sql` NUEVO (`qa/cloud/g8_02_push_machine_role.sql`) + gateway TS + un cambio Swift mínimo. **Decisión owner
(2026-07-16):** RECHAZA el modelo "co-members enumeran device_tokens" de G8-1 y pide la arquitectura robusta.

**SQL (g8_02):**
- Rol `yala_push` (nologin) — scope MÍNIMO: `usage on schema public` + EXECUTE sobre 2 funciones. CERO grants de
  tabla, sin BYPASSRLS. `grant yala_push to authenticator` (para el `SET ROLE` que dispara el claim `role` del JWT).
- `get_group_push_tokens` RE-FIRMADA → `(p_group_id text, p_exclude_user_id uuid, p_exclude_device_token text
  default null)` (DROP de la vieja `(text)` primero). **SIN guard de auth/rol en el cuerpo** (SECURITY DEFINER →
  `current_user`=OWNER, no el caller; un guard por current_user rompería la función para el Worker — los GRANTS son
  el ÚNICO control, AJUSTE #1). Exclusión del emisor: token NON-NULL → excluye SOLO ese `(user, token)` par (los
  otros devices del autor SÍ entran, cierra el residual multi-device); NULL → fallback G8-1 (excluye todos los del autor).
- `prune_push_token(uuid, text)` — firma sin cambio (`create or replace`, sin DROP); cuerpo grants-only (sin radio ni auth.uid()).
- **Grants (AJUSTE #4):** `revoke all … from public, anon, authenticated` (nombra `public` explícito — authenticated es
  miembro de PUBLIC; corre DESPUÉS del CREATE) + `grant execute … to yala_push`. `notify pgrst, 'reload schema'`.

**Cambio de postura vs G8-1:** la ENUMERACIÓN por co-members MUERE (los RPCs ya no son callable con el JWT del usuario
→ 403+42501); el griefing del prune muere; el fan-out deja de depender del JWT del autor (residual JWT-expiry cerrado).
El invariante multi-sitio se REFINA: "el Worker jamás posee credencial que pueda leer DATOS DE USUARIO; sí una
credencial de máquina acotada a infraestructura de push (2 funciones)". `yala_push` no lee datos de usuario.

**⚠️ Durabilidad (AJUSTE #5):** `PUSH_ROLE_JWT` es HS256 firmado con el LEGACY secret del proyecto (los users usan
ES256/JWKS). Si el owner completa la rotación y REVOCA el legacy secret, el fan-out muere EN SILENCIO (401 best-effort;
la cadencia de pull cubre — sin pérdida de datos). Canario: el `console.log "[groups-fanout] … upstream 401"` recurrente
= re-acuñar con el signing key vigente (`mint-push-role-jwt.mjs`).

**Gateway TS:**
- `env.ts`: `PUSH_ROLE_JWT?: string`. `fanOutGroupPush(env, {userJWT, sub}, groupIds, excludeDeviceToken?)`: short-circuit
  si falta el secret (junto al de APNs, 1 log); los 2 `callRpc` usan `env.PUSH_ROLE_JWT` (no el JWT del autor);
  `get_group_push_tokens` recibe `p_exclude_user_id: auth.sub` + `p_exclude_device_token`.
- `handleGroupsPush` lee `X-Yala-Device-Token` (opcional; hex-64 o se ignora con log; prefijo ≤8 en logs) → fan-out.
- `mint-push-role-jwt.mjs` (NUEVO): lee el legacy secret de un path por argv, firma `{role:'yala_push', iss:'yala-gateway'}`
  exp 10 años, imprime SOLO el JWT a stdout (pipe a `wrangler secret put PUSH_ROLE_JWT`).

**Cliente Swift (mínimo):** `GroupsSyncClient.pushChunk` añade el header `X-Yala-Device-Token` vía provider inyectado
`deviceTokenProvider: () -> String?` — default `{ nil }` (los tests reciben el default; NO se acoplan al singleton,
AJUSTE #7); la COMPOSICIÓN de producción (`.shared`) inyecta `{ PushTokenRegistrar.shared.storedToken }`. Header solo
si non-nil (flag OFF / default = header AUSENTE, byte-idéntico al pre-G8-3).

**Aplicación (loop principal):** aplicar `g8_02_push_machine_role.sql` verbatim; acuñar el JWT + `wrangler secret put
PUSH_ROLE_JWT`; desplegar el Worker (kill-safe: el Worker viejo con g8_02 aplicada → fan-out 403 best-effort, cadencia
cubre). Registrar los md5 reales tras aplicar:

```sql
select md5(pg_get_functiondef('public.get_group_push_tokens(text, uuid, text)'::regprocedure));
select md5(pg_get_functiondef('public.prune_push_token(uuid, text)'::regprocedure));
-- md5 esperados (aplicada 2026-07-16, migración g8_02_push_machine_role):
--   get_group_push_tokens(text,uuid,text)  942a8531f6f3c642d5a0a767e3250a1d
--   prune_push_token(uuid,text)            6ee533ae818ff77d902ad8cfd011e621
-- Verificar además el rol: select rolname, rolbypassrls, rolcanlogin from pg_roles where rolname='yala_push';
--   (verificado 2026-07-16: yala_push, rolbypassrls=false, rolcanlogin=false)
-- Y el ACL final de ambas funciones (assert del review adversarial — caza drift de grants):
--   select proname, proacl::text from pg_proc p join pg_namespace n on n.oid=p.pronamespace
--     where n.nspname='public' and proname in ('get_group_push_tokens','prune_push_token');
--   (verificado 2026-07-16, ambas: {postgres=X/postgres,service_role=X/postgres,yala_push=X/postgres} —
--    authenticated/anon/PUBLIC FUERA; service_role conserva su default-grant, consistente con todo el
--    codebase e inofensivo: ya tiene BYPASSRLS y jamás la usa el Worker)
```

**Regla anti-drift:** re-aplicar a prod (`kefvaiymtgytemwbltlz`) en el mismo cambio o anotar drift pendiente.

**Tests:**
- `gateway/test/push.fanout.unit.test.ts` — OFFLINE (CI-safe): + short-circuit sin `PUSH_ROLE_JWT`; `get_group_push_tokens`
  recibe `p_exclude_user_id`/`p_exclude_device_token` (con y sin device emisor). `AUTH` gana `sub`; `makeFanoutEnv` lleva
  `PUSH_ROLE_JWT` por default.
- `gateway/test/push.fanout.test.ts` — WIRE, bloque fan-out `describe.skip` HASTA g8_02 aplicada + `PUSH_ROLE_JWT` en env
  (**ACTIVACIÓN POR EL LOOP: `describe.skip(`→`describe(` + `export PUSH_ROLE_JWT=<jwt>`**). Golden de la decisión owner:
  un authenticated que llame los RPCs DIRECTO con la firma NUEVA COMPLETA recibe **403 + code 42501**. Caso multi-device:
  header device1 → APNs recibe device2 (otro device de A) + B; sin header → solo B (fallback G8-1).
- `YalaTests/CloudSync/GroupsSyncClientTests.swift` — header presente con provider, ausente con default `{ nil }`.

## B1 (gate §12) — SIWA revoke 5.1.1(v): canje + revocación del refresh token de Apple

**Requisito:** App Store Guideline 5.1.1(v) — al ofrecer "eliminar cuenta" con Sign in with Apple, la app DEBE
revocar los tokens vía la REST API de Apple. Diseño (brief congelado `BRIEF-B1-SIWA-REVOKE`, que no está en el repo,
5 ajustes del /review-plan incorporados): **canje EN el sign-in vía Worker; custodia del refresh token de Apple en
el Keychain del CLIENTE; revoke vía Worker al borrar**. El Worker es STATELESS (jamás persiste tokens de nadie) y
la .p8 de SIWA jamás sale del server → el invariante multi-sitio se conserva (el Worker no gana credencial que lea
datos de usuario; el refresh token de Apple ni siquiera pasa por reposo server-side).

**Endpoints** (`gateway/src/sync/siwa.ts`):
- `POST /account/siwa/exchange` — auth `requireUser` (SIN attest — el sign-in PRECEDE al `/attest/bind`, la
  asimetría documentada de `/account/*`). Body `{authorization_code}` con shape-check `[A-Za-z0-9._-]{10,2048}`
  (400 `yala_bad_input`). Canjea contra `appleid.apple.com/auth/token` (form-urlencoded, **SIN `redirect_uri`** —
  solo aplica al flujo web; con un code de ASAuthorizationController produce `invalid_grant`) y devuelve SOLO
  `{refresh_token}` (id_token/access_token de Apple NO se reenvían — minimización). Error Apple → 502 SIN volcar
  el body de Apple a logs/respuesta (puede portar tokens); el code solo como prefijo ≤8.
- `POST /account/siwa/revoke` — auth `requireUserAndAttest` (molde `/account/delete`: mismo flujo destructivo;
  en staging `observe` el attest es opcional). Body `{refresh_token}` → `auth/revoke` con
  `token_type_hint=refresh_token`. 200 → `{revoked:true}`; fallo → 502 (cliente best-effort).
- `client_secret`: JWT ES256 firmado por-request (exp 5 min, sin cache) con la .p8 — claims iss=Team,
  sub=client_id (primer elemento de `APPLE_BUNDLE_IDS` — single-valued por env hoy), aud=appleid.apple.com.
- **D3 (rate-limit) VERIFICADO:** ambos endpoints pasan por el paraguas existente — `requireUser`/
  `requireUserAndAttest` invocan `gateRequest(env, claims, "sync")` con el binding `RATE_LIMITER`, ANTES de
  cualquier fetch a Apple. Sin residual.

**Secrets/vars:** `SIWA_KEY_ID = "PQ53RQ5D3G"` en `wrangler.toml` (ambos bloques; inerte en prod hasta su primer
deploy) + secret `SIWA_AUTH_KEY` (PEM de `~/Secrets/yala-siwa/AuthKey_PQ53RQ5D3G.p8`, `wrangler secret put
SIWA_AUTH_KEY < AuthKey_PQ53RQ5D3G.p8`). **Staging se aplica en B1; el `--env production` se ENCADENA al runbook
del Bloque A** (el Worker de prod no existe hasta su primer deploy). Sin el secret → 503
`yala_siwa_not_configured` en los 2 endpoints y NADA más cambia.

**Cliente Swift:**
- Capture: el delegate de `CloudAuthService` extrae `credential.authorizationCode` (de un solo uso, ~5 min — por
  eso el canje corre EN el sign-in, no al borrar) y tras el `signInWithIdToken` EXITOSO invoca
  `siwaExchangeHook?(code, appleUserID)` — closure INYECTADA default `nil` (AJUSTE #2: sin dependencia
  CloudAuthService→CloudAccountClient; tests byte-idénticos). Composición única en AppBootstrapper (14.55):
  `SIWAExchangeSeam.installProductionHook()` — Task best-effort, timeout 4s (molde `PushTokenSignOutSeam`); el
  sign-in JAMÁS falla ni se retrasa por esto.
- Custodia: el PAR `cloudauth.appleRefreshToken` + `cloudauth.appleRefreshToken.user` (= appleUserID de ESE
  sign-in, AJUSTE #1) en `CloudAuthKeychainStorage` (service `com.yala.cloudauth`, AfterFirstUnlock). Writer
  con CLEAR del par previo ANTES de escribir + user-primero/token-después (SERIO #1 del review adversarial:
  sin el clear, una sobrescritura matada entre writes dejaba `(token del DUEÑO, user de la SECUNDARIA)` — par
  CRUZADO que el match no detecta); reader exige AMBAS keys (par a medias = ausencia). Sobrevive el sign-out normal
  (credencial de APPLE, no de la sesión Supabase) — verificado 2026-07-16: ni la matriz de sign-out ×4 (M1) ni
  la purga de frontera de secundaria barren estas keys, y el match por appleUserID hace el residuo inofensivo.
- Revoke: `SIWATokenRevocation.revokeIfNeeded()` (paso 4a del borrado, orden congelado intacto) — par ausente →
  skip (`siwaRevokeSkippedNoToken`); **par de OTRO appleUserID → skip SIN POST y SIN limpiar**
  (`siwaRevokeSkippedStaleToken`, AJUSTE #1 — cierra el hazard cross-cuenta M1: borrar la secundaria jamás
  revoca la autorización del dueño); match → POST con el JWT vivo (verificación stateless del Worker), timeout
  4s; 200 → limpia el par (`siwaRevoked`); fallo → canario `siwaRevokeFailed`, NUNCA lanza (contrato best-effort
  — el borrado no se bloquea). Canarios TelemetryDeck: `siwaExchangeFailed` (no-code|no-jwt|exchange|keychain) y
  `siwaRevokeFailed` (no-jwt|revoke) — ambos en CERO es parte del gate §12.

**Residuales (con argumento, del brief):**
- **Población-cero:** los flags están DARK — no existe usuario de producción con sesión SIWA previa al capture.
  El único residual (sesión creada antes de B1 → sin token custodiado al borrar → `siwaRevokeSkippedNoToken`)
  aplica solo a devices de dogfooding/staging del owner, que puede re-sign-in. NO se implementa fallback de
  re-auth interactiva en el flujo de borrado (fricción UX sin población real).
- **D1/D2 descartados** (decisión del /review-plan del brief): D1 — persistir el `authorization_code` para
  canjearlo al borrar es inviable (expira en ~5 min, un solo uso); D2 — canjear-y-revocar al vuelo en el borrado
  exigiría re-auth interactiva de Apple en medio de un flujo destructivo. El canje-en-sign-in es el único diseño
  que deja SIEMPRE un token revocable.
- Kill de la app en los ~4s del canje → sin token custodiado (misma clase que población-cero; re-sign-in cura).

**Tests:**
- `gateway/test/siwa.unit.test.ts` — OFFLINE (CI-safe, molde account.delete.test.ts): exchange happy (form
  EXACTO sin `redirect_uri`; client_secret decodificado kid/iss/sub/aud/exp), revoke happy
  (`token_type_hint=refresh_token`), 503 sin secret, 401 sin JWT, 400 shape, error Apple → 502 sin leak. NO hay
  golden WIRE contra Apple real (un code real solo existe en un device tras sign-in interactivo — paridad APNs).
- `YalaTests/CloudSync/SIWATokenRevocationTests.swift` — revocación con deps inyectadas (par válido / nil /
  STALE / fallo), composición del canje, capture post-credencial (hook nil = no-op), roundtrip Keychain del PAR
  (service único por test). `YalaTests/AccountDeletionServiceTests` conserva el ancla de orden
  `forget→teardown→delete→siwa→close` INTACTA.

## Google revoke (sesión 3 Google Sign-In) — `disconnect()` del grant OAuth al borrar la cuenta

**Requisito:** Guideline 5.1.1(v) formalmente solo exige el revoke de SIWA ("Sign in with Apple");
Google entra por la frase "credentials or tokens off of the device" + simetría ante App Review (una
cuenta Google borrada que deja el grant OAuth vivo es la misma clase de residuo que B1 cierra para
Apple). Diseño espejo de B1 con una diferencia estructural: **no hay canje ni Worker** — el SDK
GoogleSignIn custodia sus propios tokens y `GIDSignIn.disconnect()` revoca el grant COMPLETO (y firma
out) en un solo paso. El par custodiado (`GoogleUserPairStore`, sesión 1) solo aporta el MATCH, no el
token; ningún token de Google pasa por el gateway ni por reposo server-side.

**Cliente Swift** (`Yala/Services/CloudSync/GoogleTokenRevocation.swift`, paso 4b del borrado —
inmediatamente tras el 4a de SIWA, ANTES del 4c cierre local; orden congelado de
`AccountDeletionService` intacto):

- **MATCH DOBLE** (§0 del plan — endurece el molde B1, que matchea solo por appleUserID):
  1. `pair.sub == CloudAuthService.currentUserID` — el par es de ESTA cuenta Supabase (la que se
     borra). Cierra el hazard cross-cuenta M1: un par residual del DUEÑO bajo la secundaria jamás
     revoca al dueño (mismo AJUSTE #1 de B1, con el sub como llave en vez del appleUserID).
  2. `sdkUserID == pair.googleUserID` — la sesión del SDK es DEL MISMO humano que el par. Cierra el
     hazard que el sub NO cubre: tras el sign-out de A, el `signIn` del SDK de B puede TRIUNFAR con
     el exchange de Supabase FALLIDO (el catch re-lanza sin deshacer la sesión SDK) ⇒ sesión SDK =
     B, par = A; si A borra su cuenta después, un match solo-por-sub revocaría el grant de B.
  Cualquier mismatch ⇒ no-op SIN disconnect y SIN limpiar el par.
- **Sesión SDK restaurable:** `disconnect()` opera sobre `currentUser`; si es nil y
  `hasPreviousSignIn()`, `restorePreviousSignIn()` la restaura (refresca tokens si expiraron — VA A
  RED, por eso corre DENTRO del tope). Carrera vs timeout 4s (molde exacto
  `SIWATokenRevocation.revokeIfNeeded`). Si el disconnect falla tras un restore exitoso, la sesión
  SDK restaurada de la cuenta ya borrada la barre el paso 4c (cierre local →
  `CloudAuthService.signOut()` → `GIDSignIn.signOut()` local) — ajuste A3.
- **Skip ≠ fallo (ajuste A2):** los 4 skips (`no-pair` / `stale-pair` / `no-sdk-session` /
  `stale-sdk-session`) son estados legítimos — breadcrumb `googleRevokeSkipped(reason:)` SIN canario
  y SIN limpiar el par. Solo `.failed` (disconnect rechazado o timeout, colapsados en reason
  `disconnect` — paridad con el `revoke` de SIWA) dispara breadcrumb + canario TelemetryDeck
  `googleRevokeFailed`. Éxito ⇒ `clearPair()` + `googleDisconnected()`. Contrato best-effort: JAMÁS
  lanza ni bloquea el borrado.
- **Ciclo de vida del par:** sobrevive el sign-out normal — re-verificado con grep 2026-07-16
  (sesión 3): los paths de `CloudSessionSignOut` no referencian `GoogleUserPairStore`/`googleUserID`/
  `com.yala.cloudauth` (su única vía a auth es `CloudAuthService.signOut()`, que hace `GIDSignIn.
  signOut()` LOCAL y NO borra el par — comentario H6 en el propio `signOut()`). El match doble hace
  el residuo inofensivo; re-sign-in lo sobreescribe (clear-before-write); el borrado exitoso lo
  limpia (clearPair en `.disconnected`).

**Residuales (con argumento):**
- **Post-reinstalación sin sesión SDK** ⇒ skip `no-sdk-session`: el grant queda vivo en
  myaccount.google.com pero el token es inerte (el refresh token murió con el Keychain-scope del
  SDK). Fallback REST (`POST oauth2.googleapis.com/revoke`) DESCARTADO: exige el refresh token, que
  vive en la misma sesión SDK — si no hay sesión restaurable tampoco hay token accesible.
- **Sin red entrante:** no existe equivalente Google del `credentialRevokedNotification` de Apple —
  revocar el grant en myaccount.google.com NO mata la sesión Supabase (estándar de industria: la
  sesión ya emitida vive hasta expirar/sign-out).

**Tests:** `YalaTests/CloudSync/GoogleTokenRevocationTests.swift` (deps inyectadas, molde
`SIWATokenRevocationTests`: match doble happy, par nil, sub stale, sub nil, SDK sin sesión, SDK de
OTRO humano [jamás disconnect], disconnect falla sin limpiar) + `AccountDeletionServiceTests` con el
ancla de orden `forget→teardown→delete→siwa→google→close` + `MigrationWorkExecutorTests` (I4: el
BODY del claim y el faro reflejan el provider VIGENTE al momento de uso, no el de la construcción —
lección d49d2e47). Roundtrip Keychain del par en `CloudAuthServiceTests.GoogleUserPairStoreTests`.
Verificación device (owner): paso 7 de la Fase G del guion SIGNOUT-WELCOME — eliminar cuenta con
sesión Google → el grant de Yala DESAPARECE de myaccount.google.com.

## Sender e2e de I8e (`SyncPushClient` `/sync/push` contra staging)

`push-e2e-test.sh` ejerce `POST /sync/push` con EL MISMO envelope JSON que arma `SyncPushClient`
(`fields`/`field_hlcs` RawJSON-crudo verbatim, `hlc` de fila, `client_mutation_id`) contra el Worker
staging desplegado, con el JWT de user-A (password grant). Escenarios:

- **(a)** upsert de un `tx_items` real (columnas safe field-level) → `200 applied` (inserted).
- **(b)** idempotencia: re-push del MISMO delta (mismo `sync_id`+`hlc`) → `200 noop` (`all_units_stale`).
- **(c)** forja de grupo de coherencia parcial: toca `amount` (grupo `money`) sin el resto del grupo →
  `200 rejected` con `reason=coherence_group_partial:money` (http 422).

```bash
bash qa/cloud/push-e2e-test.sh
# luego, en contexto service (SQL editor / MCP), verifica que la fila (a) aterrizó:
#   select sync_id, note, currency_code, hlc, field_hlcs from public.tx_items where sync_id = '<SID>';
```

**Sin cleanup:** `sync_id` FRESCO (UUID) por corrida — `DELETE` está revocado, las filas se ACUMULAN bajo
el `user_id` de test. Limpia por `user_id` de los 2 usuarios de test en contexto service, igual que los
goldens. El script nunca usa `service_role`. NO corre en CI (red + usuarios sembrados).

## Entidades de SISTEMA — política v1 de merge determinista (residual NOTA-2 de I12-B, 2026-07-11)

Las entidades de sistema (`Account.isSystemAccount` — cuentas `Grupos [moneda]` del bridge — y la
subcategoría `balanceAdjustment`) sincronizan con `sync_id = shortcutID` ALEATORIO por device → en
multi-device cada device acuña la suya (nombres LOCALIZADOS distintos) → duplicados server-side y saldo
virtual partido. **Política v1 (client-side, lado sync):** `CloudSyncReconciler.reconcileSystemEntities`
(post-pull + reversa) colapsa al ganador determinista-global — criterio `(name, shortcutID)` ascendente,
el MISMO del dedup local del bridge, computado sobre filas convergidas (NO usa estado local como el
conteo de TXs → sin el hazard de I11-4) — re-apunta referenciadores y tombstonea perdedoras con autor
default (el tombstone viaja). Argumento de convergencia completo en `SystemEntityMergePolicy.swift`.

**Candidato de RED server-side DIFERIDO (D2):** un índice parcial
`UNIQUE (user_id, currency_code) WHERE is_system_account AND NOT deleted` en `accounts` (staging vía
MCP, contexto service) NO sustituye la política (el server no puede re-apuntar las refs del perdedor)
pero acotaría el blast-radius a 1 fila viva. Evaluar en el gate de encendido de flags.

**e2e `systemAccountMerge_twoDevices_convergeToDeterministicWinner_thenCleanup`:** cierra con cleanup a
0 vivas del run (corre SIEMPRE, incluso con el escenario fallido). Residual: si el PUSH del propio
cleanup falla (red caída), quedan filas `accounts`/`tx_items` vivas del run bajo user A → el snapshot
e2e (`diverged == ["tx_items"]` estricto) se rompe hasta limpiarlas. Remedio manual (contexto service,
mismo idiom que los budgets parciales): tombstonear por nombre/nota con el sufijo del run:

```sql
UPDATE public.accounts SET deleted=true, deleted_hlc = hlc
WHERE user_id = (SELECT id FROM auth.users WHERE email = 'i5-user-a@test.yala')
  AND deleted=false AND is_system_account AND name LIKE '%<run>%';
UPDATE public.tx_items SET deleted=true, deleted_hlc = hlc
WHERE user_id = (SELECT id FROM auth.users WHERE email = 'i5-user-a@test.yala')
  AND deleted=false AND note LIKE '%<run>%';
```

## Huérfano cross-device del cutover (DIFERIDOS #30) — adopt-reconcile v1 (DARK, 2026-07-11)

Residual explícito de w8: durante la ventana de cutover, un 2º device del mismo Apple ID aún `.icloud`
puede escribir una fila a la base CloudKit compartida que el líder nunca importó antes del mirror-off —
el barrido del líder solo responde por SUS writes (History local). Sin mecanismo, la fila queda huérfana
para el modo nube Y todo adopt con store poblado + writes de ventana termina en **divergencia Merkle
local-ahead PERPETUA** (clase FX — la pieza es requisito de convergencia, no solo rescate).

**Mecanismo v1 elegido: adopt-reconcile del device que escribió** (`MigrationWorkExecutor.
runAdoptOrphanReconcile()` + `AdoptOrphanDiff` pure-logic; §g.4 "Cierre del hueco multi-device" ya lo
especificaba). Diseño (CERO cambios wire/gateway):
- Enumera las identidades del backend (upserts Y tombstones) vía `/sync/pull` read-only (idiom del sweep
  I11-2 — sin apply, sin cursor, sin testigos), con **completitud verificada positivamente** contra los
  counts por tabla de `/sync/merkle` (SERIO del review adversarial: una enumeración PARCIAL con 200 OK —
  página vacía prematura — produciría falsas huérfanas con HLC fresco que PISARÍAN contenido más nuevo;
  riesgo INVERTIDO respecto a `sweepZombies`, donde un set parcial es benigno). Merkle DESPUÉS de la
  enumeración (sesgo a abortar); enumerado > merkle pasa (deletes concurrentes = conservador).
- Guard anti mass-upload ANTES de toda mutación: backend enumerado vacío + huérfanas locales →
  `abortedEmptyBackend` sin backfill ni upload (un adopt `existing_stable` implica backend poblado; el
  merge local-poblado-vs-nube-vacía es decisión de producto de I14).
- Identidad a filas nil vía `SyncIdentityService.backfillIdentities` (testigos + regla 00439727) → diff
  → upload fila-COMPLETA (`enqueueSnapshotRows` + idiom push del leader-reconcile). Idempotente (2ª
  pasada no-op). Canarios: `cloudAdoptOrphanReconciled` + breadcrumbs (incomplete/abort).
- Descartados: barrido del líder en la reversa (el remount del mirror ya importa la fila nativamente —
  no aporta al modo nube) y lectura directa del CloudKit congelado por el líder (traducción
  CD_record→dominio; candidato v2 del sub-caso "jamás adopta").

**Residuales v1 (gate de flags):** (a) device que JAMÁS adopta — auto-bloqueado por
`secondaryDeviceCloudLogin`, sin pérdida física, adopción tardía lo rescata; (b) borrados de ventana no
propagados (resurrección benigna; el diff inverso arriesgaría tombstones de filas reales bajo
import-lag); (c) import-lag → duplicado content-idéntico curable (dedup I11-4/`SystemEntityMergePolicy`).

**PENDIENTE I14 (contrato completo en el doc-comment del método):** cablear el call-site — (i) tras
quiescencia del import CloudKit y ANTES del runtime, (ii) fast-forward del History baseline antes de
habilitar el drain, (iii) pull + `runPostPullReconcilers` post-upload (cura duplicados de sistema).

**e2e `adoptOrphanReconcile_twoDevices_uploadsOnlyTheOrphanRow`:** mismo patrón de cleanup RP-1 a 0
vivas del run que el e2e de system entities (remedio SQL manual de arriba aplica igual).

## Hallazgos de la corrida device de la reversa (2026-07-11): cierres pre-flags

Tres hallazgos de la corrida device VERDE de la reversa (I11). Los tres son gate de encendido de flags.

### HALLAZGO 2 (CRÍTICO) — fila FX invisible al drain: CERRADO con fix + tests

**Root cause:** la fila `ExchangeRate` del boot post-cutover obtuvo `syncID` + tx de History, pero
`SyncCursor.historyTokenData` **sobrevive la transición de mount** `.icloud` (mirror ON) → `.cloud`
(mirror OFF) sobre el mismo archivo. El predicado del drain `$0.token > staleToken` — con un token
acuñado en el mount viejo — **excluye silenciosamente** las txs del mount nuevo (no-comparabilidad
cross-mount de `DefaultHistoryToken`, la MISMA clase que `fastForwardHistoryBaseline` documenta ~50%).
Una exclusión por predicado NO lanza → cero breadcrumb → `pending=0` perpetuo. El Merkle SÍ ve la fila
(hashea vivas por syncID) → **divergencia local-ahead inconvergible** (autoridad backend→local) →
`reverseVerify mismatch ×3 → reverseFailedRollback`.

**Fix (client-side, CERO cambios wire/gateway):** `SyncCursor += lastDrainedTxAt: Date?` (timestamp de la
última tx drenada — ancla COMPARABLE cross-mount; los timestamps de History sí lo son) + guard
`recoverIfHistoryTokenIncomparable` en `performDrain` con **revalidación continua** por sesión: mientras
no validado y con `lastDrainedTxAt != nil`, un fetch por timestamp (`> lastDrainedTxAt - 60s`) detecta
txs NUEVAS (`timestamp > lastDrainedTxAt`, externas, personales) ausentes del token-fetch → re-procesa la
UNIÓN y **re-ancla SIEMPRE a la última tx del mount actual**. Breadcrumbs `historyTokenIncomparable(missed:)`
/ `historyTokenRecovered` (fuera de `#if DEBUG`, counts only — en producción cloud `> 0` = canario de la
clase). `SyncCursor` vive en el store sync-meta `.none` → **el campo NO exige deploy CloudKit** (0b del
plan: el mirror `.icloud` solo espeja el store personal `.private`).

- **AJUSTE de implementación (premisa del plan corregida):** "faltantes = todo el timestamp-fetch ausente
  del token-fetch" produciría un FALSO POSITIVO en steady-state — la última tx ya drenada
  (`timestamp == lastDrainedTxAt`) cae en la ventana de slack pero el token válido la excluye
  correctamente → aparecería "faltante" y dispararía recovery en cada primer drain de sesión. El
  discriminante real de un token ROTO es una tx NUEVA (`timestamp > lastDrainedTxAt`); la frontera ya
  drenada NO cuenta. El slack `-60s` solo ensancha el FETCH (completitud de la unión).
- **Residual (nil-skip):** un cursor pre-schema (`lastDrainedTxAt == nil`) con token YA roto no se
  auto-cura (nunca consume → nunca puebla el campo). Benigno hoy: 0 devices `.cloud` en producción (flags
  DARK); el device del owner se re-migra para I14 y tiene la palanca de purga FX; el flujo NUEVO puebla
  el campo antes del remount (`drainOnce` de `startParallelHistoryCapture`).
- **Residual (filas YA divergidas):** una tx vieja ya no capturable no se auto-cura — palanca: botón
  "Purgar ExchangeRate locales (caché)" del panel (`397519b8`; la caché FX es re-derivable).
- **S1 del review adversarial (re-migración misma instalación):** `fastForwardHistoryBaseline` ahora
  estampa `lastDrainedTxAt` JUNTO al token (mismo save). Sin eso, un re-cutover sobre una instalación que
  ya fue `.cloud` (ancla vieja) haría que el guard viera como "faltantes" TODAS las txs que el baseline
  salta a propósito (el snapshot full-row las cubre) → recovery masiva del corpus + canario
  `historyTokenIncomparable` FALSO en el propio camino de I14. Token y ancla avanzan SIEMPRE juntos.
- **Tests:** `CloudSyncEngineTests` T0-T8 (stores on-disk, `.serialized`, contenido REAL del outbox;
  T8 = regresión del S1).

**Caso hermano — token IN-DECODIFICABLE (DIFERIDOS #33, cerrado 2026-07-17):** el guard de arriba
dispara ante NO-comparabilidad detectable por timestamp (token que decodifica pero excluye); el otro
modo de fallo es el token que NO decodifica (o cuyo fetch por token LANZA — migración destructiva de
schema). Antes ese caso hacía re-escaneo COMPLETO (`historyTokenExpired`): con purga de History
activa habría re-emitido el corpus entero con HLC fresco (el reloj PERSISTIDO ya avanzó → el dedup
`(syncID,hlc,op)` no absorbe; en multi-device además PISA por LWW writes ajenos más nuevos aún no
pulleados). Fix: `HistoryTokenFallbackLogic` (tabla pura) + `fetchHistoryResolvingToken`/
`executeBrokenTokenBranch` en el motor — re-escaneo ACOTADO a la ventana `> lastDrainedTxAt − 60s`
(la MISMA ancla del guard) + re-anclaje a la última tx de la ventana. Semánticas: **(a)** sin ancla
(cursor pre-schema) → full-rescan CONSERVADO (sin ancla no se puede acotar sin arriesgar pérdida);
**(b)** el fetch acotado TAMBIÉN lanza → DEGRADA al full-rescan medido (abortar = stall = la clase
inconvergible local-ahead de arriba); ventana VACÍA (History purgada bajo el ancla) → drain ocioso
barato hasta que un write nuevo entre y sane. Breadcrumbs con rama:
`historyTokenBrokenBoundedRescan(window:)` / `historyTokenBrokenFullRescan(reason: no-anchor |
bounded-fetch-failed, txs:)` (los counts MIDEN la re-emisión — canario si el hazard ocurre igual) /
`historyTokenBrokenReanchored`. Residuales: rewind de reloj > slack con token roto simultáneo (el
fallback es load-bearing → los writes del gap se pierden de la captura hasta que el wall-clock
re-pase el cutoff — misma improbabilidad que M1, citada en el doc-comment); la frontera del slack se
re-emite con HLC fresco (LWW converge, mismo residual T3). El guard del Hallazgo 2 se SALTA con
token roto (su fetch sería idéntico al de la rama acotada). **SERIO 1 del review adversarial (fix
`translationAborted`):** los reanchor (el nuevo Y el gemelo del guard, que tenía el MISMO defecto
latente) apuntan a la última tx de la ventana/unión CRUDA, calculada ANTES de traducir — si
`clock.send` lanza a mitad (drift >5min, alcanzable con reloj persistido adelantado por
snapshot/remap), re-anclar saltaría las txs externas entre el break y el final SIN emitirlas
(invisibles para siempre: timestamp ≤ ancla nueva) = pérdida silenciosa. Con abort, AMBOS reanchor
se suprimen y el paso 7 cae al avance normal (última tx CONSUMIDA = punto de retry del invariante
de drift). Tests: `CloudSyncEngineTests` T9-T14 (T14 = el abort) + `HistoryTokenFallbackLogicTests`
(tabla). El token corrupto real solo aparece en migraciones destructivas de schema — no fabricable
en device on-demand: cobertura por tests + breadcrumbs como canario en Console.

### HALLAZGO 3 — zombies ni-sweep-ni-mirror-history: CERRADO como cubierto por canario

El sweep NUNCA propaga vía `ckRecordName`: borra la fila viva local bajo `outboxSaveAuthor` y el MIRROR
exporta el delete. `zombiesSwept=0` con tombstones pre-mount = **caso normal benigno** — la red PRIMARIA
de propagación de borrados de la época nube es el **replay de la History del MIRROR al remontar**
(I11-2/S2), no el sweep.

**Matriz (tombstone pre/post-mount × History del mirror viva/purgada/token-inválido × testigo vivo/borrado):**

| tombstone | History del mirror | red que lo propaga |
|-----------|--------------------|--------------------|
| pre-mount  | viva            | replay del mirror al remontar ✓ |
| pre-mount  | token-inválido / re-import | el sweep (load-bearing en este edge) ✓ |
| pre-mount  | **PURGADA** + token vivo | **NINGUNA** (celda sin red; con o sin testigo) |
| post-mount | cualquiera      | apply normal (borra fila + testigo) ✓ |

**Veredicto: CERRADO como cubierto.** La única celda sin red — tombstone pre-mount + History del mirror
PURGADA + token vivo — es HOY **INALCANZABLE**: la única purga (`purgeHistoryOnce`) está tras doble flag
DARK; no hay purga por tiempo/espacio. `CKIdentityCapture.scanOrphanMetadata` **delata** esa celda
(metadata sin fila viva, indiferente al testigo); la reparación sigue diferida (**D4**, canario v1).
Distinto de DIFERIDOS #30: aquél es un UPSERT que no subió; éste es un DELETE que no se propagó — no se
solapan.

### HALLAZGO 4 — `rebindsVerified=2`: BENIGNO (docs + panel read-only)

`verifyRebinds()` es read-only: cuenta testigos `SyncIdentity` con `lastReboundAt != nil` cuya fila viva
aún porta el syncID. Solo 2 rutas estampan `lastReboundAt`: rebind-por-ancla del backfill
(`SyncIdentityService`) y re-key del IdentityRemap #29; la auto-cura `identityCollisionHealed` **NO** lo
estampa. Reconstrucción: los 2 pares de `InboxDraft` byte-idénticos (bug pre-`00439727`) recibieron
rebind-por-ancla erróneo en la era pre-guard → 1 testigo con `lastReboundAt` por par → count=2.

**Checklist de confirmación del owner (1 tap: panel → "Testigos rebindeados (read-only)"):**
- [ ] `entityType` de los 2 testigos = `inboxDraft`.
- [ ] `lastReboundAt` anterior al cutover.
- [ ] `identityCollisionHealed count=2` presente y repair/remap = 0 en la corrida.

Panel (D1 del review): `CloudSyncMigrationPanelModel.listRebinds()` — lista `entityType + lastReboundAt`
(corto, sin PII) de los testigos con `lastReboundAt != nil` (molde `scanOrphanMetadata`, `#Predicate`
concreto, NO muta). Convierte la checklist en 1 tap.

## Google Sign-In (sesión 1 — brief `BRIEF-GOOGLE-SIGNIN-V1`, 2026-07-16)

Decisión owner (revierte el diferimiento "Google = fase web/Android" del 2026-07-11): v1 lanza con
Apple Y Google. Config vigente:

- **Supabase Auth STAGING (`fostjbbwstyuunmmefuk`): provider Google ON** (owner vía dashboard
  2026-07-16, verificado `GET /auth/v1/settings` → `google: true`). "Client IDs" = los 2 iOS client
  IDs separados por coma (validan el `aud` del id_token), secret VACÍO (clients iOS no tienen),
  **Skip Nonce Check OFF — restricción DURA**: el SDK ≥9.0.0 acepta nonce custom (patrón idéntico a
  SIWA: raw a Supabase, SHA-256 hex al SDK); activar el skip degradaría TODOS los clientes futuros
  del provider (es un toggle global) y haría re-jugable ~1h un id_token capturado.
- **Client IDs de GCP** (proyecto `yala-502622`, app en estado Prueba — test user
  jur211296@gmail.com): copia de referencia en **`~/Secrets/yala-google/client-ids.md`** (prod
  `com.jurgenschmidt.yala` + dev `com.jurgenschmidt.yala.dev`; los mismos valores viajan como build
  settings `GID_CLIENT_ID`/`GID_URL_SCHEME` del pbxproj — NO son secretos, van en el Info.plist del
  binario). PENDIENTE encadenado al encendido: "Publicar app" en GCP (en Prueba solo los test users
  pueden firmar).
- **PROD (`kefvaiymtgytemwbltlz`): Google NO configurado aún** — se configura en el encendido
  (Bloque C), misma config exacta (el mismo par de client IDs sirve: el `aud` es del client de
  Google, no del proyecto Supabase).
- **Gateway/Worker: cero cambios** (verifica JWTs por JWKS sin mirar provider; los goldens de
  account ya ejercitan `provider: "google"`).
- Cliente: `CloudAuthService.signInWithGoogle()` (SDK GoogleSignIn-iOS 9.2.0 SPM, solo target Yala)
  + par `(googleUserID, sub)` en `GoogleUserPairStore` (molde `SIWARefreshTokenStore`; consumidor =
  el revoke de sesión 3, **HECHO** — `GoogleTokenRevocation`, ver §"Google revoke" arriba) +
  `cloudauth.provider` como fuente del `provider` del claim — desde la sesión 3 el executor de
  migración lo lee VIVO en cada uso (closure, residual I4 cerrado): un runner nacido antes del
  sign-in ya no congela `"apple"` para una sesión Google (ni en el claim ni en el faro R9).

### Guard R9 SUB-FIRST (sesión 2 — UI + chooser, 2026-07-16)

**H4 manda: GoTrue LINKEA identidades con el mismo email verificado al MISMO `sub`** (verificado en
el WIRE de la sesión 1: el sign-in Google del owner aterrizó en su user Apple — identities
apple+google, `profiles.provider` conserva `'apple'`). Consecuencia de diseño: **la señal de
"firmaste con el método equivocado" es el SUB, JAMÁS el provider a secas** — comparar providers
daría falso mismatch en todo linking legítimo.

`ProviderMismatchLogic.decide` (pura, `Yala/App/Logic/ProviderMismatchLogic.swift`, tabla en
`ProviderMismatchLogicTests`) corre SOLO dentro de la rama `.accountMissing` de
`WelcomeCloudSignInView.runSignInFlow`, con el faro `CloudBeacon` como referencia. Reglas en orden:
(1) `exists==true` ⇒ proceed SIEMPRE — protege la entrada secundaria M1 (el faro es del DUEÑO) y el
linking H4; (2) sin faro ⇒ proceed (`.notFound` normal); (3) hash del faro == hash del sub de la
sesión ⇒ proceed (cuenta borrada server-side, `.notFound` honesto); (4) mismo provider ⇒ proceed
(la hipótesis "método equivocado" está muerta — el provider jamás dispara solo); (5) resto ⇒
`.mismatch(knownProvider:)` → canario `cloudSignInProviderMismatch` (primer call-site real) +
`signOut()` + **NO claim** + fase `.providerMismatch` ("vuelve atrás y entra con ese método").
Con estas reglas `.mismatch` solo es alcanzable con `exists==false` ⇒ el flujo Apple existente
(adopt/secundaria/blocked/notFound) queda byte-idéntico.

**Red post-claim (también sub-first):** `CloudAccountClient.claim` decodifica `profile.provider`
ADITIVO y, si difiere del provider de la sesión, emite SOLO el breadcrumb
`claimProfileProviderDiffers` — post-claim el sub es EL MISMO por construcción (claim JWT-scoped)
⇒ por H4 es identity-linking legítimo: JAMÁS alerta ni canario (el falso mismatch que el brief H4
corrige). R9 real solo reproducible con Hide My Email (emails distintos ⇒ subs distintos).

## Proyecto Supabase de PRODUCCIÓN (DIFERIDOS #23 — creado 2026-07-11)

Proyecto **`kefvaiymtgytemwbltlz`** (`yala-modo-nube-production`), organización dedicada
**`yala-production`** (plan Pro — separada de la org free donde vive staging, aislando billing y
blast-radius), **us-east-1** (= staging), Postgres 17.6.1.141 (= staging). El MCP de Supabase
autoriza UNA org a la vez → para operar staging y prod hay que re-conmutar el conector.

**Schema replicado de staging vía 3 migraciones bootstrap** (historial de migraciones de prod):

- `prod_bootstrap_01_schema` — las 21 tablas: el `supabase-staging.ddl` del repo (contrato offline)
  + **`profiles`** extraída del vivo (NO está en el .ddl: `id` PK=sub, `provider`,
  `leader_device_id`, `migration_in_progress`, `migrated_at`, `migration_updated_at`,
  `reverse_in_progress`, `reverse_frozen_at`, `reverted_at`, `created_at`).
- `prod_bootstrap_02_rls_grants` — cola uniforme extraída verbatim del vivo: 17 triggers
  `stamp_server_seq`, 19 índices, RLS ON en las 21, **78 policies** con nombres exactos de staging
  (asimetrías intencionales: `profiles` sin policy DELETE, `report_claims` solo select/insert,
  `sync_seq_counters` solo select) + REVOKEs (DELETE global; `report_claims` también UPDATE;
  `sync_seq_counters` INSERT/UPDATE/DELETE).
- `prod_bootstrap_03_functions` — las 6 funciones con la functiondef VIVA de staging
  (`pg_get_functiondef`, 2026-07-11) aplicada VERBATIM: `apply_delta`, `apply_pref`,
  `claim_account` (3-arg con `p_migration`), `claim_report`, `migration_progress` (versión completa:
  cutover/complete + 4 `reverse_*` con CAS `i11_reverse_claim_cas` + `heartbeat` de
  `i14_heartbeat_action`), `stamp_server_seq` + ACLs del lockdown i5_11 (`stamp_server_seq` solo
  service_role; `apply_delta`/`apply_pref`/`claim_report` solo authenticated;
  `claim_account`/`migration_progress` default PUBLIC — inerte sin JWT, igual que staging).
  **NO replicado (a propósito):** tablas `spike_*`, `spike_apply_delta`, usuarios de test, datos.

**Verificación (2026-07-11):** conteos estructurales = staging sin spikes (21 tablas / 21 RLS / 78
policies / 17 triggers / 19 índices / 6 funciones) · columnas de las 16 tablas de dominio conformes
al contrato del .ddl (query compacta de `dump-schema.sh`) · security advisors de Supabase: 0
hallazgos · **gate RLS `cross-user-rls-test.sh` contra prod: 18/18** (usuarios efímeros
`rls-a/b@test.yala`, borrados post-gate — el CASCADE de `auth.users` limpia sus filas) · Auth
v2.192.0 (gotcha issuer SIWA ≥2.177.0 cubierto).

**Auth de prod (decisiones owner 2026-07-11):** provider **Apple** ON (Client IDs
`com.jurgenschmidt.yala,com.jurgenschmidt.yala.dev`, secret vacío — flujo nativo); provider
**Email OFF** (solo se re-habilita temporalmente para correr el gate RLS, que usa password grant —
gotcha: con Email OFF el login devuelve `email_provider_disabled`); Google NO configurado aún en
prod — la decisión "fase web/Android" fue REVERTIDA (2026-07-16, brief Google Sign-In): se
configura en el encendido con la misma config de staging (ver §"Google Sign-In" arriba);
**inactivity-timeout 720 h (30 días)** + **time-box 0 (never)** — la mitigación
server-side de DIFERIDOS #23 (racional en el vault, `MODO-NUBE-DIFERIDOS.md` §23).

**Gateway:** `gateway/wrangler.toml` `[env.production.vars]` apunta a este proyecto (URL + anon
key reales). ~~El Worker de producción NO está desplegado~~ **DESPLEGADO 2026-07-16 (gate §12
Bloque A, pedido explícito del owner)** — primer deploy en la historia del Worker
`yala-gateway-production` (la app de PRODUCCIÓN ya apuntaba a él vía `ProxyConfig` #else). Secrets
cargados (7): `OPENAI_API_KEY` + `EXCHANGE_RATE_API_KEY` (los de `Secrets.xcconfig` — la de OpenAI YA ES LA
ROTADA, confirmado por el owner 2026-07-16: la extraíble del archive del build 18 fue revocada;
el comentario del xcconfig quedó desactualizado) · `JWT_SIGNING_SECRET` PROPIO de prod (generado 2026-07-16, copia en
`~/Secrets/yala-gateway/prod-jwt-signing-secret`) · `GROUPS_ENC_KEY` de prod
(`~/Secrets/yala-groups-enc/prod.key`, DISTINTA de staging) · `PUSH_ROLE_JWT` de prod (acuñado con
`mint-push-role-jwt.mjs` + legacy secret de prod; verificado 200 [] contra PostgREST prod, y el
golden invertido anon → 42501) · `APNS_AUTH_KEY` (7H6BUZWKKS reusada, decisión owner) ·
`SIWA_AUTH_KEY` (PQ53RQ5D3G, B1). `APNS_KEY_ID = "7H6BUZWKKS"` como var. `DEV_SHARED_SECRET` NO
existe en prod (a propósito). `APP_STORE_API_KEY` NO cargado (pendiente-owner si el webhook de prod
lo necesita). Smoke post-deploy: GET /groups/pull|/groups/merkle y POST /groups/push|/sync/push|
/account/siwa/exchange sin JWT → 401; /account/exists sin JWT → 401.

**PROMOCIÓN DEL STACK DE GRUPOS + g12 (2026-07-16, gate §12 Bloque A) — DRIFT CERRADO:** las 13
migraciones aplicadas EN ORDEN con el diff DERIVADO de list_migrations (jamás asumido) y el SQL
extraído BYTE-EXACTO del historial de staging (md5 por archivo == md5(statements[1]) 17/17):
g1_01b_reapply_groups_infra_after_drop (≡ g1_01 + RLS fix — la terna del incidente g1_01/enable_rls/
drop_spike se NETEA a ella, probado por construcción; los spikes g0_* se saltaron [la extensión
pgcrypto ya estaba: `extensions` v1.3 = staging]) · g1_02 · g2_01 · g3_01 · g3_02 · g5_01 · g6_01 ·
g6_01b · g7_01 → **sandwich recrypt ×2 con la llave PROPIA de prod (corpus vacío → 8 columnas en 0)**
→ g7_02 · g8_01 · g8_02 · **g12_01** (con el assert previo `rolbypassrls(postgres)=true` ✓).
Verificación post-aplicación: **md5(pg_get_functiondef) idéntico staging↔prod en las 33 funciones**
(incl. delete_personal_account post-g12 `6bafd85a…`) · rol `yala_push` (nologin, sin BYPASSRLS,
grantado a authenticator) · proacl de los 2 RPCs de push = `{postgres, service_role, yala_push}` ·
`yala_logging_settings()` = ddl/-1/0 (§16e — prod ya venía correcto) · estructural: 29 tablas
(21+8) TODAS con RLS, 96 policies (78+18), 22 triggers (17+5), 55 índices (40+15) — cuadre exacto ·
security advisors: hallazgos = los by-design (RPCs SECURITY DEFINER expuestos a authenticated SON la
API; deny-all de group_seq_counters) + 1 WARN de higiene en `stamp_group_seq` (EXECUTE default
PUBLIC — inofensivo: Postgres rechaza invocar trigger functions directamente; CERRADO por g12_02:
aplicada en AMBOS envs 2026-07-16, ver §g12_02 arriba — proacl verificado en vivo contra staging).

**ADDENDUM 2026-07-21 (el conteo de arriba es la foto del 2026-07-16, no la de hoy):** desde entonces
entró UNA migración de grupos más, `g10_01_transfer_group_ownership` (aplicada a staging el 2026-07-20,
promovida a prod el 2026-07-21 — versión prod `20260721212213`). ⇒ hoy la paridad es **34/34 funciones**,
no 33/33. Ver §transfer_group_ownership arriba para su post-check (que además ENDURECE el método: el
`md5(pg_get_functiondef)` de este bloque no cubre `proowner`/`proacl`, y en un SECURITY DEFINER cuyo dueño
no fuese el de las tablas la RPC fallaría en silencio con el md5 cuadrando). El **gateway** de prod quedó
redesplegado el mismo día (Version ID `078bc707…`) ⇒ DB y Worker de prod al día, sin drift pendiente.

**Paridad de funciones VERIFICADA byte-exacta (2026-07-11):** `md5(pg_get_functiondef)` idéntico
staging↔prod en las 6 — apply_delta `7f8cb94d32f3976b6a9b0ade8f165b73`, apply_pref
`9ca95ec43db6aae72ab958bab68498d0`, claim_account `6f9d2bc967ed2402c39b20d4d42e7e99`, claim_report
`d4180fd245bc755e652f82d8159e3a70`, migration_progress `1768ad02de1cb25bf3fbfe458d22771e`,
stamp_server_seq `62ec7acb7d9eb68ff9b01415984b54ab`. Query de re-verificación (ambos proyectos):
`SELECT proname, md5(pg_get_functiondef(p.oid)) FROM pg_proc p JOIN pg_namespace n ON
n.oid=p.pronamespace WHERE n.nspname='public' AND proname NOT LIKE 'spike%' ORDER BY 1;`
**Regla anti-drift:** toda migración futura de staging (`i*`) debe re-aplicarse a prod en el mismo
cambio o anotarse aquí como drift pendiente (el MCP autoriza una org a la vez — re-conmutar).

## Related repo artifacts

- `capability_manifest.json` (repo root) — per-entity domain columns with explicit `safe` / `group_key`.
- `supabase-staging.ddl` (repo root) — snapshot-contract of the live schema.
- `YalaTests/CloudSync/CloudCapabilityManifestParityTests.swift` — parity: manifest ↔ frozen coherence groups ↔ snapshot (runs offline in CI).

## I14 — UI real de migración + consent + claimAction + relaunch asistido + encendido de flags

Último incremento de la Fase 4 del Modo Nube. Cierra el gate de flags: `syncRuntimeEnabled = true` con
las redes que hacen su encendido demostrablemente inerte para los usuarios actuales.

**Gate del runtime del dominio (P0, `CloudSyncRuntime.start()` + `handleBecameActive`).** El runtime del
dominio solo corre con `canRunDomain()` == true: `storageMode == .cloud` **Y** la fase de migración
ESTABLE (`MigrationRuntimeGate.isDomainStablePhase` = `done`/`notStarted`). Seguridad de encender el flag:
(a) prod placeholder → `CloudBackendConfig.isConfigured == false` → `NoopCloudSessionProvider` → `start()`
cae en `idleSignedOut`; (b) TODOS los devices de producción son `.icloud` → el guard de `storageMode`
corta antes de tocar red/store; (c) staging/DEV: solo `.cloud`+fase estable+sesión+claim proceed-like.
En fase transicional quien conduce es el `MigrationRunner`; el coordinator de boot (P4) re-arranca el
runtime al quedar estable (`startShared` es idempotente — no-op si ya corre).

**Guard de IDENTIDAD (P6).** En `.cloud`, un `currentUserID` SIN registro de claim → runtime `.idle` +
canario `cloudSyncBlockedByUnclaimedIdentity`. El registro lo estampa `CloudClaimActionStore` (UserDefaults,
keyed por userID) en `MigrationWorkExecutor.performClaim` (migración) y en `runAdoptFlow` (adopt).
`LiveCloudSessionProvider.claimAction` lo LEE para el userID actual → el gate `shouldStartSync` deja de
recibir el `nil`-inseguro. `signOut` NO borra los registros (keyed por userID → re-sign-in del MISMO usuario
no se bloquea; un Apple ID DISTINTO en un device migrado no pushea el corpus del dueño).

**Adopt (#30, P6).** `execute(.adoptBackendAccount)` ya NO es `notWired`: llama `runAdoptFlow()`, ORDEN
EXACTO — quiescencia del import → `runAdoptOrphanReconcile` (`.transient` → THROW retomable) →
`fastForwardHistoryBaseline` (sin él el primer drain re-emitiría el corpus importado) → verificación del
marcador local (belt, no bloquea) → persistir el PAR `.cloud`+`mirrorOffArmed` + estampar el claim-store
(`routeReturningUser`) → re-persistir las 2 keys de consent al outbox de prefs (el drenaje iKV es
LÍDER-only y jamás las llevaría). El relaunch asistido lo deriva la UI del par persistido (mirror armado +
mount `.icloud` → `needsRelaunch(.toCloud)`); NUNCA `exit()`. La entrada del adopt en la UI SIEMPRE fluye
por `startMigration` (consent → SIWA → claim `existing_stable` → la máquina rutea a `notStarted` + adopt);
el marcador (`secondaryDeviceCloudLogin` vía `markerReconciliation`) solo cambia el COPY de la card, sin
doble confirmación destructiva extra.

**Consent (§2.8/§k.6, P5).** `CloudConsentView` (los 7 puntos: qué sale incl. texto de recibos NO imagen,
chat IA ~13 meses, equipo puede leer, servidores en EE.UU., "mientras conserves ese login" + export, reversa
sin perder nada). Al aceptar registra `cloudConsentAcceptedAt` + `cloudConsentTextVersion`
(`CloudConsentText.version = 1`) — keys nuevas en `PrefSyncKey` (34→36, familia `intPresence`) → en `.icloud`
van a iKV y el drenaje del cutover las lleva al backend; en `.cloud` (adopt) directo al outbox de prefs.
Métrica `cloudConsentAccepted(path: migration|adopt)`.

**Visibilidad (P3).** La fila "Almacenamiento" de Ajustes → Datos aparece SOLO si
`CloudBackendConfig.isConfigured` (prod placeholder sin cambios visibles). La fila "iCloud" se oculta en
`.cloud` (`iCloudSyncSettingsView` mentiría — la vista bifurcada por modo es I12). `checkForICloudMismatch`
ya era `storageMode`-aware (w6) — en `.cloud` tener cuenta iCloud NO es mismatch.

**DIFERIDOS #33 (veredicto I14).** `historyPurgeEnabled` se queda `true` (S2 device-verde; sin purga la
History crece sin cota). El hazard #33 (token in-decodificable + purga activa → full-rescan re-emite el
corpus con HLC fresco) es de COSTO, no de corrección (LWW-idempotente server-side), y v1 = dogfooding
single-device del owner. **Gatillo movido al escalón de beta cerrada:** acotar el full-rescan antes de beta.

**DIFERIDO #34 — `cloudModeEnabled` remote-config: ✅ CERRADO (2026-07-17)** — ver la sección
"Remote-config `GET /config`" al final de este archivo.

**Tests (P8).** `YalaTests/CloudSync/CloudMigrationI14Tests.swift` (gate P0 · boot decision P4 · UIState
derive P2 · claim-store round-trip + gate de arranque P6) + `MigrationWorkExecutorTests` (runAdoptFlow orden
persiste `.cloud`+armed+claim-store; performClaim estampa `proceedMigration` — contenido real, lección
`d49d2e47`) + `PreferenceMergeLogicTests.taxonomy_36Keys`. l10n: 55 keys `storage.*` en los 16 locales
(`LocalizationParityTests` verde).

## Remote-config `GET /config` (DIFERIDOS #34 — kill-switch sin release, §j.1/§j.2)

**Endpoint** (2026-07-17): `GET /config` en el Worker, PÚBLICO (sin auth/attest, sin bindings D1/KV —
un kill-switch no puede caerse por dependencias). Shape v1:

```json
{"v":1,"flags":{"cloudModeRolloutPercent":0,"cloudOnboardingChoiceRolloutPercent":0,"groupsBackendRolloutPercent":0}}
```

Percents 0-100 por flag (decisión owner: escalón gradual §j.2 desde el día 1; 0=OFF, 100=ON).
**Dónde viven los valores:** `gateway/wrangler.toml` `[vars]` (staging=100 los 3; QA no pierde
superficie) y `[env.production.vars]`. **Producción, desde el 2026-07-30 (`0b1283fe`, desplegado):
`cloudModeRolloutPercent` = 100, los otros dos en 0.** El de Modo Nube NO es un valor de prueba: es
lo que exige la decisión de migración opt-in silencioso de 2.1. Patrón ENFORCE: **flip = editar la
var + `npm run deploy:production`** (el script de npm, no `wrangler` a pelo: su `predeploy` sincroniza
el manifest), versionado en git, sin release del cliente. ⚠️ El valor commiteado **no está en
producción hasta que corre el deploy** — git puede decir 100 mientras el Worker sirve 0. Parse
server-side fail-closed (ausente/inválido → 0, clamp [0,100]). `Cache-Control: public, max-age=300`
gobierna el URLCache del CLIENTE (CF no cachea edge sin Cache API; costo trivial a ≤1 req/6h/device).
Verificación: `curl https://yala-gateway-{staging,production}.misty-surf-6866.workers.dev/config`.
Tests: `gateway/test/config.test.ts` (unit, sin red).

**Cliente iOS:** `CloudRemoteConfig.swift` (snapshot en `UserDefaults.standard` bajo
`cloudSync.remoteConfig.*` — sobrevive sign-out por el carve-out `cloudSync.*`; extensiones no lo
leen) + `RemoteFlagDecisionLogic` (pure: bucket FNV-1a estable por instalación [seed UUID persistido
una vez — el golden de vectores fijos protege las cohortes], `bucket < percent`, percent nil →
`absentDefault` [DEV=ON para QA/uitest sin fetch; prod=OFF fail-closed], refresh min-interval 6 h con
futuro=stale). Fetch fire-and-forget en boot (14.56, gateado `isConfigured && !uiTestActive`) + los
`.task` de WelcomeFlowContainer y StorageSettingsView (re-verificación en la puerta). Last-cached-wins
SIN TTL de expiración: todo flujo gateado exige red al ejecutarse. Bajo unit/UI tests los getters
IGNORAN `.standard` (determinismo); `-uitest-reset` limpia snapshot + toggle DEBUG.

**Semántica de kill (ratificada por el owner 2026-07-17): OFF corta solo la ENTRADA.**

| Flag en 0 | Corta | NO corta |
|---|---|---|
| `cloudModeRolloutPercent` | fila Almacenamiento (no-migrados), cards sign-in nube del Welcome (Apple/Google/born-cloud), entrada secundaria M1 | runtime/outbox/pull de un `.cloud` existente; su fila (engaged: `.cloud` persistido ∨ `uiState != .idle`) con resume y REVERSA; secundaria YA activa |
| `cloudOnboardingChoiceRolloutPercent` | card born-cloud del Welcome (exige AMBOS flags) | — |
| `groupsBackendRolloutPercent` | composición `compilado && remoto` de `CloudSyncFlags.groupsBackendEnabled` (hoy compilado=false ⇒ inerte) | — |

Residual ratificado: un usuario nube que REINSTALA bajo el kill no ve la card de sign-in → no re-entra
hasta re-encendido (propósito del kill; datos server-side intactos). ⚠️ **Nota para la sesión de
ENCENDIDO de Grupos** (compilado → true): un kill remoto transitorio congela el canal (outbox
retenido, sin pérdida) y desvía creaciones a CloudKit, pero también cambia el shape de los paths de
teardown que leen el getter (sign-out push-all, borrado GDPR) — decidir entonces si esos paths leen el
compilado directo. Ídem: los tests que quieran la composición REAL deben llamar
`_testResetGroupsBackendEnabledOverride()` primero (el idiom `= true; defer { = false }` deja override).

**QA:** panel DEBUG (CloudSyncDebugView → card "Remote cfg"): snapshot + bucket + efectivos + toggle
"Simular remote OFF" (key `cloudSync.debug.remoteFlagsForceOff`, solo DEV) + botón "Fetch /config
ahora" (force, salta min-interval y URLCache).

## Telemetría propia `POST /metrics` (2026-07-17 — sustituye TelemetryDeck)

**Endpoint** público (sin auth/attest, molde `/config`) → **Workers Analytics Engine** (binding
`METRICS`; dataset `yala_metrics_staging` en staging, `yala_metrics` en prod — **retención AE: 90
días**; series más largas requieren export periódico, diferido D3). Wire v1:

```json
{"v":1,"install":"<sha256(bucketSeed) truncado 16 hex>","app":"2.0.5","events":[
  {"e":"ping"},
  {"e":"register","n":"local","d":"groupsOnly"},
  {"e":"canary","n":"cloudSyncMerkleDivergence","d":"tx_items","x":3}]}
```

Eventos: `ping` (activos/día — el CLIENTE garantiza ≤1/día con guard local `metrics.lastPingDay`,
día UTC), `register` (`n`=`local`|`cloud`; `d`=modo: full/groupsOnly/groupInvite/migration/bornCloud)
y `canary` (los wrappers typed de `MetricsService` — el gate "canarios en cero" del Bloque C se lee
AQUÍ). Validación estricta server-side (whitelist de eventos, `n` regex `[A-Za-z0-9_.-]{1,64}`,
`d`≤128, batch cap 25, body cap 8KB, install hex 16-64) → 400 `yala_bad_input`; binding ausente →
200 `accepted:0` (el cliente NO debe reintentar por config server-side). Mapeo AE por evento:
`blobs [e, n, d, appVersion, install]` · `doubles [x]` · `indexes [install]`.

**Privacidad:** `install` = SHA-256 truncado del `bucketSeed` local (UUID por instalación, carve-out
`cloudSync.*`) — no reversible, no enlazable a cuenta; JAMÁS viaja userID/email/dato financiero.

**Queries de referencia** (dashboard CF → Analytics Engine → SQL). ⚠️ AE **muestrea**: los counts
correctos son `sum(_sample_interval)`, JAMÁS `count()` a secas. Validadas contra el dataset real en
el deploy — ajustar si el SQL de AE difiere:

```sql
-- DAU (el guard client-side once-per-day hace que esto ≈ usuarios activos/día):
SELECT toStartOfInterval(timestamp, INTERVAL '1' DAY) AS day, sum(_sample_interval) AS dau
FROM yala_metrics WHERE blob1 = 'ping' GROUP BY day ORDER BY day DESC;

-- Registros/día por tipo (blob2 = local|cloud, blob3 = modo):
SELECT toStartOfInterval(timestamp, INTERVAL '1' DAY) AS day, blob2 AS kind, sum(_sample_interval) AS n
FROM yala_metrics WHERE blob1 = 'register' GROUP BY day, kind ORDER BY day DESC;

-- Canarios (GATE DE ENCENDIDO: cero filas = verde). blob4 = versión de app que lo emitió:
SELECT blob2 AS canary, blob3 AS detail, blob4 AS app, sum(_sample_interval) AS n
FROM yala_metrics WHERE blob1 = 'canary' GROUP BY canary, detail, app ORDER BY n DESC;

-- Tamaño REAL de la flota. `install` es por INSTALACIÓN, así que en dogfooding sobreestima
-- muchísimo (reinstalar cuenta como device nuevo): calibra con `register`, no con installs.
SELECT blob1 AS event, count(DISTINCT blob5) AS devices, sum(_sample_interval) AS n,
       min(timestamp) AS primero, max(timestamp) AS ultimo
FROM yala_metrics GROUP BY event ORDER BY n DESC;

-- Barredor de huérfanas puenteadas (A2 de la Fase 3). El detail de `Deferred` desglosa por
-- veredicto: solo `cloudKitChannelIdle` y `cloudKitZoneFetchFailed` son del brazo CloudKit.
SELECT blob2 AS canary, blob3 AS detail, count(DISTINCT blob5) AS devices,
       sum(_sample_interval) AS n, max(timestamp) AS ultimo
FROM yala_metrics
WHERE blob1 = 'canary'
  AND (blob2 = 'bridgedTxOrphanSweepDeferred' OR blob2 = 'bridgedTxOrphansRepaired')
GROUP BY canary, detail ORDER BY n DESC;
```

**Sin navegador:** el dashboard exige loguearse con **`admin@yala-app.pe`** — la cuenta personal
`Jur211296@gmail.com` da «Unauthorized to access requested resource», que engaña porque parece un permiso
que falta y es OTRA cuenta (`npx wrangler whoami` lo resuelve en un comando). Para consultar por API hay un
token de solo-lectura (scope único *Account Analytics Read*, caduca 2027-08-05) en
`~/Secrets/yala-cloudflare/analytics-read.token`:

```bash
T=$(cat ~/Secrets/yala-cloudflare/analytics-read.token)
curl -s -X POST "https://api.cloudflare.com/client/v4/accounts/86c270a7776be98639700bd5959b303b/analytics_engine/sql" \
  -H "Authorization: Bearer $T" --data-binary "<SQL> FORMAT JSON"
```

⚠️ **El punto ciego del barredor, medido el 2026-08-04: «el gate lo frenó» y «no había candidatas» son
INDISTINGUIBLES aquí, los dos son silencio.** `OrphanedBridgedTxSweeper.sweep` está detrás de dos gates
asíncronos (`awaitPersonalStoreReady` y `awaitGroupsChannelEvidence`, `AppBootstrapper.swift:428-438`) y si
el segundo se rinde a los 60 s el barredor **no llega a correr** ⇒ no emite nada: su único rastro es un
`SaveBreadcrumb`, que va a Console.app y **no** a Analytics Engine. Y el canario positivo
(`bridgedTxOrphansRepaired`) sale detrás de un `guard !outcome.isEmpty` ⇒ un barrido que corre y encuentra
todo limpio también calla. ⇒ **el silencio NUNCA cierra una pregunta sobre este subsistema; solo la señal
positiva decide.** Y el sesgo es adverso: para emitir, un device necesita al menos una zona FRESCA además de
las paradas, así que el perfil más afectado —solo grupos CloudKit legacy con el canal quieto— es justo el que
no reporta.

### Canarios del propio gateway (2026-10-25, card `9f9u`)

Hasta ese día los canarios del gateway eran `console.log` y solo existían con `wrangler tail` abierto: si los avisos de
Grupos dejaban de llegar, nadie se enteraba. Ahora `gateway/src/serverCanary.ts` los escribe en el **mismo dataset**, con
la forma de arriba y **`blob4 = 'gateway'`** (la app pone ahí su versión, así que no se mezclan). El detalle nunca
lleva tokens ni nada del usuario. La lista es cerrada (`SERVER_CANARIES`) y `gateway/test/serverCanary.unit.test.ts`
exige que cada nombre salga aquí:

| Canario | Cuándo | `blob3` / `double1` |
|---|---|---|
| `groupFanoutDelivered` | una fila por fan-out con tokens | `double1` = avisos entregados |
| `groupApnsSendFailed` | APNs no entregó por algo que no es un token muerto | `status/reason` |
| `groupPushTokenPruned` | token muerto (`BadDeviceToken`/`Unregistered`), podado | motivo |
| `groupPushTokenPruneFailed` | el podado falló | estado HTTP |
| `groupFanoutTokensRpcFailed` | la RPC de tokens respondió no-2xx | `rpc/status` |
| `groupFanoutApnsNotConfigured` | fan-out sin `APNS_KEY_ID`/`APNS_AUTH_KEY` | — |
| `groupFanoutPushRoleMissing` | fan-out sin `PUSH_ROLE_JWT` | — |
| `pushTokenRegisterFailed` | `POST /push/register` falló contra PostgREST | estado HTTP |
| `groupSyncCoherenceGroupPartial` | delta de Grupos con una unidad de coherencia a medias | entidad |
| `cloudSyncCoherenceGroupPartial` | delta personal con una unidad de coherencia a medias | entidad |
| `cloudSyncPushNonFiniteNumber` | delta personal con un NaN o un infinito en dinero o tasa, rechazado con 422 (lote L23) | entidad |
| `groupSyncPushNonFiniteNumber` | lo mismo en un delta de Grupos | entidad |
| `webGroupsWriteLimited` | Yala web (staging): una escritura en Grupos topó con el límite por cuenta | — |
| `webGroupsWriteRejected` | Yala web (staging): PostgREST rechazó una escritura en Grupos | `entidad/status` o `invite/status` |
| `webGroupsWritten` | Yala web (staging): salió una escritura en Grupos | `expense`, `settlement:confirmed`, `settlement:pending`, `invite` |
| `bankMailPushDelivered` | aviso del banco (2.3): un movimiento leído de un correo entró en la cola | `double1` = avisos entregados |
| `bankMailApnsNotConfigured` | aviso del banco sin `APNS_KEY_ID`/`APNS_AUTH_KEY` | — |
| `bankMailNoTokens` | la cuenta no tiene ningún token reflejado en el KV | — |
| `bankMailTokensUnreadable` | los tokens de la cuenta no se dejaron leer del KV | — |
| `bankMailPushTokenPruned` | token muerto del aviso del banco, borrado del KV | motivo |
| `bankMailApnsSendFailed` | APNs no entregó el aviso del banco por algo que no es un token muerto | `status/reason` |

```sql
-- ¿Están llegando los avisos de Grupos? Entregados frente a fallos, por día.
SELECT toStartOfInterval(timestamp, INTERVAL '1' DAY) AS day, blob2 AS canary,
       sum(_sample_interval * double1) AS n
FROM yala_metrics
WHERE blob1 = 'canary' AND blob4 = 'gateway'
GROUP BY day, canary ORDER BY day DESC, n DESC;
```

**Lo que esto NO ve:** con el permiso de notificaciones apagado APNs responde 200 y el aviso cuenta como entregado.
Eso solo se distingue guardando `authorization_status` al registrar el token (ticket
`push-token-does-not-record-the-notification-permission`). **Hasta que se despliegue el Worker con este cambio, la
serie está vacía**: el silencio no dice nada antes de esa fecha.

### `use` y los eventos de uso del servidor (2026-11-06, telemetría propia · construcción)

Decisiones de Jürgen del 6-nov (propuesta en `docs/telemetria/propuesta-2026-11.md`). Las lee el cron del panel
(`panel/`), que resume cada día en su propia D1; no hacen falta para el gate de canarios.

- **`use`** (de la app): «usó esta función», `n` = slug de la función, **como mucho uno al día por función** (guard
  del cliente, día UTC, como el del ping). El gateway exige `n`. `blob4` = versión, `blob5` = install, como el resto.
  **Excepción, desde el 2026-11-13 (card del usuario nuevo después del alta):** los `alta.reabrir.*` y `primeros.*`
  salen **una vez por instalación**, y los `primeros.*` solo de instalaciones que cerraron el alta con la versión que
  los manda. Lista, cuándo sale cada uno y cómo se cruzan: `docs/telemetria/eventos-usuario-nuevo.md`. El gateway no
  cambia: son `use` con otro `n`.
- **`e = "server"`** (del gateway, `gateway/src/serverEvent.ts`): hechos normales que solo ve el servidor, con
  `blob4 = blob5 = 'gateway'`. No son canarios (`e = 'canary'`): no se miran «en cero». Lista cerrada
  (`SERVER_EVENTS`); `gateway/test/serverEvent.unit.test.ts` exige que cada nombre salga aquí:

| Evento | Cuándo | `blob3` |
|---|---|---|
| `appstoreNotification` | aviso de App Store Server Notifications V2 con firma válida y de NUESTRO bundle | `<notificationType>\|<subtype o ->\|<trial\|paid\|->\|<Production\|Sandbox>` |
| `aiQuotaExhausted` | una petición de IA gastó la ÚLTIMA unidad de su cupo (una vez por persona y cupo; una devolución por fallo del proveedor puede hacer que salga dos veces) | `<free\|pro>\|<daily\|trial>\|<categoría>` |

⚠️ **Orden de deploy:** un evento fuera de la lista del gateway tumba el LOTE ENTERO (400) y el cliente lo descarta
con los canarios que viajaran en él. El gateway con `use` va a producción ANTES que cualquier build que lo mande.

```sql
-- Funciones usadas: personas distintas por función en los últimos 7 días.
SELECT blob2 AS funcion, count(DISTINCT blob5) AS personas
FROM yala_metrics WHERE blob1 = 'use' AND timestamp > NOW() - INTERVAL '7' DAY
GROUP BY funcion ORDER BY personas DESC;

-- Avisos de Apple por tipo (pruebas, compras, renovaciones, bajas).
SELECT blob3 AS aviso, sum(_sample_interval) AS n
FROM yala_metrics WHERE blob1 = 'server' AND blob2 = 'appstoreNotification'
GROUP BY aviso ORDER BY n DESC;
```

Residuales documentados: evento retenido en el spool offline del cliente se estampa el día del ENVÍO
(distorsión solo offline multi-día); sin rate-limit por IP (D2 — validación estricta + AE barato);
alerting = consulta manual del dashboard (D5, paridad con lo que había). Tests:
`gateway/test/metrics.test.ts` (unit, sin red). Cliente iOS: `Yala/Services/Metrics/`.

## Vaciar (wipe masivo por filas) — caracterización del drain en `.cloud`

**Contexto (Vaciar v2, §3.3.1 punto 6 / D2).** "Vaciar mis datos" (`DataWipeService.wipeAllUserData`) borra
el corpus personal por FILAS con el store montado. Los dos modos difieren en cómo se propaga ese borrado, y
son MECANISMOS DISTINTOS — no confundirlos:

- **`.icloud` (VIVO hoy):** el mirror de `NSPersistentCloudKitContainer` está montado → el replay de la
  History EXPORTA los deletes a iCloud (invariante (a), usado A FAVOR: el copy declara "también se borra de
  iCloud"). No pasa por el outbox/drain del Modo Nube.
- **`.cloud` ([FLAG]):** el mirror está OFF; el motor del Modo Nube captura los deletes de la History y los
  drena al **outbox como TOMBSTONES** hacia el backend. **Este es el path que caracteriza el test** — el
  substrato del residual multi-device (`multiDeviceResidual`, D9).

**Resultado de la caracterización** (`YalaTests/CloudSync/WipeMassRowsCloudDrainTests.swift`, container
ON-DISK 3 stores): el drain emite **exactamente 1 tombstone por fila personal sync-eligible** que existía al
vaciar, cada uno con su `syncID` preservado. El volumen del outbox es, por tanto, **~1:1 con el tamaño del
corpus** (un vaciado de N filas sync-eligibles ≈ N tombstones). No hay amplificación oculta: los clears de
relaciones del wipe (`setTags`, `budget.setFilters`) emiten `upsert`, no tombstone; el conteo estricto se
hace sobre `opRaw == tombstone`.

**Load-bearing (no simplificar):** el test hace `seed → save → DRAIN → wipe → drain`. El `drainOnce`
INTERMEDIO es obligatorio: sin él, los deletes salen SIN `syncID` asignado → *identity gap*, NO tombstone
(ver `CloudSyncEngineTests` `drain_deleteWithoutSyncID_recordsIdentityGap_noRow`). En producción el device
`.cloud` drena periódicamente, así que el syncID ya está asignado cuando se borra.

**Caveats del test:** protege `UserDefaults.standard` con snapshot/restore del `persistentDomain` en `defer`
(molde `DataWipePreservesGroupsTests`) porque `wipeAllUserData` resetea prefs + singletons
(`AppRouter`/`ProTourManager`/`SetupChecklistManager`); ese snapshot cubre SOLO `.standard` (no App
Group/TipKit/singletons) — tolerable en `.serialized`. Corre con `broadcastSignal: false` (no toca el iCloud KV).

**Veredicto (gate de QA, NO bloqueante):** el volumen 1:1 es proporcional al corpus y pasa por el drain
normal (coalescing/retry del motor) — **sin patología detectada** en la caracterización. Si en device real
con un corpus grande (10k+ filas) el drain de tombstones resultara costoso (latencia/lease), es un **proyecto
aparte** (dimensionar el drain masivo), no un fix de este chip — cruza con §5.2.2 del estudio
`MODO-NUBE-GESTION-DATOS-UX` (no está en el repo) y con el residual D9. No caracterizado aún: interacción con el gate de
quiescencia bajo un import concurrente.

## Addendum 2026-07-28 — `migrate_group` queda INERTE (Fase 1 de simplificación de Grupos)

`POST /groups/rpc/migrate_group` pasa a devolver **404 por diseño** — retirado de `PARAM_ALLOWLIST` en
`gateway/src/groups/rpc.ts`, el gateway corta antes de tocar PostgREST — **efectivo al desplegar** el Worker
(pendiente del owner: `deploy:staging` → `deploy:production`). La función `public.migrate_group` **sigue
existiendo a propósito** en ambos envs: NO se dropea, y el §4 del DDL, los «33/33» y los md5 de arriba siguen
siendo verdad. Sus goldens G6 se retiraron con la Fase 1; el fixture de G10 nº2 se re-sembró sin ella.

## g14_01 — presupuesto de grupo: UN límite por grupo (2026-09-07)

**Aplicada en PRODUCCIÓN** el 2026-09-07. **Pendiente en staging**, que arrastra ya TRES: g13_04,
g13_05 y ésta. El bloqueo es el mismo desde el 4-sep — no hay credencial de DDL de staging (el conector
MCP solo lista producción, `~/Secrets/yala-supabase-test/` trae usuarios y llave de cifrado, no admin).
Se cierran aplicando los tres `.sql` en orden.

Qué añade: `split_groups.budget_limit_amount`, columna **† cifrada** (`bytea`, pgcrypto, patrón G7)
con el tope de gasto del grupo, expresado en su `currency_code` ya existente. Toca dos RPCs:
`apply_group_delta` (la columna entra en la lista de †, y la normalización de escala deja de estar atada
al nombre literal `'amount'`) y `groups_pull_rows_split_groups` (la sirve descifrada, al final del
`returns table`).

**md5 nuevos** (`md5(pg_get_functiondef(…))`, el mismo baremo que la tabla de paridad de arriba, que ya
está actualizada):

```
--   apply_group_delta                    61c38595cdd8b7b0ab043437f49a7f2c
--   groups_pull_rows_split_groups        2cac864c6b67ab6da941601e8e53cf2c
```

**Lo que hay que saber antes de aplicarla en staging:**

1. **El orden importa y está corregido en el fichero**: la función va ANTES que la columna. Con la
   columna creada y la función vieja, un push de `budget_limit_amount` la mete por
   `jsonb_populate_record` en una columna `bytea`, y `byteain` en formato escape acepta texto arbitrario
   **sin error** ⇒ el importe queda EN CLARO dentro de la columna cifrada, `yala_try_decrypt` falla
   después y el presupuesto desaparece para todo el grupo. Con el orden correcto, el estado intermedio
   falla ruidoso (`42703`). En producción se aplicó con el orden inverso y salió bien; el fichero se
   reordenó al detectarlo, y el estado de llegada es idéntico (verificado por md5).
2. **`g7_02_encrypt_groups_cutover.sql` sigue en el repo y recrea `apply_group_delta` con
   `array['name']`.** Re-aplicarlo sobre un esquema post-G14 reabre esa puerta sin ningún aviso.
3. **La migración es auto-verificada**: comprueba el md5 de partida y el de llegada, y aborta la
   transacción entera si no cuadran. No es idempotente a propósito — una segunda pasada aborta con el
   md5 de llegada en el mensaje.
4. **El manifest sube a `canon_version: c2`**, y eso es coordinación de despliegue, no SQL: ver la nota
   del PR. Un cliente con el contrato viejo hablando con un gateway nuevo **salta** la verificación
   Merkle (guard de canon) en vez de reportar una divergencia falsa en todos sus grupos.

## g15_01 — el tipo de cuenta: `complete` o `groups_only` (2026-09-10)

**Aplicada en STAGING y en PRODUCCIÓN el 2026-09-10, en ese orden.** Fichero:
`qa/cloud/g15_01_account_kind.sql`. Ticket: `backend-account-kind-complete-or-groups-only` ·
ADR 2026-09-09 «Sesiones — dos ejes» §11.

**Y con esto se cierra el bloqueo que arrastraban g13_04, g13_05 y g14_01**: la premisa de que «no hay
credencial de DDL de staging» **era falsa el 2026-09-10** — el conector MCP lista staging
(`fostjbbwstyuunmmefuk`) y su `execute_sql` entra como `postgres`. Lo que cambió de lado es producción,
que ahora responde de solo lectura por `execute_sql` **pero sigue aceptando DDL y DML por
`apply_migration`** (verificado con control positivo: crear schema + tabla + fila, leerlos y borrarlos).
⇒ el mapa de acceso **se mide al empezar cada sesión**, no se hereda de un documento.

Qué añade: `profiles.kind` (`text not null default 'groups_only'`, check de dominio) + el trigger
`profiles_kind_guard` + `claim_account` con `p_kind` + la degradación dentro de `reverse_complete`.

**md5 nuevos** (`md5(prosrc)`, **idénticos en staging y producción — paridad byte a byte verificada**):

```
--   claim_account(text,text,boolean,text)   8668a13c3d452fd5f192a192dd415bbd
--   migration_progress(text,text)           6afd2433191c15f7fdb90984636a2f7c
--   tg_profiles_kind_guard()                06fc964c8bb5490d964788bfaa16bf38
```

Los de partida, que la migración exige y que también eran idénticos en ambos entornos:
`claim_account` `41cad9ea61307687981cd9e9f8e99640` · `migration_progress`
`cfb6e415d0f731639709e8cbd0cfeaf9`.

**Cuatro cosas que hay que saber antes de tocarla:**

1. **`claim_account` cambió de FIRMA, así que hay `drop function`.** `create or replace` con otra lista
   de parámetros crea una SOBRECARGA, no reemplaza — y con las dos vivas, una llamada de PostgREST con
   3 argumentos nombrados casa con ambas y devuelve **PGRST203**: el claim entero caído. La migración
   dropea la de 3 args, re-otorga los cinco grants y **verifica que solo queda una firma**.
2. **El guard de `kind` es un token de transacción, no un `'on'`.** `set_config(..., is_local => false)`
   dejaría el GUC pegado al backend del pool de PostgREST y la siguiente petición —de cualquier
   usuario— heredaría el guard abierto, sin que ningún test lo notara. Con `txid_current()`, un GUC
   filtrado a otra transacción queda inerte por construcción.
3. **NO exime a `postgres`, y se intentó.** Con `if session_user = 'postgres' then return new` el guard
   quedaba ABIERTO en el único banco de pruebas que hay: `set local role authenticated` cambia
   `current_user` pero **no** `session_user`, así que desde una conexión de administrador —que es como
   se aplican y se prueban las migraciones— pasaban los cuatro controles negativos. Para reparar `kind`
   a mano, abre el guard con un `set_config` como hace el backfill, o desactiva el trigger.
4. **El backfill corre SOLO en la aplicación que crea la columna.** No es un reconciliador, y tratarlo
   como tal hace daño: medido en staging el 2026-09-10, el usuario B de los goldens quedó
   `kind='groups_only'` con `reverted_at` NULO —`reverse_complete` lo degradó y un `reverse_claim`
   posterior reseteó `reverted_at` (§h.6) sin tocar `kind`—, y la fórmula del backfill lee ese estado
   como `complete`. Re-aplicarla sin el guard le habría devuelto lo personal a la nube deshaciendo una
   degradación legítima, en silencio. **`kind` es la verdad; la fórmula solo la inicializa.**

**Verificación por el wire** (`gateway/test/account.goldens.test.ts`, goldens 28-32, staging real): el
ciclo entero —no existe → alta de grupos → promoción— más el **control negativo del trigger**: el dueño
hace `PATCH /rest/v1/profiles {"kind":"complete"}` con su propio JWT y recibe ≥400. Ese golden es el que
sostiene «escribible solo por RPC»; sin él, la columna sería auto-servible y el ticket no valdría nada.

**El fixture de la cuenta `groups_only` es el usuario C** (`i5-user-c@test.yala`, credenciales en
`~/Secrets/yala-supabase-test/test-users.env`), creado el 2026-09-10 porque los cinco perfiles de
staging eran `complete` y ninguno se puede degradar para fabricar el caso. Nace SIN fila en `profiles`,
así que recorre el ciclo entero por el wire. El alta por `/auth/v1/signup` **no funciona** en staging
(«Email address is invalid», con TLD real y sin él): se creó por SQL, como A y B, y hubo que rellenar
a `''` las cuatro columnas de token que GoTrue no tolera en NULL (`confirmation_token`,
`recovery_token`, `email_change`, `email_change_token_new`) o el login devuelve **500 «Database error
querying schema»**. El golden 28 hace `ctx.skip()` si `profiles[subC]` ya existe; para re-armarlo:

```sql
delete from public.profiles where id = (select id from auth.users where email='i5-user-c@test.yala');
```

## g31_01 — volver a pasar a la nube con la cuenta que volvió a iCloud (2026-11-16)

**APLICADA EN STAGING Y EN PRODUCCIÓN el 2026-11-16**, en ese orden; Producción con el visto bueno de Jürgen (19:08, Lima)
(encargo `2026-11-16-nube-bugs-media-2-3`, opción A: reemplazar la copia congelada). En Producción: `probe` antes (8/8, md5
intacto), `apply` (el §3 corrió dentro), llegada `122f05d7…` igual que staging, grants a anon/authenticated/service_role y
ninguna función de trabajo; PostgREST sigue resolviendo los claims de 4 y de 2 argumentos (medido por el wire en staging,
mismo PostgREST). Gateway de Producción desplegado después desde la rama del encargo: versión `37d6972b-9636-4b4a-b40b-beb31b2ad776`
(la anterior, para volver atrás: `wrangler rollback 5d52cb6a-458c-4841-a008-3f080aa6d153 --env production`). Tras el
despliegue: `/config` 200 con los manifests 6 y 3, `/account/claim` y `/account/exists` sin sesión 401, sin errores en el tail. Ficheros: `g31_01_claim_recutover_after_return_to_icloud.sql`,
marcha atrás `g31_01_rollback.sql` (vuelve al cuerpo de g16_04 desde `fixtures/claim_account.g16_04.functiondef.sql`),
conductor `g31_01-remote.sh <staging|production> <state|probe|apply|rollback>` (corre en la Mini: usa el PAT de gestión).

Qué cambia: `claim_account` gana `p_recutover boolean default false` (la firma pasa de 4 a 5 argumentos). Con él y
`p_migration` sobre una cuenta `groups_only` con `reverted_at` y sin ida ni vuelta en curso: el perfil vuelve a `complete`,
sin congelar, sin `migrated_at` ni `personal_adopted_at`, con este dispositivo de líder y la migración en curso; las filas
vivas de las 16 tablas personales quedan BORRADAS con `deleted_hlc` = HLC de la fila con el nodo al máximo; contesta
`created` con `recutover: true` y `retired_rows`. Sin `p_recutover`, nada cambia.

**md5** (`md5(prosrc)`): partida `354237247d7c366596f1c2f43f78e802` (g16_04, igual en los dos entornos) · llegada
`122f05d743968e7b29c4eda06b7ec21c` **en los dos entornos**.

**Banco** (§3, corre en cada aplicación y en `probe`, que lo deshace todo con un RAISE final): 8 escenarios —el re-cutover
con `postgres` y con `authenticated` (RLS de las 16 tablas), sin `recutover`, sin migración, pidiendo `groups_only`, con
otra vuelta en curso, sobre una cuenta completa y sobre una de grupos—, más la subida que reinstala la fila retirada.
Mutantes: sin el borrado (cae T), sin exigir `p_recutover` (cae L: la bienvenida de un teléfono nuevo vaciaría la copia),
con otro HLC de borrado (cae H), sin poner `migrated_at` a null (cae K). Sobrevive quitar `not v_reverse` de la rama: la
comprobación del UPDATE lo repite (cinturón).

**De punta a punta en staging (iPhone 14, Yala Dev, 2026-11-16)**: iCloud → «Pasar a tu cuenta de Yala» (cuenta nueva) →
«Volver a tu iCloud» → 2.361 registros nuevos en iCloud → «Pasar a tu cuenta de Yala» con la MISMA cuenta: el claim
contestó `created`, la cuenta quedó `complete` y descongelada, los 9 movimientos de la copia congelada quedaron borrados
(con el HLC de nodo al máximo) y no volvieron, y la ida subió y verificó los 2.361.

**El orden: g31_01 → Worker (`p_recutover` solo con `recutover: true`) → app.** Los Worker de staging y de Producción ya lo llevan. Un Worker
sin el cambio nunca manda `p_recutover`, así que la base nueva no rompe nada; la base vieja con un Worker nuevo tampoco, porque
el Worker solo añade la clave cuando la pide la app.

## g22_01 — `set_member_role`: hacer o quitar administrador en un grupo de la nube (2026-10-21)

**PREPARADA, NO APLICADA en ningún entorno** (los pasos, en `docs/RUNBOOK-staging-ddl.md`; ticket
`groups-set-member-role-deploy`, de Jürgen). Fichero: `qa/cloud/g22_01_set_member_role.sql`; marcha atrás
`qa/cloud/g22_01_rollback.sql`; banco local `bash qa/cloud/g22_01-local-test.sh`. Lote decidido UX 2.2 · L19-3, decisión
B de Jürgen. Pasó por una review adversarial de servidor, cuyos hallazgos ya están dentro.

**§1 · `set_member_role(p_group_id, p_member_key, p_role) returns jsonb`, nuevo.** SECURITY DEFINER con
`search_path = public`, molde de `remove_member`. Lo llama un admin ACTIVO (`is_group_admin`) sobre un miembro ACTIVO del
grupo; `p_role ∈ {admin, member}`. Rechaza con constantes P0001: `yala_not_authorized`, `yala_bad_input`,
`yala_member_not_found`, `yala_cannot_change_owner_role` (al creador, comparado por `user_id` como `remove_member`, no se
le quita el admin), `yala_member_not_eligible` (un hueco sin reclamar, `user_id` nulo, no puede ser admin) y
`yala_last_admin` (tiene que quedar otro admin activo CON CUENTA: los huecos admin de un grupo migrado no cuentan). Pedir
el rol que ya tiene es un no-op con `changed: false`. Escribe `role`, `hlc = server_hlc()`, `updated_at` y
`field_hlcs.membership` (la unidad en la que ya escribe el rol `transfer_group_ownership`). Sin columnas † (fuera de
`RPC_NEEDS_ENC_KEY`) y sin push.

**§2 · `remove_member` y `leave_group`, redefinidas.** Sobre su cuerpo del DDL (§2 de `supabase-groups-staging.ddl`;
ninguna migración de esta carpeta las había tocado), con el cambio mínimo: las dos escriben además `role = 'member'`.
Hasta aquí un admin expulsado o que se iba conservaba `role = 'admin'`, y como la re-entrada (`join_group`, también el
rebind legacy) deja `pendingApproval` sin tocar el rol, al aprobarlo volvía a ser admin sin que nadie lo decidiera. La
fila del creador nunca llega a esa escritura (`yala_cannot_remove_owner`, `yala_owner_cannot_leave`). `remove_member`
toma además el mismo candado que `set_member_role` y vuelve a mirar que quien llama sigue siendo admin.

**La guarda**: antes de redefinir, el `md5(prosrc)` de cada una tiene que ser el del cuerpo del DDL (`remove_member`
`e716f203c405437c95c82e47deae61b5`, `leave_group` `a4bbcff1bca1ac1cec09f372d577d1cc`) o el de g22_01 (`efce7084…` y
`f4820b99…`, re-aplicar). Si no, aborta sin tocar nada; el rollback lleva la gemela. **Los md5 de partida salen del DDL
cargado en el banco, no de una lectura de staging o producción**: si el cuerpo vivo difiere del molde aunque sea en un
espacio (lo que le pasó a g17_01), la guarda aborta, y por eso el runbook los mide antes.

**El candado**: una sola sentencia bloquea (`for update`, ordenada por `member_key`) las filas de los admins activos
del grupo Y la del objetivo, y la regla del admin se mira otra vez después. Dos admins que se quitan el admin el uno al
otro a la vez: el segundo espera y sale con `yala_not_authorized`. Que no haya ciclo depende de que cada llamada pida
todas sus filas de `group_members` en esa única sentencia; es un razonamiento sobre el código, no una medición.

**El banco** levanta un Postgres 17 desechable con el DDL real de Grupos entero (g22_01 no se teje en
`supabase-groups-staging.ddl` hasta que esté aplicada: ese molde describe solo lo aplicado) y llama a los RPC como
PostgREST, con `role authenticated` y el `sub` en los claims. 80 comprobaciones: cada regla con su control, la guarda en
los dos sentidos, idempotencia sin escritura, la forma exacta de la respuesta, grants, las dos carreras, salir/expulsar/
re-entrar (`join_group` y `approve_member` reales) y la marcha atrás. Y ocho mutantes, cada uno cazado por SU caso: sin
la regla del creador, sin la del hueco, sin la del último admin, la del último admin contando huecos, sin cada uno de
los dos candados y sin cada uno de los dos resets de rol. Una trampa que el banco ya se sabe: un `select … where false`
alrededor del `set_config` de los claims no lo evalúa y la llamada sale sin sesión; con eso los mutantes «morían» por el
mismo rojo de todo.

**Residuales** (también en el ticket): la carrera con `transfer_group_ownership` / `groups_forget_user` (eligen al
heredero sin candado; si a la vez se le quita el admin, el grupo puede quedar con un creador que no es admin); las filas
que salieron siendo admin ANTES de g22_01 conservan el rol (sin backfill); `leave_group` no mira si quedan admins; y en el
teléfono de otro admin la app ofrece quitarle el admin al creador (el servidor lo rechaza).

**El orden: g22_01 → Worker con `set_member_role` en la allowlist → app.** Al revés no se escribe nada: sin DDL, el
gateway devuelve 502 `yala_unavailable`; sin Worker, 404 `unknown rpc`; la app enseña en los dos el error genérico. El
§2 no depende del orden: no cambia la forma de ninguna respuesta.

## g30_01 — el autor de un gasto editado desde un teléfono que no lo conoce (2026-11-03)

**Estado:** **APLICADA en staging y en producción el 2026-11-03** (`g30_01-remote.sh … state`: trigger
`expense_author_from_v2_clients` en `split_expenses`, función md5 `52ff05a7e07092ca9422143d3ce863ae`, sin EXECUTE para
`authenticated`; `apply_group_delta` sin cambios, md5 `ae78bce6…` en los dos). Card vx6f. Sin orden de despliegue: ni el
Worker ni la app cambian.

Qué cambia: un teléfono hasta 2.1 no manda `last_edited_by_member_key`, y el servidor conservaba el autor ANTERIOR por LWW
de columna (Ana edita desde 2.1 y los demás recibían «Jürgen actualizó»). El trigger `BEFORE UPDATE` lo pone a NULL cuando
el UPDATE avanza una unidad del formulario (`gmoney`, `expense_description`, `note`, `date`, `paid_by_member_key`,
`split_type`, `subcategory_name`) con un HLC posterior al del autor guardado; con NULL la app cae al pagador, como antes de
g29_01. Compara `field_hlcs`, no valores. «Posterior al autor» y no «sin la unidad del autor»: la app pone el mismo HLC a
todas las unidades de un delta, y dos ediciones 2.2 desordenadas no deben borrar el autor bueno.

Fichero: `qa/cloud/g30_01_expense_author_from_v2_clients.sql`; marcha atrás `qa/cloud/g30_01_rollback.sql`. Banco local
`bash qa/cloud/g30_01-local-test.sh` (24 casos, control sin trigger y 12 mutantes). Se aplica y se mide con
`bash qa/cloud/g30_01-remote.sh <staging|production> <state|apply|rollback>`. Sonda por el Worker real:
`GROUPS_ENC_KEY="$(cat ~/Secrets/yala-groups-enc/staging.key)" bash qa/cloud/g30_01-staging-probe.sh` (5 casos; con el
rollback cae el caso de la edición 2.1). Residual: un gasto que un 2.1 editó entre g29_01 y hoy conserva el autor viejo
hasta su siguiente edición del formulario.

## g29_01 — quién creó o editó un gasto y quién registró una liquidación viajan por el canal (2026-11-02)

**Estado:** **APLICADA en staging y en producción el 2026-11-02**, con el Worker del manifest de Grupos v3 en los dos.
Card xi74. Detalle de despliegue y marcha atrás: `docs/RUNBOOK-staging-ddl.md`, entrada g29_01.

Fichero: `qa/cloud/g29_01_group_change_author.sql`; marcha atrás `qa/cloud/g29_01_rollback.sql`. Se aplica y se mide con
`bash qa/cloud/g29_01-remote.sh <staging|production> <state|apply|rollback>`. Sonda por el Worker real:
`GROUPS_ENC_KEY="$(cat ~/Secrets/yala-groups-enc/staging.key)" bash qa/cloud/g29_01-staging-probe.sh` (12 casos). Además
del autor (casos 0-5), la sonda mide dos cosas del servidor que pidieron las cards m76a y hfhs: el reparto de un saldo
inicial nuevo rechazado se aplica y su tombstone también, pero no el de un saldo vivo (6-8); y en un grupo con la fila
heredada admin sin reclamar, `is_group_admin` no ve admin a quien entró por enlace (9), y sí a quien la reclamó (10). La
fila heredada se siembra por la Management API: `migrate_group` ya no se ofrece a `authenticated`.

## g28_01 — `tx_items.split_lines_raw`: las líneas de tu parte de un gasto de grupo (2026-11-01)

**Estado:** **APLICADA en staging y en producción el 2026-11-01**, con el Worker v6 en los dos (medido con `g28_01-remote.sh … state`: `text`, nullable, grant heredado; `/config` de los dos da `"sync":{"manifestVersion":6,"groupsManifestVersion":2}`). Worker de staging `0d84adaf…` → `925a42da-8047-4150-8293-691e78a4aa03`; producción `36fc05ae…` → `d0737d7a-2964-4463-b70d-e7a10f37cb6f`. La sonda de staging, 15/15.

Fichero: `qa/cloud/g28_01_tx_items_split_lines.sql`; marcha atrás `qa/cloud/g28_01_rollback.sql` (idempotente, solo
sin recetas, bajo lock). Se aplica y se mide con `bash qa/cloud/g28_01-remote.sh <staging|production> <state|apply|rollback>`
(Management API, `~/Secrets/yala-supabase-mgmt/pat`). Card `tablero-grupos-b-1-guardar-las-lineas-de-tu-part-vqhe`.

Qué cambia: una columna `text` nullable en `tx_items` con la receta de tu parte en líneas (`GroupSplitLinesRecipe`;
diseño en `docs/disenos/grupos-tu-parte-en-lineas/README.md`). NULL = sin receta. Sin CHECK: la receta de una versión
posterior se lee sin romper y no se reescribe. Grants heredados (la migración lo comprueba). No toca ningún RPC.

**Quinto `since` del manifest**: `"since": 6` y `manifest_version: 6`, columna `safe` (el puente re-deriva las patas en
cada pasada; una receta que no cuadra es un estado previsto, no una corrupción). Apunte por fila
(`SyncCapability.noteSuppressedSplitLines`, también al vaciarla) y reemisión al subir a v6. Lo fijan `SplitLinesSyncTests`,
`AccountLineSyncTests` (paridad del manifest) y `gateway/test/manifest.capability.test.ts`.

**La ida y vuelta entre dos teléfonos**, contra el Worker desplegado: `bash qa/cloud/g28_01-staging-probe.sh` (usuario
de test A, dos nodos de HLC; 15 casos: v6 sube y baja, v5 no la ve, Merkle v5/v6 en 200, la vuelta del nodo 2, vaciarla
viaja como `null`). Deja en staging un `tx_items` borrado y sin receta.

**El orden: g28_01 → Worker v6 → app.** La app puede salir antes: con un Worker v5 declara v5 y no emite ni hashea la
columna. En iCloud el campo es `CD_TransactionItem.CD_splitLinesRaw` (String), y su deploy a Production es de Jürgen
(`docs/despliegue-cloudkit-2-2.md`).

## g26_01 — `accounts.credit_card_statement_day` y `credit_card_reminder_days_before`: el corte de la tarjeta (2026-10-27)

**Nombre:** se escribió como `g25_01` y se renombró a `g26_01` al rebasar sobre 2.2 (2026-10-30): `g25_01` ya era `groups_forget_user` (`g25_01_forget_user_keeps_an_admin.sql`) y los dos traían un `g25_01_rollback.sql`. **Estado:** la card nmtk dice que se aplicó con el Worker v5 el 2026-10-27; medido el 2026-10-30, `/config` de staging y de producción da `"sync":{"manifestVersion":5,"groupsManifestVersion":2}`. Re-aplicarla es un no-op (salvo el comentario de las columnas, que pasaría a decir g26_01).

Los pasos, en `docs/RUNBOOK-staging-ddl.md`, como g24_01. Fichero:
`qa/cloud/g26_01_credit_card_cycle.sql`; marcha atrás `qa/cloud/g26_01_rollback.sql` (idempotente, solo sin valores,
bajo lock). Card nmtk.

Qué cambia: dos columnas `integer` nullable en `accounts`: el día de corte (1…28, NULL = sin corte) y los días de
antelación del aviso (0, 1, 3, 5). Grants heredados (la migración lo comprueba). No toca ningún RPC.

**Cuarto `since` del manifest**: las dos llevan `"since": 5` y el manifest `manifest_version: 5`, con el mecanismo de
g24_01 (proyección por versión, anuncio y subida con reemisión de lo apuntado,
`SyncCapability.noteSuppressedCreditCardCycle`, las dos columnas juntas). Lo fijan `CreditCardCycleSyncTests` y
`gateway/test/manifest.capability.test.ts`.

**El orden: g26_01 → Worker v5 → app.** El Worker v5 sirve las columnas de la v2 a la v5. La app puede salir antes: con un
Worker v4 declara v4 y no emite ni hashea las columnas. g24_01 va antes (el Worker v5 también pide su columna).

## g24_01 — `favorite_payments.destination_account_ref`: el destino de un favorito de transferencia (2026-10-25)

**PREPARADA, NO APLICADA en ningún entorno** (los pasos, en `docs/RUNBOOK-staging-ddl.md`, como g21_01). Fichero:
`qa/cloud/g24_01_favorite_destination.sql`; marcha atrás `qa/cloud/g24_01_rollback.sql` (idempotente, solo sin destinos,
bajo lock). Card da5d del lote 12.2.

Qué cambia: una columna `uuid` nullable, sin FK, con el `shortcutID` de la cuenta destino de un favorito de transferencia,
como `account_ref`. Grants heredados (la migración lo comprueba). No toca ningún RPC.

**Tercer `since` del manifest**: la columna lleva `"since": 4` y el manifest `manifest_version: 4`, con el mismo mecanismo
de g18_01 y g21_01 (proyección por versión, anuncio y subida con reemisión de lo apuntado,
`SyncCapability.noteSuppressedFavoriteDestination`). Lo fijan `FavoriteDestinationSyncTests` y
`gateway/test/manifest.capability.test.ts`.

**El orden: g24_01 → Worker v4 → app.** El Worker v4 sirve las columnas de la v2, la v3 y la v4. La app puede salir antes:
con un Worker v3 declara v3 y no emite ni hashea la columna.

## g21_01 — `cashflow_lines.amount_changes_raw`: los cambios «desde este mes» del flujo de caja (2026-10-21)

**PREPARADA, NO APLICADA en ningún entorno** (los pasos, en `docs/RUNBOOK-staging-ddl.md`). Fichero:
`qa/cloud/g21_01_cashflow_line_amount_changes.sql`; marcha atrás `qa/cloud/g21_01_rollback.sql` (idempotente, solo sin
cambios, bajo lock). Lote decidido 2.2 · L18-8.

Qué cambia: una columna `text` nullable con los cambios de monto de una línea del plan, `yyyy-MM=monto,…` (lógica en
`Yala/App/Logic/CashFlowAmountChangeLogic.swift`). Hasta aquí «este mes y los siguientes» pasaba la línea a monto fijo y
reescribía también los meses ya cerrados; ahora el monto cambia desde ese mes y los anteriores quedan como estaban.

**Segundo `since` del manifest**: la columna lleva `"since": 3` y el manifest `manifest_version: 3`, con el mismo
mecanismo de g18_01 (proyección por versión, anuncio y subida con reemisión de lo apuntado,
`SyncCapability.noteSuppressedCashFlowAmountChange`). **Lo que cambió en la subida**: desde la v3 la subida se pide al
cruzar CUALQUIER versión (antes solo la de los enlaces) y el «antes» es lo que el teléfono declaró la última vez
(`cloudSync.lastDeclaredLevel`), porque la versión también sube al actualizar la app sin que el Worker cambie (lo cazó la
review). Lo fijan `CashFlowAmountChangeSyncTests` y `gateway/test/manifest.capability.test.ts`.

**El orden: g18_01 → g21_01 → Worker v3 → app.** El Worker v3 sirve las columnas de la v2 y de la v3. Una sola columna
para toda la cadena: dos teléfonos que cambian meses distintos de la misma línea a la vez se pisan por LWW (el mismo trato
que `custom_months_raw`).

## g18_01 — `accounts.parent_account_id`: la tarjeta con varias divisas (2026-10-18)

**Aplicada en STAGING el 2026-10-18; PRODUCCIÓN PENDIENTE (la aplica Jürgen, card «Aplicar en producción el DDL de
parentAccountID de Modo Nube»).** Fichero: `qa/cloud/g18_01_account_parent_account_id.sql`; marcha atrás
`qa/cloud/g18_01_rollback.sql` (solo sin enlaces, bajo lock); sonda `bash qa/cloud/g18_01-staging-probe.sh` (10/10 el
2026-10-18, contra el Worker de staging `af424141`). Ticket `multi-currency-accounts-1-model-and-sync`.

Qué cambia: una columna `uuid` nullable, sin FK, con el `shortcutID` de la cuenta principal cuando la cuenta es una línea
en otra divisa. Grants heredados (los de las tablas personales son de tabla; la migración lo comprueba). No toca ningún
RPC: `apply_delta` escribe con `jsonb_populate_record`.

**Va con el primer `since` del manifest.** La columna es la primera personal añadida después del lanzamiento, y hasta hoy
`v1` —lo que manda todo iOS hasta 2.1— era el set completo. Con la columna en el manifest a secas, el Merkle de `accounts`
de cada teléfono 2.1 habría divergido para siempre (el canon serializa el NULL como `key:null` y la hoja del teléfono no la
lleva). Ahora la columna lleva `"since": 2`, el manifest `manifest_version: 2`, `v1` proyecta sin ella y el Worker anuncia
su versión en `/sync/pull` y `/sync/merkle`. El cliente declara la menor entre la suya y la anunciada
(`Yala/Services/CloudSync/SyncCapability.swift`). Al subir de versión, el teléfono encola los enlaces que cambió
hablando `v1` (y nunca subieron) y re-baja todo desde 0 con la versión nueva (`applyCapabilityUpgradeIfPending`). Lo
fijan `gateway/test/manifest.capability.test.ts` (offline) y la sonda. `/config` publica `sync.manifestVersion` para el
guard de despliegue (`gateway/scripts/check-manifest-not-older.mjs`), que no deja bajar el manifest de un entorno.

**El orden: DDL → Worker → app.** El Worker con `manifest_version: 2` pide la columna en el select del Merkle cuando el
teléfono pide `v2`: desplegado sin la columna, cada verificación de cada teléfono 2.2 da 502 (los 2.1 no lo notan). La app puede salir antes que los dos (sin anuncio
habla `v1` y no emite la columna), pero no el Worker antes que el DDL.

## g17_01 — el claim de la vuelta conserva `reverted_at` en una cuenta que ya volvió (2026-10-09)

**PREPARADA, NO APLICADA en ningún entorno** (la sesión no tenía acceso de escritura; los pasos están en
`docs/RUNBOOK-staging-ddl.md`). Fichero: `qa/cloud/g17_01_reverse_claim_keeps_reverted_at.sql`; marcha atrás
`qa/cloud/g17_01_rollback.sql`; banco local `bash qa/cloud/g17_01-local-test.sh`, que corre contra el cuerpo REAL
(`qa/cloud/fixtures/migration_progress.g15_02.functiondef.sql`, md5 `14fc5e2c…`) y contra una réplica. Ticket
`reverse-exit-on-a-reverted-account-rejects-the-retry`. El primer intento en staging abortó sin tocar nada porque la guarda
buscaba el literal con un espacio y el cuerpo vivo alinea las escrituras; ahora busca por patrón y conserva el espaciado.
md5 nuevo esperado: `776dac35d585393fabeabedf8eafee82`.

Qué cambia: cada `reverted_at = null` de `migration_progress` (el claim fresco y los dos takeovers de `reverse_claim`) pasa
a `reverted_at = case when kind = 'complete' then null else reverted_at end`. En una cuenta `complete` sigue limpiando los
marcadores del run anterior (golden 17); en una `groups_only` —la que ya volvió a iCloud desde otro dispositivo— los
conserva, y con ellos la mitad `reverted_at` del guard de `g15_02`. Así el 2.º dispositivo puede salir de su espera y
reintentar, su re-claim tras una respuesta perdida es idempotente, y un 3.º que pulsa mientras otro sube oye
`other_leader`. **Medido contra la función viva de staging** el 2026-10-09 con el golden 16-ter, antes de aplicar nada: los
tres reciben `not_complete`. Su §1-bis repara además las cuentas que el bug ya atascó (`groups_only` con
`personal_claimed_at` y sin `reverted_at`, un estado que solo deja ese bug). Tras aplicarla, el apartado «Reversa server-side» de arriba deja de ser exacto en «el claim
FRESCO (y todo takeover) resetea `reverse_frozen_at`/`reverted_at`»: `reverted_at` solo en una cuenta `complete`.

## hlc01 — tope a un HLC del futuro, canal personal + Grupos (2026-10-07)

**Aplicada en STAGING y en PRODUCCIÓN el 2026-10-07.** Fichero: `qa/cloud/hlc01_cap_future_hlc.sql`; marcha atrás
`qa/cloud/hlc01_rollback.sql`. Tickets: `personal-clock-ahead-wins-every-conflict-until-real-time-catches-up` y
`groups-clock-ahead-wins-every-conflict-until-real-time-catches-up` (Paso 0 en
`encargos/lanzados/2026-10-07-clock-ahead-wins-every-conflict-server-cap.md`).

Qué cambia: un trigger `BEFORE INSERT OR UPDATE` `cap_future_hlc` en las 22 tablas sincronizadas (17 personales + 5 de
Grupos) guarda todo HLC acotado a «ahora + 60 s». No toca ningún RPC. Verificado tras aplicar: 22 triggers y
`bash qa/cloud/hlc01-cap-staging-probe.sh` 4/4. Banco local sin red: `bash qa/cloud/hlc01-cap-test.sh` (33/33). En los
snapshots: al final de `supabase-staging.ddl` y en `supabase-groups-staging.ddl` §10. El procedimiento completo está en
`docs/RUNBOOK-staging-ddl.md`.

## g16_04 — después del cutover no hay relevo: quien llega entra en la cuenta (2026-09-24)

**Aplicada en STAGING y en PRODUCCIÓN el 2026-09-24**, en ese orden, con `apply_migration` (el cuerpo desde el §0, con el §3
dentro: si un escenario falla, la migración entera se deshace). Fichero: `qa/cloud/g16_04_claim_no_takeover_after_the_cutover.sql`.
Ticket: `claim-grants-a-takeover-after-the-leader-passed-the-cutover` (Paso 0 en su encargo; la decisión «B adopta» es de
Jürgen).

Qué cambia: en la rama «migración en curso de otro dispositivo» de `claim_account`, antes del relevo, si `migrated_at` está
puesto y el lease del líder venció, el claim recibe `existing_stable` con su `profile` y **el líder no cambia**. Con y sin
`migration`; con `migration` estampa `personal_adopted_at` (la regla de g16_02). Hasta hoy el claim con `migration` recibía
`created` y el teléfono volvía a subir su corpus encima de una cuenta ya verificada, y sin `migration` esperaba como
seguidor a un líder que podía no volver. Por qué el líder apuntado es el del cutover: `migrated_at` solo lo estampa
`migration_progress('cutover')` del líder, y con la migración en curso el único otro que cambia de líder es `reverse_claim`,
que la cierra. Sin cambio: el lease vigente (`claiming_in_progress`), el latido nulo (nunca vence), el relevo antes del
cutover y el `reverse_claim` sobre una ida abandonada. La firma tampoco: sin `drop`, sin grants, **sin deploy del Worker**.

**md5 de `claim_account`**: partida `c96106b7f3b043e5a26f68ff971c2123` (g16_03) · llegada
`354237247d7c366596f1c2f43f78e802` **en los dos entornos** — el §2 aborta si sale otro.

**Verificación antes de aplicar** — banco transaccional contra el motor de producción, cerrado con una excepción (cero
rastro: md5, usuarios sintéticos e historial comprobados después). El §3 son los 14 escenarios de g16_03, ahora también
con el líder, el sello, el `profile` y la fila después como salida, y 10 nuevos (el 19, `groups_only`, es de control: sale
antes de la rama):

```
escenario                    1234567890 1234567890 1234
LIVE (control negativo)      .......... ....LLLL.. ....   ← 15-18: el relevo tras el cutover (con y sin migration)
NEW                          .......... .......... ....
M1 sin mirar el lease        .......... .........L LL..
M2 sin mirar migrated_at     ...LLLL... L......... ...L
M3 sin el sello              .......... ....SSS... ....
M4 sella sin migration       .......... .......S.. ....
M5 cambia de líder           .......... ....DDDD.. ....
M6 sin profile               .......... ....FFFF.. ....
```

`L` = estado · `S` = sello · `D` = líder · `F` = `existing_stable` sin `profile`. Un mutante que quite `v_updated is not
null` no existe a propósito: la rama no lo lleva, porque `null < x` ya es null y el latido nulo no vence (escenario 22).

**La review de lentes amplió el banco a 27** (lease a 59 y a 61 min; el reintento de quien ya entró, con el sello puesto;
y en todos, que un `existing_stable` lleve `kind` y un `profile` fiel a la fila, y que sin `created` no se toquen ni la
migración ni el lease). Corrido contra la función YA aplicada en producción (md5 `35423724…`), con 7 mutantes más:

```
escenario                    1234567890 1234567890 1234567
NEW (vivo)                   .......... .......... .......
M7 exige que no haya sello   .......... .......... ......L
M8 reescribe el sello        .......... .......... ......S
M9 umbral de 5 min           .......... .......... ....L..
M10 profile nulo             .......... ....FFFF.. .....FF
M11 profile con mip false    .......... ....FFFF.. .....FF
M12 refresca el lease        .......... ....MMMM.. .....MM
M13 cierra la migración      .......... ....MMMM.. .....MM
```

`M` = sin `created`, la migración o el lease cambiaron. Lo que el banco no ve, porque corre en serie: la carrera del relevo
con el `cutover` del líder, anterior a g16_04 (`claim-takeover-races-the-leader-cutover-without-cas`).

**Goldens** (`gateway/test/account.goldens.test.ts`): el 9 y el 9-bis heredaban el `migrated_at` del golden 6 y fijaban el
relevo después del cutover como contrato; ahora ponen `migrated_at: null` (el relevo legítimo antes del cutover). El 3
heredaba de la corrida anterior un lease vencido con `migrated_at`: ahora fija un lease vigente, que es lo que prueba.
Nuevos: el 9-ter (con `migration` → `existing_stable`, líder intacto, sello; el propio líder sigue recibiendo `created`) y
el 9-quater (sin `migration` → `existing_stable` sin sello; con el lease vigente → `claiming_in_progress`). **Corridos contra
staging el 2026-09-24, tras aplicar g16_04:** 33/34 dos veces, con 3 `skipped` de siempre (1, 2 y 28 necesitan la fila
borrada). El único rojo es el 20, el timeout que ya lleva `account-goldens-freeze-read-test-times-out`.

**En el cliente no cambia nada**: `existing_stable` ya lleva al adopt por las tres puertas —el poll del seguidor
(`leaderCompleted`), `driveClaim` con `adoptIfExisting` y el alta del Welcome (`routeReturningUser`)—, y ninguna lee
`profile.migration_in_progress`. «Migrar a la nube» lo rechaza con «Esa cuenta ya tiene finanzas personales», como cualquier
cuenta completa. El teléfono que hizo el cutover ya no puede perder el lease ante otra ida: `resolvePostCutoverLease`
(#238) solo verá `existing_stable` en su claim, y sus ramas `created`/`claiming_in_progress` quedan para un servidor sin
g16_04.

## g16_03 — el claim que da el turno dice si la cuenta ya tiene datos personales (2026-09-24)

**Aplicada en STAGING y en PRODUCCIÓN el 2026-09-24**, en ese orden, con `apply_migration` (el cuerpo desde el §0). Fichero:
`qa/cloud/g16_03_claim_reports_personal_writes.sql`. Ticket: `migration-takeover-uploads-without-a-lineage-check` (Paso 0
en su encargo).

Qué cambia: toda respuesta `created` de `claim_account` lleva `has_personal_writes` —hay fila en `sync_seq_counters`, la
señal de g16_01—. Son cinco `return`: alta nueva, promoción de una cuenta de grupos, relevo de un líder callado, re-claim
del mismo líder y la rama g16_01. El cliente de la migración, con `true` (o sin el campo), comprueba en la identidad que
su corpus comparte alguna fila viva con el backend antes de subir; con `false` —la cuenta nueva o solo de grupos— no paga
nada. Va en los cinco y no solo en el relevo porque la respuesta perdida de un relevo se reintenta por la rama del mismo
líder. `existing_stable` y `claiming_in_progress` no cambian. La firma tampoco: sin `drop`, sin grants, **sin deploy del
Worker** (devuelve el JSON del RPC tal cual). Los clientes de hoy ignoran el campo.

**md5 de `claim_account`**: partida `ab0e59d094fe7d7324d3ea79b4861965` (g16_02) · llegada
`c96106b7f3b043e5a26f68ff971c2123` **en los dos entornos** — el §2 aborta si sale otro.

**Verificación antes de aplicar** — banco transaccional contra el motor de producción, cerrado con una excepción (cero
rastro: md5, usuarios sintéticos e historial comprobados después). Los 14 escenarios del §3:

```
LIVE (control negativo)   los 11 `created` salen sin la pista; los 3 de control (existing_stable ×2,
                          claiming_in_progress) sin ella y con su estado — el andamio mide lo que dice
NEW                       14/14
M1 pista siempre false    3 rojos: el relevo con datos (postgres y authenticated) y el re-claim del mismo líder
```

El escenario con el rol `authenticated` es el que dice que la pista no falla abierta por RLS (`seq_select`).

## g16_02 — el reintento de un alta ya no siembra al lado de un teléfono que entró (2026-09-24)

**Aplicada en STAGING y en PRODUCCIÓN el 2026-09-24**, en ese orden, con `apply_migration` (el cuerpo desde el §0; la
cabecera de comentarios va fuera de la función y no cambia el md5). Fichero:
`qa/cloud/g16_02_claim_remembers_another_device_entered.sql`. Ticket:
`claim-replay-can-seed-beside-a-phone-that-adopted-silently` (Paso 0 en su encargo).

Qué cambia: si otro teléfono entra en la cuenta —«Ya tengo cuenta», la tarjeta de Almacenamiento, Grupos o «Soy nuevo
→ nube», que acaban todos en el adopt— mientras el primero tiene su alta a medias por una respuesta perdida, el
«Reintentar» del primero ya no siembra un segundo juego de cuentas y categorías: bloquea, como cualquier segundo
dispositivo.

La ventana, medida en el código: todo adopt pasa por `POST /account/claim` antes de terminar (`performClaim`,
`migration: true`, 22 % de la barra), pero sobre una cuenta ya estable ese claim caía en la rama final y **no escribía
nada**. g16_02 añade `profiles.personal_adopted_at`, que esa rama estampa cuando el claim lleva `migration` y quien
llama no es el líder; y la rama g16_01 exige que sea nulo. **Solo con `migration`**: un claim sin ella que recibe
`existing_stable` puede quedarse fuera —«Activar Yala completo» desde otro teléfono solo-grupos—, y la primera versión,
que lo sellaba, bloqueaba a los dos teléfonos sobre una cuenta vacía (lo cazó la review). **Sin `for update`**: el
cruce que evitaría da lo mismo que «A llegó antes» (la review también). No estampa: un claim `groups_only`, el propio
líder, ni un seguidor de migración (`claiming_in_progress`). La firma no cambia: sin `drop`, sin grants, **sin deploy
del Worker** ni release de la app. El §1 termina con `notify pgrst, 'reload schema'`.

**md5 de `claim_account`**: partida `e7f8bec957091abaa126d8100a3a53bd` (g16_01) · llegada
`ab0e59d094fe7d7324d3ea79b4861965` **en los dos entornos** — el §3 aborta si sale otro.

**Verificación antes de aplicar** — banco transaccional contra el motor de producción, cerrado con una excepción
(cero rastro: md5, columna, usuarios sintéticos e historial comprobados después). Los 21 escenarios del §4 (los 13
de g16_01, ahora también con el sello como salida, y 8 nuevos) con la función VIVA, la NUEVA y un mutante por término:

```
escenario                    1234567890 1234567890 1
LIVE (control negativo)      .......... ...LL.LL.. .   ← 14, 15, 17, 18: el bug medido, el reintento repite `created`
NEW                          .......... .......... .
M1 sin el sello              .......... ...LL.LL.. .
M2 g16_01 no mira el sello   .......... ...LL.LL.. .
M3 sella también al líder    ........S. .........L .
M4 sella al seguidor         .......... .......... S
M5 sella sin migración       ...SS..... ..S..L.... .
```

`L` = estado equivocado; `S` = sello equivocado. Lo que la sonda no cubre: «solo el primer sello» (dentro de una
transacción `now()` no cambia), y es a propósito —ahorra reescribir la fila en cada re-kick del adopt—.

**Goldens** (`gateway/test/account.goldens.test.ts`): el 28 fijaba el bug como contrato —«otro dispositivo» y después
«el mismo repite → `created`»—. Ahora recorre: otro teléfono solo por Grupos (sin sello) → el reintento termina
(criterio 2) → una migración del mismo no replica ni sella → otro teléfono entra por el adopt (sello puesto, contador a
cero) → el reintento bloquea (criterio 1). **Corridos contra staging el 2026-09-24, tras aplicar g16_02:** 34/35, con el
1, el de g3_02 y el 28 dentro. El único rojo es el 20, el timeout que ya lleva `account-goldens-freeze-read-test-times-out`.
Antes se borraron las filas de `profiles` de A, B y C.

**Lo que queda fuera, escrito en la cabecera del fichero**: A reintenta ANTES de que B entre (la carrera de siempre
entre dos teléfonos sobre una cuenta recién creada); los segundos entre el claim sin migración de «Soy nuevo → nube» y
el de su adopt; y un «Migrar» de B rechazado en el claim, que sella sin entrar (solo si A promociona entre la pregunta a
`/account/exists` y ese claim).

## g16_01 — el reintento del mismo teléfono termina el alta si se perdió la respuesta (2026-09-24)

**Aplicada en PRODUCCIÓN y en STAGING el 2026-09-24.** En staging entró en una segunda sesión (ticket
`g16-01-is-not-applied-on-staging`): la primera no pudo porque el conector MCP daba «Connection terminated due to
connection timeout». Fichero: `qa/cloud/g16_01_claim_replays_for_the_same_device.sql`.
Ticket: `claim-promotion-lost-response-blocks-the-retry` (su Paso 0 tiene las decisiones).

Qué cambia: `claim_account` gana una rama. Un claim sin `migration` del MISMO `device_id` que creó o
promocionó una cuenta `complete` —sin migración ni vuelta a iCloud en curso— sobre la que **nadie ha escrito
nada personal** (sin fila en `sync_seq_counters`) contesta `created` en vez de `existing_stable`. Es el
reintento tras una respuesta perdida: «Activar Yala completo → nube» y el alta born-cloud del Welcome dejan de
bloquearse o de adoptar una cuenta vacía. La firma no cambia: sin `drop`, sin grants, **sin deploy del Worker**.

**md5 de `claim_account`**: partida `8668a13c3d452fd5f192a192dd415bbd` (g15_01, igual en los dos entornos) ·
llegada `e7f8bec957091abaa126d8100a3a53bd` **en los dos entornos**. En producción se aplicó con la cabecera de
comentarios recortada. En staging se aplicó el fichero entero con `apply_migration`, y el md5 de llegada salió el
mismo, medido: lo que va fuera del `$…$` de la función no entra en `prosrc`.

**Por qué el contador y no las 16 tablas**: `stamp_server_seq` está en las **17** tablas del canal personal (16 de
dominio + `user_preferences`, medido). Una fila en `sync_seq_counters` = «alguna vez se escribió algo personal»;
sobrevive a los borrados y una tabla futura la hereda. La lee el RPC (SECURITY INVOKER) gracias a la policy
`seq_select`; si RLS la escondiera la rama fallaría ABIERTA, y por eso la sonda la ejerce con el rol
`authenticated` y el golden g3_02 la lee por el wire.

**Verificación antes de aplicar** — banco transaccional contra el motor de producción, cerrado con una excepción
(cero rastro: md5, usuarios sintéticos e historial comprobados después). Los 12 escenarios del §3 con la función
VIVA, la NUEVA y un mutante por término (entonces eran 12; el 13.º entró con la review):

```
LIVE                        XXX.........   ← el bug medido: los 3 de respuesta perdida bloquean
NEW                         ............
M1 sin not p_migration      ........X...
M2 sin mismo dispositivo    ....X.......
M3 sin kind complete        .........X..
M4 sin not v_reverse        ..........X.
M5 sin contador             .....XXX....
```

**El §3 corre en cada aplicación** (también en la no-op) y aborta la migración entera si un escenario falla. Cada
escenario vive en su propio savepoint, así que no deja filas —tampoco las que crean los triggers—.

**Endurecido tras la review adversarial, el mismo día** (el fichero del repo es esa versión; producción ya tenía
el cuerpo final y lo que cambió va fuera de la función): la guarda acepta como «ya aplicada» solo el md5 final
—no cualquier cuerpo con la marca—; el §2 exige `SECURITY INVOKER` + `search_path=public` y que TODA tabla del
canal personal (`user_id` + `server_seq`, sin `group_id`) lleve `stamp_server_seq`; y la sonda gana el caso de
una cuenta completa sin líder (13 escenarios). El control negativo de esa comprobación —una tabla falsa sin el
trigger— la hizo fallar con `group_members`, que usa el contador de Grupos: de ahí la exclusión por `group_id`.
El fichero final se ejecutó entero contra producción en sandbox (13/13, sin rastro).

**Goldens** (`gateway/test/account.goldens.test.ts`): el 28 (usuario C, el ciclo de la fila ligera) gana los pasos
4-6 — otro dispositivo bloquea, el mismo repite `created`, una migración no replica—; su paso 4 viejo esperaba
`existing_stable` del mismo dispositivo, que era el bug escrito como contrato. El 1 pasa a probar la exclusión
mutua con dos dispositivos. El de g3_02 comprueba por el wire que A tiene fila en el contador. **Corridos contra
staging el 2026-09-24, tras aplicar g16_01:** 34/35 en verde, con el 1, el de g3_02 y el 28 dentro. El único
rojo es el 20, el timeout de 5010 ms que ya lleva `account-goldens-freeze-read-test-times-out`. Antes de correrlos
hubo que borrar las filas de `profiles` de A, B y C, con el `delete` de la sección de I7a ampliado a C.

## bandeja_2_4 — `inbox_drafts.ai_suggestion_raw`: lo que propuso Yala IA en un pendiente (2026-12-31)

**Estado:** **PENDIENTE en los dos entornos.** No se aplicó en ninguno: lo despliega Dan, staging primero y producción
después, tras devoluciones_2_4, y el Worker v21 va SOLO después. Pasos y marcha atrás: `docs/RUNBOOK-staging-ddl.md`,
entrada bandeja_2_4.

Fichero: `qa/cloud/bandeja_2_4_sugerido_ia.sql`; marcha atrás `qa/cloud/bandeja_2_4_sugerido_ia_rollback.sql` (aborta si
algún pendiente tiene la marca guardada). Se aplica y se mide con
`bash qa/cloud/bandeja_2_4_sugerido_ia-remote.sh <staging|production> <state|apply|rollback>`.
Una columna `text` nullable, sin CHECK: «cuenta:subcategoría», por identificador. Grants de tabla heredados para
`authenticated`; `yala_web` recibe SELECT de esa columna y nada más; el conector (`yala_mcp_reader`) no la lee. Manifest
personal v21 (`since: 21`). `apply_delta` no cambia.
Prueba local, sin tocar Supabase: `bash webapp/test/bandeja-sugerido-ia/sql/correr.sh` (35 comprobaciones; el `apply_delta`
es de imitación).

## devoluciones_2_4 — `tx_items.refund_bag_id`: la unión entre un gasto y sus devoluciones (2026-12-31)

**Estado:** **PENDIENTE en los dos entornos.** No se aplicó en ninguno: lo despliega Dan, staging primero y producción
después, y el Worker v20 va SOLO después. Pasos y marcha atrás: `docs/RUNBOOK-staging-ddl.md`, entrada devoluciones_2_4.

Fichero: `qa/cloud/devoluciones_2_4_refund_bag.sql`; marcha atrás `qa/cloud/devoluciones_2_4_refund_bag_rollback.sql`
(aborta si algún registro tiene la unión guardada). Se aplica y se mide con
`bash qa/cloud/devoluciones_2_4_refund_bag-remote.sh <staging|production> <state|apply|rollback>`.
Una columna `text` nullable, sin CHECK, sin clave foránea y sin índice: el gasto y sus devoluciones llevan el mismo valor,
como `transfer_pair_id`. Grants de tabla heredados para `authenticated`; el conector (`yala_mcp_reader`) y la web
(`yala_web`) la leen y no la escriben. Manifest personal v20 (`since: 20`). `apply_delta` no cambia.
Prueba local, sin tocar Supabase: `bash gateway/test/devoluciones-e-nube/sql/correr.sh` (43 comprobaciones; el `apply_delta`
es de imitación).

## metas_2_4 — metas de ahorro (`savings_goals`), TREA de la cuenta (`accounts.annual_yield_rate`, `term_deposit_maturity`) y marca de meta (`tx_items.meta_ref`) (2026-12-10)

**Estado:** **PENDIENTE en los dos entornos.** No se aplicó en ninguno: lo despliega Dan, staging primero y producción
después, y el Worker v17 va SOLO después. Detalle de despliegue y marcha atrás: `docs/RUNBOOK-staging-ddl.md`, entrada
metas_2_4.

Fichero: `qa/cloud/metas_2_4_tables.sql`; marcha atrás `qa/cloud/metas_2_4_rollback.sql` (aborta si hay metas o valores
en las columnas nuevas). Se aplica y se mide con `bash qa/cloud/metas_2_4-remote.sh <staging|production> <state|apply|rollback>`.
Primera tabla personal nueva: `savings_goals` con la forma de las otras 16 (PK `(user_id, sync_id)`, `server_seq`,
`field_hlcs`, tombstone, RLS de cuatro políticas, `stamp_server_seq`, `cap_future_hlc`, grants sin DELETE), y tres columnas
nullable sin CHECK. `apply_delta` y `claim_account` ganan `savings_goals` en su lista cerrada de tablas. Manifest personal
v17 (`since: 17` en la entidad y en cada columna, `SyncCapability.metasSince`).

## g44_01 — `budgets.limit_rule` y `limit_rule_percent`: la regla del límite de un presupuesto (2026-12-10)

**Estado:** **PENDIENTE en los dos entornos.** No se aplicó en ninguno: lo despliega Dan, staging primero y producción
después, y el Worker (v16 desde que `2.4` lleva también cuotas_2_4) va SOLO después de las dos. Detalle de despliegue y marcha atrás: `docs/RUNBOOK-staging-ddl.md`, entrada
g44_01.

Fichero: `qa/cloud/g44_01_budget_limit_rule.sql`; marcha atrás `qa/cloud/g44_01_rollback.sql` (aborta si algún
presupuesto tiene una regla guardada). Se aplica y se mide con `bash qa/cloud/g44_01-remote.sh <staging|production> <state|apply|rollback>`.
`limit_rule text` y `limit_rule_percent numeric(18,4)`, nullables y sin CHECK: NULL es «fijo» y 0, que es lo que la app
emite para un presupuesto sin regla. Columnas `safe`, fuera del grupo de coherencia `budget`: el Worker exige el grupo
entero sin mirar la versión, y un teléfono v14 que cambia el monto recibiría 422. Manifest personal v15 (`since: 15`).
`apply_delta` no cambia.

## ventas_cuotas_2_4 — ventas en cuotas (`scheduled_payments.sale_*`) (2026-12-11)

**Estado:** **PENDIENTE en los dos entornos.** No se aplicó en ninguno: lo despliega Dan, staging primero y producción
después, y el Worker v18 va SOLO después. La v17 es de Metas 2.4 (#1434): el Worker que salga de `2.4` con las dos pide
las dos migraciones aplicadas. Detalle de despliegue y marcha atrás: `docs/RUNBOOK-staging-ddl.md`, entrada
ventas_cuotas_2_4.

Fichero: `qa/cloud/ventas_cuotas_2_4_columns.sql`; marcha atrás `qa/cloud/ventas_cuotas_2_4_rollback.sql` (aborta si
alguna fila tiene valor en ellas). Se aplica y se mide con
`bash qa/cloud/ventas_cuotas_2_4-remote.sh <staging|production> <state|apply|rollback>`.
Cinco columnas nullable y sin CHECK en `scheduled_payments`: `sale_total numeric(18,4)`, `sale_installment_count integer`,
`sale_first_due_date timestamptz`, `sale_counts_as text` y `sale_person_zone_id text`. Grants de tabla heredados para
`authenticated`. Manifest personal v18 (`since: 18`, `SyncCapability.ventasCuotasSince`). `apply_delta` no cambia.

## cuotas_2_4 — compras en cuotas (`tx_items.installment_*`) y préstamos del banco (`scheduled_payments.loan_*`) (2026-12-10)

**Estado:** **PENDIENTE en los dos entornos.** No se aplicó en ninguno: lo despliega Dan, staging primero y producción
después, y el Worker v16 va SOLO después. Detalle de despliegue y marcha atrás: `docs/RUNBOOK-staging-ddl.md`, entrada
cuotas_2_4.

Fichero: `qa/cloud/cuotas_2_4_columns.sql`; marcha atrás `qa/cloud/cuotas_2_4_rollback.sql` (aborta si alguna fila tiene
valor en ellas). Se aplica y se mide con `bash qa/cloud/cuotas_2_4-remote.sh <staging|production> <state|apply|rollback>`.
Siete columnas nullable y sin CHECK: `tx_items.installment_count integer`, `installment_annual_rate numeric(18,8)`,
`installment_first_due_date timestamptz`, y `scheduled_payments.loan_principal numeric(18,4)`, `loan_annual_rate
numeric(18,8)`, `loan_installment_count integer`, `loan_first_due_date timestamptz`. Grants de tabla heredados para
`authenticated`. Manifest personal v16 (`since: 16`, `SyncCapability.cuotasSince`). `apply_delta` no cambia.

## g41_01 — `scheduled_payments.brand_logo_id`: el logo del catálogo elegido a mano en un pago planificado (2026-12-06)

**Estado:** **PENDIENTE en los dos entornos.** No se aplicó en ninguno: lo despliega Dan, staging primero y producción
después, y el Worker v14 va SOLO después. Detalle de despliegue y marcha atrás: `docs/RUNBOOK-staging-ddl.md`, entrada
g41_01.

Fichero: `qa/cloud/g41_01_scheduled_payment_brand_logo.sql`; marcha atrás `qa/cloud/g41_01_rollback.sql` (aborta si algún
pago tiene un logo elegido). Se aplica y se mide con `bash qa/cloud/g41_01-remote.sh <staging|production> <state|apply|rollback>`.
`text` nullable, sin CHECK: el id del comercio del catálogo, `none` («Sin logo» o foto propia) o NULL (automático). Grants
de tabla heredados para `authenticated`; `yala_mcp_reader` la lee porque su grant en `scheduled_payments` es de tabla
(como `custom_logo_ref`). Manifest personal v14 (`since: 14`). `apply_delta` no cambia.

## g40_01 — `inbox_drafts.chosen_group_id`: el grupo elegido de un borrador de la Bandeja (2026-12-05)

**Estado:** **PENDIENTE en los dos entornos.** No se aplicó en ninguno: lo aplica Jürgen antes de publicar 2.3.1, staging
primero y producción después, y el Worker v13 va SOLO después. Detalle de despliegue y marcha atrás:
`docs/RUNBOOK-staging-ddl.md`, entrada g40_01.

Fichero: `qa/cloud/g40_01_inbox_draft_chosen_group.sql`; marcha atrás `qa/cloud/g40_01_rollback.sql` (aborta si algún
borrador tiene grupo). Se aplica y se mide con `bash qa/cloud/g40_01-remote.sh <staging|production> <state|apply|rollback>`.
`text` nullable con el UUID del grupo en minúsculas, grants de tabla heredados para `authenticated` y fuera del rol de
lectura web (`yala_mcp_reader` tiene grants por columna en `inbox_drafts`). Manifest personal v13 (`since: 13`).
`apply_delta` no cambia.

## g37_01 — `split_groups.is_person`: una persona es un grupo de dos (2026-11-26)

**Estado:** **APLICADA en staging el 2026-11-26. Producción, NO** (Jürgen aprobó solo staging). Lote 1 de Compartido.
Detalle de despliegue y marcha atrás: `docs/RUNBOOK-staging-ddl.md`, entrada g37_01.

Fichero: `qa/cloud/g37_01_group_is_person.sql`; marcha atrás `qa/cloud/g37_01_rollback.sql`. Se aplica y se mide con
`bash qa/cloud/g37_01-remote.sh <staging|production> <state|apply|rollback>`. `boolean NOT NULL DEFAULT false`, en claro,
grant de UPDATE por columna y el reader de `split_groups` con la columna al final; `apply_group_delta` no cambia. Manifest
de Grupos v4 (`since: 4`). El `predeploy` del gateway corre `check-groups-columns-applied.mjs`, que no deja desplegar un
Worker v4 en un entorno sin la columna.

## g33_01 — las cuatro columnas de los límites del flujo de caja con pagos y en otra moneda (2026-11-21)

**SIN APLICAR en ningún entorno.** La sesión que la escribió (encargo `2026-11-20-flujo-limites-pagos-planificados-y-moneda-implementar`)
corría en la Max, sin `~/Secrets/yala-supabase-mgmt/pat`. Qué añade: `cashflow_lines.scheduled_payment_ids_raw text`,
`limit_extra_amount numeric(18,4)`, `limit_currency_code text` y `limit_foreign_amount numeric(18,4)`, todas nullable y sin
CHECK; nada más (`apply_delta` escribe con `jsonb_populate_record` y los grants son de tabla). El manifest del repo ya va por
`manifest_version: 8` con las cuatro en `since: 8`.

**Orden**, como g32_01: (1) esta migración en staging (`bash qa/cloud/g33_01-remote.sh staging apply`, luego `state`);
(2) el Worker de staging con el manifest v8 (solo el manifest sobre el código que ya corre); (3) lo mismo en producción
cuando Jürgen lo autorice. La app ya declara la menor versión entre la suya (8) y la que anuncia el Worker: con un Worker v7
no emite ni hashea las cuatro columnas, apunta lo que la persona cambia en ellas y lo reemite al pasar a v8
(`CashFlowLimitesPagosYMonedaSyncTests`).

**Marcha atrás**: primero el Worker, después `g33_01_rollback.sql`, que solo retira algo si ninguna línea tiene valor en las
cuatro columnas.

## g32_01 — `scheduled_payments.custom_logo_ref` y el bucket de logos propios (2026-11-20)

**APLICADA EN STAGING Y EN PRODUCCIÓN el 2026-11-20**, en ese orden (encargo `2026-11-20-pago-planificado-logo-propio-foto`,
producción autorizada por Jürgen el 19-nov 21:28). Qué añade: la columna `custom_logo_ref text` (nullable, sin CHECK) en
`scheduled_payments`, el bucket PRIVADO `scheduled-payment-logos` (solo `image/jpeg`, hasta 100 KB) y cuatro políticas sobre
`storage.objects`, una por verbo, que dejan a cada usuario solo su carpeta (`(storage.foldername(name))[1] = auth.uid()`).
Nada más: `apply_delta` escribe con `jsonb_populate_record` y los grants son de tabla.

**Worker v7** (manifest con `custom_logo_ref`, `since: 7`) desplegado en los dos entornos **sobre el código que ya corría**
(`e4d8752701`, verificado byte a byte contra el script bajado de Cloudflare: 0 líneas de diferencia) más solo el manifest:
el diff del bundle fueron 8 líneas, todas del manifest. `2.3` llevaba cambios de `shared-core` sin desplegar y no se
subieron. Versiones: staging `e2d9183c-5303-42e1-a6eb-0bc11c54aaba` (vuelta atrás: `wrangler rollback
b72a9045-177a-4893-812a-b75fca208c21`), producción `6cc9618b-d708-4760-a92e-93dc71b24c63` (vuelta atrás: `wrangler rollback
37d6972b-9636-4b4a-b40b-beb31b2ad776 --env production`). Tras el despliegue: `/config` con `manifestVersion: 7`,
`/sync/pull` y `/sync/merkle` sin sesión 401, y el script bajado de nuevo idéntico al verificado.

**Marcha atrás**: primero el Worker (rollback de arriba), después `g32_01_rollback.sql`, que solo retira algo si ningún pago
tiene foto y el bucket está vacío. Conductor: `bash qa/cloud/g32_01-remote.sh <staging|production> <state|apply|rollback>`.

**Sonda** (`bash qa/cloud/g32_01-staging-probe.sh`, usuarios de test A y B de staging): 26/26 — ida y vuelta de la
referencia entre dos nodos con v7 y su ausencia con v6, la foto byte a byte por Storage, aislamiento (B no lista, no baja,
no sube ni borra en la carpeta de A; sin sesión tampoco; el bucket no es público), solo JPEG, Merkle v7/v6 200, cambiar y
quitar la foto, y limpieza.
