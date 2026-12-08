---
id: late-remote-wipe-infers-the-origin-converged-from-row-dates
status: discarded
priority: low
area: "groups, sync"
created: 2026-09-27
updated: 2026-12-08
card: tablero-tras-vaciar-los-datos-en-un-dispositivo-cu6r
source: "re-review adversarial de `late-remote-wipe-signal-undoes-the-rows-the-origin-reconverged` (2026-09-27); inferido por lectura, NO reproducido"
---

# El receptor del vaciado deduce que el origen ya repuso por la fecha de las filas, y a veces no es así

## El síntoma, en lenguaje de usuario

Vacío mis datos en el iPhone y no lo cierro. Alguien añade un gasto al grupo. Luego abro el iPad, que se vacía. En los
días siguientes, si los dos convergen casi a la vez, algunos gastos de grupo salen dos veces, con dos borradores en el
Inbox.

## Lo medido (2026-09-27)

- `DataWipeService.wipeLocallyForRemoteWipeSignal` pide la convergencia si alguna `TransactionItem` puenteada es
  posterior a la señal. Casi siempre es la reposición del origen, pero también la crea el sync de grupos: cada re-puente
  borra y recrea las virtuales (`GroupTransactionBridge.bridgeExpense`), con `createdAt = now`.
- Si el origen aún no convergió (sigue vivo sin arranque en frío), quedan dos peticiones. Duplican solo si las dos
  convergencias se cruzan antes que el espejo; `retryPendingBridges` espera al import quieto, así que suele no pasar.
- Hueco vecino: si al receptor le llegan los borradores repuestos antes que sus transacciones, no pide y los borra en todo
  el parque (sin duplicado, pero se pierde la pregunta «¿de qué cuenta salió?»).

## Qué hay que decidir

Si vale una prueba positiva en el iCloud-KV: el origen escribe «convergí para el vaciado T» al retirar su petición, y el
receptor pide solo con ese sello y filas posteriores. Su coste: si el KV llega más tarde que el espejo, el receptor no
pide y vuelve la pérdida del ticket padre.

## Relacionados

- [[late-remote-wipe-signal-undoes-the-rows-the-origin-reconverged]]

## Medido en 2.1 (triage 2026-10-08)

- `wipeLocallyForRemoteWipeSignal` sigue decidiendo con `GroupsBridgeRestoreConvergenceLogic.remoteWipeTakesRowsTheOriginReconverged(bridgedRowsCreatedAt:signaledAt:)`. Si no hay filas posteriores, ahora espera el reparto del origen (`GroupsRemoteWipeDivision.awaitOrigin`), que puede cambiar el «hueco vecino» del ticket; no se midió.
- `50ab2e890` (2026-10-06) retiró `GroupsRemoteWipeReturn`, pero no esta inferencia.
- Decisión pendiente. A) sello positivo en el iCloud-KV («convergí para el vaciado T»); B) dejarlo como está. Recomendada: B, porque A trae de vuelta la pérdida del ticket padre cuando el KV llega después que el espejo, y un duplicado visible se corrige a mano. Con B sigue en `low` mientras el duplicado sea posible.

Triage 2026-10-08: abierto · low → low · `DataWipeService.wipeLocallyForRemoteWipeSignal` sigue pidiendo la convergencia por `remoteWipeTakesRowsTheOriginReconverged(bridgedRowsCreatedAt:)`, que se fía de la fecha de las filas puenteadas; sigue inferido.

## Medido en el lote L22 (2026-12-08)

- `wipeLocallyForRemoteWipeSignal` sigue decidiendo con `remoteWipeTakesRowsTheOriginReconverged(bridgedRowsCreatedAt:)`.
- **El dinero doble del síntoma ya no llega a la cuenta**: con dos borradores de cuenta del mismo gasto, el segundo no crea
  otra pata (card 9o4n, [PR 623](https://github.com/jur211296/Yala/pull/623)), y el «Préstamo a grupos» repetido y el borrador
  que sobra los limpia la sincronización (`GroupBridgeLeftoverLogic`, [PR 911](https://github.com/jur211296/Yala/pull/911)).
  Lo que queda es ver dos borradores un rato y, si pagó otro, dos patas virtuales hasta el siguiente re-puente.
- El «hueco vecino» (borradores repuestos que llegan antes que sus transacciones) no se midió: con `awaitOrigin` el receptor
  del orden normal ya no pide la entera, pero el caso exige dos dispositivos.

### Opciones para Jürgen
- **A** · Sello positivo en el iCloud-KV («convergí para el vaciado T»). Si el KV llega después que el espejo, el receptor no
  pide y vuelve la pérdida del ticket padre.
- **B (recomendada)** · Dejarlo. Desde 9o4n y la limpieza de sobrantes el duplicado ya no cuesta dinero ni se queda; con B
  este ticket se puede descartar.

## Decisión de Jürgen (2026-12-08, en el chat del lote L22)

**B**: dejarlo y descartar el ticket. Desde 9o4n y la limpieza de sobrantes el duplicado ya no cuesta dinero ni se queda.
