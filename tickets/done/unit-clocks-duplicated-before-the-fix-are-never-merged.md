---
id: unit-clocks-duplicated-before-the-fix-are-never-merged
status: done
priority: low
area: "modo-nube, sync"
created: 2026-09-23
updated: 2026-12-08
card: tablero-si-un-telefono-ya-tenia-dos-relojes-para-b1kn
source: "Paso 0 de `drain-duplicates-the-unit-clock-when-its-row-cannot-be-read` (2026-09-23)"
---

# Si un teléfono ya tiene dos relojes para el mismo movimiento, la app sigue sin saber cuál es el bueno

## El problema, en lenguaje de usuario

Desde el 23-sep la app ya no crea un segundo registro de «cuándo se tocó cada parte» cuando no consigue leer el
primero. Pero si un teléfono llegó a crear uno antes de ese arreglo, los dos siguen ahí: al decidir qué pata de una
transferencia es la más nueva, la app puede seguir leyendo el viejo y pisar el importe bueno.

## Por qué pasa (leído el 2026-09-23; no ejecutado)

- `SyncUnitClockStore.findRow` hace `fetchLimit = 1` sin orden, y lo mismo el lector del reconciler
  (`CloudSyncReconciler`, vía `unitHLC`). Con dos filas para un `syncID`, se lee una cualquiera.
- Los escritores (`upsertChecked`, `deleteChecked`, `prepareWrites`) actualizan o borran la fila que leen, así que
  la otra sobrevive: el tombstone deja un reloj vivo y el merge MAX no ve las unidades de la otra.

## Cuántos puede haber

Hacía falta que un `fetch` de SwiftData LANZARA en el drain (base ilegible), y ese fallo no se ha visto en producción.
Probablemente cero o casi cero teléfonos. Por eso `low`.

## Qué habría que decidir

- Fundir en los escritores (leer todas las filas del `syncID`, MAX por unidad en una, borrar el resto) o un barrido
  único al arrancar. Lo primero cura solo lo que se vuelve a tocar; lo segundo lo cura todo una vez.

## Criterios de aceptación

- [ ] Con dos `SyncUnitClock` para un `syncID`, tras el arreglo queda uno con el MAX por unidad de los dos.
- [ ] Un tombstone de ese `syncID` no deja ninguno.

## Medido en 2.1 (triage 2026-10-08)

- `SyncUnitClockStore.findRow` (`SyncUnitClock.swift`) sigue con `fetchLimit = 1` sin `sortBy`, y no hay barrido ni fusión de duplicados en ningún escritor.

Triage 2026-10-08: abierto · low → low · sigue sin fundir duplicados, pero solo existen si un fetch lanzó en el drain antes del 23-sep, cosa no vista en producción.

## Resuelto (lote L23, 2026-12-08)

**Decisión.** Barrido único al arrancar (lo cura todo una vez); fundir en los escritores no curaba lo que no se vuelve a tocar.

**Arreglo.** `SyncUnitClockStore.mergeDuplicateRows` deja una fila por `syncID` con el MAX por unidad y borra el resto (lee
primero solo los `syncID`). `CloudSyncEngine.mergeDuplicateUnitClocksOnce` lo corre una vez por instalación
(`cloudSync.unitClockDuplicatesMerged.v1`, clave de DISPOSITIVO) desde `CloudSyncRuntime.start`, antes del primer drain y del
primer pull. Un fallo de lectura no marca el centinela: reintenta en el arranque siguiente.

**Prueba.** `YalaTests/LoteL23Nube/RelojesDuplicadosSeFundenTests`: los dos criterios del ticket (MAX por unidad; el
tombstone no deja ninguno) y la lectura que falla.
