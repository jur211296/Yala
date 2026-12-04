---
id: 2026-12-04-indices-generados-sin-choques
status: done
priority: high
area: ci
created: 2026-12-04
updated: 2026-12-04
source: encargo indices-generados-sin-choques-y-al-dia (Jürgen, 4-dic: t2229u y t2230u)
card: tablero-indices-sin-choques-y-siempre-al-dia-tic-0jjw
---

# Índices sin choques y siempre al día

## Qué cambia

Nada para quien usa la app. Para el equipo: dos PR que añaden a la vez un ticket, un área de cobertura y una
nota de memoria ya no chocan en GitHub, así que el vigía de PR deja de empujarles la base y su CI no vuelve a
empezar de cero.

## Qué se hizo

- **Tickets.** `docs/TICKETS.md` queda con reglas y esquema. El índice es `docs/TICKETS-INDEX.md`, generado por
  `scripts/indice_tickets.py` e ignorado por git.
- **Cobertura de QA.** `qa/coverage-index.json` pasa a `qa/coverage/<area>.json` + `qa/coverage/_meta.json`;
  `_meta.counts` se calcula. Cargador común `qa/cobertura.py`, con caída al archivo viejo (2.4, 1.0).
- **Memoria de Frank.** `MEMORY.md` y los subíndices siguen commiteados (Claude Code los carga al arrancar y su
  documentación no dice si antes o después de los hooks), pero solo los escribe `scripts/indice_memoria.py`
  desde `metadata.indice` de cada nota, ordenados. `MEMORY.md` baja de 61,7 KB a 21 KB.
- **Al día solos.** `~/.claude/scripts/indices_al_dia.py`: al abrir sesión, en `/gate`, tras pull, merge,
  checkout o rebase (`.githooks/post-*`) y cada 10 min por launchd en la Mini y la Max; `verificar` compara
  con origin y con la otra máquina.

## Siguiente paso

Quitar los merge drivers cuando 2.4 tenga el formato nuevo: card `tablero-quitar-los-merge-drivers-de-los-indices-t80m`.
