---
name: secrets-de-la-max-pisado
description: En los worktrees Secrets.xcconfig es un enlace al del árbol principal; un cp de la plantilla encima lo pisa para todos y la build sale sin Sentry. Comprobar el DSN antes de archivar
metadata:
  type: reference
  titulo: Secrets.xcconfig es un enlace
  indice: entorno
---

En los worktrees, `Secrets.xcconfig` es un enlace a `~/Yala/Secrets.xcconfig`. El 2026-12-16 a las 05:19 una sesión de CI hizo
`cp Secrets.xcconfig.template Secrets.xcconfig` y pisó el de la Max. Nada lo avisó: compila igual y `asc-preflight.sh` no mira
`SENTRY_DSN`. La build 5 de 2.4 estuvo a punto de salir sin avisos de errores.

**Why:** un DSN vacío apaga el SDK a propósito (así corre el CI), así que el fallo es mudo.

**How to apply:** antes de archivar, `cmp Secrets.xcconfig Secrets.xcconfig.template` no debe decir que son iguales; después,
`SENTRY_DSN` del `Info.plist` del `.xcarchive` no debe estar vacío. Para probar con la plantilla, primero `rm` el enlace. El
2026-12-18 se restauró la Max desde la Mini (respaldo del pisado en `~/Claude/entregas/2026-12-18-restaurar-configuracion-max-sentry/respaldo/`
de la Max) y desde entonces `asc-preflight.sh` frena si el DSN llega vacío: si salta, mira primero este fichero.
