---
id: 2026-12-03-solo-gastos-aviso-cambio-de-divisa-nombra-el-saldo
status: done
priority: low
area: solo-gastos
created: 2026-12-03
updated: 2026-12-05
card: tablero-solo-gastos-el-aviso-de-cambio-de-divisa-fvf5
source: hallazgo del lote A de «Solo gastos» (2026-12-03)
---

# «Solo gastos»: el aviso de cambio de divisa de una cuenta nombra el saldo

## Qué pasa

Al cambiar la moneda de una cuenta en Editar cuenta, el aviso que confirma el cambio habla del saldo. Con el modo
activo la cuenta ya no enseña saldo en ninguna otra parte del formulario (lote A). El encargo del lote lo dejó fuera
a propósito (Paso 0, «Fuera»).

## Qué decidir

Un texto para el modo que hable de los gastos («Sus gastos se verán en …»), o dejarlo.

## Decisión y cierre (2026-12-05, lote nocturno D)

Opción **A** de Jürgen (4-dic): con el modo, el aviso abre con «Los gastos de esta cuenta se verán en USD.» en lugar de
la línea del saldo, y no nombra el saldo inicial. Medido en el código antes de escribirlo: el aviso solo sale si el
cambio no está bloqueado (transferencias, gastos o pagos de grupo lo bloquean entero, `AccountCurrencyChangeLogic`) y
con las tasas disponibles; entonces todos los registros de la cuenta pasan a la moneda nueva con la tasa de su fecha, y
eso lo sigue diciendo el párrafo de siempre, con «no se puede deshacer», los borradores y los planes. Sin registros, la
línea nueva no sale. Textos en 16 idiomas (`SoloGastosDivisa.strings`). Pruebas: `YalaTests/SoloGastosDecididas/`.
Sin captura en el simulador del aviso con el modo (ver el informe de cierre).
