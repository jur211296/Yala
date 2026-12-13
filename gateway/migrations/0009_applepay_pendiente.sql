-- 0009_applepay_pendiente — el pago de Apple Pay que el teléfono ya conoce, para no avisar dos veces (2.4, 2026-12-12).
--
-- Al pagar con Apple Pay, la automatización de Wallet corre el intent de Yala, que deja el pago en su cola local y, si
-- puede, lo registra aquí (`POST /mail/applepay-pendiente`). Cuando llega el correo del banco de ese mismo pago, el
-- Worker lo deja en la cola de siempre (`mail_drafts`) pero NO manda la notificación del banco: Yala ya avisó por
-- Apple Pay. Decisión de Jürgen del 12-dic (08:24): el doble aviso se resuelve en el servidor, no en el teléfono.
--
-- D1 y no KV: el correo del banco llega segundos después del pago y la lectura tiene que ver el registro al momento.
--
-- Lo que se guarda es lo mínimo para emparejar: importe con signo, moneda (NULL si el símbolo era ambiguo), comercio
-- recortado a 40, últimos 4 de la tarjeta, la hora del pago y el huso del teléfono. Ni el nombre de la tarjeta ni nada
-- más. Vive 6 h (`expires_at`, la ventana fuerte del emparejador) y se borra con la cuenta (`deleteMailData`).
--
-- Las columnas de la pieza 2b (actualizar y cerrar la tarjeta de la Live Activity por push) ya están aquí, sin usar,
-- para que se aplique UNA sola migración: el token de la actividad, el estado que la app quiere mostrar al confirmar el
-- banco y el de vencer (JSON que el servidor guarda tal cual y no interpreta), cuándo vence y cuándo se cerró.
CREATE TABLE IF NOT EXISTS applepay_pendiente (
  user_id              TEXT NOT NULL,              -- sub de Supabase, del JWT
  id                   TEXT NOT NULL,              -- la referencia de la cola del teléfono (`referenciaApplePay`)
  amount               REAL NOT NULL,              -- con signo: gasto negativo
  currency             TEXT,                       -- ISO 4217, o NULL si Apple Pay dio un símbolo ambiguo
  merchant             TEXT,                       -- como lo manda Apple Pay, recortado a 40
  last4                TEXT,                       -- últimos 4 de la tarjeta, si la automatización los pasa
  paid_at              INTEGER NOT NULL,           -- epoch ms del pago (la hora del intent)
  utc_offset_min       INTEGER NOT NULL DEFAULT 0, -- huso del teléfono: el día del pago se cuenta en su calendario
  created_at           INTEGER NOT NULL,           -- epoch ms en que llegó al servidor
  expires_at           INTEGER NOT NULL,           -- paid_at + 6 h: después ya no empareja y se borra
  confirmado_en        INTEGER,                    -- epoch ms en que un correo del banco casó con él (uno a uno)
  -- Pieza 2b: se guardan tal cual, sin interpretar.
  activity_push_token  TEXT,
  estado_confirmado    TEXT,
  estado_vencido       TEXT,
  vence_en             INTEGER,
  cerrado_en           INTEGER,
  PRIMARY KEY (user_id, id)
);
CREATE INDEX IF NOT EXISTS idx_applepay_pendiente_user ON applepay_pendiente (user_id, paid_at);
CREATE INDEX IF NOT EXISTS idx_applepay_pendiente_expires ON applepay_pendiente (expires_at);
