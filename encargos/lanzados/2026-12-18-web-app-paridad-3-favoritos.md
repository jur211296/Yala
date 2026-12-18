Yala
# Yala web paridad: favoritos y plantillas de gastos frecuentes en un toque (3/9)
---
toca: webapp/supabase/web7_01_favoritos_escritura.sql, webapp/supabase/web7_01_rollback.sql, webapp/src/worker/rutasEscritura.ts, webapp/src/worker/escrituraPersonal.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Favoritos.tsx, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/i18n/areas/apuntar.ts, webapp/src/client/i18n/areas/ajustes.ts, webapp/test/paridad/favoritos.test.ts, tickets/backlog/2026-12-17-web-app-paridad-3-favoritos.md, tickets/done/2026-12-17-web-app-paridad-3-favoritos.md
depende: Yala/web-app-paridad-2-conciliador-pdf
cierre: cierra-sola
esfuerzo: medium
card: YAL-584
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 3 de 9 de paridad de Yala web con iOS (autorizada por Jürgen en `t2460u`). Card YAL-584 (https://linear.app/yala-pe/issue/YAL-584). Depende de `Yala/web-app-paridad-2-conciliador-pdf`. Unas 2 h.

## Contexto
- En `capability_manifest.json` v18 existe la tabla sincronizada `favorite_payments` (incluyendo cuenta destino para transferencias favoritas según `qa/cloud/g24_01_favorite_destination.sql`).
- `web6_01_escritura_personal.sql` cubrió las tablas principales pero no `favorite_payments`; aquí añadimos su SQL cerrado para `yala_web` y la experiencia completa de Favoritos en la web.

## Qué se pide
1. **SQL (`webapp/supabase/web7_01_favoritos_escritura.sql` y `web7_01_rollback.sql`):**
   - RPCs cerradas `security definer` (`web_upsert_favorite_payment`, `web_delete_favorite_payment`) usando `web_personal_write_guard()` y delegando en `public.apply_delta` sobre `favorite_payments`.
   - `GRANT EXECUTE ... TO yala_web` y `REVOKE ... FROM public, anon, authenticated, yala_mcp_reader`, con bloque de verificación `DO $$ ... $$` y rollback idempotente. **No aplicar el SQL.**
2. **Rutas Worker y Cliente (`rutasEscritura.ts`, `escrituraPersonal.ts`, `api.ts`):**
   - `POST /api/favoritos/guardar` y `POST /api/favoritos/borrar`.
3. **UI (`Favoritos.tsx`, `Apuntar.tsx`, `Configurar.tsx`, `i18n/areas/apuntar.ts`, `ajustes.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para chips/plantillas rápidas de gastos frecuentes en un toque y gestión de favoritos.
   - En `Apuntar.tsx`: elegir un favorito para prellenar o registrar en un toque (gasto, ingreso o transferencia) y opción «Guardar como favorito».
   - En `Favoritos.tsx` (accesible desde Apuntar y Configurar): crear, editar, reordenar y borrar favoritos.
4. **Pruebas (`webapp/test/paridad/favoritos.test.ts`):**
   - Verificación estática de `web7_01` y rollback, CRUD de favoritos y uso en un toque.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Nota clara para Dan indicando aplicar `web7_01_favoritos_escritura.sql`.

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
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-584`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

1. **Leer los favoritos**: la web no tiene SELECT en `favorite_payments` (`yala_mcp_reader`, del que hereda `yala_web`, no la lee; mcp0_01). No se tocan los permisos del conector → una tercera función cerrada `web_list_favorite_payments()` (mismo guard) y una ruta `POST /api/favoritos/listar`. Las dos que pide el encargo siguen igual.
2. **Reusar el núcleo de web6_01**: `web_personal_entities()` se redefine en web7_01 sumando `favorite_payments`; la marcha atrás la deja con sus nueve tablas. Así `apply_delta` va por `web_personal_apply` (reloj subido, forma contra el manifest). Riesgo anotado para Dan: reaplicar web6_01 después pide reaplicar web7_01.
3. **Lista de funciones del Worker**: `WEB_RPCS` (las 17 de web6_01) no cambia; las de favoritos van en `WEB_RPCS_FAVORITOS` y la salida cerrada (`egress.ts`, una línea fuera del `toca:`) deja pasar las dos listas. `ENTIDADES_ESCRIBIBLES` tampoco cambia (lo prueba contra web6_01); `empaquetar` acepta además `favorite_payments`.
4. **Handlers** en un fichero nuevo `webapp/src/worker/escrituraFavoritos.ts` (no choca con nadie), una línea por ruta en `rutasEscritura.ts`.
5. **Reordenar** = `guardar` con solo `{id, orden}` para cada favorito que cambia de sitio; sin ruta propia.
6. **«En un toque»**: tocar un chip en Apuntar PRELLENA (como la app). En la hoja Favoritos cada favorito completo (monto + cuenta; transferencia con destino) lleva «Registrar ahora»: crea el registro de hoy sin abrir nada. Los incompletos solo «Usar».
7. **Chips en Apuntar**: solo los del tipo elegido (decisión 69 de la revisión 2.3), con «Ver todos». Sin «Solo gastos» en la web todavía: no se filtra por ese modo.
8. **Textos**: un bloque `tFavoritos` en `i18n/areas/apuntar.ts` con las claves de la app (`favorites.*`, `l2d.favorites.*`) en los 16 idiomas; Ajustes usa el mismo título, así que `ajustes.ts` no se toca.
9. **Navegación**: la hoja Favoritos es una capa `{tipo: "favoritos", desde: "apuntar" | "ajustes"}`; la pinta quien la abre.
10. **Mobbin**: sin sesión iniciada en Chrome; no se entra con credenciales. Referencia: el diseño de la propia app (`IconFavoritesRow`, `FavoritesListView`) y el sistema visual de la web.
11. **Fuera**: naturaleza (`need_override`) se guarda y se respeta al editar, pero el registro web no la lleva (la hoja no tiene naturaleza); las etiquetas del favorito sí viajan al registrar.
