---
id: 2026-12-30-pagos-web-proximos-usa-reloj-real
status: done
area: scheduled-payments
priority: medium
created: 2026-12-30
updated: 2026-12-30
source: gate de YAL-853
---

# La prueba de «Por pagar» de la web falla desde el 30-dic-2026

## Qué pasa

`webapp/test/paridad-pagos/fechas.test.ts`, caso «diciembre, sin él; enero, el 29», está en rojo desde el 30-dic-2026, también en
`2.4` sin otros cambios. Es la única de `webapp/` (2726 en verde). El job `webapp` del CI sale rojo en cualquier PR que lo corra.

## Causa

`upcomingPayments` (`shared-core/src/logic/schedule.ts`) llama a `paymentDatesInMonth(p, mo, ctx.tz, ctx.firstWeekday ?? 2)` sin
el quinto argumento, `today`, que entonces sale del reloj real. La prueba fija el 29-dic: al pasar ese día, los dos relojes difieren.

**Para el usuario no cambia nada** (inferido del código): en producción los dos relojes son el mismo.

## Arreglo

Pasar a `paymentDatesInMonth` el «hoy» que ya usa `upcomingPayments`, y buscar otras llamadas sin `today`.

## Cómo se comprueba

`cd webapp && npx vitest run test/paridad-pagos/fechas.test.ts` en verde cualquier día, y las pruebas de `mcp/`, que también usa esa función.

## Resolución (2026-12-30, YAL-872)

La prueba fija ahora su reloj. No se pasó el «hoy» a `paymentDatesInMonth`: con ese cambio cae el golden de `mcp/` («próximos cobros de 30 días»), sacado de la app con el reloj real.
