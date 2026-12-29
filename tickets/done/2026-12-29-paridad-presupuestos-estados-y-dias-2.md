---
id: 2026-12-29-paridad-presupuestos-estados-y-dias-2
status: done
priority: low
area: "web, budgets"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - shared-core/src/logic/budgets.ts
  - webapp/src/client/app/Presupuestos.tsx
  - webapp/src/client/app/panel/Tarjetas.tsx
  - webapp/src/worker/lecturas/presupuestos.ts
---
# Paridad app y web: Presupuestos: los mismos avisos y los mismos días (2 de 2)

**Qué gana la persona.** «En el límite» desde el 80 %, «Llegaste al límite» al 100 % justo y los días que quedan contando hoy.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-presupuestos-estados-y-dias-2`: ahí está cada diferencia con su captura.

## Arreglos

### La gráfica del gasto acumulado llega a días futuros en la web (PRE-27, baja)

- **En el iPhone:** La línea llega hasta hoy.
- **En la web:** Si hay un gasto con fecha futura, la línea sigue hasta ese día.
- **Ejemplo, y prueba de cierre:** Hoy 10 y un gasto fechado el 20: la app corta en el 10; la web llega al 20.
- **Arreglo:** Web: cortar en hoy, o decidir lo contrario en la app.
- **Código iPhone:** `Yala/App/ViewModels/BudgetsViewModel.swift:717`
- **Código Web:** `webapp/src/worker/lecturas/presupuestos.ts:372`

### El «≈» de otra moneda aparece más en la web (PRE-28, baja)

- **En el iPhone:** Solo sale si al menos el 5 % de lo gastado usó una tasa aproximada.
- **En la web:** Sale con cualquier gasto convertido con tasa aproximada, por pequeño que sea.
- **Ejemplo, y prueba de cierre:** S/ 1,000 gastados, S/ 10 de ellos con tasa aproximada (1 %): app «S/ 1,000»; web «≈ S/ 1,000».
- **Arreglo:** Núcleo: aplicar el mismo umbral del 5 %.
- **Código iPhone:** `Yala/App/Logic/Helpers/ApproximateMarkThreshold.swift:29`, `Yala/App/ViewModels/BudgetsViewModel.swift:949`
- **Código Web:** `shared-core/src/logic/budgets.ts:175`, `shared-core/src/logic/budgets.ts:153`

### La tarjeta de Presupuestos del Panel enseña una cantidad distinta (PRE-38, baja)

- **En el iPhone:** Enseña 3 favoritos en tamaño mediano y hasta 5 en grande.
- **En la web:** Enseña todos los favoritos y, sin ninguno, los 2 más gastados.
- **Ejemplo, y prueba de cierre:** Con 7 favoritos: 5 como mucho en la app, 7 en la web.
- **Arreglo:** Decidir un tope común.
- **Nota:** Es más del área Panel; se anota para no perderla.
- **Código iPhone:** `Yala/App/Views/Settings/BudgetsFavoritesSettingsView.swift:205`
- **Código Web:** `webapp/src/client/app/panel/Tarjetas.tsx:580`

### El ícono y el color del presupuesto no salen igual (PRE-25, baja)

- **En el iPhone:** Salen de las categorías que el presupuesto cuenta.
- **En la web:** Salen de buscar una categoría que se llame como el presupuesto; si no hay, un ícono genérico.
- **Ejemplo, y prueba de cierre:** Presupuesto «Salidas» que cuenta Restaurantes: la app enseña el ícono de Restaurantes; la web, el genérico.
- **Arreglo:** Web: tomar ícono y color de las subcategorías del presupuesto.
- **Código iPhone:** `Yala/App/ViewModels/BudgetsViewModel.swift:1102`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:44`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-29 (YAL-826). Pruebas en `webapp/test/paridad-presupuestos/`.

- **PRE-27** La línea del gasto llega hasta hoy.
- **PRE-28** El «≈» sale si al menos el 5 % de lo gastado usó una tasa aproximada.
- **PRE-38** La tarjeta del Panel enseña 5 favoritos como mucho; sin favoritos, los 2 más gastados (decisión del 29-dic-2026).
- **PRE-25** El ícono y el color salen de las subcategorías del presupuesto, con la regla de la app.
