---
id: widgets-recorte-gastos-y-saldo
status: done
priority: medium
area: widgets
created: 2026-12-22
updated: 2026-12-22
card: YAL-692
source: "encargo 2026-12-22-widgets-recorte-gastos-y-saldo (nació de la auditoría de widgets, YAL-680)"
---

# Widget «Gastos»: suma lo que entró y el neto

«Entradas y salidas» repetía lo que ya dicen otros widgets, y en grande no se leía. Lo útil pasa a Gastos.

## Qué cambió

- **Gastos mediano** tiene una línea abajo con «Entró» y «Neto» del mismo período. En «Solo gastos» no sale.
- Esa línea ocupa el sitio de «En setiembre a esta fecha: S/ 7,915». El porcentaje contra el mes pasado y su curva punteada
  siguen; en «Solo gastos», el texto también.
- Con «Mostrar proyectado» y los datos de otro día, sale «Actualizado ayer» y no la cifra estimada: las dos no caben en un
  iPhone SE. El tramo punteado sigue.
- **Gastos pequeño** queda como estaba: la línea no cabe con buena lectura.
- **Entradas y salidas** ya no sale en la página de Yala de la galería de inicio, en ninguno de sus tamaños. iOS lo deja en
  «Otro», al final (opción A de Jürgen). El que ya está puesto sigue al día: no se borra su código.
- La pantalla bloqueada no cambia: los mismos cuatro widgets. Saldo tampoco cambia.

## Cómo se comprobó

`YalaTests/WidgetGastosYSaldo/` (el neto contra el Flujo de caja de la app) y el banco `qa/widget-render/` (claro, oscuro,
tintado, iPhone SE, «Solo gastos», montos largos, alemán y datos de ayer). El ojo cerrado se
pintó con el código de su PR (card YAL-688) encima: «Entró» y «Neto» se tapan en cuanto ese PR esté en la rama.
