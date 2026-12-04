---
name: capturas-del-repo-estan-versionadas
description: capturas/ en la raíz de Yala trae ficheros versionados de otras sesiones (antes.png incluido); nunca rm capturas/* ni sobrescribir sus nombres
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "capturas/ está versionada"
---

El 1-dic-2026 un `rm -f capturas/*` para «limpiar» borró una veintena de capturas versionadas de otras sesiones, y
`capturas/antes.png` y `despues.png` ya existían (de otra sesión). Se restauraron con `git checkout`.

**Why:** un encargo que pide «guarda capturas/antes.png en el worktree» no sabe que ese nombre ya está en git; pisarlo
cambia la evidencia de otro PR.

**How to apply:** antes de escribir ahí, `git ls-files capturas | head`. Las capturas propias van a
`~/Claude/entregas/<sesión>/evidencia/` (la regla de toda sesión) y, si el encargo pide el worktree, en una subcarpeta
con el nombre del encargo; nada de `rm` con comodín ahí.
