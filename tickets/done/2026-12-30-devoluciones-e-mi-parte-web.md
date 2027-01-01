---
id: 2026-12-30-devoluciones-e-mi-parte-web
status: done
priority: high
area: "web"
created: 2026-12-30
updated: 2027-01-01
source: Piezas de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Mostrar «Mi parte» de los gastos con devoluciones en la web

Sesión 14 de 15 de la cadena de devoluciones (YAL-931).

## Qué cambia para quien usa Yala web

- En Registros, el gasto enseña «Mi parte S/ 15.00» y la devolución dice de qué gasto es: «Devolución de gasto • Cena con amigos».
- El detalle del gasto muestra lo que pagaste, lo que te devolvieron y lo que te queda. Al tocar «Te devolvieron» sale la lista de devoluciones.
- El detalle de una devolución lleva a su gasto y permite «Quitar de este gasto»: queda como ingreso en «Reembolsos» y el saldo no cambia.
- Al eliminar un gasto con devoluciones se elige: solo el gasto, o también las devoluciones. «Deshacer» recupera todo, con su unión.
- Al editar varios, avisa qué devoluciones conservan la categoría de su gasto.
- El archivo exportado lleva la columna `refund_id`, igual en el gasto y en sus devoluciones.

## Resolución

- «Mi parte» sale del Worker (`webapp/src/worker/lecturas/uniones.ts`), con el mismo ajuste que Estadísticas. La página no la calcula.
- Las cifras de categorías, presupuestos, Estadísticas y Panel ya contaban «Mi parte» (YAL-922). Se repasaron las lecturas y no hubo que corregir ninguna.
- «Quitar repetidos» no pregunta por las devoluciones, como el iPhone.
- Importar en la web un archivo con `refund_id` no rehace la unión: la columna se ignora.
- Quitar y eliminar con devoluciones no funcionan hasta aplicar `web9_35`. Antes, un gasto se elimina como siempre.
- Pruebas: `webapp/test/devoluciones-e-mi-parte-web/`.
