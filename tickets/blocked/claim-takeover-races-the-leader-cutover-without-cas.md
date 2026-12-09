---
id: claim-takeover-races-the-leader-cutover-without-cas
status: blocked
priority: low
area: "modo-nube, migración, backend"
created: 2026-09-24
updated: 2026-12-09
card: tablero-si-dos-telefonos-se-cruzan-en-el-servido-4fg0
source: "review adversarial de `claim-grants-a-takeover-after-the-leader-passed-the-cutover` (2026-09-24), lente de servidor"
---

# El relevo y el cutover del líder pueden cruzarse sin CAS

## El problema, en lenguaje de usuario

El teléfono A lleva más de una hora sin dar señales en mitad de la activación de la nube y, justo en el mismo instante en
que vuelve y termina el último paso, el teléfono B pide entrar. Si las dos peticiones se cruzan en el servidor, B puede
quedarse con el relevo de una activación que ya había terminado, y volver a subir todos sus datos encima. Es el caso que
g16_04 cerró, pero por una rendija de milisegundos.

## Lo medido (2026-09-24, leyendo los cuerpos vivos; sin reproducir)

- El UPDATE del relevo en `claim_account` (md5 `35423724…`) filtra solo `where id = v_uid`: no vuelve a comprobar el
  estado que leyó el SELECT (`migrated_at` nulo, lease vencido, líder ajeno).
- El UPDATE de `migration_progress('cutover')` (md5 `14fc5e2c…`) tampoco vuelve a comprobar el líder: filtra solo `id`.
- Con B leyendo `migrated_at` nulo y A estampándolo en paralelo, el UPDATE de B espera el bloqueo, re-evalúa `id = v_uid`
  y escribe `leader=B`: B recibe `created`. En el orden contrario, el cutover de A se escribe sobre el relevo ya hecho.
- Anterior a g16_04, que no la abre ni la cierra. El banco de g16_04 corre en serie y no la ve.
- Parque medido el 2026-09-24 como `postgres`: producción 0 perfiles; staging 6, ninguno con migración en curso.

## Candidata

CAS en los dos UPDATE, en el molde de `reverse_claim`: el relevo con `and migration_in_progress and migrated_at is null
and migration_updated_at = v_updated` y, si no hay `found`, re-leer y clasificar; el `cutover` con `and leader_device_id =
p_device_id`, y `other_leader` si no hay `found`. Se prueba con dos sesiones y `pg_sleep`, no con el banco en serie.

## Criterios de aceptación

- [ ] Un relevo que se cruza con el cutover del líder no devuelve `created` sobre una cuenta con `migrated_at`.
- [ ] Un cutover que se cruza con un relevo no estampa `migrated_at` para un líder que ya no lo es.

## Medido en 2.1 (triage 2026-10-08)

- Ninguna migración posterior a `qa/cloud/g16_04_claim_no_takeover_after_the_cutover.sql` toca `claim_account` ni `migration_progress`: las más nuevas de `qa/cloud/` son `hlc01_*` y `mcp0_*`. No se pudo releer el cuerpo vivo (sin acceso a staging ni producción en este triage).

Triage 2026-10-08: abierto · low → low · no hay migración que añada el CAS después de g16_04; carrera de milisegundos con producción a 0 perfiles medidos el 2026-09-24.

## Medido en el lote L23 (2026-12-08) — queda con opciones

**Lo que se midió.** El cuerpo de `claim_account` está en el repo (última versión, `qa/cloud/g31_01_claim_recutover_after_return_to_icloud.sql`):
el UPDATE del relevo (`set leader_device_id = p_device_id, migration_updated_at = now() where id = v_uid`) sigue sin CAS. El de
`migration_progress('cutover')` **no está en el repo**: solo su md5 (`776dac35…` en g31_01). Sin ese cuerpo no se puede
escribir su CAS ni probarlo con dos sesiones y `pg_sleep`, que es lo que pide el ticket.

**Opciones:**
- **A (recomendada).** Una migración `g42_01` con el CAS en los DOS UPDATE (el relevo con `and migrated_at is null and
  migration_updated_at = v_updated`, re-leer y clasificar si no hay `found`; el cutover con `and leader_device_id =
  p_device_id`, `other_leader` si no). Necesita antes que alguien con acceso vuelque el cuerpo vivo de `migration_progress`
  (Dan, o una sesión con la clave de staging) y el banco local de dos sesiones. Lo despliega Dan.
- **B.** Solo el CAS del relevo (`claim_account`): cierra el orden «B lee, A estampa, B escribe»; el orden contrario sigue
  abierto hasta tener el cuerpo del cutover.
- **C.** Asumirlo: producción tenía 0 perfiles con migración en curso al medirlo (2026-09-24).

## Hecho en el lote 2.4 (2026-12-09) — opción A, a falta de aplicarla

Decisión de Jürgen del 2026-12-09: opción A. Lote `2026-12-09-decisiones-nube-reloj-alta-cruce-2-4`.

**Bloqueado en el despliegue, que hace Dan.** Los criterios se cumplen en el banco local y no en el servidor hasta que
se aplique `g42_01`. Instrucciones para Dan en el PR del lote.

- `qa/cloud/g42_01_claim_and_cutover_cas.sql`: CAS en los dos UPDATE. El relevo de `claim_account` exige migración en
  curso, `migrated_at` nulo y el latido leído; si no hay `found`, relee la fila y clasifica (`created` idempotente para
  el mismo líder, `claiming_in_progress` con otro líder vivo, `existing_stable` con la migración cerrada). El `cutover`
  de `migration_progress` exige `leader_device_id = p_device_id` y si no devuelve `other_leader`.
- El cuerpo vivo de `migration_progress` se reconstruyó y casa con su md5 (`776dac35…`). La migración transforma los dos
  cuerpos con `replace()` y guarda md5: partida `122f05d7…`/`776dac35…`, llegada `6a0c66fc…`/`a0b3fa4e…`. Con la
  llegada es un no-op y con otro cuerpo aborta sin tocar nada.
- `g42_01_rollback.sql` devuelve exactamente el md5 de partida. `g42_01-remote.sh` hace `state`, `probe` (aplica y
  deshace), `apply` y `rollback`, cada uno en una transacción con `lock_timeout` de 5 s.
- Banco local de dos sesiones con `pg_sleep` (Postgres 17): sin la migración se reproducen los tres cruces (relevo que
  da `created` sobre `migrated_at`, cutover del líder desplazado, relevo sobre una migración completada); con ella se
  resuelven los tres. Cinco mutantes, cinco muertos.
- El cliente no cambia: ya trata `claiming_in_progress`, `existing_stable` y el `other_leader` del cutover
  (`MigrationWorkExecutor.confirmCutoverServer`).

**Para pasar a done:** Dan aplica en staging (`state` → `probe` → `apply` → `state`) y, con el visto bueno de Jürgen, en
producción. Entonces se marcan los dos criterios.
