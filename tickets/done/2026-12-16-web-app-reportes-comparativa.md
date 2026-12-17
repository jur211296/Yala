---
id: 2026-12-16-web-app-reportes-comparativa
status: done
priority: medium
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-reportes-comparativa (lote 19 de 23 de la auditoría de Yala web contra la app, YAL-546)
---
# Yala web: Reportes con la Comparativa

Lote 19 de los 23 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. La web no tenía Reportes: la
Comparativa de la app (`FinancialReportView` con `PivotTableCalculator`), la tabla que pone un período al lado del
anterior, no existía.

## Qué se pide

- «Reportes» en la barra lateral y en «Más».
- Tabla comparativa por tipo, categoría, subcategoría, etiqueta, cuenta, divisa y necesidad, con varios niveles y
  orden elegible.
- Comparar con el período anterior o con el mismo del año pasado, con la diferencia en dinero y en %.
- Resumen neto y descarga en CSV.
- Cabecera fija en escritorio; filas plegables en el celular.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-reportes-comparativa.md`), sección «Paso 0 — decisiones»
(D0 a D13).

## Qué se hizo

- **Lectura** (`webapp/src/worker/lecturas/comparativa.ts`, ruta `/api/reportes/comparativa`): los movimientos salen
  de las mismas reglas que Estadísticas (`filasDe`, `filtroDe`), así que el total de «Ingresos» y «Gastos» es el de
  Estadísticas en el mismo período. El anterior es `anteriorA` (el período alineado de `statsPeriods`); «contra el
  año» son los mismos días un año antes (29-feb → 28). «Este año» y «Año pasado» solo se comparan con el año;
  «Todo el tiempo» no compara.
- **Árbol** (en el mismo `comparativa.ts`): port de `PivotTableCalculator.buildTree`. La página lleva copia de las
  cinco funciones puras que usa (niveles, cambio, plegado, con qué se compara): importarlas de allí metía la lectura
  de la nube en su paquete. Una prueba comprueba que las copias dicen lo mismo.
- **Pantalla** (`app/Reportes.tsx`, `reportes.css`): período, «Con el período anterior» / «Con <el año pasado>»,
  niveles en chips (subir, bajar, quitar, «Desglosar»), tarjeta «Te quedó / Te faltó», tabla con Nombre, actual,
  anterior, Cambio y %; filas plegables. En escritorio todo abierto y cabecera pegada bajo la barra; bajo 960 px se
  va la columna de cambio en dinero; en el celular, también la del anterior, y solo «Ingresos» y «Gastos» abiertos.
  El estado (período, contra, niveles) va en la dirección. CSV desde el navegador. Carga, vacío y error con
  «Reintentar».
- **Navegación** (`navegacion.ts`, `Shell.tsx`, `icons.tsx`): sección `reportes` en la barra lateral detrás de
  Planificación y, en «Más», un bloque «Reportes» con la tarjeta «Comparativa» (tablecells, marrón, como la app).
- **Textos** (`i18n/areas/reportes.ts`): 16 idiomas, tomados de `Localizable.strings` de la app.

## Pruebas

- `webapp/test/comparativa.test.ts`: los 10 casos de `PivotTableCalculatorTests` en vitest; el anterior igual a
  `statsPeriods` los 731 días; paridad de totales con `/api/estadisticas` en 9 períodos y 5 filtros; niveles, tarjeta
  con varias divisas, «Sin …», 400/401, nombres de fila, tramos y CSV.
- `webapp/test/navegacion.test.ts`: `/reportes` en la barra, en «Más» y su estado en la dirección.

## Diferencias con la app, a propósito

- Etiqueta, divisa y necesidad bajo «Ingresos» se leen en positivo (la app las pinta en negativo).
- Se agrupa por id, no por nombre: dos categorías que se llaman igual no se juntan.
- Sin hoja de filtros: la lectura los acepta, la pantalla aún no los ofrece.
- `preparar` está copiada de `estadisticas.ts` (fuera del `toca:`): deuda para un lote que la exporte.
