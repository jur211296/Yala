Yala
# Yala web paridad: gestión completa de Grupos, gastos, pagos y miembros (5/9)
---
toca: webapp/supabase/web7_02_grupos_gestion.sql, webapp/supabase/web7_02_rollback.sql, gateway/src/web/groupsWriter.ts, gateway/test/web-groups-writer.test.ts, webapp/src/worker/groupsWrite.ts, webapp/src/worker/app.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GastoGrupo.tsx, webapp/src/client/app/GrupoResumen.tsx, webapp/src/client/app/grupos-detalle.css, webapp/src/client/i18n/areas/grupos.ts, webapp/test/paridad/grupos-gestion.test.ts, tickets/backlog/2026-12-17-web-app-paridad-5-grupos-completo.md, tickets/done/2026-12-17-web-app-paridad-5-grupos-completo.md
depende: Yala/web-app-paridad-4-dividir-boleta
cierre: cierra-sola
esfuerzo: high
card: YAL-586
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 5 de 9 de paridad de Yala web con iOS (autorizada por Jürgen en `t2460u`). Card YAL-586 (https://linear.app/yala-pe/issue/YAL-586). Depende de `Yala/web-app-paridad-4-dividir-boleta`. Unas 2 h.

## Contexto
- Hoy la web solo permite agregar gastos nuevos, apuntar pagos y crear enlaces de invitación (`web3_02_grupos_escritura.sql`, `WebGroupsWriter`).
- En `supabase-groups-staging.ddl` ya existen las RPCs de dominio: `create_group`, `apply_group_delta`, `approve_member`, `remove_member`, `leave_group`, `revoke_invite` y `update_member_display_name`.

## Qué se pide
1. **SQL (`webapp/supabase/web7_02_grupos_gestion.sql` y `web7_02_rollback.sql`):**
   - RPCs cerradas `security definer` para `yala_web` (mismo patrón estricto de `web3_02`, con `yala_is_web_reader()` y `is_group_writer`/`is_group_admin` según corresponda, cero grants directos en tablas y `yala_mcp_reader` intacto):
     - `web_create_group`, `web_update_group` (editar nombre/ícono/divisa o archivar)
     - `web_update_group_expense`, `web_delete_group_expense`, `web_delete_group_settlement` (delegando en `apply_group_delta`)
     - `web_approve_group_member`, `web_remove_group_member`, `web_leave_group`, `web_revoke_group_invite`, `web_update_group_member_name`
   - Bloque de verificación `DO $$ ... $$` y rollback idempotente. **No aplicar el SQL.**
2. **Gateway y Worker (`gateway/src/web/groupsWriter.ts`, `webapp/src/worker/groupsWrite.ts`, `app.ts`):**
   - Ampliar `WebGroupsWriter` y las rutas POST de la web para crear/editar/archivar grupos, editar/borrar gastos y pagos y gestionar miembros/invitaciones.
3. **UI (`Grupos.tsx`, `GastoGrupo.tsx`, `GrupoResumen.tsx`, `grupos-detalle.css`, `api.ts`, `i18n/areas/grupos.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para creación/edición de grupos, gestión de miembros/roles y edición/borrado de gastos compartidos.
   - Botón «Nuevo grupo», ajustes del grupo (editar/archivar/salir), aprobar/remover miembros, revocar invitaciones, y editar/borrar gastos y pagos existentes con confirmación.
4. **Pruebas (`gateway/test/web-groups-writer.test.ts`, `webapp/test/paridad/grupos-gestion.test.ts`):**
   - Verificación estática de `web7_02` + rollback, pruebas de `WebGroupsWriter` y rutas web.

## Cómo se sabe que está bien
- `npm run typecheck` y `npm test` en `gateway/` y `webapp/` + `npx vite build` en `webapp/` en verde.
- Nota para Dan: aplicar `web7_02_grupos_gestion.sql` y desplegar `gateway` antes que `webapp`.

## Qué NO hay que tocar
- `Yala/`, `YalaTests/`, `qa/`, permisos de `yala_mcp_reader`, ni datos reales.
- No aplicar SQL ni desplegar.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-586`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass, 2026-12-18)

1. **Dónde se valida.** Once funciones `security definer` en `web7_02`, cada una con su guarda antes de escribir; las de miembros e invitaciones delegan en las RPCs de la app (`approve_member`, `remove_member`, `leave_group`, `revoke_invite`, `update_member_display_name`, `create_group`), así quién-puede-qué es idéntico al iPhone. Las de contenido delegan en `apply_group_delta`.
2. **Editar un gasto = como `GroupExpenseService.updateExpense`**: se borran todas las cuotas vivas y se crean otras con ids nuevos, todo en una transacción. Si `apply_group_delta` descarta algo por reloj → `yala_conflict` y no se escribe nada (nunca un gasto con cuotas mezcladas).
3. **Borrar un gasto** se niega si hay un pago confirmado del grupo con fecha ≥ la del gasto (regla iOS `expenseHasAssociatedSettlements`). Saldo inicial: ni se edita ni se borra desde la web.
4. **Archivar/desarchivar y meta del grupo**: solo admin (política UPDATE de `split_groups`); columnas nombre, ícono, color, divisa, archivado. Un grupo archivado se puede desarchivar y abandonar desde la web; el resto de escrituras sigue bloqueado como hasta ahora.
5. **Revocar invitaciones necesita verlas**: la web no lee `group_invites`, así que añado `web_list_group_invites` (solo admin, enlaces vivos). Es una función más de las diez que pide el encargo; `web_revoke_group_invite` recibe también el grupo para no revocar enlaces de otro grupo.
6. **Id de grupo nuevo**: `SplitGroup-<UUID en mayúsculas>`, como la app; defaults de la app (ícono `person.2.fill`, color `#8B5CF6`, reparto igual).
7. **Fuera del `toca:`**, mínimos y necesarios: `gateway/src/worker.ts` (los métodos nuevos de `WebGroupsWriter` viven ahí), `webapp/src/worker/groups.ts` (el detalle tiene que exponer claves de partes, pendientes y si soy admin para poder editar y aprobar), y `.claude/rules/gateway-attest.md` si su mapa de operaciones exige la fila nueva.
8. **Mobbin**: sin sesión iniciada en el Chrome de la sesión; no se entra con credenciales. Referencia: las pantallas de la app iOS (`GroupSettingsView`, `GroupMembersView`) y el copy de `Yala/Resources/*.lproj`, más las piezas existentes de la web (`Hoja`, `.psegs`, `det-sheet`).
9. **Textos**: área nueva en `i18n/areas/grupos.ts` (`TEXTOS_GESTION`, 16 idiomas), con el copy de la app donde existe.
10. **Avisos push**: editar/borrar gasto o pago avisa al grupo como hoy el alta (`composeGroupNotice`); las operaciones de miembros no avisan desde la web (las RPCs de la app tampoco lo hacen por sí solas).
