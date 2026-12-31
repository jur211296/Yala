---
id: 2026-12-29-paridad-estadisticas-y-reportes-detalles-1
status: done
priority: medium
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/Reportes.tsx
  - webapp/src/client/app/estadisticas/tipos.ts
  - webapp/src/client/app/navegacion.ts
---
# Paridad app y web: Estadísticas y Reportes: filtros y detalles (1 de 2)

**Qué gana la persona.** La Comparativa gana filtros y los enlaces recuerdan lo elegido.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-y-reportes-detalles-1`: ahí está cada diferencia con su captura.

## Arreglos

### La Comparativa no tiene filtros (EST-49, media)

- **En el iPhone:** El botón «Filtros» deja comparar solo algunas cuentas, categorías, etiquetas, necesidad, moneda, tipo o importe.
- **En la web:** No hay filtros, aunque el servidor ya acepta cuenta, categoría, etiqueta y necesidad.
- **Ejemplo, y prueba de cierre:** Comparar solo la tarjeta Visa de noviembre a diciembre: se puede en la app y no en la web.
- **Arreglo:** Añadir la hoja de filtros de Estadísticas a Reportes.
- **Nota:** Brecha vieja del 17-dic.
- **Código iPhone:** `Yala/App/Views/Reports/FinancialReportView.swift:457`, `Yala/App/Views/Reports/FinancialReportView.swift:114`
- **Código Web:** `webapp/src/client/app/Reportes.tsx:728-735`, `webapp/src/worker/lecturas/comparativa.ts:448`

### Estadísticas no tiene la pestaña Registros ni el botón «+» (EST-40, baja)

- **En el iPhone:** Las cuatro pestañas (Resumen, Tendencias, Distribución y Registros) comparten período y filtros, y el «+» flota encima.
- **En la web:** Son tres pestañas. Registros es otra sección con su propio período y sus propios filtros.
- **Ejemplo, y prueba de cierre:** Filtras por la cuenta BCP y pasas a Registros por el menú: en la app el filtro sigue; en la web, no.
- **Arreglo:** Conservar período y filtros al pasar de Estadísticas a Registros por el menú, o decidir que no.
- **Nota:** El «+» existe en la web en la barra.
- **Código iPhone:** `Yala/App/Views/Statistics/DetailContainerView.swift:644`, `Yala/App/Views/Statistics/DetailContainerView.swift:671`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:440`, `webapp/src/client/app/navegacion.ts:82`

### El enlace de Estadísticas no lleva período, pestaña ni filtros (EST-41, baja)

- **En el iPhone:** No aplica: la app no tiene enlaces. El período se conserva al cambiar de pantalla.
- **En la web:** Copiar la dirección abre siempre Resumen con el período de fábrica. Reportes sí guarda lo suyo.
- **Ejemplo, y prueba de cierre:** Compartes tu Distribución de noviembre y al otro lado se abre Resumen de este mes.
- **Arreglo:** Llevar periodo, tab y filtros a la dirección como en Reportes.
- **Nota:** Brecha vieja del 17-dic, solo de la web.
- **Código iPhone:** `Yala/App/Logic/StatisticsDeepLink.swift:1`
- **Código Web:** `webapp/src/client/app/estadisticas/tipos.ts:5-7`, `webapp/src/client/app/navegacion.ts:90`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-876)

- **EST-49.** La Comparativa tiene el botón «Filtros», con la misma hoja y los mismos chips que Estadísticas: cuentas, tipo, categorías, etiquetas, necesidad, moneda, importe y nota. «Solo Visa, de noviembre a diciembre» se compara igual que en el iPhone, y una fila abre Registros con esos filtros puestos.
- **EST-40.** El período y los filtros siguen al pasar por el menú de Estadísticas a Registros: lo hizo YAL-864. Aquí se comprobó con el ejemplo de la cuenta BCP y se sumó Reportes, en los dos sentidos. Registros sigue siendo su propia sección.
- **EST-41.** La dirección de Estadísticas lleva pestaña, período, con qué se compara, reparto y filtros. Un enlace a la Distribución de noviembre abre la Distribución de noviembre. El importe y la nota no se escriben en la dirección, por la norma de la web.

**Aplazado** (ajuste de Jürgen del 29-dic, 19:50): qué pasa al tocar una gráfica, su leyenda o sus filas. No se cambió; va con la propuesta que elija entre A, B y D.

Pruebas: `webapp/test/paridad3-estadisticas-reportes/`. Capturas: `capturas/2026-12-30-paridad3-estadisticas-reportes/`.
