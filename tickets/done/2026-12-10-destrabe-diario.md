---
id: 2026-12-10-destrabe-diario
status: done
priority: medium
area: ci
created: 2026-12-10
updated: 2026-12-10
source: encargo destrabe-diario-2026-12-10 (rutina del destrabe diario de noche)
card: tablero-destrabe-nocturno-10-dic-pr-de-presupues-piiy
---

# Destrabe diario del 10-dic: PR de Presupuestos y avisos con IA 2.4, lote 3

## Qué cambia para quien usa la app

Nada. El lote 3 ya estaba en 2.4: entró dentro del lote 4. Esto solo deja que su PR, que había quedado en rojo, se cierre limpio.

## Por PR

| PR | Rojo | Qué se hizo |
|---|---|---|
| Presupuestos y avisos con IA 2.4, lote 3 (1424) | Falso: las tandas 2 y 3 de pruebas unitarias esperaron runner 15 min sin ejecutar un paso y se cancelaron | Merge de `origin/2.4` (16 commits detrás, sin conflictos) y empujado con auto-merge activo. El resultado es idéntico a `2.4`: su contenido ya había entrado rebasado en el lote 4 (1429) |

El PR de Live Activities (1409) queda fuera: lo tiene su propia sesión de arreglo de conflicto.

## Decisiones

Con su porqué, en el Paso 0 del encargo (`encargos/lanzados/2026-12-10-destrabe-diario-2026-12-10.md`). La que más
pesa: merge y no rebase, porque el rebase habría vaciado la rama y GitHub habría dado el PR por mergeado, que es
cerrarlo, y cerrar PR es de Jürgen.
