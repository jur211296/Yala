---
id: 2026-12-28-web-rediseno-07-presupuestos-y-pagos
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 7 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-807.
---
# App web: Presupuestos y Pagos planificados, con el detalle al costado

**Qué cambia para quien usa la web.** Presupuestos abre con lo que te queda entre todos y una lista con lo que queda en cada uno; el elegido se ve al costado. Pagos planificados muestra lo que falta pagar este mes, la lista con su fecha delante y un calendario compacto. Lo pasado y lo vencido va en ámbar.

## Qué quedó hecho

- **Presupuestos:** la cifra de arriba suma los presupuestos activos solo si se pueden sumar (misma divisa y período, y ninguno cuenta todos los gastos); si no, no aparece. La barra es índigo hasta el límite y ámbar en lo que pasó.
- **Detalle del presupuesto:** cuando se pasó, la Gota ofrece «Ajustar» (abre el formulario) o «Dejar así» (se recuerda en ese navegador). Editar va arriba, en un lápiz; Borrar, al final.
- **Pagos:** a la izquierda, lo vencido sin pagar, lo que viene, suscripciones, pausados y terminados; a la derecha, el calendario, lo pagado y lo saltado. Un pago elegido ocupa el sitio del calendario; al cerrarlo, vuelve. Un día elegido deja en la lista solo lo de ese día.
- **Anchos:** el detalle va al costado desde 1.121 px; más angosto, en su hoja. Pagos tiene dos columnas desde 881 px.
- **Sin nada creado:** la Gota y el botón para crear el primero.
- No cambian los cálculos del servidor ni lo que hace cada acción. Marcar un pago como pagado sigue siendo del iPhone.

## Para las piezas que siguen

- **`presupuestos.css` trae las clases `plan-…`** (columnas, tarjeta de lista) que comparten las dos pantallas.
- **La 14 puede revisar en `app.css`** `.pag-cols`, `.pag-sub`, `.fila.paid` y `.bud…`: estas dos pantallas ya no las usan.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px. Seis idiomas (es, de, fr, pl, ja, pt-PT) a 320, 390, 900, 1121 y 1440 px: ninguna página se corre a los lados ni corta textos fuera de las filas, donde un nombre largo termina en «…». En el navegador: elegir, volver atrás, Ajustar, «Dejar así», cambiar de período, el primer toque de Borrar (sin borrar), abrir y cerrar un pago, elegir un día, filtrar y cambiar de mes. No se probó contra staging ni se desplegó.
