#!/bin/bash
# Prueba de `qa/cloud/bandeja_2_4_sugerido_ia.sql` contra un Postgres EFÍMERO y local (no toca Supabase).
#   bash webapp/test/bandeja-sugerido-ia/sql/correr.sh
# Monta la imitación de `webapp/test/escritura-personal/sql` con la tabla `inbox_drafts` de `supabase-staging.ddl` SIN la
# columna nueva, como está hoy la nube. Aplica la migración dos veces, corre `casos.sql` (el teléfono anterior, el nuevo, la web y el conector),
# prueba que la marcha atrás no borra marcas guardadas, revierte dos veces y vuelve a aplicar.
# El `apply_delta` es de imitación (LWW por unidad): el real no vive en el repo.
# Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"
SQL="$REPO/qa/cloud/bandeja_2_4_sugerido_ia.sql"; RB="$REPO/qa/cloud/bandeja_2_4_sugerido_ia_rollback.sql"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "bandeja_2_4: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55543}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -At -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
N=0
fallo() { echo "FALLO: $1"; grep -E "ERROR|LINE" "$TMP/ap.txt" 2>/dev/null | head -3; exit 1; }
ok() { N=$((N + 1)); }
aplicar() { $P -f "$1" > "$TMP/ap.txt" 2>&1 || fallo "$2"; ok; }
aborta() { # $1 = fichero, $2 = texto del error, $3 = qué se probaba
  if $P -f "$1" > "$TMP/ap.txt" 2>&1; then fallo "$3 (no abortó)"; fi
  grep -q "$2" "$TMP/ap.txt" || fallo "$3 (otro error)"; ok
}
igual() { local r; r="$($P -c "$1")"; [ "$r" = "$2" ] || { rm -f "$TMP/ap.txt"; fallo "${3}: «${r}», se esperaba «${2}»"; }; ok; }

{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/" | sed '/^  ai_suggestion_raw /d'
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql"
} > "$TMP/base.sql"
aplicar "$TMP/base.sql" "la imitación no monta"
# El conector lee `inbox_drafts` por columnas, como en la nube desde web1_01; la app, la tabla entera.
$P -c "revoke select on inbox_drafts from yala_mcp_reader; grant select (sync_id, note, created_at, status_raw, deleted, user_id) on inbox_drafts to yala_mcp_reader; revoke all on inbox_drafts from anon; grant select, insert, update on inbox_drafts to authenticated"
COL="select count(*) from information_schema.columns where table_name = 'inbox_drafts' and column_name = 'ai_suggestion_raw'"
igual "$COL" 0 "la base de partida ya trae la columna"
$P -c "insert into auth.users values ('00000000-0000-0000-0000-0000000000a1'); insert into inbox_drafts (user_id, sync_id, note, hlc)
  values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000f0', 'de antes', '2026-01-01T00:00:00.000Z-0000-aa')"

# Los permisos de TODO lo demás, antes y después: la migración no puede ampliar ninguno.
PERMISOS="select md5(string_agg(x, '|' order by x)) from (
  select grantee || table_name || privilege_type as x from information_schema.table_privileges where table_schema = 'public'
  union all select grantee || table_name || column_name || privilege_type from information_schema.column_privileges
    where table_schema = 'public' and column_name <> 'ai_suggestion_raw') t"
ANTES="$($P -c "$PERMISOS")"
aplicar "$SQL" "la migración no se aplica"
grep -q "bandeja_2_4 OK" "$TMP/ap.txt" || fallo "la migración no llega a su comprobación final"
aplicar "$SQL" "la migración no es idempotente"
igual "$COL" 1 "la columna no existe tras aplicar"
igual "$PERMISOS" "$ANTES" "la migración cambió permisos fuera de su columna"
aplicar "$D/casos.sql" "los casos"
grep -q "CASOS VERDES" "$TMP/ap.txt" || fallo "los casos no llegan al final"

# La marcha atrás: con marcas guardadas no borra nada; sin ellas, sí, y es repetible.
aborta "$RB" "con la marca guardada" "la marcha atrás con datos"
igual "$COL" 1 "la marcha atrás con datos borró la columna"
$P -c "update inbox_drafts set ai_suggestion_raw = null"
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
igual "$COL" 0 "la columna sigue tras la marcha atrás"
igual "$PERMISOS" "$ANTES" "la marcha atrás dejó otros permisos"
igual "select note from inbox_drafts where sync_id = '00000000-0000-0000-0000-0000000000f0'" "de antes" "la marcha atrás tocó filas"
aplicar "$SQL" "no se vuelve a aplicar tras la marcha atrás"
aplicar "$RB" "la segunda marcha atrás falla"

# Una columna ya creada con otro tipo: aborta.
$P -c "alter table inbox_drafts add column ai_suggestion_raw uuid"
aborta "$SQL" "existe con tipo uuid" "la columna con otro tipo"
$P -c "alter table inbox_drafts drop column ai_suggestion_raw"

# Si el conector leyera la tabla entera, la columna le llegaría: aborta y no deja nada a medias.
$P -c "grant select on inbox_drafts to yala_mcp_reader"
aborta "$SQL" "yala_mcp_reader puede leer" "el conector con permiso de tabla"
igual "$COL" 0 "la migración abortada dejó la columna"
$P -c "revoke select on inbox_drafts from yala_mcp_reader"

# Sin los roles del conector y de la web también se aplica.
$P -c "drop owned by yala_web, yala_mcp_reader; drop role yala_web, yala_mcp_reader"
aplicar "$SQL" "no se aplica sin los roles del conector y de la web"
echo "bandeja_2_4 · TODO VERDE ($((N + $(grep -c 'pg_temp.es(' "$D/casos.sql") - 1)) comprobaciones)"
