---
id: future-dated-loan-or-payment-is-not-projected-in-its-own-month
status: backlog
priority: low
area: cash-flow
created: 2026-12-21
updated: 2026-12-21
source: "Revisor con checklist de YAL-126 (21-dic-2026), hallazgo B"
---

# Un préstamo o un abono con fecha futura no mueve el saldo del mes en que cae

«Le presté» y «Registrar abono» dejan elegir una fecha por delante. Sus registros no se proyectan: no son gasto ni ingreso,
y `ProjectedFlowBuilder.futureDatedFlows` y `FlujoMotorMesEntrada.movimientos` saltan lo suprimido. Desde YAL-126, el flujo
trata ese préstamo o abono como que aún no pasó, así que nada se cuenta doble. Falta esto, con los grupos fuera del saldo:

- Préstamo con fecha 28 de diciembre y regreso en enero: diciembre no baja por lo que saldrá.
- Abono con fecha 28 de diciembre de un préstamo que vence en enero: diciembre no sube y enero lo espera entero.

Con «Incluir grupos en saldo total» encendido (lo de fábrica) no se nota: el dinero solo cambia de sitio.

Arreglo propuesto: proyectar solo en el saldo los registros suprimidos de préstamos con fecha por delante, con la misma pieza
en los dos motores.
