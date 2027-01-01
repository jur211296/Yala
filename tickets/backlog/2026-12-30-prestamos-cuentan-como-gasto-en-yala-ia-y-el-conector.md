---
id: 2026-12-30-prestamos-cuentan-como-gasto-en-yala-ia-y-el-conector
status: backlog
area: statistics
priority: medium
created: 2026-12-30
updated: 2026-12-30
source: YAL-857 (préstamos con personas en la web)
---

# Un préstamo a una persona cuenta como gasto para Yala IA del iPhone y para el conector

## Qué pasa

Si prestas S/ 500 a Ana, el iPhone y la web ya no lo cuentan como gasto. Yala IA del iPhone (la que responde desde el gateway) y el
conector de Claude sí, si leen tus registros de la nube (inferido del código, sin medir en un aparato).

## Causa

Los tres usan `loadGroupAdjustment` (`shared-core/src/toolCore.ts`). Aparta los préstamos solo si el contexto trae `personLoans`, y hoy
solo lo pone la web (`readCtx`, `webapp/src/worker/app.ts`): los importes de Grupos van cifrados y hay que pedirlos al gateway.

## Decisión pendiente

Dar al gateway y al conector los ids de los pagos que son préstamo (no sus importes), o dejarlo como está. El conector hoy no ve ningún
grupo, a propósito (`web3_01`).

## Cómo se comprueba

Con un préstamo de S/ 500 este mes, «¿cuánto gasté este mes?» da lo mismo en Yala IA, en el conector y en Estadísticas.
