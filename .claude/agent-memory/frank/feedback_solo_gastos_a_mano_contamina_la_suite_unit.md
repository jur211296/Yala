---
name: solo-gastos-a-mano-contamina-la-suite-unit
description: Conducir el simulador a mano con -uitest-expenses-only deja «Solo gastos» guardado y la suite YalaTests entera da 18 rojos de ingresos; un arranque -uitest-reset antes de los unit lo cura.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "«Solo gastos» a mano contamina la suite unit"
---

**Si conduje Yala Dev a mano con `-uitest-expenses-only` (capturas, QA), antes de la suite unit lanzo una vez
`simctl launch … -uitest -uitest-reset -uitest-skip-onboarding` sin el flag.** Si no, `YalaTests` entero sale con ~18
rojos de ingresos (`StatisticsRecalculationTests`, `RecordsSummaryCurrencyParityTests`,
`IncomeExpenseScreenParityTests`) que parecen regresión de dinero y no lo son.

**Why:** 2026-12-03, lote A de «Solo gastos»: las capturas a mano dejaron `expensesOnlyMode = true` en el plist del
simulador y el gate dio 18 rojos en 17.412 tests. Tras el arranque con reset, las mismas suites, 43/43 verdes. Es el
ticket abierto `2026-11-25-paridad-de-ingresos-depende-de-solo-gastos-del-simulador`; mientras siga abierto, muerde.
Ojo: el fichero del plist puede seguir diciendo `true` tras el reset (retraso de cfprefsd): la prueba es la corrida.

**How to apply:** rojos de ingresos «a 0» en la suite unit tras una sesión de capturas ⇒ mira `expensesOnlyMode` en el
plist del contenedor antes de abrir el código. Los XCUITest ya se limpian solos (tearDown con relanzamiento).
Relacionado: [[el-tap-de-xcodebuildmcp-se-pierde-en-pantallas-vivas]].
