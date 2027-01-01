---
id: 2026-12-30-devoluciones-e-mi-parte-iphone
status: done
priority: high
area: "records-crud"
created: 2026-12-30
updated: 2027-01-01
source: Pieza 8 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Mostrar «Mi parte» en los gastos con devoluciones del iPhone

Sesión 10 de 15 de la cadena de devoluciones (YAL-927).

## Cómo funciona

El detalle de un gasto con devoluciones enseña «Mi parte»: lo que pagaste, lo que te devolvieron y lo que te queda. Tocar
«Te devolvieron» abre la lista. Tocar una devolución abre su detalle, con «Quitar de este gasto»: pregunta, la deja como
ingreso en «Reembolsos» y el saldo no cambia.

En las listas, el gasto dice «Mi parte S/ 15.00» donde iba la necesidad, y la devolución, «Devolución de gasto • Cena con
amigos». Un gasto sin devoluciones se ve igual que antes.

En Nuevo registro, la opción «Mi parte» del menú «···» ahora se llama «Calcular mi parte».

## Resolución

- La cifra sale de las mismas reglas que Estadísticas (`BolsaDelGastoLogic`), y la pantalla se entera sola de los cambios
  (`ConUnionDelGasto`).
- Una devolución cuyo gasto aún no llegó por la nube se ve como antes.
- Un gasto de grupo con devoluciones se ve como antes: su «Mi parte» es la del grupo. Su devolución sí dice de qué gasto es.
- «Últimos registros» del Panel no dice «Mi parte»: no estaba en el encargo.
- Pruebas: `YalaTests/DevolucionesEMiParte/` y `YalaUITests/DevolucionesEMiParte/`.
