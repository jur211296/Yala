---
id: 2026-12-28-web-rediseno-09-grupos-y-personas
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 9 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-809.
---
# App web: Grupos y Personas

**Qué cambia para quien usa la web.** Arriba se ve lo que te deben y lo que debes. Al abrir un grupo, la Gota dice quién debe, cuánto y cuántos pagos faltan, y cada deuda tiene su persona, su monto y sus botones. Si nadie debe nada, dice «Cuentas claras».

## Qué quedó hecho

- **Lista:** una sola tarjeta con el saldo de cada grupo o persona. Desde 1.121 px, lo abierto va al costado; más angosto, se entra a él.
- **Colores:** turquesa lo que te deben, tinta lo que debes. Salen el rosa y el verde.
- **«Recordar»** (nuevo): copia un mensaje con el monto y el grupo. No lo envía.
- **«Marcar todo como pagado»** (nuevo): sale si te deben dos o más y tú no debes. Pregunta y anota un pago por deuda. Si uno falla, los anteriores quedan, lo dice y muestra lo que falta.
- **«Saldar»** sigue en cada deuda, también entre otras dos personas.
- **Gastos:** cada fila dice lo que te deben o debes por ese gasto. El presupuesto pasado va en ámbar.
- **Personas:** el mismo diseño, con la Gota junto a la cifra. «Dividir una boleta» pasa arriba.
- **Vacíos** con la Gota, y la imagen de «Compartir resumen» con los colores nuevos.
- Dieciséis textos nuevos en los 16 idiomas. No cambian los cálculos ni el servidor.

## Para las piezas que siguen

- **Piezas:** `Avatar.tsx` (iniciales, mismo color en toda la sección) y `saldosDeGrupo.ts` (qué dice la Gota, orden y totales).
- **Para el repaso final (14):** en `app.css` ya nadie usa `.ggrid`, `.gcard`, `.gpeople`, `.gp`, `.gbar`, `.g-lados`, `.g-lineas`, `.gsaldado`, `.glista`, `.gsplit`, `.gdet*` ni `.gacts`; tampoco `.per-boleta*` de `dividir-boleta.css` ni `resumenNeto` de `pantallas.ts`, que solo usa su prueba. No se tocaron porque son de otras piezas.
- `grupo-estadisticas.css` no estaba en el `toca:`; es la hoja de `GrupoEstadisticas.tsx`.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px. Seis idiomas entre 320 y 1440 px con montos de siete cifras, nombres largos y tres divisas: nada se sale de su tarjeta. En el navegador: recordar, saldar con el monto puesto, marcar todo con un fallo a la mitad, y volver a la lista con el foco en su fila. No se probó contra staging ni se desplegó.
