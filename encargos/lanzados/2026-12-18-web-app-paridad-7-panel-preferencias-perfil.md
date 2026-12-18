Yala
# Yala web paridad: personalizar Panel, preferencias y tarjeta de perfil sincronizados con iOS (7/9)
---
toca: webapp/supabase/web7_03_preferencias_escritura.sql, webapp/supabase/web7_03_rollback.sql, webapp/src/worker/rutasEscritura.ts, webapp/src/worker/lecturas/preferencias.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Panel.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/preferencias.ts, webapp/src/client/i18n/areas/panel.ts, webapp/src/client/i18n/areas/preferencias.ts, webapp/test/paridad/preferencias-panel.test.ts, tickets/backlog/2026-12-17-web-app-paridad-7-panel-preferencias-perfil.md, tickets/done/2026-12-17-web-app-paridad-7-panel-preferencias-perfil.md
depende: Yala/web-app-paridad-6-cuotas
cierre: cierra-sola
esfuerzo: medium
card: YAL-588
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 7 de 9 de paridad de Yala web con iOS (autorizada por Jürgen en `t2460u`). Card YAL-588 (https://linear.app/yala-pe/issue/YAL-588). Depende de `Yala/web-app-paridad-6-cuotas`. Unas 2 h.

## Contexto
- En Supabase las preferencias sincronizadas entre dispositivos se escriben mediante `public.apply_pref` (tabla `user_prefs`, par `{key, value, hlc}`, respetando `profiles.reverse_frozen_at`).
- Hoy la web solo lee preferencias (`webapp/src/worker/lecturas/preferencias.ts`) y guarda algunos ajustes solo en local; esta sesión las sincroniza bidireccionalmente con iOS.

## Qué se pide
1. **SQL (`webapp/supabase/web7_03_preferencias_escritura.sql` y `web7_03_rollback.sql`):**
   - RPC cerrada `public.web_apply_pref(p_key text, p_value jsonb, p_hlc text)` (`security definer`, `GRANT EXECUTE ... TO yala_web`, `REVOKE ... FROM public, anon, authenticated, yala_mcp_reader`), protegida por `web_personal_write_guard()` y con **lista blanca explícita** de claves seguras de Panel, preferencias (divisa preferida, tema, formato, idioma, periodo por defecto, orden/visibilidad de widgets) y tarjeta de perfil (nombre, alias, avatar/ícono), delegando en `public.apply_pref`.
   - Bloque de verificación `DO $$ ... $$` y rollback idempotente. **No aplicar el SQL.**
2. **Rutas Worker y Cliente (`rutasEscritura.ts`, `lecturas/preferencias.ts`, `api.ts`, `preferencias.ts`):**
   - `POST /api/preferencias/guardar`: guarda una o varias claves permitidas vía `web_apply_pref` con HLC c1 válido.
3. **UI (`Panel.tsx`, `panel/Tarjetas.tsx`, `Configurar.tsx`, `i18n/areas/panel.ts`, `preferencias.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para personalización de widgets del dashboard (mostrar/ocultar y reordenar) y editor de tarjeta de perfil/preferencias.
   - En `Panel.tsx`: modo «Personalizar Panel» para elegir qué widgets ver y en qué orden, guardado directo en la nube.
   - En `Configurar.tsx`: editar preferencias sincronizadas y tarjeta de perfil con guardado directo en Supabase.
4. **Pruebas (`webapp/test/paridad/preferencias-panel.test.ts`):**
   - Verificación estática de `web7_03` + rollback (incluyendo rechazo de claves fuera de lista blanca), orden/visibilidad de widgets y sincronización de preferencias/perfil.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Nota para Dan indicando aplicar `web7_03_preferencias_escritura.sql`.

## Qué NO hay que tocar
- `gateway/`, `shared-core/`, `Yala/`, `YalaTests/`, `qa/`, permisos de `yala_mcp_reader`.
- No aplicar SQL ni desplegar.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-588`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en semi, sin consultar; todas menores y reversibles)

1. **Tabla real: `user_preferences`, no `user_prefs`** (medido: gateway `/prefs/pull`, `qa/cloud/mcp0_01`). `apply_pref(text,text,text)`: el valor viaja como TEXTO (`PrefValueCodec`). `web_apply_pref` recibe `p_value jsonb` como pide el encargo, exige que sea un string y lo desenvuelve.
2. **Lista blanca (15 claves):** Panel (`panelSectionsHidden/Order`, `panelPlanificacionOrder/Hidden`), preferencias (`defaultCurrencyCode`, `currencyDisplayFormat`, `decimalPlaces`, `defaultPeriod`, `firstWeekday`, `showVariations`, `expensesOnlyMode`, `colorfulIcons`) y perfil (`userName`, `userProfileIcon`, `userProfileStyle`). Cada clave con la validación de su valor en la base.
3. **Fuera, contra la letra del encargo:** «tema» (no existe preferencia sincronizada de tema en iOS), «idioma» (`appLanguageOverride` describe el aparato; la web ya tiene su idioma local) y «alias» (no hay clave en iOS). Se queda en «En esta web» como hoy.
4. **Claves de cadena con guard no vacío en iOS no aceptan `""`**: el iPhone lo ignoraría y web y teléfono divergirían.
5. **HLC**: el c1 del reloj de la sesión (`RelojHlc`), uno por clave, en orden.
6. **Worker**: el manejador va en `lecturas/preferencias.ts` (en el `toca`), registrado en `rutasEscritura.ts`. Fuera del `toca`, una línea obligada: `escrituraPersonal.ts` suma `web_apply_pref` a la lista cerrada de RPC (si no, `llamarRpc` y la salida la rechazan).
7. **Panel**: hoja «Personalizar Panel» (capa `personalizar-panel`) con interruptor y subir/bajar por sección; «Tus finanzas» y la nota de salud solo se ocultan (fijas arriba, como la app). Las secciones que la web no conoce (`tools`) se conservan en su sitio. Widgets de Planificación: interruptor y orden. Distribución por widget: fuera (alcance mínimo).
8. **Ajustes**: las filas de Personalización pasan de solo lectura a editables (select/interruptor, guardado al cambiar). Tarjeta de perfil: hoja «Editar perfil» con nombre, tipo de avatar, símbolo (28 de los 36 de la app: los otros 8 no tienen dibujo en la web y `simbolos.ts` queda fuera del `toca`), emoji (los 36), color (los 14) y fondo (Tu color + plantillas). Moneda principal: el endpoint la admite, pero la interfaz NO la cambia en esta parte — su fila vive en `Divisas.tsx`, fuera del `toca`.
9. **Mobbin**: sin sesión iniciada en Chrome; referencia = la pantalla «Configurar Panel» y «Personalizar perfil» de la propia app iOS (es paridad).
10. **Tras guardar**: se aplica en local (`fijarPreferencias`) para que la web cambie al momento, sin recargar.
