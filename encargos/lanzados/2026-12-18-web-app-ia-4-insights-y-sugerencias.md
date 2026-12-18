Yala
# Yala web IA: tarjetas de insights, desviaciones, tendencias, hormiga y sugerencias de presupuesto (9/9)
---
toca: webapp/src/worker/ia.ts, webapp/src/worker/app.ts, webapp/src/client/app/api.ts, webapp/src/client/app/panel/InsightsIA.tsx, webapp/src/client/app/Panel.tsx, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/client/app/Presupuestos.tsx, webapp/src/client/i18n/areas/ia.ts, webapp/test/ia/insights.test.ts, tickets/backlog/2026-12-17-web-app-ia-4-insights-y-sugerencias.md, tickets/done/2026-12-17-web-app-ia-4-insights-y-sugerencias.md
depende: Yala/web-app-ia-3-captura-inteligente
cierre: cierra-sola
esfuerzo: medium
card: YAL-581
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 9 de 9 — cierre de los bloques de IA para la web oficial (autorizado por Jürgen en `t2458u`). Card YAL-581 (https://linear.app/yala-pe/issue/YAL-581). Depende de la parte 8 (`web-app-ia-3-captura-inteligente`). Unas 2 h.

## Contexto
- En iOS, las cifras se calculan de forma determinista y el gateway redacta tarjetas de insights, desviaciones, flujo de caja, resumen de tendencias, agrupación de gastos hormiga y sugerencias de presupuestos (`insights.cards`, `insights.cashflow`, `insights.deviation`, `trends.summary`, `insights.ants`, `budgets.suggest`).
- En la web ya tenemos esos cálculos deterministas en `shared-core/` y `webapp/src/worker/lecturas/`, la escritura directa de presupuestos (parte 5) y la puerta `WebAIGateway` (parte 6).

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/ia.ts`, `app.ts`):**
   - `POST /api/ia/insights`: arma el resumen del periodo con las lecturas existentes (`shared-core/` + `lecturas/`) y llama a `insights.cards`, `insights.cashflow` e `insights.deviation` según la vista solicitada.
   - `POST /api/ia/tendencias`: llama a `trends.summary` sobre los datos de tendencias del periodo.
   - `POST /api/ia/hormiga`: llama a `insights.ants` sobre los candidatos de gastos hormiga del periodo.
   - `POST /api/ia/presupuestos-sugeridos`: llama a `budgets.suggest` sobre candidatas calculadas determinísticamente.
2. **Cliente API y UI (`api.ts`, `panel/InsightsIA.tsx`, `Panel.tsx`, `Estadisticas.tsx`, `estadisticas/Tendencias.tsx`, `Presupuestos.tsx`, `i18n/areas/ia.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX antes de diseñar las tarjetas de insights, resumen de tendencias, gastos hormiga y sugerencias accionables de presupuestos.
   - Carga bajo demanda (botón explícito o disparador controlado con caché de sesión por periodo/filtro para no gastar cuota al navegar entre pestañas).
   - Integra `InsightsIA.tsx` en `Panel.tsx` (tarjetas + flujo de caja + desviaciones), `Estadisticas.tsx` (gastos hormiga), `Tendencias.tsx` (resumen IA) y `Presupuestos.tsx` (sugerencias con botón directo «Aplicar/Crear presupuesto» conectado a la escritura directa de parte 5).
   - Manejo limpio de estados Free (403) y límite de cuota (429).
3. **Pruebas (`webapp/test/ia/insights.test.ts`):**
   - Rutas de insights, tendencias, gastos hormiga y sugerencias de presupuesto con stubs locales, caché y manejo de 403/429.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Las tarjetas de insights, tendencias, gastos hormiga y sugerencias de presupuestos funcionan bajo demanda sin gastar cuota innecesaria y conectan las sugerencias de presupuesto a la escritura directa.

## Qué NO hay que tocar
- `gateway/`, `shared-core/`, `webapp/supabase/`, `Yala/`, `YalaTests/`, `qa/`.
- Sin llamadas reales pagas a proveedores de IA ni despliegues.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-581`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **De dónde salen las cifras.** La página manda la misma consulta de su pantalla (`periodo` + filtros) y el Worker vuelve a leer con las lecturas de siempre (`estadisticas`, `tendencias`, `pagos`, `listaDePresupuestos`, `detalleDePresupuesto`). Nunca se aceptan cifras de la página. La IA solo redacta.
2. **Prompts.** Port literal de los del iPhone (`InsightsLLMService`, `TrendsAIService`, `AntExpensesAIService`, `budgetSuggestionsSystemPrompt`), con tono normal y foco equilibrado (la web no tiene selector de tono).
3. **Flujo de caja (`insights.cashflow`).** La web no tiene el plan de flujo de caja del iPhone: se proyecta el mes con el saldo de hoy, lo entrado/salido del mes y los pagos planificados que faltan este mes.
4. **Desviaciones (`insights.deviation`).** Sin líneas de plan en la web: «lo planeado» es el límite de cada presupuesto activo de la divisa principal que ya se pasó.
5. **`/api/ia/insights`** acepta `vistas` (`tarjetas`, `flujo`, `desviaciones`; por defecto las tres) y las pide en paralelo. Si fallan todas, devuelve el peor error (plan > cupo); si alguna contesta, sale lo que hay. Sin datos para una vista, no se llama.
6. **Hormiga.** Grupos `g1…g40` de la lectura actual; sin grafías ni compras sueltas (la lectura de hormiga no las expone y `lecturas/hormiga.ts` está fuera del `toca`). Las uniones se validan y suman en el Worker.
7. **Candidatas de presupuesto.** Ajustes: presupuestos mensuales activos de la divisa principal (hasta 8) con su historial de 6 períodos cerrados (`detalleDePresupuesto` con desplazamiento −1); típico = media sin el mes que pase del doble de la mediana; margen 10 %. Nuevos: 3 meses completos vía `estadisticas` por mes, subcategorías sin presupuesto activo que las cubra, peso ≥ 5 %, top 3. Redondeo al múltiplo de 10/50 como el iPhone. Sin comercios (no hay lectura que los dé por subcategoría).
8. **Aplicar.** «Crear» = `guardarPresupuesto(null, {nombre, limite, divisa, periodo: monthly, subcategorias:[id]})`; «Ajustar» = `guardarPresupuesto(id, {limite})`. Siempre la cifra calculada.
9. **Bajo demanda y caché.** Botón explícito; caché en `sessionStorage` por ruta + consulta + idioma; «Volver a analizar» la salta; aplicar un presupuesto la olvida.
10. **UI.** Un componente `panel/InsightsIA.tsx` con los cuatro bloques y su propio `insights-ia.css` (fichero nuevo, fuera del `toca` pero sin choque posible). Textos en `i18n/areas/ia.ts`, 16 idiomas.
11. **`app.ts` no se toca**: la puerta de la parte 6 ya despacha cualquier ruta de `RUTAS_DE_IA`.
