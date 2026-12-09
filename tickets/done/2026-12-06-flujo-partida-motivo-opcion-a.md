---
id: 2026-12-06-flujo-partida-motivo-opcion-a
status: done
priority: medium
area: cash-flow-plan
created: 2026-12-06
updated: 2026-12-07
card: tablero-flujo-de-caja-elegir-como-se-ensena-la-p-dfk2
source: "decisión de Jürgen del 6-dic-2026 (opción A del artifact «cómo se enseña la partida»)"
---

# El detalle del mes del Flujo de caja nombra el motivo de la partida

En el detalle de un mes, la fila que cuadra el saldo decía siempre «Ajustes de saldo», aunque la diferencia saliera de
un tipo de cambio, de transferencias con cuentas que no suman o de la parte de gastos de grupo que no es tuya. Jürgen
eligió la opción A: la fila nombra su motivo.

## Hecho cuando

- Con un solo motivo, la fila lo nombra («Tipo de cambio», «Transferencias con cuentas que no suman», «Parte de gastos
  de grupo que no es tuya», «Ajustes de saldo»).
- Con varios, la fila dice «Otros movimientos del saldo» y al tocarla enseña de qué se compone, de mayor a menor.
- Sin desglose, sigue «Ajustes de saldo». La cifra no cambia en ningún caso.
- Los 16 idiomas llevan los textos nuevos.

## Resolución (2026-12-07)

- Lógica y textos: `DetalleMes/FlujoPartidaMotivoLogica.swift`, `FlujoPartidaMotivoTexto.swift` (tabla propia
  `FlujoPartidaMotivo.strings` en los 16 idiomas) y la fila `FlujoDetalleMesPartidaFila.swift`.
- `FlujoDetalleMesLogica.Historia` lleva la partida del mes; el cálculo del Flujo no se tocó.
- Pruebas: `YalaTests/FlujoPartidaMotivo231/` (lógica, textos de los 16 idiomas y cableado) y la prueba de capturas
  `YalaUITests/FlujoPartidaMotivo231/`.
- Capturas antes y después (iPhone SE y Pro Max, español e inglés, texto de accesibilidad grande):
  `~/Claude/entregas/2026-12-07-flujo-partida-motivo-opcion-a/evidencia/`.
