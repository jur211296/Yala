---
id: 2026-12-15-destrabe-diario
status: done
priority: medium
area: ci
created: 2026-12-15
updated: 2026-12-16
source: encargo destrabe-diario-2026-12-15 (rutina del destrabe diario de noche)
card: YAL-479
---

# Destrabe diario del 15-dic: tres PR de 2.4 al día tras la prueba vencida del gateway

## Qué cambia para quien usa la app

Nada por sí solo. Deja que entren en 2.4 tres cambios que ya estaban hechos: la vista grande del aviso de pago automático, la Gota en los íconos de ayuda y guardar un movimiento de la Bandeja como transferencia.

## Por PR

Los tres tenían el mismo rojo falso: `gateway` fallaba en `gateway/test/connector.dedup.test.ts`, una prueba con fecha fija que caducó a los 30 días. La arregló el PR 1500 en `2.4`.

| PR | Rojo | Qué se hizo |
|---|---|---|
| Aviso del pago automático: la vista grande enseña el pago (1499) | Falso | `gh pr update-branch`. Corrida 49731213410, `gateway` en verde, auto-merge activo |
| La Gota en los íconos de ayuda de Panel, Planificación, Reportes y formularios (1497) | Falso | `gh pr update-branch`. Corrida 49731200328, `gateway` en verde, auto-merge activo |
| Bandeja: guardar un movimiento como transferencia entre cuentas (1486) | Falso | `gh pr update-branch`. Corrida 49731185727, `gateway` en verde, auto-merge activo |

Al cerrar, las pruebas unitarias de los tres esperaban runner de macOS, ocupados por la nocturna de `2.4`.

## Decisiones

Con su porqué, en el Paso 0 del encargo (`encargos/lanzados/2026-12-16-destrabe-diario-2026-12-15.md`).
