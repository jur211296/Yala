---
id: 2026-12-30-devoluciones-e-buscador-iphone
status: done
priority: high
area: "transactions, search"
created: 2026-12-30
updated: 2026-12-31
source: Pieza 4 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Crear en el iPhone el buscador de gastos para devoluciones

Sesión 6 de 15 de la cadena de devoluciones (YAL-923). La persona aún no lo ve: el botón que lo abre llega en
`devoluciones-e-ingreso-iphone` (sesión 8).

## Cómo funciona

`ElegirGastoView` ocupa toda la pantalla («Elige el gasto»). Enseña todo el historial por mes y día, y arriba hasta 3
gastos de los últimos 30 días de ese monto o más, sin marcar ninguno. Se busca por nombre, nota o monto; también por
categoría, cuenta, necesidad y etiqueta, y con varias palabras a la vez («delivery visa»). Un toque devuelve el gasto a
quien la abrió y la cierra. No guarda nada.

No salen transferencias, ajustes de saldo, gastos de grupo, préstamos con una persona ni devoluciones. La cuota de un
préstamo del banco sí: es un gasto corriente. Lo que se ofrece es lo que acepta `DevolucionesService`.

## Lo que hereda la siguiente sesión

- **Filtros (sesión 7):** sus campos van en `ElegirGastoLogic.Filtros` (`activos` y `admite`) y sus fichas en
  `ElegirGastoView.barraDeFiltros`. `Candidato` lleva el nombre de la cuenta y de la categoría, no su identificador: se
  agrega ahí lo que haga falta. «Ningún gasto coincide» solo ofrece borrar el texto; falta «Quitar los filtros».
- **Abrirla (sesiones 8 y 9):** `.fullScreenCover { ElegirGastoView(ingreso: .init(nombre:importe:divisa:fecha:)) { gasto in … } }`.
  Con el botón puesto, agregar su prueba de interfaz: abrir, buscar, elegir y volver.
- **Por decidir en la sesión 8:** las sugerencias comparan el importe original. Un gasto de S/ 100 con S/ 85 ya devueltos
  se sugiere para un ingreso de S/ 50, aunque solo queden S/ 15. Nada queda elegido, así que no estorba.

## Resolución

Terminado el 2026-12-31. Lógica probada en `YalaTests/DevolucionesEBuscador/`. `RecordRowView` y `RecordsListSearchLogic` se
usan tal cual: Buscar y Registros no cambian.
