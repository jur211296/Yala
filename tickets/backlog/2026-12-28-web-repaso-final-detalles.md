---
id: 2026-12-28-web-repaso-final-detalles
status: backlog
priority: low
area: web
created: 2026-12-28
updated: 2026-12-28
source: Encontrado en el repaso final del rediseño de Yala web (pieza 14, YAL-814).
---
# App web: detalles sueltos del repaso final del rediseño

Ninguno impide usar la web. Medidos con el arnés local el 28-dic-2026.

- **Ajustes a 320 px:** el selector tapa su nombre en Decimales, Formato de moneda y Período predeterminado (español, alemán, neerlandés, portugués…), y la moneda preferida se encima con su valor. Desde 390 px se ve bien. `ajustes/ajustes.css`, `.aj-fila`.
- **Barra del celular a 320 px en neerlandés:** cuatro de los cinco nombres salen cortados con «…». `app.css`, `.mt`.
- **Registrar sin categoría:** la lista de categorías dice «Elegir en el iPhone», pero el registro ya se guarda directo en la nube. Debería decir «Sin categoría». `apuntar/SelectorCategoria.tsx` (`t.app.eligeCategoria`).
- **Categoría repetida en Nuevo registro:** al elegir una sugerida, su nombre sale también en el botón que abre la lista. Mismo archivo.
- **Reportes en alemán:** el botón dice «Yala IA fragen» y el resto de la web, «Yala KI». `i18n/areas/reportes.ts` (`preguntale`); revisar los demás idiomas.
- **Grupos y Personas, en claro:** el monto «te deben» sobre la fila elegida tiene contraste 4,44 y el mínimo es 4,5.
- **Botón principal de Planificación:** «Nueva meta» y «Nueva cuenta» van en índigo relleno; «Nuevo presupuesto» y «Nuevo pago», en gris.
- **Hojas que ninguna pieza rediseñó** y siguen con letras fuera de los seis tamaños: Divisas, Conciliar, Dividir boleta, el alta, la hoja de Favoritos, Correo y alertas, y el candado Pro.
