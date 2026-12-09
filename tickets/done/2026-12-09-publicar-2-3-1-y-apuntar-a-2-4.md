---
id: 2026-12-09-publicar-2-3-1-y-apuntar-a-2-4
status: done
priority: high
area: "ramas, ci, release"
created: 2026-12-09
updated: 2026-12-09
card: tablero-publicar-yala-2-3-1-pasar-la-rama-2-3-1-rrz3
source: "Jürgen, 2026-12-09, t2326u, punto 5: «ya aprobaron 2.3.1 así que hay que pasar 2.3.1 a main (1.0) y apuntar todo a 2.4 ahora»"
---

# Publicar 2.3.1 en `1.0` y dejar `2.4` como rama de trabajo

Apple aprobó la 2.3.1 (build 5, tag `v2.3.1`). Su rama entra en `1.0`, la oficial (Vercel publica la web desde ella),
y todo lo que apuntaba a `2.3.1` como rama de trabajo pasa a `2.4`. Mismo procedimiento que el cierre de la 2.3 del
4-dic.

## Hecho cuando

- `origin/2.3.1` está dentro de `origin/1.0` (merge commit, sin rebase ni squash) y `origin/1.0` dentro de `origin/2.4`.
- La rama por defecto de GitHub es `2.4`; la nocturna, el avisador y el relanzador apuntan a `2.4`.
- Los rulesets de `1.0`, `2.3.1` y `2.4` siguen exigiendo `tests`, `coverage-index` y `gateway`.
- `ramas-base.conf` dice `Yala 2.4` en la Mini y en la Max, y los dos `~/Yala` están en `2.4`.
- El tag `v2.3.1` no se mueve. La rama `2.3.1` no se borra sin que lo decida Jürgen.

## Fuera

- Despliegues de servidor (gateway, Supabase, CloudKit): los hace Dan; la lista va en el cierre de la sesión.
- GitHub Release de `v2.3.1`: opcional, se propone.

## Resolución (2026-12-09)

| Punto | Estado |
|---|---|
| 2.3.1 en `1.0` | **Hecho.** PR #1412, merge commit sin choques; árbol idéntico a `2.3.1`. Vercel desplegó producción: portada, `/privacy` y `/terms` en es y en en responden 200. |
| CI y docs a `2.4` | **Hecho.** PR #1413: nocturna (push a `2.4`), comentarios de `qa.yml`, avisador y relanzador, `FLUJO-RAMAS-Y-HOTFIX.md`, `CLAUDE.md` (commit directo del árbol principal en `2.4`) y `ci-qa.md`. |
| Rama por defecto | **Hecho.** `2.4`, con `gh api -X PATCH`. El vigilante de la nocturna se disparó con el push a `2.4` y salió en verde. |
| `1.0` en `2.4` | PR #1414, árbol idéntico a `2.4`, en cola de auto-merge. |
| Máquinas | **Hecho.** `ramas-base.conf` de la Max pasó de `2.3.1` a `2.4` (la Mini ya lo tenía); los dos `~/Yala` ya estaban en `2.4`. |
| Rulesets | **Verificado.** `1.0`, `2.3.1` y `2.4` exigían `tests`, `coverage-index` y `gateway`; no se tocaron. |
| Rama `2.3.1` | **Borrada** el 9-dic por decisión de Jürgen (sí, en el chat de la sesión). Su punta es el tag `v2.3.1` (`2f92108bf`). Sale del push de `qa.yml` y de `ci-ramas-test.sh`. Su ruleset (28591626) queda huérfano: se propone borrarlo aparte. |
| App Store | Jürgen liberó 2.3.1 en App Store Connect el 9-dic. |
| GitHub Release | **Hecha** con el sí de Jürgen: «Yala 2.3.1» en el tag `v2.3.1`, con las novedades publicadas en la App Store (es y en). |
