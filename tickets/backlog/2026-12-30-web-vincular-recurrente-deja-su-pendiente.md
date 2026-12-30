---
id: 2026-12-30-web-vincular-recurrente-deja-su-pendiente
status: backlog
priority: medium
area: "web, scheduled-payments"
created: 2026-12-30
updated: 2026-12-30
source: Encontrado al hacer YAL-851; el código es de YAL-850.
toca:
  - webapp/src/worker/recurrente.ts
  - webapp/test/paridad2-registros-acciones/recurrente.test.ts
---
# Web: unir un registro a un pago que ya existe deja su pendiente en la Bandeja

**Qué le pasa a la persona.** En un registro, «Hacer recurrente» ofrece unirlo a un pago parecido. El registro queda unido y la fecha
avanza, pero el pendiente de esa fecha sigue en la Bandeja. Si lo guarda, el gasto queda dos veces.

**Causa, medida.** `retirarPendientes` (`webapp/src/worker/recurrente.ts`) llama a `web_discard_linked_draft` con `p_payment: null`. La base lo
rechaza con `yala_bad_request` si el pago sigue vivo (`web_inbox_move_payment`, web9_01). El error se ignora y no se ve. La prueba de la web
pasa porque su nube falsa acepta cualquier llamada. Lo fija `webapp/test/paridad2-pagos-metas/sql/casos.sql`, apartado 4.

**Arreglo.** Mandar el pago como quedó, sin cambios: `movimientoDePago({ ...pago, ...cambio }, {})`, como `descartar` en
`webapp/src/worker/escrituraPagos.ts`.

## Cómo se sabe que está listo

Unir un registro a un pago con su pendiente en la Bandeja lo descarta, con una prueba cuya nube falsa rechace `p_payment: null`.
