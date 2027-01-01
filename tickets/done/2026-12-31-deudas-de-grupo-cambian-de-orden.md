---
id: 2026-12-31-deudas-de-grupo-cambian-de-orden
status: done
priority: medium
area: "groups, tests"
created: 2026-12-31
updated: 2026-12-31
source: Rojo intermitente encontrado en el gate de YAL-920 (devoluciones E, modelo del iPhone), ajeno a ese cambio.
toca:
  - Yala/Services/Groups/GroupBalanceService.swift
  - YalaTests/Paridad4GruposBandeja/RecordarYMarcarTodoTests.swift
---
# Las deudas de un grupo pueden salir en otro orden cada vez que se recalculan

`MarcarTodoGuardadoTests/siLlegaUnPagoPorConfirmar_noApuntaNada()` falla a veces, con las mismas deudas en otro orden
(`RecordarYMarcarTodoTests.swift:197`). Medido el 2026-12-31: un rojo en la suite completa (21.286 casos) y uno en tres
corridas de la suite a solas.

**Causa, leída en el código:** `GroupBalanceService.consolidateDebts` recorre un `Dictionary` (`for (key, amount) in
netAmounts`), cuyo orden no es estable. `DebtSimplificationService.simplify` ya ordena sus monedas por eso mismo.

**Efecto posible para la persona (inferido, no visto en pantalla):** sin simplificar deudas, las filas de «quién debe a quién»
podrían cambiar de sitio al recalcular los saldos. Los importes no cambian.

**Arreglo propuesto:** ordenar el resultado de `consolidateDebts` con un criterio fijo (moneda, quien debe, a quién). No basta
con comparar conjuntos en la prueba: taparía el salto de filas.

## Cierre (2026-12-31)

Hecho con el arreglo propuesto: `consolidateDebts` devuelve las deudas ordenadas. Son las mismas 4 líneas del PR #1844,
copiadas en el PR de YAL-937 porque el rojo ya paraba el CI de otros PR (decisión A, 31-dic-2026).
