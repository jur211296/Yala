---
name: antes-de-arreglar-mira-los-pr-vivos
description: Antes de escribir el arreglo de un ticket o de un rojo que frena a varios PR, busca el fichero en los PR abiertos; «sin archivos en común» de turno_merge.py no dice nada si aún no tienes commits
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: Antes de arreglar, mira los PR vivos
---

En el destrabe del 31-dic-2026 escribí el orden de `consolidateDebts` y lo probé entero; al ponerme al día, ese arreglo ya estaba en
2.4 (#1849, copiado de #1844), con otro criterio. Retiré el mío y quedó solo la prueba.

**Why:** un rojo que frena a varios PR lo arregla cada sesión que tropieza con él. `turno_merge.py ver` decía «sin archivos en
común» con #1844, que tocaba el mismo fichero: compara con lo que tu rama lleva commiteado, y aún no llevaba nada.

**How to apply:** antes del primer cambio, mira si algún PR abierto o recién mergeado toca el fichero
(`gh pr diff <n> --name-only`). Si el arreglo ya va en otro, quédate con su criterio y aporta lo que falte (la prueba).
Relacionado: [[cruce-con-pr-vivo-se-apila]].
