-- Marcha atrás de web9_34_paridad_saldo_inicial_cuotas. No borra datos: las partes ya guardadas se quedan y el iPhone las sigue
-- viendo. Idempotente.
drop function if exists public.web_split_initial_balance(uuid, numeric, numeric, jsonb, text);
