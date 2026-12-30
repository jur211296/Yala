---
id: 2026-12-30-prueba-web-de-pagos-falla-desde-el-30-de-diciembre
status: backlog
priority: high
area: "web, tests, scheduled-payments"
created: 2026-12-30
updated: 2026-12-30
source: "Encontrado al hacer YAL-858; medido en origin/2.4 sin ese cambio"
toca:
  - shared-core/src/logic/schedule.ts
---
# Una prueba de Pagos de la web falla sola desde el 30 de diciembre

**Qué le pasa a quien usa Yala.** Nada: en producción la hora del servidor es la de verdad. Lo que se rompe es la revisión automática
`webapp`, que sale en rojo en todos los PR que toquen la web.

## Qué pasa

`webapp/test/paridad-pagos/fechas.test.ts`, «PAGO-01 · diciembre, sin él; enero, el 29», pasa hasta el 29 de diciembre y falla desde el 30.
La prueba fija la fecha en el 29, pero `upcomingPayments` (`shared-core/src/logic/schedule.ts`) no le pasa ese día a
`paymentDatesInMonth`, que por defecto toma el reloj real. Con el reloj en el 30, el pago que empieza en enero sale el 29 de diciembre.

## Arreglo

Pasar `today` de `upcomingPayments` a `paymentDatesInMonth`. Mirar también los demás llamadores que no lo pasan, y quitar el valor por
defecto para que no vuelva a pasar.
