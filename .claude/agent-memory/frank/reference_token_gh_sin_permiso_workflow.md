---
name: token-gh-sin-permiso-workflow
description: El token de gh de la Mini (1-dic-2026) no tiene el permiso «workflow»: un push que toque .github/workflows/ se rechaza; el Llavero tampoco sirve
metadata:
  type: reference
  indice: entorno
  titulo: "Token de gh sin permiso workflow"
---

El 2026-12-01 en la Mini, `gh auth status` daba permisos `gist, read:org, repo`, sin `workflow`. GitHub rechaza
cualquier push que cambie `.github/workflows/*` («refusing to allow an OAuth App to create or update workflow …
without `workflow` scope»). La credencial del Llavero (`osxkeychain`) da «Invalid username or token».

**Cómo aplicar:** antes de empezar un encargo que toque `.github/workflows/`, mira `gh auth status | grep scopes`.
Si falta `workflow`, es un permiso que falta: no se busca otra vía. Lo arregla Jürgen con
`gh auth refresh -h github.com -s workflow` en esa máquina. En nocturno: trabajo commiteado en la rama local +
bundle en `~/Claude/entregas/<sesión>/` + card en «Espera decisión» (`checkpoint_nocturno.py` también empuja y falla igual).
