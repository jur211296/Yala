---
id: 2026-12-16-web-app-pagos-calendario-y-detalle
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-pagos-calendario-y-detalle (lote 8 de 23 de la auditoría de Yala web contra la app, YAL-535)
---
# Yala web: calendario, detalle e historial de Pagos planificados

Octavo de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. La web enseñaba 30 días hacia
delante y nada más: ni un mes entero, ni lo ya pagado, ni qué trae cada pago.

## Paso 0

Sesión nocturna: las decisiones se contestan solas con el default sensato.

- **Dos lecturas nuevas y la vieja intacta.** `/api/pagos/mes?mes=AAAA-MM` (el mes: cada fecha con su estado, los totales por
  filtro, pausados y terminados, suscripciones) y `/api/pagos/detalle?id=` (un pago). `/api/pagos` sigue igual porque lo leen
  el Panel y los avisos del pie; solo cambia la fecha «Próximo» de las suscripciones (el arreglo).
- **El estado de cada fecha es el de la lista del iPhone** (`ScheduledPaymentListLogic.rowState`): pagado › saltado › pausado ›
  vencido (antes de hoy) › vence hoy › próximo. «Pagado» es la regla de `paid.ts` (las N piezas enlazadas del mes cubren las N
  primeras fechas no saltadas) más el pago de una sola vez ya terminado, como `ScheduledPaymentSummary.rowState`.
- **Totales con la regla de las cápsulas** (`ScheduledPaymentCalendarLogic.monthTotals`): sin ingresos ni saltadas; lo
  pagado cuenta siempre y lo pendiente solo si el pago está activo; «Por pagar» es lo que aún no venció y «Vencido» va
  aparte. «Por cobrar» es lo mismo para los ingresos pendientes (lo pide el encargo; en la app no hay cápsula). Se convierten a
  la divisa principal con la tasa de hoy y los suma el servidor, una vez por filtro: así redondea una sola vez.
- **Filtros: Todos, Recurrentes, Suscripciones e Ingresos.** Los tres primeros son las pestañas de la app (por
  `payment_category`); Ingresos filtra por tipo. Cambian calendario, lista y totales, como en la app.
- **Pausados y terminados van aparte**, en su propia sección y fuera del calendario. Una fecha suya ya pagada en el mes sí sale
  (cuenta en «Pagado», como en la app).
- **Calendario: la marca del día es la de la opción A** (`dayMark`): ! si algo venció, ✓ si todo está pagado; un día con todo
  saltado lleva su marca gris; lo pendiente, un círculo. Leyenda debajo y una tabla equivalente para lectores de pantalla.
- **El mes y el filtro no van en la dirección**: `navegacion.ts` está fuera del `toca:`. El detalle sí (`/pagos/<id>`, ya
  previsto) y se abre en una hoja en todos los anchos.
- **Detalle**: monto (con «Estimado» si es variable), cuenta, categoría, frecuencia, próxima fecha, fecha de fin, próximas 3
  fechas (`upcomingOccurrences`), historial de los últimos 4 meses con el registro que pagó cada fecha
  (`pastOccurrences` + `linkedOccurrences`), fechas saltadas, aviso, nota y los registros enlazados de los últimos 4 meses
  (`fetchLinkedTransactions`). Nota, aviso y «Estimado» se leen aparte: si a la nube le falta una columna, el resto sale.
- **Arreglo de la suscripción**: «Próximo» es la primera fecha desde hoy que no está saltada ni pagada, buscando 24 meses;
  sin ninguna, no se enseña fecha (antes caía en `next_due_date`, que podía ser pasada).
- **Sin logos de comercio**: van a «No encolar todavía».

## Qué NO entra

- Escribir nada: marcar pagado, saltar, pausar o enlazar sigue en el iPhone, y la pantalla lo dice.
- Logos de comercio, línea de tiempo y la vista de préstamo del detalle.

## Qué se hizo

- `/pagos` es ahora el mes: selector de mes, filtros, «Por pagar» del mes con Pagado, Vencido y Por cobrar debajo, el
  calendario con marcas y leyenda (y su tabla para lectores de pantalla), «Vencidos sin pagar» primero, la lista por días,
  Suscripciones, Pausados y Terminados. Tocar un día deja solo sus pagos.
- `/pagos/<id>` abre el detalle en una hoja.
- La «Próxima fecha» del detalle es la de la app (`nextDate(nextDueDate:)`): un vencido sin pagar la mantiene. El «Próximo»
  de las suscripciones nunca es anterior a hoy.
- Paridad en `webapp/test/pagos-calendario.test.ts`: 33 casos con los números de `ScheduledPaymentDateCalculatorTests`,
  `CalendarioOpcionALogicaTests` y `ScheduledPaymentDetailLogicTests`, y «Pagado» contra `paidCharges` en un mes pasado, el
  actual y uno futuro.

## Diferencias con la app que quedan

- El historial del detalle se ancla en el mes de hoy; en la app, en el mes elegido si es anterior.
- Un día con pagos pendientes lleva un círculo (la app no pone marca, pero enseña los logos). Un día todo saltado, un guion.
- pt-PT dice «A pagar» (la app, «Por pagar», igual que el español; `test/idiomas.test.ts` no deja frases iguales).
