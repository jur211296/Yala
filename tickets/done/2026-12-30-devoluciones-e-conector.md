---
id: 2026-12-30-devoluciones-e-conector
status: done
priority: high
area: "chat, inbox, gateway, mcp"
created: 2026-12-30
updated: 2027-01-01
source: Piezas de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Leer y registrar devoluciones de gastos desde ChatGPT y Yala IA

Sesión 15 de 15 de la cadena de devoluciones (YAL-932).

## Qué cambia para la persona

- Al preguntar por un gasto con devoluciones, ChatGPT, Claude, Grok y Yala IA dicen el total, lo devuelto y «Mi parte». Una devolución sale como «Devolución de gasto», con su gasto, y no como ingreso.
- «Registra que Ana me yapeó 30 del delivery» deja en la Bandeja un ingreso con ese gasto ya elegido. Nada cambia hasta que la persona lo guarda.
- Si encajan varios gastos, la IA los enseña para elegir y no crea nada. Si no encaja ninguno, lo dice.
- Yala no deduce devoluciones: un ingreso que la persona no nombró como devolución sigue siendo un ingreso normal.

## Resolución

- Las cifras ya contaban «Mi parte» desde YAL-921 y YAL-922. Las pruebas de aquí lo fijan para el conector y para el contexto de Yala IA: S/ 100 con S/ 85 devueltos son S/ 15 de gasto y S/ 0 de ingreso.
- `buscar_movimientos` (`shared-core/src/toolCore.ts`) añade `devoluciones` al gasto y `devolucion_de` a la devolución. Yala web no las recibe: pinta las suyas.
- `apuntar_movimiento` acepta `devolucion_de`, con el id del gasto o palabras (`mcp/src/refundTool.ts`). El gasto viaja por la cola del gateway (`refund_of`) y el iPhone lo deja elegido al crear el borrador.
- Si el mismo yape ya esperaba en la Bandeja, los dos se unen y ese se queda con el gasto, salvo que la persona ya hubiera elegido otro.
- El registro por chat de Yala IA sigue creando un ingreso normal: el plan deja el chat sin esta opción.
- El gasto elegido vive en el dispositivo que recoge el borrador, como en el resto de la Bandeja. En otro dispositivo o en la web, el ingreso pide categoría.
- Hace falta la versión 2.4 de la app. En una anterior, la devolución llega como un ingreso sin categoría.
- Pruebas: `mcp/test/devoluciones-e-conector/`, `gateway/test/connector*.test.ts` y `YalaTests/DevolucionesEConector/`.
