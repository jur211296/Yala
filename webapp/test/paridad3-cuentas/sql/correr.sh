#!/bin/bash
# Prueba de comportamiento de web9_24 contra un Postgres EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad3-cuentas/sql/correr.sh
# Sobre la imitación personal de `test/escritura-personal/sql`. Aplica web9_24 dos veces, `casos.sql`, la marcha atrás dos veces y
# vuelve a aplicar. Termina con «TODO VERDE» o el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_24: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55523}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -qE "ERROR|FALLO" "$TMP/ap.txt"; then echo "FALLO: $2"; grep -E "ERROR|LINE|FALLO" "$TMP/ap.txt" | head -5; exit 1; fi; }
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (accounts|budgets|cashflow_lines|cashflow_overrides|cashflow_plans|categories|exchange_rates|favorite_payments|group_bridge_prefs|inbox_drafts|merchant_memory|notification_items|scheduled_payments|subcategories|tags|tx_items|savings_goals|user_preferences|attest_keys|report_claims) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  grep '^CREATE TABLE sync_seq_counters' "$REPO/supabase-staging.ddl"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql"
  cat <<'SQL'
create or replace function auth.uid() returns uuid language sql stable as $$ select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid $$;
revoke select on public.inbox_drafts from yala_mcp_reader;
create function public.yala_mcp_access_token_hook(event jsonb) returns jsonb language sql as $$ select jsonb_build_object('imitacion', 'yala_mcp_reader') $$;
create function public.apply_pref(p_key text, p_value text, p_hlc text) returns jsonb language plpgsql as $$
begin
  insert into public.user_preferences as u (user_id, key, value, hlc) values (auth.uid(), p_key, p_value, p_hlc)
    on conflict (user_id, key) do update set value = excluded.value, hlc = excluded.hlc where u.hlc collate "C" < excluded.hlc collate "C";
  return jsonb_build_object('applied', found);
end $$;
revoke execute on function public.apply_pref(text, text, text) from public;
grant usage on schema auth to yala_web;
SQL
} > "$TMP/base.sql"
aplicar "$TMP/base.sql" "la imitación no monta"
SQL="$S/web9_24_paridad_cuentas_orden_diseno.sql"; RB="$S/web9_24_paridad_cuentas_orden_diseno_rollback.sql"
aplicar "$S/web5_01_bandeja_columnas.sql" "web5_01 no se aplica"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1 || ! grep -q "falta web6_01" "$TMP/ap.txt"; then echo "FALLO: se aplica sin web6_01"; exit 1; fi
aplicar "$S/web6_01_escritura_personal.sql" "web6_01 no se aplica"
aplicar "$SQL" "web9_24 no se aplica"
aplicar "$SQL" "web9_24 no es idempotente"
aplicar "$D/casos.sql" "los casos"
grep -q "casos web9_24: verdes" "$TMP/ap.txt" || { echo "FALLO: los casos no llegaron al final"; tail -5 "$TMP/ap.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_24 no se vuelve a aplicar"
echo "web9_24 · TODO VERDE ($(grep -cE '^select prueba\.(ok|falla)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez)"
