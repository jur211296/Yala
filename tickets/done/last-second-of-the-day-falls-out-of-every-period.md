---
id: last-second-of-the-day-falls-out-of-every-period
status: done
priority: low
area: "periods, records, panel, widgets"
created: 2026-12-23
updated: 2026-12-24
source: "Lote de pruebas y repo 2.4 (YAL-733): dos pruebas de la marca «aproximado» caían a las 23:59:59"
---

# Un gasto apuntado en el último segundo del día no cuenta en ningún período

**Dueño:** Frank. **Fecha:** 15-ene-2027.

## Qué le pasa al usuario

Un gasto apuntado con la hora de ahora entre las 23:59:59.0 y la medianoche no sale en Registros ni suma en «Hoy»,
«Este mes» o «Todo el tiempo». Al día siguiente vuelve a los períodos en curso, pero en el cierre de un mes o de un año
queda fuera para siempre: el período que acaba termina en 23:59:59.0 y el siguiente empieza a las 00:00. Es una ventana de
un segundo al día y el saldo de la cuenta no se ve afectado.

## Por qué

`DetailPeriod.dateInterval` cierra «hoy» en `inicio de mañana − 1 segundo` (`Yala/App/Models/SharedModels.swift`), y la
fecha de un registro nuevo lleva fracciones de segundo. El segundo de menos evita contar dos veces lo fechado a medianoche
(`period-totals-count-a-row-dated-at-tomorrows-midnight`), así que no basta con quitarlo.

**Medido (23-dic-2026):** la prueba con un gasto a medio segundo de la medianoche da 0 de gasto en «Todo el tiempo»; a
segundo y medio, 100. **Inferido, sin medir:** lo del cierre de mes y lo de los demás períodos, que usan el mismo cierre.

## Salida posible

Guardar la fecha de un registro sin fracciones de segundo, o comparar por `fecha < inicio de mañana`. La segunda toca todos
los sitios que leen el final del período, incluidos los widgets.

## Pruebas con el mismo hueco

`RecordsSummaryCurrencyParityTests` y `ApproximateAmountMarkTests` crean gastos con `Date()` y leen el resumen de Registros.
Solo caen si corren en ese segundo, y el arreglo de la app las cura.

## Cierre (2026-12-24, YAL-747)

Lo apuntado entre las 23:59:59 y la medianoche se guarda a las 23:59:59 en punto (`FechaDeRegistro.guardable`; en la web,
`instanteGuardable`; los gastos de grupo de la web, `instantFor`, en segundos justos). Los períodos no se tocan, así que lo de medianoche sigue contando una sola vez. Lo ya guardado en ese segundo no
se repara: se arregla solo si se vuelve a guardar el registro. Pruebas: `UltimoSegundoDelDiaTests`, que cubre también el cierre de mes
y los demás períodos en curso.
