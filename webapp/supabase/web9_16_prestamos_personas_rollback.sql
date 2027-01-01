-- Marcha atrás de web9_16_prestamos_personas.sql (YAL-857): quita las dos funciones y la lectura de las dos columnas de la Bandeja. No
-- toca datos: los préstamos y los registros ya apuntados se quedan. Va ANTES que la marcha atrás de web9_13. Idempotente. La aplica Dan.

drop function if exists public.web_update_group_loan_date(text, uuid, timestamptz, text);
drop function if exists public.web_person_payment_account(text, uuid, uuid, jsonb, uuid, jsonb, text);
revoke select (split_settlement_id, approved_transaction_ref) on public.inbox_drafts from yala_mcp_reader;
