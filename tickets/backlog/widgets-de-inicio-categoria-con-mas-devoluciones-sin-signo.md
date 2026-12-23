---
id: widgets-de-inicio-categoria-con-mas-devoluciones-sin-signo
status: backlog
priority: low
area: "widgets, statistics"
created: 2026-12-23
updated: 2026-12-23
source: "encontrado en dinero-1-devoluciones (YAL-729)"
---

# Los widgets de inicio enseñan sin signo una categoría con más devoluciones que gastos

Desde el 23-dic-2026 la app enseña esa categoría en negativo y con 0 % (`BreakdownSide`). Las tartas y rankings de los widgets
de inicio siguen con la magnitud (`WidgetInsightsLogic.netExpenseSlices`): con 100 en Comida y 60 a favor en Viajes, el widget
pinta Viajes 60 y un centro de 160, y la app dice −60 y 40. Los porcentajes no pasan de 100. Visto en el código.

## Hecho cuando

El widget da las mismas cifras que Estadísticas, con el centro, «Otros» y los porcentajes cuadrando.
