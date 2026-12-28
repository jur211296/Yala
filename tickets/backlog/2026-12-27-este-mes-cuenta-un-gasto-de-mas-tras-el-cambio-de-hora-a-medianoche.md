---
id: 2026-12-27-este-mes-cuenta-un-gasto-de-mas-tras-el-cambio-de-hora-a-medianoche
status: backlog
priority: low
area: "statistics, periods"
created: 2026-12-27
updated: 2026-12-27
source: "revisor con checklist de YAL-788"
---

# «Este mes» puede contar un gasto de más donde el reloj cambia a medianoche

En países como Chile, el día del cambio de hora empieza a la 01:00. El 6 oct 2026, «Este mes» compara contra el mes anterior
hasta el 6 sep; como ese día empieza a la 01:00, el corte cae el 7 sep a la 01:00 y cuenta un gasto del 7 sep fechado a las
00:00.

- Dónde: `DateAlignmentHelper.alignedPreviousInterval`, al sumar un día al equivalente.
- «Mi mes» ya baja ese corte al inicio del día. No vale hacerlo para todos: con «Este año» el equivalente no es una
  medianoche y se perdería un día entero.
- Sale de leer el código; no se ha reproducido con «Este mes». La prueba de «Mi mes» es `clockChangeAtMidnight`.
