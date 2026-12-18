---
id: 2026-12-17-primer-caso-de-la-tanda-ui-no-llega-a-ready
status: backlog
priority: low
area: qa
created: 2026-12-17
updated: 2026-12-17
source: Gate del PR de la Live Activity del correo del banco (YAL-561).
---
# El primer caso de una tanda de interfaz no llega a `uitest_ready`

En el gate del 17-dic, `Avisos24AprobarUITests.test_incompleto_noOfreceAprobar` cayó en las dos tandas de 14 clases
(la segunda con el centinela limpio, 1 runner) con «uitest_ready ausente — el arranque no terminó» tras ~130 s. Era el
primer caso de la tanda las dos veces. Los otros cinco casos de la clase, con el mismo lanzador, pasaron. El mismo caso,
solo, pasó 2 de 2 en 13 s con el mismo binario (`test-without-building`).

Medido: el fallo es del arranque, no de la vista. Inferido: el primer lanzamiento de una tanda larga compite con algo
del arranque del runner (la regla «la primera corrida tras bootear no cuenta» de `.claude/rules/testing.md`, aunque
aquí el simulador ya estaba arrancado en la segunda tanda).

## Qué hacer

1. Reproducir con otra clase como primera de la tanda: si cae la que vaya primero, es del arranque de la tanda.
2. Si es así, el lanzador puede dar más margen al primer arranque, o el gate puede calentar con un caso trivial.
