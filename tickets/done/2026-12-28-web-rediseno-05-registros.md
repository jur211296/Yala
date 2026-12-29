---
id: 2026-12-28-web-rediseno-05-registros
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 5 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-805.
---
# App web: Registros por días, en columnas

**Qué cambia para quien usa la web.** Cada día es una tarjeta con sus registros en columnas: nombre, categoría, cuenta, necesidad e importe. Los filtros van en una línea, con Todos, Gastos e Ingresos a un toque. Al elegir un registro, su detalle se abre al costado y se cierra con la ✕.

## Qué quedó hecho

- **Arriba:** Entradas, Salidas y Te queda en tres cifras; a su lado el período, Importar y Exportar (estos dos, en ícono con su nombre al pasar el mouse).
- **Línea de filtros:** buscador, Todos/Gastos/Ingresos, Cuentas, Categorías, Filtros y Lista o Calendario. Hasta 1.360 px, Cuentas y Categorías quedan en ícono; hasta 880 están dentro de «Filtros» y la línea baja debajo del buscador.
- **Detalle:** al costado desde 1.121 px; más angosto, en su hoja, como antes. Ya no se abre uno solo al entrar.
- **Calendario:** barras índigo, ingresos en turquesa y el día elegido en tinte.
- **Sin resultados:** la Gota y «Limpiar».
- No cambian las consultas, los cálculos ni lo que hacen Editar, Eliminar, Importar y Exportar.

## Para las piezas que siguen

- **`registros-filtros.css` y `calendario.css` las usan otras pantallas** (Panel, Estadísticas, Reportes, Importar, el conciliador). En sus hojas de filtros lo elegido ahora va en tinte, no en índigo relleno.
- **`FilaRegistro` con `ancha`** va en columnas; sin ella sigue como tarjeta suelta (Panel, Cuentas, Estadísticas).
- **`.reg-split`, `.resumen` y `.reg-det` siguen en `app.css`**: Registros ya no usa las dos primeras. `.reg-split` la usan Cuotas y Metas (8); `.resumen` se quedó sin uso y la 14 puede quitarla.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px, con la lista, el detalle y el calendario. Seis idiomas a ocho anchos (320 a 1440 px), con importes de siete cifras, nombres largos y cuatro etiquetas: la página no se corre a los lados; a 320 px la línea de filtros se desliza. En el navegador: abrir y cerrar el detalle, los tres tipos, filtrar por categoría, buscar sin resultados, elegir un día, abrir Exportar y la confirmación de Eliminar (sin borrar). No se probó contra staging ni se desplegó.
