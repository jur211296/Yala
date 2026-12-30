#!/bin/bash
# Prueba de comportamiento de web9_07 contra un Postgres 17 EFÍMERO y local (no toca Supabase).
#   bash webapp/test/paridad2-cuentas/sql/correr.sh
# Reutiliza la imitación de Supabase de `test/escritura-personal/sql`, con `favorite_payments`; aplica web6_01, web7_01 y la
# pieza de web7_05 que usa, web9_07 dos veces, corre `casos.sql`, la marcha atrás dos veces y vuelve a aplicar. Termina con
# «TODO VERDE» o con el primer «FALLO».
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$D/../../../.." && pwd)"; BASE="$REPO/webapp/test/escritura-personal/sql"; S="$REPO/webapp/supabase"
PGBIN="${PGBIN:-}"
for c in "$PGBIN" /opt/homebrew/opt/postgresql@17/bin /opt/homebrew/opt/postgresql@16/bin /opt/homebrew/bin /usr/local/bin; do
  [ -n "$c" ] && [ -x "$c/initdb" ] && PGBIN="$c" && break
done
[ -x "${PGBIN:-}/initdb" ] || { echo "web9_07: no encuentro initdb (exporta PGBIN)"; exit 2; }
TMP="$(mktemp -d)"; PORT="${PGPORT_PRUEBA:-55497}"
trap '"$PGBIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
LANG=C LC_ALL=C "$PGBIN/initdb" --locale=C -E UTF8 -A trust -U postgres -D "$TMP/data" >/dev/null
"$PGBIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
P="$PGBIN/psql -q -X -v ON_ERROR_STOP=1 -h $TMP -p $PORT -U postgres -d postgres"
{
  sed '/^-- (aquí correr.sh inserta/,$d' "$BASE/imitacion_supabase.sql"
  awk '/^CREATE TABLE (tx_items|inbox_drafts|accounts|categories|subcategories|tags|budgets|scheduled_payments|savings_goals|favorite_payments) /,/^\);/' "$REPO/supabase-staging.ddl" \
    | sed 's/--.*//' | sed "s/server_seq BIGINT NOT NULL/server_seq BIGINT NOT NULL DEFAULT nextval('public.seq')/"
  sed -n '/^-- (aquí correr.sh inserta/,$p' "$BASE/imitacion_supabase.sql" | sed "s/'savings_goals'\]/'savings_goals','favorite_payments']/"
} > "$TMP/base.sql"
aplicar() { if ! $P -f "$1" > "$TMP/ap.txt" 2>&1 || grep -q ERROR "$TMP/ap.txt"; then echo "$2"; grep -E "ERROR|LINE" "$TMP/ap.txt" | head -3; exit 1; fi; }
aplicar "$TMP/base.sql" "la imitación no monta"
aplicar "$S/web6_01_escritura_personal.sql" "web6_01 no se aplica"
SQL="$S/web9_07_paridad_cuentas.sql"; RB="$S/web9_07_paridad_cuentas_rollback.sql"
if $P -f "$SQL" > "$TMP/ap.txt" 2>&1; then echo "FALLO: se aplica sin web7_01 ni web7_05"; exit 1; fi
aplicar "$S/web7_01_favoritos_escritura.sql" "web7_01 no se aplica"
# De web7_05 solo hace falta `web_onboarding_cols_ok`.
awk '/^create or replace function public.web_onboarding_cols_ok/,/^\$\$;/' "$S/web7_05_onboarding_web.sql" > "$TMP/cols.sql"
aplicar "$TMP/cols.sql" "web_onboarding_cols_ok no se aplica"
aplicar "$SQL" "web9_07 no se aplica"
aplicar "$SQL" "web9_07 no es idempotente"
if ! $P -f "$D/casos.sql" > "$TMP/salida.txt" 2>&1; then grep -E "ERROR|FALLO" "$TMP/salida.txt" | head -3; exit 1; fi
grep -q "TODO VERDE" "$TMP/salida.txt" || { tail -5 "$TMP/salida.txt"; exit 1; }
grep "TIEMPO" "$TMP/salida.txt" || true
# Dos pestañas a la vez: una mueve A → B y otra elimina B, que estaba vacía. La segunda espera, ve lo que llegó y no borra.
cat > "$TMP/dos.sql" <<'SQL'
update public.profiles set reverse_frozen_at = null;
insert into public.accounts (user_id, sync_id, name, currency_code, hlc) values
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-0000000000a1', 'A', 'PEN', '2026-12-17T09:00:00.000Z-0000-0000000000000001'),
 ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-0000-0000-0000-0000000000b1', 'B', 'PEN', '2026-12-17T09:00:00.000Z-0000-0000000000000001');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, hlc)
 select '11111111-1111-1111-1111-111111111111', gen_random_uuid(), -1, 'PEN', '2026-12-13T05:00:00Z', 'aaaaaaaa-0000-0000-0000-0000000000a1', '2026-12-17T09:00:00.000Z-0000-0000000000000001' from generate_series(1, 5);
SQL
aplicar "$TMP/dos.sql" "las dos cuentas no se crean"
cat > "$TMP/web.sql" <<'SQL'
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
set role yala_web;
SQL
HB="$($P -At -f "$TMP/web.sql" -c "select t_h('aaaaaaaa-0000-0000-0000-0000000000b1')" | tail -1)"
$P -f "$TMP/web.sql" -c "begin; select web_remove_account('aaaaaaaa-0000-0000-0000-0000000000a1', 'aaaaaaaa-0000-0000-0000-0000000000b1', t_h('aaaaaaaa-0000-0000-0000-0000000000a1'), null, '2026-12-29T17:00:00.000Z-0000-0eb0000000000001'); select pg_sleep(2); commit;" > "$TMP/uno.txt" 2>&1 &
UNO=$!
sleep 0.7
$P -f "$TMP/web.sql" -c "select web_remove_account('aaaaaaaa-0000-0000-0000-0000000000b1', null, '$HB', null, '2026-12-29T17:00:00.000Z-0000-0eb0000000000002')" > "$TMP/dos.txt" 2>&1 || true
wait $UNO || { echo "FALLO: mover A a B"; head -3 "$TMP/uno.txt"; exit 1; }
grep -q yala_conflict "$TMP/dos.txt" || { echo "FALLO: eliminar B no vio lo que A le movía"; head -3 "$TMP/dos.txt"; exit 1; }
[ "$($P -At -c "select count(*) from public.tx_items t where t.account_ref = 'aaaaaaaa-0000-0000-0000-0000000000b1' and not t.deleted")" = 5 ] || { echo "FALLO: los registros no llegaron a B"; exit 1; }
aplicar "$RB" "la marcha atrás falla"
aplicar "$RB" "la marcha atrás no es idempotente"
aplicar "$SQL" "web9_07 no se vuelve a aplicar"
echo "web9_07 · TODO VERDE ($(grep -cE '^select t_(ok|expect)' "$D/casos.sql") comprobaciones y dos sesiones a la vez; aplicar ×2, marcha atrás ×2 y otra vez)"
