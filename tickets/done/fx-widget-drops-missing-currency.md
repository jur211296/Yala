---
id: fx-widget-drops-missing-currency
status: done
priority: low
area: currency
created: 2026-09-03
updated: 2026-12-08
source: 5.ª instancia del patrón, hallada al barrer fx-partial-rate-rows-silent-1to1 (2026-09-03)
card: tablero-el-widget-de-tasas-deja-de-ensenar-tu-di-yvdy
---

# El widget de tasas descarta en silencio la divisa que le falta

## Qué le pasa al usuario

`ExchangeRateWidgetHelper:134` decide por que la fila de tasas EXISTA, no por que traiga la divisa que
necesita. Es la quinta instancia del mismo patrón que arregló
`fx-partial-rate-rows-silent-1to1`, pero **falla distinto y mejor**: en vez de convertir 1:1, omite la
divisa. El usuario no ve un número falso; ve que su divisa desapareció del widget, sin explicación.

## Por qué es `low` y por qué existe el ticket igualmente

No persiste nada y no envenena el disco: el daño es de presentación y reversible en cuanto llegan las
tasas. Se dejó fuera del ticket madre **por decisión explícita**, no por descuido — y ésa es la razón
de anotarlo: sin ticket, el próximo barrido del patrón lo encuentra otra vez y lo trata como
hallazgo nuevo.

Nota de diseño que conviene no perder: su comportamiento —omitir en vez de inventar— es el
**precedente honesto** del repo, el que `fx-presentation-still-shows-1to1` va a necesitar como molde.
No hay ni un test que lo fije, así que hoy nada impide que alguien lo "arregle" convirtiéndolo a 1:1.

## Medido en 2.1 (triage 2026-10-08)

- `ExchangeRateWidgetHelper.getAverageRatesForBucket` sigue eligiendo por la EXISTENCIA de la fila (`getRate(for:)`, y solo si no hay fila, `getMostRecentRate`); si la fila no trae la divisa, `calculateRatesFromPreferred` la omite y no se busca otra fila. Sin commits en el fichero desde el 2026-09-03.
- Sigue sin un test que fije «omitir, no inventar 1:1».

Triage 2026-10-08: abierto · low → low · el widget sigue omitiendo la divisa cuando la fila del día no la trae; es de presentación y se cura al llegar las tasas.

## Resuelto en el lote L18 (2026-12-08)

- Decisión de Jürgen (chat, 2026-12-08): la divisa que no trae la fila más reciente se enseña con la última tasa conocida, marcada como tal. `ExchangeRateWidgetHelper.currentRates` la busca en las filas anteriores y la devuelve en `carried`; la leyenda la pinta con «≈» en vez de «=». Sin ninguna fila que la traiga, la divisa sigue fuera: nunca un 1:1 inventado.
- Con la regla del converter (lo pidió el revisor del gate): las copias de un mismo día se funden (`ExchangeRateDuplicateLogic.mergedDayRates`) y una tasa inservible cuenta como ausente (`CurrencyConverter.isUsableRate`). Así, con una copia parcial y otra completa del día, el widget no arrastra la de ayer mientras la conversión usa la de hoy.
- Pruebas: `YalaTests/LoteL18Tasas/WidgetDeTasasArrastraLaDivisaTests` (la lógica) y `WidgetDeTasasCableadoTests` (que el Panel le pasa las filas anteriores y la leyenda pinta «≈»). Mutantes de las dos en rojo.
- Capturas antes/después en `capturas/2026-12-08-l18-tasas-de-cambio-2-4/` (antes, EUR desaparece; después, «1 EUR ≈ 3.9527 PEN»).
