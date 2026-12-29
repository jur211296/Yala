---
id: 2026-12-28-web-rediseno-04-panel
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 4 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-804.
---
# App web: el Panel en dos columnas

**Qué cambia para quien usa la web.** El Panel abre con una gráfica de lo gastado en el mes contra el mes anterior («S/ 73 menos que en noviembre a esta altura»). A la izquierda va el mes; a la derecha, lo pendiente: la nota de salud, lo que espera en la Bandeja, los próximos pagos y los presupuestos. La columna izquierda ya no queda vacía.

## Qué quedó hecho

- **Más de 1.120 px:** dos columnas, la derecha de 372 px. Si están las tres secciones de la izquierda, la última sigue debajo, a todo el ancho. La columna más corta se queda a la vista al bajar.
- **Hasta 1.120:** una columna y las cuentas en una tira que acaba en «Cuentas ›». Por encima, las cuentas ya están en la barra lateral, y su título «Tus cuentas» abre Cuentas.
- **«Configurar Panel»** manda como antes: qué secciones salen y en qué orden, dentro de cada columna. La hoja dice en qué columna va cada una.
- **Por revisar:** los tres pendientes más recientes; cada fila abre el suyo en la Bandeja.
- **Lo que viene:** cuatro pagos en vez de tres, con su fecha a la izquierda.
- **Presupuestos:** «Quedan» o «Te pasaste por», y lo que se pasó en ámbar, ya no en rosa.
- **Cuenta sin registros:** la Gota saluda y propone crear una cuenta, registrar un gasto o importar.
- Con los montos ocultos se tapan también los números de los ejes del Panel y el importe de las frases.

## Para las piezas que siguen

- **Columnas:** `app/panel/columnas.ts` dice dónde va cada sección. Una sección nueva se añade ahí.
- **Filas dentro de una tarjeta:** `.pt-filas` quita el borde a `.fila` y pone la línea entre ellas. Sirve para Registros (5) y Bandeja (6).
- **Tarjeta con título y enlace:** `Tarjeta`, en `panel/Tarjetas.tsx`.
- **Bandeja (6):** el «✓» para guardar desde el Panel, que dibuja la maqueta, no está: la fila abre el borrador.
- **Estadísticas (10):** `Grafica.tsx` exporta `useAncho`, `useActivo`, `Tabla` y `visibles`; las usa `GraficaGasto.tsx`. Necesidades sigue con «?» en su círculo (`CirculoTrozo`).
- **Una hoja dentro de una columna** necesita la regla `.panel-col:has(.modal)`: la columna fija crea su propia capa.
- **Un mes anterior elegido con las flechas** solo trae la cifra y la comparación, sin línea: Estadísticas agrupa los rangos por meses.
- **«Tus finanzas» en «Configurar Panel»** solo oculta la tira; las cuentas de la barra lateral se quedan.

## Comprobado

Con el arnés local: antes y después, en claro y oscuro, a 1440, 900 y 390 px, y además a 1280, 1121 y 1000. Nada se corta, se superpone ni se corre a los lados; un nombre largo de pago se recorta con puntos suspensivos. También alemán, francés, polaco y japonés, un orden propio, secciones ocultas, «Solo gastos», montos ocultos, la Gota oculta y una cuenta sin registros. Se probaron en el navegador la cifra al tocar la gráfica, la hoja de salud, un pendiente, «Configurar Panel», «Tus cuentas», «Este año» y «Esta semana». No se probó contra staging ni se desplegó.
