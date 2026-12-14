---
id: 2026-12-13-destrabe-diario
status: done
priority: medium
area: ci
created: 2026-12-13
updated: 2026-12-13
source: encargo destrabe-diario-2026-12-13 (rutina del destrabe diario de noche)
card: YAL-429
---

# Destrabe diario del 13-dic: PR de redes de la semana 9

## Qué cambia para quien usa la app

Nada. El PR solo cambia la plantilla del calendario de redes de marketing. Esto deja que su CI vuelva a correr con la prueba de Apple Pay del gateway ya arreglada.

## Por PR

| PR | Rojo | Qué se hizo |
|---|---|---|
| Marketing: piezas de redes de la semana 9 (1469) | Falso: `gateway` falló en `test/applepay-pendiente.test.ts:383`, una prueba que dependía del día del reloj. La arregló el PR 1470, que entró en `2.4` ocho minutos después de esa corrida | `gh pr update-branch 1469` (merge de `origin/2.4`, sin tocar `marketing/`). CI relanzado (corrida 49197518936), auto-merge activo |

Los PR 1465, 1466 y 1467 tenían el mismo rojo de `gateway`, pero los lleva la sesión viva de la subida de 2.4 build 2 y quedan fuera a propósito.

## Decisiones

Con su porqué, en el Paso 0 del encargo (`encargos/lanzados/2026-12-13-destrabe-diario-2026-12-13.md`). La que más pesa: merge de la base y no rebase, porque la rama es de otra sesión y no hacía falta reescribirla.
