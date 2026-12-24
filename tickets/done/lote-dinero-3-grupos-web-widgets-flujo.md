---
id: lote-dinero-3-grupos-web-widgets-flujo
status: done
priority: high
area: "groups, sync, yala-web, credit-cards, widgets, cash-flow, installment-sales"
created: 2026-12-23
updated: 2026-12-23
card: YAL-740
source: "hallazgos de los PR #1684 y #1685 (h-c747882f18, h-616f3d3d34, h-dd6d90318c, h-24c8e6d50d, h-07ae332829)"
---

# Lote de dinero 3: repartos de grupo, tarjeta en la web, widgets y Flujo de caja

## 1. Dos personas editan el mismo gasto de grupo sin conexión

Reproducido con dos almacenes y un servidor simulado: quedaban los dos juegos de repartos y Balances y «Tu parte» los sumaban.
`GroupExpenseService.updateExpense` borraba los repartos y creaba otros con id nuevo.

- Editar reutiliza el reparto de cada persona. Quien entra al gasto lleva un id que sale del gasto y de la persona, así que dos
  teléfonos que la añadan a la vez crean la misma fila.
- Al cambiar un reparto suben también los de los demás y el importe del gasto (`GroupsSyncClient.appendRestOfEditedSplits`). Sin
  eso el servidor mezclaba partes de una edición con partes de la otra y no sumaban el gasto.
- Un gasto que ya tenía dos juegos queda con uno la próxima vez que alguien lo edite.

Lo que sigue pudiendo pasar está en `editar-un-gasto-de-grupo-a-la-vez-desde-la-web-o-con-otra-gente`.

## 2. Estado de cuenta de la tarjeta en la web

`estadoDeCuenta` (`webapp/src/worker/lecturas/tarjeta.ts`) sigue la regla de la app
(`CreditCardStatementLogic.Entry.isInStatement`, PR #1685): el saldo inicial de una tarjeta apuntada después del corte se paga en ese
corte mientras su pago siga abierto. `cuentas.ts` lee cuándo se apuntó; si esa lectura falla, la página dice que no pudo leer la
tarjeta. No hay cambios en la pantalla. Falta desplegar la web.

## 3, 4 y 5. Widgets y Flujo de caja

Cada uno en su ticket: `widgets-de-inicio-categoria-con-mas-devoluciones-sin-signo`,
`flujo-de-caja-partida-nombra-grupos-lo-que-te-devuelven-de-una-venta` y `flujo-de-caja-venta-en-cuotas-en-cuenta-que-no-suma`.

## Pruebas

`YalaTests/LoteDinero3/` y `webapp/test/lote-dinero-3/`.

## Pendiente de papeleo

El PR #1685 trae a `tickets/backlog/` dos tickets que este lote resuelve:
`dos-ediciones-del-mismo-gasto-de-grupo-suman-los-dos-repartos` y `web-estado-de-cuenta-de-una-tarjeta-creada-a-mitad-de-ciclo`. Cuando
los dos PR estén en `2.4`, pasan a `tickets/done/`.

## Decisiones de Jürgen registradas aquí (23-dic-2026, 18:41)

- Antes del barrido final de 2.4 van los reintentos del CI hasta 6 veces, el relanzamiento de Mascota 4/4 y este lote, para que
  entren en TestFlight. Después de TestFlight: el saldo inicial de tarjeta desde dos teléfonos, el lote de conciliación y Bandeja,
  la comprobación por zona con `SECURITY.md` y bajar el CI a menos de 60 minutos.
- Una sesión con la cuenta demo graba el video de 90 segundos del plugin de ChatGPT, lo sube y lo envía a revisión en OpenAI.
