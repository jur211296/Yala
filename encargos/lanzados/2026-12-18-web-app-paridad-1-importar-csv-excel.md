Yala
# Yala web paridad: importar archivos CSV y Excel directo a la nube (1/9)
---
toca: webapp/src/worker/rutasEscritura.ts, webapp/src/worker/importar.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Importar.tsx, webapp/src/client/app/importar.css, webapp/src/client/app/Registros.tsx, webapp/src/client/app/navegacion.ts, webapp/src/client/app/pantallas.ts, webapp/src/client/i18n/areas/importar.ts, webapp/test/paridad/importar.test.ts, tickets/backlog/2026-12-17-web-app-paridad-1-importar-csv-excel.md, tickets/done/2026-12-17-web-app-paridad-1-importar-csv-excel.md
depende: Yala/web-app-ia-4-insights-y-sugerencias
cierre: cierra-sola
esfuerzo: medium
card: YAL-582
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Jürgen autorizó el 17-dic en el chat de Frank (decisión `t2460u`) encolar los bloques restantes para llevar Yala web a paridad con iOS. Card YAL-582 (https://linear.app/yala-pe/issue/YAL-582). Parte 1 de 9: Importar archivos CSV y Excel. Depende de `Yala/web-app-ia-4-insights-y-sugerencias`. Unas 2 h.

## Contexto
- Hoy la web permite exportar CSV/XLSX (`webapp/src/client/app/csv.ts`, `xlsx.ts`) pero no importar archivos de movimientos.
- Con las RPCs cerradas de escritura personal (`web_upsert_tx_item`, `escrituraPersonal.ts`) ya podemos importar lotes de movimientos directo a `tx_items` en Supabase y sincronizarlos automáticamente al iPhone.

## Qué se pide
1. **Motor de importación (`webapp/src/worker/importar.ts`, `rutasEscritura.ts`):**
   - Ruta `POST /api/importar/previsualizar`: recibe filas parseadas (o archivo CSV/XLSX validado con tope de filas y tamaño), detecta columnas sugeridas (fecha, monto, descripción, moneda, tipo, cuenta, subcategoría) y marca posibles duplicados contra `tx_items` existentes del usuario en el rango de fechas.
   - Ruta `POST /api/importar/confirmar`: importa los movimientos seleccionados directo a Supabase vía `web_upsert_tx_item` calculando el grupo de coherencia `money` y devolviendo resumen de creados/omitidos/errores (con manejo limpio de 409 cuenta congelada).
2. **UI (`Importar.tsx`, `importar.css`, `Registros.tsx`, `api.ts`, `navegacion.ts`, `pantallas.ts`, `i18n/areas/importar.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para flujos de importación por pasos (subir archivo → mapear columnas/cuenta/categorías → revisar duplicados → confirmar).
   - Acceso desde `Registros.tsx` y navegación hacia `Importar.tsx`, soportando CSV y XLSX, selección/exclusión de duplicados y recarga limpia al terminar.
3. **Pruebas (`webapp/test/paridad/importar.test.ts`):**
   - Parseo CSV/XLSX, detección de duplicados, mapeo de cuenta/categoría y guardado directo en lote.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Subir CSV o XLSX permite mapear columnas, revisar duplicados y guardar directo en Supabase sin pasar por iOS.

## Qué NO hay que tocar
- `gateway/`, `shared-core/`, `webapp/supabase/`, `Yala/`, `YalaTests/`, `qa/`.
- Nada de deploy ni SQL contra Supabase/Cloudflare.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-582`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Tope de 4 KB por petición.** El Worker no lee cuerpos JSON de más de 4 KB (`MAX_JSON_BYTES` en `app.ts`, fuera del `toca`). → El archivo se lee en el navegador y viaja en lotes de ≤25 filas y ≤3,8 KB, con cuentas y subcategorías por índice. 25 filas = 25 llamadas a la nube + ~8 lecturas, bajo el tope de 50 subpeticiones de un Worker.
2. **Previsualizar sin mandar el archivo.** `POST /api/importar/previsualizar` recibe cabeceras + ≤5 filas de muestra (sugiere columnas) y, con `desde`/`hasta`, devuelve las huellas de lo que ya hay en ese rango. La página marca duplicados con la misma huella que la app (`ImportDuplicateLogic`: día, importe, moneda, cuenta, nota) y contando.
3. **Confirmar idempotente.** Cada fila lleva su id generado en la página; el Worker mira antes qué ids ya existen y los da por «ya estaba»: reintentar un lote (429, corte de red) no duplica ni pisa nada.
4. **409 cuenta en reversa / escritura apagada / sin permiso / límite / caída:** paran el lote; si ya se guardó algo, 200 con `detenido` y lo hecho; si no, el error tal cual. Una fila inválida no para el resto.
5. **Cuenta:** columna de cuenta por nombre (solo activas) o la cuenta elegida para las filas sin cuenta. Un nombre que no tienes NO entra (no se guarda dinero en otra cuenta). No se crean cuentas ni categorías (la app sí; queda fuera).
6. **Categoría:** por nombre de subcategoría (y de categoría si viene), del lado del signo. Sin coincidencia → entra sin categoría y se avisa.
7. **Transferencias no se importan** (dos patas); se listan como filas que no entran.
8. **Lógica pura en un fichero nuevo** `webapp/src/client/app/importarArchivo.ts` (fuera del `toca`, nuevo, sin choque): la usan la página y el Worker. Se exportan 3 ayudas de `escrituraMovimientos.ts` (contexto, fecha permitida, instante) para no duplicar la lógica de fechas.
9. **Excel** se abre sin dependencias (ZIP + `DecompressionStream`). Primera hoja.
10. **Mobbin:** sin sesión iniciada en Chrome; se sigue el sistema visual de Yala web (hoja `Hoja`, pasos como «Exportar»).
11. **Tope:** 2000 filas y 5 MB por archivo.
