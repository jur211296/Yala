---
id: 2026-12-06-flujo-mes-que-no-cuadra
status: done
priority: high
area: "cash-flow-plan"
created: 2026-12-06
updated: 2026-12-06
card: tablero-flujo-de-caja-el-mes-que-no-cuadra-ajust-0cpj
source: "encargo 2026-12-06-flujo-mes-que-no-cuadra"
---

# Flujo de caja: el mes que no cuadra (ajustes de saldo, línea libre y fijo apagado)

Cuatro hallazgos sobre el flujo de caja:

1. Con la semilla realista, el mes en curso enseñaba «Ajustes de saldo» de S/ -649.83 sin explicar.
2. Con ajustes de saldo o transferencias, «Empezaste con + Entró − Salió» no daba «Terminas con».
3. Una línea libre de gastos (sin categoría) se comía lo que los gastos fijos de los meses que vienen sumaban.
4. Un fijo apagado en «Considerar a futuro» volvía si su detección saltaba entre el grupo y el comercio de su nota.

## Hecho cuando

Cada hallazgo tiene una prueba que lo reproduce y está arreglado en la lógica, sin cambiar textos ni pantallas.

## Resolución (2026-12-06)

**1 y 2 · el mes cuadra siempre.** Cada mes del flujo de caja lleva ahora una partida con nombre
(`CashFlowMonth.balanceAdjustment`, `FlujoPartidaDeSaldo`) y se cumple «Empezaste con + Entró − Salió ± partida =
Terminas con» en todos los meses, también los que vienen (partida 0). La partida se reparte por motivo: ajustes de saldo
y saldos iniciales, transferencias con una cuenta que no suma, la parte de grupos que no es tuya, y el tipo de cambio,
que es el resto. Es la misma cifra que «Ajustes de saldo» del detalle del mes (prueba de paridad).

Medido con la semilla realista el 6-dic: la partida del mes en curso es S/ -592.03 y **toda es tipo de cambio** (la
revaluación de las cuentas en dólares entre el 1 y hoy). No hay movimientos sin cuenta, grupos ni nada que el motor
pierda: con solo las cuentas en soles el resto da 0 en todos los meses, y con solo las cuentas en dólares (plan en
dólares), también. Los meses cerrados: sep -789.05, oct -1,418.51, nov +83.70, casi todo tipo de cambio y ±2 soles de
transferencias entre soles y dólares. La cifra del encargo (-649.83) era la de otro día del mismo cálculo.

Cómo enseñar la partida en pantalla queda a elegir por Jürgen (propuesta antes/después en el artifact del cierre).

**3 · línea libre.** En gastos, una línea libre ya no absorbe ningún gasto fijo; en ingresos sigue absorbiendo (regla
del lado seguro: no inventar un ingreso, no esconder un gasto). `FlujoMotorMes.lado`.

**4 · fijo apagado.** Un fijo apagado sigue apagado aunque su detección salte entre el grupo y el comercio:
`FlujoFijosAFuturo.estaApagado` mira su clave y la de su grupo del mismo lado; encenderlo retira las dos. El formato de la
preferencia sincronizada no cambia.

Pruebas: `YalaTests/FlujoMesQueNoCuadra/` (11 casos + 3 con la semilla realista); tres mutantes (línea libre, fijo
apagado, motivo de la transferencia) caen en rojo. Regla al día en `.claude/rules/ingreso-gasto.md`.
