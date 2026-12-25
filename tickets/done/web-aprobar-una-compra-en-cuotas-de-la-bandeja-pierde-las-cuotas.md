---
id: web-aprobar-una-compra-en-cuotas-de-la-bandeja-pierde-las-cuotas
status: done
priority: low
area: "yala-web, bandeja, cuotas"
created: 2026-12-24
updated: 2026-12-24
source: "revisor con checklist de YAL-742"
---

# Aprobar en Yala web una compra en cuotas de la Bandeja la guarda sin cuotas

Con la cuenta en la nube, una compra completa que la conciliación del iPhone mandó a la Bandeja se puede aprobar en Yala web.
Queda como un gasto de una sola vez y el borrador ya no está para corregirlo. Pasaba antes de YAL-742, cuando el iPhone tampoco
las guardaba; ahora en el iPhone entra con sus cuotas.

## Por qué

`webapp/src/worker/escrituraBandeja.ts` crea el registro sin `installment_count`, `installment_annual_rate` ni
`installment_first_due_date`. Las cuotas están en la última línea de `evidence` («cuotas:12:0.349:2026-10-10»).

## Qué haría

Leer esa línea al aprobar un borrador de `bankStatement` a una tarjeta de crédito y mandar los tres campos, como
`escrituraCuotas.ts`. Hay que ver si `web_approve_inbox_draft` los acepta; si no, es una migración.

## Cierre (2026-12-24, YAL-747)

Al aprobar en Yala web, la compra entra con sus cuotas, su interés y su primer pago, y la fila de la Bandeja dice «12 cuotas» en la web
y en el iPhone. `web_approve_inbox_draft` ya aceptaba los tres campos: no hizo falta migración. Funciona cuando se despliegue Yala web.
Pruebas: `webapp/test/detalles-conciliacion-bandeja-24/cuotas-de-la-bandeja.test.ts`.
