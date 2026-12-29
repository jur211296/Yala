---
id: 2026-12-29-paridad-interruptores-de-compartido
status: done
priority: high
area: "web, budgets, inbox, panel"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - shared-core/src/logic/balances.ts
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/PresupuestoDetalle.tsx
  - webapp/src/client/app/bandejaMotor.ts
  - webapp/src/worker/data.ts
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/lecturas/bandeja.ts
  - webapp/src/worker/lecturas/comparativa.ts
  - webapp/src/worker/lecturas/cuentas.ts
  - webapp/src/worker/lecturas/estadisticas.ts
  - webapp/src/worker/lecturas/panel.ts
  - webapp/src/worker/lecturas/preferencias.ts
  - webapp/src/worker/lecturas/registros.ts
  - webapp/src/worker/lecturas/tendencias.ts
---
# Paridad app y web: Los interruptores de Compartido cuentan igual

**Qué gana la persona.** Si dejas los grupos fuera de tus totales en el iPhone, la web también.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-interruptores-de-compartido`: ahí está cada diferencia con su captura.

## Arreglos

### La web ignora si quieres contar los grupos en tus totales (PANEL-06, alta)

- **En el iPhone:** En Ajustes de grupos eliges si los grupos suman en el total del Panel y en Estadísticas.
- **En la web:** Siempre los suma, y no hay dónde elegirlo.
- **Ejemplo, y prueba de cierre:** Cuentas por 1,000 y Grupos en −200, con «Incluir grupos en el total» apagado: el iPhone dice 1,000; la web, 800.
- **Arreglo:** Web: leer los tres interruptores de Grupos y aplicarlos a saldo, gastos e ingresos y Registros; después, poder cambiarlos en Ajustes.
- **Nota:** En la web no aparece ningún includeGroups* (grep en webapp/src y shared-core/src). Afecta también a la nota de salud y a Estadísticas.
- **Código iPhone:** `Yala/App/Views/Groups/GroupsGlobalSettingsView.swift:73`, `Yala/App/ViewModels/PanelViewModel.swift:1541`, `Yala/App/Views/Groups/GroupsGlobalSettingsView.swift:82`, `Yala/App/Views/Groups/GroupsGlobalSettingsView.swift:91`, `Yala/App/Logic/PanelTotalAccountsLogic.swift`, `Yala/App/ViewModels/RecordsViewModel.swift:494`, `Yala/App/ViewModels/RecordsViewModel.swift:508`, `Yala/App/Views/Groups/GroupsGlobalSettingsView.swift:83`, `Yala/App/Logic/BridgedTransactionFilter.swift:32`, `Yala/App/Views/Statistics/TrendsTabView.swift:1611`, `Yala/App/Views/Statistics/CategoriesTabView.swift:1655`, `Yala/App/Views/Groups/GroupsGlobalSettingsView.swift:50`, `Yala/App/Views/Groups/GroupSettingsView.swift:598`, `Yala/Services/CloudSync/PreferenceMergeLogic.swift:167`
- **Código Web:** `shared-core/src/logic/balances.ts:44`, `webapp/src/worker/lecturas/preferencias.ts:24`, `webapp/src/worker/lecturas/preferencias.ts:17`, `webapp/src/worker/lecturas/preferencias.ts:230`, `webapp/src/worker/lecturas/panel.ts:172`, `webapp/src/worker/lecturas/registros.ts:364`, `webapp/src/worker/lecturas/registros.ts:176`, `webapp/src/worker/lecturas/estadisticas.ts:313`, `webapp/src/worker/lecturas/tendencias.ts:446`, `webapp/src/worker/lecturas/comparativa.ts:448`, `webapp/src/worker/lecturas/panel.ts:159`, `grep includeGroupTransactionsInStats en webapp/src y shared-core/src: sin resultados`, `shared-core/src/logic/balances.ts:45`

### No se puede elegir si un presupuesto cuenta tu parte de los gastos de grupo (PRE-14, media)

- **En el iPhone:** El editor tiene «Contar mi parte de los gastos de grupo».
- **En la web:** El detalle dice si los cuenta, pero no se puede cambiar; los nuevos siempre los cuentan.
- **Ejemplo, y prueba de cierre:** Presupuesto sin gastos de grupo: solo se puede crear en la app.
- **Arreglo:** Web: añadir el interruptor al formulario y al guardado.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetEditorView.swift:679`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:619`, `webapp/src/worker/escrituraPlanificacion.ts:276`

### No hay «Quitar de aquí» ni aviso de gastos de grupo repetidos en la web (BAN-23, baja)

- **En el iPhone:** Un pendiente de grupo se puede quitar solo de esta Bandeja, y avisa cuando hay gastos de grupo repetidos.
- **En la web:** Ninguna de las dos.
- **Arreglo:** En la web: hacerlo junto con completar pendientes de grupo.
- **Nota:** Va con BAN-03.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:1248`, `Yala/App/Views/Inbox/InboxView.swift:898`
- **Código Web:** `(sin equivalente) webapp/src/client/app/Bandeja.tsx:313`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-29 (YAL-832). Pruebas en `webapp/test/paridad-compartido/`.

- **PANEL-06** La web lee los tres interruptores de Grupos: con «Incluir grupos en saldo total» apagado, el saldo es S/ 1,000, no S/ 800. También valen en Estadísticas, Reportes, la nota de salud y Registros, y se cambian en Ajustes › Grupos.
- **PRE-14** Crear o editar un presupuesto ofrece «Contar mi parte de los gastos de grupo».
- **BAN-23** Un gasto de un grupo que no llegó a la web se puede «Quitar de aquí», solo en ese navegador. La Bandeja avisa de los gastos de grupo repetidos; se quitan desde el iPhone (completarlos en la web es BAN-03).

Para cambiar los interruptores y para «Quitar de aquí» hace falta aplicar `webapp/supabase/web9_06_paridad_compartido.sql` antes de publicar la web.
