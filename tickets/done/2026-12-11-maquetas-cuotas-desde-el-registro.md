---
id: 2026-12-11-maquetas-cuotas-desde-el-registro
status: done
priority: medium
area: planning
created: 2026-12-11
updated: 2026-12-11
source: Encargo «Maquetas: poner las cuotas desde el registro y que la primera cuota se entienda» (11-dic-2026). Card YAL-384 (https://linear.app/yala-pe/issue/YAL-384/maquetas-cuotas-desde-el-registro-y-primera-cuota-mas-clara).
---
# Maquetas: cuotas desde el registro y primera cuota clara

Card: [YAL-384](https://linear.app/yala-pe/issue/YAL-384/maquetas-cuotas-desde-el-registro-y-primera-cuota-mas-clara).

## Qué se entregó

- Artifact visual «hoy vs propuesta» con los cuatro puntos de Jürgen, tres opciones por punto y la recomendada
  marcada, más los casos de borde (débito y efectivo, Bandeja con varios movimientos, editar después, texto grande) y
  un bloque para elegir que se guarda en el artifact. Fuente: `docs/propuestas/2026-12-11-cuotas-desde-el-registro/`.
  Publicado: https://claude.ai/artifact/1ouYeim6YrBjXRog2MPbFH
- Capturas del estado actual en el simulador (Yala Dev, semilla `tarjeta-limite`) dentro de `img/`.
- Ticket de implementación con lo recomendado por defecto:
  `tickets/backlog/2026-12-11-cuotas-desde-el-registro.md`. Jürgen elige; su elección manda sobre el ticket.

## Hallazgo

La entrada «Pagar en cuotas» dentro del formulario de gasto ya estaba decidida (`registro_cuotas: C`, 7-dic) y el lote
P04 no la construyó ni la dejó apuntada como pendiente. El chip que pidió Jürgen cierra ese hueco.

## Sin cambios de código

Ningún fichero de la app cambió: solo docs y tickets.
