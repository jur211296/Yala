#!/bin/bash
# Prueba de comportamiento de web6_01 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/escritura-personal/sql/correr.sh
# Monta una imitación mínima de Supabase (roles, `auth.uid()`, `profiles`, las nueve tablas personales de
# `supabase-staging.ddl` y un `apply_delta` de imitación con LWW por unidad), aplica web6_01 dos veces, corre `casos.sql`,
# aplica la marcha atrás dos veces y vuelve a aplicar. Termina con «TODO VERDE» o con el primer «FALLO».
# El `apply_delta` real no vive en el repo: esto prueba las reglas de web6_01, no las de `apply_delta`.
# Requiere `initdb`/`pg_ctl`/`psql` (Homebrew postgresql@16 o @17; o exporta PGBIN).
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web6_01: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55437}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$D/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$D/imitacion_supabase.sql"
} > "$TMP/base.sql"
$P -f "$TMP/base.sql" >/dev/null
SQL="$REPO/webapp/supabase/web6_01_escritura_personal.sql"; RB="$REPO/webapp/supabase/web6_01_rollback.sql"
$P -f "$SQL" 2>&1 | grep -E "ERROR" && exit 1
$P -f "$SQL" 2>&1 | grep -E "ERROR" && { echo "web6_01: no es idempotente"; exit 1; }
if ! $P -f "$D/casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
$P -f "$RB" 2>&1 | grep -E "ERROR" && exit 1
$P -f "$RB" 2>&1 | grep -E "ERROR" && { echo "web6_01_rollback: no es idempotente"; exit 1; }
$P -f "$SQL" 2>&1 | grep -E "ERROR" && { echo "web6_01: no se vuelve a aplicar tras la marcha atrás"; exit 1; }
echo "web6_01 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
