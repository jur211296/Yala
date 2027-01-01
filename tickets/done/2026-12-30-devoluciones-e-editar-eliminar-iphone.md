---
id: 2026-12-30-devoluciones-e-editar-eliminar-iphone
status: done
priority: high
area: "records-crud"
created: 2026-12-30
updated: 2027-01-01
source: Pieza 9 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Conservar las devoluciones al editar, eliminar y exportar registros

Sesión 11 de 15 de la cadena de devoluciones (YAL-928).

## Cómo funciona

Eliminar un gasto con devoluciones pregunta: «Eliminar solo el gasto» (sus devoluciones quedan como ingreso en «Reembolsos») o
«Eliminar también las devoluciones». Pregunta igual desde la lista, el detalle, el editor, Buscar y la selección múltiple.
Eliminar una devolución devuelve su monto a «Mi parte». «Deshacer» lo deja todo como estaba.

Al cambiar la categoría de un gasto en la edición múltiple, sus devoluciones la siguen, también al deshacer. Si eliges una
devolución sin su gasto, conserva la categoría y la hoja lo avisa.

El archivo exportado trae una columna más, al final, que une cada gasto con sus devoluciones. Los archivos anteriores se
importan igual que antes.

## Resolución

- Los borrados que no preguntan (eliminar una cuenta, deshacer una importación, un guardado o un pago, vaciar una subcategoría)
  pasan a «Reembolsos» las devoluciones que se quedarían sin su gasto.
- Importar otra vez el mismo archivo no descuenta dos veces: la copia estrena su propia unión.
- Una unión cuyo gasto aún no llegó por la nube se conserva, también al mover registros sin cuenta.
- **La web no exporta ni lee la columna**: una devolución que viaje en un archivo de la web entra suelta.
- Si la app se cierra en los 5 segundos de «Deshacer» tras «Eliminar solo el gasto», el gasto vuelve sin sus devoluciones, que
  quedan en «Reembolsos». El saldo no cambia.
