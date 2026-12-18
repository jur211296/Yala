Yala
# Yala web paridad: onboarding y alta de cuenta nueva desde cero en la web sin pasar por iOS (9/9)
---
toca: webapp/supabase/web7_05_onboarding_web.sql, webapp/supabase/web7_05_rollback.sql, webapp/src/worker/cloud.ts, webapp/src/worker/app.ts, webapp/src/worker/rutasEscritura.ts, webapp/src/client/App.tsx, webapp/src/client/app/Onboarding.tsx, webapp/src/client/app/onboarding.css, webapp/src/client/app/api.ts, webapp/src/client/i18n/areas/onboarding.ts, webapp/test/paridad/onboarding.test.ts, tickets/backlog/2026-12-17-web-app-paridad-9-onboarding-alta.md, tickets/done/2026-12-17-web-app-paridad-9-onboarding-alta.md
depende: Yala/web-app-paridad-8-correo-bancos-y-alertas
cierre: cierra-sola
esfuerzo: high
card: YAL-590
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 9 de 9 — cierre de los bloques de paridad de Yala web con iOS (autorizada por Jürgen en `t2460u`). Card YAL-590 (https://linear.app/yala-pe/issue/YAL-590). Depende de `Yala/web-app-paridad-8-correo-bancos-y-alertas`. Unas 2 h.

## Contexto
- Hoy `webapp/src/worker/cloud.ts` bloquea la entrada a cualquier usuario cuyo `profiles.kind` sea `none` (nunca activó la nube en iPhone) o `groups_only`, explicándole que primero debe activar la nube en iOS.
- Con toda la escritura directa y paridad ya lista en las partes anteriores, una persona nueva debe poder crear su cuenta con Apple o Google directo en la web, activar su cuenta en modo nube (`claim_account` → `profiles.kind = 'complete'`) y completar su onboarding (divisa preferida, cuentas iniciales y categorías base) sin tener que pasar primero por iOS.
- **Fuera de alcance explícito:** no implementar Mascota ni pasarela de cobro/suscripción Pro en web.

## Qué se pide
1. **SQL (`webapp/supabase/web7_05_onboarding_web.sql` y `web7_05_rollback.sql`):**
   - RPC cerrada `public.web_activate_cloud_account(p_device_id text, p_provider text)` (`security definer`, `GRANT EXECUTE` solo a `yala_web`, `REVOKE` a `public, anon, authenticated, yala_mcp_reader`) que valida `auth.uid()` + `yala_is_web_reader()` y delega en `public.claim_account` con `kind = 'complete'` (idempotente si la cuenta ya es `complete`, y promoviendo limpiamente desde `none` o `groups_only` sin pisar una cuenta congelada por reversa).
   - Bloque de verificación `DO $$ ... $$` y rollback idempotente. **No aplicar el SQL.**
2. **Worker (`webapp/src/worker/cloud.ts`, `app.ts`, `rutasEscritura.ts`):**
   - Permitir entrar al flujo de onboarding cuando `cloudKind` es `none` (en lugar de expulsar al usuario), exponiendo `POST /api/onboarding/activar` (llama a `web_activate_cloud_account`) y `POST /api/onboarding/completar` (guarda divisa preferida vía `web_apply_pref`, crea las cuentas iniciales vía `web_upsert_account` y marca onboarding completado).
3. **UI (`App.tsx`, `Onboarding.tsx`, `onboarding.css`, `api.ts`, `i18n/areas/onboarding.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para onboarding financiero web limpio (bienvenida → elegir divisa principal → crear primera(s) cuenta(s) con saldo inicial → entrar al Panel listo).
   - Si el usuario ya tenía cuenta `complete` (desde iOS o web), entra directo al Panel sin ver el onboarding.
4. **Pruebas (`webapp/test/paridad/onboarding.test.ts`):**
   - Verificación estática de `web7_05` + rollback, flujo completo de usuario nuevo (`none` → `complete` → divisa + cuenta inicial → Panel), y verificación de que usuarios existentes (`complete`) saltan directo al Panel.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Nota para Dan indicando aplicar `web7_05_onboarding_web.sql`.

## Qué NO hay que tocar
- No implementar Mascota ni pasarela de cobro/suscripción Pro en web.
- `gateway/`, `shared-core/`, `Yala/`, `YalaTests/`, `qa/`, permisos de `yala_mcp_reader`.
- No aplicar SQL ni desplegar.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-590`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0

Decidido antes de escribir código (2026-12-18, sesión semi; nadie contesta, se toma lo más robusto):

1. **Quién ve el alta.** Solo la cuenta sin nube (`none`). «Solo Grupos» sigue entrando como hoy (lote 3): el encargo
   dice que hoy se bloquea, pero el código la deja entrar desde el lote 3 — contradicción anotada, no se toca.
2. **Activar** (`web_activate_cloud_account`): SECURITY DEFINER, `yala_web` + `yala_is_web_reader()`, delega en
   `claim_account(p_device_id, p_provider, false, 'complete')` sin `p_recutover`. Rechaza la cuenta congelada por la
   vuelta a iCloud (`reverse_frozen_at` o `reverted_at`) con `yala_account_reverting`, antes de llamar. Proveedor solo
   `apple`, `google` o `email` (este último, el login con contraseña de staging). Device id: `web:<id de la sesión>`.
3. **Completar** necesita más de lo que nombra el encargo: sin categorías una cuenta nacida en la web no puede apuntar
   nada, y el saldo inicial es un registro de ajuste (`balance_adjustment_type = 'initial_balance'`) que web6_01 prohíbe.
   Se añade a web7_05 una función cerrada `web_onboarding_seed(p_rows, p_row_hlc)` que escribe en UNA transacción la
   semilla de categorías de iOS (11 categorías y 62 subcategorías, `is_default_seed`), las cuentas iniciales y su saldo
   inicial, **solo si la cuenta está virgen** (sin categorías propias, cuentas ni registros vivos): nunca se siembra
   encima de una cuenta con datos, la misma regla que iOS. Las cuentas pasan por `web_upsert_account`; la divisa
   principal, por `web_apply_pref` (`defaultCurrencyCode`), como pide el encargo.
4. **Estado del alta** (`web_onboarding_state()`): solo se pregunta al entrar con una cuenta `none`, para saber si
   web7_05 está aplicada (sin ella, «sin nube» como hoy). Quien activó y cerró el navegador antes de terminar vuelve al
   alta por una marca del Worker (`alta:<usuario>` en el KV, 30 días), no por una llamada a la base: así una cuenta
   completa de siempre no paga ni una llamada de más al entrar. La base guarda igual la última palabra: la semilla solo
   se escribe si la cuenta nació en la web y sigue vacía (`pendiente`). Corregido durante la sesión: la primera versión
   preguntaba en cada entrada y rompía 109 pruebas que cuentan las llamadas del login.
5. **La semilla sale de iOS**, generada de `CategorySeed.swift` y los `Localizable.strings` de los 16 idiomas de la web
   (`webapp/src/worker/semillaCategorias.ts`, con su generador en `webapp/scripts/`). «Sin categorías» siembra solo
   «Otros» (Ajuste de saldo y Transferencia), lo mínimo que iOS crea para poder poner un saldo inicial.
6. **Ficheros fuera del `toca:`**, necesarios: `session.ts` (marca de alta en la sesión y proveedor del login a medias),
   `escrituraPersonal.ts` (las tres funciones nuevas en la lista de RPC), `semillaCategorias.ts` y su generador,
   `test/paridad/sql/onboarding.sh` + casos (prueba de comportamiento contra Postgres local).
7. **Diseño:** Mobbin sin sesión iniciada y sin conector en esta sesión; Inspo solo trae landings. Patrón: una pregunta
   por pantalla sobre la tarjeta de entrada de Yala web, indicador de pasos, botón principal abajo y «Atrás».
