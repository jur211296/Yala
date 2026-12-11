---
id: budget-tied-to-income-or-expense
status: done
priority: medium
area: budgets
created: 2026-07-01
updated: 2026-12-10
card: tablero-presupuesto-que-se-adapta-a-tus-ingresos-ro56
source: YalaWiki/Ideas/Presupuesto adaptado a ingreso o egreso (?).md
---


# Presupuesto adaptado a ingreso o egreso (?)

## La idea
>

## Por que importa
>

## Notas
- Capturado originalmente en Inbox sin desarrollo; reubicado en la limpieza del vault del 2026-07-01.

migrated from YalaWiki Ideas/Presupuesto adaptado a ingreso o egreso (?).md @ 1934e8ad

## Medido en 2.1 (triage 2026-10-08)

- `Budget` solo admite un `limitAmount` fijo; no hay presupuesto como porcentaje de los ingresos ni presupuesto de ingresos.
- **Decisión (la idea no tiene cuerpo y lleva «(?)»):** A) el límite como porcentaje de los ingresos del período; B) presupuestos de ingresos (una meta que alcanzar); C) descartarla. **Recomendada: A**, con prioridad `low`.

Triage 2026-10-08: abierto · sin prioridad → low · idea válida pero sin definir; no existe nada equivalente.

## Construido (2026-12-10, Presupuestos y avisos con IA 2.4, lote 2)

Lo absorbe el lote 2 de `2026-12-07-maquetas-presupuestos-ia-2-4` (Jürgen, 9-dic-2026: «todo lo recomendado», A1 con P1).

- **Qué cambia para la persona:** en un presupuesto mensual, el editor pregunta «¿Cómo se fija el límite?»: un monto fijo
  (como siempre), según lo que ganas (un porcentaje de lo cobrado en el mes más los ingresos fijos que detecta el Flujo
  de caja y aún no llegan; si uno pasa su día sin llegar, el límite baja ese día y se dice) o según lo que gastas (lo
  típico de 3 meses completos, sin compras aisladas; cambia el día 1). La fila y el detalle dicen la regla. Gratis y sin IA.
- **Se guarda la regla, no la cifra** (`Budget.limitRule`, `Budget.limitRulePercent`): la cifra la deriva una sola
  función (`Yala/App/Logic/LimiteDelPresupuesto/`), que leen Planificación, Panel, Salud financiera, la nota de salud,
  Insights, el widget, Yala IA y los avisos. Un presupuesto de antes queda en «fijo» sin migración. `limitAmount` sigue
  siendo el monto escrito: el respaldo sin datos y lo que leen las versiones de antes.
- **iCloud:** `CD_Budget.CD_limitRule` (STRING) y `CD_limitRulePercent` (DOUBLE) en los dos `.ckdb` de desarrollo y en
  `pendingProductionDeploy`: Dan los despliega a Production antes de subir 2.4 (`scripts/asc-preflight.sh` frena la subida
  mientras tanto).

## Lote 4 (2026-12-10): la regla viaja por la nube y el «≈» en los cuatro sitios

Lo que estaba pendiente o residual aquí lo resolvió el lote 4 de Presupuestos y avisos con IA 2.4:

- **Modo Nube:** `budgets.limit_rule` y `limit_rule_percent` viajan desde el manifiesto v15 (migración
  `qa/cloud/g44_01_budget_limit_rule.sql`). Van `safe` y sin `group_key`: dentro del grupo `budget`, un teléfono v14
  recibiría el grupo incompleto. «Fijo» y el 0 viajan como NULL, y NULL llega como «fijo». Con un Worker v14 el cambio se
  apunta por columna y se reemite al subir a v15, más lo que la 2.4 guardó sin reloj. Orden para Dan: DDL → Worker → app.
- **«≈» del límite:** la línea gris de la fila, la tarjeta y las filas del Panel (con las magnitudes de lo gastado y
  `rowApproximateMarks`), la gráfica (tarjeta, línea y VoiceOver) y la frase de la predicción (sobre |diferencia|).
- **Meses pasados de la gráfica:** cada mes con su propio límite (`delPeriodo` por período), con «≈» si sale aproximado.
  Un presupuesto fijo sigue con una sola línea.
- **«Ajustar a S/ X» del aviso:** abre el editor del presupuesto con el monto puesto y la regla en «fijo»; no guarda nada
  solo. Sin datos del aviso, abre el detalle como antes.

Queda fuera, anotado: «Para llegar, unos S/ X por día» del detalle de la predicción no lleva «≈» (el lote solo pedía la
diferencia), y la frase de la predicción en el detalle del Flujo de caja (`CashFlowDetailLineRow`) tampoco, porque ese
fichero quedaba fuera del lote.
