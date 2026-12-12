---
id: 2026-12-11-maquetas-prestamo-como-recurrente
status: done
priority: medium
area: planning
created: 2026-12-11
updated: 2026-12-11
source: Encargo «Maquetas: el préstamo del banco como un pago recurrente más, con su formulario y su pantalla» (11-dic-2026). Card YAL-390 (https://linear.app/yala-pe/issue/YAL-390/maquetas-el-prestamo-como-pago-recurrente-con-formulario-y-pantalla).
---
# Maquetas: el préstamo del banco como pago recurrente

Card: [YAL-390](https://linear.app/yala-pe/issue/YAL-390/maquetas-el-prestamo-como-pago-recurrente-con-formulario-y-pantalla).

## Qué se entregó

- Artifact visual «hoy vs propuesta» con los tres puntos de Jürgen (dónde vive el préstamo en Planificados, cómo se
  marca en el formulario y qué campos aparecen, y su pantalla de detalle), tres opciones por punto con la recomendada
  marcada, los casos de borde (otra moneda, préstamo ya empezado, los ya creados, editar después, Panel y flujo de caja,
  «Solo gastos», texto grande y VoiceOver) y un bloque para elegir que se guarda en el artifact. Fuente:
  `docs/propuestas/2026-12-11-prestamo-como-recurrente/`. Publicado (público): https://claude.ai/artifact/GTgKNZA9Wdjk1EXHpGGhMB
- Capturas del estado actual en el simulador (Yala Dev, semilla `tarjeta-limite`) dentro de `img/`.
- Ticket de implementación con lo recomendado por defecto (1A · 2A · 3A):
  `tickets/backlog/2026-12-11-prestamo-como-recurrente.md`. Jürgen elige; su elección manda sobre el ticket.

## Hallazgos

- Hoy un préstamo sale **dos veces** en Planificados: arriba, en la sección «Préstamos», y otra vez en la lista de
  «Por pagar». Las ventas en cuotas sí se quitan de la lista; los préstamos no.
- Las ventas en cuotas usan el mismo molde de sección arriba de la lista. Si el préstamo pasa a la lista, conviene
  preguntar si las ventas siguen el mismo camino (queda fuera del ticket).
- Nombre: Compartido ya tiene un chip «Préstamo» para préstamos con personas; por eso la tarjeta nueva se llama
  «Préstamo del banco».

## Sin cambios de código

Ningún fichero de la app cambió: solo docs y tickets.
