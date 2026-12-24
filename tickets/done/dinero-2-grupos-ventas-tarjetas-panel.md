---
id: dinero-2-grupos-ventas-tarjetas-panel
status: done
priority: high
area: "groups, statistics, credit-cards, panel, fx"
created: 2026-12-23
updated: 2026-12-23
card: YAL-730
source: "encargo 2026-12-23-dinero-2-grupos-ventas-tarjetas-panel; hallazgos h-625d65b8d5, h-dbbe68af62, h-fc902d094e, h-7082d8abb1 y h-e1bcbbfa00 del repaso del 22-dic-2026"
---

# Cinco cifras de dinero que podían salir mal

Pruebas: `YalaTests/DineroGruposVentasTarjetas/`. Las de los casos 1, 2, 3 y 5 se vieron en rojo con el código anterior.

## 1 · Estadísticas de un grupo con repartos repetidos: arreglado

Si la sincronización dejaba el mismo reparto dos veces, «Tu parte» salía al doble (100 en vez de 50). Ahora cuenta una,
como en Balances (`GroupStatsViewModel.loadStats`).

**Segundo «Quitar»: arreglado.** Desasociar la cuenta con «Conservar», volver a asociarla y desasociar con «Quitar»
vaciaba el registro de lo conservado; al asociarla otra vez, esos gastos se duplicaban en el Panel. Ahora «Quitar» retira
del registro solo lo que se lleva. El registro de otra cuenta sí se vacía entero.

**Repartos que cambian de id al editarse: no se toca aquí.** `GroupExpenseService.updateExpense` borra los repartos y crea
otros con id nuevo. Si dos teléfonos editan el mismo gasto sin conexión, quedan los dos juegos, y nada en el reparto dice
cuál vale. Balances también los suma (lo fija `RepartosDuplicadosBalanceTests`): quitarlos solo en Estadísticas haría que
las dos pantallas se contradijeran. Propuesta: que editar un gasto **reutilice** el reparto de cada persona en vez de
borrarlo y crearlo; así los dos teléfonos escriben la misma fila, gana la última edición y no hace falta columna nueva.
Toca el canal de sincronización de Grupos, así que pide su propio trabajo.

## 2 · Una lectura que falla ya no convierte cobros en ingresos: arreglado

Si las ventas o los préstamos no se dejaban leer, sus cobros contaban como ingreso (`PrestamosEnEstadisticas`). Ahora valen
los identificadores de la última lectura buena. Si aún no hubo ninguna, se apartan todos los cobros con enlace, y vuelven a
contar en cuanto el almacén se deja leer: en ese instante un ingreso planificado también puede faltar. El fallo se apunta en
el registro del sistema (`com.yala` · `Estadisticas`), sin importes ni nombres.

## 3 · Tarjeta creada a mitad de ciclo: arreglado, con una excepción decidida

El saldo inicial de una tarjeta apuntada después de su último corte salía como «gastado desde el corte», y el banco ya lo
había facturado. Ahora sale en «Pagas en el corte» **si el pago de ese corte sigue abierto**, su mismo día incluido, con y
sin cuotas. **Si el pago ya pasó, sigue como gastado desde el corte**: una tarjeta recién creada no debe decir «Venció».
Decisión B de Frank del 23-dic-2026; Jürgen no la había visto.

El día que cuenta es el de alta de la tarjeta (`TransactionItem.createdAt` del saldo inicial), no la fecha del saldo: esa es
siempre el día 1 del mes, y una tarjeta creada el 8 con pago el 5 diría «Venció». Editar el importe conserva ese día
(`InitialBalanceService.setInitialBalance`).

La web calcula lo mismo en `webapp/src/worker/lecturas/tarjeta.ts` (`estadoDeCuenta`) y sigue con la regla anterior.

## 4 · Dos teléfonos se pisan partes del saldo inicial: propuesta, sin tocar

Medido: con 4.000 de saldo inicial, si un teléfono sin conexión pasa 1.000 a cuotas y otro 500, al sincronizar viven las
dos partes y el último saldo que se guardó. La deuda sale en 5.000 o 4.500 en vez de 4.000. Pasa porque cada teléfono
guarda «lo que queda» como un importe cerrado.

Propuesta: que el saldo inicial guarde siempre **todo lo que debías** y que «lo que queda al contado» se calcule restando
las partes. Dos partes de dos teléfonos se restarían las dos y la deuda no cambiaría. Pide cambiar lo que significa ese
importe, convertir los saldos ya repartidos y mantener compatibles los teléfonos con la versión anterior y la web.

## 5 · El Panel convertía mal al abrir: causa encontrada y arreglada

El arranque daba el almacén al conversor de monedas después de dos esperas (tipos de cambio y avisos), con el Panel ya
calculando. Sin almacén, el conversor usa su tabla de reserva (1 USD = 3,72 PEN) en vez del tipo guardado (3,55), y nada
pedía recalcular hasta navegar. Ahora lo recibe antes de la primera espera.

## De paso

La suite completa cayó en la base: el widget «En qué gastas» no tenía nombre en el panel de métricas
(`panel/src/labels.ts`). Se añadió la misma línea que ya llevan otros PR abiertos, para que el CI pase.
