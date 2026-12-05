---
id: 2026-12-05-tirones-2-3-1-ciclo-de-la-nube
status: done
priority: high
area: "performance, cloud-sync"
created: 2026-12-05
updated: 2026-12-05
card: tablero-tirones-2-3-1-2-el-ciclo-de-la-nube-sin-2z63
source: "docs/rendimiento-2-3-1/encargos/02-ciclo-de-la-nube-sin-bloquear.md (serie de tirones de 2.3.1, pedido de Jürgen del 4-dic-2026)"
---

# Tirones 2.3.1 · 2 — El ciclo de la nube sin bloquear el hilo principal

## Qué cambia para la persona

Cada minuto, con la cuenta en la nube, la app sube lo que cambiaste. Ese momento congelaba la pantalla: con 100 cambios
y 3.000 registros, en el iPhone 14, hasta un tercio de segundo de una vez y unos 750 ms en total. Ahora la subida se
confirma por tandas y el ciclo suelta la pantalla entre pasos: el peor congelamiento baja a 200-240 ms y el total a unos
420 ms. Sin cambios en datos ni en lo que se sube. La meta del encargo (nada por encima de 50 ms) no se alcanza todavía:
lo que queda está en «Encontrado».

## Qué se hizo

- `SyncUnitClockStore.findRows`: los relojes por unidad del lote se leen con un `fetch` por tramo de 400 `syncID`
  (`prepareWrites` pasa por ahí). Una lectura fallida sigue lanzando antes de mutar.
- `CloudSyncEngine.confirmUploaded(_:context:sigue:)`: la purga del outbox tras subir va por tramos (un `fetch` y un
  guardado por tramo, cediendo entre tramos con `CesionDelHilo`). `SyncPushClient.applyResults` junta las confirmaciones
  y las purga al final; los rechazos se marcan como antes.
- `CloudSyncRuntime.performCycle` cede el hilo entre el drain, la lectura del outbox, el push y la confirmación.
- Tests: `YalaTests/CloudSync/CicloNubePorLoteTests` y un caso nuevo en `SyncPushClientTests`; dos mutantes (relojes y
  confirmación fila a fila) caen. Medición en el simulador: `MedicionCicloNubeTests` (solo con
  `TEST_RUNNER_YALA_MEDIR_CICLO=1`).

## Medido en el iPhone 14 (5-dic-2026)

Yala Dev `Release-Dev` contra staging, nunca la cuenta real. Una sonda temporal, sin commitear, imprime el peor hueco de
un latido de 5 ms en el hilo principal por ciclo. La misma sonda va en las dos builds: «antes» es `origin/2.3.1` sin este
cambio y «después» es este PR. Tienen 3.000 registros y, cada tres ciclos, una edición de la nota de los 100 más
recientes, hecha 20 s después del ciclo anterior para que no cuente. Cuatro ciclos con cambios por build:

| Ciclo con 100 cambios | Antes | Después |
|---|---|---|
| Peor bloqueo | 316-334 ms | 202-240 ms |
| Segundo bloqueo | 266-287 ms | 137-154 ms |
| Tercer bloqueo | 137-152 ms | 69-72 ms |
| Ciclo sin cambios, peor bloqueo | 21-27 ms | 21-27 ms |

**Qué escribe solo** (punto 1 del encargo): nada. En 5 min de reposo en el Panel, con la cuenta recién abierta, los
ciclos 3 a 6 no metieron ni una fila en la cola. La única escritura sola fue al entrar en la cuenta, una vez: los 3
borradores de la bandeja se volvieron a crear y se borraron los 3 anteriores.

## Encontrado (encargos propuestos, fuera de lo pedido)

- **El drain personal indexa la tabla entera** del tipo que cambió (`buildLookups` → `indexType`: 60-74 ms en el
  simulador con 3.100 movimientos para traducir 100 cambios). Es la mayor parte de lo que queda. Arreglo propuesto:
  indexar solo los identificadores que trae el historial, con un `#Predicate` concreto por tipo. Ningún sitio del repo usa
  todavía `persistentModelID` en un predicado, así que hay que medirlo antes.
- **Aplicar la página del eco** (las 100 filas propias que el servidor devuelve) cuesta 46-54 ms en el simulador. En el
  primer ciclo tras subir 3.000 filas, el eco llega en páginas de 500 y cada una bloquea ~410 ms en el teléfono.
- **Grupos relee el historial personal en cada ciclo** (`GroupsSyncClient.performDrain`: su token solo avanza con
  transacciones del almacén de Grupos): 80-100 ms en el simulador, también sin cambios. En el teléfono, con esta cuenta,
  no aparece (sin cambios, 21-27 ms). `GroupsSyncClient.swift` está en el `toca:` del encargo 01, y aquella sesión lo
  dejó anotado.
- **Una vez, tras matar la app con `devicectl`, volvió con la sesión cerrada** (pantalla de bienvenida, cuenta de
  staging). No se repitió en las tres veces siguientes. Sin medir más.
