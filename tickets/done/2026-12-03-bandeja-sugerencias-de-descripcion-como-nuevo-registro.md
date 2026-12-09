---
id: 2026-12-03-bandeja-sugerencias-de-descripcion-como-nuevo-registro
title: "Bandeja: sugerencias de descripción como chips al editar un pendiente, igual que en Nuevo registro"
status: done
priority: medium
area: Bandeja
version: 2.3.1
created: 2026-12-03
cards:
  - tablero-bandeja-mostrar-las-sugerencias-de-descr-0sr2
---

# Bandeja: sugerencias de descripción como chips, igual que en Nuevo registro

Pedido de Jürgen del 3-dic (con una captura de Nuevo registro): al editar un pendiente de la Bandeja, que salgan bajo la
descripción los mismos chips de descripciones anteriores que en Nuevo registro, para llenar más rápido descripción,
categoría y cuenta.

## Qué cambia para quien usa la app

1. **Chips al escribir la descripción de un pendiente.** Mientras escribes, salen debajo hasta cinco descripciones que ya
   usaste, en el mismo orden que en Nuevo registro (primero las que empiezan por lo escrito, luego las más usadas y, a
   igualdad, las más recientes) y solo del mismo lado (gasto o ingreso) que el pendiente. Se ven igual que en Nuevo
   registro: es la misma fila.
2. **Tocar un chip llena el resto.** Pone el texto exacto y, en el acto, la subcategoría y la cuenta: la subcategoría de
   la memoria de comercios o, si no la conoce, la que tienen todos tus registros con ese texto; la cuenta, la de tus
   registros con esa descripción, solo si el pendiente llegó sin cuenta. Lo elegido a mano y la cuenta con la que llegó
   el pendiente (Apple Pay, aviso o correo del banco) no se pisan.
3. **Nuevo registro no cambia**: su fila pasó a un componente compartido, con los mismos identificadores.

## Cómo se hizo

- `Yala/App/Views/Shared/DescriptionSuggestionChipsRow.swift`: la fila de chips, sacada de `NewTransactionView`.
- `Yala/App/Views/Inbox/InboxDescriptionChipsLogic.swift`: qué chips salen y qué subcategoría sugieren tus registros
  (pura; reutiliza `DescriptionSuggestionLogic` y `DescriptionAutofillLogic`).
- `InboxDraftEditSheet`: una sola lectura al abrir (la que ya hacía el lote L09 para la memoria de cuentas) arma los
  chips y el acuerdo por descripción; `pickDescription` aplica la sugerencia del L09 sin esperar los 350 ms.

## Pruebas

- `YalaTests/BandejaSugerenciasChips/BandejaSugerenciasChipsTests`: mismos chips y mismo orden que Nuevo registro, lado
  del pendiente, chip elegido que no vuelve, transferencias y ajustes fuera, subcategoría por acuerdo, regla de cuenta
  del L09, cableado de la fila compartida y medida de rendimiento (1.500 registros).
- `YalaUITests/BandejaSugerenciasChips/BandejaSugerenciasChipsUITests`: escribir «bu» en un pendiente saca los chips y
  tocar uno pone su texto; capturas antes y después, con texto normal y grande.
