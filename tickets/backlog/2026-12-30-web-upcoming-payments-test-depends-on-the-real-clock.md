---
id: 2026-12-30-web-upcoming-payments-test-depends-on-the-real-clock
status: backlog
priority: medium
area: "web, planning"
created: 2026-12-30
updated: 2026-12-30
source: Encargo paridad2-flujo-consulta (YAL-862).
toca:
  - shared-core/src/logic/schedule.ts
---
# La suite de la web falla desde el 30-dic: los próximos pagos miran el reloj de verdad

**Qué pasa.** `webapp/test/paridad-pagos/fechas.test.ts` («diciembre, sin él; enero, el 29») falla desde el 30-dic-2026 en cualquier rama, y con él el job `webapp` de los PR. Medido en el árbol de `ba0b3f588` más este encargo y en el PR 1798. El job no es obligatorio: no frena los merges.

**Causa.** En `shared-core/src/logic/schedule.ts`, la lista de próximos cobros llama a `paymentDatesInMonth` sin pasarle el día (`ctx.today`), y la función usa entonces la fecha de la máquina. Con la app en marcha las dos coinciden, así que nadie ve un dato malo; en una prueba con la fecha fija, no.

**Arreglo.** Pasar `ctx.today` como último argumento.

## Cómo se sabe que está listo

La suite de la web pasa cualquier día, y ninguna llamada a `paymentDatesInMonth` de `shared-core` y `webapp` se queda sin el día.
