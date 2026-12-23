//
//  DevSeedAccountLines.swift
//  Yala
//
//  Seed AISLADO para `-uitest-seed tarjeta-dos-lineas` (tarjeta con varias divisas, entrega 2): una tarjeta de
//  crédito en soles con su línea en dólares, una cuenta suelta en soles y otra en dólares con movimientos, que es la
//  que se vincula en los tests. Sin el generador aleatorio, para que las cifras del Panel sean las de aquí.
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedAccountLines {

    /// Los literales que buscan los XCUITest. Viven aquí para que seed y test no diverjan.
    enum UITest {
        static let profile = "tarjeta-dos-lineas"
        /// La tarjeta: principal en soles.
        static let cardName = "Visa QA"
        /// Su línea en dólares.
        static let lineName = "Visa QA · USD"
        /// Suelta, en soles: no se puede vincular a la tarjeta (misma divisa).
        static let savingsName = "Ahorros QA"
        /// Suelta, en dólares y con movimientos: la que se vincula.
        static let dollarsName = "Dólares QA"
        static let cardSpent: Double = -1_250
        static let lineSpent: Double = -80
        static let dollarsIncome: Double = 300
        static let dollarsExpense: Double = -45
    }

    @MainActor
    static func create(subcategoryLookup: [String: Subcategory], in context: ModelContext) {
        let card = Account(
            name: UITest.cardName, currencyCode: "PEN", colorHex: "#3D36B3",
            iconName: "creditcard.fill", type: AccountType.creditCard.rawValue)
        card.creditCardPaymentReminder = true
        card.creditCardPaymentDay = 15
        let line = Account(
            name: UITest.lineName, currencyCode: "USD", colorHex: "#3D36B3",
            iconName: "creditcard.fill", type: AccountType.creditCard.rawValue)
        line.parentAccountID = card.shortcutID
        let savings = Account(
            name: UITest.savingsName, currencyCode: "PEN", colorHex: "#4CB963",
            iconName: "banknote.fill", type: AccountType.savings.rawValue)
        let dollars = Account(
            name: UITest.dollarsName, currencyCode: "USD", colorHex: "#FF7F11",
            iconName: "dollarsign.circle.fill", type: AccountType.savings.rawValue)
        [card, line, savings, dollars].forEach { context.insert($0) }

        func day(_ offset: Int) -> Date { seedDate(daysAgo: offset) }
        let expenseSub = subcategoryLookup.values.first { !$0.safeCategory.isIncome && !$0.isAnySystem }
        let incomeSub = subcategoryLookup.values.first { $0.safeCategory.isIncome && !$0.isAnySystem }

        func insert(_ note: String, _ amount: Double, _ date: Date, _ account: Account, _ sub: Subcategory?) {
            let tx = TransactionItem(
                date: date, amount: amount, currencyCode: account.currencyCode, note: note,
                category: sub?.safeCategory, subcategory: sub, account: account)
            tx.createdAt = date
            context.insert(tx)
            tx.recalculatePreferredCurrency(context: context)
        }
        insert("Supermercado QA", UITest.cardSpent, day(2), card, expenseSub)
        insert("Hotel QA", UITest.lineSpent, day(3), line, expenseSub)
        insert("Sueldo QA", 2_000, day(4), savings, incomeSub)
        insert("Freelance QA", UITest.dollarsIncome, day(4), dollars, incomeSub)
        insert("Suscripción QA", UITest.dollarsExpense, day(1), dollars, expenseSub)
    }

    /// «Hace `daysAgo` días» a medianoche, sin salir del mes en curso: los días 1 a 3 del mes, «hace 2 o 3 días» caía en
    /// el mes anterior y el presupuesto del mes de la tarjeta salía al 0 % (card xn78). Lo que cruzaría se queda en el
    /// día 1 a medianoche, que sigue dentro del mes y no es futuro.
    static func seedDate(daysAgo: Int, now: Date = .now, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
        guard let monthStart = calendar.dateInterval(of: .month, for: today)?.start else { return date }
        return max(date, monthStart)
    }

    /// Los literales del perfil `tarjeta-corte` (card nmtk).
    enum StatementUITest {
        static let profile = "tarjeta-corte"
        /// Lo facturado en el último corte, en soles y en dólares.
        static let billedPEN: Double = 1_240
        static let billedUSD: Double = 80
        /// Lo gastado después del corte.
        static let unbilledPEN: Double = 386.5
        static let reminderDaysBefore = 3
    }

    /// La misma tarjeta con día de corte: el corte cae hace 10 días (o algo más, si ese día no está entre 1 y 28), lo
    /// facturado va antes y lo gastado después; el pago, unos 21 días después del corte. Fechas relativas a hoy para que
    /// el estado de cuenta salga igual cualquier día.
    @MainActor
    /// `withDollarLine: false` es el perfil `tarjeta-limite`: la tarjeta solo en soles, sin el hotel en dólares.
    /// `creditLimit` es el perfil `tarjeta-limite-dos-monedas`: la misma tarjeta con límite en soles.
    /// `initialDebt` es el perfil `tarjeta-saldo-inicial`: «Visa QA» con esa deuda como saldo inicial.
    static func createWithStatement(subcategoryLookup: [String: Subcategory], withDollarLine: Bool = true,
                                    creditLimit: Double? = nil, initialDebt: Double? = nil, in context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func noon(_ offset: Int, from base: Date = today) -> Date {
            let day = calendar.date(byAdding: .day, value: offset, to: base) ?? base
            return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        }
        var back = 10
        while calendar.component(.day, from: noon(-back)) > 28 { back += 1 }
        let statement = calendar.startOfDay(for: noon(-back))
        let statementDay = calendar.component(.day, from: statement)
        let paymentDay = min(28, calendar.component(.day, from: noon(21, from: statement)))

        let card = Account(
            name: UITest.cardName, currencyCode: "PEN", colorHex: "#3D36B3",
            iconName: "creditcard.fill", type: AccountType.creditCard.rawValue)
        card.creditCardPaymentReminder = true
        card.creditCardPaymentDay = paymentDay
        card.creditCardStatementDay = statementDay
        card.creditCardReminderDaysBefore = StatementUITest.reminderDaysBefore
        card.creditLimit = creditLimit
        let line = Account(
            name: UITest.lineName, currencyCode: "USD", colorHex: "#3D36B3",
            iconName: "creditcard.fill", type: AccountType.creditCard.rawValue)
        line.parentAccountID = card.shortcutID
        let savings = Account(
            name: UITest.savingsName, currencyCode: "PEN", colorHex: "#4CB963",
            iconName: "banknote.fill", type: AccountType.savings.rawValue)
        (withDollarLine ? [card, line, savings] : [card, savings]).forEach { context.insert($0) }

        // Nunca una de sistema: el orden del diccionario cambia en cada arranque, y con «Transferencia entre cuentas» de
        // sueldo «Crear mi plan» se queda sin ingresos y no ofrece el botón (nocturnas del 13 y del 15-dic-2026).
        let expenseSub = subcategoryLookup.values.first { !$0.safeCategory.isIncome && !$0.isAnySystem }
        let incomeSub = subcategoryLookup.values.first { $0.safeCategory.isIncome && !$0.isAnySystem }
        func insert(_ note: String, _ amount: Double, _ date: Date, _ account: Account, _ sub: Subcategory?) {
            let tx = TransactionItem(
                date: date, amount: amount, currencyCode: account.currencyCode, note: note,
                category: sub?.safeCategory, subcategory: sub, account: account)
            tx.createdAt = date
            context.insert(tx)
            tx.recalculatePreferredCurrency(context: context)
        }
        insert("Supermercado QA", -StatementUITest.billedPEN, noon(-3, from: statement), card, expenseSub)
        if withDollarLine {
            insert("Hotel QA", -StatementUITest.billedUSD, noon(-2, from: statement), line, expenseSub)
        }
        insert("Restaurante QA", -StatementUITest.unbilledPEN, noon(-1), card, expenseSub)
        if let initialDebt,
           let balanceSub = InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context) {
            _ = InitialBalanceService.setInitialBalance(
                amount: -abs(initialDebt), for: card, subcategory: balanceSub,
                allTransactions: card.transactions ?? [], context: context)
        }

        // Cuatro meses de sueldo y gastos en la cuenta de ahorros: el flujo de caja necesita historial para proponer
        // líneas, y solo marca de entrada las que tienen actividad en 4 meses (`CashFlowPlanViewModel`). Con tres, el
        // cuarto lo ponía el gasto de «ayer», que el día 1 cae en el mes anterior: nada marcado, «Crear» apagado y
        // `CreditCardStatementUITests.test_cashFlow_showsTheCardPaymentInItsMonth` en rojo (card 30pv).
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
        for monthsBack in 1...4 {
            guard let month = calendar.date(byAdding: .month, value: -monthsBack, to: monthStart) else { continue }
            insert("Sueldo QA", 4_500, noon(0, from: month), savings, incomeSub)
            insert("Alquiler QA", -1_800, noon(2, from: month), savings, expenseSub)
            insert("Mercado QA", -900, noon(9, from: month), savings, expenseSub)
        }
    }
}
#endif
