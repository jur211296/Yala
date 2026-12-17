-- 0010_correo_tarjeta — la tarjeta (Live Activity) de un gasto del correo del banco (2.4, YAL-560, 2026-12-17).
--
-- Al entrar un gasto del correo del banco, el Worker abre una tarjeta en el iPhone por push-to-start. Si nadie la usa en
-- 5 minutos, el cron de cada minuto la retira y manda el aviso de siempre, que al mantenerlo pulsado deja aprobar. Código:
-- `src/mail/liveactivityCorreo/`. Todo depende de `LIVEACTIVITY_CORREO = "on"`; apagada, nadie lee ni escribe aquí.
--
-- `aviso` es el mismo JSON de `mail_drafts.payload`: hace falta para escribir el aviso a los 5 minutos, porque la app pudo
-- llevarse el borrador de la cola antes. Se borra (NULL) en cuanto la tarjeta se usa o el aviso sale. La fila entera se va
-- a las 24 h y con la cuenta (`deleteMailData`).
CREATE TABLE IF NOT EXISTS correo_tarjeta (
  user_id     TEXT NOT NULL,     -- sub de Supabase
  draft_id    TEXT NOT NULL,     -- `mail_drafts.id`
  abierta_en  INTEGER NOT NULL,  -- epoch ms en que se mandó abrir
  vence_en    INTEGER NOT NULL,  -- abierta_en + 5 min
  aviso       TEXT,              -- lo que dirá el aviso de respaldo; NULL cuando ya no hace falta
  usada_en    INTEGER,           -- epoch ms en que se tocó «Guardar» o «Editar»: ni cierre ni aviso
  resultado   TEXT,              -- 'guardado' | 'editado'
  cerrada_en  INTEGER,           -- reclama el cierre por push (uno solo lo manda)
  aviso_en    INTEGER,           -- reclama el aviso de respaldo (uno solo lo manda)
  PRIMARY KEY (user_id, draft_id)
);
CREATE INDEX IF NOT EXISTS idx_correo_tarjeta_vence ON correo_tarjeta (vence_en);

-- El token de push de cada tarjeta abierta, para retirarla. Aparte porque una cuenta puede tener iPhone y iPad: cada uno
-- abre su tarjeta y manda su token. El de un build de desarrollo lleva el prefijo `sandbox:` (como `applepay_pendiente`).
CREATE TABLE IF NOT EXISTS correo_tarjeta_actividad (
  user_id    TEXT NOT NULL,
  draft_id   TEXT NOT NULL,
  token      TEXT NOT NULL,
  creada_en  INTEGER NOT NULL,
  PRIMARY KEY (user_id, draft_id, token)
);
CREATE INDEX IF NOT EXISTS idx_correo_tarjeta_actividad_creada ON correo_tarjeta_actividad (creada_en);
