---
description: Conversión de divisas — los tres escalones de tasas, la caché del TC actual y la marca de aproximado. Se carga al tocar el converter, las tasas o los calculadores que agregan importes.
paths:
  - "Yala/Services/CurrencyConverter.swift"
  - "Yala/Services/ExchangeRateService.swift"
  - "Yala/Services/CurrencyChangeService.swift"
  - "Yala/Utils/CurrencyUtils.swift"
  - "Yala/Utils/CurrencyFormattingHelper.swift"
  - "Yala/App/Logic/ExchangeRate*.swift"
  - "Yala/App/Logic/Calculators/CashFlowCalculator.swift"
  - "Yala/App/Logic/Calculators/HeroBucketsCalculator.swift"
  - "Yala/App/Logic/Calculators/LiveBalanceCalculator.swift"
  - "Yala/App/Logic/Calculators/BalanceValuation.swift"
  - "Yala/Services/TrendDataProcessor.swift"
---
# Divisas · tasas · la marca de aproximado

## La forma del bug que se repite en este módulo

**Una fuente peor que TAPA una mejor, y presenta el resultado como bueno.** Ha aparecido tres veces
con la misma silueta y distinta puerta, así que conviene reconocerla antes que memorizar sus casos:

1. `fx-partial-rate-rows-silent-1to1` (2026-09-03) — la fila de tasas del día existía pero no traía
   la divisa pedida; el converter cortaba por EXISTENCIA de fila y devolvía el monto **crudo**.
   La tasa estaba disponible dos escalones más abajo: **la fila parcial era estrictamente peor que
   no tener fila.**
2. `fx-presentation-still-shows-1to1` (2026-09-06) — lo mismo en la ruta del **TC actual**, que
   aquel fix no tocó: su caché se sembraba con `needing: []` ⇒ una fila parcial entraba entera y
   `performConversion` salía por su `guard`. Medido: **1000 JPY → 1000 PEN**.
3. El mismo día, al arreglar (2) — sembrar la caché con la tabla estática ENTERA cuando no hay fila
   de hoy hacía **vacua** la comprobación de cobertura (la tabla cubre todas las divisas), y el
   escalón de la fila real anterior no se alcanzaba nunca. Medido: `convertWithLatestRate` daba
   24,79 mientras `convert(_:on:)` daba **40** con la fila de ayer, en el mismo instante.

⇒ **Al tocar la resolución de tasas, la pregunta no es «¿devuelve un número?» sino «¿hay una fuente
mejor que este camino se está saltando?»**. Y la comprobación que lo zanja son **las dos rutas sobre
los mismos datos**: si `convert(_:on:)` y `convertWithLatestRate` no coinciden, una está eligiendo
peor (pinneado en `CurrencyConverterLatestRateQualityTests.bothRoutesAgree`).

## La caché del TC actual

- Se siembra **solo con la fila de hoy**, nunca completada con escalones inferiores: no sabe qué
  divisas le van a pedir después, y rellenar «por si acaso» es lo que mató el carry-forward.
- Guarda **el origen POR DIVISA** (`CachedRates.origins`), no una calidad del conjunto. La calidad de
  una conversión es la **peor de sus dos divisas** (`RateQuality.worse`): decir `.exact` porque una
  de ellas lo era es la verdad a medias que este enum existe para impedir.
- Lo que falta se resuelve **nombrándolo** (`needing: [from, to]`) y se **funde** en la caché. Sin la
  fusión, un día sin fila de tasas paga dos fetches y hasta 30 decodes JSON **por importe
  convertido**, y hay llamadores que convierten dentro de un bucle anidado (pagos × ocurrencias).
- La fusión se **descarta** si la caché fue invalidada mientras se resolvía: escribir ahí resucitaría
  la entrada previa al refresco y la dejaría viva hasta medianoche.
- **Todo escritor de tasas tiene que postear `.yalaExchangeRatesUpdated`.** `forceRefreshRates` no lo
  hacía y dejaba al converter sirviendo lo que sembró antes —y declarándolo aproximado— con la fila
  buena ya en disco.
- **Y la caché no depende solo de ese aviso (2026-11-06, ticket
  `latest-rates-cache-ignores-rate-rows-from-the-mirror-and-the-pull`).** La fila de hoy la escriben también
  el espejo de iCloud y el pull del Modo Nube, que no lo postean. La caché se retira con los mismos tres
  avisos que la memoria de filas (`CurrencyConverter.init`): el de tasas, cualquier `ModelContext.didSave` y
  `.NSPersistentStoreRemoteChange`. Cuesta una lectura de la fila de hoy tras cada guardado, no por conversión.
  Un escritor de tasas nuevo sigue posteando el aviso: es el que repinta el Panel.

## Una tasa inservible es una tasa AUSENTE

Un `0` guardado (o negativo, o no finito) pasaba la comprobación de presencia, nunca contaba como
faltante, y `performConversion` acababa devolviendo el monto **crudo** con calidad `.exact` — el bug
de arriba por otra puerta. En el destino era peor: devolvía **0**, que parece un dato real.

⇒ las tres preguntas —cobertura de la caché, `missing()` del escalonado y el guard de la conversión—
tienen que ser **la misma**: `CurrencyConverter.isUsableRate`. Al añadir un camino que lea tasas,
fíltralo por ahí o los escalones no podrán rescatar la divisa.

**Lo mismo con un importe ya convertido (2026-10-11).** Un `amountInPreferredCurrency == 0` con
`amount != 0` no es un importe: es una conversión que no se escribió. Sumado tal cual, un gasto de
grupo con la pata de préstamo así salía con el importe del grupo entero y sin «≈» (aportaba 0 al
importe y 0 a la duda). `GroupBridgeStatsAdjustment` reconvierte esa pata —y la guardada con otra
divisa preferida— con `CashFlowCalculator.reconverted`, la segunda rama de `resolvedAmount`: si
necesitas reconvertir un nativo, llama ahí, no copies la conversión. **Desde el mismo día, una fila
suelta también**: `resolvedAmount` y `TransactionItem.chatAmount` (Yala IA) mandan ese cero a la
reconversión, y el clasificador de una fila sin categoría (`TransactionClassificationLogic`) lee el
signo del nativo. La pata real de un gasto de grupo NO: su importe es la síntesis, y es el mismo que
leen quienes no pasan por `resolvedAmount`. El criterio vive en UN sitio,
`CashFlowCalculator.storedConversionIsMissing`, y la síntesis del bridge lo llama; su port en `mcp/`
es `storedConversionMissing` (`summary.ts`, con golden). **«¿Es una pata ajustada?» se pregunta con
`adjustment.isAdjusted(_:)`, nunca comparando su importe con el guardado**: con «mi parte» = 0 y la
pata guardada a 0 los dos coinciden, la fila pasaba por suelta y Yala IA reconvertía el gasto entero
(lo cazó la review del 2026-10-11).
Un calculador nuevo que lea `amountInPreferredCurrency` en su rama «misma divisa» pasa por
`resolvedAmount` o pregunta `CashFlowCalculator.readsStoredAmount`, que es la condición de su primera
rama (misma divisa **y**, o pata ajustada, o convertido escrito). Comparar solo la divisa es el bug:
desde el 2026-10-12 lo usan los siete que sumaban el guardado por su cuenta —tartas y rankings de
Estadísticas, día de la semana, tendencia por necesidad, real del Flujo de caja (`TransactionIndex`),
avisos de informe y `InsightsCalculator`—, con un test por calculador en
`StatisticsCalculatorsZeroConvertedTests`. Ninguno de esos siete pinta «≈»: la marca sigue siendo de
los totales que pasan por `resolvedAmount`. En `mcp/`, `buscar_movimientos` enseña `null` en
`importe_en_divisa_preferida` cuando la conversión no se escribió.

## Un SALDO en el tiempo vale lo que había en cada divisa, por la tasa de esa fecha (2026-10-16)

Decisión de Jürgen («cada día a su tipo de cambio», ticket `panel-balance-chart-contradicts-its-own-figure`): un
saldo a una fecha es el saldo NATIVO de cada divisa ese día × la tasa de ESA fecha; hoy, la regla del saldo vivo
(`LiveBalanceCalculator.convertAtLatestRate`). Todo lo que dibuje o enseñe un saldo pasado pasa por
`BalanceValuation`: la curva agregada (`TrendDataProcessor.fillBalanceBuckets`), la curva por cuenta de
Estadísticas, el hero de un periodo cerrado y el saldo y la curva del widget de inicio. Tres cosas que no se tocan
sin reabrirlo:

- **No sumes cada fila a su tipo (`resolvedAmount`) para un saldo.** Es la regla de los FLUJOS (gasto, ingreso), y
  para un saldo no da ningún valor: con una cuenta en dólares la curva del Panel acababa en ~201K con la cifra en
  179K. El punto de hoy sale de la regla del saldo vivo, no de la tasa del día: así iguala la cifra por construcción.
- **Las tasas de muchas fechas se piden en bloque** (`CurrencyConverting.rateFactors`): una curva de «Todo» pide una
  por día. `CurrencyConverter` la lee con una consulta y aplica la misma escalera que `resolveRates`; si tocas una,
  toca la otra (`CurrencyConverterDailyFactorsTests` compara las dos rutas). Un conformer que envuelva al converter
  (`SnapshotMemoizedConverter`) reenvía `rateFactors`, o el default lo vuelve una consulta por fecha.
- **La tasa de un día se lee a su mediodía local** (`BalanceValuation.rateDay`): las filas se indexan por fecha UTC
  y la medianoche local cae en el día anterior en zonas al este de Greenwich. Un periodo cerrado se valora a su
  CIERRE, no a su último movimiento.

## El saldo de HOY deja fuera lo fechado después de hoy (2026-10-18)

Decisión A de Jürgen (ticket `balance-figure-counts-future-dated-rows-the-curve-never-draws`): un movimiento con fecha
futura no entra en el saldo hasta que llega su fecha, para que cifra y curva digan lo mismo. El corte es UNO,
`LiveBalanceCalculator.TodayCutoff` (por día: cuenta si `date <` final del día de hoy según el calendario), y lo usan el
saldo vivo, el P&L cambiario (viaja en `Breakdown.cutoff`: si el P&L sumara una fila que el saldo no, el FIFO descuadra
y la divisa desaparece), el saldo por cuenta (`AccountBalanceCalculator`), el formulario de cuenta, la curva por cuenta
y la métrica saldo de `TrendDataProcessor` (también con un rango que acaba en el futuro). Tres cosas que no se tocan sin
reabrirlo:

- **Un saldo nuevo de hoy pasa por `TodayCutoff`**, no por `<= now` ni por `interval.contains`: el instante deja fuera
  la foto de hoy a las 12:00, y el intervalo cerrado mete la medianoche de mañana.
- **La salud financiera NO usa el corte** (`asOf: .distantFuture`): su cobertura resta lo pendiente, y lo pendiente ya
  descuenta lo pagado con un movimiento enlazado aunque sea futuro. Con el corte, ese pago no estaba en ningún lado.
- **El widget se rehace al cambiar de día** (`WidgetDataCache.refreshIfBuiltOnAnotherDay`, desde la vuelta a primer
  plano y `.NSCalendarDayChanged`): la extensión solo relee la foto. El conector `mcp/` corta igual
  (`shared-core/src/logic/balances.ts`). Pin: `BalanceFutureDatedCutoffTests`.

## El saldo de UNA cuenta suma sus filas en la divisa de la cuenta (2026-11-05)

`AccountBalanceCalculator` (tarjeta de la cuenta, Ajustes › Cuentas, widgets, formulario, Yala IA) convierte a la
divisa de la cuenta, con la tasa de la fecha de la fila, toda fila cuya divisa no es la de su cuenta, y no escribe nada
(card del receptor de un cambio de divisa, opción C; ticket `cloudsync-account-currency-orphans-receiver-history`).
Esas filas existen: el otro teléfono baja el cambio de divisa de la cuenta y el histórico convertido en páginas
distintas, y lo que solo él tenía se queda en la divisa vieja. Sumadas en crudo, 900 soles contaban como 900 dólares.

- **La regla es la del emisor** (`AccountCurrencyMigrationService`, tasa de la fecha de cada fila): así la cifra del
  intermedio es la que queda cuando la fila llega convertida. Si cambias una, cambia la otra.
- **Solo con divisas del catálogo** (`recognizedCurrencyCode`, sin el fallback a USD de `normalizeCurrencyCode`): una
  divisa vacía o desconocida se suma tal cual. Decidir por `normalizeCurrencyCode` tomaría una desconocida por dólares.
- **No re-expreses las filas en el receptor**: no distingue las que el emisor ya convirtió de las que no conocía, y
  escribir emite con HLC fresco. Lo fija `CloudSync/AccountCurrencyReceiverTests`.

## Un límite del flujo de caja en otra moneda se convierte con el promedio del mes (2026-11-21)

Decisión `tasa` de Jürgen (encargo `2026-11-20-flujo-limites-pagos-planificados-y-moneda`): los pagos planificados de una
línea y su monto fijo en otra moneda se pasan a la moneda del plan con `FlujoTasaDelMes` — mes cerrado, el promedio de sus
días con tasa EXACTA; mes en curso, el de los días que van; mes que viene, la última tasa, siempre con «≈». Sin días
exactos, el promedio de lo arrastrado (≈) y si no, la última (≈). Ya no con la última tasa a secas
(`ScheduledPaymentAmountConversion`, que sigue para lo demás): un mes cerrado cambiaba de límite cada día que se movía el
dólar.

- **Una sola fuente para todas las pantallas**: `FlujoLimiteEnMoneda` (con sus `Fuentes`, que leen las tasas en bloque una
  vez por cálculo con `rateFactors`). El plan, «Cálculo del monto», el detalle, «Cómo se convierte» y el resumen del mes
  salen de ahí; un consumidor nuevo del límite de una línea no convierte por su cuenta.
- **Los pendientes del motor siguen con la última tasa** (`FlujoMotorMesEntrada.ocurrencias`): con el límite al promedio,
  lo que falta de una línea en dólares puede quedar algo por encima o por debajo (la diferencia entre las dos tasas). Aceptado; si molesta, la
  ocurrencia pendiente se convierte con la misma tabla.
- Lo fijan `FlujoLimitesPagosYMonedaTests` (con un conversor cuya última tasa ≠ el promedio: con la regla vieja los casos
  de mes cerrado caen) y `CashFlowScheduledCurrencyTests`.

## Reabrir una fila para que el reparador la recalcule NO es neutro

`isExchangeRateProvisional = true` parece una marca inocente —«que la mire otro»— y no lo es:
`TransactionItem.recalculatePreferredCurrency` **sobrescribe `amountInPreferredCurrency`** con lo que
dé la conversión de HOY, sea cual sea su calidad. Solo el flag distingue exacto de degradado; el monto
se pisa igual.

⇒ **reabrir solo es seguro si el monto guardado ya estaba mal.** Antes de mandar una fila a la cola,
pregunta cuál de sus columnas miente:

| lo que está mal | qué hacer |
|---|---|
| el monto convertido (la conversión falló y se guardó el crudo) | reabrir: recalcular solo puede mejorarlo |
| **solo la tasa** (hubo conversión real y se plantó un `1.0` al lado) | **corregir la tasa en el sitio**, deduciéndola de los montos ya guardados |

Las dos poblaciones caen bajo el mismo criterio de `ExchangeRateRepairLogic.needsRepair`
(`exchangeRate == 1.0` + divisa ajena) y **se distinguen por el cociente**
`amountInPreferredCurrency / amount`: si vale 1, el monto tampoco se convirtió; si no, ése ES el
número que hay que escribir en `exchangeRate` (`rateFromStoredAmounts`).

Tratarlas igual destruye datos buenos, y no en teoría: si la tasa de la fecha de la fila ya no está en
disco, `resolveRates` baja los escalones hasta la **tabla estática**, que es un snapshot congelado
(`ars: 1050.0` en `CurrencyUtils`, a un orden de magnitud del valor de 2025). El monto correcto se va,
y hay camino a que la pérdida sea **permanente**: el pase siguiente ya no cambia nada,
`allFetchesSucceeded` sella la huella futile de `FXRepairQueueLogic` y la cola deja de reintentarlo.

**Y decide QUÉ se emite al canal nube, que es la mitad menos evidente.** Las cuatro columnas de dinero
están en el grupo de coherencia `money` y `DeltaEmitter` expande cualquiera de ellas al grupo entero
con un HLC fresco. Reabrir emite la fila con la tasa envenenada **todavía puesta**: bajo LWW por
unidad, ese barrido le gana a un dispositivo par que ya la hubiera reparado y **difunde el veneno**.
Si vas a tocar una fila envenenada, **corrígela antes de guardar** — lo que viaja es el estado final,
no la intención.

**Un one-shot de reparación se sella solo cuando ha podido mirar.** El flag en `UserDefaults` se marca
aunque el barrido no encontrara nada, y eso está bien **si había corpus**: sobre un store vacío es un
sellado prematuro que deja el daño sin cura para siempre. Y `isImportQuiescent` no basta para saberlo
—vale `true` ANTES de que empiece ningún import (`lastImportDate == nil`), como documenta
`BootSaveGateLogic`—: la quiescencia y la presencia del corpus son preguntas distintas y hacen falta
las dos.

## La marca de aproximado en un total

**El importe agregado casi nunca pasa por el converter.** Cuando la divisa de destino es la preferida
—el caso normal— se suma el `amountInPreferredCurrency` que ya está en disco, convertido el día que
se creó la transacción. Así que «este total es aproximado» se sabe por dos vías y **hacen falta las
dos**:

| rama | fuente de la señal |
|---|---|
| importe guardado | `tx.isExchangeRateProvisional` |
| conversión en vivo | la `RateQuality` que devuelve `convertChecked…` |

- **La señal va separada por lado (ingreso / gasto)**, no una sola por período: el hero de Tendencias
  pinta uno de tres números según la métrica y el del Panel en modo Solo Gastos pinta solo el gasto.
  Con una señal común, un gasto mal convertido le ponía «≈» al total de INGRESOS.
- **La marca es del número que se pinta.** Antes de pasar un `isEstimate:`, comprueba qué agrega ese
  número concreto: marcar de más erosiona la marca igual que no ponerla.
- **El glifo es `≈` y no lleva copy nuevo**: lo antepone `CurrencyFormattingHelper` y lo conduce
  `AmountText.isEstimate`, que ya existía y ya lo usaban los saldos de Grupos. No inventes un rótulo
  paralelo ni una key localizada.
- **La etiqueta de accesibilidad también.** Si el número lleva «≈» en pantalla y su
  `accessibilityLabel` se formatea sin `isEstimate:`, VoiceOver lo lee como exacto: la marca es
  información, y dejarla solo en el glifo la esconde de quien no lo ve.
- **El denominador de la proporción es el número que se MUESTRA.** Cuando ese número es una resta
  —un saldo, un neto— NO uses la suma de magnitudes que lo formó: el contrato de
  `ApproximateMarkThreshold` lo dice («o su valor absoluto cuando el número es una resta») y el
  2026-09-09 se incumplió en `WidgetDataCache.periodBalanceIsApproximate`, que dividía entre
  `Σ|monto|` de todo el histórico. Efecto medido: 400 dudosos sobre un saldo de 500 son el 80 % y
  marcan; sobre una facturación de 300.000 son el 0,13 % y no ⇒ **la marca se perdía justo en quien
  más historial tiene**. El numerador es el caso contrario y no se confunden: ése suma magnitudes
  siempre, porque los errores de dos conversiones distintas no se cancelan. Y el test tiene que
  DISCRIMINAR: dos importes iguales dan el mismo veredicto con las dos reglas.
- **Cuando el importe no sale de UNA fila, su marca tampoco.** Un gasto de grupo bridgeado se
  sintetiza como `pata real + Σ patas de préstamo` (`GroupBridgeStatsAdjustment`), y las de préstamo
  están **suprimidas del recorrido**: su `isExchangeRateProvisional` no lo lee nadie. La magnitud
  dudosa la sirve `approximateMagnitude(_:magnitude:)`, y devuelve **`Σ|patas provisionales|`, no el
  neto marcado** — que es el contrato del numerador, escrito con esta misma pareja. Marcar el neto
  falla en las dos direcciones y las dos están medidas (2026-09-09): con mi parte pequeña
  (1.000 de 10.000, 9.000 prestados dudosos sobre un mes de 26.000) se queda en 3,8 % y **no marca**
  un mes con un tercio de aritmética dudosa; con mi parte grande (9.700 de 10.000, 300 dudosos sobre
  10.300) da 94 % y **marca el mes entero por 300** — en el límite, dos céntimos. Regla corta: **el
  numerador cuenta la incertidumbre que ENTRÓ, el denominador el número que SALE.**
- **El saldo vivo y el P&L cambiario también siguen el umbral, desde el 2026-10-12** (decisión B de
  Jürgen, `dos-criterios-de-aproximado-en-la-misma-pantalla`; sustituye al OR por divisa del
  2026-09-08). El «≈» significa una sola cosa en el Panel: la parte dudosa pesa en el número.
  `LiveBalanceCalculator` usa `Σ|convertido de divisas dudosas|` / `|saldo mostrado|`, y
  `FXPnLLogic.Summary.isApproximate`, `Σ|pnl de filas dudosas|` / `|P&L total|`. Consecuencia
  aceptada: 30 USD con la tasa caducada ya no marcan un saldo de 42.000 €; su fila del desglose sí.
  **Las filas por divisa siguen marcándose solas** (`convertedIsApproximate`, `CurrencyRow.isApproximate`),
  y la nota del P&L que explica el glifo sale si alguna fila lo lleva (`hasApproximateRow`), no si
  lo lleva el total. Pin: `ApproximateMarkPanelCoherenceTests`.
- **El copy no trae «≈» propio.** El de «Ver por moneda» (`breakdownRowConvertedFormat`) lo traía y
  con la tasa dudosa salía «≈ ≈» (quitado el 2026-10-12 en las 16 locales, `约` de zh-Hans incluido;
  pin `LiveAnchorBreakdownGlyphTests`). Quedan dos con glifo fijo que hoy no colisionan:
  `stats.insights.need.dailyFormat` y el `"≈ "` a mano de `TransactionDetailSheet`. Si les llega un
  `isEstimate:`, quita antes el del copy.
- `isEstimate` en los saldos de **Grupos** significa otra cosa —«hubo conversión», no «la tasa era
  mala»— y es una decisión de producto anterior. Es un superconjunto de la nueva, así que no miente;
  no la unifiques sin decisión del owner.

## Al tocar esto, mide

Un verde no prueba nada aquí: hasta el 2026-09-03 **53 pruebas tocaban FX y ninguna podía ponerse
roja** por el bug de la fila parcial, porque ningún fixture omitía una divisa. Antes de dar por bueno
un cambio, **muta y exige rojo** — y el fixture tiene que poder construir la fila incompleta, la fila
de ayer y la tasa cero, o la suite es ciega al único modo en que este módulo falla.
- **`CurrencyConverter.shared` recibe el almacén antes de la primera espera del arranque (2026-12-23, YAL-730).** El Panel calcula mientras `AppBootstrapper.bootstrap` sigue, y sin almacén el conversor usa la tabla de reserva: el saldo salía a 3,72 en vez de a 3,55 y nada lo recalculaba hasta navegar. Lo fija `PanelAlAbrirConversionTests`.

## Un monto imposible no llega a `Decimal(_:)`

`Decimal(Double)` **cierra la app** con un infinito y da NaN, sin avisar, con un `Double` desde ~1e145. Un NaN cierra
después `lowerBound...upperBound` y también Swift Charts. Los dos salieron en 2.3.1 de un campo de monto sin tope
(YALA-IOS-1H y 1J, 2026-12-22). La definición es una, `AmountInputHelper.representable`:

- lo escrito pasa por `AmountInputHelper.parseDecimal`, que lee lo imposible como 0;
- un saldo o una curva suma `TransactionItem.summableAmount`, nunca `Decimal(tx.amount)`;
- un rango de gráfico se arma solo con valores finitos.

## La tarjeta de ganancia o pérdida cambiaria del Panel (YAL-775 y YAL-794, Jürgen, 27 y 28-dic-2026)

- **Una transferencia con otra moneda al otro lado es una compra o una venta de divisa** (`FXPnLLogic`): la pata que entra
  abre lote al cambio de esa transferencia y la que sale consume los lotes más antiguos, como un gasto. Entre cuentas de la
  misma divisa, y sin la otra pata, no cuenta. Saltarse una de las dos descuadra los lotes con el saldo y la tarjeta
  desaparece del Panel.
- **La «X» guarda el tipo de cambio de cada divisa, no la ganancia** (`FXPnLDismissal`): vuelve si el de la divisa que la
  protagoniza se mueve un 2 % o más, en cualquier sentido. Un movimiento de dinero no la devuelve. Al volver se olvida ese
  cierre, o una tasa que ronda el 2 % la haría entrar y salir sola. Vive en este teléfono; «Vaciar datos» lo borra.
