Yala
# La web, tu IA y el conector cuentan igual que el iPhone los gastos que salen de una meta y los préstamos con personas
---
toca: shared-core/src/data.ts, shared-core/src/logic/types.ts, shared-core/src/logic/budgets.ts, shared-core/src/logic/stats.ts, shared-core/src/logic/summary.ts, shared-core/src/logic/groups.ts, mcp/test/golden.test.ts, mcp/test/golden/app-parity.json, mcp/test/golden/shared-core-parity.json, tickets/done/2026-12-18-gastos-desde-metas-web-ia-conector.md
cierre: cierra-sola
esfuerzo: high
card: YAL-527
escrito: 2026-12-18
pruebas-ui: no
---

Fecha: 2026-12-18

Escrito: 2026-12-18 08:50 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Autorizado por Jürgen el 18-dic en el chat de Frank (decisión t2469u, recibo `01MA4NSR3YXKJAH76WPP83WEPR`): encolar los pendientes listos y los hallazgos nuevos.

Card en Linear (Alta, v2.4): **YAL-527** — La web, tu IA y el conector cuentan mal los gastos que salen de una meta y los préstamos con personas. https://linear.app/yala-pe/issue/YAL-527

## Contexto
Encontrado en la auditoría de Yala web del 16-dic (YAL-526) y reproducido en la web el 17-dic con datos inventados (YAL-555): un gasto de S/ 250 pagado con «Usar» de una meta pone el presupuesto «Salidas» en S/ 373.96 de 250 y dice «Te pasaste». Por la regla de la app serían S/ 123.96.

- La app 2.4 deja fuera del presupuesto un gasto hecho con «Usar» de una meta (`BudgetsViewModel.swift:787`, marca `meta_ref` = «uso:<id>») y no trata un préstamo con una persona como gasto ni ingreso (`GroupBridgeStatsAdjustment` + `Yala/App/Logic/Prestamos/PrestamosEnEstadisticas.swift`).
- El núcleo compartido (`shared-core/`), que usan la web (`webapp/`), Yala IA y el conector (`mcp/`), no lee `meta_ref` ni `is_loan`: `COLUMNS.tx` en `shared-core/src/data.ts` no los pide.

Conviene antes de publicar la web en producción.

## Qué se pide
1. En `shared-core`, leer `meta_ref` (y `is_loan` donde haga falta para reconocer la pata de préstamo con una persona) sin romper si la columna no existe en la nube (mismo cuidado que ya tiene `webapp/src/worker/lecturas/metas.ts`).
2. Que el gasto de presupuestos (`shared-core/src/logic/budgets.ts`) deje fuera el gasto pagado con «Usar» de una meta, igual que `BudgetsViewModel` de la app.
3. Que los gastos e ingresos del mes y las estadísticas (`stats.ts`, `summary.ts`, y `groups.ts` si ahí se decide qué cuenta) no traten un préstamo con una persona como gasto ni ingreso, igual que la app.
4. Sumar los casos al golden de `mcp/test/golden` y comprobar que la web, Yala IA y el conector dan la misma cifra que el iPhone.
5. Si la web lee sus movimientos con su propia lista de columnas en vez de `COLUMNS.tx`, ajustar solo ese mínimo en `webapp/` y anotarlo.

## Qué NO hay que tocar
- La app iOS (ahí la regla ya está bien).
- `webapp/` salvo lo mínimo para usar el núcleo.
- El esquema de la base de datos y las migraciones.
- Metas, ahorro hacia metas y necesidad manual (van en otras sesiones).

## Cómo se sabe que está bien
- Con una meta usada y un préstamo con una persona, presupuesto y gastos del mes son iguales en la app, la web y el conector, con un caso nuevo en el golden: S/ 250 con «Usar» de una meta deja «Salidas» en S/ 123.96.
- Pruebas de `shared-core`/`mcp` y de `webapp` en verde, y `tsc` sin errores.

## Pruebas y dispositivos
- Es núcleo compartido, web y conector: no compiles la app ni enciendas simuladores salvo que haga falta comparar con la app. Si hiciera falta, permiso para un segundo simulador (tope: 2 en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP (si está ocupado, `python3 ~/.claude/hooks/candado_dispositivo.py estado`, sigue con simulador). Reglas del iPhone 14: solo `Debug-Dev` y `test@yala-app.pe`; nada de datos reales; todo registro de prueba `PRUEBA-…` borrado antes de cerrar; nada en Compartido ni grupos; no cerrar sesión ni tocar TestFlight; nunca el iPhone 18 Pro Max personal.

## Reglas de la sesión
- Rama base: `2.4`. Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- PR contra `2.4` en auto-merge apenas quede abierto; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Closes YAL-527`.
- Commits y PR sin firma de IA.
- No despliegues nada a Cloudflare/Supabase ni ejecutes envíos reales o SQL en vivo. Si hace falta desplegar la web o el conector, déjalo como nota para Dan.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero no se corre.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- Al cerrar, crea `tickets/done/2026-12-18-gastos-desde-metas-web-ia-conector.md` con qué se hizo y «Decidido sin consultar».
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.
- Termina con `/cerrar-total`.

## Paso 0 (decidido por la sesión, 18-dic)

Medido antes de decidir:
- La app deja fuera del presupuesto el gasto «Usar» de una meta (`MetaRef.esUso`: `meta_ref` empieza por `uso:`), y solo ahí: Estadísticas y el resumen del mes sí lo cuentan como gasto.
- La regla de préstamos de la app (`PrestamosEnEstadisticas.filas`) tiene dos fuentes: (a) los pagos marcados `isLoan` de un grupo-persona y sus devoluciones enteras; (b) los cobros de una venta en cuotas en modo «Me están devolviendo» (`sale_counts_as = "repayment"`).
- (a) NO viaja a la nube: `GroupExpenseService.createLoan` dice que la marca es «solo de este dispositivo», `is_loan` no está en `group_capability_manifest.json` ni en los emisores de la app. Además el conector y Yala IA no leen tablas de Grupos (los importes están cifrados y solo el gateway los descifra).
- (b) sí viaja: `sale_total` y `sale_counts_as` en `scheduled_payments` (manifest v18), y `scheduled_payment_ref` en cada cobro.

Decisiones:
1. `meta_ref` entra en `COLUMNS.tx`; si la nube no tiene la columna (42703), `YalaReader` la quita y relee, y se acuerda para las siguientes lecturas. Así no se tocan las ~20 lecturas una a una.
2. Presupuestos: fuera el gasto con `meta_ref` «uso:…», en `budgetStatuses` (el detalle web de presupuesto ya decide con esa función).
3. Préstamos: se porta el gancho `personLoanLegIDs` del `build` de la app en `buildGroupAdjustment` (cero y fuera de ingresos/gastos) y se alimenta con la fuente (b). La fuente (a) queda fuera: sin la marca en la nube no hay con qué; card aparte para que la app la emita.
4. `toolCore.ts` (fuera del `toca:`, una función) lee las ventas en modo devolución para pasarlas al ajuste; sin la columna, ninguna.
5. Golden: escenario nuevo en `app-parity.json` con sus EXPECTED escritos por la app (`MCPAppParityGoldenTests` con `TEST_RUNNER_YALA_WRITE_MCP_GOLDENS=1`), un único test filtrado en el simulador.
