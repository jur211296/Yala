---
id: 2026-12-29-paridad-estadisticas-filtros-y-toques-2
status: done
priority: medium
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/estadisticas/Distribucion.tsx
  - webapp/src/worker/lecturas/preferencias.ts
---
# Paridad app y web: Estadísticas: filtrar y tocar (2 de 2)

**Qué gana la persona.** Más filtros, tocar etiquetas y necesidades, y qué enseña el Resumen.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-filtros-y-toques-2`: ahí está cada diferencia con su captura.

## Arreglos

### Las etiquetas y las necesidades no se pueden tocar (EST-30, media)

- **En el iPhone:** Tocar una etiqueta o una necesidad ofrece «Ver solo» y «Ocultar».
- **En la web:** «Por necesidad» y «Por etiqueta» solo se leen; hay que ir a Filtros. Las etiquetas salen hasta 8 y no hay forma de ver el resto.
- **Ejemplo, y prueba de cierre:** Con 12 etiquetas usadas, la web enseña 8 y «y 4 más», sin poder abrirlas.
- **Arreglo:** Hacerlas tocables con las dos acciones y permitir abrir la lista entera.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:662`, `Yala/App/Views/Statistics/CategoriesTabView.swift:877-885`
- **Código Web:** `webapp/src/client/app/estadisticas/Distribucion.tsx:236-251`, `webapp/src/client/app/estadisticas/Distribucion.tsx:258-282`

### La necesidad no se ve por día ni contra el período anterior (EST-31, baja)

- **En el iPhone:** Gráfica por día o por mes y, en Detalle, cada necesidad con su importe y el del período anterior.
- **En la web:** Una barra con el total de cada una, sin comparación. Hay «Necesidades por mes» de seis meses en Tendencias.
- **Arreglo:** Añadir el importe anterior a cada necesidad.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:941`, `Yala/App/Views/Statistics/CategoriesTabView.swift:964`
- **Código Web:** `webapp/src/client/app/estadisticas/Distribucion.tsx:223-253`, `webapp/src/client/app/estadisticas/Tendencias.tsx:327`

### Lo que más pesa y la barra de necesidad no están en Resumen (EST-32, baja)

- **En el iPhone:** «Lo que más pesa: Hogar 38 %» con la barra Esencial, Prioritaria y Opcional; al tocarla abre Distribución.
- **En la web:** Resumen enseña las 8 primeras categorías y no la necesidad.
- **Arreglo:** Añadir la barra bajo las categorías.
- **Nota:** Ojo: esa barra suma «Sin clasificar» a Opcional en la app (InsightsCalculator.swift:1179) y Distribución no.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:625-665`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:261-275`

### No se puede elegir qué enseña Resumen (EST-34, baja)

- **En el iPhone:** En Ajustes se apagan por separado cifras, pagos pendientes, suscripciones, presupuestos en riesgo, día de la semana, necesidad y observaciones.
- **En la web:** No hay esos interruptores y la web no hace caso a los de la app.
- **Ejemplo, y prueba de cierre:** Con «Presupuestos en riesgo» apagado en la app, la web lo sigue avisando en «Para decidir hoy».
- **Arreglo:** Leer esas preferencias en la web.
- **Código iPhone:** `Yala/App/Views/Settings/SmartInsightsSettingsView.swift:32-48`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:141`, `grep insightsShow en webapp/src: sin resultados`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-875)

- **EST-30.** «Y 4 más» abre la lista entera de etiquetas. **Aplazado por Jürgen (29-dic, 19:50):** tocar una etiqueta o una necesidad para verla sola u ocultarla. Va con la propuesta que elija entre A, B y D.
- **EST-31.** En «Por necesidad», cada una lleva lo del período anterior y su cambio.
- **EST-32.** Bajo las categorías del Resumen, «Lo que más pesa: Hogar 38 %» con la barra de necesidad. Lo que no tiene clasificación suma con Opcional, como en la app. Tocar una parte de la barra no hace nada (aplazado, como lo de arriba); «Distribución» abre esa pestaña.
- **EST-34.** El ticket daba por hecho que la nube tenía estos interruptores, y no: se guardaban solo en el teléfono. Jürgen eligió hacerlo entero (30-dic): la app los sube a la cuenta, también los que ya estaban cambiados, y la web hace caso. Con «Presupuestos en riesgo» apagado, la web ya no lo avisa. Necesita la próxima versión de la app.

Pruebas: `webapp/test/paridad3-estadisticas-filtros/` y `YalaTests/Paridad3EstadisticasFiltros/`.
