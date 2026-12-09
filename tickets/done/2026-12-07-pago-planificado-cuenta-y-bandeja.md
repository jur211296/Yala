---
id: 2026-12-07-pago-planificado-cuenta-y-bandeja
status: done
priority: high
area: "scheduled-payments, inbox"
created: 2026-12-07
updated: 2026-12-07
card: tablero-asistente-de-pago-planificado-preguntar-ough
source: "Jürgen, 7-dic-2026 (14:46 y 14:54 Lima); cards tablero-asistente-de-pago-planificado-preguntar-ough y tablero-un-pago-planificado-que-empieza-hoy-no-a-ba98"
---

# Pago planificado: la cuenta y su moneda en el asistente, y el pago de hoy en la Bandeja al instante

Dos cosas que Jürgen vio en TestFlight de 2.3.1:

1. **El asistente pedía el monto siempre en la moneda de la última cuenta usada.** La cuenta iba escondida al final, en
   «¿Algo más?»: quien paga desde una cuenta en dólares escribía el monto en soles sin darse cuenta.
2. **Un pago que empieza hoy no aparecía en la Bandeja** hasta cerrar la app del todo y volver a abrirla.

## Hecho cuando

- El asistente pregunta «¿De qué cuenta sale?» justo antes del monto, con la cuenta que propone el formulario ya
  marcada; una tarjeta con varias monedas cambia de moneda en ese mismo paso; el monto se escribe y se guarda en esa
  moneda; «¿Algo más?» ya no pregunta la cuenta y el resumen dice cuenta y moneda.
- Lo compartido sigue igual y no contradice a la cuenta: el reparto llega marcado con la moneda de la cuenta.
- Guardar, editar o activar un pago con fecha de hoy o ya vencida lo deja en la Bandeja en el acto, desde el asistente,
  el formulario, la lista o el guiado de Yala IA, y sin borradores gemelos.

## Causa de la Bandeja (medida)

Los borradores de los pagos que vencen solo los crea `ScheduledPaymentDraftService.processDuePayments`, y solo lo
llamaban el arranque (`AppBootstrapper`) y la vuelta de segundo plano (`ForegroundResume`). Guardar un pago no lo
llamaba, e `InboxViewModel.loadData` solo lee los borradores que ya existen: por eso el de hoy aparecía al relanzar.

## Resolución (2026-12-07)

- Paso nuevo `AsistentePagoPlanificadoLogica.Paso.cuenta` y `AsistentePasoCuenta` (las tarjetas de
  `AccountCardLogic.cards`, la misma regla del formulario). La moneda del monto sale de `Logica.monedaDelMonto`, la misma
  con la que guarda `AsistentePagoPlanificadoCreador`.
- `ScheduledPaymentEditorViewModel.savePayment` y `ScheduledPaymentsViewModel.setPaused` (reanudar) llaman a
  `processDuePayments` si el pago está activo y vence hoy o antes (`llevarALaBandejaSiVence`). Es el mismo camino del
  arranque, idempotente: el proceso del arranque después no crea otro borrador.
- **Al guardar, una vuelta del main actor después** (`bandejaTrasGuardar`). El gate lo cazó dentro de `savePayment`:
  «Hacer recurrente» (del registro, de la Bandeja, de un gasto de grupo) crea el pago con la fecha del registro y su
  `onSaved` lo vincula como primer pago (`linkAsFirstPayment`) en la misma vuelta. Con el paso a la Bandeja dentro del
  guardado, el pago aún vencía hoy y dejaba el gemelo del registro pendiente (`RecurrenteDesdeRegistroUITests` y
  `ReusarRegistroGruposUITests` en rojo). Reanudar no vincula nada y sigue en el acto. Pin:
  `PagoDeHoyALaBandejaTests.hacerRecurrenteNoDejaGemelo` (con el gancho síncrono, rojo).
- Pruebas: `YalaTests/PagoPlanificadoCuentaYBandeja/` (orden con y sin grupos, moneda que sigue a la cuenta, pago
  guardado en USD, borrador al crear, editar, activar, reanudar y por el guiado de Yala IA, sin gemelos) y
  `YalaUITests/PagoPlanificadoCuentaYBandeja/` (flujo completo con una tarjeta en dos monedas; pago de hoy en la Bandeja
  sin relanzar). Mutantes: guardar en la moneda por defecto, el monto en la moneda por defecto y quitar la llamada a la
  Bandeja ponen rojas 9 pruebas.

Capturas de antes y después: `capturas/2026-12-07-pago-planificado-cuenta-y-bandeja/`.
