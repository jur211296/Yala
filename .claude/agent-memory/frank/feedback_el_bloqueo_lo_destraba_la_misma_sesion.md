---
name: el-bloqueo-lo-destraba-la-misma-sesion
description: Si una subida o un lote para por un rojo ajeno pero arreglable (una prueba del CI), Jürgen prefiere que la misma sesión lo arregle en su propio PR y siga hasta el final, no que se encole otra sesión
metadata:
  type: feedback
  indice: estado-del-trabajo
  titulo: El bloqueo lo destraba la misma sesión
---

Cuando la subida a TestFlight de 2.4 (2) paró el 13-dic porque el job `gateway` del CI estaba rojo y frenaba tres PR de
la app, propuse lanzar una sesión aparte que arreglara la prueba. Jürgen contestó «¿No puedes encargarte de solucionarla
y luego hacer la subida?».

**Why:** encolar otra sesión añade horas de espera y otro arranque, para un arreglo que la sesión ya había diagnosticado.

**How to apply:** si el bloqueo es técnico, se puede arreglar en un PR pequeño propio y Jürgen está en el chat,
ofrécete a hacerlo tú en la misma respuesta en que se lo cuentas. Haz el arreglo en su propio PR contra la base, en un
worktree aparte, no dentro del PR del encargo. Después actualiza las ramas de los PR frenados (`gh pr update-branch`;
un rerun no recoge el arreglo de la base, ver [[el-rerun-no-recoge-el-arreglo-de-la-base]]) y sigue. Relacionada:
[[autonomo-hasta-el-final]].
