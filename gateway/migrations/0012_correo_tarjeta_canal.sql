-- 0012_correo_tarjeta_canal — el canal de difusión de cada tarjeta del correo y cómo terminó su cierre (2.4, YAL-760).
--
-- Aditiva: dos columnas que admiten NULL en `correo_tarjeta` (0010). Las filas que ya existan quedan con NULL en las dos.
-- Diseño: `docs/propuestas/live-activity-canales-ios18/propuesta.md`.
--
-- `canal_id`: el id que APNs da al crear el canal (base64, sin tamaño fijo). NULL: la tarjeta no tiene canal y se cierra con
-- el token de cada teléfono. Lo empieza a llenar la pieza 2 (YAL-761).
ALTER TABLE correo_tarjeta ADD COLUMN canal_id TEXT;

-- `cierre`: cómo terminó el cierre por push de la tarjeta que nadie usó. NULL: aún no se cerró, se usó, o la fila es de una
-- notificación única (no tiene tarjeta que cerrar).
--   'enviado'        había permiso de cierre y APNs aceptó el `end` en al menos un teléfono
--   'sin_permiso'    venció sin que llegara ningún permiso de cierre: pudo quedarse en pantalla
--   'enviado_tarde'  venció sin poder cerrarse y un permiso que llegó después la retiró
--   'fallido'        había permiso, pero APNs no aceptó ningún `end`
-- Las filas se borran a las 24 h de vencer, así que esto cuenta el último día:
--   SELECT cierre, COUNT(*) FROM correo_tarjeta WHERE cierre IS NOT NULL GROUP BY cierre;
ALTER TABLE correo_tarjeta ADD COLUMN cierre TEXT;
