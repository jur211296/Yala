-- Marcha atrás de web9_28: quita `web_create_person` y devuelve a las cuatro funciones de corregir su puerta de siempre. No toca
-- datos: las personas añadidas y lo corregido se quedan. Idempotente. No abre transacción propia.

do $puerta$
declare
  v_sig text;
  v_def text;
begin
  foreach v_sig in array array[
    'public.web_update_group_expense(text,uuid,jsonb,jsonb,jsonb,text,text)',
    'public.web_delete_group_expense(text,uuid,text)',
    'public.web_delete_group_settlement(text,uuid,text)',
    'public.web_confirm_group_settlement(text,uuid,text)'] loop
    v_def := pg_get_functiondef(v_sig::regprocedure);
    if position('public.web_group_fix_guard(p_group_id)' in v_def) > 0 then
      execute replace(v_def, 'public.web_group_fix_guard(p_group_id)', 'public.web_group_write_guard(p_group_id)');
    end if;
  end loop;
end $puerta$;

drop function if exists public.web_group_fix_guard(text);
drop function if exists public.web_create_person(text, text, text, text, text, text, text);
