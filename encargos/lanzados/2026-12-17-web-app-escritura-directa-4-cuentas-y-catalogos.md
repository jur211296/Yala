Yala
# Yala web: crear, editar, archivar y reordenar cuentas, categorías, subcategorías y etiquetas directo en la nube (4/9)
---
toca: webapp/src/worker/rutasEscritura.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Cuentas.tsx, webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/cuentas.css, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/app/ajustes/ajustes.css, webapp/src/client/i18n/areas/cuentas.ts, webapp/src/client/i18n/areas/ajustes.ts, webapp/test/escritura-personal/cuentas-catalogos.test.ts, tickets/backlog/2026-12-17-web-app-escritura-directa-4-cuentas-y-catalogos.md, tickets/done/2026-12-17-web-app-escritura-directa-4-cuentas-y-catalogos.md
depende: Yala/web-app-escritura-directa-3-bandeja
cierre: cierra-sola
esfuerzo: medium
card: YAL-576
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 4 de 9 de la escritura directa en Yala web (autorizada por Jürgen en `t2456u` y `t2457u`). Card YAL-576 (https://linear.app/yala-pe/issue/YAL-576). Depende de la parte 3 (`web-app-escritura-directa-3-bandeja`). Unas 2 h.

## Contexto
- Para que la web oficial permita administrar las finanzas sin depender del iPhone, el usuario necesita crear, editar, archivar y reordenar sus cuentas, categorías, subcategorías y etiquetas directo en Supabase.
- Las RPCs `web_upsert_account`, `web_archive_account`, `web_upsert_category`, `web_upsert_subcategory` y `web_upsert_tag` ya están listas desde la parte 1.

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/rutasEscritura.ts`):**
   - `POST /api/cuentas/guardar` y `POST /api/cuentas/archivar`
   - `POST /api/categorias/guardar`
   - `POST /api/subcategorias/guardar`
   - `POST /api/etiquetas/guardar`
2. **Cliente API y UI (`api.ts`, `Cuentas.tsx`, `CuentaDetalle.tsx`, `Configurar.tsx`, `ajustes/Listas.tsx`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX antes de construir los formularios de cuentas y administración de listas/catálogos.
   - En `Cuentas.tsx` y `CuentaDetalle.tsx`: crear cuenta (nombre, tipo, moneda, saldo inicial, color/ícono, y campos de tarjeta de crédito como límite/día de corte cuando el tipo sea tarjeta), editar cuenta existente y archivar/desarchivar.
   - En `Configurar.tsx` y `ajustes/Listas.tsx`: crear, editar, archivar/ocultar y reordenar categorías, subcategorías y etiquetas.
   - Actualiza textos en `i18n/areas/cuentas.ts` y `i18n/areas/ajustes.ts`.
3. **Pruebas (`webapp/test/escritura-personal/cuentas-catalogos.test.ts`):**
   - Alta, edición, archivado y validaciones de cuentas, categorías, subcategorías y etiquetas.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Cualquier cuenta, categoría, subcategoría o etiqueta creada o editada en la web queda persistida vía RPC cerrada y disponible de inmediato en los selectores de Apuntar y Registros.

## Qué NO hay que tocar
- `webapp/supabase/`, `gateway/`, `shared-core/`, `Yala/`, `YalaTests/`, `qa/`.
- Nada de deploy ni SQL contra Supabase/Cloudflare.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-576`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

1. **Saldo inicial: fuera.** En la app es un registro `initial_balance`, y `web_personal_check_tx` de web6_01 rechaza `balance_adjustment_type` desde la web (`yala_not_allowed`). Tocar `webapp/supabase/` está prohibido. El formulario no lo pide y lo dice; queda card para ampliar la base.
2. **Reordenar etiquetas: fuera.** `tags` no tiene columna de orden en el manifest; la app las lista por nombre. Se reordenan categorías y subcategorías (`sort_order`).
3. **Manejadores en un fichero nuevo** `webapp/src/worker/escrituraCatalogos.ts` (molde de las partes 2 y 3); `rutasEscritura.ts` solo registra cinco líneas.
4. **Lectura nueva `/api/cuentas/editable`** (una línea en `rutas.ts`, fuera del `toca`): el formulario necesita días de corte/pago, aviso y límite tal cual, que el detalle no trae.
5. **La divisa de una cuenta y el lado (gasto/ingreso) de una categoría solo al crear**; la categoría de una subcategoría tampoco cambia al editar. Cambiarlos movería el valor o el lado de registros existentes.
6. **Nombre repetido se rechaza** (sin distinguir mayúsculas; cuentas no de sistema, categorías del mismo lado, subcategorías hermanas, etiquetas).
7. **Ocultar = `is_visible false`** (categorías y subcategorías); en etiquetas, `is_active`. Archivar cuenta = `web_archive_account`.
8. **Recarga tras escribir sin tocar `Shell.tsx`**: Cuentas llama a su `reintentar`, el detalle se vuelve a pedir; Apuntar ya pide cuentas y categorías al abrirse, y Registros al montarse.
9. **Diseño** (Mobbin: Bonsai, Mercury, Square): hoja con campos agrupados y bloque de tarjeta condicional; selector compacto de color e ícono; lista con «Nueva» arriba y modo «Ordenar» con flechas.
10. **Una base y una prueba nuevas** en `test/escritura-personal/cuentas-catalogos.test.ts`; `base.test.ts` se actualiza con las rutas nuevas (fuera del `toca`, una aserción).
