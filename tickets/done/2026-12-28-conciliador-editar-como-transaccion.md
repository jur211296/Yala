---
id: 2026-12-28-conciliador-editar-como-transaccion
status: done
priority: medium
area: "conciliador, transactions"
created: 2026-12-28
updated: 2026-12-28
source: "Jürgen, prueba de la build 10 de 2.4"
---

# Editar una fila de la conciliación con el diseño habitual

Jürgen, sobre la build 10: la hoja de editar fila «no se parece en nada a nuestras páginas habituales».

## Decisión (Jürgen, 2026-12-28)

La edición en la conciliación usa el mismo diseño y componentes que la edición habitual y la Bandeja. El monto y la fecha del
banco son de solo lectura, salvo en las compras en cuotas completas.

## Resolución

- El nombre va centrado arriba, el monto en grande con su moneda, la categoría como chip, la fecha abajo y «Guardar» ancho.
- En una fila normal, el monto es texto y la fecha lleva un candado. Una línea discreta dice «Monto y fecha, como en el
  banco» y debajo va el texto del banco.
- En una compra en cuotas completa, el total y la fecha se corrigen ahí mismo, con «Cuota N de M» y lo que cobró el banco.
- Guardar hace lo mismo que antes: cambia el borrador sin insertarlo y marca la fila si tiene categoría.
- Sin textos nuevos.

Pruebas: `YalaTests/ConciliadorEditarFila/`, `YalaUITests/ConciliadorEditarFila/` y `YalaUITests/ConciliacionCuotas/`.
