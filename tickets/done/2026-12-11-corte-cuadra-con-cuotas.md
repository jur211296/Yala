---
id: 2026-12-11-corte-cuadra-con-cuotas
status: done
priority: high
area: accounts
created: 2026-12-11
updated: 2026-12-11
source: Pedido de Jürgen (11-dic-2026). Card YAL-391 (https://linear.app/yala-pe/issue/YAL-391/cuotas-en-la-tarjeta-linea-apartada-y-monto-del-corte-que-cuadre-con). Sigue en tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md.
---
# El corte de la tarjeta cuadra con el banco (diagnóstico y tests)

Card: [YAL-391](https://linear.app/yala-pe/issue/YAL-391/cuotas-en-la-tarjeta-linea-apartada-y-monto-del-corte-que-cuadre-con).
Maquetas para decidir lo que sigue: https://claude.ai/artifact/T5V9xUKzJw3Nmh15J1Ms8e
(`docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/index.html`). Lo que falta construir:
`tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`.

## Qué se midió

`YalaTests/Cuotas24/CorteCuadra/CorteCuadraConElBancoTests.swift` escribe un banco aparte (cargos de cada ciclo, la
cuota de cada compra en su pago, arrastre de lo no pagado y saldo a favor) y lo compara con
`CreditCardStatementLogic.statement` cada día durante siete meses. Coinciden en todos los casos de cuenta: varias
compras en cuotas sin intereses en meses distintos, compras normales, compra el día del corte a las 23:30 y a medianoche
del siguiente, pago parcial, pago de más, corte y pago en el mismo mes, compra pasada a cuotas después del corte y dos
monedas. **La fórmula del corte no tenía error.**

## Causas de que no cuadre (fijadas en tests, con cuánto se aparta)

1. **Compra en cuotas registrada entera** (la de Jürgen; leída en su cuenta con el conector de Yala, solo lectura): Yala
   cobra la compra completa en su corte. Se corrige pasándola a cuotas.
2. **«Pasar a cuotas» de una compra que ya iba en cuotas en el banco**: la primera cuota sale en el corte siguiente a
   hoy y Yala deja fuera las cuotas que ya corren. Vive en `CompraEnCuotasLogic`/`CompraEnCuotasEditorView` (otra
   sesión los tocaba): punto 1 del ticket de backlog.
3. **Saldo inicial que traía cuotas**: se factura entero y no se puede pasar a cuotas. Punto 4 del backlog.
4. **Cuotas con intereses**: el banco cobra el interés de cada cuota y la deuda de Yala no lo tiene. Punto 5.
5. **Intereses por pago parcial y comisiones**: solo si se registran.

## Qué cambió en la app

- El «uso de línea» de la hoja de la tarjeta («n % usado · disponible de …») cuenta lo apartado en cuotas por venir
  (`HojaCuentaTarjetaLogica.LineaEnDivisa.enCuotas`). Antes lo dejaba fuera y daba la línea más libre de lo que el
  banco deja usar.

## Evidencia

En el simulador (perfil `tarjeta-limite`, límite S/ 5,000, «Supermercado QA» de S/ 1,240 pasado a 6 cuotas): el uso
de línea pasa de 12 % a 33 %, lo que se debe. Y la causa 2 a la vista: compra del 28 nov con corte el 1 dic y pago el
22 dic, pasada hoy a cuotas, con la primera cuota en enero. Capturas en el artifact y en
`docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/img/`.

## Lección

El primer sospechoso era la fórmula del corte, por sus recortes `min/max`. Un banco escrito aparte y comparado día a
día la descartó en una corrida, y llevó la búsqueda a los datos, donde estaba la causa. Antes de tocar una cifra que
«no cuadra con X», se escribe X aparte y se compara.
