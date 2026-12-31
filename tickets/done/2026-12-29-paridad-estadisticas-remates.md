---
id: 2026-12-29-paridad-estadisticas-remates
status: done
priority: low
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/Reportes.tsx
  - webapp/src/client/app/estadisticas/Distribucion.tsx
  - webapp/src/client/app/estadisticas/Sankey.tsx
  - webapp/src/client/app/estadisticas/Tendencias.tsx
  - webapp/src/client/app/estadisticas/calculos.ts
  - webapp/src/client/i18n/areas/estadisticas-vistas.ts
  - webapp/src/worker/lecturas/tendencias.ts
---
# Paridad app y web: Estadísticas: gráficas, ayudas y enlaces

**Qué gana la persona.** Tartas, ayudas «?», enlace con período y los mismos datos por fila.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-remates`: ahí está cada diferencia con su captura.

## Arreglos

### El flujo de dinero se lee distinto (EST-27, baja)

- **En el iPhone:** Se llama «Flujo de dinero». Tiene un botón para ver montos o porcentajes, hasta 15 nombres por columna, un nodo «Gastos» y lo que sobra se llama «Diferencia». Se tocan también las subcategorías (ver solo u ocultar).
- **En la web:** Se llama «A dónde va tu dinero». Solo enseña montos (el % sale al pasar el ratón), hasta 5 orígenes y 11 destinos, y lo que sobra es «Te queda» o «Te quedó». Tocar una subcategoría abre su categoría.
- **Ejemplo, y prueba de cierre:** Con 14 categorías de gasto, la web junta las últimas en «Otros»; la app las nombra todas.
- **Arreglo:** Unificar el nombre del sobrante («Diferencia» fue decisión tuya del 20-nov) y añadir el botón de porcentajes.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:686`, `Yala/App/Views/Statistics/CategoriesTabView.swift:703`, `Yala/App/Logic/Calculators/SankeyFlowCalculator.swift:29`, `Yala/App/ViewModels/StatisticsViewModel.swift:938`, `Yala/App/Views/Statistics/Sankey/SankeyLabelModeToggle.swift:26`
- **Código Web:** `webapp/src/client/app/estadisticas/Sankey.tsx:59`, `webapp/src/client/app/estadisticas/Sankey.tsx:107`, `webapp/src/client/app/estadisticas/Sankey.tsx:130`, `webapp/src/client/app/estadisticas/calculos.ts:79`, `webapp/src/client/i18n/areas/estadisticas-vistas.ts:29`

### Distribución no tiene «Gráficas» con las tartas (EST-28, baja)

- **En el iPhone:** Se elige «Gráficas» (tartas de categorías, subcategorías y etiquetas, cada una con su total y su cambio) o «Detalle» (listas).
- **En la web:** No hay tartas: una lista con barras y las tarjetas «Por necesidad» y «Por etiqueta».
- **Arreglo:** Disposición distinta: no hace falta arreglo salvo que quieras las tartas.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:474`, `Yala/App/Views/Statistics/CategoriesTabView.swift:508-675`
- **Código Web:** `webapp/src/client/app/estadisticas/Distribucion.tsx:351-383`

### La lista enseña otros datos por fila (EST-29, baja)

- **En el iPhone:** 10 filas y «Ver todo». Cada fila lleva el porcentaje con un decimal y su cambio contra el período anterior.
- **En la web:** 9 filas y «Y 5 más, por S/ 320». El porcentaje va sin decimales y no hay cambio por fila.
- **Ejemplo, y prueba de cierre:** Una categoría con el 12.4 %: la app dice «12.4 % del gasto»; la web, «12 %».
- **Arreglo:** Añadir el cambio por fila en Distribución (Resumen web ya lo tiene) y elegir un solo formato de porcentaje.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:2002`, `Yala/App/Views/Statistics/CategoriesTabView.swift:2046`, `Yala/App/Views/Statistics/CategoriesTabView.swift:2211`
- **Código Web:** `webapp/src/client/app/estadisticas/Distribucion.tsx:200-218`, `webapp/src/client/app/estadisticas/Distribucion.tsx:46`

### Gastos hormiga: número de comercios, puntos e IA (EST-33, baja)

- **En el iPhone:** Tres comercios, con un punto por compra. Con Pro, la IA junta sola los nombres de la misma tienda.
- **En la web:** Cinco comercios, con «4 veces». La IA se pide con «Analizar con Yala IA». Cambian los textos: «Ver las compras» frente a «Ver compras».
- **Arreglo:** Igualar el texto del botón.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:725`, `Yala/App/Views/Statistics/InsightsTabView.swift:858`, `Yala/Resources/es.lproj/InsightsResumenOpcionB.strings:31`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:169`, `webapp/src/client/app/Estadisticas.tsx:281`, `webapp/src/client/i18n/areas/estadisticas-vistas.ts:17`

### Las cuentas y las monedas salen en otro orden (EST-37, baja)

- **En el iPhone:** Las cuentas siguen el orden que pusiste en Cuentas. Las monedas, la principal y luego las que más mueven, con su nombre («Dólar estadounidense»).
- **En la web:** Las cuentas van por orden alfabético. Las monedas, la principal y luego por código («EUR», «USD»).
- **Ejemplo, y prueba de cierre:** Orden propio «Sueldo, BCP, Ahorros»: la web enseña Ahorros, BCP, Sueldo.
- **Arreglo:** Ordenar con el orden guardado de las cuentas y por importe las monedas.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:39-58`, `Yala/App/Views/Statistics/TrendsTabView.swift:1361-1373`
- **Código Web:** `webapp/src/worker/lecturas/tendencias.ts:478`, `webapp/src/worker/lecturas/tendencias.ts:490`

### Elegir Ingresos o Gastos en la gráfica no filtra el resto (EST-38, baja)

- **En el iPhone:** Al elegir Ingresos o Gastos, el tipo queda como filtro para el resto de la pantalla, y con una categoría elegida el selector se bloquea y lo explica.
- **En la web:** La métrica solo cambia esa gráfica; las demás tarjetas siguen con las dos.
- **Arreglo:** Ninguno: el de la web es más simple. Dejar constancia.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:372`, `Yala/App/Views/Statistics/TrendsTabView.swift:682-693`, `Yala/App/ViewModels/StatisticsViewModel.swift:55-74`
- **Código Web:** `webapp/src/client/app/estadisticas/Tendencias.tsx:196`, `webapp/src/client/app/estadisticas/Tendencias.tsx:216`

### Faltan los «?» y las guías que explican cada tarjeta (EST-39, baja)

- **En el iPhone:** Cada gráfica y la cifra grande tienen un «?» que explica qué cuenta y qué no. La primera visita trae una guía por pestaña.
- **En la web:** Solo «Te queda» (y los avisos «≈») tienen explicación en Resumen. Tendencias, Distribución y Reportes no tienen ninguna.
- **Arreglo:** Poner el mismo «?» en cada tarjeta con el texto de la app.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:509`, `Yala/App/Views/Statistics/TrendsTabView.swift:1458`, `Yala/App/Views/Statistics/TrendsTabView.swift:1741`, `Yala/App/Views/Statistics/CategoriesTabView.swift:599`, `Yala/App/Views/Statistics/CategoriesTabView.swift:707`, `Yala/App/Views/Statistics/CategoriesTabView.swift:960`, `Yala/App/Views/Statistics/StatsHeroView.swift:175`, `Yala/App/Views/Statistics/StatsGuideSlot.swift:24`, `Yala/App/Views/Reports/FinancialReportView.swift:267`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:78-103`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-875)

- **EST-27.** Lo que sobra se llama «Diferencia», se eligen montos o porcentajes y se nombran hasta quince por columna. Los toques sobre el flujo no cambiaron (aplazado por Jürgen, 29-dic).
- **EST-28.** Sin tartas por ahora: decisión de Jürgen (30-dic). Distribución espera la propuesta que elija entre A, B y D.
- **EST-29.** Cada fila lleva su cambio contra el período anterior y el porcentaje con un decimal («12.4 %»). Se ven diez.
- **EST-33.** El botón dice «Ver las compras», como en la app.
- **EST-37.** Las cuentas siguen el orden guardado; las monedas, la principal y después las que más mueven, con su nombre.
- **EST-38.** Sin cambio, como dice el ticket: la métrica de la gráfica no filtra lo demás. Quien quiera ver un solo tipo lo tiene ahora en Filtros.
- **EST-39.** Un «?» en las tarjetas de gráficas de Tendencias y Distribución, en las categorías y la necesidad del Resumen, y en tres cifras y el título de la Comparativa. Son los textos de la app, sin lo que aquí no es cierto (mantener el dedo, los colores del iPhone).

Pruebas: `webapp/test/paridad3-estadisticas-filtros/`.
