---
id: 2026-12-18-gastos-desde-metas-web-ia-conector
status: done
priority: high
area: web
created: 2026-12-18
updated: 2026-12-18
card: YAL-527
source: encargo 2026-12-18-gastos-desde-metas-web-ia-conector (auditoría de Yala web del 16-dic, reproducido el 17-dic)
---

# La web, Yala IA y el conector cuentan igual que el iPhone el gasto pagado con «Usar» de una meta y la venta que «me están devolviendo»

## Qué cambia para quien usa Yala

- **Presupuestos en la web, en Yala IA y en el conector:** un gasto pagado con «Usar» de una meta ya no suma al presupuesto, igual que en el iPhone. El caso de la auditoría: S/ 123.96 de gasto normal más S/ 250 con «Usar» dejan «Salidas» en S/ 123.96 de 250, no en S/ 373.96 con «Te pasaste». Estadísticas y el resumen del mes siguen contándolo como gasto, también igual que la app.
- **Ventas en cuotas en modo «Me están devolviendo»:** el cobro sube la cuenta pero ya no aparece como ingreso en la web, Yala IA ni el conector (Estadísticas, resumen del mes, tendencias, Salud financiera).
- **Préstamos marcados en un grupo con una persona («Le presté / Me prestó»):** siguen contando como un pago normal fuera del iPhone. No se puede corregir aquí: la app guarda esa marca solo en el teléfono y no la sube a la nube. Queda en la card del préstamo que viaja (YAL-60), con la pieza que faltará en la web y el conector.

## Qué se tocó

- `shared-core/src/data.ts`: `meta_ref` en `COLUMNS.tx`; el lector relee sin una columna opcional si la nube no la tiene (42703) o no deja leerla (42501), y lo recuerda.
- `shared-core/src/logic/types.ts`: `TxRow.meta_ref`.
- `shared-core/src/logic/budgets.ts`: `isGoalUse` (port de `MetaRef.esUso`) y el filtro en `budgetStatuses`.
- `shared-core/src/logic/groups.ts`: el gancho `personLoanLegIds` del `build` de la app y `saleRepaymentLegIds` (port de `filasDeVentasQueDevuelven`).
- `shared-core/src/toolCore.ts` (fuera del `toca:`): `loadGroupAdjustment` lee las ventas en modo devolución.
- `webapp/src/worker/lecturas/registros.ts` (mínimo): quita `meta_ref` de su lista extra, que ya viene en `COLUMNS.tx`.
- Golden: escenario `meta-usada-y-venta-que-devuelve` en `mcp/test/golden/app-parity.json`, con las cifras escritas por la app; `golden.test.ts` pasa las ventas al ajuste; foto de consultas `shared-core-parity.json` regenerada (solo cambian las consultas, ningún resultado). Prueba nueva `mcp/test/columnasOpcionales.test.ts`.

## Decidido sin consultar

- Se incluye la venta en cuotas «Me están devolviendo»: es la otra mitad de la misma regla de la app (`PrestamosEnEstadisticas.filas`) y sí viaja a la nube.
- La relectura sin columna vive en el lector y no en cada lectura (hay ~20).
- Un 42501 también dispara la relectura sin `meta_ref`, pero solo se recuerda si la relectura funciona.
- En vez de card nueva, comentario en YAL-60 (ya existía, bloqueada).

## Cómo se probó

- Golden de paridad: la app escribió las cifras del escenario nuevo (`MCPAppParityGoldenTests` en modo escritura, 1 caso en verde) y las volvió a comprobar sin escribir. El conector, Yala IA y la web dan lo mismo: «Salidas» S/ 123.96 de 250 «en camino», gastos del mes 373.96, ingresos 1150 (con el error serían 1350).
- Mutantes: quitar el filtro del «Usar» o el gancho de las ventas pone rojo el golden TS.
- `mcp` 379/379, `webapp` 1856/1856, `gateway` 1345/1345 (94 saltadas de siempre), `tsc` limpio en los tres.
- Foto de consultas del conector regenerada: ningún resultado de los tres escenarios viejos cambia; solo las consultas (piden `meta_ref` y leen las ventas en modo devolución).

## Saltado o asumido sin preguntar

- Simulador: un solo test de la app (el golden), para que la app escribiera sus cifras. No se tocó `Yala/` ni `YalaTests/`.
- Nada desplegado: la web y el conector toman el cambio en su próximo despliegue (Dan).

## Lección

- Antes de portar una regla de la app a la web, mira si el dato que la decide viaja a la nube: la mitad de «préstamos con personas» depende de una marca que solo vive en el teléfono.
