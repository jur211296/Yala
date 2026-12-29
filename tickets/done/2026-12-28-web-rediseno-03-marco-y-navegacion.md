---
id: 2026-12-28-web-rediseno-03-marco-y-navegacion
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 3 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-803.
---
# App web: el marco y la navegación

**Qué cambia para quien usa la web.** En la computadora, la barra lateral trae Registrar arriba, las cuentas con su saldo y, al pie, Yala IA con la Gota. En una ventana mediana la barra se queda en íconos. En el celular hay cinco pestañas (Panel, Registros, Planes, Grupos y Más) y un «+» para registrar; arriba van la Gota, el ojo y la Bandeja.

## Qué quedó hecho

- **Más de 1.120 px:** barra completa de 252 px. Las secciones y las cuentas corren por dentro; Yala IA y Ajustes quedan fijos. Las cuentas archivadas no salen.
- **De 761 a 1.120:** 76 px, en íconos. El nombre sale al pasar el mouse y lo leen los lectores de pantalla.
- **Hasta 760:** «Más» reúne Bandeja, Estadísticas, Reportes, Yala IA, Buscar y Ajustes.
- Contenido de hasta 1.240 px, centrado. El Panel abre con su cifra, sin título.
- El ojo tapa también los saldos de la barra. Con la Gota oculta, Yala IA lleva su ícono.

## Para las piezas que siguen

- **Qué va en cada barra:** `SIDE`, `TABS`, `TABS_SOLO` y `MAS`, en `navegacion.ts`.
- **«Registrar» ya está siempre a la vista:** `Panel` (4) y `Registros` (5) conservan una propiedad `accion` que nadie usa. Quítala al tocarlos.
- **Panel (4):** las cuentas ya están en la barra por encima de 1.120 px; la maqueta deja la tira de cuentas solo por debajo.
- **Bandeja (6):** se abre encima, como antes. Al pasarla a pantalla propia, revisa `bandejaEncima` en `Shell.tsx`.
- **Clases que salieron de `app.css`:** `.add`, `.acts`, `.tgrid` y `.tile.wide`. La acción de una pantalla es `.btn-p`.
- **Yala IA (13):** la fila de arriba del celular no enseña la Gota en esa pantalla: la pone el chat.
- **Medidas fijas:** la cabecera de escritorio sigue en 68 px; de ahí salen los `top: 84px` de los paneles fijos y el `68px` de Reportes.
- **Arnés en la Mini:** Node 26 ya no acepta `--experimental-transform-types`. `~/Claude/entregas/Yala--web-rediseno-03-marco-y-navegacion/arnes/levantar.sh <dist> <puerto>` lo levanta con `vite-node` (pide `WT`); `marco.mjs` y `clics.mjs` repiten los casos de esta pieza.

## Comprobado

Con el arnés local: Panel, Registros y Más, antes y después, en claro y oscuro a 1440, 900 y 390 px, y las otras diez pantallas en claro a los tres anchos. Ninguna se corre a los lados. También ocho idiomas a 1440, 390 y 360 px sin nombres cortados, la Gota oculta, los montos ocultos, una cuenta «solo Grupos», Liquid Glass, 320 y 1920 px y una ventana de 390 px de alto. Con 18 cuentas y saldos de siete cifras, un nombre largo de cuenta se recorta con puntos suspensivos. Se probaron en el navegador Registrar, el «+», la tecla N, Buscar, Bandeja, Planes, la Gota, Ajustes y una cuenta de la barra. No se probó contra staging ni se desplegó.
