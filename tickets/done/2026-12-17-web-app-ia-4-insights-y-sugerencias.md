---
id: 2026-12-17-web-app-ia-4-insights-y-sugerencias
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-581
source: encargo 2026-12-17-web-app-ia-4-insights-y-sugerencias (parte 9 de 9 de Yala web: análisis con IA)
---
# Yala web IA 9/9: análisis de Yala IA en Panel, Estadísticas y Presupuestos

La web enseña, bajo demanda, los textos con IA que el iPhone tiene en Estadísticas y Presupuestos: un análisis del
período con tarjetas, el flujo del mes y lo que se pasó de lo planeado (Panel); el resumen de las gráficas (Tendencias);
qué compras pequeñas son de la misma tienda y un consejo (gastos hormiga) y presupuestos sugeridos que se crean o
ajustan con un botón (Presupuestos).

## Qué quedó

- **Worker** (`webapp/src/worker/ia.ts`, cuatro líneas de `RUTAS_DE_IA`; `app.ts` sin cambios):
  - `POST /api/ia/insights` `{ consulta, idioma, vistas? }` → `insights.cards`, `insights.cashflow` e `insights.deviation`
    en paralelo, según `vistas` (`tarjetas`, `flujo`, `desviaciones`; por defecto las tres). Sin datos para una, no se
    llama. Si fallan todas, el peor error (plan antes que cupo); si contesta alguna, sale lo que hay.
  - `POST /api/ia/tendencias` `{ consulta, idioma }` → `trends.summary`, hasta cuatro puntos.
  - `POST /api/ia/hormiga` `{ consulta, idioma }` → `insights.ants`. Las uniones se validan (ids enviados, cada grupo en
    una sola, dos o más) y se suman en el Worker.
  - `POST /api/ia/presupuestos-sugeridos` `{ idioma }` → `budgets.suggest` sobre candidatas calculadas: ajustes de los
    presupuestos mensuales (historial de 6 períodos cerrados, margen del 10 %) y hasta 3 nuevos (3 meses completos,
    subcategorías sin presupuesto, peso ≥ 5 %). La IA solo elige ids y escribe el porqué; la cifra es la del Worker.
  - `consulta` es la de la pantalla (`periodo` y filtros) y el Worker vuelve a leer con las lecturas de siempre. Nunca
    se aceptan cifras de la página. Prompts portados de `InsightsLLMService`, `TrendsAIService` y `AntExpensesAIService`.
- **Página**: `panel/InsightsIA.tsx` (cuatro bloques con su `insights-ia.css`) en `Panel.tsx`, `Estadisticas.tsx` (bajo
  los gastos hormiga), `estadisticas/Tendencias.tsx` y `Presupuestos.tsx`. Botón explícito; respuesta guardada en la
  pestaña por ruta, consulta e idioma (`pedirInsightsIA`, `sessionStorage`); «Volver a analizar» la salta. «Crear» y
  «Ajustar» usan `guardarPresupuesto` (escritura directa de la parte 5) y olvidan las sugerencias guardadas.
- **Plan y cupo**: 403 enseña que es de Yala Pro (sin reintentar); 429, el límite del día o de la ráfaga.
- **Textos** en `i18n/areas/ia.ts` (`tInsights`), 16 idiomas.
- **Pruebas**: `test/ia/insights.test.ts` (22 casos, con `insights-datos.ts`) y la lista de rutas de `puerta.test.ts`.

## Diferencias con el iPhone, a sabiendas

- Flujo de caja: la web no tiene el plan de flujo de caja; se proyecta el mes con el saldo de hoy, lo del mes y los pagos
  planificados que faltan.
- Desviaciones: «lo planeado» es el límite de los presupuestos activos de la divisa principal que ya se pasaron.
- Gastos hormiga: sin grafías ni compras sueltas (la lectura no las expone).
- Presupuestos sugeridos: sin comercios; lo típico quita el mes que pase del doble de la mediana (aproxima
  `mesesSinAislados`); los nuevos miran 3 meses, no 6.

## Pendiente fuera del repo

- Nada de SQL. Desplegar el Worker de la web (Dan) y tener `WEB_AI_GATEWAY = "on"` en el gateway del entorno.
