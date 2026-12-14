---
id: 2026-12-14-maquetas-bandeja-chip-avisos
status: done
priority: medium
area: inbox
created: 2026-12-14
updated: 2026-12-14
source: Encargo «Maquetas del chip «Avisos» en la Bandeja de Entrada, entre Pendientes y Archivados» (14-dic-2026). Card YAL-430 (https://linear.app/yala-pe/issue/YAL-430/bandeja-chip-avisos-entre-pendientes-y-archivados-maquetas).
---
# Maquetas: chip «Avisos» en la Bandeja

Card: [YAL-430](https://linear.app/yala-pe/issue/YAL-430/bandeja-chip-avisos-entre-pendientes-y-archivados-maquetas).

## Qué se entregó

- Artifact visual con la Bandeja de hoy al lado de tres variantes del chip Avisos (A tarjetas de hoy, B lista compacta
  por día, C agrupada por lo que piden), cada una con la fila de chips y sus contadores, la lista, leído y no leído,
  el estado vacío y qué pasa con «Guardar los N listos» en cada chip. Recomendada: B. Incluye un bloque para elegir que
  se guarda en el artifact. Fuente: `docs/propuestas/2026-12-14-bandeja-chip-avisos/`.
  Publicado: https://claude.ai/artifact/Hf7f7LvEzkVZ74S9J1jBqA
- La regla de clasificación con los 28 tipos de `TipoAviso24`: cuáles pasan a Avisos, cuáles siguen en Pendientes
  (lo que vence) y cuáles nunca se guardan como aviso porque su borrador ya es el pendiente.
- Capturas del estado actual en el simulador (Yala Dev, semilla mínima con `-uitest-avisos24 noLeidos` y `vacio`) en
  `img/`. Sin arnés: bastaron los argumentos de prueba que ya existen. La hoja «Ver los N» no se capturó: los toques
  sintéticos de axe no la abren dentro de la hoja de la Bandeja (dos intentos); se describe con texto.
- Ticket de construcción con la variante recomendada por defecto: `tickets/backlog/2026-12-14-bandeja-chip-avisos.md`,
  card [YAL-431](https://linear.app/yala-pe/issue/YAL-431/bandeja-construir-el-chip-avisos-entre-pendientes-y-archivados-espera).
  Jürgen elige; su elección manda sobre el ticket.

## Hallazgo

`grupoTeToca`, `grupoSolicitud` y `grupoAprobado` existen como tipos, pero ningún emisor los usa: los avisos de grupo
«te toca», «quiere unirse» y «te aprobaron» se mandan sin tipo y el clasificador los guarda como `grupoActividad`
(gris, «Para tu registro»). Anotado en el ticket de construcción.

## Sin cambios de código

Ningún fichero de la app cambió: solo docs y tickets.
