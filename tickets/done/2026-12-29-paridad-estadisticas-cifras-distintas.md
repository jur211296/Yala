---
id: 2026-12-29-paridad-estadisticas-cifras-distintas
status: done
priority: high
area: "web, app, statistics"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/Helpers/DateAlignmentHelper.swift
  - Yala/App/ViewModels/FinancialReportViewModel.swift
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/estadisticas/Sankey.tsx
  - webapp/src/client/app/estadisticas/Tendencias.tsx
  - webapp/src/client/app/estadisticas/calculos.ts
  - webapp/src/worker/lecturas/registros.ts
  - webapp/src/worker/lecturas/sankey.ts
  - webapp/src/worker/lecturas/tendencias.ts
---
# Paridad app y web: Estadísticas: la cuenta en dólares y lo que falta pagar

**Qué gana la persona.** «Por cuenta» enseña cada cuenta en su moneda y el flujo de dinero incluye lo planificado.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-cifras-distintas`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿Hasta qué día se compara con el mes pasado? Recomendación: cortar en hoy en todas partes: habría que cambiar la app.

## Arreglos

### La Comparativa corta el mes anterior en otro día (EST-03, alta)

- **En el iPhone:** En un período en curso compara hasta el último día en que registraste algo.
- **En la web:** Compara hasta el día de hoy, como el resto de Estadísticas (también las de la app).
- **Ejemplo, y prueba de cierre:** Hoy es 29 de diciembre, tu último registro es del 20 y el 25 de noviembre gastaste S/ 500: la app deja ese gasto fuera de noviembre; la web lo suma. El «Cambio» de la fila y de «Te quedó» sale distinto.
- **Arreglo:** Decidir una sola regla. Lo coherente es cortar en hoy, como Resumen, Tendencias y Distribución de la app: cambiar la Comparativa de la app.
- **Nota:** Brecha vieja del 17-dic, marcada «decidir si se iguala». En «Este mes», «Esta semana», «Este año» y «Mi mes».
- **Código iPhone:** `Yala/App/ViewModels/FinancialReportViewModel.swift:249`, `Yala/App/Logic/Helpers/DateAlignmentHelper.swift:462-487`
- **Código Web:** `webapp/src/worker/lecturas/comparativa.ts:372`, `webapp/src/worker/lecturas/estadisticas.ts:48-71`

### El flujo de dinero no incluye lo que falta pagar (EST-06, alta)

- **En el iPhone:** En el mes en curso, «Flujo de dinero» añade una rama «Planificados» con «Recurrentes» y «Suscripciones» pendientes, y la nota «Solo se incluyen pagos recurrentes y suscripciones del mes en curso».
- **En la web:** «A dónde va tu dinero» solo reparte lo ya gastado; lo demás es «Te queda».
- **Ejemplo, y prueba de cierre:** Ingresos S/ 3,000, gastos S/ 1,000 y alquiler pendiente de S/ 1,500: la app dibuja Planificados 1,500 y «Diferencia» 500; la web, «Te queda» 2,000.
- **Arreglo:** Traer los pendientes a «A dónde va tu dinero», o decidir que ninguno de los dos los pinte.
- **Código iPhone:** `Yala/App/Logic/Calculators/SankeyFlowCalculator.swift:65`, `Yala/App/Logic/Calculators/SankeyFlowCalculator.swift:151-168`, `Yala/App/Views/Statistics/CategoriesTabView.swift:738`
- **Código Web:** `webapp/src/client/app/estadisticas/calculos.ts:94-104`, `webapp/src/worker/lecturas/sankey.ts:1 (el cálculo con planificados existe y ya no se usa)`

### «Por cuenta» enseña una cuenta en dólares convertida a soles (EST-09, alta)

- **En el iPhone:** Cada cuenta sale en su propia divisa.
- **En la web:** Todas salen convertidas a tu divisa principal, sin decirlo en la tarjeta.
- **Ejemplo, y prueba de cierre:** Cuenta en dólares con un gasto de US$ 100 a 3.75: la app dice Salidas US$ 100; la web, S/ 375.
- **Arreglo:** Sumar en nativo por cuenta y dejar en la principal solo las tarjetas con varias divisas, como la Comparativa web.
- **Nota:** Brecha vieja del 17-dic. La Comparativa web ya lo hace bien (comparativa.ts:210).
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:1301`, `Yala/App/Views/Statistics/TrendsTabView.swift:1424`
- **Código Web:** `webapp/src/worker/lecturas/tendencias.ts:463-477`

### «Ver compras» de gastos hormiga abre más registros de los que suma (EST-18, media)

- **En el iPhone:** «Ver las compras» abre solo los registros de los comercios de la tarjeta.
- **En la web:** Con más de un comercio, «Ver compras» abre todos los gastos hasta el tope, también los que no se repiten y no están en la suma.
- **Ejemplo, y prueba de cierre:** Tope S/ 12; Café (4 compras) y Bus (5) suman 9 compras, y hay 6 compras sueltas de menos de S/ 12: la app abre 9 registros; la web, 15.
- **Arreglo:** Pasar a Registros la lista de comercios de la tarjeta, no solo el importe máximo.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:823-835`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:182`, `webapp/src/client/app/Estadisticas.tsx:421`

### La curva de saldo ignora los filtros que no son de cuenta (EST-23, media)

- **En el iPhone:** La curva de saldo sigue los filtros puestos.
- **En la web:** Solo atiende al filtro de cuentas; con una etiqueta, una categoría o una necesidad puesta sigue enseñando el saldo entero.
- **Ejemplo, y prueba de cierre:** Etiqueta «Viaje» con S/ 300 de gasto en el mes y saldo total S/ 8,000: con el filtro puesto, la web sigue en 8,000 y la app dibuja solo lo de esa etiqueta.
- **Arreglo:** Decidir cuál es la buena. Un saldo con etiqueta no es un saldo: lo claro es avisar en la web de que ese filtro no aplica al saldo.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:574-592`, `Yala/App/ViewModels/StatisticsViewModel.swift:738`
- **Código Web:** `webapp/src/worker/lecturas/tendencias.ts:299-304`, `webapp/src/worker/lecturas/tendencias.ts:493-503`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-29 (YAL-829). Pruebas en `webapp/test/paridad-estadisticas/` y `YalaTests/ParidadEstadisticas/`.

- **EST-03** La Comparativa corta el período anterior en el día equivalente a hoy: los S/ 500 del 25 de noviembre entran (decisión del 29-dic-2026).
- **EST-06** «A dónde va tu dinero» incluye la rama «Planificados»: 1,500 pendientes y quedan 500, con la nota del mes en curso.
- **EST-09** «Por cuenta» usa la divisa de cada cuenta: US$ 100. Solo una tarjeta con varias divisas usa la principal, con «≈».
- **EST-18** «Ver compras» abre las 9 de la tarjeta, con el filtro «Gastos hormiga».
- **EST-23** La curva de saldo es la de las cuentas y solo la cambia ese filtro; con otro, la tarjeta avisa «Tu saldo no cambia con este filtro» en los dos lados y en 16 idiomas (Jürgen, opción A, 29-dic-2026).
