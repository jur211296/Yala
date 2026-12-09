---
id: 2026-12-03-insertar-en-cuenta-grande-reescribe-la-lista-inversa
status: backlog
priority: low
area: performance
created: 2026-12-03
updated: 2026-12-03
source: hallazgo h-1e9ece9850 (cierre de «Nube congelamiento Yala iOS, parte A»), confirmado en el lote C de 2.3.1; card tablero-insertar-un-movimiento-en-una-cuenta-con-gztg
---

# Insertar un movimiento en una cuenta con 20.000 congela la app un cuarto de segundo

## Qué le pasa a quien usa Yala

Con una cuenta de historial muy largo (20.000 movimientos), guardar un movimiento nuevo en ella bloquea la pantalla
unos 0,3 s. Con historiales normales no se nota.

## Medido (3-dic-2026, simulador iPhone 17 Pro, iOS 27.2, Max)

Prueba temporal sobre `CuelguesFixture` (20.000 movimientos en una cuenta, store en disco), cinco altas seguidas:

| Paso | Coste |
|---|---|
| `tx.account = cuenta` (la primera vez) | 2 ms |
| `tx.account = cuenta` (tras cada `save()`) | 0,27 s |
| `context.save()` | 35 ms |

El coste está en que SwiftData reescribe la lista inversa (`Account.transactions`) al asignar la relación; es la misma
trampa que `.claude/rules/swiftdata-cloudkit.md` documenta para el pase de refs colgadas (`DanglerRelationshipBatch`).

## Por qué quedó fuera del lote C

El encargo pedía arreglarlo solo si era chico y seguro, sin tocar dinero ni sincronización. El arreglo cambia cómo se
enlaza el movimiento con su cuenta en todos los caminos de alta, que alimentan saldos y el canal de la nube.

## Siguiente paso

Medir si asignar desde el lado de la lista o evitar que la lista inversa esté materializada antes de la asignación
quita el coste, sin cambiar lo que sube a la nube; con revisor de checklist (dinero y nube).

## Hecho cuando

Guardar un movimiento en una cuenta con 20.000 no bloquea el hilo principal más de 50 ms, con una prueba que lo mida.
