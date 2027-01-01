---
name: rebase-pierde-lo-del-merge-intermedio
description: Al rebasar un PR que trae un merge de la base dentro, lo que se arregló a mano en ese merge desaparece sin conflicto; míralo antes con git show --remerge-diff
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: El rebase pierde lo arreglado en un merge intermedio
---

`git rebase` aplana la rama y descarta los commits de merge. Lo que se escribió a mano al resolverlos se va sin avisar y sin conflicto.

**Why:** en el PR 1828 (1-ene-2027) se perdieron así dos colores de los temas de Pro; los cazaron dos pruebas de la web, no git.

**How to apply:** en un encargo de conflicto, `git log --merges origin/<base>..HEAD` y, por cada uno, `git show --remerge-diff <sha>`. Lo que
salga fuera de los bloques de conflicto hay que reponerlo tras el rebase.
