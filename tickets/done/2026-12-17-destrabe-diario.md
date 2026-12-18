---
id: 2026-12-17-destrabe-diario
status: done
priority: medium
area: ci
created: 2026-12-17
updated: 2026-12-17
source: encargo destrabe-diario-2026-12-17 (rutina del destrabe diario de noche)
card: YAL-594
---

# Destrabe diario del 17-dic: el PR de pulido chico de 2.4 vuelve a correr el CI

## Qué cambia para quien usa la app

Nada por sí solo. Deja que entre en 2.4 el pulido chico que ya estaba hecho: el chip de Planificación a la vista, el signo correcto en la hoja de la cuenta, la regla del reloj y el gancho.

## Por PR

| PR | Rojo | Qué se hizo |
|---|---|---|
| Pulido chico de 2.4 (1554) | Falso: `Unit tests (build)` se quedó 15 min sin runner, se canceló y el veredicto de `tests` cayó en «abandoned» (corrida 50133012953) | La rama iba 27 commits detrás de `origin/2.4`, y un rerun reusa el merge viejo. `gh pr update-branch` (merge de la base, sin tocar contenido). Corrida 50210034433, con runner asignado al build de unit; auto-merge activo |
| Live Activity del correo del banco (1560) | — | Ya había entrado en 2.4 al arrancar (02:26 UTC). Nada que hacer |

## Decisiones

Con su porqué, en el Paso 0 del encargo (`encargos/lanzados/2026-12-17-destrabe-diario-2026-12-17.md`).
