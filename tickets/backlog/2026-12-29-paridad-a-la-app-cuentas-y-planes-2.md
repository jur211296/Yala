---
id: 2026-12-29-paridad-a-la-app-cuentas-y-planes-2
status: backlog
priority: medium
area: "app, budgets"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Planning/BudgetChartsView.swift
  - Yala/App/Views/Planning/BudgetDetailView.swift
  - Yala/App/Views/Planning/BudgetsListView.swift
  - Yala/App/Views/Planning/Metas24/MetaDetailView.swift
  - Yala/App/Views/Planning/Metas24/MetaEditorView.swift
  - Yala/App/Views/Planning/Metas24/MetasListView.swift
---
# Paridad app y web: ¿Lo llevamos al iPhone? Cuentas y planificación (2 de 3)

**Qué gana la persona.** Hoy solo en la web: el total de tus presupuestos, el costo de tus suscripciones, abrir los registros de una cuenta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-cuentas-y-planes-2`: ahí está cada diferencia con su captura.

## Arreglos

### La lista de registros que cuentan en el presupuesto solo está en la web (PRE-20, media)

- **En el iPhone:** El detalle no enseña qué registros suman; hay que ir a Registros y filtrar.
- **En la web:** «Registros que cuentan» los lista con su importe, y se filtran por subcategoría.
- **Arreglo:** App: añadir la lista de registros al detalle o a Gráficas.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetDetailView.swift:305`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:559`, `webapp/src/worker/lecturas/presupuestos.ts:425`

### El total de todos los presupuestos juntos solo está en la web (PRE-21, media)

- **En el iPhone:** No hay una cifra conjunta en la lista.
- **En la web:** Si se pueden sumar, arriba sale una tarjeta con lo que queda entre todos.
- **Ejemplo, y prueba de cierre:** Dos mensuales por categorías, S/ 1,000 y S/ 500, con S/ 400 y S/ 100 gastados: la web dice que quedan S/ 1,000 entre todos.
- **Arreglo:** App: añadir la tarjeta del total con las mismas condiciones.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetsListView.swift:345`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:196`, `webapp/src/client/app/PresupuestoDetalle.tsx:104`

### Tocar un mes del historial solo te lleva a él en la web (PRE-34, baja)

- **En el iPhone:** Las barras de los 6 períodos enseñan la cifra, pero tocarlas no cambia el período.
- **En la web:** Tocar una barra abre ese período.
- **Arreglo:** App: que tocar la barra cambie el período de la gráfica.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetChartsView.swift:306`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:215`

### La lista de movimientos de una meta solo está en la web (PRE-45, media)

- **En el iPhone:** El detalle no enseña qué entró, salió o se usó.
- **En la web:** «Movimientos» lista cada entrada, retiro, uso y baja.
- **Arreglo:** App: añadir la lista al detalle.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetaDetailView.swift:85`
- **Código Web:** `webapp/src/client/app/Metas.tsx:313`

### El color de la meta solo se elige en la web, y la app no lo enseña (PRE-46, baja)

- **En el iPhone:** No hay color: todas las barras van en el color de la app.
- **En la web:** Eliges un color y la barra lo usa.
- **Ejemplo, y prueba de cierre:** Meta roja en la web: en la app se ve igual que las demás.
- **Arreglo:** Decidir: que la app también lo ofrezca y lo pinte, o quitarlo de la web.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetasListView.swift:313`, `Yala/App/Views/Planning/Metas24/MetaEditorView.swift:75`
- **Código Web:** `webapp/src/client/app/Metas.tsx:703`

### Aviso de la mascota «te falta poco» y botón Agregar en la tarjeta: solo en la web (PRE-50, baja)

- **En el iPhone:** Para agregar hay que abrir la meta; no hay ese aviso.
- **En la web:** La mascota dice qué meta va más avanzada y cuánto falta, y cada tarjeta tiene «Agregar».
- **Arreglo:** App: valorar el botón y el aviso.
- **Código iPhone:** `Yala/App/Views/Planning/Metas24/MetasListView.swift:313`
- **Código Web:** `webapp/src/client/app/Metas.tsx:187`, `webapp/src/client/app/Metas.tsx:120`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
