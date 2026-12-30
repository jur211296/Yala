#!/bin/bash
# Prueba de comportamiento de web9_08 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad2-categorias/sql/correr.sh
# Reutiliza la imitación de Supabase de `test/escritura-personal/sql`, con favoritos, memoria de comercios y flujo de caja.
# Aplica web6_01, web7_01 y web9_08 dos veces, corre `casos.sql`, la marcha atrás dos veces y vuelve a aplicar. Termina con
# «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_08: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55498}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|favorite_payments|merchant_memory|cashflow_lines) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql" | sed "s/'savings_goals'\]/'savings_goals','favorite_payments','merchant_memory','cashflow_lines']/"
} > "$TMP/base.sql"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -q ERROR "$TMP/ap.txt"; then echo "$2"; grep -E "ERROR|LINE" "$TMP/ap.txt" | head -3; exit 1; fi; }
aplicar "$TMP/base.sql" "la imitación no monta"
aplicar "$S/web6_01_escritura_personal.sql" "web6_01 no se aplica"
SQL="$S/web9_08_paridad_categorias.sql"; RB="$S/web9_08_paridad_categorias_rollback.sql"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin web7_01"; exit 1; fi
aplicar "$S/web7_01_favoritos_escritura.sql" "web7_01 no se aplica"
aplicar "$SQL" "web9_08 no se aplica"
aplicar "$SQL" "web9_08 no es idempotente"
if ! $P -f "$D/casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
grep "TIEMPO" "$TMP/salida.txt" || true
# Dos pestañas a la vez: una mueve los registros de A a B y otra elimina B, que estaba vacía. La segunda espera y no la borra.
cat > "$TMP/web.sql" <<'SQL'
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
set role yala_web;
SQL
A=dddddddd-0000-0000-0000-0000000000a1; B=dddddddd-0000-0000-0000-0000000000b1
$P -f "$TMP/web.sql" -c "begin; select web_remove_category('subcategory', '$A', 'move', '$B', null, '2026-12-29T17:00:00.000Z-0000-0eb0000000000001'); select pg_sleep(2); commit;" > "$TMP/uno.txt" 2>&1 &
UNO=$!
sleep 0.7
$P -f "$TMP/web.sql" -c "select web_remove_category('subcategory', '$B', 'empty', null, null, '2026-12-29T17:00:00.000Z-0000-0eb0000000000002')" > "$TMP/dos.txt" 2>&1 || true
wait $UNO || { echo "FALLO: mover A a B"; head -3 "$TMP/uno.txt"; exit 1; }
grep -q yala_conflict "$TMP/dos.txt" || { echo "FALLO: eliminar B no vio lo que A le movía"; head -3 "$TMP/dos.txt"; exit 1; }
# El iPhone sube un límite nuevo mientras la web elimina la subcategoría que ese presupuesto cuenta: el límite se conserva.
C=dddddddd-0000-0000-0000-0000000000c1; T=77777777-0000-0000-0000-0000000000c1
$P -c "insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) select user_id, '$C', 'C', category_ref, hlc from public.subcategories where sync_id = '$B';
  insert into public.budgets (user_id, sync_id, name, currency_code, limit_amount, subcategory_ids, hlc) select user_id, '$T', 'P', 'PEN', 800, array['$C']::uuid[], hlc from public.subcategories where sync_id = '$B';" > /dev/null
$P -c "begin; update public.budgets set limit_amount = 900 where sync_id = '$T'; select pg_sleep(2); commit;" > /dev/null 2>&1 &
UNO=$!
sleep 0.7
$P -f "$TMP/web.sql" -c "select web_remove_category('subcategory', '$C', 'empty', null, null, '2026-12-29T17:00:00.000Z-0000-0eb0000000000003')" > "$TMP/dos.txt" 2>&1 || { echo "FALLO: eliminar C"; head -3 "$TMP/dos.txt"; exit 1; }
wait $UNO
[ "$($P -At -c "select limit_amount::int || '/' || coalesce(array_length(subcategory_ids, 1), 0) from public.budgets where sync_id = '$T'")" = "900/0" ] || { echo "FALLO: el límite del iPhone se pisó"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_08 no se vuelve a aplicar"
# Con web9_03 puesta (aquí, solo el nombre de una de sus funciones), la marcha atrás le deja la memoria de comercios.
$P -c "create function public.web_learn_merchants() returns void language sql as 'select'" > /dev/null
aplicar "$RB" "la marcha atrás falla con web9_03"
[ "$($P -At -c "select 'merchant_memory' = any (public.web_personal_entities())")" = t ] || { echo "FALLO: la marcha atrás le quita la tabla a web9_03"; exit 1; }
aplicar "$SQL" "web9_08 no se aplica tras web9_03"
echo "web9_08 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones y dos carreras; aplicar ×2, marcha atrás ×2 y otra vez)"
