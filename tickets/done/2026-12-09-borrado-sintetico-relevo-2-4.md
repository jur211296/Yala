---
id: 2026-12-09-borrado-sintetico-relevo-2-4
status: done
priority: low
area: "modo-nube, migración"
created: 2026-12-09
updated: 2026-12-09
card: tablero-un-movimiento-categoria-borrador-favorit-80rt
source: "Encargo «Nube 2.4: lo que borras en el segundo teléfono antes de activar la nube ya no vuelve tampoco en movimientos, categorías, borradores, favoritos y comercios (opción C)», decisión de Jürgen del 2026-12-09 (t2326u, «2. Lo recomendado»)"
---

# Lote 2.4: movimientos, borradores, favoritos, comercios y categorías semilla borrados antes del relevo ya no vuelven (opción C)

## Qué pasaba

Con la opción B, al activar la nube en el segundo teléfono con el primero callado, lo borrado en el segundo dejaba de
volver en cuentas, presupuestos y demás tablas de identidad propia, pero un movimiento, una categoría, un borrador, un
favorito o un comercio borrados volvían al terminar. No se perdía nada: había que repetir el borrado.

## Qué se hizo

La opción C del ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief` (ahí, el detalle): en el relevo,
esas cinco tablas sintéticas también sacan su tombstone, con testigo exacto (el `syncID` conservado del borrado es el
del servidor) y solo si la clave de linaje de esa fila es legible, única en el servidor y no la lleva ninguna fila viva
de aquí. Cualquier duda deja la fila fuera.

## Medido al empezar, y por qué C no casa por clave

Las cinco tablas solo conservan `syncID` al borrar: la fecha de creación, el comercio y los campos de la semilla no
quedan en el historial. Un borrado hecho antes de que llegara la identidad deja el `syncID` nulo y nada con qué casar:
esa fila sigue volviendo. Ver «Residual: lo borrado sin identidad» más abajo (card
`tablero-un-movimiento-borrado-en-el-segundo-tele-v9qt`).

## Decidido sin consultar

- La clave no es el testigo (no se conserva): es un filtro extra que falla cerrado.
- Categorías del usuario y tipos de cambio quedan fuera (sin clave).
- La categoría del usuario del servidor no apaga la unicidad de las semillas (`LineageTwinKey.backendKeylessByDesign`).
- Lo casado por clave en la misma pasada lo descarta el filtro de «fila viva aquí con la misma clave»; sin red aparte.
- Base: la punta de la rama de la opción B (su PR seguía abierto), rebasada una vez sobre `origin/2.4`.
- Fuera del `toca:`, aprobado por Frank (bot) en la sesión: `YalaTests/CloudSync/MigrationWorkExecutorTests.swift`, solo la expectativa final de `forwardLineage_rowDeletedHereDuringTheWait_doesNotBlock`, que pedía el outbox vacío y ahora pide el tombstone del movimiento borrado (el comportamiento que pidió Jürgen).

## Residual: lo borrado sin identidad (decidido el 25-dic-2026: se queda así, YAL-124)

Activas la nube en el segundo teléfono con el primero callado. Si borraste un movimiento (o un borrador, un favorito, un
comercio o una categoría semilla) que llegó desde el primero ANTES de que le llegara su identificación de la nube, al
terminar de activar vuelve y hay que borrarlo otra vez. No se pierde nada.

**Por qué**

La opción C saca el borrado del servidor cuando el borrado conserva la identidad de la fila (`syncID`). Si la fila se
borró sin ella, el historial de SwiftData solo guarda lo marcado `.preserveValueOnDeletion`, y en esas cinco tablas es
solo `syncID`: no queda la fecha de creación (`createdAt`), el comercio (`merchantCanonical`) ni los campos de la semilla
(`isDefaultSeed`, `iconName`, `colorHex`, `isIncome`), que son la clave de linaje (`LineageTwinKey`). No hay con qué casar.

**Propuesta (sin decidir)**

- **A.** Marcar esos campos con `.preserveValueOnDeletion` en `TransactionItem`, `InboxDraft`, `FavoritePayment`,
  `MerchantMemory` y `Category`, y casar el borrado sin identidad por clave con las mismas reglas de C (única en el
  servidor, única entre los borrados, sin fila viva aquí con esa clave). Solo cubre borrados hechos después de publicar
  esa versión. Hay que medir antes que no cambia el hash del modelo (migración) ni el schema de CloudKit.
- **B.** Dejarlo como residual: el daño es repetir un borrado y la ventana (borrar antes de que llegue la identidad del
  líder) es corta.
