---
name: el-numero-de-migracion-se-mira-otra-vez
description: Con varias sesiones de paridad a la vez, el número webN_NN que da el encargo caduca; se mira en la base y en las ramas abiertas justo antes del gate, y se renombra
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "El número de migración se mira otra vez"
---

El 29-dic-2026 (YAL-852) el encargo pedía `web9_09`: ya estaba en la base al empezar. Pasé a `web9_10` y, tres horas después, otra
sesión lo había usado en el PR #1789. Quedó en `web9_11`.

**Why:** dos ficheros con el mismo número no chocan en git; el choque lo descubre quien aplica el SQL en producción.

**How to apply:** antes del gate, `git fetch` y buscar `web9_` en `origin/2.4` **y** en las ramas de los PR abiertos
(`git ls-tree -r <rama> --name-only webapp/supabase`). Renombrar a mano también dentro de los comentarios, el banco y el encargo.

Y para poner la rama al día sin commit, `git merge --ff-only --autostash` deja una entrada en el stash compartido si hay conflicto, y
`stash drop` está denegado: mejor commitear primero y rebasar.
