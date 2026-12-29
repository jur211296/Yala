---
id: deshacer-importacion-no-encuentra-lo-que-ya-paso-por-la-nube
status: done
priority: medium
area: "import, nube"
created: 2026-12-29
updated: 2026-12-29
card: YAL-834
source: "hallazgo de YAL-833, leyendo el código"
---

# «Deshacer importación» puede no encontrar los movimientos si ya se subieron a la nube

Inferido del código, sin reproducir. `ImportUndoService.performUndo` reconoce cada movimiento por su `createdAt` exacto. En
Modo Nube, el cambio propio vuelve a bajar con esa fecha recortada a milisegundos y `TransactionItem` la aplica tal cual
(`EntityApplyMap`, `Apply.dateReq(\.createdAt)`), así que ningún movimiento ya sincronizado coincidiría y deshacer no
borraría nada. En el modo iCloud no pasa por ahí.

## Hecho cuando

Con el motor real: importar, subir, bajar el eco y deshacer borra los movimientos importados. Candidato:
`Apply.dateReqKeepingLocalPrecision`, el que ya usa `InboxDraft`, y tolerar el milisegundo en los registros de antes.

## Resolución (2026-12-29)

Reproducido con el motor real: tras bajar el eco, deshacer borraba 0 de 40. El teléfono conserva ahora la fecha exacta
de creación si es la misma al milisegundo, y lo que ya la tenía recortada se reconoce por el milisegundo más la fecha o el
importe (`ImportUndoService.imported(_:among:)`). Un movimiento ajeno del mismo milisegundo se queda. Las patas de Grupos, los
ajustes, las transferencias y los intereses siguen tomando la fecha de la nube, porque de dos copias cada teléfono elige
por ella cuál se queda. Queda sin borrar un movimiento con la fecha recortada al que además le cambiaron la fecha y el
importe. Lo fija `YalaTests/DeshacerImportacionNube/`.
