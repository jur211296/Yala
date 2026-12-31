---
id: 2026-12-30-devoluciones-e-presupuesto
status: done
area: "budgets, widgets, web, mcp"
priority: high
created: 2026-12-30
updated: 2026-12-31
source: YAL-915, visto al preparar la maqueta de devoluciones (YAL-917)
---

# El presupuesto suma una devolución en lugar de restarla

## Qué pasaba

Un registro positivo en una categoría de gasto es una devolución. El Panel, Estadísticas y Registros la restaban; el presupuesto
sumaba su valor absoluto. Con S/ 276 de otros gastos, S/ 100 gastados y S/ 85 devueltos decía S/ 461 en vez de S/ 291.

## Resolución (2026-12-31)

Lo gastado de un presupuesto suma con signo en la app, los widgets, los avisos, la nota de salud, Yala web y el conector de
ChatGPT. También el desglose, los registros, la gráfica por día, la propuesta de límite y la predicción.

- Si devolvieron más de lo que se gastó, sale negativo y la barra queda vacía.
- Una compra muy grande que se devuelve no mueve el límite «según lo que gastas» ni la predicción del cierre.
- Los gastos de grupo siguen contando solo tu parte y otra moneda se convierte igual que antes.
- Un presupuesto sin devoluciones da la misma cifra.

La regla está en `.claude/rules/ingreso-gasto.md`, «Lo gastado de un presupuesto». Es la primera de las 15 sesiones de
`tickets/backlog/implementar-devoluciones-de-gasto.md`; la unión entre un ingreso y su gasto llega en las siguientes.
