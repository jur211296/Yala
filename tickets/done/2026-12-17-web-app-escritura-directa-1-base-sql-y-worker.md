---
id: 2026-12-17-web-app-escritura-directa-1-base-sql-y-worker
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
card: YAL-573
source: encargo 2026-12-17-web-app-escritura-directa-1-base-sql-y-worker (parte 1 de 9 de la escritura directa en Yala web)
---
# Yala web, escritura directa 1/9: base SQL y Worker

La web oficial registra y crea directo en la nube personal, sin pasar por la Bandeja del iPhone (decisión de Jürgen,
17-dic 17:30). Esta parte deja la base: nada de lo que ve la persona cambia todavía.

## Qué quedó

- **`webapp/supabase/web6_01_escritura_personal.sql`** (sin aplicar: lo aplica Dan). 17 funciones `web_*`, todas
  SECURITY DEFINER, con EXECUTE solo para `yala_web`. Cada una pasa primero por `web_personal_write_guard()`: token de la
  web con rol `yala_web`, cuenta completa y cuenta no congelada (`yala_account_reverting`). Escriben solo por
  `apply_delta`, por unidad de coherencia del manifest, con el HLC subido por encima del de la fila. Lo de Grupos y lo
  que nace de un pago programado no se toca desde aquí (`yala_not_allowed`). `yala_web` sigue sin INSERT, UPDATE ni
  DELETE en ninguna tabla, y `yala_mcp_reader` no cambia.
- **`web6_01_rollback.sql`**: quita el permiso y borra las 17 y sus funciones internas. Idempotente.
- **Worker**: `escrituraPersonal.ts` (reloj HLC c1 con nodo de la web, empaquetado por unidad, llamada a PostgREST,
  renovación del token viejo y mapa de errores) y `rutasEscritura.ts` (mapa vacío que llenan las partes 2 a 5). `app.ts`
  despacha ahí los POST registrados, solo con la nube completa. `egress.ts` admite las 17 funciones por nombre exacto.
- **Pruebas**: `webapp/test/escritura-personal/base.test.ts` (29, en vitest) y `sql/correr.sh` (79 comprobaciones
  contra un Postgres local y efímero con un `apply_delta` de imitación).

## Hecho cuando

`npm run typecheck`, `npm test` y `npx vite build` en verde en `webapp/`; cada función con su firma, su validación y su
`drop` en la marcha atrás. Cumplido el 17-dic.

## Pendiente fuera de esta parte

- Dan aplica `web6_01_escritura_personal.sql` en staging y, tras comprobarlo, en producción. Hasta entonces toda
  escritura responde 409 `escritura_apagada`.
- Comprobar en staging que el `apply_delta` real (su cuerpo no vive en el repo) funciona llamado desde una SECURITY
  DEFINER con el `auth.uid()` de la persona.
