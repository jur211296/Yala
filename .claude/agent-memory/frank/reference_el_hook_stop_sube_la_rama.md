---
name: el-hook-stop-sube-la-rama
description: En Yala, terminar un turno con un commit sin subir hace push de la rama (hook Stop del repo); en una rama con PR en auto-merge eso puede mergear antes de tus pruebas
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Terminar el turno sube la rama"
---

El hook `Stop` de `.claude/settings.json` hace `git push origin HEAD` al acabar **cada turno** si hay commits sin subir, y su
salida no llega a la sesión. Medido el 2026-12-23 en la sesión del PR 1674: el push de las 02:32 «que nadie ordenó» era este.

**Why:** en la rama de un PR con auto-merge, lo subido puede entrar en cuanto pase el CI, sin tus pruebas locales.

**How to apply:** si trabajas sobre la rama de un PR abierto, no termines el turno con un commit sin probar: prueba antes de
commitear. Ajuste propuesto, pendiente del sí de Jürgen: `tickets/backlog/stop-hook-pushes-branches-before-the-tests.md`.
