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
