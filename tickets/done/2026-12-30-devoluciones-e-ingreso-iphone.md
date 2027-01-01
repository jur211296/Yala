---
id: 2026-12-30-devoluciones-e-ingreso-iphone
status: done
priority: high
area: "transactions"
created: 2026-12-30
updated: 2026-12-31
source: Pieza 6 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Marcar un ingreso del iPhone como devolución de un gasto

Sesión 8 de 15 de la cadena de devoluciones (YAL-925). Es la primera que la persona ve.

## Cómo funciona

Al crear o editar un ingreso, «Categoría» lleva al pie «Devolución de un gasto registrado». Abre «Elige el gasto» y, al
elegirlo, el ingreso dice «Devolución de gasto • Cena con amigos», con la tarjeta del gasto y «Tu parte pasa de S/ 100.00 a
S/ 15.00». Si devuelven de más, avisa y deja guardar. Tocar la tarjeta cambia el gasto; la X lo quita. Nada se une hasta
«Guardar».

El ingreso queda en la cuenta donde llegó, con la categoría del gasto. Si esa categoría cambia, la sigue.

## Resolución

- Un solo guardado para el ingreso y su unión: `DevolucionesService.unir`, que es `enlazar` sin guardar.
- El gasto elegido vive en `NewTransactionViewModel.gastoDevuelto`, aparte de la subcategoría, y viaja en el borrador.
- El botón solo lo enciende el formulario (`SubcategorySelectorSheet.onDevolucion`). La Bandeja es la sesión 9.
- Una devolución no se ofrece como favorita ni recurrente: es de un gasto concreto.
- Pruebas: `YalaTests/DevolucionesEIngreso/` y `YalaUITests/DevolucionesEIngreso/`.
