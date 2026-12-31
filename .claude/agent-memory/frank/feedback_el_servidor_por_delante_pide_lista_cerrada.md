---
name: el-servidor-por-delante-pide-lista-cerrada
description: Una sesión que sube el manifest sin tocar la app deja en rojo las paridades del iPhone; la salida es una lista cerrada con caducidad, y se dice en el PR
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: El servidor por delante de la app
---

Cuando un encargo prepara solo la nube («no cambies el modelo del iPhone») y sube `manifest_version`, dos suites de `YalaTests` caen aunque la app esté bien: exigen que el manifest y la app hablen la misma versión. El `toca:` del encargo no las nombra.

**Why:** pasó en YAL-919 (31-dic-2026). Relajar la igualdad habría dejado pasar una columna olvidada; enseñar ya la columna a la app invadía la sesión siguiente.

**How to apply:** lista cerrada de columnas que el servidor ya trae y la app no (`ManifestAheadOfThisBuild`), con una comprobación que falla cuando la app alcanza esa versión y la línea sigue ahí. Se toca fuera del `toca:` solo si ningún PR vivo la toca, y va dicho en el PR y en el contrato para la sesión siguiente. Ver [[una-linea-fuera-del-toca]].
