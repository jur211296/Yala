---
id: dinero-1-devoluciones
status: done
priority: high
area: "transactions, statistics, cash-flow, widgets, yala-web"
created: 2026-12-23
updated: 2026-12-23
card: YAL-729
source: "auditoría de hallazgos sin revisar del 22-dic-2026, lote 1 «Dinero que puede salir mal» (h-bcc302d4d8, h-db2283c367, h-0f229bc4c7)"
---

# Devoluciones: editarlas no las vuelve gasto, y salen con su signo

Una devolución es un importe contrario a su categoría: +30 en Comida, que resta de los gastos.

## 1. Editar una devolución la guardaba como gasto (app y web)

El formulario enseña el importe sin signo y al guardar lo ponía solo por el tipo: abrir una devolución y cambiarle la nota
la convertía en un gasto, y el saldo bajaba el doble de su importe. Ahora, si sigue en su lado, conserva su signo:

- App: `NewTransactionViewModel.signedAmountToSave`. Si cambias el tipo, o si era una pata de transferencia, se guarda como
  siempre.
- Web: `esDevolucion` en `webapp/src/worker/escrituraMovimientos.ts`. La página no cambia: sigue mandando el importe en
  positivo. Si la devolución se queda sin categoría, se guarda por el tipo: sin categoría manda el signo.

## 2. Categoría con más devoluciones que gastos (app)

La web ya lo hacía bien. La app sumaba la magnitud: con 100 en Comida y 60 a favor en Viajes, Viajes salía en 60 y los
porcentajes eran 250 % y 150 %. Ahora Viajes sale en −60 con 0 %, y Comida es el 100 %. Va en
`TopSpendingCategoriesCalculator` y `TopSubcategoriesCalculator`, así que lo heredan Distribución, su detalle, el Panel y el
análisis de una cuenta. `shared-core/src/logic/stats.ts` sigue la misma regla (paridad con la app).

## 3. «Me están devolviendo» proyectado como ingreso

Las cuotas por cobrar de una venta «Me están devolviendo» entraban como ingreso en el Flujo de caja y en la foto de los
widgets. Ahora no: mueven solo el saldo, en la misma partida donde ya caía la cuota cobrada. El cierre del mes no cambia. La
foto de los widgets lleva ese dinero aparte (`WidgetProjectedDay.balanceOnly`); lo mismo los préstamos con personas, que el
widget de Gasto proyectaba como gasto al devolverlos.

De paso, «Al 30 tendrías» del Flujo de caja no contaba ninguna cuota por cobrar de una venta, y el cierre del mes sí: ahora dan la
misma cifra.

## Pruebas

`YalaTests/DineroDevoluciones/` y `webapp/test/dinero-devoluciones/`.

## Queda aparte

- `widgets-de-inicio-categoria-con-mas-devoluciones-sin-signo`
- `flujo-de-caja-partida-nombra-grupos-lo-que-te-devuelven-de-una-venta`
- `flujo-de-caja-venta-en-cuotas-en-cuenta-que-no-suma`
