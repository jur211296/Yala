---
id: group-case-b-two-pointer-drafts-classify-both-virtual-legs
status: backlog
priority: low
area: "groups, inbox"
created: 2026-12-08
updated: 2026-12-08
card: tablero-si-dos-dispositivos-reponen-un-gasto-de-jjm5
source: "hallazgo del lote L22 (vaciar datos sin duplicar gastos de grupo); inferido leyendo código, NO reproducido"
---

# Si dos dispositivos reponen un gasto de grupo que pagó otra persona, aprobar sus dos borradores lo cuenta dos veces

## El síntoma, en lenguaje de usuario

Tras «Vaciar datos» (o cualquier carrera en la que dos dispositivos puentean el mismo gasto antes de verse por el espejo),
un gasto de grupo que pagó otra persona me pide la categoría dos veces en la Bandeja. Si apruebo las dos, mi parte cuenta
doble en mis gastos hasta que alguien edite ese gasto.

## Lo medido (2026-12-08, leyendo código)

- Pagó otro (Caso B): cada dispositivo crea en «Grupos» su pata virtual `-miParte` sin categoría y su borrador de categoría
  (`[.subcategory]`). Por el espejo quedan dos de cada.
- Aprobar el borrador clasifica «la primera pata del gasto sin categoría» (`DraftService.approveDraftCore`, camino del
  puntero). El segundo borrador encuentra la otra pata sin categoría y la clasifica también: no hay guarda como la del Caso A
  (`hasRealLeg`, card 9o4n).
- El siguiente re-puente del gasto lo concilia: `BridgeBranchLogic.partitionVirtualTxs` conserva una sola pata clasificable
  (la que lleva metadatos; empate, la más antigua) y borra el resto. Pero un gasto que nadie edita no se re-puentea.
- La limpieza de sobrantes (`GroupBridgeLeftoverLogic`) solo funde el «Préstamo a grupos» repetido del Caso A, no estas patas.

## Qué hay que decidir

- **A** · Al aprobar el puntero, re-puentear el gasto con el borrador protegido (`withSkippedDraftCleanup`), como hace el
  Caso A: concilia las patas repetidas y retira el borrador hermano en el acto.
- **B** · Que la limpieza de sobrantes funda también las patas virtuales clasificables repetidas del mismo gasto (misma
  cuenta de sistema, divisa e importe), conservando la clasificada.
- **C** · Dejarlo: la ventana es una carrera de dos dispositivos y el re-puente siguiente la cura.
