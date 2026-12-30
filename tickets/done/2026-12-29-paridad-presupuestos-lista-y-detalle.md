---
id: 2026-12-29-paridad-presupuestos-lista-y-detalle
status: done
priority: medium
area: "web, budgets"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/PresupuestoDetalle.tsx
  - webapp/src/client/app/Presupuestos.tsx
  - webapp/src/client/app/panel/Tarjetas.tsx
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/lecturas/presupuestos.ts
---
# Paridad app y web: Presupuestos: otros meses y por categoría

**Qué gana la persona.** Ves otros períodos, eliges favoritos y abres por categoría.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-presupuestos-lista-y-detalle`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede elegir qué presupuestos salen en el Panel y el widget, ni su orden, desde la web (PRE-09, media)

- **En el iPhone:** Mantener pulsado un presupuesto lo pone o lo quita del widget; la estrella abre una pantalla para marcarlos y ordenarlos; el editor también tiene «Mostrar en el widget».
- **En la web:** Se ve la estrella del que ya lo es, pero no se puede marcar, quitar ni ordenar.
- **Arreglo:** Web: botón de estrella en el detalle y una hoja para ordenar.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetsListView.swift:393`, `Yala/App/Views/Planning/PlanningView.swift:115`, `Yala/App/Views/Settings/BudgetsFavoritesSettingsView.swift:85`, `Yala/App/Views/Planning/BudgetEditorView.swift:589`, `Yala/App/Views/Panel/BudgetsWidget.swift:66`, `Yala/App/Views/Panel/PanelWidgetSection.swift:715`, `Yala/App/Views/Panel/BudgetsWidget.swift:59`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:55`, `webapp/src/worker/escrituraPlanificacion.ts:264`, `webapp/src/client/app/panel/Tarjetas.tsx:577`, `webapp/src/client/app/panel/Tarjetas.tsx:656`

### La web no predice cómo vas a cerrar el presupuesto (PRE-10, media)

- **En el iPhone:** Fila y detalle dicen «Cierras en ~S/ X», cuánto sobre o bajo lo planeado, el rango y cuánto gastar por día para llegar.
- **En la web:** No aparece ninguna predicción; solo el cupo de hoy.
- **Arreglo:** Portar la predicción al servidor de la web y enseñarla en la fila y el detalle.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetRowView.swift:111`, `Yala/App/Views/Planning/BudgetDetailView.swift:245`, `Yala/App/Logic/PrediccionGasto/PrediccionGastoVistas.swift:380`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:84`, `webapp/src/client/app/Presupuestos.tsx:41`

### La lista de la web solo enseña el período de hoy y mezcla todos los tipos (PRE-12, media)

- **En el iPhone:** Eliges Semanal, Mensual, Mi mes, Anual o Único, y te mueves a semanas, meses o años anteriores con flechas o rueda; toda la lista cambia de período.
- **En la web:** Una sola lista con todos los tipos en su período actual. Para ver otro período hay que abrir cada presupuesto.
- **Ejemplo, y prueba de cierre:** ¿Cómo quedaron todos los presupuestos de noviembre?: la app lo enseña en una pantalla; en la web se abre uno por uno.
- **Arreglo:** Web: selector de tipo y flechas de período sobre la lista; el servidor ya sabe calcular otros períodos en el detalle.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetsListView.swift:79`, `Yala/App/Views/Planning/BudgetsListView.swift:138`, `Yala/App/Views/Planning/BudgetsListView.swift:206`, `Yala/App/ViewModels/BudgetsViewModel.swift:474`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:98`, `webapp/src/client/app/PresupuestoDetalle.tsx:484`

### «Por categoría»: la app agrupa por categoría y se abre a subcategorías; la web solo lista subcategorías (PRE-19, media)

- **En el iPhone:** En Gráficas ves cada categoría con su total y debajo las subcategorías; al tocar una categoría se quedan solo las suyas.
- **En la web:** Una lista plana de subcategorías; al tocar una filtra los registros de debajo.
- **Ejemplo, y prueba de cierre:** Supermercado S/ 300 y Restaurantes S/ 200: la app dice «Alimentación S/ 500»; la web no enseña esa suma.
- **Arreglo:** Web: agrupar por categoría y abrir a subcategorías, sin perder el filtro.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetChartsView.swift:199`, `Yala/App/Views/Planning/BudgetChartsView.swift:531`, `Yala/App/ViewModels/BudgetsViewModel.swift:775`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:529`, `webapp/src/worker/lecturas/presupuestos.ts:345`

### La web limita hasta dónde puedes ir hacia atrás y adelante (PRE-35, baja)

- **En el iPhone:** Te mueves sin tope con las flechas o eligiendo un período en la rueda.
- **En la web:** Solo flechas, hasta 60 períodos atrás y 12 adelante; sin salto directo.
- **Ejemplo, y prueba de cierre:** Presupuesto semanal: en la web no se ve nada de hace más de 60 semanas (unos 14 meses).
- **Arreglo:** Web: ampliar el tope en los semanales y añadir un selector para saltar.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetsListView.swift:79`, `Yala/App/Views/Planning/BudgetChartsView.swift:183`
- **Código Web:** `webapp/src/worker/lecturas/presupuestos.ts:147`, `webapp/src/client/app/PresupuestoDetalle.tsx:484`

### No se puede leer el gasto acumulado de un día concreto en la gráfica de la web (PRE-36, baja)

- **En el iPhone:** Arrastras el dedo por la gráfica y ves el acumulado de ese día; cada sección tiene una «i» que la explica.
- **En la web:** La línea se ve pero no enseña el valor de cada día, y no hay ayudas.
- **Arreglo:** Web: mostrar el valor al pasar el puntero o tocar.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetChartsView.swift:399`, `Yala/App/Views/Planning/BudgetChartsView.swift:685`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:156`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-870)

La lista tiene selector de tipo (Semanal, Mensual, Mi mes, Anual, Único), flechas y un selector para saltar a un mes, año o semana: noviembre entero se ve en una pantalla. Los topes llegan a diez años atrás. El detalle tiene la estrella, y la lista una hoja para ordenar los favoritos. «Cierras en ~S/ X» sale en la fila y en el detalle, solo en meses de calendario, como en la app. «Por categoría» agrupa y se abre a subcategorías sin perder el filtro. La gráfica dice el acumulado del día que señalas.

- Pantallas: `presupuestos/{Periodo,Favoritos,Cierre}.tsx`. Servidor: `lecturas/presupuestos.ts` y `lecturas/presupuestosCierre.ts`.

Pruebas: `webapp/test/paridad3-presupuestos/`. Capturas: `capturas/2026-12-30-paridad3-presupuestos/`. Se ve cuando Dan aplique la migración y despliegue la web.
