#!/bin/bash
# Prueba de comportamiento de web9_23 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad3-pagos-cuotas/sql/correr.sh
# Junta las dos nubes en una base: la imitación personal de `test/escritura-personal/sql` y el molde entero de Grupos
# (`supabase-groups-staging.ddl`, con su `apply_group_delta` de verdad). Aplica lo que web9_23 exige, web9_23 dos veces, `casos.sql`,
# la marcha atrás dos veces y vuelve a aplicar. Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_23: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55523}"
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
create schema storage;
create table storage.objects (id uuid primary key default gen_random_uuid(), bucket_id text, name text);
alter table storage.objects enable row level security;
grant usage on schema storage to yala_web, authenticated;
grant select on storage.objects to yala_web;
-- Como la deja web9_18: sin ella, web9_23 no da el permiso de subir.
create policy "web_scheduled_payment_logos_select_own" on storage.objects for select to yala_web using (name like (select auth.uid())::text || '/%');
SQL
} > "$TMP/base.sql"
aplicar "$TMP/base.sql" "la imitación no monta"
$P --single-transaction -f "$REPO/supabase-groups-staging.ddl" > "$TMP/ap.txt" 2>&1 || { echo "FALLO: el molde de Grupos no carga"; grep ERROR "$TMP/ap.txt"; exit 1; }
$P -c "create function public.yala_mcp_access_token_hook(event jsonb) returns jsonb language sql as \$\$ select jsonb_build_object('imitacion', 'yala_mcp_reader') \$\$" >/dev/null
SQL="$S/web9_23_paridad_pagos_grupo.sql"; RB="$S/web9_23_paridad_pagos_grupo_rollback.sql"
aplicar "$S/web5_01_bandeja_columnas.sql" "web5_01 no se aplica"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin web6_01"; exit 1; fi
aplicar "$S/web6_01_escritura_personal.sql" "web6_01 no se aplica"
aplicar "$S/web9_01_paridad_bandeja.sql" "web9_01 no se aplica"
aplicar "$SQL" "web9_23 no se aplica"
aplicar "$SQL" "web9_23 no es idempotente"
aplicar "$D/casos.sql" "los casos"
grep -q "casos web9_23: verdes" "$TMP/ap.txt" || { echo "FALLO: los casos no llegaron al final"; tail -5 "$TMP/ap.txt"; exit 1; }
# Lo que manda el Worker de verdad (`llamadas.ts`), contra el mismo SQL.
(cd "$REPO/webapp" && npx vite-node test/paridad3-pagos-cuotas/sql/llamadas.ts) > "$TMP/llamadas.sql" || { echo "FALLO: el Worker no contesta"; exit 1; }
$P -f "$TMP/llamadas.sql" > "$TMP/ap.txt" 2>&1 || true
grep -q "llamadas web9_23: verdes" "$TMP/ap.txt" || { echo "FALLO: el SQL no admite lo que manda el Worker"; grep -E "ERROR|FALLO" "$TMP/ap.txt" | head -5; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_23 no se vuelve a aplicar"
echo "web9_23 · TODO VERDE ($(grep -cE '^select prueba\.(ok|falla)' "$D/casos.sql") comprobaciones y 5 llamadas del Worker; aplicar ×2, marcha atrás ×2 y otra vez)"
