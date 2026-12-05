---
id: 2026-12-03-solo-gastos-signo-en-huerfanos-y-recurrente
status: done
priority: low
area: solo-gastos
created: 2026-12-03
updated: 2026-12-05
source: hallazgo del lote E de la auditoría Solo gastos 2.4 (2026-12-03-solo-gastos-lote-e-pulido)
card: tablero-solo-gastos-dos-sitios-que-aun-pintan-el-7qth
---

# «Solo gastos»: dos sitios que aún pintan el gasto con «-»

El lote E quitó el signo menos de los gastos en Registros, Bandeja, Pagos planificados, el detalle de cuenta y el
detalle de registro. Quedan dos sitios fuera de su alcance que pintan el importe tal cual:

- La hoja de registros huérfanos de una cuenta (`OrphanedRecordsSheet`, `AmountText(value: record.amount, …)`).
- La cabecera de «Hacer recurrente» del formulario de registro (`RecurringQuickSheet.amountText`).

**Hecho cuando:** con el modo, ninguno enseña «-» en un gasto; sin el modo, igual que hoy. Pasar los dos por
`SoloGastosPulidoLogic.shownAmount` y sumarlos a `SoloGastosPulidoWiringTests`.

## Hecho (lote nocturno B, 5-dic-2026)

- **Registros sin cuenta** (`OrphanedRecordsSheet`): la fila lee el registro del contexto que lo cargó y pinta
  `SoloGastosPulidoLogic.shownAmount`. Medido en el simulador con la semilla `movimientos-sin-cuenta`: con el modo,
  «Taxi S/ 25.00» y «Teléfono S/ 33.00»; sin él, «-25» y «-33», como antes.
- **«Hacer recurrente»** (`RecurringQuickSheet.amountText`): pasa por la misma regla. Medido al leer el código: la
  hoja recibe la magnitud del formulario (`FormRecord.amount`, sin signo), así que hoy ya no enseñaba «-»; el cableado
  deja la regla escrita para cuando reciba un importe con signo.
- Prueba: `SoloGastosPulidoWiringTests.orphanedAndRecurringAreWired` (los dos sitios pasan por la regla y ya no pintan el
  importe crudo). La regla con y sin el modo ya la fijaba `SoloGastosPulidoSignoTests`.
