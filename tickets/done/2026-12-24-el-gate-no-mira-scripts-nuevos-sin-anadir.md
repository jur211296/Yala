---
id: 2026-12-24-el-gate-no-mira-scripts-nuevos-sin-anadir
status: done
priority: low
area: ci
created: 2026-12-24
updated: 2026-12-28
source: hallazgo del destrabe diario del 24-dic-2026 (YAL-767)
---

# El gate local no revisa los scripts nuevos que aún no se añadieron a Git

`qa/scripts/bash-variable-pegada.sh` saca su lista de `git ls-files` y `git grep`, que solo ven ficheros versionados. `/gate`
corre antes del commit, así que un `.sh` recién creado pasa en local sin que nadie lo mire y cae después en GitHub.

**Medido el 2026-12-24:** un script nuevo con `«$x»` sale en verde sin añadir y sale `PEGADA` con `git add -N`.
**Inferido:** es lo que le pasó al PR #1700, que dio los 39 pasos verdes en local y cayó en `coverage-index`.

## Arreglo propuesto

Sumar a las dos listas los ficheros sin versionar (`git ls-files --others --exclude-standard`) y un caso en
`bash-variable-pegada-test.sh`. Mirar si otro paso de `gate-ci-checks.sh` usa `git ls-files` con el mismo hueco.

## Resuelto (2026-12-28, lote YAL-789)

Ya estaba resuelto en `2.4` por el commit `761dbe9ef8`, con su caso en el banco. Revisados los demás pasos de
`gate-ci-checks.sh`: ninguno deja fuera ficheros sin versionar.
