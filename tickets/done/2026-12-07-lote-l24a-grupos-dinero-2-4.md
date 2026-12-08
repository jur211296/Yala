---
id: 2026-12-07-lote-l24a-grupos-dinero-2-4
status: done
priority: medium
area: "groups, settings, modo-nube"
created: 2026-12-07
updated: 2026-12-08
card: tablero-lote-l24a-grupos-dinero-que-se-duplica-o-wr9x, tablero-leer-la-cuenta-de-grupos-asociada-borra-ajjb, tablero-si-un-reparto-de-un-gasto-de-grupo-llega-g4h4, tablero-repetir-desasociar-tras-un-fallo-puede-d-pdau, tablero-un-gasto-de-grupo-apuntado-mientras-el-c-z4fw, tablero-con-un-segundo-dispositivo-sin-actualiza-sknd, tablero-un-gasto-de-grupo-que-cambia-de-divisa-d-zboe, tablero-un-cambio-de-grupo-apuntado-sin-sesion-a-ndi9
source: "encargo L24a (2.4) · Grupos: dinero que se duplica o se pierde"
---

# Lote L24a · Grupos: dinero que se duplica o se pierde

Siete cards. Cuatro se arreglan con su prueba; tres quedan medidas y esperan una decisión de Jürgen.

## Arregladas

**ajjb · Leer la cuenta de Grupos asociada borraba la preferencia.** Con el espejo local ilegible, la lectura que hace
Ajustes al pintarse lo borraba. Ahora leer no escribe: el espejo ilegible se lee como ausente (se cae al iCloud-KV) y lo
retira la escritura siguiente. `GroupsAccountAssociation.readLocal()`. Prueba: `AsociacionLecturaSinEscribirTests`; el
aserto de `GroupsAccountAssociationTests.espejoCorrupto` se invierte (decía lo contrario a propósito).

**g4h4 · Un reparto repetido doblaba lo que cada uno debe.** Balances, la banda del grupo y las deudas deduplicaban los gastos
pero no los repartos. Ahora los repartos también, por `id`. `GroupBalanceService` (`calculateBalances` y `rawDebts`). Prueba:
`RepartosDuplicadosBalanceTests`, con control de que dos repartos distintos siguen sumando. No cubre repartos con `id`
distinto que describen lo mismo (la segunda vía del ticket: una edición en otro teléfono a medio llegar).

**pdau · Repetir el desasociar con la misma cuenta sacaba del libro lo conservado la primera vez.** Con el mismo `sub`, el libro
de conservados ahora suma (gastos, liquidaciones y sus movimientos); con otro, reemplaza como antes.
`GroupsDetachedBridgeLedger.record`. Prueba: `LibroConservadosSegundaPasadaTests`. Lo que no cambia: «Quitar» en una segunda
pasada sigue vaciando el libro entero.

**z4fw · Un gasto de grupo apuntado durante la espera final del cierre privado se borraba sin aviso.** Tras una captura de
grupos terminada en el mismo cierre, el recuento de la pérdida lee también el History de Grupos, sin escribir: lo apuntado
durante la espera de iCloud entra en el aviso de siempre, con su salida de perderlo. `CloudSessionSignOut`
(`groupsCapturedForThisExit`, `groupsLossReadsHistory`). Prueba: `CierrePrivadoCuentaGruposEnLaEsperaTests` (tabla de la
decisión y cableado). Residual aceptado: aceptar la pérdida y retomar convierte esos cambios en filas y el aviso puede salir
una segunda vez. El recorrido real en el iPhone queda en el guion de QA del ticket. **La prueba del 2026-10-05 que esto contradecía** (una
sola lectura del History con la captura completa) se reescribió el 2026-12-08 por decisión de Jürgen (opción A: gana el
arreglo); detalle en el ticket `private-sign-out-misses-group-edits-made-during-the-icloud-wait`.

## Medidas, sin arreglar (esperan a Jürgen)

- **sknd** · aviso de importe de liquidación aprobable en un build viejo: el arreglo recomendado toca tres ficheros fuera del
  alcance del lote. Opciones en el ticket.
- **zboe** · cambio de divisa en un gasto de grupo con el puente apagado: arreglarlo borra o recalcula un registro de la
  persona. Opciones en el ticket.
- **ndi9** · cambios de grupo sin dueño probado: es preguntar a la persona o cambiar la regla «retener gana a reatribuir».
  Opciones en el ticket.

## Encontrado y fuera del lote

- `GroupStatsViewModel` (`computeMyPortion`, `recalculateDualTotals`) tampoco deduplica los repartos.
- «Quitar» en un segundo desasociar vacía el libro entero, también lo conservado en la primera pasada.
