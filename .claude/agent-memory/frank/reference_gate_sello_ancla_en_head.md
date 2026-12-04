---
name: gate-sello-ancla-en-head
description: El sello del gate incluye HEAD, así que una tanda de varios commits obliga a re-sellar entre uno y otro — el disco no cambió, el ancla sí
metadata:
  type: reference
  indice: entorno
  titulo: "El sello del gate ancla en HEAD"
---

**Tras cada commit de una tanda hay que volver a correr `bash qa/scripts/worktree-stamp.sh >
.claude/sessions/tests-passed`, aunque no se haya tocado una línea de código.**

**Why:** el 2026-09-05, con el gate entero en verde y dos commits que hacer, el segundo se bloqueó
con «el codigo cambio desde que paso /gate. Vuelve a correr /gate». No había cambiado nada: la
huella es `HEAD + una línea por fichero que difiere de HEAD`, así que el primer commit —que mueve
HEAD— la invalida por construcción. Está escrito en la cabecera del propio script; sólo hay que
leerlo antes de que muerda.

**How to apply:**

- Un gate cubre **un árbol**, no **un commit**. Repartir ese árbol en varios commits es legítimo y
  el re-sellado entre ellos no se salta nada.
- **Antes de re-sellar, demuestra que el disco no cambió**: `git status --porcelain` tiene que
  traer sólo lo que falta por commitear, y `git show --stat HEAD` no puede nombrar ninguno de esos
  ficheros. Si el commit anterior tocó algo de lo que queda pendiente, el gate sí hay que
  re-correrlo.
- **Lo que SÍ obliga a re-correr el gate entero es mergear la rama principal**, que es lo normal en
  Yala (ADR-008): ahí entra código ajeno a los mismos ficheros. Ese día el merge de `2.1` subió la
  suite de 6046/609 a 6082/618 — números distintos, gate distinto.

**Y en un worktree recién creado `.claude/sessions/` NO existe** (medido el 2026-09-11): el `>` del
sellado falla con «no such file or directory», el sello no se escribe, y el hook tumba el commit con
«no consta que haya pasado el gate» aunque todo estuviera verde. `mkdir -p .claude/sessions` antes del
primer sellado de la sesión.

Relacionado: [[mis-mediciones-fallan-por-el-filtro]] (el caso 12: el PR nace `DIRTY` y el CI ni
arranca, que es el otro efecto de que `2.1` avance mientras trabajas).

**2026-09-23: y un renombrado en el ÍNDICE también la mueve, aunque el disco no cambie** (bug del script, ticket
`the-gate-stamp-hides-the-deleted-side-of-a-staged-rename`). `git diff HEAD --name-only` detecta el rename y solo lista
el lado nuevo, así que sellar con un `git mv` en el índice y luego sacarlo con `git restore --staged` da «el código
cambió». Si el disco no cambió —compruébalo volviendo a poner el rename en el índice: la huella tiene que volver—,
re-sellar es legítimo. Mejor: haz el `git mv` DESPUÉS del commit de código, o no lo toques del índice.

**Reincidí el 2026-10-07** (`advisory-ui-tests-fail-every-retry`): `git mv` de dos tickets a `done/` antes de commitear el
código, y el commit del fix se llevó los dos renombrados. ⇒ **mueve tickets con `mv` plano y entran con `git add -A
tickets` en el commit de docs**; nunca `git mv` mientras quede un commit de código por hacer.
