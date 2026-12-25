---
id: nocturna-interfaz-no-cabe-en-14-tandas
status: done
priority: medium
area: "ci, qa, pruebas de interfaz"
created: 2026-12-23
updated: 2026-12-24
card: YAL-744
source: YAL-713
---

# La nocturna de interfaz ya no cabe en 14 tandas

## Qué pasa

Con máquinas sanas, cada noche se cortan tandas a los 110 min, y las suites que les quedaban no corren:

| Nocturna (UTC) | Tandas cortadas | Casos distintos corridos |
|---|---|---|
| 11-dic | 3 de 14 | 1.352 |
| 12-dic | 2 de 14 | 1.361 |
| 13-dic | 4 de 14 | 1.332 |
| 14-dic | 6 de 14 | 1.330 |
| 15-dic | 7 de 13 con registro | 1.225 |

La batería suma ~1.420 min de prueba (mediana por suite de esas cinco noches). En noviembre, cuando se eligieron las 14
tandas, eran ~872. A 14 tandas tocan ~102 min cada una, contra un tope de 110. La tabla `qa/ci-ui-tiempos.json` es del
19-nov y no conoce muchas suites nuevas: en la tanda 5 le faltan 15 de 33.

## Qué hay que hacer

1. Regenerar la tabla con `ci-ui-tiempos.sh` y varias nocturnas.
2. Subir el número de tandas (matriz, salidas `ui_N` y `uiq_N`, y `UI_TANDAS`). Para ~75 min por tanda harían falta unas 19.
3. Contar el costo: más tandas piden más máquinas, y GitHub hoy no las da siempre (YAL-720).

## Hecho cuando

Una nocturna corre todas sus tandas sin que ninguna agote los 110 min.

## Cierre (2026-12-24)

Son 22 tandas, con la tabla de tiempos regenerada: 68 min la más larga y 81 en la peor de cinco noches, contra 110 de tope.
Lo confirma la primera nocturna con el cambio dentro (la del 25-dic). Detalle: `tickets/done/revision-nocturna-y-ci.md`.
