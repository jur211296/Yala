---
id: 2026-12-28-web-rediseno-01-base
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 1 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-801.
---
# App web: la base visual del rediseño

**Qué cambia para quien usa la web.** El fondo es gris plano en claro y azul noche en oscuro, con tarjetas de borde fino. Las cifras usan la letra del sistema (Inter donde no hay SF), con la moneda y los decimales chicos. Las cuentas del Panel son tarjetas blancas con su color en el ícono. El índigo relleno queda para los botones de acción; la sección elegida va en tinte suave y la pestaña elegida, en blanco sólido.

## Qué quedó hecho

- `styles.css`: los colores de la maqueta en claro y azul noche, y los tokens nuevos `--suave`, `--tinte`, `--sel`, `--fill-h`, `--aviso`, `--amb`, `--ambt`, `--inb` y `--ant`. Inter se sirve desde `fonts/`; Nunito salió.
- `app.css`: seis tamaños de letra (13, 15, 17, 22, 28 y 44), un solo juego de botones (`.btn-p`, `.btn-s`, `.btn-xs`, `.danger`, `.add`, `.more`), pestañas en bandeja (`.psegs`) y la cifra (`.monto`).
- `Monto` acepta `tam="grande"` (28) y `tam="media"` (22), además de `"hero"` (44).
- La tarjeta de perfil de Ajustes es de un solo color.
- `test/base-visual.test.ts` compara los colores con `yala.css` y frena un degradado, un tamaño fuera de los seis o un índigo relleno en algo elegido.

## Para las piezas que siguen

- **Nombres.** El `--acct` de la maqueta es aquí `--acc` (letras, íconos y aros) y su `--acc` es `--fill` (relleno). `--mal` es `--bad`, `--borde` es `--card-borde`, `--linea` es `--line` y `--hojab` es `--sheet`.
- **`--round`** es la letra normal. Quítalo de la hoja de tu área cuando la toques (`reportes.css`, `personas.css`, `sankey.css`, `estadisticas.css`, `tendencias.css`).
- **Tamaños.** Las hojas de cada área conservan los suyos: la prueba solo cuida `styles.css` y `app.css`.
- **Índigo relleno en lo elegido.** Queda en Cuotas (8), Grupos (9), Estadísticas (10), los filtros de Registros (5) y la fecha de Nuevo registro (14).
- **Degradados.** Quedan los íconos de Yala IA (`insights-ia.css`, pieza 4; `chat-ia.css`, pieza 13) y la muestra «Del tema» de `Configurar.tsx` (2 o 13).
- **Ámbar para un presupuesto pasado (7).** La barra toma el color de `colorBarra` en `pantallas.ts` y el texto, de `.bud-r.over` y `.bud-st.st-excedido` en `app.css`. Ninguno de los dos archivos está en la lista de la pieza 7: hay que añadirlos.
- **Barra del celular.** Es sólida, no de vidrio como en la maqueta: Jürgen ya había pedido que no deje ver el contenido detrás. La pieza 3 la rehace.

## Sin decidir

El tema opcional «Liquid Glass» conserva su degradado de fondo. Quitarlo o no lo decide Jürgen.

## Comprobado

Capturas de antes y después de doce pantallas en claro y oscuro a 1440, 900 y 390 px con el arnés local: ninguna se corre a los lados. Además, las hojas, la entrada, Inter forzada, alemán a 390 px y Liquid Glass. El contraste de los textos sobre fondo y tarjeta pasa de 4,5. No se probó contra staging ni se desplegó.
