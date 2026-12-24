---
id: dos-ediciones-del-mismo-gasto-de-grupo-suman-los-dos-repartos
status: backlog
priority: medium
area: "groups, sync"
created: 2026-12-23
updated: 2026-12-23
source: "encargo 2026-12-23-dinero-2-grupos-ventas-tarjetas-panel (YAL-730)"
---

# Dos personas editan el mismo gasto de grupo sin conexión y los dos repartos se suman

`GroupExpenseService.updateExpense` borra los repartos y crea otros con id nuevo. Con dos ediciones sin conexión quedan los
dos juegos, y Balances y Estadísticas los suman (lo fija `RepartosDuplicadosBalanceTests`). Leído en el código; no
reproducido con dos teléfonos.

## Propuesta

Reutilizar el reparto de cada persona al editar: los dos teléfonos escriben la misma fila y gana la última edición. No pide
columna nueva. Toca el canal de sincronización de Grupos.
