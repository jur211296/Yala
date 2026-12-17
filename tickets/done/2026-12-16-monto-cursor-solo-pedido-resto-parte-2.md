---
id: 2026-12-16-monto-cursor-solo-pedido-resto-parte-2
status: done
priority: medium
area: "monto"
created: 2026-12-16
updated: 2026-12-16
card: YAL-522
source: "Encargo lanzado del 16-dic-2026, autorizado por Jürgen a las 17:58 («Encola todo lo que tengas en 2.4 que pueda salir ya»). Parte 2 de 2; la parte 1 es YAL-517."
---

# Monto: el cursor solo se mueve cuando se pide en las otras diez pantallas (parte 2 de 2)

Card: [YAL-522](https://linear.app/yala-pe/issue/YAL-522). Sigue a [YAL-517](https://linear.app/yala-pe/issue/YAL-517)
(cuentas, favoritos, Bandeja, edición masiva, calculadora y tipo de cambio).

## Qué cambia para quien usa la app

Si Yala se traba un instante mientras escribes un monto, ya no se pierde ninguna tecla en grupos (nuevo gasto, reparto por
persona, liquidación y línea de reparto), en pagos planificados (asistente, editor y «Apuntarlo ahora»), en el editor de
presupuesto ni en los dos montos del flujo de caja. Con esto, las veinte pantallas con monto quedan como Nuevo registro. El
aspecto de los campos y el teclado no cambian.

## Qué se hizo

- En los diez ficheros, cada campo de monto pasa `selection: $x.onlyWhenRequested` y el `onChange` ya no guarda
  `reformatted.selection` (el cursor lo pone `reformatKeepingCaret`). Molde: `NewTransactionView` y la parte 1.
- El reparto por persona (`GroupSplitEditorCard`) guarda una selección por fila en un diccionario: su binding propio
  (`selectionBinding(for:)`) pasa también por `.onlyWhenRequested`; el «cursor al final» al tomar el foco sigue siendo una
  selección pedida y llega al campo.
- `SeleccionDelMontoSoloPedidaTests` pasa de 12 a 22 ficheros, y sus regex reconocen también el binding del reparto.
- `.claude/rules/swiftui-ds.md`: la línea que decía que grupos, planificación y flujo de caja seguían abiertos.

## Medición

Guion `medir-monto` de la parte 1 (app congelada 0,25 s a ratos, una tecla cada 0,15 s), ampliado con presupuesto, pago y
grupo. Simulador iPhone 17 Pro, iOS 27.2, Mini. «1249.5» queda bien **10 de 10** en el editor de presupuesto, el gasto de
grupo y el editor de pagos planificados. En el gasto de grupo el guion lee el valor de VoiceOver del campo («S/ 1,249.50»).
Pruebas: cableado 22/22 y `CursorDelMontoEnLosDemasCamposTests` en verde; `CursorDelMontoUITests` en verde.

## Decidido sin consultar

- La rama parte de la de la parte 1 (su PR seguía abierto) y el PR va a 2.4 con sus commits dentro.
- No se compiló un «antes» para medir: en la parte 1 el «antes» ya daba 10/10 en el simulador en las tres pantallas, así que
  esta medición no distingue antes de después; la falla se midió con la pila en YAL-483.
- En el reparto por partes (enteras), el filtro ya no recoloca el cursor al final cuando quita un carácter que no es dígito
  (solo pasa al pegar texto): reescribirlo sería volver a abrir la vía 2.
