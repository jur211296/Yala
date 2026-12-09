---
id: 2026-12-09-movimiento-borrado-relevo-2-4
status: done
priority: low
area: "modo-nube, migración"
created: 2026-12-09
updated: 2026-12-09
card: tablero-un-movimiento-que-borro-en-el-segundo-te-9qh4
source: "Encargo «Nube 2.4: un movimiento borrado en el segundo teléfono ya no reaparece tras activar la nube (opción B)», decisión de Jürgen del 2026-12-09 (t2325u)"
---

# Lote 2.4: lo borrado en el segundo teléfono antes del relevo ya no reaparece (opción B)

## Qué pasaba

Al activar la nube en el segundo teléfono mientras el primero estaba callado, lo que la persona borraba en el segundo
volvía a aparecer al terminar. No se perdía nada: había que repetir el borrado.

## Qué se hizo

La opción B del ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief` (ahí, el detalle): en el relevo,
lo que el líder subió y este teléfono borró, en las tablas de identidad propia y con testigo positivo en el historial,
sale del servidor con su tombstone. Sin testigo no sale nada. Los movimientos siguen fuera (tabla sintética, opción C).

## Decidido sin consultar

- `scheduled_payments` entra con las demás de identidad propia aunque el ticket no la nombraba: su identidad es propia
  (`id` persistido, preservado al borrar).
- Se mira en TODAS las tablas de identidad propia, no solo en las que tienen algo que subir.
- Un historial ilegible o un encolado que falla no paran el relevo.
- Salir del `toca:` en `CloudSyncEngine.swift`: aprobado por Jürgen (opción A).
- La cobertura va a `cloud-migration-journal-runner` y `cloud-sync-capture`, que son las áreas de los dos ficheros tocados.
