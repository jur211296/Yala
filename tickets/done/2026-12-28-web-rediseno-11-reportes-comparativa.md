---
id: 2026-12-28-web-rediseno-11-reportes-comparativa
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 11 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-811.
---
# App web: Reportes › Comparativa

**Qué cambia para quien usa la web.** Reportes abre con cuatro cifras (ingresos, gastos, lo que te quedó y qué parte guardaste), cada una con su cambio. Debajo, «Qué movió tu gasto» enseña qué categorías subieron y cuáles bajaron, y la Gota lo resume en una frase. La tabla se abre por categoría, necesidad o cuenta, con seis meses en cada fila.

## Qué quedó hecho

- **Cuatro cifras:** el cambio lleva flecha y dice cuánto era antes. Tres llevan seis meses en barras; la de lo guardado no, como en la maqueta.
- **Con qué se compara:** «Con diciembre» o «Con enero de 2026», siempre los mismos días. Con una semana o un rango dice «Con el período anterior».
- **Qué movió tu gasto:** hasta ocho categorías, a los dos lados del cero. **Lo que más cambió:** tres subcategorías.
- **La tabla:** Categoría, Necesidad y Cuenta, con «Abrir todo». «Desglosar» conserva etiqueta, moneda y el orden de los niveles.
- **Tocar una fila** abre Registros con ese período y esa categoría o cuenta (nuevo, está en la maqueta).
- **Colores:** turquesa si entra o mejora, ámbar si un gasto subió. Sale el rosa.
- **El ojo** ahora tapa también los montos de esta pantalla; antes se seguían viendo.
- Los textos nuevos están en los 16 idiomas.

## Cómo salen los seis meses

El servidor manda la historia de cada fila (`historia`), la de los totales (`meses`) y las categorías que movieron el gasto (`categorias`). Son los seis meses de calendario que terminan en el del período: enteros, y el actual hasta hoy. Se leen aparte y no cambian los totales, que siguen siendo los de Estadísticas.

## Para las piezas que siguen

- **Flujo de caja (12):** la pestaña junto a «Comparativa» no está puesta, porque todavía no hay otra a la que ir. En `reportes.css` ya están las tarjetas de cifra (`.rep-kpi`), los botones de elegir (`.rep-chips`) y el cambio con flecha (`.rep-cam`).
- **Repaso final (14):** en el celular la tabla se desliza de lado si los importes pasan del millón o la pantalla mide 320 px. Es a propósito: así no se cortan los nombres.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px. Once idiomas entre 320 y 1440 px con montos de siete cifras y nombres largos: la página no se corre a los lados ni se encima un texto. En el navegador: cambiar de comparación y de niveles, abrir y plegar todo, ir a Registros y a Yala IA, tapar los montos, «Todo el tiempo», una semana y un período sin datos. No se probó contra staging ni se desplegó.
