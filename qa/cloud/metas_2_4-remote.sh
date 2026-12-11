#!/usr/bin/env bash
# =====================================================================================================
# metas_2_4 · metas de ahorro (`savings_goals`), TREA y vencimiento (`accounts`) y marca de meta (`tx_items.meta_ref`), manifest v17, contra STAGING o PRODUCCIÓN, por la Management API de Supabase.
#
#   bash qa/cloud/metas_2_4-remote.sh <staging|production> state     → ¿existe la tabla y las tres columnas? ¿apply_delta la acepta?
#   bash qa/cloud/metas_2_4-remote.sh <staging|production> apply     → aplica metas_2_4_tables.sql
#   bash qa/cloud/metas_2_4-remote.sh <staging|production> rollback  → aplica metas_2_4_rollback.sql
#
# La migración ya trae su `begin`/`commit` y aborta entera si algo no es lo esperado (§2).
# Credencial: ~/Secrets/yala-supabase-mgmt/pat (PAT de la Management API; entra como `postgres`).
# =====================================================================================================
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  staging)    REF=fostjbbwstyuunmmefuk ;;
  production) REF=kefvaiymtgytemwbltlz ;;
  *) echo "uso: $0 <staging|production> <state|apply|rollback>"; exit 2 ;;
esac
ACTION="${2:-}"
PAT_FILE="${HOME}/Secrets/yala-supabase-mgmt/pat"
[ -f "$PAT_FILE" ] || { echo "falta $PAT_FILE"; exit 2; }
command -v jq >/dev/null || { echo "hace falta jq"; exit 2; }

sql() {  # $1 = fichero SQL o «-» (stdin) → respuesta JSON cruda de la API
  local body
  if [ "$1" = "-" ]; then body=$(jq -Rs '{query: .}'); else body=$(jq -Rs '{query: .}' <"$1"); fi
  curl -sS -X POST "https://api.supabase.com/v1/projects/$REF/database/query" \
    -H "Authorization: Bearer $(cat "$PAT_FILE")" -H "Content-Type: application/json" -d "$body"
}

state() {
  sql - <<'SQL' | jq -c '.'
select table_name, column_name, data_type, is_nullable from information_schema.columns
 where table_schema = 'public'
   and ((table_name = 'accounts' and column_name in ('annual_yield_rate', 'term_deposit_maturity'))
     or (table_name = 'tx_items' and column_name = 'meta_ref')
     or (table_name = 'savings_goals' and column_name in ('sync_id', 'target_amount', 'monthly_amount', 'account_ids_raw')))
 order by table_name, column_name
SQL
  sql - <<'SQL' | jq -c '.'
select proname, prosrc like '%''savings_goals''%' as acepta_metas from pg_proc
 where pronamespace = 'public'::regnamespace and proname in ('apply_delta', 'claim_account')
SQL
}

case "$ACTION" in
  state) state ;;
  apply) sql "$HERE/metas_2_4_tables.sql"; echo; state ;;
  rollback) sql "$HERE/metas_2_4_rollback.sql"; echo; state ;;
  *) echo "acción desconocida: $ACTION"; exit 2 ;;
esac
