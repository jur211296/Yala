---
id: 2026-12-30-devoluciones-e-filtros-iphone
status: done
priority: high
area: "transactions, search"
created: 2026-12-30
updated: 2026-12-31
source: Pieza 5 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Agregar filtros completos al buscador de gastos en el iPhone

Sesión 7 de 15 de la cadena de devoluciones (YAL-924). La persona aún no lo ve: el botón que abre el buscador llega en
`devoluciones-e-ingreso-iphone` (sesión 8).

## Cómo funciona

Bajo el campo de «Elige el gasto» hay cuatro fichas: Período, Cuenta, Categoría y Monto. Cada una abre su hoja; el botón
de arriba abre todas juntas, con Necesidad, Etiquetas y Moneda. Se aplican al tocar, se suman entre sí y con el texto, y
«Ver 12 gastos» cierra la hoja. Una ficha puesta dice su valor y se quita con su X; «Limpiar todo» quita texto y filtros.
Si nada coincide, se ofrece quitar los filtros o borrar el texto.

- **Período:** hoy, 7 días, 30 días, este año, un mes suelto o dos fechas (vale una sola). Días enteros.
- **Cuenta:** una tarjeta con varias monedas sale una vez y trae los gastos de todas.
- **Categoría:** entera, también lo que no tiene subcategoría, o solo algunas de sus subcategorías.
- **Monto:** rango, mayor, menor y «Cerca de» (10 % por cada lado), sin signo y en una sola moneda: la del ingreso, o la
  que se elija si hay gastos en varias.

Solo se ofrecen opciones que tienen algún gasto. Los filtros son del buscador: nacen vacíos y se van al cerrarlo.

## Lo que hereda la siguiente sesión

- Nada nuevo para abrirla: `ElegirGastoView(ingreso:onElegir:)` sigue igual. Con el botón puesto, su prueba de interfaz
  debe incluir un filtro: «delivery» + octubre + «Cerca de 100».
- «Ocultar X», que Registros sí tiene, quedó fuera: aquí se busca un gasto concreto.

## Resolución

Terminado el 2026-12-31. Lógica probada en `YalaTests/DevolucionesEFiltros/`. `FilterChipView` ganó un relleno opcional,
apagado por defecto; Registros, Panel y Exportar no cambian.
