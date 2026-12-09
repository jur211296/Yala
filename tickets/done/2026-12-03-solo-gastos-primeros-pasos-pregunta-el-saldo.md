---
id: 2026-12-03-solo-gastos-primeros-pasos-pregunta-el-saldo
status: done
priority: medium
area: solo-gastos
created: 2026-12-03
updated: 2026-12-05
card: tablero-solo-gastos-primeros-pasos-sigue-pregunt-lljt
source: hallazgo del lote A de «Solo gastos» (2026-12-03)
---

# «Solo gastos»: el paso 1 de Primeros pasos sigue preguntando el saldo

## Qué pasa

Con el modo activo, el paso de la cuenta de Primeros pasos (`FirstAccountFlowView`) sigue con la pregunta del saldo.
El lote A quitó el saldo del asistente de «Nueva cuenta» y de la tarjeta de vista previa (`FirstAccountCardPreview`,
`showsBalance`), pero no tocó el flujo de Primeros pasos: el encargo no lo pedía y la auditoría 2.4 lo dejó fuera
porque ya se había auditado en 2.3.

## Qué decidir

Si el paso 1 del modo se salta la pregunta del saldo, como el asistente.

## Decisión y cierre (2026-12-05, lote nocturno D)

Opción **A** de Jürgen (4-dic): con el modo, el paso 1 de Primeros pasos no tiene la pregunta del saldo; la cuenta nace
en 0 en cada moneda (`FirstAccountFlowLogic.steps(…asksBalance:)`, `balancesWithoutAsking`). La tarjeta de vista previa
va sin «Saldo»; la tarjeta de crédito sigue con cierre, pago y recordatorio, y del nombre se llega a «¡Lista!». Las
firmas viejas siguen (las usa Yala IA). Pruebas: `YalaTests/SoloGastosDecididas/` y `YalaUITests/SoloGastosDecididas/`.
