---
id: 2026-12-16-pr-sin-trabas-cobertura-por-fragmentos
status: done
priority: high
area: qa
created: 2026-12-16
updated: 2026-12-16
source: encargo 2026-12-16-pr-sin-trabas-cobertura-por-fragmentos (cards YAL-523 y YAL-520)
---
# Que los PR dejen de trabarse: cobertura de QA por fragmentos

Cada área guardaba toda su cobertura en una sola línea de `qa/coverage/<area>.json`. Dos PR de la misma área la
editaban a la vez y chocaban siempre. El 16-dic, cinco de los seis PR en conflicto chocaban solo por eso.

## Paso 0

- **El formato es el que ya escribe el vigía de PR.** Esa misma tarde empezó a pasar a fragmentos lo que agregaba cada PR
  en conflicto. El validador acepta sus dos variantes: `coverage` vacío y sin `lastVerified`, con aviso.
- **El freno empieza el 19-dic a las 00:00 (Lima).** Había ocho PR abiertos que editaban su área con la instrucción vieja.
  Ponerlos en rojo los trababa. Los anteriores a esa hora salen como aviso.
- **El freno también corre en local.** Las sesiones cierran sin esperar el CI: si solo avisara allí, el PR quedaría rojo sin
  dueño. En un worktree es error; en el árbol principal, que commitea directo, aviso.
- **No frena** un área nueva, un cambio de `classification`, mover solo la fecha o un glob, ni los PR que publican en `1.0` o
  traen `1.0` de vuelta (`cierre/…`).
- **Las áreas existentes no se reescriben**: la vista de las 259 da la misma huella antes y después.

## Implementación

- `qa/cobertura.py`: suma los fragmentos al área al cargar, y `freno()`. Todos los lectores pasan por ahí: el validador,
  `qa-sync.py`, el selector de pruebas de interfaz y los índices generados. Un glob que ya no existe se retira con
  `quitaCodeGlobs`.
- `qa/validate-coverage.py`: valida cada fragmento y aplica el freno.
- `qa/cobertura-fragmentos/banco.sh`: dos ramas de la misma área se juntan con `git merge` sin conflicto, y editando el área,
  como antes, el segundo choca. Lo corre `qa/cobertura-test.sh`, en el paso 5 de `/gate`.
- En el CI el freno compara el merge que arma GitHub con su primer padre. Trae la base sin contenidos: 2 s, frente a 50 s.
- Instrucciones al día: `CLAUDE.md`, `/cerrar`, `/commit-one`, `/gate`, `/qa`, `/qa-sync`, `qa/README.md`, el hook de push y
  `docs/aprendizajes-tecnicos.md`.

## Los cinco PR

Al empezar esta sesión, el vigía ya los había sacado del conflicto (entre las 19:15 y las 19:35): área igual a la de `2.4` y lo
suyo en un fragmento. Se comprobó que los cinco fragmentos cargan bien, que cada PR mezcla limpio con `2.4` y que los
cinco mezclan limpio entre sí. No se les hizo push: habría reiniciado su CI sin ganar nada.

## Queda

- El banco no corre en el CI, solo en `/gate`: cablearlo pide una línea en `.github/workflows/qa.yml`, que era de otra sesión.
