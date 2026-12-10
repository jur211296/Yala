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

## Pendiente: el canal del Modo Nube (BLOQUEANTE para el lote)

Las dos columnas no viajan todavía por el Modo Nube: la cadena pide archivos fuera del `toca:` del lote
(`Yala/Services/CloudSync/SyncCapability.swift` —`clientManifestVersion` 15 y su `since`—, `DeltaEmitter.swift`,
`CloudSyncEngine.swift` y `AccountLinkReemit.swift` —apunte y reemisión al subir de versión—,
`YalaTests/CloudSync/AccountLineSyncTests.swift`, `gateway/test/config.test.ts` y la migración `qa/cloud/g4x_01_*`), además
de `capability_manifest.json` (v15: `budgets.limit_rule` text y `budgets.limit_rule_percent` numeric, `group_key: budget`),
`supabase-staging.ddl`, `EntityApplyMap`/`EntityEmissionMap` y sus pruebas. Hasta entonces, con la cuenta en la nube la
regla se queda en el teléfono que la eligió y los demás ven el monto escrito. Molde: el commit del logo del catálogo
(`brand_logo_id`, v14). Orden para Dan: DDL → Worker → app.

## Residual: la marca «≈» del límite por regla en cuatro sitios (decide Jürgen)

Un límite por regla puede salir de una tasa aproximada (un sueldo en otra divisa sin la tasa del día). La fila marca ya
«lo que queda» con lo gastado y el límite dudosos, y el detalle con la misma regla (`rowApproximateMarks`); VoiceOver, el
detalle y el editor marcan el límite. Faltan cuatro, fuera del alcance del lote:

- **El «de S/ Y» de la línea gris** (`BudgetSpentLine`, en `Yala/App/Views/Planning/Components/BudgetRemainingViews.swift`):
  solo sabe marcar lo gastado. Arreglo: un `limitIsEstimate` en esa vista, pasado desde la fila y el Panel.
- **La tarjeta y las filas del Panel** (`BudgetWidgetRow`, `BudgetsWidget`): ya no marcaban «lo que queda» ni con lo
  gastado aproximado (el Panel no lleva `spentApproximateMagnitudes`); añadir solo la parte del límite daría un tercer
  criterio. Arreglo: llevar al Panel las magnitudes de lo gastado y usar `rowApproximateMarks`.

- **Las gráficas del presupuesto** (`Yala/App/Views/Planning/BudgetChartsView.swift`): el límite de la tarjeta, la
  anotación de su línea y su etiqueta de VoiceOver salen sin `isEstimate`. Arreglo: `summary.limitIsApproximate` en las tres.
- **La predicción «cómo cierra el mes»** (lote 1, `PrediccionGastoVistas.swift`): desde el rebase sobre el lote 1 compara
  contra el límite del mes (`BudgetSummary.limit`), el mismo que enseña la fila. Con «según lo que ganas» y una tasa
  aproximada ese límite puede ser dudoso entero, y «te pasarás por X» y «para llegar, X por día» salen como exactos. El
  lote 1 tampoco marca la parte de lo gastado en esas restas, así que añadir solo la del límite daría un tercer criterio.
  Arreglo: llevar a `PrediccionGastoFrase` las magnitudes de lo gastado y del límite y marcar sobre |diferencia|.

Lo encontró el revisor con checklist (ítem `marca-aproximado-sobre-lo-mostrado`, ronda 2; las dos últimas, en la sesión
que destrabó el conflicto del PR con 2.4, el 2026-12-10).
