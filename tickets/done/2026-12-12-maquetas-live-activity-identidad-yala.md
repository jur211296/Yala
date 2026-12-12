---
id: 2026-12-12-maquetas-live-activity-identidad-yala
status: done
area: "live-activities, propuestas"
priority: medium
created: 2026-12-12
updated: 2026-12-12
card: YAL-407
source: "pedido de Jürgen del 12-dic (puntos 1, 4 y 6), pieza 3 de 3 del refinamiento de Live Activities"
---

# Maquetas: identidad de Yala en la Live Activity de Apple Pay

## Qué se entregó

Maquetas en `docs/propuestas/live-activity-identidad-yala/index.html` (y como artifact de Claude) con tres
propuestas — A «Sello Yala», **B «Tarjeta índigo» (recomendada)** y C «Cabecera Yala» — cada una con la
pantalla bloqueada en sus cinco estados (todo reconocido, falta cuenta o categoría, sin monto, guardado con
«Deshacer», vencida) en claro y oscuro, y la isla compacta, mínima y expandida. Además: la regla para que el
monto de la isla no se corte, el texto del botón «Completar» (recomendado «Aprobar en Yala»), las etiquetas
(«Falta la cuenta» / «Falta la categoría») y seis decisiones para Jürgen.

El «antes» son capturas del simulador con los ganchos `-uitest-live-demo` (las de pantalla bloqueada del 8-dic, del mismo commit que el código de hoy; la isla no sale en las capturas del simulador).

Artifact: https://claude.ai/artifact/FEx5Te5D7C9n34Cy14yqnU

## Lo que sigue

La implementación queda en `tickets/backlog/2026-12-12-live-activity-identidad-yala.md` y no se encola hasta
que Jürgen elija.

## Saltado o asumido sin preguntar

- Las capturas de la isla de hoy: el simulador no pinta la isla en sus capturas y Device MCP estaba ocupado con el
  iPhone 14; la página usa la descripción de lo que vio Jürgen («S/ 5…») y las capturas de pantalla bloqueada.
- Entregable como página HTML propia (formato de las maquetas de 2.4), no con el tipo «Design» de artifacts.

## Decidido sin consultar

- Recomendada la propuesta B «Tarjeta índigo»; botón «Aprobar en Yala»; sin monto, «Poner el monto en Yala»;
  etiquetas «Falta la cuenta» / «Falta la categoría»; monto compacto sin «S/» y sin decimales desde 1 000.

## Lección

- Las capturas de `xcrun simctl io screenshot` no incluyen la isla dinámica: para fotografiarla hace falta la
  ventana del simulador o un iPhone real.
