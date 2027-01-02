#!/bin/bash
# Prueba de comportamiento de web9_16 y de prestamos_2_4 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad2-prestamos-personas/sql/correr.sh
# Monta la base como la de web9_13 (`paridad2-grupos/sql`) y su molde de Grupos. Quita y vuelve a poner las columnas de
# `qa/cloud/prestamos_2_4_*.sql`, aplica web9_16 dos veces, `casos.sql`, la marcha atrás dos veces y vuelve a aplicar. Termina con
# «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_16: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55516}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -qE "ERROR|FALLO" "$TMP/ap.txt"; then echo "FALLO: $2"; grep -E "ERROR|LINE|FALLO" "$TMP/ap.txt" | head -5; exit 1; fi; }
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql"
  cat <<'SQL'
create role service_role nologin; create role supabase_admin nologin; create role yala_push nologin;
alter table auth.users add column email text;
create or replace function auth.uid() returns uuid language sql stable as $$ select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid $$;
create function auth.role() returns text language sql stable as $$ select auth.jwt() ->> 'role' $$;
create schema extensions; create extension pgcrypto with schema extensions;
revoke select on public.inbox_drafts from yala_mcp_reader;
SQL
} > "$TMP/base.sql"
aplicar "$TMP/base.sql" "la imitación no monta"
$P --single-transaction -f "$REPO/supabase-groups-staging.ddl" > "$TMP/ap.txt" 2>&1 || { echo "FALLO: el molde de Grupos no carga"; grep ERROR "$TMP/ap.txt"; exit 1; }
$P -c "create function public.yala_mcp_access_token_hook(event jsonb) returns jsonb language sql as \$\$ select jsonb_build_object('imitacion', 'yala_mcp_reader') \$\$" >/dev/null
for f in web3_01_grupos_lectura web3_02_grupos_escritura web7_02_grupos_gestion web8_03_editar_gasto_conserva_cuotas web9_04_editar_gasto_con_quien_salio \
  web5_01_bandeja_columnas web6_01_escritura_personal web9_01_paridad_bandeja web9_11_paridad_bandeja_grupos; do aplicar "$S/$f.sql" "$f no se aplica"; done
SQL="$S/web9_16_prestamos_personas.sql"; RB="$S/web9_16_prestamos_personas_rollback.sql"; Q="$REPO/qa/cloud"
# Las columnas del préstamo: su marcha atrás, y otra vez dos veces. Después, web9_05 devuelve la lectura a la web.
aplicar "$Q/prestamos_2_4_rollback.sql" "la marcha atrás de prestamos_2_4"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin las columnas del préstamo"; exit 1; fi
aplicar "$Q/prestamos_2_4_loan_columns.sql" "prestamos_2_4 no se aplica"
aplicar "$Q/prestamos_2_4_loan_columns.sql" "prestamos_2_4 no es idempotente"
aplicar "$S/web9_05_grupos_lectura_web.sql" "web9_05 no se aplica"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin web9_13"; exit 1; fi
aplicar "$S/web9_13_paridad_grupos.sql" "web9_13 no se aplica"
aplicar "$SQL" "web9_16 no se aplica"
aplicar "$SQL" "web9_16 no es idempotente"
aplicar "$D/casos.sql" "los casos"
grep -q "casos web9_16: verdes" "$TMP/ap.txt" || { echo "FALLO: los casos no llegaron al final"; tail -5 "$TMP/ap.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_16 no se vuelve a aplicar"
echo "web9_16 · TODO VERDE ($(grep -cE '^select prueba\.(ok|falla)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
