---
id: 2026-12-29-paridad-estadisticas-y-reportes-detalles-2
status: backlog
priority: low
area: "web, app, statistics"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/Calculators/PivotTableCalculator.swift
  - Yala/App/Views/Statistics/CategoriesTabView.swift
  - webapp/src/client/app/Reportes.tsx
  - webapp/src/client/app/ajustes/CorreoYAlertas.tsx
  - webapp/src/client/i18n/areas/reportes.ts
---
# Paridad app y web: Estadísticas y Reportes: filtros y detalles (2 de 2)

**Qué gana la persona.** La Comparativa gana filtros y los enlaces recuerdan lo elegido.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-y-reportes-detalles-2`: ahí está cada diferencia con su captura.

## Arreglos

### Dos categorías o cuentas con el mismo nombre (EST-51, baja)

- **En el iPhone:** La tabla junta en una fila todo lo que se llama igual.
- **En la web:** Cada una tiene su fila.
- **Ejemplo, y prueba de cierre:** Dos cuentas «Ahorros», con S/ 100 y S/ 200 de gasto: la app enseña una fila de 300; la web, dos.
- **Arreglo:** En la app: agrupar por identificador.
- **Código iPhone:** `Yala/App/Logic/Calculators/PivotTableCalculator.swift:217-224`
- **Código Web:** `webapp/src/worker/lecturas/comparativa.ts:135-150`

### En «Todo el tiempo» faltan los atajos a un mes (EST-53, baja)

- **En el iPhone:** La tarjeta «Para comparar, elige un mes o un año» trae los botones «Este mes» y «Mes pasado».
- **En la web:** El mismo título, sin botones.
- **Arreglo:** Añadir los dos botones.
- **Código iPhone:** `Yala/App/Views/Reports/ReportComparisonViews.swift:83-125`, `Yala/App/Views/Reports/FinancialReportView.swift:527`
- **Código Web:** `webapp/src/client/app/Reportes.tsx:736`

### Desglosar: arrastrar y ver un ejemplo (EST-54, baja)

- **En el iPhone:** Los niveles se reordenan arrastrando, con un ejemplo «Así se verá la tabla» y un botón para guardar.
- **En la web:** Con flechas Subir y Bajar, y la tabla cambia al momento.
- **Arreglo:** Ninguno: misma función.
- **Código iPhone:** `Yala/App/Views/Reports/GroupingReorderSheet.swift:58`
- **Código Web:** `webapp/src/client/app/Reportes.tsx:349-399`

### «Te quedó» no dice cuánto te quedó antes con palabras (EST-55, baja)

- **En el iPhone:** Una tarjeta dice «Ingresos menos gastos. En noviembre te quedaron S/ 300».
- **En la web:** La cifra «Te quedó» lleva su cambio, sin explicar que son ingresos menos gastos. En el CSV, la misma fila se llama «Flujo neto».
- **Arreglo:** Usar un solo nombre para el neto dentro de Reportes.
- **Código iPhone:** `Yala/App/Views/Reports/NetFlowSummaryView.swift:35-44`
- **Código Web:** `webapp/src/client/app/Reportes.tsx:429`, `webapp/src/client/app/Reportes.tsx:619`, `webapp/src/client/app/Reportes.tsx:183`

### Los ingresos se reparten de otra forma (EST-26, baja)

- **En el iPhone:** Con ingresos a la vista, la lista pasa sola a subcategorías.
- **En la web:** Los ingresos se pueden ver por categoría, subcategoría, comercio o cuenta.
- **Arreglo:** Dejarlo como está o permitirlo en la app.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:1119`
- **Código Web:** `webapp/src/client/app/estadisticas/Distribucion.tsx:367`

### El resumen semanal o mensual no dice cuándo llega ni qué días cuenta (EST-75, baja)

- **En el iPhone:** Al editar el resumen se lee el próximo envío y los días que contará, y «Probar» manda uno al momento.
- **En la web:** Se cambia la hora, el día, el dato y si está activo, pero sin próximo envío ni prueba.
- **Arreglo:** Añadir el texto del próximo envío.
- **Código iPhone:** `Yala/App/Views/Settings/NotificationEditorSheet.swift:269`, `Yala/App/Views/Settings/NotificationEditorSheet.swift:577`, `Yala/App/Logic/ReportUpcomingLogic.swift:28`
- **Código Web:** `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:508-513`, `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:642`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
