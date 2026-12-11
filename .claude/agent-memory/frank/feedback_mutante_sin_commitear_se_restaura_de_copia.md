---
name: mutante-sin-commitear-se-restaura-de-copia
description: Para probar un mutante sobre trabajo aún sin commitear, copia el fichero antes y restaura desde la copia; `git checkout --` devuelve el fichero a la rama y se lleva lo nuevo
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Mutante sin commitear: restaurar de copia"
---

Al comprobar un mutante sobre ficheros que todavía no están en ningún commit, se guarda una copia en el scratchpad y se
restaura desde ella. Nunca `git checkout -- <fichero>`: deja el fichero como en la rama base y borra el trabajo nuevo.

**Why:** el 2026-12-10 (lote 3 de presupuestos con IA) un mutante en `gateway/src/ai/tasks.ts` se «revirtió» con
`git checkout` y se llevó la tarea nueva entera; se notó por un `grep -c` que dio 0 y hubo que reponerla a mano.

**How to apply:** antes de aplicar varios mutantes, `cp` de cada fichero tocado a una carpeta de respaldo; al terminar,
copiar de vuelta y comprobar con un `grep` de una línea propia de cada fichero que el original volvió. Relacionado:
[[gate-tras-el-tope-de-pruebas-ui]].
