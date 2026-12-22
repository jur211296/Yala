---
id: group-case-b-two-pointer-drafts-classify-both-virtual-legs
status: done
priority: low
area: "groups, inbox"
created: 2026-12-08
updated: 2026-12-22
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

## Resolución (2026-12-22, card YAL-123): opción A

Reproducido con una prueba: sin el arreglo, aprobar un borrador dejaba las dos patas de `-miParte` y el otro borrador.

- Al aprobar el borrador de categoría con tu parte repetida en «Grupos», `DraftService.reconcileRepeatedShare` pasa el puente
  con el borrador protegido: queda una sola pata, con la categoría recién elegida, y el borrador hermano se retira en el acto.
- Solo con la parte repetida. Sin repetir, aprobar hace lo mismo que antes.
- Vale también para un gasto que pagaste tú si tu parte vive solo en «Grupos» (puente apagado o sin vida personal). Con su
  par real, no: re-puentear quitaría la pata recién clasificada.
- Desde el 14-dic la Bandeja ya funde los dos borradores (card YAL-442), pero las dos patas se quedaban: aprobar el único que
  queda también concilia.
- Si la segunda pata llega después de aprobar el primero y su borrador sigue ahí, aprobarlo concilia. Sin borrador, espera al
  puente: ticket `repeated-group-share-stays-when-the-group-is-not-on-this-phone`.
- «Guardar» varios a la vez se salta el borrador que la aprobación anterior retiró.
- Si alguna de las dos patas lleva etiquetas, se queda ésa.
- Si el puente no puede conciliar (el grupo no está en este teléfono, grupo oculto, partes sin bajar), la aprobación sale y la
  pata repetida se queda: ticket `repeated-group-share-stays-when-the-group-is-not-on-this-phone`.

Pruebas: `YalaTests/EstadisticasTramosYDedupGrupo20261221/ParteRepetidaDeGrupoTests`.
