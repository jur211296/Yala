---
id: 2026-12-31-uitest-presupuesto-al-limite-no-llega-a-la-ultima-fila
status: backlog
priority: low
area: "budgets, qa"
created: 2026-12-31
updated: 2026-12-31
source: Medido en el gate de YAL-918.
toca:
  - YalaUITests/Flows/BudgetAtLimitUITests.swift
---
# La prueba del presupuesto «En el límite» no llega a la última fila

**Qué pasa.** `BudgetAtLimitUITests.test_budgetAt90Percent_saysAtLimit_inTheRowAndTheDetail` falla con «No se llegó a la fila de «QA Limite»». La app está bien: el video de la corrida enseña la fila con «En el límite».

**Causa, medida en el video.** El ayudante `row` pide que la fila acabe al menos 140 pt por encima del borde de abajo. Con el seed del 31 de diciembre «QA Limite» es la última de la lista, y con la lista al final reposa a unos 107 pt. Baja doce veces y se rinde.

**Arreglo propuesto.** Pedir que la fila quede por encima de la barra de pestañas (unos 83 pt) en vez de 140.

**Dueño y fecha.** Frank, antes del 15-ene-2027.

**Listo cuando.** La prueba pasa con «QA Limite» de última fila.
