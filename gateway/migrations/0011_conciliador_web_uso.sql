-- 0011_conciliador_web_uso — la conciliación gratis del mes en Yala web (decisión de Jürgen, 18-dic-2026: «uno gratis al
-- mes, lo demás Pro»). La escribe y la lee solo el Worker de la web (`webapp/src/worker/conciliador.ts`), por el binding
-- `DRAFTS_DB`, que es esta misma D1; el gateway no la usa.
--
-- Una fila por persona: el mes en curso (`month_key`, `YYYY-MM` en su zona horaria) y la conciliación que gastó la gratis
-- de ese mes (`used_key`, `<cuenta principal>|<primer día del período>`). Volver a la MISMA conciliación (otro PDF, otro
-- intento) no gasta otra; una distinta en el mismo mes pide Yala Pro. Al cambiar de mes, la fila se reescribe con el mes
-- nuevo. Quien es Pro (`account_entitlements`, 0002) no deja fila.
--
-- Sin esta tabla la web no cuenta y deja conciliar como antes: no se rompe nada si se despliega el Worker primero.
-- Marcha atrás: `DROP TABLE IF EXISTS conciliador_web_uso;` (la web vuelve a dejar conciliar sin límite).
CREATE TABLE IF NOT EXISTS conciliador_web_uso (
  user_id   TEXT PRIMARY KEY,
  month_key TEXT NOT NULL,
  used_key  TEXT NOT NULL,
  used_at   INTEGER NOT NULL
);
