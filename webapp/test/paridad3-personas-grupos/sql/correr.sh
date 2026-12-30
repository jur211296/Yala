#!/bin/bash
# Prueba de comportamiento de web9_28 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad3-personas-grupos/sql/correr.sh
# El molde entero de Grupos (`supabase-groups-staging.ddl`), `create_person_group` (g38_01), lo que web9_28 exige, web9_28 dos veces,
# `casos.sql`, la marcha atrás dos veces y otra vez web9_28. Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_28: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55528}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -r "$TMP"' EXIT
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
revoke select on public.inbox_drafts from yala_mcp_reader;
create schema extensions; create extension pgcrypto with schema extensions;
SQL
} > "$TMP/base.sql"
aplicar "$TMP/base.sql" "la imitación no monta"
$P --single-transaction -f "$REPO/supabase-groups-staging.ddl" > "$TMP/ap.txt" 2>&1 || { echo "FALLO: el molde de Grupos no carga"; grep ERROR "$TMP/ap.txt"; exit 1; }
$P -c "create function public.yala_mcp_access_token_hook(event jsonb) returns jsonb language sql as \$\$ select jsonb_build_object('imitacion', 'yala_mcp_reader') \$\$" >/dev/null
SQL="$S/web9_28_paridad_personas.sql"; RB="$S/web9_28_paridad_personas_rollback.sql"
for f in web3_01_grupos_lectura web3_02_grupos_escritura web7_02_grupos_gestion web8_03_editar_gasto_conserva_cuotas web9_04_editar_gasto_con_quien_salio \
  web5_01_bandeja_columnas web6_01_escritura_personal web9_01_paridad_bandeja web9_11_paridad_bandeja_grupos web9_13_paridad_grupos; do aplicar "$S/$f.sql" "$f no se aplica"; done
if ! $P -At -c "select to_regprocedure('public.create_person_group(text,text,text,text,text,text,text,text)') is not null" | grep -q t; then
  if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin g38_01"; exit 1; fi
  # Solo `create_person_group`: la rama de `join_group` de g38_01 no le hace falta a la web.
  sed -n '/^create or replace function public.create_person_group(/,/to authenticated;/p' "$REPO/qa/cloud/g38_01_person_group_and_join.sql" > "$TMP/g38.sql"
  aplicar "$TMP/g38.sql" "create_person_group no se aplica"
fi
definicion() { $P -At -c "select md5(string_agg(pg_get_functiondef(oid) || coalesce(proacl::text, ''), '' order by proname)) from pg_proc where proname in ('web_update_group_expense', 'web_delete_group_expense', 'web_delete_group_settlement', 'web_confirm_group_settlement')"; }
ANTES="$(definicion)"
aplicar "$SQL" "web9_28 no se aplica"
aplicar "$SQL" "web9_28 no es idempotente"
aplicar "$D/casos.sql" "los casos"
grep -q "casos web9_28: verdes" "$TMP/ap.txt" || { echo "FALLO: los casos no llegaron al final"; tail -5 "$TMP/ap.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
[ "$($P -At -c "select count(*) from pg_proc where proname = 'web_create_person'")" = 0 ] || { echo "FALLO: la marcha atrás deja la función"; exit 1; }
[ "$(definicion)" = "$ANTES" ] || { echo "FALLO: la marcha atrás no deja las funciones de corregir como estaban"; exit 1; }
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_28 no se vuelve a aplicar"
echo "web9_28 · TODO VERDE ($(grep -cE '^select prueba\.(ok|falla)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
