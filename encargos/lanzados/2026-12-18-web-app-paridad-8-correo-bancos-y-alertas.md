Yala
# Yala web paridad: configurar correo automático de bancos, reglas de captura y alertas/notificaciones (8/9)
---
toca: webapp/supabase/web7_04_notificaciones_escritura.sql, webapp/supabase/web7_04_rollback.sql, gateway/src/web/mailSettings.ts, gateway/src/index.ts, webapp/wrangler.toml, webapp/src/worker/env.ts, webapp/src/worker/rutasEscritura.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/ajustes/CorreoYAlertas.tsx, webapp/src/client/i18n/areas/ajustes.ts, webapp/test/paridad/correo-alertas.test.ts, tickets/backlog/2026-12-17-web-app-paridad-8-correo-bancos-y-alertas.md, tickets/done/2026-12-17-web-app-paridad-8-correo-bancos-y-alertas.md
depende: Yala/web-app-paridad-7-panel-preferencias-perfil
cierre: cierra-sola
esfuerzo: high
card: YAL-589
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 8 de 9 de paridad de Yala web con iOS (autorizada por Jürgen en `t2460u`). Card YAL-589 (https://linear.app/yala-pe/issue/YAL-589). Depende de `Yala/web-app-paridad-7-panel-preferencias-perfil`. Unas 2 h.

## Contexto
- El correo automático de bancos (`auto+<code>@yalainbox.com`) y el estado de confirmación de Gmail viven en el gateway (`gateway/src/mail/address.ts`, `gateway/src/mail/routes.ts`), las reglas de captura por cuenta en `accounts` (`qa/cloud/g34_01_account_capture_rules.sql`) y las alertas/recordatorios en `notification_items` (`capability_manifest.json` v18).
- Hoy el usuario solo puede configurar esto desde iOS; esta parte 8 lo trae a Configurar en la web.

## Qué se pide
1. **SQL (`webapp/supabase/web7_04_notificaciones_escritura.sql` y `web7_04_rollback.sql`):**
   - RPCs cerradas `web_upsert_notification_item` y `web_delete_notification_item` (`security definer`, `web_personal_write_guard()`, delegando en `public.apply_delta` sobre `notification_items`, `GRANT EXECUTE` solo a `yala_web`, verificación `DO $$ ... $$` y rollback idempotente). **No aplicar el SQL.**
2. **Gateway (`gateway/src/web/mailSettings.ts`, `gateway/src/index.ts`, `webapp/wrangler.toml`, `webapp/src/worker/env.ts`):**
   - Nuevo `WorkerEntrypoint` `WebMailSettings` (service binding `GATEWAY_WEB_MAIL`) que valida el JWT `yala_web` y expone obtener/crear la dirección `auto+<code>@yalainbox.com` y leer el estado de confirmación de reenvío de Gmail, reutilizando `gateway/src/mail/address.ts` y `store.ts` sin tocar rutas iOS.
3. **Worker y UI (`rutasEscritura.ts`, `api.ts`, `Configurar.tsx`, `ajustes/CorreoYAlertas.tsx`, `i18n/areas/ajustes.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para pantallas de configuración de correo automático (copiar dirección + instrucciones de reenvío + estado) y gestión de alertas/recordatorios.
   - Rutas POST/GET para ver/activar correo de bancos, editar reglas de captura automática por cuenta (vía `web_upsert_account`) y crear/editar/activar/borrar alertas y recordatorios (`notification_items`).
4. **Pruebas (`webapp/test/paridad/correo-alertas.test.ts`):**
   - Verificación estática de `web7_04` + rollback, flujo de dirección de correo bancario (con stubs), reglas de captura y CRUD de alertas.

## Cómo se sabe que está bien
- `npm run typecheck` y `npm test` en `gateway/` y `webapp/` + `npx vite build` en `webapp/` en verde.
- Nota para Dan: aplicar `web7_04_notificaciones_escritura.sql` y desplegar `gateway` (con `WebMailSettings`) antes que `webapp` (con `GATEWAY_WEB_MAIL`).

## Qué NO hay que tocar
- `Yala/`, `YalaTests/`, `qa/`, permisos de `yala_mcp_reader`, correos reales ni secretos.
- No aplicar SQL ni desplegar.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-589`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo semi sin nadie delante): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · Tamaño** → cabe en un PR (~15 ficheros, unas 2-3 h). No se parte.
Por qué: SQL + una entrada del gateway + rutas + una hoja; todo tiene molde (web7_01, WebAIGateway, Favoritos).

**D1 · Dónde vive la entrada `WebMailSettings`** → en `gateway/src/worker.ts`, junto a `WebGroupsReader`/`WebAIGateway`, con la lógica en `gateway/src/web/mailSettings.ts`; `gateway/src/index.ts` no se toca.
Por qué: el `main` del gateway es `worker.ts` (`cloudflare:workers` no existe en Node; `index.ts` es lo que importan los tests). Contradice el `toca:` del encargo: se anota en el cierre. Alternativa descartada: exportarla desde `index.ts`, que rompería los tests del gateway.

**D2 · Interruptor de la entrada** → `WEB_MAIL_SETTINGS = "on"` en staging y en producción (`gateway/wrangler.toml`), como `WEB_GROUPS_*`.
Por qué: crear la dirección es gratis y es lo mismo que ya hace el iPhone; apagado responde `disabled` y la web dice «no disponible». Alternativa descartada: «off» en producción, que dejaría la función muerta tras el deploy de Dan.

**D3 · Qué expone la entrada** → `estado(token)` (lee sin crear) y `activar(token)` (crea si hace falta), las dos con la dirección, la última recepción y la confirmación de Gmail (código y enlace, 24 h). Solo token `yala_web`.
Por qué: un GET no debe crear la dirección; `yala_mcp_reader` es el conector y `authenticated` se saltaría App Attest.

**D4 · Lectura de alertas** → una tercera función `web_list_notification_items()` además de upsert/delete.
Por qué: `yala_mcp_reader` no tiene SELECT en `notification_items` (mcp0_01) y no se le dan permisos nuevos; mismo molde que favoritos.

**D5 · `web_personal_entities()`** → web7_04 lee la lista actual y añade `notification_items` (no la reescribe fija); su marcha atrás la quita y deja lo demás.
Por qué: así el orden entre web7_01 y web7_04 no importa y ninguna marcha atrás borra lo de la otra.

**D6 · Dominio de alertas en la base** → la web solo crea `custom`; no cambia `type_raw`; cada tipo solo deja tocar lo que la app deja (nombre/ícono/color solo custom; texto en endOfDay/lunchTime/custom; días en dailyReport/custom; reporte en los tres reportes y las dos columnas juntas; hora en todos menos groups); borrar solo custom.
Por qué: una semilla creada desde la web se fundiría por tipo en el iPhone; cambiar `type_raw` deja columnas de reporte viejas (guardia de `EntityEmissionMap`).

**D7 · Reglas de captura** → ruta `/api/correo/reglas` que lee `capture_rules_raw` de la cuenta, conserva las entradas que no entiende (como `encode(preservingUnknownFrom:)` de la app) y escribe por `web_upsert_account`. Tope 30 reglas, 60 caracteres. Sin SQL nuevo.
Por qué: el encargo pide `web_upsert_account`, que ya acepta la columna; perder reglas de una versión futura borraría las de todos los aparatos.

**D8 · Rutas en el Worker** → en `RUTAS_DE_ESCRITURA` (nube completa), con dos ficheros nuevos (`escrituraAlertas.ts`, `correoBanco.ts`) y un campo opcional `gatewayCorreo` en `PeticionDeEscritura` que monta `app.ts`. Fuera del `toca:`: `app.ts`, `escrituraPersonal.ts` (lista de funciones), los dos ficheros nuevos y `gateway/src/env.ts`/`wrangler.toml`.
Por qué: mismo molde que el resto de escrituras; el token y su renovación ya están resueltos ahí. Una cuenta «solo Grupos» no ve estas filas.

**D9 · Copy honesto sobre el correo** → la hoja dice que lo leído llega a la Bandeja cuando Yala abre en el iPhone.
Por qué: el gateway deja los borradores del correo en D1 y solo el iPhone los recoge (`GET /mail/drafts`); la web no los lee.

**D10 · Mobbin** → se intenta con Claude in Chrome; si no hay sesión, referencia = la propia app iOS y las hojas existentes de Ajustes, y se anota.

**D11 · Pruebas** → `correo-alertas.test.ts` (estática del SQL, rutas de punta a punta con stubs del binding y la nube de imitación, reglas de captura, CRUD de alertas, textos en 16 idiomas) + prueba de comportamiento del SQL contra un Postgres local efímero (`test/paridad/sql/alertas.sh`), como la de web7_01.

Nada de esto es un ADR nuevo: son decisiones de este lote, viven aquí y en el PR.
