Yala
# Yala web: base SQL, RPCs cerradas y cliente Worker para escritura directa personal en Supabase (1/9)
---
toca: webapp/supabase/web6_01_escritura_personal.sql, webapp/supabase/web6_01_rollback.sql, webapp/src/worker/escrituraPersonal.ts, webapp/src/worker/rutasEscritura.ts, webapp/src/worker/app.ts, webapp/test/escritura-personal/base.test.ts, tickets/backlog/2026-12-17-web-app-escritura-directa-1-base-sql-y-worker.md, tickets/done/2026-12-17-web-app-escritura-directa-1-base-sql-y-worker.md
cierre: cierra-sola
esfuerzo: high
card: YAL-573
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Jürgen autorizó el 17-dic en el chat de Frank (decisiones `t2456u` y `t2457u`) que la versión oficial de Yala web permita registrar, crear, editar y borrar movimientos y elementos directo en Supabase, sin depender de pasar por la Bandeja del iPhone. Card YAL-573 (https://linear.app/yala-pe/issue/YAL-573). Parte 1 de 9 (base SQL + cliente Worker). Unas 2 h.

## Contexto
- Hoy la web lee las tablas personales con el rol de lectura y solo escribe directo en Grupos (`webapp/supabase/web3_02_grupos_escritura.sql`, rol `yala_web`, RPCs cerradas `security definer` que delegan en `apply_group_delta`).
- El motor de sincronización personal del iPhone (`gateway/src/sync/routes.ts`, `gateway/src/sync/manifest.ts`, `capability_manifest.json` v18) escribe en las 17 tablas personales a través de `public.apply_delta(p_entity, p_sync_id, p_op, p_fields, p_field_hlcs, p_row_hlc, p_schema_version)`, con `p_fields` anidado por unidad de coherencia (`money` y `tx_split` en `tx_items`, `budget` en `budgets`, `split` en `scheduled_payments`), HLC c1 acotado por el trigger `cap_future_hlc()` (`qa/cloud/hlc01_cap_future_hlc.sql`) y `server_seq` automático para que el iPhone baje los cambios en su siguiente `/sync/pull`.
- Además, cuando `profiles.reverse_frozen_at` está estampado (cuenta en reversa/modo iCloud), el backend personal está congelado y toda escritura personal debe rechazarse (409 `yala_account_reverting`), igual que en `/sync/push`.
- `yala_mcp_reader` (conector de Claude) debe seguir 100% solo lectura y `yala_web` debe mantener CERO permisos directos de INSERT/UPDATE/DELETE en tablas.

## Qué se pide
1. **`webapp/supabase/web6_01_escritura_personal.sql` y `webapp/supabase/web6_01_rollback.sql`** (idempotentes y aditivos, siguiendo el estilo exacto de `web3_02_grupos_escritura.sql`):
   - Guard común `public.web_personal_write_guard()` (`security definer`, sin `EXECUTE` público): exige `auth.uid() is not null`, `public.yala_is_web_reader()`, `profiles.kind = 'complete'` y `profiles.reverse_frozen_at is null` (si está congelado, `raise exception 'yala_account_reverting' using errcode = 'P0001'`).
   - RPCs cerradas `security definer` con `GRANT EXECUTE ... TO yala_web` y `REVOKE EXECUTE ... FROM public, anon, authenticated, yala_mcp_reader`, que validan parámetros e invariantes de dominio y delegan la escritura en `public.apply_delta`:
     - `web_upsert_tx_item`, `web_delete_tx_item`, `web_create_transfer` (atómica: crea el par de `tx_items` enlazados en la misma transacción)
     - `web_update_inbox_draft`, `web_approve_inbox_draft` (atómica: valida borrador pendiente, inserta el `tx_item` vía `apply_delta` y marca el borrador aprobado en la misma transacción), `web_discard_inbox_draft`
     - `web_upsert_account`, `web_archive_account`
     - `web_upsert_category`, `web_upsert_subcategory`, `web_upsert_tag`
     - `web_upsert_budget`, `web_delete_budget`
     - `web_upsert_savings_goal`, `web_delete_savings_goal`
     - `web_upsert_scheduled_payment`, `web_delete_scheduled_payment`
   - Bloque final de verificación `DO $$ ... $$` que aborte con `raise exception` si `yala_web` no tiene `EXECUTE` en todas las RPCs, si `yala_web` tiene algún permiso directo INSERT/UPDATE/DELETE en tablas personales, o si `anon`/`authenticated`/`yala_mcp_reader` pueden ejecutar cualquiera de estas RPCs.
   - Rollback `web6_01_rollback.sql` igual de idempotente que revierte permisos y elimina las funciones.
2. **Capa Worker reutilizable (`webapp/src/worker/escrituraPersonal.ts`, `webapp/src/worker/rutasEscritura.ts`, `webapp/src/worker/app.ts`):**
   - Generador de HLC c1 válido (compatible con `cap_future_hlc()`) con identificador de nodo web.
   - Empaquetador de campos por unidad de coherencia alineado con `capability_manifest.json` (`money`, `tx_split`, `budget`, `split` y singletons).
   - Cliente RPC contra Supabase PostgREST con el token `yala_web` de la sesión (renovación automática 1 vez si el token llevaba el rol viejo `yala_mcp_reader`, igual que `groupsWrite.ts`), y mapeo limpio de errores (`yala_account_reverting` → 409, `role`, `invalid` → 400, `not_found` → 404, `rate` → 429, `upstream` → 503).
   - Dejar `rutasEscritura.ts` conectado en `app.ts` listo para que las partes 2 a 5 registren sus endpoints POST sin chocar en `app.ts`.
3. **Pruebas (`webapp/test/escritura-personal/base.test.ts`):**
   - Verificación estática del SQL y rollback (todas las RPCs, `security definer`, `set search_path`, `REVOKE` a `yala_mcp_reader`/`anon`/`authenticated`, `GRANT EXECUTE` solo a `yala_web`, guard de `reverse_frozen_at`).
   - Pruebas unitarias de generación HLC c1, empaquetado de grupos de coherencia, renovación de token y mapeo de errores (incluido 409 congelado).

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Cada RPC tiene su firma documentada, validación de dominio y su correspondiente `drop function` en el rollback.
- Nota clara en el PR y en el cierre para que Dan aplique `web6_01_escritura_personal.sql` en staging y luego en producción antes de activar la escritura directa.

## Qué NO hay que tocar
- `gateway/`, `shared-core/`, `mcp/`, `Yala/`, `YalaTests/`, `YalaUITests/`, `qa/`, `panel/`, `marketing/`: solo lectura.
- No apliques ningún SQL ni corras `ciclo_staging.py` ni nada contra Supabase o Cloudflare.
- No toques permisos de `yala_mcp_reader` ni los SQL anteriores (`web0_01`..`web5_01`).

## Reglas operativas
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-573`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

1. **Firma de las RPC:** `(p_sync_id uuid, p_fields jsonb, p_row_hlc text)`; sin `p_field_hlcs`. La base pone el mismo HLC a todas las unidades tocadas. Menos superficie y el cliente no puede mandar relojes distintos por unidad.
2. **HLC:** la web genera un c1 con nodo propio. Si la fila ya tiene un reloj igual o mayor (iPhone adelantado, tope +60 s), la base lo sube justo por encima (`web_personal_hlc_lift`). Sin eso, `apply_delta` dejaría en `noop` una edición hecha después de leer la fila.
3. **Invariante de emisión en la base** (`web_personal_check_fields`): grupos de coherencia enteros, unidades sueltas con su propio nombre, sin columnas del servidor, números finitos. En `/sync/push` vive solo en el gateway, y la web no pasa por el gateway.
4. **Lo que es de Grupos o de un pago programado no se toca** (registros y borradores del puente, borradores de pagos programados, pagos programados de grupo): `yala_not_allowed`. Replicar sus efectos laterales no cabe en la parte 1.
5. **Pata de transferencia:** no cambia importe, cuenta ni divisa; borrar una borra las dos.
6. **Descartar = `status_raw = 'rejected'`**, como `DraftService.reject`; no se borra.
7. **Errores del Worker:** se añaden `not_allowed` (403) y `conflict` (409) a los del encargo.
8. **Egress:** el Worker solo sale por la lista cerrada (`egress.ts`, fuera del `toca:`). Se añade UNA regla: `POST /rest/v1/rpc/web_<operación>` solo para las 17 funciones. Sin ella el cliente no funciona; anotado en «Decidido sin consultar».
9. **`app.ts`:** solo despacha `POST /api/escribir/*` a `rutasEscritura.ts` (mapa vacío); las partes 2 a 5 añaden sus rutas allí sin tocar `app.ts`.
