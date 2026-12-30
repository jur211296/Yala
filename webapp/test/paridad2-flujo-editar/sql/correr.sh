#!/bin/bash
# Prueba de comportamiento de web9_19 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad2-flujo-editar/sql/correr.sh
# Reutiliza la imitación de Supabase de `test/escritura-personal/sql`, con las tablas del flujo de caja y las preferencias. Aplica
# web6_01, web7_01, web9_08 y web9_19 dos veces, corre `casos.sql` y lo que manda el Worker de verdad (`llamadas.ts`), la marcha atrás
# dos veces y vuelve a aplicar. Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_19: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55519}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -qE "ERROR|FALLO" "$TMP/ap.txt"; then echo "FALLO: $2"; grep -E "ERROR|LINE|FALLO" "$TMP/ap.txt" | head -5; exit 1; fi; }
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|favorite_payments|merchant_memory|cashflow_plans|cashflow_lines|cashflow_overrides|user_preferences) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql" | sed "s/'savings_goals'\]/'savings_goals','favorite_payments','merchant_memory','cashflow_plans','cashflow_lines','cashflow_overrides']/"
} > "$TMP/base.sql"
aplicar "$TMP/base.sql" "la imitación no monta"
SQL="$S/web9_19_paridad_flujo.sql"; RB="$S/web9_19_paridad_flujo_rollback.sql"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin web6_01"; exit 1; fi
aplicar "$S/web6_01_escritura_personal.sql" "web6_01 no se aplica"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin apply_pref"; exit 1; fi
$P -c "create function public.apply_pref(p_key text, p_value text, p_hlc text) returns jsonb language plpgsql as \$\$ begin
  insert into public.user_preferences (user_id, key, value, hlc) values (auth.uid(), p_key, p_value, p_hlc) on conflict (user_id, key) do update set value = excluded.value, hlc = excluded.hlc;
  return '{\"noop\":false}'; end \$\$" >/dev/null
$P -c "create function public.server_hlc() returns text language sql as \$\$ select '2026-12-01T00:00:00.000Z-0000-0000000000000001' \$\$" >/dev/null
aplicar "$S/web7_01_favoritos_escritura.sql" "web7_01 no se aplica"
aplicar "$S/web9_08_paridad_categorias.sql" "web9_08 no se aplica"
aplicar "$SQL" "web9_19 no se aplica"
aplicar "$SQL" "web9_19 no es idempotente"
aplicar "$D/casos.sql" "los casos"
grep -q "casos web9_19: verdes" "$TMP/ap.txt" || { echo "FALLO: los casos no llegaron al final"; tail -5 "$TMP/ap.txt"; exit 1; }
(cd "$REPO/webapp" && npx vite-node test/paridad2-flujo-editar/sql/llamadas.ts) > "$TMP/llamadas.sql" || { echo "FALLO: el Worker no contesta"; exit 1; }
aplicar "$TMP/llamadas.sql" "el SQL no admite lo que manda el Worker"
grep -q "llamadas web9_19: verdes" "$TMP/ap.txt" || { echo "FALLO: las llamadas no llegaron al final"; tail -5 "$TMP/ap.txt"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
[ "$($P -tAc "select 'cashflow_lines' = any (public.web_personal_entities()) and not 'cashflow_plans' = any (public.web_personal_entities())")" = t ] || { echo "FALLO: la marcha atrás se llevó cashflow_lines, que usa web9_08"; exit 1; }
aplicar "$SQL" "web9_19 no se vuelve a aplicar"
echo "web9_19 · TODO VERDE ($(grep -cE '^select prueba\.(ok|falla)' "$D/casos.sql") comprobaciones y las llamadas del Worker; aplicar ×2, marcha atrás ×2 y otra vez)"
