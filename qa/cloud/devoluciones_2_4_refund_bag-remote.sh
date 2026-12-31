#!/usr/bin/env bash
# =====================================================================================================
# devoluciones_2_4 · la unión entre un gasto y sus devoluciones (`tx_items.refund_bag_id`), manifest v20, contra STAGING o PRODUCCIÓN, por la Management API de Supabase.
#
#   bash qa/cloud/devoluciones_2_4_refund_bag-remote.sh <staging|production> state     → ¿existe la columna? tipo y nullable
#   bash qa/cloud/devoluciones_2_4_refund_bag-remote.sh <staging|production> apply     → aplica devoluciones_2_4_refund_bag.sql
#   bash qa/cloud/devoluciones_2_4_refund_bag-remote.sh <staging|production> rollback  → aplica devoluciones_2_4_refund_bag_rollback.sql
#
# La migración ya trae su `begin`/`commit` y aborta entera si algo no es lo esperado (§3).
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
   and table_name = 'tx_items' and column_name = 'refund_bag_id'
 order by table_name, column_name
SQL
}

case "$ACTION" in
  state) state ;;
  apply) sql "$HERE/devoluciones_2_4_refund_bag.sql"; echo; state ;;
  rollback) sql "$HERE/devoluciones_2_4_refund_bag_rollback.sql"; echo; state ;;
  *) echo "acción desconocida: $ACTION"; exit 2 ;;
esac
