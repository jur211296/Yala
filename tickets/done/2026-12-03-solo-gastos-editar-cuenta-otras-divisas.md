---
id: 2026-12-03-solo-gastos-editar-cuenta-otras-divisas
status: done
priority: low
area: solo-gastos
created: 2026-12-03
updated: 2026-12-05
card: tablero-solo-gastos-editar-cuenta-mantiene-otras-qpsk
source: hallazgo del lote A de «Solo gastos» (2026-12-03)
---

# «Solo gastos»: Editar cuenta mantiene «Otras divisas»

## Qué pasa

Con el modo activo, Editar cuenta ya no enseña saldos (lote A), pero al final sigue la sección «Otras divisas» con
«Añadir línea en otra divisa» y «Vincular cuenta existente» (medido en el simulador). **Inferido, sin probar**: añadir
una línea pide su saldo inicial, que en el modo es otro saldo.

## Qué decidir

Si la sección se queda en el modo y, si se queda, si la línea nueva nace en 0 sin preguntar.

## Decisión y cierre (2026-12-05, lote nocturno D)

Opción **B** de Jürgen (4-dic): con «Solo gastos», «Otras divisas» se queda en Editar cuenta (ya se quedaba) y
«Añadir línea en otra divisa» ya no pregunta el saldo: la línea nace en 0 (`AccountFormViewModel.asksNewLineBalance`,
`newLineInitialBalance`). También en la hoja que se ofrece tras crear la cuenta. Sin el modo, igual que antes.
Pruebas: `YalaTests/SoloGastosDecididas/` (con y sin el modo, saldo guardado) y `YalaUITests/SoloGastosDecididas/`.
