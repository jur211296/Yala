#!/bin/bash
# Prueba de comportamiento de web7_01 (favoritos) contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad/sql/correr.sh
# Reusa la imitación de Supabase de web6_01 (`test/escritura-personal/sql/`), con `favorite_payments` de
# `supabase-staging.ddl` y su `apply_delta` de imitación abierto también a esa tabla. Aplica web6_01, web7_01 dos veces,
# corre `casos.sql`, aplica la marcha atrás de web7_01 dos veces (web6_01 sigue entera) y vuelve a aplicar web7_01.
# Termina con «TODO VERDE» o con el primer «FALLO». Requiere `initdb`/`pg_ctl`/`psql` (Homebrew postgresql@17).
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; W6="$REPO/webapp/test/escritura-personal/sql"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web7_01: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55438}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$W6/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|favorite_payments) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$W6/imitacion_supabase.sql" | sed "s/'savings_goals'\]/'savings_goals','favorite_payments']/"
} > "$TMP/base.sql"
$P -f "$TMP/base.sql" >/dev/null
W6SQL="$REPO/webapp/supabase/web6_01_escritura_personal.sql"
SQL="$REPO/webapp/supabase/web7_01_favoritos_escritura.sql"; RB="$REPO/webapp/supabase/web7_01_rollback.sql"
$P -f "$W6SQL" 2>&1 | grep -E "ERROR" && exit 1
$P -f "$SQL" 2>&1 | grep -E "ERROR" && exit 1
$P -f "$SQL" 2>&1 | grep -E "ERROR" && { echo "web7_01: no es idempotente"; exit 1; }
if ! $P -f "$D/casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
$P -f "$RB" 2>&1 | grep -E "ERROR" && exit 1
$P -f "$RB" 2>&1 | grep -E "ERROR" && { echo "web7_01_rollback: no es idempotente"; exit 1; }
$P -c "select t_ok(not ('favorite_payments' = any (public.web_personal_entities())), 'rollback deja nueve tablas'); select t_ok(to_regprocedure('public.web_upsert_tag(uuid,jsonb,text)') is not null, 'rollback no toca web6_01');" 2>&1 | grep -E "ERROR" && exit 1
$P -f "$SQL" 2>&1 | grep -E "ERROR" && { echo "web7_01: no se vuelve a aplicar tras la marcha atrás"; exit 1; }
echo "web7_01 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
