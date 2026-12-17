---
id: 2026-12-16-web-app-flujo-sankey
status: done
priority: medium
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-flujo-sankey (lote 22 de 23 de la auditoría de Yala web contra la app, YAL-549)
---
# Yala web: de dónde viene y a dónde va tu dinero (Sankey)

Lote 22 de los 23 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. La web no tenía el «Flujo de dinero» que
la app enseña en Estadísticas › Distribución: ingresos → flujo → categorías → subcategorías.

## Qué se pide

- La vista «Flujo» en Distribución, con «Otros» y lo que queda.
- SVG propio con las reglas de columnas de la app; tocar una banda abre esa categoría.
- En el celular, una versión que se lea (vertical o con desplazamiento).
- Tabla equivalente para lectores de pantalla.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-flujo-sankey.md`), sección «Paso 0 — decisiones» (1 a 8).

## Qué se hizo

- **Cálculo y dibujo** (`webapp/src/worker/lecturas/sankey.ts`): el port de `SankeyFlowCalculator.compute` con lo que le
  pide Estadísticas (15 por columna, «Otros», «Sin categoría» de su lado, «Otros fondos» cuando falta, «Diferencia»
  cuando sobra, cascada de ingresos al flujo), lo planificado que falta (`PlannedOccurrenceBuilder` sobre
  `DetailPeriod.plannedInterval`: recurrentes y suscripciones, llevados a su categoría), el despliegue de subcategorías
  (`SankeySubcategoryExpansion`, 8 filas), qué columnas caben (`SankeyColumnLayoutLogic`) y dónde va cada nodo y cada
  banda (`SankeyChartView.buildLayout`).
- **Lectura** (ruta `/api/estadisticas/flujo?periodo=…&<filtros>&solo_gastos=1`): con los filtros de Estadísticas menos
  «Ver solo» de categoría, que en la app no recorta el flujo. Lo de la nube se carga dentro de la lectura con `import()`:
  la página importa de este módulo el dibujo, y `toolCore` arrastraba 43 kB de lectura a su paquete.
- **Pantalla** (`app/estadisticas/Sankey.tsx`, `sankey.css`, montada en `Distribucion.tsx`): la tarjeta «Flujo de dinero»
  bajo el reparto, con el total de gastos («≈» si hace falta). A 1280 y 820 px, las cuatro columnas; a 390, ingresos →
  flujo → categorías, y «Ver subcategorías» añade la cuarta desplazando a lo ancho. Tocar una categoría o subcategoría
  (su nombre o la banda que llega) abre su detalle. Tabla Origen · Destino · Monto para lectores de pantalla; carga,
  vacío y error con «Reintentar»; la nota de la app cuando lo planificado se corta a fin de mes.
- Textos en `webapp/src/client/i18n/areas/sankey.ts`, 16 idiomas, de los `.lproj` de la app.

## Cómo se comprobó

- `test/sankey.test.ts`: 72 casos con los de `SankeyFlowCalculatorTests`, `SankeySubcategoriasTests` y
  `SankeyColumnLayoutLogicTests` y sus mismos números; lo que entra a cada nodo es lo que sale, en cuatro escenarios;
  el dibujo dentro de su caja a 390 y 1280; la lectura contra la nube falsa (filtros, pagos pagados y pendientes, «solo
  gastos», período cerrado, vacío, 400 y 401). Cuatro mutantes (sin la fila de «Otros», pesos de columna, pagos de
  ingreso, «Diferencia» sin lo planificado) tumban tests.
- `npm run typecheck`, `npm test` (1318) y `npx vite build`, en verde. El Worker empaqueta en seco
  (`wrangler deploy --dry-run`, sin desplegar).
- Capturas con las lecturas reales del Worker sobre la nube falsa de los tests, en claro y oscuro a 390, 820 y 1280 px,
  más el despliegue a 390 y el error.

## Quedó fuera

- Tocar «Gastos», «Recurrentes» o «Suscripciones» para resaltar su rama (en la app filtra las columnas de la derecha).
- El interruptor montos/porcentajes de la app.
- Desplegar el Worker: es de Dan.
