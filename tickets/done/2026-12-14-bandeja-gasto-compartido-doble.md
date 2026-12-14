---
id: 2026-12-14-bandeja-gasto-compartido-doble
status: done
priority: high
area: "inbox, groups-bridge-personal, cloud-sync"
created: 2026-12-14
updated: 2026-12-14
card: YAL-442
source: "Jürgen, 14-dic-2026, Yala 2.4 build 2 de TestFlight"
---

# Bandeja: un gasto compartido de grupo aparece dos veces en Pendientes

Jürgen vio en Pendientes dos filas idénticas «sip», S/ -510.00, «Gasto compartido», falta Categoría, 12 dic. 2026. En el
grupo «Jurpi ❤️» había un solo gasto «sip»: «Pia pagó S/ 510.00», estado «Debes».

## Causa

Medida en código y reproducida en pruebas con dos almacenes; no se miraron sus datos reales.

- En un teléfono el puente de Grupos no puede dejar dos borradores del mismo gasto: en cada pasada borra los que ve de ese
  gasto y crea uno (`GroupTransactionBridge.bridgeExpense`). Que el gasto llegue dos veces da uno
  (`unTelefono_dobleLlegada_unBorrador`).
- Con **dos dispositivos de la misma cuenta** (Jürgen tiene otro nodo de sincronización activo, medido el 11-dic en
  YAL-380), cada uno recibe el gasto de Pia por el canal de Grupos y lo puentea antes de que le llegue el borrador del
  otro por el canal personal. Cada borrador nace con su propia identidad, los dos suben y los dos bajan al otro teléfono.
- Nadie los junta: el puente solo vuelve a pasar por un gasto cuando el gasto cambia, y las limpiezas que había solo
  cubrían liquidaciones y el «Elige cuenta» con registro real.
- Descartadas por lectura: la unión al llegar (`InboxArrivalJoin` deja fuera los grupos), el reintento del arranque
  (pasa por el mismo borrar-y-rehacer) y una identidad fija por gasto (rompería el linaje del adopt, que exige que ninguna
  tabla personal comparta identidades entre teléfonos, y dos personas del grupo compartirían identidad).

## Arreglo

`GroupExpenseTwinDraftLogic` + `GroupBridgeRaceCleaner.mergeTwinDrafts`: los borradores pendientes del mismo gasto y la
misma forma (motivo, lo que piden, importe) se funden con una regla que eligen igual los dos teléfonos. Un editado nunca
sale; sin editados se queda el más nuevo, desempate el menor `syncID` (molde `GroupBridgeLeftoverLogic`). Corre al abrir
la Bandeja (antes de montar filas) y tras cada sincronización de la nube o de iCloud, con el almacén quieto y la Bandeja
fuera de la vista. Sin fecha de corte: lo ya repetido se arregla solo al abrir. No toca el gasto, los repartos ni los
registros.

Pruebas: `YalaTests/BandejaGastoCompartidoDoble/GastoCompartidoDobleTests`. Semilla para el simulador:
`-uitest-seed gasto-compartido-doble`.

## Verificación

- Pruebas nuevas: 13 casos. Con la regla apagada (mutante: `indicesToRemove` devuelve vacío) caen 9; con ella, verdes.
- Existentes de Bandeja y Grupos (21 suites, 146 casos): verdes.
- Simulador (Debug-Dev, semilla `gasto-compartido-doble`): antes, dos filas «sip» S/ -510 idénticas a las de Jürgen;
  después, una sola, también tras cerrar y abrir la app.

## Saltado o asumido sin preguntar

- No se miraron los datos de producción de Jürgen: la causa de los dos dispositivos se apoya en el código, en la prueba y
  en el otro nodo medido el 11-dic (YAL-380).
- Dos simuladores con la misma cuenta contra staging no se montaron: el cruce lo prueban dos almacenes en disco.
- Si el otro teléfono creó también su parte en «Grupos» (la pata), no se toca: el encargo prohíbe tocar gasto y saldos.

## Decidido sin consultar

- La reparación de lo ya repetido es automática y sin botón, también para lo de antes del arreglo: lo que sale es una
  copia sin editar idéntica a la que queda (el encargo pedía «al abrir, quedarse con uno»).
- Con dos copias editadas se quedan las dos: ninguna edición se pierde.
- Formas distintas del mismo gasto (otro importe, otro motivo) no se funden.

## Lección

El puente es idempotente dentro de un teléfono y por eso parecía imposible el duplicado; la carrera está entre dos
teléfonos de la misma cuenta, y ningún barrido la cerraba para gastos de grupo. Cada barrido que funde copias de dos
dispositivos necesita la misma regla de superviviente en los dos, editados fuera.
