---
id: 2026-12-27-ciclo-dia-de-pago-presupuestos-avisos-informes
status: done
priority: medium
area: "budgets, statistics, reports, periods"
created: 2026-12-27
updated: 2026-12-28
card: YAL-27
source: "YAL-27, propuesta A; segunda pieza de «Mi mes»"
---

# «Mi mes» en Presupuestos, avisos de Estadísticas e Informes

Con cobro el 25, los tres van del 25 al 24. Sin elegirlo, todo sigue por mes de calendario.

## Qué cambia

- **Presupuestos:** «Mi mes» está en su menú, bajo «Mensual», con el mismo nombre y las mismas fechas que en el Panel.
  Enseña los presupuestos mensuales con lo gastado en el ciclo. La cabecera dice las fechas en una línea, también con letra
  grande. Las flechas, la rueda, el detalle y las gráficas van de ciclo en ciclo. El teléfono recuerda la elección.
- **Avisos de Estadísticas:** con «Mi mes» puesto, «el período cierra el…» dice el último día del ciclo. Tocar el aviso abre
  Presupuestos en ese mismo mes, sin cambiar lo elegido allí. El ritmo de gastos hormiga cierra con los días del ciclo.
- **Informes:** su menú ofrece «Mi mes» y «Mi mes pasado», con las fechas bajo la píldora.

## Qué sigue por mes de calendario

- Las alertas de presupuesto, la tarjeta de presupuestos del Panel, la nota de salud, Yala IA y los widgets. Al entrar
  desde una de ellas, Presupuestos se abre en «Mensual», para que las cifras cuadren, y al salir vuelve a lo elegido.
- El límite por regla («según lo que ganas») usa el mes en que empieza el ciclo, que es el mes en que te pagan.
- «Cierras en ~S/…» sigue la curva del mes de calendario: con «Mi mes» no sale.

## Dónde está

`BudgetPeriodInterval.monthly` da el período mensual, por calendario o por ciclo. `BudgetsViewModel.applyPayCycleChoice`
decide cuál enseña Presupuestos. Pruebas: `YalaTests/CicloDeCobroResto/` y `YalaUITests/CicloDeCobro/CicloDeCobroRestoUITests`.
