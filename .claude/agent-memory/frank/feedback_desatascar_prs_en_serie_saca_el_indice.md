---
name: desatascar-prs-en-serie-saca-el-indice
description: Poner al día varios PR atascados: índices con drivers en local pero no en GitHub; un solo runner xcode-27, empujar seguidos y a la cola
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Desatascar PRs en serie"
---

Al desatascar siete PR a la vez (19-nov), cada merge en 2.3 volvía a poner en conflicto a los demás por
`docs/TICKETS.md`: todos añaden su fila en la misma línea, arriba del índice. Resolver por unión además
duplicó el encabezado «## Index (N)» una vez.

**Why:** cada nueva puesta al día reinicia el CI del PR (~1 h en `xcode-27`); un índice que choca en cada
vuelta convierte siete horas en catorce.

**How to apply:** en la puesta al día, `git checkout --theirs docs/TICKETS.md` (queda el de 2.3) y las filas
de todos entran en un solo commit al final, cuando sus tickets ya existen en 2.3. El índice de QA
(`qa/coverage-index.json`) no se resuelve por líneas: por área, como JSON (dos áreas nuevas en el mismo
hueco entran las dos; la misma área tocada por los dos lados une sus historias). Los índices de memoria
(`indice_*.md`) se resuelven por unión.

**Desde el 21-nov hay merge drivers** (`indices_merge.py`, ADR-127 de casa) para `docs/TICKETS.md` y
`qa/coverage-index.json`: en local resuelven solos; **GitHub no los tiene**, así que un PR sale DIRTY aunque el
`merge-tree` local salga limpio. Se arregla fusionando la base en la rama y empujando. Si el driver deja una
misma área tocada por los dos lados (dos tramos añadidos al `coverage`), se juntan los tramos contra la base.

**`xcode-27` NO es de GitHub: medido el 3/4-dic, un solo runner** compartido con las corridas de push de la
rama de integración (~1,5 h cada una; las tandas de un PR esperaron 80 min en cola). Encadenar «empuja el
siguiente cuando acabe el anterior» deja cuatro PR para la mañana. Empújalos seguidos y déjalos en cola de
auto-merge: cada PR necesita su corrida igual, el runner no hace más trabajo.

Relacionado: [[merge-corto-que-falta-lo-hace-la-sesion]], [[pr-huerfano-en-cola-se-rebasa]].
