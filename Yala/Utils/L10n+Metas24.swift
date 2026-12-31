//
//  L10n+Metas24.swift
//  Yala
//
//  Los textos de Metas 2.4 (lote P06): el chip Metas, la meta y su detalle, Agregar · Retirar · Usar, «¿De qué meta
//  salen?», el interés de la cuenta y la línea «Para metas» del Flujo de caja. Tabla `Metas24.strings` en los 16
//  idiomas, leída con el idioma de la app (variante → padre → main → la clave), como `Cuotas24Text`.
//

import Foundation

enum Metas24Text {
    static let tabla = "Metas24"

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

    // MARK: Chip y lista

    static var chipMetas: String { s("metas.chip.title") }
    static var heroLabel: String { s("metas.hero.label") }
    static func heroOf(_ amount: String) -> String { f("metas.hero.of %@", amount) }
    static func heroCount(_ n: Int) -> String { f("metas.hero.count %d", n) }
    static func heroRate(_ percent: String) -> String { f("metas.hero.rate %@", percent) }
    static func unassigned(_ amount: String, _ account: String) -> String { f("metas.unassigned %1$@ %2$@", amount, account) }
    static var unassignedAction: String { s("metas.unassigned.action") }
    static func dropNotice(_ amount: String, _ account: String) -> String { f("metas.drop.notice %1$@ %2$@", amount, account) }
    static var dropAction: String { s("metas.drop.action") }
    static var sectionGoals: String { s("metas.section.goals") }
    static var sectionAccounts: String { s("metas.section.accounts") }
    static var sectionDone: String { s("metas.section.done") }
    static func rowOf(_ current: String, _ target: String) -> String { f("metas.row.of %1$@ %2$@", current, target) }
    static func rowArrives(_ month: String) -> String { f("metas.row.arrives %@", month) }
    static func rowShort(_ amount: String, _ month: String) -> String { f("metas.row.short %1$@ %2$@", amount, month) }
    static func rowOnTime(_ month: String) -> String { f("metas.row.onTime %@", month) }
    static var rowNever: String { s("metas.row.never") }
    static var rowDone: String { s("metas.row.done") }
    static func accountBalance(_ amount: String) -> String { f("metas.account.balance %@", amount) }
    static func accountRate(_ percent: String) -> String { f("metas.account.rate %@", percent) }
    static func accountUnassigned(_ amount: String) -> String { f("metas.account.unassigned %@", amount) }
    static var add: String { s("metas.add") }
    static var emptyTitle: String { s("metas.empty.title") }
    static var emptyMessage: String { s("metas.empty.message") }
    /// Leer las metas falló (YAL-130): no es «Sin metas».
    static var loadErrorTitle: String { s("metas.loadError.title") }
    static var loadErrorMessage: String { s("metas.loadError.message") }
    static var noAccountsTitle: String { s("metas.noAccounts.title") }
    static var noAccountsMessage: String { s("metas.noAccounts.message") }
    static func perMonth(_ amount: String) -> String { f("metas.perMonth %@", amount) }

    // MARK: Detalle

    static var detailHero: String { s("metas.detail.hero") }
    static func detailOfFor(_ target: String, _ month: String) -> String { f("metas.detail.ofFor %1$@ %2$@", target, month) }
    static func detailOfNoDate(_ target: String) -> String { f("metas.detail.ofNoDate %@", target) }
    static var actionAdd: String { s("metas.action.add") }
    static var actionWithdraw: String { s("metas.action.withdraw") }
    static var actionUse: String { s("metas.action.use") }
    static var detailWhere: String { s("metas.detail.where") }
    static var detailProjection: String { s("metas.detail.projection") }
    static func detailArrives(_ month: String) -> String { f("metas.detail.arrives %@", month) }
    static func detailNeeds(_ month: String, _ amount: String) -> String { f("metas.detail.needs %1$@ %2$@", month, amount) }
    static func detailEarly(_ month: String) -> String { f("metas.detail.early %@", month) }
    static var detailNever: String { s("metas.detail.never") }
    static func detailRhythm(_ amount: String) -> String { f("metas.detail.rhythm %@", amount) }
    static var detailMonthly: String { s("metas.detail.monthly") }
    static var detailExplain: String { s("metas.detail.explain") }
    static var detailMovements: String { s("metas.detail.movements") }
    static var movementCameIn: String { s("metas.detail.movement.cameIn") }
    static var movementLeft: String { s("metas.detail.movement.left") }
    static var detailDoneNotice: String { s("metas.detail.doneNotice") }
    static var detailEdit: String { s("metas.detail.edit") }
    static var detailDelete: String { s("metas.detail.delete") }
    static var deleteTitle: String { s("metas.delete.title") }
    static var deleteMessage: String { s("metas.delete.message") }

    // MARK: Formulario

    static var editorNewTitle: String { s("metas.editor.newTitle") }
    static var editorEditTitle: String { s("metas.editor.editTitle") }
    static var editorName: String { s("metas.editor.name") }
    static var editorNamePlaceholder: String { s("metas.editor.namePlaceholder") }
    static var editorTarget: String { s("metas.editor.target") }
    static var editorHasDate: String { s("metas.editor.hasDate") }
    static var editorDate: String { s("metas.editor.date") }
    static var editorAccounts: String { s("metas.editor.accounts") }
    static var editorAccountsFooter: String { s("metas.editor.accountsFooter") }
    static var editorStart: String { s("metas.editor.start") }
    static func editorFrom(_ account: String) -> String { f("metas.editor.from %@", account) }
    static func editorStartsAt(_ amount: String) -> String { f("metas.editor.startsAt %@", amount) }
    static var editorMonthly: String { s("metas.editor.monthly") }
    static var editorMonthlyFooter: String { s("metas.editor.monthlyFooter") }
    static func editorNeeds(_ amount: String, _ month: String) -> String { f("metas.editor.needs %1$@ %2$@", amount, month) }
    static var editorMissing: String { s("metas.editor.missing") }
    static var editorTooMuch: String { s("metas.editor.tooMuch") }
    static var saveError: String { s("metas.saveError") }

    // MARK: Agregar · Retirar · Usar

    static var moveAddTitle: String { s("metas.move.addTitle") }
    static var moveWithdrawTitle: String { s("metas.move.withdrawTitle") }
    static var moveGoal: String { s("metas.move.goal") }
    static var moveAccount: String { s("metas.move.account") }
    static var moveAmount: String { s("metas.move.amount") }
    static func moveAvailable(_ amount: String) -> String { f("metas.move.available %@", amount) }
    static var moveAddFooter: String { s("metas.move.addFooter") }
    static var moveWithdrawFooter: String { s("metas.move.withdrawFooter") }
    static var moveTooMuch: String { s("metas.move.tooMuch") }
    static var useTitle: String { s("metas.use.title") }
    static var useDescription: String { s("metas.use.description") }
    static var useDescriptionPlaceholder: String { s("metas.use.descriptionPlaceholder") }
    static var useCategory: String { s("metas.use.category") }
    static var useChooseCategory: String { s("metas.use.chooseCategory") }
    static var useDate: String { s("metas.use.date") }
    static var useFooter: String { s("metas.use.footer") }

    // MARK: ¿De qué meta salen?

    static func dropTitle(_ amount: String) -> String { f("metas.drop.title %@", amount) }
    static func dropHas(_ amount: String) -> String { f("metas.drop.has %@", amount) }
    static var dropFooter: String { s("metas.drop.footer") }
    static var dropDone: String { s("metas.drop.done") }

    // MARK: Interés de la cuenta

    static var interestTitle: String { s("metas.interest.title") }
    static var interestRate: String { s("metas.interest.rate") }
    static var interestHasMaturity: String { s("metas.interest.hasMaturity") }
    static var interestMaturity: String { s("metas.interest.maturity") }
    static func interestProjected(_ amount: String) -> String { f("metas.interest.projected %@", amount) }
    static func interestToMaturity(_ amount: String, _ date: String) -> String {
        f("metas.interest.toMaturity %1$@ %2$@", amount, date)
    }
    static var interestFooter: String { s("metas.interest.footer") }
    static var interestRegister: String { s("metas.interest.register") }
    static var interestAmount: String { s("metas.interest.amount") }
    static var interestNote: String { s("metas.interest.note") }
    static var interestRegisterFooter: String { s("metas.interest.registerFooter") }

    // MARK: Flujo de caja

    static var cashFlowLine: String { s("metas.cashflow.line") }
    static func cashFlowArrives(_ goal: String) -> String { f("metas.cashflow.arrives %@", goal) }
    static func cashFlowAfter(_ amount: String) -> String { f("metas.cashflow.after %@", amount) }

    // MARK: Formato

    /// «sep 2027»: el mes de una lista.
    static func month(_ mes: MetasCalculo.Mes) -> String {
        guard let date = mes.inicio(calendar: .current) else { return "" }
        return format(date, template: "MMMy")
    }

    /// «septiembre de 2027»: el mes de una frase.
    static func longMonth(_ mes: MetasCalculo.Mes) -> String {
        guard let date = mes.inicio(calendar: .current) else { return "" }
        return format(date, template: "MMMMy")
    }

    static func longMonth(_ date: Date) -> String { format(date, template: "MMMMy") }

    static func day(_ date: Date) -> String { format(date, template: "dMMMy") }

    /// «3.5 %»: una TREA guardada como fracción (0.035).
    static func percent(_ fraction: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.numberStyle = .percent
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: fraction)) ?? "\(fraction * 100) %"
    }

    /// «3.5»: la TREA guardada (0.035) para escribirla en un campo en %, con el separador del idioma.
    static func percentNumber(_ fraction: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale.current
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: fraction * 100)) ?? "\(fraction * 100)"
    }

    private static func format(_ date: Date, template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }
}
