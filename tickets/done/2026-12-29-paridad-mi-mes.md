---
id: 2026-12-29-paridad-mi-mes
status: done
priority: high
area: "web, app, statistics"
created: 2026-12-29
updated: 2026-12-30
card: YAL-858
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/CicloDeCobro/CicloDeCobroStore.swift
  - Yala/Services/CloudSync/PreferenceMergeLogic.swift
  - shared-core/src/logic/budgets.ts
  - webapp/src/client/app/Presupuestos.tsx
  - webapp/src/client/app/RegistrosFiltros.tsx
  - webapp/src/client/app/preferencias.ts
  - webapp/src/worker/lecturas/periodos.ts
  - webapp/src/worker/lecturas/preferencias.ts
  - webapp/src/worker/lecturas/presupuestos.ts
---
# Paridad app y web: «Mi mes»: del día que te pagan al siguiente

**Qué gana la persona.** El período de cobro existe en la web, y el día se guarda en tu cuenta para los dos lados.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-mi-mes`: ahí está cada diferencia con su captura.

## Arreglos

### No existe «Mi mes» ni «Mi mes pasado» (EST-05, alta)

- **En el iPhone:** Con el día en que te pagan elegido, el selector de período ofrece «Mi mes» y «Mi mes pasado», con sus flechas y su comparación.
- **En la web:** El selector tiene nueve períodos y ninguno sigue el día de cobro. Si «Mi mes» es tu período predeterminado, la web abre en «Este mes».
- **Ejemplo, y prueba de cierre:** Te pagan el 25. Hoy, 29 de diciembre, «Mi mes» va del 25 de diciembre al 24 de enero; en la web, «Este mes» va del 1 al 29 de diciembre. Un alquiler de S/ 1,500 del 5 de diciembre está en uno y no en el otro.
- **Arreglo:** Guardar el día de cobro en las preferencias sincronizadas (hoy no viaja) y añadir los dos períodos a periodos.ts, su selector y su comparación.
- **Nota:** Mientras tanto se puede escribir el tramo a mano con «Personalizado».
- **Código iPhone:** `Yala/App/Models/SharedModels.swift:163`, `Yala/App/Views/Filters/PeriodSelectorComponents.swift:22`, `Yala/App/Logic/CicloDeCobro/CicloDeCobroStore.swift:13`, `Yala/Resources/es.lproj/CicloDeCobro.strings`, `Yala/App/Logic/CicloDeCobro/CicloDeCobroText.swift`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:221`, `Yala/App/Views/Planning/BudgetsListView.swift:206`, `Yala/App/Views/Planning/BudgetsListView.swift:263`, `Yala/App/Logic/Helpers/BudgetPeriodInterval.swift:53`, `Yala/App/ViewModels/BudgetsViewModel.swift:185`, `Yala/App/Views/Statistics/Components/StatisticsPeriodControl.swift:81`, `Yala/App/Views/Filters/PeriodSelectorComponents.swift:214`, `Yala/App/Logic/CicloDeCobro/CicloDeCobroLogic.swift:36`
- **Código Web:** `webapp/src/worker/lecturas/periodos.ts:16`, `webapp/src/client/app/RegistrosFiltros.tsx:67`, `webapp/src/client/app/preferencias.ts:299`, `webapp/src/client/app/Configurar.tsx:387`, `shared-core/src/logic/budgets.ts:92`, `shared-core/src/logic/budgets.ts:94`, `webapp/src/worker/lecturas/periodos.ts:64`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-858)

- **La web tiene «Mi mes» y «Mi mes pasado»** en Panel, Registros, Estadísticas, Reportes y el detalle de una cuenta, con sus flechas
  y su comparación. La primera vez pregunta «¿Qué día te pagan?»; después el día se cambia en el mismo menú.
- **El ejemplo da lo mismo en los dos lados:** con cobro el 25, el 29 de diciembre «Mi mes» va del 25 dic al 24 ene y el alquiler del 5
  no entra. Lo fijan `webapp/test/paridad2-mi-mes/` y `YalaTests/Paridad2MiMes/`.
- **Presupuestos** tiene «Mensual | Mi mes» en la web, con las mismas cifras que el iPhone. La tarjeta del Panel, la nota de salud y Yala
  IA siguen por mes de calendario en los dos lados.
- **Viajan con la cuenta** el día, «Mi mes» como período predeterminado y la elección de Presupuestos. Lo que ya estaba elegido en un
  iPhone se sube una vez.
- **Falta desplegar:** `webapp/supabase/web9_15_mi_mes.sql` antes que la web. Sin él, la web usa el día del iPhone y no deja cambiarlo.
