---
id: 2026-12-03-solo-gastos-editar-cuenta-otras-divisas
status: backlog
priority: low
area: solo-gastos
created: 2026-12-03
updated: 2026-12-03
source: hallazgo del lote A de «Solo gastos» (2026-12-03)
---

# «Solo gastos»: Editar cuenta mantiene «Otras divisas»

## Qué pasa

Con el modo activo, Editar cuenta ya no enseña saldos (lote A), pero al final sigue la sección «Otras divisas» con
«Añadir línea en otra divisa» y «Vincular cuenta existente» (medido en el simulador). **Inferido, sin probar**: añadir
una línea pide su saldo inicial, que en el modo es otro saldo.

## Qué decidir

Si la sección se queda en el modo y, si se queda, si la línea nueva nace en 0 sin preguntar.
