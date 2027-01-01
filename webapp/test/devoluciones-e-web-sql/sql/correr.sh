#!/bin/bash
# Prueba de comportamiento de web9_35 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/devoluciones-e-web-sql/sql/correr.sh
# Sobre la imitación de `test/escritura-personal/sql`, con web5_01, web6_01, web9_01 y web9_09. Aplica web9_35 dos veces, `casos.sql`, lo que
# manda el Worker (`llamadas.ts`), la marcha atrás dos veces y vuelve a aplicar. Después repite los casos de web6_01, web9_01 y web9_09 con
# web9_35 puesta: lo que ya había sigue igual. Termina con «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_35: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55535}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
en() { "$PGBIN/psql" -q -X -v ON_ERROR_STOP=1 -h "$TMP" -p "$PORT" -U postgres "$@"; }
aplicar() { if ! en -d "$1" -f "$2" > "$TMP/ap.txt" 2>&1 || grep -q ERROR "$TMP/ap.txt"; then echo "FALLO: $3"; grep -E "ERROR|LINE|CONTEXT" "$TMP/ap.txt" | head -6; exit 1; fi; }
SQL="$S/web9_35_devoluciones_de_gasto.sql"; RB="$S/web9_35_devoluciones_de_gasto_rollback.sql"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql" | sed -E 's/^create role ([a-z_]+)(.*);$/do $r$ begin create role \1\2; exception when duplicate_object then null; end $r$;/'
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  # Como la de verdad, escribir en una fila borrada con un reloj mayor la revive (`gateway/test/sync.goldens.test.ts`, 5b).
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql" | sed 's/update public.%I t set %s field_hlcs/update public.%I t set deleted = false, %s field_hlcs/'
  # `auth.uid()` como el de Supabase, y el lector sin la tabla entera (ver `paridad-bandeja/sql/correr.sh`).
  echo "create or replace function auth.uid() returns uuid language sql stable as \$\$ select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid \$\$;"
  echo "revoke select on public.inbox_drafts from yala_mcp_reader;"
} > "$TMP/base.sql"
# Una base nueva con lo anterior a web9_35.
montar() {
  en -d postgres -c "create database $1" >/dev/null
  aplicar "$1" "$TMP/base.sql" "la imitación no monta"
  for f in web5_01_bandeja_columnas web6_01_escritura_personal web9_01_paridad_bandeja web9_09_paridad_registros; do aplicar "$1" "$S/$f.sql" "$f no se aplica"; done
}
huellas() { en -d "$1" -At -c "select proname, md5(prosrc), proacl from pg_proc where pronamespace = 'public'::regnamespace and proname not like 't\\_%' order by 1, 2"; }

montar dev
huellas dev > "$TMP/antes"
en -d dev -c "alter table public.tx_items rename refund_bag_id to x" >/dev/null
if en -d dev -f "$SQL" > "$TMP/ap.txt" 2>&1 || ! grep -q "falta tx_items.refund_bag_id" "$TMP/ap.txt"; then echo "FALLO: se aplica sin la columna"; exit 1; fi
en -d dev -c "alter table public.tx_items rename x to refund_bag_id" >/dev/null
aplicar dev "$SQL" "web9_35 no se aplica"
aplicar dev "$SQL" "web9_35 no es idempotente"
aplicar dev "$D/casos.sql" "los casos"
grep -q "TODO VERDE" "$TMP/ap.txt" || { tail -5 "$TMP/ap.txt"; exit 1; }
# Dos pestañas unen a la vez dos ingresos al mismo gasto, que aún no tiene unión: queda una sola, con los dos.
TX="insert into public.tx_items (user_id, sync_id, amount, currency_code, date, hlc) select '11111111-1111-1111-1111-111111111111', t_id(n), i, 'PEN', '2026-12-01T05:00:00Z', '2026-12-17T09:00:00.000Z-0000-0000000000000001' from (values ('a1', -90), ('a2', 40), ('a3', 50)) v(n, i);"
en -d dev -c "$TX" >/dev/null
WEB="select set_config('request.jwt.claims', '{\"sub\":\"11111111-1111-1111-1111-111111111111\",\"role\":\"yala_web\",\"client_id\":\"03e0f13b-818f-4a93-8e69-701ea6343fda\"}', false); set role yala_web;"
en -d dev -c "$WEB" -c "begin" -c "select t_link('a2', null, 'a1')" -c "select pg_sleep(1)" -c "commit" > "$TMP/uno.txt" 2>&1 & UNO=$!
sleep 0.3
en -d dev -c "$WEB" -c "select t_link('a3', null, 'a1')" > "$TMP/dos.txt" 2>&1 || { echo "FALLO: la segunda pestaña"; cat "$TMP/dos.txt"; exit 1; }
wait $UNO || { echo "FALLO: la primera pestaña"; cat "$TMP/uno.txt"; exit 1; }
[ "$(en -d dev -At -c "select count(distinct refund_bag_id) || '/' || count(refund_bag_id) from public.tx_items where sync_id in (t_id('a1'), t_id('a2'), t_id('a3'))")" = "1/3" ] || { echo "FALLO: dos pestañas a la vez parten la unión"; exit 1; }
# Una pestaña elimina una devolución, y pasa otra a otro gasto, mientras la segunda elimina el gasto: ni la revive ni se la quita.
TX4="$(echo "$TX" | sed "s/('a1'.*50)/('b1', -90), ('b2', 40), ('b3', 50), ('b4', -70)/")"
for modo in "web_delete_tx_item(t_id('b1'), t_h())" "web_delete_with_refunds(array[t_id('b1')], true, t_h())"; do
  en -d dev -c "delete from public.tx_items where sync_id in (t_id('b1'), t_id('b2'), t_id('b3'), t_id('b4'))" -c "$TX4" \
    -c "$WEB" -c "select t_link('b2', null, 'b1')" -c "select t_link('b3', null, 'b1')" >/dev/null
  en -d dev -c "$WEB" -c "begin" -c "select web_delete_tx_item(t_id('b2'), t_h())" -c "select t_link('b3', null, 'b4')" -c "select pg_sleep(1)" -c "commit" > "$TMP/uno.txt" 2>&1 & UNO=$!
  sleep 0.3
  en -d dev -c "$WEB" -c "select $modo" > "$TMP/dos.txt" 2>&1 || { echo "FALLO: eliminar a la vez"; cat "$TMP/dos.txt"; exit 1; }
  wait $UNO || { echo "FALLO: la primera pestaña"; cat "$TMP/uno.txt"; exit 1; }
  Q="$(en -d dev -At -c "select (t_t('b1')).deleted, (t_t('b2')).deleted, (t_t('b3')).deleted, (t_t('b3')).refund_bag_id = (t_t('b4')).refund_bag_id")"
  [ "$Q" = "t|t|f|t" ] || { echo "FALLO: eliminar a la vez ($modo) deja $Q"; exit 1; }
done
(cd "$REPO/webapp" && npx vite-node test/devoluciones-e-web-sql/sql/llamadas.ts) > "$TMP/llamadas.sql" || { echo "FALLO: llamadas.ts"; exit 1; }
aplicar dev "$TMP/llamadas.sql" "lo que manda el Worker"
grep -q "LLAMADAS VERDES" "$TMP/ap.txt" || { tail -5 "$TMP/ap.txt"; exit 1; }
aplicar dev "$RB" "la marcha atrás falla"
aplicar dev "$RB" "la marcha atrás no es idempotente"
huellas dev > "$TMP/despues"
diff "$TMP/antes" "$TMP/despues" > "$TMP/dif" || { echo "FALLO: la marcha atrás no deja la base como estaba"; head -5 "$TMP/dif"; exit 1; }
aplicar dev "$SQL" "web9_35 no se vuelve a aplicar"
# Otra versión del núcleo: no la pisa, ni al aplicar ni al volver atrás.
en -d dev -c "create or replace function public.web_personal_check_tx(p_fields jsonb, p_existing jsonb) returns void language plpgsql stable security definer set search_path = public as 'begin null; end'" >/dev/null
for f in "$SQL" "$RB"; do
  if en -d dev -f "$f" > "$TMP/ap.txt" 2>&1 || ! grep -q "No se toca" "$TMP/ap.txt"; then echo "FALLO: $(basename "$f") pisa otra versión del núcleo"; exit 1; fi
done

for caso in escritura-personal paridad-bandeja paridad2-registros; do
  base="regresion_$(echo "$caso" | tr -- - _)"
  montar "$base"
  aplicar "$base" "$SQL" "web9_35 no se aplica ($caso)"
  aplicar "$base" "$REPO/webapp/test/$caso/sql/casos.sql" "los casos de $caso con web9_35 puesta"
  grep -q "TODO VERDE" "$TMP/ap.txt" || { echo "FALLO: $caso"; tail -5 "$TMP/ap.txt"; exit 1; }
done
echo "web9_35 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez; web6_01, web9_01 y web9_09 siguen igual)"
