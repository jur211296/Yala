---
id: cierres-grafico-panel-y-saldo-inicial
status: done
priority: high
area: "panel, accounts, currency"
created: 2026-12-22
updated: 2026-12-22
card: YAL-696, YAL-697
source: "Sentry YALA-IOS-1H y YALA-IOS-1J, versión 2.3.1 (5)"
---

# Yala se cierra sola con un monto imposible: el gráfico del Panel y guardar una cuenta con saldo inicial

Cards: https://linear.app/yala-pe/issue/YAL-696 y https://linear.app/yala-pe/issue/YAL-697

## Causa (comparten la raíz)

Ningún campo de monto ponía tope a lo que se escribe. Según cuántas cifras lleve el número:

- **De 147 a 308 cifras** (YALA-IOS-1H). Es un `Double` finito, pero `Decimal(_:)` devuelve NaN sin avisar. Se guardaba.
  Al abrir el Panel, la curva del saldo salía NaN y `lowerBound...upperBound` cerraba la app, en cada arranque.
- **309 cifras o más** (YALA-IOS-1J). Es infinito, y `Decimal(_:)` cierra la app en el mismo guardado
  (`TransactionItem.recalculatePreferredCurrency`).

Medido: los dos cierres, con su mensaje, en pruebas y en el simulador; la pila del Panel es la misma que la de Sentry.
Inferido: que esas personas escribieron o pegaron un número así. Sentry no guarda el monto. Los dos cierres vienen del
mismo modelo de iPhone y sistema, con 12 minutos entre el último de uno y el arranque del otro: puede ser la misma persona.

Detrás del rango había otro cierre: Swift Charts también cierra la app con un punto NaN. Por eso la fila se descarta al
sumar y no solo en el rango.

## Arreglo

- `AmountInputHelper.representable`: la única definición de «monto con el que se puede operar».
- `parseDecimal` lee un número imposible como lo ilegible (0): el formulario de cuenta no deja guardar.
- `recalculatePreferredCurrency`: 0 y sin marca de provisional; no se reintenta en cada arranque.
- `InitialBalanceService`: un monto no válido no sustituye al saldo inicial que hubiera; un ajuste no válido es 0.
- `TransactionItem.summableAmount`: la fila ya guardada cuenta 0 en los saldos, las curvas, las metas y la foto de los
  widgets. La fila no se toca: la persona la ve y la corrige.
- Cambiar la divisa de la cuenta o la moneda principal deja ese número como está, sin pasarlo a NaN.
- `calculateYDomain` ignora los puntos que no son números.

## Pruebas

`YalaTests/CierresGraficoYSaldoInicial/`: 14 casos con NaN, infinitos, 1e150, 1e308, 200 y 400 cifras, vacíos y montos
normales con sus cifras de antes. Sin el arreglo, cierran la app o fallan; con él, pasan.

## Fuera

Un número absurdo que sí cabe en `Decimal` (de 20 a 146 cifras) se sigue aceptando. Varios `Int(monto)` de los resúmenes
con IA cierran la app desde 9.2e18. Va en una card aparte, porque pide
decidir un tope: https://linear.app/yala-pe/issue/YAL-709
