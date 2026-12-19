---
id: 2026-12-19-gasto-compartido-repartido-vuelve-bandeja
status: done
priority: high
area: "inbox, groups-bridge-personal, cloud-sync"
created: 2026-12-19
updated: 2026-12-19
card: YAL-619
source: "Jürgen, 19-dic-2026 09:59 (Lima), dos capturas de las 9:13"
---

# Bandeja: un gasto compartido ya repartido vuelve a Pendientes

Jürgen repartió el 18-dic el gasto «SIP», S/ -510.00, del grupo «Jurpi ❤️». En Registros figura «SIP · Sin categoría ·
Jurpi ❤️» con el %. El 19-dic volvió a Pendientes como «SIP · Falta: Categoría · Gasto compartido · Ayer · S/ -510.00».

## Causa

Medida en código y reproducida en pruebas; no se miraron sus datos reales.

- «Repartir» es «Partir» en la Bandeja: Pia pagó S/ 510, la parte entera es de Jürgen y la dejó como recarga a su
  tarjeta Sip. La pata de «Grupos» pasa a ser esa recarga, sin categoría (la fila de Registros de la captura). Es el mismo
  caso que modela la prueba del puente con líneas («Pía, 500 de recarga a Sip»).
- El puente daba por contestada la categoría solo si la receta de «Partir» **se aplicaba en esa pasada**
  (`splitLinesCoverSubcategory = splitPlan != nil || mismatch`). Una pasada que no la aplica —la tarjeta destino aún no
  bajó a ese teléfono (`.destinationUnavailable`), otro dispositivo que puentea el gasto antes de recibir la receta, o
  una pasada sin la sesión privada lista al reabrir— devuelve la pata a «tu parte, sin categoría» y rehace el puntero
  «Falta: Categoría» por la parte entera (S/ -510).
- Nadie lo quitaba: el puente solo vuelve a pasar por un gasto cuando el gasto cambia;
  `cleanupPendingDraftsWithMatchingTX` solo mira los borradores que piden cuenta y `mergeTwinDrafts` (YAL-442) solo funde
  copias. Si el puntero nació en otro dispositivo, además baja por la sincronización y se queda.

## Arreglo

- **En origen** (`GroupTransactionBridge.bridgeExpense`): una receta guardada en la pata cubre la categoría aunque esa
  pasada no la aplique (`GroupDraftFinalizationLogic.splitLinesCoverSubcategory`). Vale para los tres caminos que crean
  la pata de tu parte sin aplicar la receta: Caso B, Caso A en sesión solo de grupos y Caso A con el puente apagado (los
  dos últimos los señaló el revisor del gate; sin ellos, puente y limpieza se pisaban en bucle).
- **Lo que ya existe** (`GroupBridgeRaceCleaner.removePointersOfSplitExpenses`): quita el puntero pendiente que pide
  SOLO la categoría de un gasto con alguna pata que lleva receta. Nunca el «Sí, registrar», el que pide cuenta, una
  liquidación ni el aviso de «no cuadra»; no toca gasto, repartos ni registros. Corre por las mismas puertas que la
  fusión de YAL-442: al abrir la Bandeja (antes de montar filas) y tras cada sincronización, con el almacén quieto y la
  Bandeja fuera de la vista. Sin fecha de corte e idempotente: el de SIP se va al abrir la Bandeja.
- Semilla para el simulador: `-uitest-seed gasto-compartido-repartido`.

## Verificación

- `YalaTests/BandejaGastoCompartidoRepartido/GastoCompartidoRepartidoTests` (10 casos). Con el arreglo apagado caen los
  de reaparición al sincronizar (otro teléfono sin la tarjeta destino), al reabrir (sin sesión privada), al día siguiente
  (pasadas repetidas) y la limpieza.
- Suites del puente, el limpiador y la Bandeja: 637 casos en 87 suites, verdes.
- Simulador con `-uitest-seed gasto-compartido-repartido`: antes, «SIP · Falta: Categoría · Gasto compartido · Ayer ·
  S/ -510.00» en Pendientes; después, Pendientes vacía y Registros con la recarga de SIP intacta. Capturas en
  `capturas/` del PR.

## Encontrado

- Una pasada con la cuenta destino ausente deshace las patas derivadas de la receta (la recarga y su entrada en la
  tarjeta) y la pata vuelve a «tu parte» entera hasta la pasada siguiente. Está documentado como «se recupera sola», pero
  entre medias Registros y los saldos cambian. No se tocó.
