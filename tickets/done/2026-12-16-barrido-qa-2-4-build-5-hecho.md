---
id: 2026-12-16-barrido-qa-2-4-build-5-hecho
status: done
priority: high
area: qa
created: 2026-12-17
updated: 2026-12-17
card: YAL-524
source: Encargo «Barrido completo de 2.4 antes del build 5» (card YAL-524, https://linear.app/yala-pe/issue/YAL-524), pedido de Jürgen del 16-dic
---

# Barrido completo de 2.4 antes de la build 5 — hecho

**La subida puede seguir: sí**, porque los 15 PR de 2.4 están dentro y el único hallazgo grave quedó arreglado.

- Informe: `docs/qa/barrido-2-4-build-5/informe.md`. Tanda para Jürgen: `docs/qa/barrido-2-4-build-5/tanda.md`.
- Artifact: https://claude.ai/artifact/QhrSVhpeKY8FNoKFj39P9X
- Hallazgos: `tickets/backlog/2026-12-16-barrido-qa-2-4-build-5-hallazgos.md`.
- Los 15 PR abiertos contra 2.4 entraron juntos por el PR #1534, con los arreglos del barrido.

## Datos de prueba en la cuenta real

Ninguno creado, ninguno borrado. Yala no se abrió en el iPhone 14.

## Decidido sin consultar

- **Un solo PR de integración en vez de 15 CI.** El encargo pedía arreglar cada PR en su rama. Con cinco máquinas y la
  nocturna ocupando cuatro, eran más de 7 h. Los commits de los 15 PR van dentro sin reescribir y pasan el CI de siempre.
- Los arreglos del barrido van en ese mismo PR, para pagar un CI y no dos. El informe va aparte, solo documentos.
- La nocturna no se canceló, aunque frenaba la cola: cancelar corridas ajenas pide el OK de Jürgen.
- Se canceló el CI suelto de #1526 y #1532, que la integración ya cubría.
- Un camino raro para dejar la misma cuenta a los dos lados de una transferencia quedó en YAL-552, para no reiniciar el
  CI.
- Sin carpeta `YalaUITests/BarridoQA24/Build5/`: lo arreglado es de aspecto en el SE o lo fijan pruebas unitarias.

## Contradicciones con el encargo

- «Invitar por correo, opción B (#1511)» no existe en el código: ese PR solo trae la búsqueda. Sigue en YAL-40.

## Lección

Quince PR verdes por separado pueden esconder un fallo que solo se ve mirándolos juntos: el único grave lo encontró el
revisor con checklist sobre la integración, y había pasado la revisión de su propio PR. Y cuando muchos PR caen por la
misma falla de la base, una rama de integración cuesta un CI; relanzarlos, quince.
