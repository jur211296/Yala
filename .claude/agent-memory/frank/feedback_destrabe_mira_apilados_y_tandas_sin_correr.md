---
name: destrabe-mira-apilados-y-tandas-sin-correr
description: En un destrabe de PR rojos por runner, primero mira qué PR contiene a cuál y desconfía de la tanda que nunca corrió; dosificar los relanzamientos no sirve
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Destrabe: apilados y tandas sin correr"
---

En un destrabe con muchos PR rojos por falta de runner macOS: relanza solo el PR grande si contiene a otros
(`git merge-base --is-ancestor <head chico> <head grande>`), no des por falso un rojo cuya tanda nunca llegó a correr, y
relanza todo de una vez, en orden.

**Why:** 2026-12-22, 19 PR. El encargo daba los 19 por falsos; uno ya tenía un rojo real, y la rama donde nació no lo
enseñaba porque esa tanda se había cancelado siempre. Cinco PR iban dentro de otros dos. Perdí ~45 min dosificando con
un script: 39 de 99 jobs habían esperado más de 15 min y corrieron igual.

**How to apply:** al arrancar el destrabe, antes del primer `gh run rerun`. Ver [[rerun-no-recoge-el-arreglo-de-la-base]]
y [[feedback-cola-de-ci-se-ordena-no-se-espera]].

**El contenido puede haber entrado ya (1-ene-2027, #1828).** Chocaba en diez ficheros consigo mismo: #1832, montado encima, lo incluía entero y
entró antes. Resuelto el merge, mide qué queda con `git diff --stat origin/<base>` **antes de compilar**; si solo quedan documentos, rebasa con
`--onto` a eso y comprueba que el árbol es el mismo. Las sesiones de arreglo anteriores habían gastado dos gates en él.
