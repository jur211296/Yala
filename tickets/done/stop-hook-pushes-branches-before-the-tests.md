---
id: stop-hook-pushes-branches-before-the-tests
status: done
priority: medium
area: "tooling, hooks, git"
created: 2026-12-23
updated: 2026-12-24
source: "Lote de pruebas y repo 2.4 (YAL-733), hallazgo h-6c83a2e815"
---

# Al terminar cada turno, el repo sube la rama a GitHub aunque las pruebas no hayan corrido

**Dueño:** Frank. **Necesita:** el sí de Jürgen a uno de los ajustes de abajo.

## Qué lo hace

El segundo hook `Stop` de `.claude/settings.json`, «Pushing unpushed commits...», desde el 24-mar-2026 (`74549a1c5`):

    git log @{u}..HEAD --oneline | grep -q . && git push origin HEAD

Corre al terminar **cada turno**, no al cerrar. Si hay un commit sin subir, sube la rama. No mira si pasó el gate ni si la
rama tiene un PR en auto-merge, y la sesión no se entera: la salida del hook no le llega.

## La prueba (sesión «Arreglo PR 1674 conflicto 1», 23-dic-2026)

En su transcripción, hora de Lima:

| Hora | Qué pasó |
|---|---|
| 02:32:19 | La sesión crea el commit que une `2.4` con la rama del PR. No ordena ningún push |
| 02:32:48 | Termina el turno y corre el hook: `d7d9f0bad..a9bc00cdf  HEAD -> encargo/2026-12-22-abanico-mas-diseno`, 2,5 s |
| 03:06 y 03:31 | El hook vuelve a correr y no sube nada: ya no hay commits pendientes |

En las transcripciones de esta Mini, del 16 al 23-dic, el hook subió 8 veces en 6 sesiones. En las cinco en que se lee el
destino, cuatro crearon la rama en GitHub y una (la de arriba) escribió en una rama con PR abierto.

## Riesgo

Con auto-merge puesto, lo subido puede entrar en la rama de trabajo en cuanto pase el CI, sin las pruebas locales (las de
interfaz solo corren ahí y en la nocturna). El CI sigue frenando lo que no compila o rompe las unitarias.

## Ajustes posibles

1. **Recomendado: no subir si la rama tiene un PR en auto-merge.** El hook lo pregunta con `gh pr view --json
   autoMergeRequest` antes del push y, si lo tiene, avisa en pantalla. Lo demás queda igual: una rama nueva se sigue
   guardando en GitHub, y `/cerrar-total` sube la suya como hoy.
2. Quitar el hook. Es lo más simple, pero una sesión que muere a medias pierde la copia en GitHub, y en el árbol principal
   los commits directos dejan de subirse solos.
3. Dejarlo y que avise de lo que subió (`systemMessage`).

No se cambió nada en el lote: afecta a cómo guardan su trabajo todas las sesiones.

## Cierre (2026-12-24)

Ajuste 1, el recomendado: el hook llama a `qa/scripts/stop-subir-rama.sh`, que no sube una rama con PR en auto-merge y lo dice en
pantalla. Una rama nueva se sigue guardando. Detalle: `tickets/done/revision-nocturna-y-ci.md`.
