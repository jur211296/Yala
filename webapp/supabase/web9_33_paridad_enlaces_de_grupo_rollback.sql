-- Marcha atrás de web9_33: quita `list_group_invites`. No toca datos ni enlaces. La app vuelve a no enseñar la sección. Idempotente.
-- No abre transacción propia.

drop function if exists public.list_group_invites(text);
