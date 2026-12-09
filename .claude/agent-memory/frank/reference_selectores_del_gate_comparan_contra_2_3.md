---
name: reference-selectores-del-gate-comparan-contra-2-3
description: En un lote de 2.3.1 o 2.4, interfaz-de-lo-tocado, checklist-elegir y turno_merge comparan por defecto contra origin/2.3 y se llevan todo lo que la rama trae por delante
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Selectores del gate miden contra 2.3"
---

Con la rama de trabajo fuera de `2.3` (2.3.1, 2.4), los selectores del gate miden contra `origin/2.3` por defecto. Medido el 2026-12-03: `checklist-elegir.py` disparó 10 ítems por código de 2.3.1 que no era del lote (con `--base origin/2.3.1`, exit 3), y `turno_merge.py ver` anunció un choque con un PR que no tocaba ningún fichero del lote.

**How to apply:** en lotes de 2.3.1 o 2.4, pasa `--base origin/<rama>` a `interfaz-de-lo-tocado.py` y a `checklist-elegir.py`, y lee el «choca en código» de `turno_merge.py ver` contra tu `git diff --name-only origin/<rama>`. Ver también [[feedback-el-worktree-de-un-lote-2-3-puede-nacer-en-2-2]]: el worktree nació en 2.3 y hubo que `reset --keep origin/2.3.1`.
