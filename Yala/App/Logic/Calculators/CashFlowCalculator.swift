//
//  CashFlowCalculator.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import Foundation

struct CashFlowData: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let income: Double
    let expense: Double
    let net: Double
    /// Magnitud dudosa de ESTE bucket, por lado (lote L19, YAL-70): `Σ|parte dudosa|` de lo que entró en él. Se guarda
    /// la magnitud y no el «≈» para que quien agrupa buckets (`CashFlowSmallBinner`) sume y vuelva a medir, en vez de
    /// marcar la barra entera porque un día lo estaba.
    var incomeApproximateMagnitude: Double = 0
    var expenseApproximateMagnitude: Double = 0

    /// La marca de cada número del bucket, con el umbral común: numerador en magnitudes, denominador el número que se
    /// pinta (el neto es una resta, así que su valor absoluto).
    var incomeIsApproximate: Bool {
        ApproximateMarkThreshold.marks(approximate: incomeApproximateMagnitude, total: abs(income))
    }
    var expenseIsApproximate: Bool {
        ApproximateMarkThreshold.marks(approximate: expenseApproximateMagnitude, total: abs(expense))
    }
    var netIsApproximate: Bool {
        ApproximateMarkThreshold.marks(
            approximate: incomeApproximateMagnitude + expenseApproximateMagnitude, total: abs(net)
        )
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.date == rhs.date
            && lhs.income == rhs.income
            && lhs.expense == rhs.expense
            && lhs.net == rhs.net
            && lhs.incomeApproximateMagnitude == rhs.incomeApproximateMagnitude
            && lhs.expenseApproximateMagnitude == rhs.expenseApproximateMagnitude
    }
}

struct CashFlowSummary: Equatable {
    let totalIncome: Double
    let totalExpense: Double
    let netFlow: Double
    let chartData: [CashFlowData]
    let currencyCode: String

    /// Si algún INGRESO agregado aquí salió de una tasa que no era la de su día.
    ///
    /// **Va separado del gasto porque las pantallas no siempre pintan la suma.** El hero de
    /// Tendencias muestra uno de tres números según la métrica elegida (`heroKPIValue`), y el del
    /// Panel en modo Solo Gastos muestra solo el gasto: una única señal OR'd sobre todo el período
    /// le ponía «≈» a un total de ingresos por culpa de un gasto mal convertido, sobre un número en
    /// el que no hubo ninguna conversión.
    ///
    /// Se enciende por dos vías, y hacen falta las dos porque la mayoría de los importes **no pasan
    /// por el converter**: cuando la divisa de destino es la preferida se lee el
    /// `amountInPreferredCurrency` ya guardado, y entonces quien sabe si aquella conversión fue
    /// aproximada es el flag de la propia transacción.
    ///
    /// **No es un OR desde el 2026-09-08**: pide que el importe aproximado PESE sobre su lado. El
    /// criterio es `ApproximateMarkThreshold`, compartido con el hero del Panel.
    let incomeAmountsAreApproximate: Bool

    /// Lo mismo para los GASTOS.
    let expenseAmountsAreApproximate: Bool

    /// Para el número que agrega los dos lados (`netFlow`, el «Disponible» del Panel).
    ///
    /// **No es el OR de los dos lados, y esa era una regresión real** (cazada por la review
    /// adversarial del 2026-09-08 antes de mergear). Con umbrales por lado, un ingreso de 1.000.000
    /// con 49.000 aproximados no marca —4,9 %— y un gasto exacto de 999.000 tampoco; el neto que se
    /// pinta es **1.000**, con una incertidumbre 49 veces mayor que el propio número, y salía sin
    /// «≈». El neto necesita su propio cociente: la incertidumbre de los dos lados **sumada** contra
    /// el número que de verdad se muestra.
    let amountsAreApproximate: Bool

    /// La marca del número que se pinta de este resumen según la métrica: ingresos, gastos o el neto (lote L19,
    /// YAL-71). La comparten la cifra del período y la del período ANTERIOR («vs»), que es otro resumen con sus propias
    /// señales: así el importe anterior viaja con la marca de SU período, no con la del actual.
    func isApproximate(showing mode: TrendType?) -> Bool {
        switch mode {
        case .income:            return incomeAmountsAreApproximate
        case .expense:           return expenseAmountsAreApproximate
        case .balance, .none:    return amountsAreApproximate
        }
    }
}

struct CashFlowCalculator {

    /// El importe de UNA transacción en `currencyCode`, con signo, y la magnitud dudosa que lleva
    /// dentro (numerador de `ApproximateMarkThreshold`).
    ///
    /// **Es la regla única para sumar importes en la divisa principal**, y la comparten este
    /// calculador y el resumen de Registros (`RecordsViewModel.calculateSummary`). Registros solo
    /// tenía la primera rama y sumaba el `amountInPreferredCurrency` guardado aunque se hubiera
    /// guardado en OTRA divisa preferida (ticket `records-summary-mixes-preferred-currencies`).
    ///
    /// Dos ramas, porque saben cosas distintas:
    /// - **la fila se convirtió a esta misma divisa al guardarse** → se lee el monto guardado, y la
    ///   duda es la del `adjustment` (en un gasto de grupo, `Σ|patas provisionales|`);
    /// - **se convirtió a otra, o la conversión no llegó a escribirse** → se reconvierte desde el
    ///   nativo ajustado con la tasa de su fecha, y la duda es la de ESTA conversión.
    ///
    /// Un `amountInPreferredCurrency == 0` con nativo distinto de 0 no es un importe: es una
    /// conversión ausente (`storedConversionIsMissing`). Leído tal cual, un movimiento suelto contaba
    /// 0 y sin «≈» (ticket `resolved-amount-trusts-a-zero-converted-amount`). La pata real de un gasto
    /// de grupo NO: su importe es la síntesis de `GroupBridgeStatsAdjustment`, que ya reconvierte cada
    /// pata sin convertir (#460), y es el mismo número que leen los calculadores que no pasan por aquí.
    static func resolvedAmount(
        _ tx: TransactionItem,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting
    ) -> (value: Double, approximateMagnitude: Double) {
        if readsStoredAmount(tx, currencyCode: currencyCode, adjustment: adjustment) {
            let value = adjustment.amountInPreferredCurrency(tx)
            // Aquí no hay conversión que juzgar: el monto se convirtió al guardarse. En un gasto de
            // grupo `value` es el NETO de varias patas, y la magnitud dudosa que hay detrás
            // —`Σ|patas provisionales|`— puede ser mayor que él; el flag de la fila describiría solo
            // una de las patas, y la de préstamo ni siquiera pasa por aquí.
            return (value, adjustment.approximateMagnitude(tx, magnitude: abs(value)))
        }
        // `adjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto).
        // Esta rama NO pregunta al `adjustment` por la duda: el número se acaba de reconvertir desde
        // el nativo, así que su calidad es la de ESA conversión y no la de las tasas con las que se
        // sellaron las patas.
        // Salvo la de una devolución en otra moneda, que se convirtió antes para restarla y ya va dentro del nativo.
        let native = adjustment.amount(tx)
        let result = reconverted(native, from: tx.currencyCode, to: currencyCode, on: tx.date, converter: converter)
        let nativeDoubt = adjustment.approximateNativeMagnitude(tx)
        guard nativeDoubt > 0 else { return result }
        let doubt = reconverted(nativeDoubt, from: tx.currencyCode, to: currencyCode, on: tx.date, converter: converter)
        return (result.value, result.approximateMagnitude + abs(doubt.value))
    }

    /// `true` si el importe de `tx` en `currencyCode` se LEE del guardado
    /// (`adjustment.amountInPreferredCurrency`) en vez de reconvertirse desde el nativo: es la primera
    /// rama de `resolvedAmount`. La fila se convirtió a esta misma divisa al guardarse, y o es una pata
    /// ajustada de un gasto de grupo (su importe es la síntesis) o su convertido sí se escribió.
    ///
    /// Los calculadores que suman el guardado por su cuenta —tartas y rankings de Estadísticas, día de la
    /// semana, tendencia por necesidad, real del Flujo de caja, avisos de informe, Observaciones—
    /// preguntan aquí en vez de comparar solo la divisa: comparando solo la divisa, un movimiento con la
    /// conversión sin escribir contaba 0 (card `tablero-las-tartas-y-rankings-de-estadisticas-si-985z`).
    static func readsStoredAmount(
        _ tx: TransactionItem,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment
    ) -> Bool {
        tx.preferredCurrencyCode == currencyCode
            && (adjustment.isAdjusted(tx) || !storedConversionIsMissing(tx))
    }

    /// `true` si el `amountInPreferredCurrency` guardado de `tx` no es un importe sino una conversión
    /// que no se escribió: **0 con un nativo distinto de 0** (una fila que llegó incompleta por sync,
    /// o que se creó sin contexto de tasas). Ninguna tasa usable convierte un importe no nulo en cero
    /// —«una tasa inservible es una tasa AUSENTE» (`currency-fx.md`)—, así que se reconvierte.
    ///
    /// Es el criterio ÚNICO: lo usan `resolvedAmount`, `TransactionItem.chatAmount` (Yala IA) y la
    /// síntesis de un gasto de grupo (`GroupBridgeStatsAdjustment`). Su port en `mcp/` es
    /// `storedConversionMissing` (`mcp/src/logic/summary.ts`).
    static func storedConversionIsMissing(_ tx: TransactionItem) -> Bool {
        tx.amountInPreferredCurrency == 0 && tx.amount != 0
    }

    /// Un importe NATIVO reconvertido a `currencyCode` con la tasa de `date`, con su signo, y la
    /// magnitud dudosa de esa conversión (toda, si la tasa no es exacta; cero si lo es).
    ///
    /// Es la segunda rama de `resolvedAmount`, sacada aparte para que la síntesis de un gasto de
    /// grupo (`GroupBridgeStatsAdjustment.build`) reconvierta una pata cuyo importe guardado no se
    /// puede creer con **la misma** regla, y no con una copia.
    static func reconverted(
        _ native: Double,
        from: String,
        to currencyCode: String,
        on date: Date,
        converter: CurrencyConverting
    ) -> (value: Double, approximateMagnitude: Double) {
        // Convert using the transaction's date for accurate historical rate.
        let outcome = converter.convertChecked(
            AmountInputHelper.representable(abs(native)) ?? 0,
            from: from,
            to: currencyCode,
            on: date
        )
        // Restore sign from the native amount.
        let magnitude = NSDecimalNumber(decimal: outcome.amount).doubleValue
        let value = (native < 0) ? -magnitude : magnitude
        return (value, outcome.quality.isExact ? 0 : magnitude)
    }

    static func calculateCashFlow(
        transactions: [TransactionItem],
        interval: DateInterval,
        grouping: TrendGrouping,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> CashFlowSummary {

        let calendar = Calendar.current
        var groupedData: [Date: (income: Double, expense: Double)] = [:]
        // Magnitud dudosa de cada bucket, por lado (lote L19, YAL-70).
        var groupedApproximate: [Date: (income: Double, expense: Double)] = [:]

        var totalIncome: Double = 0
        var totalExpense: Double = 0
        // Numerador y denominador del umbral, los dos en MAGNITUDES sumadas y NO en netos.
        //
        // `totalIncome`/`totalExpense` no sirven de denominador porque llevan signo: un reembolso
        // los encoge, y con ellos el cociente se dispara o se anula según qué transacción llevara el
        // flag. Y el numerador con signo es peor todavía: dos aproximaciones opuestas se cancelan y
        // el número sale limpio justo cuando menos lo está. Es la conclusión a la que ya llegó
        // `FXPnLLogic` con su `exposedBase`.
        var incomeApproximateMagnitude: Double = 0
        var incomeTotalMagnitude: Double = 0
        var expenseApproximateMagnitude: Double = 0
        var expenseTotalMagnitude: Double = 0

        // 1. Process Transactions and Accumulate
        for tx in transactions {
            // Ajustes de saldo y transferencias fuera (mueven el saldo, no el flujo: las dos patas de una
            // transferencia llevan `balanceAdjustmentType`). Un movimiento SIN categoría sí entra, por su signo
            // (`TransactionClassificationLogic`, decisión de Jürgen del 2026-09-06): hasta el 2026-10-23 se descartaba
            // aquí y el widget y el resumen de Observaciones daban otro mes que Registros y Tendencias.
            guard tx.balanceAdjustmentType == nil else { continue }
            // Excluir patas de préstamo derivadas del bridge: son un préstamo, no ingreso/gasto
            // propio — así se mata el "ingreso fantasma" +lent y el neto queda en -myShare.
            guard !adjustment.isSuppressed(tx) else { continue }

            // Importe en la divisa de destino y su magnitud dudosa, con la regla compartida con el
            // resumen de Registros (`resolvedAmount`).
            let resolved = resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            )
            let val = resolved.value
            let approximate = resolved.approximateMagnitude

            let isIncome = TransactionClassificationLogic.isIncome(tx)
            let magnitude = abs(val)
            if isIncome {
                incomeTotalMagnitude += magnitude
                incomeApproximateMagnitude += approximate
            } else {
                expenseTotalMagnitude += magnitude
                expenseApproximateMagnitude += approximate
            }

            // Date Grouping key
            let dateKey = grouping.dateKey(for: tx.date, calendar: calendar)

            // Accumulate in Group
            var currentApproximate = groupedApproximate[dateKey] ?? (0.0, 0.0)
            if isIncome {
                currentApproximate.income += approximate
            } else {
                currentApproximate.expense += approximate
            }
            groupedApproximate[dateKey] = currentApproximate

            var current = groupedData[dateKey] ?? (0.0, 0.0)
            if isIncome {
                current.income += val
                totalIncome += val
            } else {
                // Expenses are negative signed values.
                // We want positive magnitude for the "Expense" bar/total.
                // Subtracting a negative value adds to the magnitude.
                // Subtracting a positive value (refund) reduces the magnitude.
                current.expense -= val
                totalExpense -= val
            }
            groupedData[dateKey] = current
        }

        // 2. Generate Chart Data (filling gaps)
        var chartData: [CashFlowData] = []
        var currentDate = interval.start

        let component = grouping.calendarComponent

        while currentDate < interval.end {
            let keyDate = grouping.dateKey(for: currentDate, calendar: calendar)

            let values = groupedData[keyDate] ?? (0.0, 0.0)
            let net = values.income - values.expense
            let approximates = groupedApproximate[keyDate] ?? (0.0, 0.0)

            chartData.append(
                CashFlowData(
                    date: keyDate,
                    income: values.income,
                    expense: values.expense,
                    net: net,
                    incomeApproximateMagnitude: approximates.income,
                    expenseApproximateMagnitude: approximates.expense
                ))

            // Increment date
            guard let next = calendar.date(byAdding: component, value: 1, to: currentDate) else {
                break
            }
            currentDate = next
            // Safety break if loop goes infinite (e.g. component issue)
            if currentDate <= keyDate { break }
        }

        let netFlow = totalIncome - totalExpense

        return CashFlowSummary(
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            netFlow: netFlow,
            chartData: chartData,
            currencyCode: currencyCode,
            incomeAmountsAreApproximate: ApproximateMarkThreshold.marks(
                approximate: incomeApproximateMagnitude, total: incomeTotalMagnitude
            ),
            expenseAmountsAreApproximate: ApproximateMarkThreshold.marks(
                approximate: expenseApproximateMagnitude, total: expenseTotalMagnitude
            ),
            // El neto: incertidumbre de los DOS lados sumada, contra el número que se muestra.
            amountsAreApproximate: ApproximateMarkThreshold.marks(
                approximate: incomeApproximateMagnitude + expenseApproximateMagnitude,
                total: netFlow
            )
        )
    }
}
