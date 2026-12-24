---
id: uitest-switching-budgets-and-groups-below-the-mascot
status: done
priority: medium
area: "tests, mascot, planning, groups"
created: 2026-12-23
updated: 2026-12-23
source: "Gate del arreglo del conflicto del PR del abanico del «+» (23-dic-2026)"
---

# Dos pruebas de interfaz caen en iPhone porque la burbuja de la mascota baja las filas

**Dueño:** Frank. **Fecha:** 30-dic-2026.

`AdaptiveNavigationUITests.test_switchingBudgets_showsTheNewBudgetsSpentAmount` («No se ve la fila 2 de presupuestos»,
línea 183) y `test_switchingGroups_showsTheNewGroupsExpensesBalanceAndMembers` («No se ve la tarjeta de «Viaje a Oaxaca»»,
línea 298).

**Medido (23-dic-2026, iPhone 17 Pro, iOS 27.2):** rojas 1 de 1 en `2.4` (`47c6459bf`) y 2 de 2 con el PR 1674 encima.
Vienen de `2.4`, no de ese PR. En la grabación, la burbuja de la mascota ocupa sitio arriba de la lista: la fila «Fijos casa»
queda bajo la barra de pestañas y «Viaje a Oaxaca», más abajo todavía. La app se ve bien.

**Inferido, sin medir:** basta con que la prueba baje la lista hasta la fila antes de tocarla. La de grupos ya arrastra,
pero solo si la tarjeta existe en el árbol, y la lista perezosa todavía no la creó. Falta saber qué cambio las puso en rojo.

## Resuelto (23-dic-2026, YAL-733)

Las puso en rojo `78e3c5e32` (19-dic), que añadió la burbuja en cada pestaña. La nocturna de interfaz no las vio porque no
corría pruebas desde el 18-dic. Las dos bajan ahora la lista hasta la fila antes de tocarla (`scrollIntoReach` en
`AdaptiveNavigationUITests`), también si la tarjeta aún no existe. Verdes en iPhone 17 Pro, iOS 27.2.
