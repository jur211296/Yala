---
id: 2026-12-01-ci-macos-push-solo-compila-nocturna-4-tandas
status: done
priority: medium
area: "ci"
created: 2026-12-01
updated: 2026-12-01
card: tablero-ci-de-macos-el-push-a-2-3-solo-compila-y-8ble
source: "propuesta de CI de macOS del 1-dic (docs/ci-macos-propuesta/), opciones 1 y 2 elegidas por Jürgen"
---

# CI de macOS: el push a 2.3 solo compila y la nocturna corre 4 tandas de UI a la vez

Medido del 24-nov al 1-dic: el push a 2.3 tras cada merge repetía las tres tandas de unit que el PR
acababa de pasar (5 487 min, un 18 % del macOS de la semana), y la nocturna, con 3 tandas de UI a la
vez, terminó después de las 07:00 en 5 de 9 noches.

## Qué cambia

- **Push a la rama por defecto (hoy 2.3):** solo `build` (compila y guarda la caché). El job `unit`
  no corre; `tests` da el veredicto del build; el aviso a Grok solo sale si el build cae. Decide la
  salida `solo_compila` del job `changes`, que falla cerrado (vacía = corren las tandas).
- **PR y push a `1.0`:** igual que antes.
- **Nocturna:** `max-parallel: 4` en el job `ui`.

## Hecho cuando

PR mergeado a 2.3 con los workflows validados (actionlint y los 31 bancos de `coverage-index`), el
PR propio corriendo build + tres tandas, y el primer push a 2.3 sin tandas, citado en el PR o en la
card de seguimiento.

## Fuera

La medición de una semana después: card «Medir el CI de macOS una semana después de aplicar push
solo compila y nocturna con 4».
