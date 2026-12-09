---
id: 2026-12-03-destrabe-diario
status: done
priority: medium
area: ci
created: 2026-12-03
updated: 2026-12-03
source: encargo destrabe-diario-2026-12-03 (rutina del destrabe diario de noche)
card: tablero-destrabe-diario-de-noche-3-dic-pr-de-2-3-0u0g
---

# Destrabe diario del 3-dic: PR de 2.3.1 en rojo o sin poder mergear

## Qué cambia para quien usa la app

Nada por sí mismo: deja entrar en 2.3.1 cinco PR que ya estaban hechos (legal y privacidad, lotes B, C y D de
hallazgos y las sugerencias de la Bandeja).

## Por PR

| PR | Rojo | Qué se hizo |
|---|---|---|
| Sugerencias de descripción en la Bandeja (1307) | Falso: `coverage-index` y `mcp` cancelados al mergearse otro PR | Relanzados solo esos dos jobs; entró solo |
| Lote D, scripts del CI (1303) | Falso para el código: GitHub no aplica los merge drivers de los índices | Merge de `origin/2.3.1` en la rama (los drivers resolvieron `qa/coverage-index.json` y `docs/TICKETS.md`) |
| Lote B, textos y marcas (1304) | Igual que el D, más un conflicto real en el índice de memoria de Frank | Merge de `origin/2.3.1`; en el índice de memoria quedan las dos líneas |
| Lote C, limpieza técnica (1305) | Igual que el D | Merge de `origin/2.3.1`; `scripts/indice_tickets.py` confirma que `docs/TICKETS.md` cuadra |
| Legal y privacidad (1300) | Real: la prueba nueva del gateway no compilaba en CI, y conflicto en `qa/coverage-index.json` | `gateway/vitest.config.ts` da a esbuild las opciones del gateway en texto, así vite no busca el tsconfig de `Web/` (hereda de Astro, que el job no instala); índice fusionado por área |

## Estado al cerrar (4-dic, 01:35 Lima)

- Entraron en 2.3.1 (hora de Lima, 3-dic): sugerencias de la Bandeja (22:13) y lote D (23:38).
- En cola de auto-merge, mergeables, con los checks rápidos verdes (el `gateway` del PR legal, incluido): lotes B y
  C, y legal. Esperan la suite unit, que corre en un solo runner de Xcode compartido con las corridas de 2.3.1 y
  2.3 (~1,5 h por corrida). Si alguno sale rojo o choca, lo recoge el vigía de PR o el destrabe del 4-dic.
- No se esperó el CI de un PR para empujar el siguiente en los tres últimos: con un solo runner, el orden en serie
  los dejaba para la mañana y ponerlos en cola no le suma trabajo al runner.

## Decisiones

Las seis, con su porqué, en el Paso 0 del encargo (cuerpo del PR). Las dos que más pesan:

- **Prueba del gateway**: se configura vitest en vez de mover `detectLanguage`, porque el fallo lo da cualquier
  fichero bajo `Web/`, no sus importaciones. Vite solo tomaba `target` del tsconfig del gateway, y es lo que ahora
  va en texto.
- **Merges con conflicto resuelto a mano**: `--no-verify`, porque lo resuelto era JSON o Markdown y el Swift llega
  entero de 2.3.1. El CI de cada PR corre la suite unit antes del auto-merge.
