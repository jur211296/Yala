---
id: 2026-12-09-publicar-2-3-1-y-apuntar-a-2-4
status: backlog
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
- El tag `v2.3.1` no se mueve. La rama `2.3.1` no se borra (lo decide Jürgen).

## Fuera

- Despliegues de servidor (gateway, Supabase, CloudKit): los hace Dan; la lista va en el cierre de la sesión.
- GitHub Release de `v2.3.1`: opcional, se propone.
