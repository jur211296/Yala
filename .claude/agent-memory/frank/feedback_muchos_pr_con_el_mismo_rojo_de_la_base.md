---
name: muchos-pr-con-el-mismo-rojo-de-la-base
description: Cuando muchos PR caen por la misma falla de la base, una rama de integración con sus commits sin reescribir cuesta un CI en vez de uno por PR, y GitHub los marca mergeados; cómo hacerlo con el gate y qué mirar.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Muchos PR, mismo rojo de la base: integración"
---

Con 15 PR de 2.4 en rojo por la misma prueba de la base (17-dic-2026), se armó una rama que mergea las puntas de los 15
(`refs/pull/N/head`) sobre `origin/2.4`, se probó entera en la Max y fue por un PR con su CI normal y `--merge`. Al
entrar, GitHub marca los 15 como MERGED porque sus commits quedan dentro.

**Why:** relanzar 15 CI eran ~35 h de runner con 5 máquinas macOS, la nocturna ocupaba 4, y cada merge volvía a chocar
a los demás. De paso, el revisor con checklist sobre la suma encontró un borrado de datos de iCloud que la revisión del
PR suelto no vio.

**How to apply:**
- Mide primero que los rojos son ajenos (el log de cada tanda); un rojo propio se arregla antes.
- Busca los PR apilados (`git merge-base --is-ancestor`) y mergea en ese orden.
- Un merge con conflicto y Swift no se commitea sin el sello del gate: junta los últimos en un commit con varios padres
  (añadir las puntas a `MERGE_HEAD`), y así se prueba y sella el árbol final una vez.
- Merge commit, nunca squash. Los arreglos del barrido van en el mismo PR; el informe, en otro solo de documentos, que
  no gasta macOS.
- La nocturna no se cancela sin OK de Jürgen. Ver [[feedback-cola-de-ci-se-ordena-no-se-espera]].

**Segunda vez, 24-dic-2026 (cierre de 2.4, 15 PR esperando máquina macOS, sin rojos):**
- Si un PR contenido entra por su cuenta, GitHub puede marcar la integración como `CONFLICTING` aunque `git merge-tree` salga limpio
  (varias bases de merge). Se arregla mergeando la base en la rama, y eso reinicia el CI. Para que no se repita, quita el auto-merge a
  los contenidos (`gh pr merge <n> --disable-auto`) **al abrir la integración**, no después.
- El número de build va dentro de la integración: la build se archiva desde su punta mientras el CI hace cola y se sube al entrar, si
  `git rev-parse origin/<rama>^{tree}` es el mismo. Ahorra un CI de iOS y una hora.
- La espera de fondo no debe salir con una tanda `CANCELLED`: es GitHub sin máquina y el relanzador la repite.
