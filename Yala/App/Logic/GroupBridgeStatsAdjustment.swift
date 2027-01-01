//
//  GroupBridgeStatsAdjustment.swift
//  Yala
//
//  SSOT pure-logic para proyectar los gastos de grupo BRIDGEADOS a "mi parte" (neto) en la
//  capa de agregación de estadísticas — SIN persistencia nueva ni cambio de schema/wire.
//
//  PROBLEMA. El bridge Caso A (yo pago un gasto del grupo) crea DOS `TransactionItem` con el
//  mismo `splitExpenseID`:
//    · pata REAL en mi cuenta: `amount = -total` (subcat/tags manuales del usuario),
//    · pata VIRTUAL "lent" en la cuenta de sistema "Grupos": `amount = +lent (= total - myShare)`
//      con subcategoría de sistema `loanToGroups` (income) y SIN tags.
//  El neto de la pareja es `-total + lent = -myShare`, pero ese neto NO vive en ninguna fila:
//  la pata real (que porta los tags/subcat) vale `-total`. Como TODA calculadora de gasto lee
//  `amount`/`amountInPreferredCurrency` de esa fila, un gasto de S/300 del que me tocan S/100
//  aparece inflado a S/300 (y la lent como un +S/200 de "ingreso fantasma" en CashFlow).
//  `splitMyValue` NO sirve: es un valor contextual polimórfico (%, personas, partes, exacto),
//  no dinero, y se muestra en la UI de split personal.
//
//  LÍNEAS DE TU PARTE (Grupos B). Con la receta, las líneas que no son la ancla viven en «Grupos» (`-x`, con su
//  categoría) y el préstamo engorda en lo que suman, así que la pata real netea a la línea ancla con la misma fórmula.
//  Una recarga es un par de transferencia: sus patas no entran en el neteo (ver `build`). Lo por cobrar de una venta
//  tampoco (lleva tipo), y lo cobrado (card 10) es un ingreso suelto con la fecha del pago: tampoco se netea.
//
//  SOLUCIÓN. Netear la pareja por `splitExpenseID` en la capa de agregación:
//    · a la pata REAL se le atribuye `-myShare` (= `real.amount + Σ patas de préstamo`),
//    · las patas de préstamo (income-direction) se SUPRIMEN en superficies income-aware
//      (matan el ingreso fantasma y mantienen el neto correcto).
//  Los splits PERSONALES ya guardan `amount = mi parte`, así que NO se tocan (no bridgeados).
//
//  IDENTIFICACIÓN ROBUSTA A HIDRATACIÓN LAZY. Las relaciones `account`/`subcategory`/`category`
//  de `TransactionItem` son CloudKit-lazy (pueden venir `nil` en cold-start con sync). Por eso:
//    · si CUALQUIER pata del grupo no hidrató su `account` → el grupo NO se toca (transitorio),
//    · la pata de préstamo se detecta por el SIGNO del monto (`amount > 0`, escalar nunca-lazy),
//      NO por `category?.isIncome` (relación lazy),
//    · el rol de subcategoría SOLO se consulta para desambiguar una pata de préstamo SUELTA
//      (sin hermana de costo) de un "saldo inicial: me deben" — ambos `+income` — con skip-if-nil.
//
//  LA INCERTIDUMBRE VIAJA CON EL MONTO. Quien sume `amountInPreferredCurrency(_:)` NO puede leer el
//  `isExchangeRateProvisional` de la fila: ese flag describe UNA pata y el monto son varias, y la
//  pata de préstamo está suprimida del recorrido. El accessor es
//  `approximateMagnitude(_:magnitude:)`, que devuelve `Σ|patas provisionales|` — obligatorio en los
//  numeradores de `ApproximateMarkThreshold` (HeroBucketsCalculator, CashFlowCalculator rama «misma
//  divisa», RecordsViewModel.calculateSummary, WidgetDataCache.buildPeriodSummary).
//
//  UN IMPORTE GUARDADO QUE NO SE PUEDE CREER SE RECONVIERTE. Si una pata trae su importe convertido
//  a 0 (con nativo distinto de 0) o guardado en otra divisa preferida que la pata real, sumarlo tal
//  cual da el importe del grupo entero, y sin «≈». Esa pata se reconvierte desde su nativo con la
//  regla de `CashFlowCalculator.resolvedAmount` (`preferredContribution(of:in:converter:)`).
//
//  DEVOLUCIONES DE UN GASTO (propuesta E, 2.4). La misma forma, con otra unión: el gasto y sus devoluciones llevan el mismo
//  `refundBagID`. El gasto pasa a valer «mi parte» en su fecha y cada devolución enlazada se suprime, venga del mes que
//  venga: un yape de enero baja diciembre. Por eso se buscan en TODO el historial (`build(from:context:)`), no solo en las
//  filas recibidas. Cuál es el gasto lo decide `BolsaDelGastoLogic`. Va DESPUÉS del neteo de grupos y no lo cambia.
//
//  CONSUMIDORES (mantener sincronizado — un consumidor de gasto que olvide cablearse vuelve a
//  inflar el Caso A). Expense-magnitude: TagSpending / TopSpendingCategories / TopSubcategories /
//  Weekday / DailySpending / PivotTable / CashFlowProjection calculators; BudgetsViewModel;
//  InsightsCalculator (highest/need); WidgetDataCache; FullFinancialContextBuilder;
//  ReportNotificationService (topCategory). Income-aware (accessor COMBINADO + suppress):
//  CashFlowCalculator; StatisticsViewModel.calculateTotals; TrendDataProcessor; HeroBucketsCalculator;
//  SankeyFlowCalculator; RecordsViewModel.calculateSummary; ReportNotificationService (totals);
//  WidgetDataCache (periodSummary/cashFlowByDay); FullFinancialContextBuilder.buildPeriods;
//  FinancialScoreCalculator; InsightsCalculator (period + groupContext.totalShared); AnomalyDetection.
//  Distribución por comercio y por cuenta: RepartoPorComercioYCuenta.
//  NUNCA ajustar: LiveBalanceCalculator / BalanceTrendCalculator (los saldos reflejan montos reales).
//

import Foundation
import SwiftData

struct GroupBridgeStatsAdjustment {

    private struct AdjustedAmounts {
        let native: Double
        let preferred: Double
        /// `Σ|contribución en divisa preferida|` de las patas provisionales que se sumaron para
        /// formar `preferred`. **Magnitudes, nunca el neto.** Ver `approximateMagnitude(_:magnitude:)`.
        let approximatePreferred: Double
        /// Lo mismo en la divisa del movimiento: una devolución que llegó en otra moneda se convirtió para restarla. En un
        /// gasto de grupo es 0: sus patas van en la misma divisa.
        var approximateNative: Double = 0
    }

    /// Por id de la pata REAL Caso A: montos ajustados (`native`/`preferred`) = `-myShare`.
    private let adjustedReal: [PersistentIdentifier: AdjustedAmounts]
    /// Patas de préstamo derivadas a EXCLUIR en superficies income-aware.
    private let suppressed: Set<PersistentIdentifier>
    /// De lo excluido, los cobros de una venta «Me están devolviendo»: el Flujo de caja los nombra aparte (YAL-740).
    private let saleRepayments: Set<PersistentIdentifier>

    /// Por id del gasto con devoluciones: lo que le queda, SIN el neteo de grupos (para lo que mira cuentas).
    private let refundedExpenses: [PersistentIdentifier: AdjustedAmounts]
    /// Las devoluciones enlazadas a un gasto que ya está en el teléfono.
    private let linkedRefunds: Set<PersistentIdentifier>

    // `nonisolated`: solo asigna datos Sendable → usable desde el inicializador nonisolated de
    // `none` y como valor de default-param (que se chequea en contexto nonisolated bajo
    // SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor). Los accessors que leen props `@Model` sí son MainActor.
    nonisolated private init(
        adjustedReal: [PersistentIdentifier: AdjustedAmounts], suppressed: Set<PersistentIdentifier>,
        saleRepayments: Set<PersistentIdentifier> = [],
        refundedExpenses: [PersistentIdentifier: AdjustedAmounts] = [:], linkedRefunds: Set<PersistentIdentifier> = []
    ) {
        self.adjustedReal = adjustedReal
        self.suppressed = suppressed
        self.saleRepayments = saleRepayments
        self.refundedExpenses = refundedExpenses
        self.linkedRefunds = linkedRefunds
    }

    /// Identidad: no cambia nada. Default para callers/tests no cableados (byte-idéntico al previo).
    nonisolated static let none = GroupBridgeStatsAdjustment(adjustedReal: [:], suppressed: [])

    // MARK: - Accessors

    /// Monto SIGNED nativo para stats: `-myShare` para la pata real Caso A; original en el resto.
    func amount(_ tx: TransactionItem) -> Double {
        adjustedReal[tx.persistentModelID]?.native ?? tx.amount
    }

    /// Monto SIGNED en moneda preferida para stats.
    func amountInPreferredCurrency(_ tx: TransactionItem) -> Double {
        adjustedReal[tx.persistentModelID]?.preferred ?? tx.amountInPreferredCurrency
    }

    /// `true` si la TX es la pata REAL de un gasto de grupo proyectada a "mi parte". Pregúntalo así y no
    /// comparando `amountInPreferredCurrency(_:)` con el guardado: con "mi parte" = 0 y la pata guardada
    /// a 0 los dos valores coinciden y la fila parecía suelta.
    func isAdjusted(_ tx: TransactionItem) -> Bool {
        adjustedReal[tx.persistentModelID] != nil
    }

    /// `true` si la TX es el cobro de una venta «Me están devolviendo»: sube la cuenta y no es ingreso.
    func isSaleRepayment(_ tx: TransactionItem) -> Bool {
        saleRepayments.contains(tx.persistentModelID)
    }

    /// `true` si la TX es una pata de préstamo derivada que NO debe contarse como ingreso/gasto
    /// en superficies income-aware (mata el "ingreso fantasma" +lent).
    func isSuppressed(_ tx: TransactionItem) -> Bool {
        suppressed.contains(tx.persistentModelID)
    }

    /// `true` si la TX es una devolución enlazada a su gasto: sube su cuenta y resta en la fecha del gasto, no en la suya.
    func isLinkedRefund(_ tx: TransactionItem) -> Bool {
        linkedRefunds.contains(tx.persistentModelID)
    }

    /// `true` si la TX es un gasto con devoluciones: para estadísticas vale «mi parte».
    func isRefundedExpense(_ tx: TransactionItem) -> Bool {
        refundedExpenses[tx.persistentModelID] != nil
    }

    /// El tamaño de `value` (el importe ajustado de `tx`, con su signo) para quien suma gastos sin signo: etiquetas, día de
    /// la semana, sugerencias de Yala IA. Es `abs`, salvo en un gasto con devoluciones: si quedó a favor, resta. Manda el
    /// signo de `value` y no el nativo: con la devolución en otra moneda, los dos pueden ir al revés.
    func magnitude(_ value: Double, of tx: TransactionItem) -> Double {
        isRefundedExpense(tx) ? 0 - value : abs(value)
    }

    /// `true` si hay algún gasto con devoluciones enlazadas.
    var hasRefunds: Bool { !linkedRefunds.isEmpty }

    /// Solo las devoluciones, sin el neteo de grupos. Es lo que usan las cifras de UNA cuenta (su ficha y su tarjeta en
    /// «Solo gastos»), que cuentan enteros los gastos de grupo.
    var refundsOnly: GroupBridgeStatsAdjustment {
        var ajustes = refundedExpenses
        for id in linkedRefunds {
            ajustes[id] = AdjustedAmounts(native: 0, preferred: 0, approximatePreferred: 0)
        }
        return GroupBridgeStatsAdjustment(
            adjustedReal: ajustes, suppressed: linkedRefunds,
            refundedExpenses: refundedExpenses, linkedRefunds: linkedRefunds)
    }

    /// La duda de `amount(_:)`, en la divisa del movimiento: lo que salió de convertir una devolución que llegó en otra
    /// moneda con una tasa aproximada. 0 en todo lo demás, que en su propia divisa es exacto.
    func approximateNativeMagnitude(_ tx: TransactionItem) -> Double {
        adjustedReal[tx.persistentModelID]?.approximateNative ?? 0
    }

    /// Hermano de `amountInPreferredCurrency(_:)` para el **numerador** de
    /// `ApproximateMarkThreshold`: cuánta magnitud dudosa hay detrás del importe que aquel devuelve.
    ///
    /// **Existe porque el importe sintetizado no es de una sola fila.** La pata de préstamo está
    /// SUPRIMIDA del recorrido, así que su `isExchangeRateProvisional` no lo lee nadie — y sin
    /// embargo su monto sí entra en el número que se muestra. Un gasto de grupo con la pata real
    /// exacta (−1.000) y la de préstamo provisional (+900) se contaba como 100 % exacto, cuando el
    /// 90 % de la aritmética que produjo esos −100 salió de una tasa dudosa. Importa más desde el
    /// 2026-09-08 (`approximate-mark-ors-over-whole-period`): el importe entra en un **cociente**,
    /// así que una atribución mal hecha no solo se pierde — desplaza el umbral del bucket entero.
    ///
    /// **Devuelve `Σ|patas provisionales|`, NO el neto marcado.** Es el contrato explícito de
    /// `ApproximateMarkThreshold`, con este mismo ejemplo: «un gasto de 1.000 y un reembolso de 900,
    /// los dos con tasa dudosa, no dejan 100 de incertidumbre: dejan 1.900». Un gasto de grupo es
    /// justo esa resta, y marcar el neto falla en las **dos** direcciones — medido:
    ///
    /// - **Se queda corto** cuando mi parte es pequeña: viaje, adelanto el hotel de 10 personas
    ///   (10.000, mi parte 1.000, préstamo 9.000 con tasa dudosa) y el resto del mes son 25.000
    ///   exactos. Con el neto, 1.000/26.000 = 3,8 % ⇒ sin marca, con un tercio de la aritmética
    ///   dudosa. Con magnitudes, 9.000/26.000 = 34,6 % ⇒ marca.
    /// - **Se pasa** cuando mi parte es grande: cena de dos, 10.000, mi parte 9.700, préstamo 300
    ///   con tasa dudosa, mes de 10.300. Con el neto, 9.700/10.300 = 94 % ⇒ marca el mes entero por
    ///   300 dudosos. En el límite, dos céntimos dudosos marcarían el mes — que es exactamente la
    ///   erosión que el umbral vino a evitar.
    ///
    /// - Parameter magnitude: la magnitud que el llamador está sumando al DENOMINADOR de esa misma
    ///   TX. Solo se usa para las filas sin ajuste (ahí el numerador es esa misma magnitud, o cero);
    ///   pedirla en vez de recalcularla es lo que mantiene numerador y denominador en la misma
    ///   unidad que el importe que el llamador suma (`CashFlowCalculator.resolvedAmount` le pasa
    ///   `abs(value)`).
    func approximateMagnitude(_ tx: TransactionItem, magnitude: Double) -> Double {
        if let ajustada = adjustedReal[tx.persistentModelID] { return ajustada.approximatePreferred }
        return tx.isExchangeRateProvisional ? magnitude : 0
    }

    /// Accessor COMBINADO obligatorio en superficies income-aware (income/expense/net): `nil` ⇒
    /// SKIP la TX. Imposible ajustar-el-gasto-sin-suprimir-la-lent (invertiría el neto).
    func incomeAwareNative(_ tx: TransactionItem) -> Double? {
        isSuppressed(tx) ? nil : amount(tx)
    }

    func incomeAwarePreferred(_ tx: TransactionItem) -> Double? {
        isSuppressed(tx) ? nil : amountInPreferredCurrency(tx)
    }

    // MARK: - Build

    /// Construye la proyección desde el set MÁS AMPLIO disponible (con AMBAS hermanas presentes,
    /// antes de filtros por cuenta/tag) para cerrar el edge "un filtro por cuenta real deja fuera
    /// la hermana lent". El consumo se hace desde el subset filtrado; la clave es
    /// `PersistentIdentifier` (estable aunque el subset provenga de otro fetch).
    ///
    /// - Parameter loanToGroupsSubcatIDs: ids de la(s) subcategoría(s) "Préstamo a grupos". Se usa
    ///   SOLO para desambiguar una pata de préstamo SUELTA (sin hermana de costo) de un "saldo
    ///   inicial: me deben" (ambos `+income`). En el caso común (hay pata de costo) basta el signo.
    ///   Vacío ⇒ las patas sueltas se conservan (comportamiento previo — sin falsos positivos).
    ///
    /// - Parameter converter: solo se consulta para reconvertir una pata cuyo importe guardado no se
    ///   puede creer (ver `storedPreferred(_:isUsableIn:)`). En el caso normal no se llama nunca.
    ///
    /// - Parameter refundRows: las filas con `refundBagID` de TODO el historial, sin las que esperan su borrado. `nil` = se
    ///   buscan en `transactions` (tests, y el respaldo si la lectura falla).
    static func build(
        from transactions: [TransactionItem],
        loanToGroupsSubcatIDs: Set<PersistentIdentifier> = [],
        personLoanLegIDs: Set<PersistentIdentifier> = [],
        saleRepaymentIDs: Set<PersistentIdentifier> = [],
        refundRows: [TransactionItem]? = nil,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> GroupBridgeStatsAdjustment {
        // Agrupar SOLO gastos bridgeados. Settlements usan `splitSettlementID` (splitExpenseID nil)
        // y las TX personales también → quedan fuera de todo grupo.
        var byExpense: [String: [TransactionItem]] = [:]
        for tx in transactions {
            guard let sid = tx.splitExpenseID else { continue }
            byExpense[sid, default: []].append(tx)
        }

        var adjustedReal: [PersistentIdentifier: AdjustedAmounts] = [:]
        var suppressed: Set<PersistentIdentifier> = []

        for (_, legs) in byExpense {
            // Conservador: pata con cuenta sin hidratar (ventana lazy) → no tocar el grupo.
            if legs.contains(where: { $0.account == nil }) { continue }

            // Grupos B: una pata de TRANSFERENCIA (la recarga de una línea de tu parte, o su entrada si alguna vez
            // llevara el puntero) no es pata real, ni de préstamo, ni de costo: no es gasto ni ingreso, y las
            // superficies ya la excluyen por `balanceAdjustmentType`. Contarla como «la real» netearía el préstamo
            // contra la recarga en vez de contra el gasto. La pata «por cobrar» de una venta (card 8) también lleva tipo
            // y queda fuera igual: no hay pata real que netear y no es ingreso hasta el pago.
            // Lo COBRADO de una venta (card 10, marca `.collected`) es un ingreso propio con su fecha: ni préstamo que
            // suprimir ni pata que netear. Se aparta aquí aunque por su forma (sistema, `+x`) pareciera un préstamo: con
            // una pata real a la vez —un aparato que aún no repasó una venta que dejó de serlo— se netearía contra ella.
            let nonTransfer = legs.filter {
                $0.balanceAdjustmentType == nil && !GroupCollectedLegLogic.isCollected($0.splitLinesRaw)
            }
            let real = nonTransfer.filter { $0.account?.isSystemAccount == false }
            let systemLegs = nonTransfer.filter { $0.account?.isSystemAccount == true }
            // Pata de préstamo = sistema + income-direction (SIGNO: escalar nunca-lazy).
            let loanBySign = systemLegs.filter { $0.amount > 0 }
            // Pata de costo clasificable = real, o sistema con `amount <= 0`
            // (Caso B `-myShare` / groupInvite TX1 / opening-balance-debt): ya son `-myShare`.
            let hasCostLeg = !real.isEmpty || systemLegs.contains { $0.amount <= 0 }

            if hasCostLeg {
                // Caso común (Caso A full / groupInvite): netear las patas de préstamo en la pata
                // REAL (si existe) y suprimirlas. Si NO hay real (Caso B / groupInvite / opening-debt)
                // la pata de costo ya vale `-myShare` → no se ajusta.
                if let realLeg = real.first {
                    let native = realLeg.amount + loanBySign.reduce(0) { $0 + $1.amount }
                    // Cada pata aporta su importe en la divisa preferida de la pata REAL —que es la
                    // que `CashFlowCalculator.resolvedAmount` compara— y la magnitud dudosa que lleva.
                    let target = realLeg.preferredCurrencyCode
                    let legs = ([realLeg] + loanBySign).map {
                        preferredContribution(of: $0, in: target, converter: converter)
                    }
                    let preferred = legs.reduce(0) { $0 + $1.value }
                    // La incertidumbre viaja con el monto, y se acumula en MAGNITUDES: las patas
                    // de préstamo se suprimen del recorrido, así que esta suma es la única vía por
                    // la que su tasa dudosa llega a un calculador. Sumarla con signo la cancelaría
                    // contra la pata real justo cuando más pesa — el neto de una resta apalancada
                    // no mide su propia incertidumbre.
                    let approximate = legs.reduce(0) { $0 + $1.approximateMagnitude }
                    adjustedReal[realLeg.persistentModelID] = AdjustedAmounts(
                        native: native, preferred: preferred, approximatePreferred: approximate
                    )
                    // Multi-real (no debería ocurrir): solo la primera se ajusta; el resto quedan
                    // sin tocar (estado inconsistente que el próximo re-bridge sana).
                }
                for leg in loanBySign { suppressed.insert(leg.persistentModelID) }
            } else {
                // Grupo de patas PURAMENTE derivadas (sin costo): distinguir "Préstamo a grupos"
                // (suprimir — ingreso fantasma de un pagador con parte 0 o de un Caso A remoto sin
                // aprobar) de "saldo inicial: me deben" (PRESERVAR) por ROL de subcategoría, con
                // skip-if-nil (subcat lazy nil → conservador: no suprimir).
                for leg in loanBySign {
                    guard let subID = leg.subcategory?.persistentModelID else { continue }
                    if loanToGroupsSubcatIDs.contains(subID) {
                        suppressed.insert(leg.persistentModelID)
                    }
                }
            }
        }

        // Préstamos con personas (2.4): las filas de un préstamo o de su devolución no son gasto ni ingreso. Valen cero
        // para lo que suma gastos y se saltan en lo que separa ingresos de gastos (`PrestamosEnEstadisticas`).
        for id in personLoanLegIDs {
            adjustedReal[id] = AdjustedAmounts(native: 0, preferred: 0, approximatePreferred: 0)
            suppressed.insert(id)
        }

        // Devoluciones de un gasto (propuesta E). Lo que ya está fuera de las estadísticas (préstamos, ventas, patas de
        // préstamo de un grupo) no es gasto ni devolución de nadie.
        let refunds = refundAmounts(in: refundRows ?? transactions, excluding: suppressed, converter: converter)
        for (id, refunded) in refunds.expenses {
            if let mine = adjustedReal[id] {
                // También es un gasto de grupo: a tu parte del grupo se le resta lo que te devolvieron.
                adjustedReal[id] = AdjustedAmounts(
                    native: BolsaDelGastoLogic.limpio(mine.native + refunded.refundedNative),
                    preferred: BolsaDelGastoLogic.limpio(mine.preferred + refunded.refundedPreferred),
                    approximatePreferred: mine.approximatePreferred + refunded.refundedApproximatePreferred,
                    approximateNative: refunded.amounts.approximateNative)
            } else {
                adjustedReal[id] = refunded.amounts
            }
        }
        for id in refunds.linked {
            adjustedReal[id] = AdjustedAmounts(native: 0, preferred: 0, approximatePreferred: 0)
            suppressed.insert(id)
        }

        return GroupBridgeStatsAdjustment(
            adjustedReal: adjustedReal, suppressed: suppressed, saleRepayments: saleRepaymentIDs,
            refundedExpenses: refunds.expenses.mapValues(\.amounts), linkedRefunds: refunds.linked)
    }

    /// Un gasto con devoluciones: lo que le queda y, aparte, lo devuelto (para sumarlo sobre el neteo de grupos).
    private struct RefundedExpense {
        let amounts: AdjustedAmounts
        let refundedNative: Double
        let refundedPreferred: Double
        let refundedApproximatePreferred: Double
    }

    /// «Mi parte» de cada gasto con devoluciones y las devoluciones que se apartan. Una unión sin gasto no sale: su
    /// devolución sigue restando por su cuenta.
    private static func refundAmounts(
        in rows: [TransactionItem], excluding excluded: Set<PersistentIdentifier>, converter: CurrencyConverting
    ) -> (expenses: [PersistentIdentifier: RefundedExpense], linked: Set<PersistentIdentifier>) {
        var byBag: [String: [PersistentIdentifier: TransactionItem]] = [:]
        for tx in rows {
            guard let bag = tx.refundBagID, !bag.isEmpty, tx.balanceAdjustmentType == nil,
                  !excluded.contains(tx.persistentModelID) else { continue }
            byBag[bag, default: [:]][tx.persistentModelID] = tx
        }
        var expenses: [PersistentIdentifier: RefundedExpense] = [:]
        var linked: Set<PersistentIdentifier> = []
        for members in byBag.values {
            guard let split = BolsaDelGastoLogic.reparto(members.map { id, tx in
                BolsaDelGastoLogic.Fila(
                    id: id, importe: tx.amount, fecha: tx.date, desempate: tx.syncID?.uuidString ?? "")
            }), let expense = members[split.gasto.id] else { continue }
            let target = expense.preferredCurrencyCode
            let own = preferredContribution(of: expense, in: target, converter: converter)
            var native = 0.0, nativeDoubt = 0.0, preferred = 0.0, preferredDoubt = 0.0
            for refund in split.devoluciones.compactMap({ members[$0.id] }) {
                let inExpenseCurrency = refundInExpenseCurrency(refund, expense: expense, converter: converter)
                native += inExpenseCurrency.value
                nativeDoubt += inExpenseCurrency.approximateMagnitude
                if refund.currencyCode == expense.currencyCode {
                    // En la moneda del gasto vale lo que vale el gasto: devolverlo entero deja 0, no el cambio de un mes.
                    let share = refund.amount / expense.amount
                    preferred += own.value * share
                    preferredDoubt += abs(own.approximateMagnitude * share)
                } else {
                    // En otra moneda, con el cambio del día en que llegó.
                    let arrived = preferredContribution(of: refund, in: target, converter: converter)
                    preferred += arrived.value
                    preferredDoubt += arrived.approximateMagnitude
                }
                linked.insert(refund.persistentModelID)
            }
            expenses[expense.persistentModelID] = RefundedExpense(
                amounts: AdjustedAmounts(
                    native: BolsaDelGastoLogic.limpio(expense.amount + native),
                    preferred: BolsaDelGastoLogic.limpio(own.value + preferred),
                    approximatePreferred: own.approximateMagnitude + preferredDoubt,
                    approximateNative: nativeDoubt),
                refundedNative: native, refundedPreferred: preferred, refundedApproximatePreferred: preferredDoubt)
        }
        return (expenses, linked)
    }

    /// Una devolución en la moneda de su gasto: tal cual si es la misma; si no, con el cambio del día en que llegó. La usa
    /// también `DevolucionesService`, para que la pantalla y las estadísticas digan lo mismo.
    static func refundInExpenseCurrency(
        _ refund: TransactionItem, expense: TransactionItem, converter: CurrencyConverting
    ) -> (value: Double, approximateMagnitude: Double) {
        guard refund.currencyCode != expense.currencyCode else { return (refund.amount, 0) }
        return preferredContribution(of: refund, in: expense.currencyCode, converter: converter)
    }

    /// Lo que UNA pata aporta al importe sintetizado, en `target`, y la magnitud dudosa que lleva.
    ///
    /// Lo normal es el importe guardado, con la duda de su propio flag. Pero un importe guardado que
    /// no se puede creer **no es un importe: es una conversión que falta**, y sumarlo tal cual hacía
    /// salir un gasto de grupo de 1.000 del que me tocan 100 como **1.000, y sin «≈»** — la pata de
    /// préstamo aportaba 0 al importe y 0 a la duda (`bridge-synthesis-trusts-a-zero-converted-amount`).
    /// Esa pata se reconvierte desde su nativo con la regla de `CashFlowCalculator.resolvedAmount`
    /// (la tasa de su fecha; dudosa si la tasa no es exacta), así que el número es «mi parte» y lleva
    /// la marca solo cuando de verdad la tasa es aproximada.
    private static func preferredContribution(
        of leg: TransactionItem,
        in target: String,
        converter: CurrencyConverting
    ) -> (value: Double, approximateMagnitude: Double) {
        if storedPreferred(leg, isUsableIn: target) {
            let value = leg.amountInPreferredCurrency
            return (value, leg.isExchangeRateProvisional ? abs(value) : 0)
        }
        return CashFlowCalculator.reconverted(
            leg.amount, from: leg.currencyCode, to: target, on: leg.date, converter: converter
        )
    }

    /// `false` en los dos casos en que el `amountInPreferredCurrency` guardado de una pata no vale
    /// para sumarlo con el de la pata real:
    /// - **es 0 con un nativo distinto de 0**: la conversión no llegó a escribirse (sync de una fila
    ///   incompleta, o una pata creada sin contexto de tasas). Ninguna tasa usable convierte un
    ///   importe no nulo en cero — «una tasa inservible es una tasa AUSENTE» (`currency-fx.md`), y un
    ///   importe convertido a cero tampoco es un importe;
    /// - **se guardó en OTRA divisa preferida** que la de la pata real: sumarlos mezcla divisas, la
    ///   misma forma que `resolvedAmount` ya resuelve para una fila suelta.
    private static func storedPreferred(_ leg: TransactionItem, isUsableIn target: String) -> Bool {
        guard leg.preferredCurrencyCode == target else { return false }
        return !CashFlowCalculator.storedConversionIsMissing(leg)
    }

    /// Conveniencia para callers con `ModelContext`: resuelve los ids `loanToGroups` (read-only)
    /// y delega en el `build` puro. Construir desde el set MÁS AMPLIO del caller (con AMBAS
    /// hermanas). El `build(from:loanToGroupsSubcatIDs:)` puro se conserva para tests.
    @MainActor
    static func build(
        from transactions: [TransactionItem],
        context: ModelContext,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> GroupBridgeStatsAdjustment {
        let sinIngresoNiGasto = PrestamosEnEstadisticas.filasYVentas(de: transactions, context: context)
        return build(
            from: transactions,
            loanToGroupsSubcatIDs: GroupBridgeSystemEntities.loanToGroupsSubcategoryIDs(context: context),
            personLoanLegIDs: sinIngresoNiGasto.todas,
            saleRepaymentIDs: sinIngresoNiGasto.ventas,
            refundRows: linkedRows(context: context),
            converter: converter
        )
    }

    /// Las filas con unión de todo el historial, menos las que esperan su borrado con «Deshacer». Una sola consulta: casi
    /// siempre vuelve vacía. `nil` si falla, y entonces se buscan en las filas recibidas.
    @MainActor
    private static func linkedRows(context: ModelContext) -> [TransactionItem]? {
        do {
            let rows = try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.refundBagID != nil }))
            return RecordPendingDeletion.shared.visible(rows.filter { !$0.isDeleted })
        } catch {
            #if DEBUG
            print("GroupBridgeStatsAdjustment: Error: fetching refund links: \(error)")
            #endif
            return nil
        }
    }
}
