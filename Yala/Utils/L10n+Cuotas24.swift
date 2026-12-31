//
//  L10n+Cuotas24.swift
//  Yala
//
//  Los textos de Cuotas 2.4 (lote P04): el chip Cuotas, «Pasar a cuotas», el aviso de la tarjeta y los préstamos del
//  banco en Planificados. Tabla `Cuotas24.strings` en los 16 idiomas, leída con el idioma de la app (variante → padre →
//  main → la clave), como `L10n.PresupuestosIALimite`.
//

import Foundation

enum Cuotas24Text {
    static let tabla = "Cuotas24"

    static func string(_ key: String) -> String {
        let resolution = LanguageManager.resolved
        let sentinel = "__YALA_MISSING__"
        var value = resolution.bundle.localizedString(forKey: key, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: key, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: key, value: sentinel, table: tabla)
        }
        return value == sentinel ? key : value
    }

    private static func s(_ key: String) -> String { string(key) }
    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    // MARK: Chips

    static var chipCuotas: String { s("cuotas.chip.title") }
    static var chipPlanificados: String { s("planificados.chip.title") }

    // MARK: Chip Cuotas

    static var heroLabel: String { s("cuotas.hero.label") }
    static func heroCount(_ n: Int) -> String { f("cuotas.hero.count %d", n) }
    static func cardUpcoming(_ amount: String) -> String { f("cuotas.card.upcoming %@", amount) }
    static var cardNoStatementDay: String { s("cuotas.card.noStatementDay") }
    static func rowProgress(_ k: Int, _ n: Int) -> String { f("cuotas.row.progress %1$d %2$d", k, n) }
    static func rowStartsOn(_ month: String) -> String { f("cuotas.row.startsOn %@", month) }
    static func rowLeft(_ amount: String) -> String { f("cuotas.row.left %@", amount) }
    static var rowFinished: String { s("cuotas.row.finished") }
    static func rowPerMonth(_ amount: String) -> String { f("cuotas.row.perMonth %@", amount) }
    static var sectionFinished: String { s("cuotas.section.finished") }
    static var emptyTitle: String { s("cuotas.empty.title") }
    static var emptyMessage: String { s("cuotas.empty.message") }
    static var add: String { s("cuotas.add") }
    static var noCardsTitle: String { s("cuotas.noCards.title") }
    static var noCardsMessage: String { s("cuotas.noCards.message") }

    // MARK: Formulario

    static var editorNewTitle: String { s("cuotas.editor.newTitle") }
    static var editorConvertTitle: String { s("cuotas.editor.convertTitle") }
    static var editorEditTitle: String { s("cuotas.editor.editTitle") }
    static var editorPurchase: String { s("cuotas.editor.purchase") }
    static var editorDescription: String { s("cuotas.editor.description") }
    static var editorDescriptionPlaceholder: String { s("cuotas.editor.descriptionPlaceholder") }
    static var editorAmount: String { s("cuotas.editor.amount") }
    static var editorCard: String { s("cuotas.editor.card") }
    static var editorDate: String { s("cuotas.editor.date") }
    static var editorCategory: String { s("cuotas.editor.category") }
    static var editorChooseCategory: String { s("cuotas.editor.chooseCategory") }
    static var editorInstallments: String { s("cuotas.editor.installments") }
    static var editorCount: String { s("cuotas.editor.count") }
    static var editorWithInterest: String { s("cuotas.editor.withInterest") }
    static var editorRate: String { s("cuotas.editor.rate") }
    static var editorRateFooter: String { s("cuotas.editor.rateFooter") }
    static var editorRateTooHigh: String { s("cuotas.editor.rateTooHigh") }
    static var editorFirstPayment: String { s("cuotas.editor.firstPayment") }
    static var editorSetCardDates: String { s("cuotas.primera.setDates") }

    // «Ya iba en cuotas en el banco / La paso ahora» (pregunta C, opción B de Jürgen, 11-dic-2026).
    static var yaIbaHeaderCorte: String { s("cuotas.yaIba.headerCorte") }
    static var yaIbaHeaderPago: String { s("cuotas.yaIba.headerPago") }
    static var yaIbaBanco: String { s("cuotas.yaIba.banco") }
    static var yaIbaAhora: String { s("cuotas.yaIba.ahora") }
    /// «Primera cuota el 5 nov 2026», y si ya corrieron cuotas, «· ya va por la 2 de 12».
    static func yaIbaPrimera(_ pago: Date, corridas: Int, de cuotas: Int) -> String {
        corridas > 0 ? f("cuotas.yaIba.firstRunning %1$@ %2$d %3$d", day(pago), corridas, cuotas)
            : f("cuotas.yaIba.first %@", day(pago))
    }

    /// La frase bajo «Primera cuota» (decisión 4A de Jürgen, 11-dic-2026): en qué corte entra la compra y qué día se
    /// paga. Las fechas, cortas («10 ene»); el selector ya lleva el año.
    static func primeraCuota(_ frase: CompraEnCuotasLogic.Frase) -> String {
        switch frase {
        case .corte(let corte, let pago, let gracia):
            switch gracia {
            case ...0: return f("cuotas.primera.corte %1$@ %2$@", diaCorto(corte), diaCorto(pago))
            case 1: return f("cuotas.primera.corteGracia1 %1$@ %2$@", diaCorto(corte), diaCorto(pago))
            default: return f("cuotas.primera.corteGracia %1$@ %2$d %3$@", diaCorto(corte), gracia, diaCorto(pago))
            }
        case .corteYaCerrado(let compra, let corteCompra, let corte, let pago):
            return f("cuotas.primera.corteCerrado %1$@ %2$@ %3$@ %4$@",
                     diaCorto(compra), diaCorto(corteCompra), diaCorto(corte), diaCorto(pago))
        case .yaCorre(let corte, let pago):
            guard let corte else { return f("cuotas.primera.yaCorreSinCorte %@", diaCorto(pago)) }
            return f("cuotas.primera.yaCorre %1$@ %2$@", diaCorto(corte), diaCorto(pago))
        case .soloPago(let pago, let desdeHoy, let gracia):
            guard gracia > 0 else {
                return f(desdeHoy ? "cuotas.primera.soloPagoHoy %@" : "cuotas.primera.soloPago %@", diaCorto(pago))
            }
            let sinCorte = s(desdeHoy ? "cuotas.primera.sinCorteHoy" : "cuotas.primera.sinCorte")
            return sinCorte + " " + conGracia(gracia, pago)
        case .sinFechas(let cuenta, let desdeHoy, let pago, let gracia):
            let base = f(desdeHoy ? "cuotas.primera.sinFechasHoy %@" : "cuotas.primera.sinFechas %@", diaCorto(cuenta))
            return gracia > 0 ? base + " " + conGracia(gracia, pago) : base
        }
    }

    private static func conGracia(_ meses: Int, _ pago: Date) -> String {
        meses == 1 ? f("cuotas.primera.gracia1 %@", diaCorto(pago))
            : f("cuotas.primera.gracia %1$d %2$@", meses, diaCorto(pago))
    }
    static var editorSummary: String { s("cuotas.editor.summary") }
    static var editorSummaryInstallment: String { s("cuotas.editor.summaryInstallment") }
    static var editorSummaryInterest: String { s("cuotas.editor.summaryInterest") }
    static var editorSummaryTotal: String { s("cuotas.editor.summaryTotal") }
    static func editorLastAbsorbs(_ amount: String) -> String { f("cuotas.editor.lastAbsorbs %@", amount) }
    static var editorCountsWhole: String { s("cuotas.editor.countsWhole") }
    static var editorMissing: String { s("cuotas.editor.missing") }
    static var editorSaveError: String { s("cuotas.editor.saveError") }

    // MARK: Detalle

    static var detailTitle: String { s("cuotas.detail.title") }
    static func detailRate(_ rate: String) -> String { f("cuotas.detail.rate %@", rate) }
    static var detailNoInterest: String { s("cuotas.detail.noInterest") }
    static var detailSchedule: String { s("cuotas.detail.schedule") }
    static var detailPaid: String { s("cuotas.detail.paid") }
    static var detailThisMonth: String { s("cuotas.detail.thisMonth") }
    static var detailUpcoming: String { s("cuotas.detail.upcoming") }
    static var detailInterestNote: String { s("cuotas.detail.interestNote") }
    static var detailEdit: String { s("cuotas.detail.edit") }
    static var detailRemove: String { s("cuotas.detail.remove") }
    static var detailRemoveTitle: String { s("cuotas.detail.removeTitle") }
    static var detailRemoveMessage: String { s("cuotas.detail.removeMessage") }
    /// «Quedan 9 cuotas por S/ 4,500.00: dejan de repartirse.»
    static func detailRemoveImpact(cuotas: Int, monto: String) -> String {
        cuotas == 1 ? f("cuotas.detail.removeImpact.one %@", monto)
            : f("cuotas.detail.removeImpact.many %1$d %2$@", cuotas, monto)
    }
    static var detailRemoveConfirm: String { s("cuotas.detail.removeConfirm") }

    // MARK: Adelantar cuotas (card YAL-598)

    static var detailPrepay: String { s("cuotas.detail.prepay") }
    /// La etiqueta de una cuota adelantada en el calendario.
    static var detailPrepaid: String { s("cuotas.detail.prepaid") }
    static var detailPrepaidAmount: String { s("cuotas.detail.prepaidAmount") }
    static var prepayIntro: String { s("cuotas.prepay.intro") }
    static var prepayCount: String { s("cuotas.prepay.count") }
    static var prepayPayNow: String { s("cuotas.prepay.payNow") }
    static var prepayInterestSaved: String { s("cuotas.prepay.interestSaved") }
    static var prepayLeft: String { s("cuotas.prepay.left") }
    static var prepayNewLast: String { s("cuotas.prepay.newLast") }
    static var prepaySettles: String { s("cuotas.prepay.settles") }
    static var prepayBilled: String { s("cuotas.prepay.billed") }
    static var prepayConfirm: String { s("cuotas.prepay.confirm") }
    static var prepayError: String { s("cuotas.prepay.error") }

    // MARK: Detalle de un registro

    static var recordConvert: String { s("cuotas.record.convert") }
    static var recordLabel: String { s("cuotas.record.label") }
    /// «6 cuotas». Siempre 2 o más (el formulario va de 2 a 60).
    static func recordCount(_ n: Int) -> String { f("cuotas.record.count %d", n) }

    // MARK: Aviso de la tarjeta

    /// «Incluye: Celular (4 de 10), Laptop (2 de 6).»
    static func avisoIncluye(_ items: [String]) -> String {
        let list = ListFormatter.localizedString(byJoining: items)
        return f("cuotas.notice.includes %@", list)
    }
    static func cuotaEnAviso(_ title: String, _ k: Int, _ n: Int) -> String {
        f("cuotas.notice.item %1$@ %2$d %3$d", title, k, n)
    }

    // MARK: Préstamos

    static var prestamoSection: String { s("prestamo.section.title") }
    static var prestamoAdd: String { s("prestamo.add") }
    static func prestamoRowProgress(_ k: Int, _ n: Int) -> String { f("prestamo.row.progress %1$d %2$d", k, n) }
    static func prestamoRowOwe(_ amount: String) -> String { f("prestamo.row.owe %@", amount) }
    static var prestamoRowFinished: String { s("prestamo.row.finished") }
    static var prestamoNewTitle: String { s("prestamo.editor.newTitle") }
    static var prestamoEditTitle: String { s("prestamo.editor.editTitle") }
    static var prestamoLoan: String { s("prestamo.editor.loan") }
    static var prestamoName: String { s("prestamo.editor.name") }
    static var prestamoNamePlaceholder: String { s("prestamo.editor.namePlaceholder") }
    static var prestamoPrincipal: String { s("prestamo.editor.principal") }
    static var prestamoNoInterest: String { s("prestamo.editor.noInterest") }
    static var prestamoRate: String { s("prestamo.editor.rate") }
    static var prestamoCount: String { s("prestamo.editor.count") }
    static var prestamoFirstDue: String { s("prestamo.editor.firstDue") }
    static var prestamoAlreadyPaid: String { s("prestamo.editor.alreadyPaid") }
    static var prestamoBank: String { s("prestamo.editor.bank") }
    static var prestamoBankInstallment: String { s("prestamo.editor.bankInstallment") }
    static var prestamoBankInstallmentFooter: String { s("prestamo.editor.bankInstallmentFooter") }
    static var prestamoAccount: String { s("prestamo.editor.account") }
    static var prestamoChooseAccount: String { s("prestamo.editor.chooseAccount") }
    static var prestamoCategory: String { s("prestamo.editor.category") }
    static var prestamoCalculated: String { s("prestamo.editor.calculated") }
    static func prestamoTCEA(_ rate: String) -> String { f("prestamo.editor.tcea %@", rate) }
    static var prestamoInterestTotal: String { s("prestamo.editor.interestTotal") }
    static func prestamoEnds(_ month: String) -> String { f("prestamo.editor.ends %@", month) }
    static var prestamoCreatesPayment: String { s("prestamo.editor.createsPayment") }
    static var prestamoMissing: String { s("prestamo.editor.missing") }
    static func prestamoDetailProgress(_ k: Int, _ n: Int) -> String { f("prestamo.detail.progress %1$d %2$d", k, n) }
    static var prestamoDetailOwe: String { s("prestamo.detail.owe") }
    static var prestamoDetailInterestLeft: String { s("prestamo.detail.interestLeft") }
    static func prestamoDetailOtherCharges(_ amount: String) -> String { f("prestamo.detail.otherCharges %@", amount) }
    static var prestamoDetailSchedule: String { s("prestamo.detail.schedule") }
    static var prestamoDetailInterest: String { s("prestamo.detail.interest") }
    static var prestamoDetailCapital: String { s("prestamo.detail.capital") }
    static var prestamoDetailEditLoan: String { s("prestamo.detail.editLoan") }

    // MARK: Formato

    /// Una TEA o TCEA como «18.5 %» (hasta dos decimales), en el idioma de la app.
    static func percent(_ fraction: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.locale = LanguageManager.resolved.locale
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: fraction)) ?? "\(fraction * 100) %"
    }

    /// «mar 2027»: el mes de una cuota o de un vencimiento.
    static func month(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.setLocalizedDateFormatFromTemplate("MMMy")
        return formatter.string(from: date)
    }

    /// «10 ene»: el corte y el pago en la frase de la primera cuota.
    static func diaCorto(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.setLocalizedDateFormatFromTemplate("dMMM")
        return formatter.string(from: date)
    }

    /// «15 mar 2027».
    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.setLocalizedDateFormatFromTemplate("dMMMy")
        return formatter.string(from: date)
    }
}

/// El nombre con que se ve una compra en cuotas: su descripción; si no tiene, su categoría.
@MainActor
enum CuotasTitulo {
    static func titulo(of item: TransactionItem) -> String {
        let note = (item.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { return note }
        return item.subcategory?.name ?? item.category?.name ?? Cuotas24Text.detailTitle
    }
}
