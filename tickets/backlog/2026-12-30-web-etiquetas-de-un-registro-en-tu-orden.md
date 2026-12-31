---
id: 2026-12-30-web-etiquetas-de-un-registro-en-tu-orden
status: backlog
priority: low
area: "web, transactions"
created: 2026-12-30
updated: 2026-12-30
source: Visto al hacer YAL-871 (metas y categorías iguales en la app y la web).
toca:
  - webapp/src/worker/lecturas/registros.ts
---
# Las etiquetas de un registro no siguen tu orden en la web

**Qué pasa.** Desde YAL-871 el orden de las etiquetas viaja en la cuenta y la web lo usa en Ajustes › Etiquetas. En la fila y el detalle de un
registro, el iPhone también las pone en ese orden (`TagDisplayResolver`); la web, en el orden en que se guardaron.

**Arreglo.** Ordenarlas con `tagsSortOrderNames`, como `lecturas/catalogos.ts`. Se dejó fuera porque `registros.ts` lo está cambiando el PR 1804.

**Cómo se sabe que está listo.** Con «Viaje, Casa» en Ajustes, un registro con las dos las enseña así en los dos lados.
