# Lote 9 · Nota de salud, curva de saldo y proyección de la foto — simulador (iPhone ocupado)

Medido el 28-nov-2026 entre las 19:50 y las 20:40 (Lima). **No se midió en el iPhone 14**: el candado de dispositivos lo
tenía otra sesión (arreglos de idioma y bienvenida, en la Max) durante toda esta. Se midió en el simulador (iPhone 17 Pro,
iOS 27.2, en la Mini) con la compilación de pruebas (Debug, sin optimizar), sobre un historial de **16.004 movimientos**
armado en la prueba con lo que separa las reglas (dos divisas, cuentas archivada, excluida, en rojo y tarjeta de crédito,
movimientos sin cuenta, fechas futuras, ajustes de saldo y cuatro pagos planificados). Antes = las copias congeladas del
código previo (`YalaTests/Eficiencia9NotaCurvaYFoto/ReferenciaNotaCurvaYFotoPreLote9.swift`); después = el código del PR.
Tres vueltas de cada uno.

La estimación para el iPhone 14 sale de calibrar cada pieza con lo que midió Eficiencia 8 en el aparato (su traza
`despues1.trace`, 16.004 movimientos, Release optimizado): es una estimación, no una medida.

## Resumen

| Bloque | Antes (simulador) | Después (simulador) | iPhone 14, antes (lote 8) | iPhone 14, después (estimado) |
|---|---|---|---|---|
| **Nota de salud** · saldo de la cobertura de Compromisos | 132-162 ms de una vez | **tramos de 12,5-13,7 ms** (16 tramos de 1.024) | 204 ms | ~17-19 ms por tramo |
| **Nota de salud** · cuentas en rojo de las alertas | 127-168 ms de una vez | **tramos de 7,8-14,2 ms** (16 tramos) | 140 ms | ~8-14 ms por tramo |
| **Curva de saldo** (`fillBalanceBuckets`, «Este mes» por día) | ~160-166 ms | **~92-99 ms** (-40 %) | 177-181 ms | **~105 ms: no baja de 50** (abajo) |
| **Proyección de la foto** (armado) | 156-194 ms de una vez | **etapas de 21-30 / 21-27 / 104-113 ms** | 110 ms de CPU en un bloque de 153 ms | etapas de ~29 / ~23 / **~58 ms** (abajo) |

La curva se midió dentro de `processTrendData`, que hace antes otra pasada (los totales del período, sin cambios): esa
pasada se midió aparte (21-31 ms con «Este mes») y se resta. Con «Todo» por día la medida bailó demasiado (antes 332-514,
después 287-417, totales 200-229 ms) para sacar una cifra de la curva sola.

## Qué cambió

**Nota de salud.** `FinancialScoreCalculator.plan` suma el saldo de la cobertura de Compromisos y los saldos de las cuentas
en rojo en pasos de 1.024 movimientos (`movimientosPorTramo`), con los acumuladores que ya existían (`SumaSaldoVivo`,
`SumaSaldosPorCuenta`, a través de `FinancialScoreAlertsLogic.AlertasPorTramos` y `SumaCuentasEnRojo`). El Panel ya cede
entre paso y paso (`CesionDelHilo`, cada 25 ms), así que no hizo falta tocar `PanelViewModel.swift`. `calculate` recorre los
mismos pasos seguidos: un solo cuerpo de reglas.

**Curva de saldo.** `fillBalanceBuckets` lee cada movimiento una sola vez (fecha, divisa, importe y si su cuenta está
archivada, preguntado una vez por cuenta) y reutiliza la clave del día mientras la fecha caiga en el mismo día del
calendario. En la traza del lote 8, un tercio de la función era armar keypaths al leer propiedades del `@Model`, y la
función leía 7-8 veces cada movimiento. **No cede el hilo**: es síncrona y el Panel la llama sin esperar; para partirla hay
que cambiar las tres llamadas de `PanelViewModel.swift` (pendiente, abajo).

**Proyección de la foto.** `ProjectedFlowBuilder.build` pasa a armarse en tres etapas (`ArmadoPorEtapas`: pagos
planificados, movimientos fechados por delante, lo no planificado), una por vuelta de la etapa de la foto
(`WidgetDataCache.ProyeccionFoto.avanzar`). `build` de una vez recorre las mismas tres: un solo cuerpo. El Panel, que ya
llamaba a `build(…cesion:)`, cede también entre etapas si el tramo pasó de su límite.

## Lo que no baja de 50 ms, y por qué

- **La curva de saldo, ~105 ms estimados en el iPhone 14.** Lo que queda es leer cuatro propiedades de 16 mil `@Model`
  (cada lectura arma su keypath), convertir cada importe a `Decimal` y valorar los cierres. Menos que eso no se puede leer
  sin cambiar el modelo. Para bajar de 50 tiene que ceder el hilo, y eso pide que el Panel la llame con su cesión: tres
  llamadas en `PanelViewModel.swift`, que no estaba en el encargo y editaba en paralelo la sesión de la Max. **Pendiente.**
- **La tercera etapa de la proyección, ~58 ms estimados.** Es lo no planificado del motor del mes
  (`ProjectedFlowBuilder.othersRemaining` → `FlujoMotorMes.detectar` y `calcular`, 57 de 110 muestras en la traza del lote 8)
  más el reparto por días. Partirla más es partir el motor del flujo de caja (`FlujoMotorMes`), otro fichero y otro
  encargo. En el simulador pesa más (104-113 ms) porque el fixture tiene solo cuatro pagos planificados y las dos primeras
  etapas salen ligeras; en los datos del iPhone los pagos planificados y los fechados son la mitad del armado.

## Paridad

`YalaTests/Eficiencia9NotaCurvaYFoto/NotaCurvaYFotoParidadTests.swift`, contra las copias congeladas:

- **Nota de salud**: cinco períodos, con y sin índice por fecha, de una vez y paso a paso en tramos de 7, de 1.024 y de un
  millón: la misma `FinancialScore`. Un caso propio con el saldo cerca de lo pendiente, para que la cobertura no se sature,
  y otro con un gasto de grupo (pata real y pata de préstamo) y su ajuste, con los ingresos del mes cerca de lo pendiente.
  Las alertas de una vez, por tramos de 500 y las cuentas en rojo, iguales.
- **Curva**: saldo por día, semana y mes, en «Todo», «Este mes», «Año pasado» y un rango propio que acaba en el futuro; con
  los movimientos del más nuevo al más viejo, al revés y barajados: mismos puntos, suavizado, eje, cifra final y marca «≈».
- **Proyección**: de una vez, por etapas (tres) y con los movimientos del motor ya convertidos: el mismo `Result`; y la
  proyección de la foto etapa a etapa da los mismos días que el armado de antes.

**Mutantes** (cada uno pone en rojo su prueba):

| Mutante | Cae |
|---|---|
| Los tramos pierden el último a medias | la nota en tramos de 7 y 1.024, y la prueba de los cortes |
| La cobertura corta en hoy (sin lo fechado en el futuro) | la cobertura con el saldo cerca de lo pendiente. **Antes de ese caso sobrevivía**: con el saldo lejos de lo pendiente la cobertura se satura en 0 o 100 |
| El tramo de Compromisos no guarda lo sumado | la nota (24 aserciones) |
| Las alertas por tramos no suman | la nota y las alertas |
| La curva cuenta la cuenta archivada | la curva y su control |
| La clave del día se reutiliza sin mirar el final del día | la curva con los movimientos al revés y barajados. **Antes sobrevivía**: del más nuevo al más viejo nunca se reutiliza hacia adelante |
| El armado se salta los movimientos fechados por delante | el armado y la proyección de la foto |
| Compromisos cierra sin el ajuste de grupos (`.none`) | el caso del gasto de grupo. **Antes de ese caso sobrevivía** (lo señaló el revisor): en el historial grande la carga se redondeaba igual |

## Archivos

- `datos/simulador-16k-debug.txt`: las tres vueltas de la medición.
- `datos/antes_dentro_de_la_proyeccion.txt` y `datos/antes_dentro_de_la_curva.txt`: qué pesaba dentro de cada bloque en la
  traza del iPhone del lote 8 (muestras inclusivas por función), de donde salen las estimaciones.
- `scripts/MedicionTemporalLote9.swift.txt`: la prueba temporal que midió (no va en el target); `scripts/inclusivo.py`:
  el desglose inclusivo (`inclusivo.py <carpeta de trazas.py> <time-profile.xml> <función> [n]`).
