---
id: 2026-12-28-web-rediseno-14-hojas-y-repaso-final
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 14 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-814.
---
# App web: Nuevo registro, la búsqueda, Importar y el repaso final

**Qué cambia para quien usa la web.** Nuevo registro empieza por el monto y sigue con descripción, fecha, categoría y cuenta, cada una con su nombre. La búsqueda enseña el ícono y el color de cada resultado, y en el celular se cierra con una ✕. Importar termina con la Gota contándote cuántos registros entraron.

## Qué quedó hecho

- **Nuevo registro:** el orden de la maqueta. Lo elegido va en tinte y Gasto, Ingreso o Transferencia en blanco sólido; el único índigo relleno es «Guardar». Siguen la IA, los favoritos, la transferencia con su otra moneda, la calculadora y «Guardar y registrar otro».
- **Búsqueda:** si nada coincide, lo dice la Gota. Ya no ofrece «Ver todos los registros», que abría una lista vacía.
- **Importar y los formularios** (cuenta, presupuesto, meta, pago, cuota, favorito): los seis tamaños de letra y lo elegido en tinte. Sus campos y opciones salían en la letra del navegador, por una línea de estilo que no valía.
- **Fallo corregido:** en ventana ancha, «Editar presupuesto» quedaba debajo de la barra del título, con su nombre y su ✕ tapados. Todas las hojas se pintan ahora encima de la página (`Hoja.tsx`), y conservan el ojo que tapa los montos.
- En «Apuntar con IA» el cursor entra en el texto, no en la ✕.
- Las reglas de la hoja salieron de `app.css` y están en `apuntar.css`. `.resumen`, sin uso desde la pieza 5, se quitó.

## El repaso

Un barrido automático abrió 19 pantallas y 14 hojas en los 16 idiomas, entre 320 y 1440 px: ninguna se corre a los lados y no hay textos cortados ni encimados de 390 px en adelante. Contraste en claro y azul noche. Flujo de caja (pieza 12, PR 1764 sin mergear) se repasó en su rama, sin hallazgos.

Lo que salió en otras pantallas está en `tickets/backlog/2026-12-28-web-repaso-final-detalles.md`.

## Comprobado

Con el arnés local, sin staging: antes y después de las hojas en claro y oscuro a 1440, 900 y 390 px. En el navegador: abrir, tabular, Esc, tocar fuera, volver el foco, una hoja encima de otra, guardar, guardar y seguir, recargar con la hoja abierta, buscar y abrir un registro, importar un CSV con una fila mala. No se probó contra staging ni se desplegó.
