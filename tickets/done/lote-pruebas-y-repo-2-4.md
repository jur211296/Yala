---
id: lote-pruebas-y-repo-2-4
status: done
priority: medium
area: "tests, tooling, git"
created: 2026-12-23
updated: 2026-12-23
card: YAL-733
source: "Hallazgos de cierres del 22 y 23-dic-2026"
---

# Lote de pruebas y repo 2.4

Cinco pruebas en rojo sin fallo en la app, el índice de decisiones que se reordenaba solo y una rama subida sin orden.
La app no cambia.

## Las cinco pruebas

| Prueba | Causa | Arreglo |
|---|---|---|
| Cambiar de presupuesto (`AdaptiveNavigationUITests`) | Desde el 19-dic (`78e3c5e32`) la burbuja de la mascota ocupa sitio arriba y la fila 3 nace bajo la barra de pestañas | La prueba baja la lista hasta la fila antes de tocarla (`scrollIntoReach`) |
| Cambiar de grupo (misma clase) | Igual. Ya arrastraba, pero solo si la tarjeta existía, y la lista aún no la había creado | El mismo ayudante, que también baja si la tarjeta no existe |
| Marca «aproximado» en Registros ×2 (`GroupBridgeApproximateMarkTests`) | El reloj: el gasto se fechaba con `Date()` y corrieron en el último segundo del día, que «Todo el tiempo» deja fuera | Fecha fija, como el resto de la suite |
| Métricas sin arrancar (`MetricsServiceTests/sinStart_todoEsNoOp`) | Exigía vacía la cola real de eventos, donde escribe cualquier apertura normal de Yala Dev en ese simulador | Compara con lo que había antes |

Nadie las vio en la nocturna porque la de interfaz no corría pruebas desde el 18-dic (tiene su propio encargo).

## La marca «aproximado» no era contaminación

Se buscó primero en los filtros de la sesión compartida, y no era eso. Las pruebas corren de una en una y, en una suite
completa (20.166 pruebas, 0 rojos), llegaron a estas dos sin ningún filtro puesto.

- **Hora de aquella corrida (PR 1678):** el registro decía 00:04:34 al llegar a una prueba posterior. Restando lo que
  tardan las de en medio, las dos de la marca corrieron hacia las 23:59:54, con segundos de error. Duraron 15 y 8 ms, así
  que caben juntas en el último segundo.
- **Reproducido:** con el gasto a medio segundo de la medianoche, el resumen da 0 de gasto, 0 de ingreso y sin marca, que
  es lo que falló. A segundo y medio da 100 con marca.

Es también un fallo pequeño de la app: `tickets/backlog/last-second-of-the-day-falls-out-of-every-period.md`.

## Índice de decisiones

Lo genera `scripts/indexar_doc.py`, no `scripts/indices/generar.py`. Las decisiones del mismo día se ordenaban por el tema
de la primera entrada del documento: añadir una arriba cambiaba ese tema y movía líneas ajenas (26 el 23-dic). Ahora las que
ya están no se mueven, y una nueva entra encima de la que tiene debajo en el documento. Regenerar hoy no cambia
`docs/DECISIONS.md`. El control está en `scripts/indices/indices_test.sh`; con el generador de antes, cuatro casos en rojo.

## La rama que se subió sola

Fue el hook `Stop` del repo, que hace `git push origin HEAD` al terminar cada turno. La transcripción de aquella sesión
guarda su salida a las 02:32:48. No se cambió: la evidencia y el ajuste propuesto están en
`tickets/backlog/stop-hook-pushes-branches-before-the-tests.md`.
