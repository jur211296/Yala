---
id: 2026-12-16-web-app-estadisticas-periodos-y-categorias
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-16
source: encargo 2026-12-16-web-app-estadisticas-periodos-y-categorias (lote 4 de 23 de la auditoría de Yala web contra la app, YAL-531)
---
# Yala web: Estadísticas con todos los períodos, subcategorías y filtros

Cuarto de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`.

## Paso 0

- **El reparto se calcula en el servidor y llega entero** (gastos, ingresos y los dos, por las cuatro dimensiones): cambiar de
  una a otra no espera a la red.
- **Los totales, el gasto más alto y las conversiones siguen siendo los del núcleo.** Solo se porta lo que no está allí.
- **«Ver solo» y «Ocultar» están en el detalle de la categoría**, no al tocarla: tocar abre el detalle, como en la app.
- **Lo elegido va en el historial, no en la dirección** (`navegacion.ts` no está en los archivos del lote): Atrás y recargar
  lo conservan; un enlace copiado abre Estadísticas como al entrar.
- **La comparación es con el período anterior.** El selector «Mes / Año» de la app es del lote de Tendencias.

## Qué cambia para quien usa la web

- **Período:** los nueve de la app, con flechas, en Resumen y Distribución. Uno en curso se compara hasta el mismo día.
- **Distribución:** gastos, ingresos o todo, por categoría, subcategoría, etiqueta o necesidad, con la variación de cada uno.
- **Tocar una categoría** abre su detalle: total, variación, subcategorías, últimos registros y «Ver en Registros».
- **Filtros** por cuenta, etiqueta y necesidad, para ver solo eso o para ocultarlo, y por categoría desde su detalle.
- **Gastos hormiga** en Resumen.
- **El Panel** enseña las primeras de esa misma Distribución, también «Sin categoría».
- **El aviso «aproximado» de Tendencias** sale de sus seis meses.

## Diferencias con la app

Las dos se ven solo si en una categoría se devolvió más de lo que se gastó:

- Aquí sale en negativo, con «Devoluciones»; la app enseña el mismo número sin signo. Así las categorías suman el gasto del
  Resumen y las subcategorías, su categoría.
- El porcentaje es sobre lo que suma, sin lo devuelto: no pasa de 100. En la app puede pasar.

Además: las etiquetas salen con colores propios, porque la lectura de la nube no pide el suyo, y «Gastos hormiga» no lleva el
ritmo del mes ni la versión con IA.

## Para los demás lotes

- `anteriorA(periodo, cal)`, en `lecturas/estadisticas.ts`: con qué se compara cada período.
- `filtroDe(q, lookup)`: los filtros de la consulta sobre movimientos ya leídos.
- `Trozos` y `Variacion`, en `estadisticas/Distribucion.tsx`: la lista con su barra y la variación con su color.

## Pruebas

- `webapp`: `npm run typecheck`, `npm test` (563) y `npx vite build`.
- Los casos de `TopSubcategoriesCalculatorTests`, `TagSpendingCalculatorTests` y `AntExpensesCalculatorTests`, con sus números.
  El período anterior, contra el núcleo los 731 días de 2027 y 2028.
- Recorrido en Chromium con el Worker de verdad y datos inventados, y axe (WCAG 2 A y AA) en 16 vistas a 390, 820 y 1280 px,
  claro y oscuro: sin fallos y sin desbordes.
- Sin probar: cuánto tarda «Todo el tiempo» con un historial grande de verdad, y Safari.
