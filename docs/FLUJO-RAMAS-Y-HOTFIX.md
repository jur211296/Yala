# Ramas y hotfix

Vigente desde el 22-oct-2026, cuando Apple publicó Yala 2.1 y su rama se cerró en `1.0`. Al día con el cierre de la
2.2 (12-nov-2026), con la apertura de `2.3.1` y `2.4` (2-dic-2026), con el cierre de la 2.3 en `1.0` (4-dic-2026), con el
borrado de `2.4` (6-dic-2026) y su reapertura (7-dic-2026), y con el cierre de la 2.3.1 en `1.0` (9-dic-2026).

## Qué rama es qué

| Rama | Para qué | Cómo entra algo |
|---|---|---|
| `1.0` | La oficial: lo que está en la App Store y lo que publica la web (Vercel, proyecto `yala-app`, yala-app.pe). | Solo por PR con el CI en verde (`tests`, `coverage-index`, `gateway`). Sin push directo, para nadie. |
| `2.4` | La rama de trabajo. Nació el 7-dic de la punta de `2.3.1` (tag `v2.3.1`). Desde el 9-dic es la rama por defecto de GitHub, la de la nocturna y la base de `lanzar-sesion` (`~/.claude/scripts/ramas-base.conf`). Se publica en `1.0`. | PR de cada sesión con base `2.4`; el ruleset exige `tests`, `coverage-index` y `gateway`. |
| `2.3.1` | Publicada: Apple la aprobó y entró en `1.0` el 9-dic-2026. Sigue viva hasta que Jürgen decida borrarla; no recibe lotes nuevos. | Nada nuevo. Un hotfix sale de `1.0` (abajo). |

`2.4` se borró el 6-dic-2026 por decisión de Jürgen (sus 3 commits propios entraron en `2.3.1`, PR #1354) y se reabrió el
7-dic desde la punta de `2.3.1`, con la build 5 de 2.3.1 ya en revisión de Apple.

`2.1`, `2.2` y `2.3` ya no existen. Su historia está entera en `1.0`; `v2.3` está en el commit de la build 16 dentro de 2.3, como `v2.2`. El tag `v2.1` (= `v2.1.0`) está en el merge de 2.1;
`v2.2` está en el commit de la build 9 dentro de 2.2 (el que se subió a la App Store), no en el merge, por orden de
Jürgen del 11-nov.

### Dónde va cada lote

El orden y el `toca:` de cada lote están en `docs/roadmap/2.4/README.md`. Desde el 9-dic-2026 todo lote parte de
`origin/2.4` y abre su PR contra `2.4`:

- **Lotes de 2.4** (graves, más valor, valor medio, infra y pulido): parten de `origin/2.4` y abren el PR contra `2.4`.
- **Lo que quedó de la tabla «2.3.1 · prioridad»** también va a `2.4`: la 2.3.1 está publicada.
- **Nada entra en `1.0`** salvo el cierre de una versión publicada o un hotfix, con el procedimiento de abajo.

`lanzar-sesion` crea el worktree desde la rama de `ramas-base.conf`, que es `2.4` en las dos máquinas desde el 9-dic
(la Mini ya la tenía desde el 7-dic).

### CI de cada rama

`qa.yml` corre en el push a `2.3.1`, `2.4` y `1.0`, y en todo PR, sea cual sea su base. El push a la rama por
defecto (`2.4`) solo compila; el de `2.3.1` y `1.0` corre también las tandas de unit, porque la nocturna solo
cubre la rama por defecto. `2.3.1` sale de esa lista cuando se borre la rama. Cada push guarda la caché de compilación que leen los PR contra esa rama.

Cada rama de integración tiene su ruleset, copia del de `2.3`: «2.3.1 exige tests y coverage-index» y «2.4 exige
tests y coverage-index». Los tres exigen `tests`, `coverage-index` y `gateway`, y el auto-merge espera a esos checks.
`bash qa/scripts/ci-ramas-test.sh --rulesets` comprueba las dos cosas: el push del workflow y los rulesets, que
necesitan `gh` con acceso de admin. El CI corre la misma prueba sin `--rulesets`.

## Al publicar la 2.3 y la 2.3.1

1. **2.3**, hecho el 4-dic-2026: entró en `1.0` por PR, `1.0` se mergeó en `2.3.1` y en `2.4`, y la rama `2.3` se
   borró.
2. **2.3.1**, hecho el 9-dic-2026 (Apple la aprobó; orden de Jürgen): entró en `1.0` por PR, con merge commit y sin
   choques, y `1.0` se mergeó en `2.4`. El tag `v2.3.1` sigue en la punta de `2.3.1` (build 5). La rama `2.3.1` no se
   borró: es decisión de Jürgen.
3. La rama por defecto, `ramas-base.conf`, `nocturna-vigilante.yml` y `avisar-grok-push-principal.yml` pasaron a
   `2.3.1` el 4-dic, al cerrar la 2.3, y a `2.4` el 9-dic, al cerrar la 2.3.1.

## Al publicar una versión

1. PR de la rama de la versión (la próxima, `2.4`) contra `1.0`, y merge con el CI en verde.
2. Tag `vX.Y.Z` anotado en el commit del merge, con el build en el mensaje: `X.Y.Z (build N) — publicada en la App Store`.
3. GitHub Release de ese tag con las «Novedades» de la App Store.
4. La rama de trabajo siguiente nace de la que se acaba de publicar. Pasan a ella la rama por defecto,
   `ramas-base.conf`, los filtros de `qa.yml`, `nocturna-vigilante.yml` y `avisar-grok-push-principal.yml`, y el
   ruleset de las ramas de trabajo.
5. **Antes de borrar la rama vieja, los árboles principales (`~/Yala` en la Mini y en la Max) pasan a la nueva**
   (`git switch 2.N`). `lanzar-sesion` hace `git pull --ff-only` en ese árbol antes de cada sesión: si sigue en una
   rama cuyo remoto ya no existe, el pull falla y rechaza toda sesión de Yala en esa máquina (medido al cerrar la 2.2).
   `ramas-base.conf` se cambia en las dos máquinas: no se sincroniza solo.

## Hotfix sobre lo publicado

Un arreglo que no puede esperar a la próxima versión: un crash de 2.2 en la App Store, o un cambio de la web que tiene
que verse hoy.

1. **Sale de `1.0`:** `git fetch origin && git switch -c hotfix/<slug> origin/1.0`.
2. Arreglo mínimo, `/gate`, y PR contra `1.0`. Si es de la app, sube `MARKETING_VERSION` a `2.2.x` en el mismo PR.
3. Merge con el CI en verde.
4. **Tag `v2.2.x`** en el commit del merge, y su GitHub Release. Un cambio que solo toca `Web/` no lleva tag.
5. **Merge también a `2.3.1` y a `2.4`:** PR de `1.0` contra cada una, o `git merge origin/1.0` en una rama nacida de
   `origin/2.3.1` (u `origin/2.4`). Sin este paso, la versión siguiente vuelve a traer el bug.

La subida del build a TestFlight y a la App Store sigue siendo de Jürgen, desde la Mini o la Max (10-nov).

## La web

Vercel publica en producción solo lo que entra en `1.0`. Un cambio en `Web/` mergeado en `2.3.1` o `2.4` se ve en un deploy
de preview, no en yala-app.pe, hasta que esa versión se publique. Si tiene que verse antes, es un hotfix.

**Un deploy CANCELED no es un error.** El «Ignored Build Step» del proyecto cancela el build cuando `Web/` no cambió
desde el último deploy que salió bien:

```bash
if [ -z "$VERCEL_GIT_PREVIOUS_SHA" ]; then exit 1; fi; git diff --quiet "$VERCEL_GIT_PREVIOUS_SHA" HEAD -- ./
```

Hasta el 22-oct comparaba `HEAD^` con `HEAD`, es decir, solo el último commit de cada push. Entre el 16 y el 21 de
octubre los 21 deploys de producción salieron CANCELED porque ningún merge tocó `Web/`, y la web publicada era ya la
de 2.1. El problema real de aquel paso era otro: un push de varios commits con el cambio de `Web/` en uno que no fuera
el último se habría cancelado sin publicar nada. Para forzar un deploy sin cambios en `Web/`, el paso se cambia un
momento a `exit 1` en Settings → Git, se despliega y se restaura.
