Yala
# Tirones 2.3.1 · 2 — El ciclo de la nube sin bloquear el hilo principal
---
esfuerzo: high
cierre: cierra-sola
toca: Yala/Services/CloudSync/CloudSyncRuntime.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/SyncPushClient.swift, Yala/Services/CloudSync/SyncUnitClock.swift, YalaTests/CloudSync/, docs/rendimiento-2-3-1/
---

Segunda sesión de la serie de tirones de 2.3.1. Informe y trazas: `docs/rendimiento-2-3-1/README.md` (causa 1, punto 2,
y causa 4).

## Medición que lo justifica

Con la cuenta real de Jürgen (TestFlight 2.3.1, 3.078 registros, iPhone 14), el ciclo de la nube que corre cada 60 s
gastó 449 ms de hilo principal en un ciclo y 519 ms en el primero tras el arranque. Lo caro: confirmar las subidas
(`SyncPushClient.applyResults` → `CloudSyncEngine.confirmUploaded`, 274-316 ms) y preparar los relojes del drain
(`prepareUnitClocks` → `SyncUnitClockStore.findRow`, 129 ms), los dos con una búsqueda por fila. Y los ciclos SUBEN
cambios locales que nadie hizo a mano: hay algo en la app que escribe el almacén personal solo.

## Qué se pide

1. **Averiguar qué escribe solo.** Con sondas temporales (no se commitean) en un build de prueba con la nube activa
   (Yala Dev contra staging, nunca la cuenta real), apuntar qué entidades y campos entran en el outbox sin que la persona
   toque nada. Si una escritura repite el mismo valor o es derivada (un cálculo guardado), quitarla en su origen; si su
   origen cae fuera de `toca:`, va a «Encontrado» con un encargo propuesto.
2. **Confirmar y preparar relojes por lote**: una lectura por tanda (`#Predicate` con `contains` sobre los `syncID` del
   lote, en tramos), no una por fila. La regla «lectura fallida no es vacío» de `swiftdata-cloudkit.md` sigue: si la
   lectura falla, lanza.
3. **Ceder el hilo entre tramos** dentro del ciclo (el molde es `CesionDelHilo`) para que ningún tramo pase de ~25 ms.
4. Medir antes y después: un ciclo con 100 cambios locales, en el iPhone 14.

## Meta

Un ciclo de la nube con cambios no bloquea más de 50 ms seguidos; sin cambios, no toca el hilo principal.

## No tocar

El protocolo con el servidor, el manifest, el esquema de iCloud ni la cadencia de 60 s. Sin firma de IA.

## Resultado (5-dic-2026, sesión de la Mini)

Hechos los cuatro puntos; la meta de 50 ms no se alcanza todavía. Medido en el simulador con la semilla de 3.100 registros y un servidor de prueba que devuelve el
eco (`MedicionCicloNubeTests`, `TEST_RUNNER_YALA_MEDIR_CICLO=1`), tres corridas por lado:

| Ciclo | Antes: peor bloqueo | Después: peor bloqueo | Después: bloqueos > 50 ms |
|---|---|---|---|
| Con 100 cambios | 474-530 ms (todo el ciclo de una pieza) | 145-227 ms | 2 |
| Sin cambios | 82-105 ms | 82-105 ms | 1 |

Subir y confirmar pasa de ~300 ms a 13-21 ms. **La meta no se cumple todavía.** Lo que queda, medido por fases:

- **Grupos, en cada ciclo, también sin cambios: 80-100 ms.** `GroupsSyncClient.performDrain` solo avanza su token con
  transacciones del almacén de Grupos, así que sin escrituras de Grupos relee el historial personal entero cada 60 s. Es
  el bloqueo del ciclo «sin cambios». Fuera del `toca:` de este encargo (lo toca el encargo 01).
- **El drain personal indexa la tabla entera** del tipo que cambió (`buildLookups` → `indexType`): 60-74 ms con 3.100
  movimientos para traducir 100 cambios.
- **Aplicar la página del eco** (las 100 filas que el servidor devuelve): 46-54 ms.

**En el iPhone 14** (Yala Dev contra staging, 3.000 registros, la misma sonda en las dos builds, cuatro ciclos con 100
cambios por build):

| Ciclo | Antes: peor bloqueo | Después: peor bloqueo | Después: los tres mayores |
|---|---|---|---|
| Con 100 cambios | 316-334 ms (huecos: ~320 + ~270 + ~140) | 202-240 ms | ~210 + ~145 + ~70 |
| Sin cambios | 21-27 ms | 21-27 ms | — |

El bloqueo de Grupos sin cambios no aparece en el teléfono con esta cuenta. **Qué escribe solo** (punto 1): nada. En 5
min de reposo con la nube activa ningún ciclo metió filas en la cola; solo al entrar en la cuenta, una vez, se rehicieron
los 3 borradores de la bandeja. Detalle y método: `tickets/done/2026-12-05-tirones-2-3-1-ciclo-de-la-nube.md`.
