---
id: bridge-virtual-only-currency-mismatch-is-silent
status: done
priority: medium
area: "groups, bridge, currency"
created: 2026-09-09
updated: 2026-12-08
source: barrido de changing-an-account-currency-orphans-its-whole-history (2026-09-09)
---

# Un gasto de grupo que cambia de divisa deja la transacción muda por un camino y avisada por otro

## Qué le pasa al usuario

Un gasto de grupo se edita y cambia de divisa. Por el camino normal, Yala **borra** la transacción
personal que le correspondía y deja un borrador en la bandeja para que el usuario la rehaga: se
entera. Por el otro camino —el que reconstruye solo las filas virtuales— no pasa **nada**: la
transacción se queda con el importe viejo, en la divisa vieja, sin borrarse y sin avisar. El usuario
sigue viendo en su cuenta un gasto que el grupo ya cambió.

## Lo medido (2026-09-09)

`Yala/Services/Groups/GroupTransactionBridge.swift`.

Los dos caminos gatean igual, y solo uno tiene salida cuando el guard no pasa:

- `bridgeExpense` (`:390-422`): si `realTx.currencyCode == expense.currencyCode` actualiza; si no,
  `context.delete(realTx)` + `createDraftCaseA(reason: .currencyChanged, …)`.
- `bridgeVirtualOnly` (`:542-557`): el mismo guard, `if let realTx, realTx.currencyCode ==
  expense.currencyCode { … }`, **sin `else`**. No actualiza, no borra y no genera draft.

El comentario de `:540-541` dice que el gate existe «para no corromper data del user», que es
correcto — lo que falta no es el gate, es qué hacer cuando corta.

Encontrado midiendo qué filas admitían reexpresión al cambiar la divisa de una cuenta; no es un
efecto de ese cambio, es preexistente.

## Criterio de hecho (AC)

- [ ] Decidido si el camino virtual-only debe hacer lo mismo que `bridgeExpense` (borrar + draft) o
      algo distinto, y por qué.
- [ ] Test que fije la decisión con una `TransactionItem` real superviviente cuya divisa no casa.

## Relacionados

- `changing-an-account-currency-orphans-its-whole-history` — de donde salió la medición.

## Medido en 2.1 (triage 2026-10-08)

- `GroupTransactionBridge.swift`: `bridgeExpense` borra + draft en `:424`/`:449`; `bridgeVirtualOnly` (`:554`) gatea en `:576` sin `else`.
- Agravante leído hoy: con la TX real superviviente, `decideVirtualReconciliation(hasRealTx: true)` monta la virtual `+lent` en la divisa NUEVA mientras la real se queda en la vieja, así que el neto del usuario mezcla dos divisas.
- Llamadores: Caso B (`:357`, borra la real si el puente está activo) y Caso A con puente apagado (`:400`, la conserva). El hueco vive sobre todo en el segundo.

Triage 2026-10-08: abierto · medium → medium · `bridgeVirtualOnly` sigue con el gate de divisa sin `else` (`GroupTransactionBridge.swift:576`); ningún commit desde el 09-09 lo toca.

## Medido en el lote L24a (2026-12-08)

- Coordenadas de hoy: `bridgeVirtualOnly` en `GroupTransactionBridge.swift:872`; el gate sin `else`, en `:896`
  (`if let realTx, realTx.currencyCode == expense.currencyCode`). `bridgeExpense` resuelve el mismo caso en `:609` borrando la
  pata y creando un borrador (`createDraftCaseA(reason: .currencyChanged, …)`).
- No se arregló. La salida de `bridgeExpense` borra el registro real que la persona aceptó con «Sí, registrar» con el puente
  apagado, y la decisión escrita del puente apagado es conservarlo; el encargo del lote prohíbe borrar o recalcular
  movimientos existentes sin preguntar. No hay test: el que pide el ticket fija una decisión que aún no está tomada.
- Para Jürgen, cuando estés: (A) hacer lo mismo que `bridgeExpense` (borrar el registro y dejar un borrador para aprobar en la
  divisa nueva), (B) conservar el registro y no crear la pata virtual en la otra divisa, con un aviso en la Bandeja para que
  lo revise a mano, o (C) dejarlo como está.

## Resuelto el 2026-12-08 (decisiones de Jürgen del 8-dic, opción B)

- `bridgeVirtualOnly` tiene ya su salida cuando la divisa no casa: conserva el registro real sin tocarlo, retira la pata
  clasificable si la había, **no** crea la pata «te deben» en la divisa nueva y deja en la Bandeja el aviso
  `.currencyChanged` con `createDraftCaseA` (los mismos textos que el puente encendido). Vale para los dos llamadores
  (Caso B y Caso A con el puente apagado).
- Test: `YalaTests/GruposDecisiones8Dic/PuenteApagadoCambioDeDivisaTests` (Caso A y Caso B, con control del escenario y
  una segunda pasada que no apila avisos). Mutante: quitar la rama nueva pone los dos casos en rojo.
- Queda como está, y se dice en el cierre: aprobar el aviso con el registro real presente da «ya registrado» (la persona
  ajusta el registro a mano), y un aviso rechazado vuelve en la siguiente pasada del puente de ese gasto (la limpieza del
  gasto no recuerda rechazos).
