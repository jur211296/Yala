//
//  DividirBoletaReviewStep.swift
//  Yala
//
//  «Revisa el reparto» de «Dividir una boleta». Repite la revisión de Grupos (`GroupReceiptSplitReview`) con las personas
//  de la boleta en vez de miembros guardados. Tres cosas del encargo del 29-nov-2026:
//
//  - Quién paga cada gasto es lo principal de su fila (cápsula en primary) y el monto queda en segundo plano.
//  - Toda propina, servicio o impuesto se edita (nombre, % o monto, reparto) y se borra en su hoja
//    (`DividirBoletaExtraSheet`), venga de la IA o de la persona.
//  - Las líneas se agregan, se corrigen (nombre y monto) y se borran, y se elige la moneda, venga la boleta de la foto, del
//    dictado o escrita a mano (YAL-942).
//  - El scroll no rehace la pantalla: el reparto se calcula una vez por cambio (`DividirBoletaModel.calculation`) y cada
//    fila es una vista propia que recibe sus textos ya hechos, así que al entrar en pantalla solo se pinta ella.
//

import SwiftUI

struct DividirBoletaReviewStep: View {
    @Bindable var model: DividirBoletaModel
    let onContinue: () -> Void

    @Environment(AppPreferences.self) private var appPreferences
    @State private var extraEditor: DividirBoletaExtraEditorTarget?
    /// La línea cuya hoja está abierta (selector B de Jürgen, 21-dic-2026). Lo que se marca vive en `model.lineDraft`.
    @State private var lineEditor: DividirBoletaLineEditorTarget?
    /// La línea que se borró desde su hoja: se quita al cerrarse, para que la hoja no se vacíe a la vista.
    @State private var deletedLineID: UUID?
    @State private var showCurrencyPicker = false
    @State private var currencyPick: CurrencyCode = .pen

    var body: some View {
        #if DEBUG
        let _ = DividirBoletaRenderProbe.countReviewBody()
        #endif
        let calculation = model.calculation
        let items = model.lines.filter { !$0.kind.isExtra }
        let extras = model.lines.filter(\.kind.isExtra)
        let choices = model.people.map { DividirBoletaPersonChoice(id: $0.id, name: displayName($0)) }
        let isCustom = model.mode == .byLines
        List {
            Section {
                DividirBoletaModePicker(mode: $model.mode)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            if !model.unmatchedNames.isEmpty && isCustom {
                Section {
                    Label(
                        L10n.ReceiptSplit.unmatchedNames(model.unmatchedNames.formatted(.list(type: .and))),
                        systemImage: "person.fill.questionmark"
                    )
                    .font(DS.Typography.subheadline)
                    .accessibilityIdentifier("dividir_boleta_unmatched")
                }
            }

            Section {
                ForEach(items) { line in
                    DividirBoletaItemRow(
                        line: line,
                        whoText: isCustom ? chipText(line) : L10n.ReceiptSplit.everyone,
                        amountText: money(ReceiptSplitLogic.cents(line.amount)),
                        isCustom: isCustom,
                        onOpen: { openLine(line.id) }
                    )
                    .equatable()
                }
                .onDelete { offsets in model.delete(Set(offsets.map { items[$0].id })) }
                Button(action: addLine) {
                    Label(L10n.DividirBoleta.lineAdd, systemImage: "plus.circle.fill")
                        .font(DS.Typography.body)
                        .foregroundStyle(Color.primary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("dividir_boleta_add_line")
                currencyRow
            } header: {
                Text(L10n.DividirBoleta.reviewLinesSection)
            } footer: {
                Text(items.isEmpty ? L10n.DividirBoleta.lineEmptyFooter
                     : isCustom ? L10n.DividirBoleta.reviewLinesFooterByLines : L10n.DividirBoleta.reviewLinesFooterEqual)
            }

            Section {
                ForEach(extras) { line in
                    DividirBoletaExtraRow(
                        line: line,
                        kindText: kindText(line),
                        amountText: (line.kind == .discount ? "−" : "") + money(ReceiptSplitLogic.cents(line.amount)),
                        shareText: shareText(line, in: choices),
                        people: choices,
                        onEdit: { extraEditor = .edit(line.id) },
                        onShare: { model.setExtraShare($0, for: line.id) },
                        onTogglePerson: { model.toggleExtraPerson($0, in: line.id) }
                    )
                    .equatable()
                }
                .onDelete { offsets in model.delete(Set(offsets.map { extras[$0].id })) }
                Button {
                    extraEditor = .new
                } label: {
                    Label(L10n.ReceiptSplit.addSurcharge, systemImage: "plus.circle.fill")
                        .font(DS.Typography.body)
                        .foregroundStyle(Color.primary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("dividir_boleta_add_surcharge")
                Button {
                    extraEditor = .newDiscount
                } label: {
                    Label(L10n.DividirBoleta.addDiscount, systemImage: "minus.circle.fill")
                        .font(DS.Typography.body)
                        .foregroundStyle(Color.primary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("dividir_boleta_add_discount")
            } header: {
                Text(L10n.DividirBoleta.reviewExtrasSection)
            } footer: {
                Text(L10n.DividirBoleta.reviewExtrasFooter)
            }

            Section {
                ForEach(Array(model.people.enumerated()), id: \.element.id) { index, person in
                    DividirBoletaShareRow(
                        person: person,
                        index: index,
                        name: displayName(person),
                        amountText: money(calculation.shares[person.id] ?? 0)
                    )
                    .equatable()
                }
                HStack {
                    Text(L10n.ReceiptSplit.total)
                        .font(DS.Typography.headline)
                    Spacer()
                    Text(money(calculation.totalCents))
                        .font(DS.Typography.headline)
                        .monospacedDigit()
                        .accessibilityIdentifier("dividir_boleta_total")
                }
            } header: {
                Text(L10n.ReceiptSplit.perPersonSection)
            } footer: {
                if let mismatch = totalMismatch {
                    Text(mismatch)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .tint(Color.primary)
        .accessibilityIdentifier("dividir_boleta_review")
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
            VStack(spacing: DS.Spacing.xs) {
                #if DEBUG
                DividirBoletaRenderProbeView()
                #endif
                if let reason = blockedReason(calculation) {
                    Text(reason)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                YalaPrimaryButton(
                    L10n.DividirBoleta.reviewContinue,
                    isDisabled: !calculation.canContinue,
                    keepsDisabledToneInBar: true,
                    action: onContinue
                )
                .accessibilityIdentifier("dividir_boleta_review_continue")
            }
            .padding(.horizontal, DS.Spacing.xl)
            .padding(.bottom, DS.Spacing.sm)
        }
        .sheet(item: $extraEditor) { target in
            extraSheet(for: target, choices: choices)
        }
        .sheet(item: $lineEditor, onDismiss: deletePendingLine) { target in
            if let line = model.lineInSheet {
                DividirBoletaLineaSheet(model: model, line: line, isNew: target.isNew) { deletedLineID = line.id }
            }
        }
        .sheet(isPresented: $showCurrencyPicker) {
            CurrencyPickerSheet(selectedCurrency: $currencyPick, title: L10n.Account.currency)
        }
        .onChange(of: currencyPick) { _, code in model.chooseCurrency(code.rawValue) }
    }

    // MARK: - Hoja de la línea

    private func openLine(_ lineID: UUID) {
        model.beginLineDraft(lineID)
        lineEditor = DividirBoletaLineEditorTarget(lineID: lineID)
    }

    private func addLine() {
        model.beginNewLine()
        lineEditor = DividirBoletaLineEditorTarget(lineID: model.lineDraft.lineID, isNew: true)
    }

    private func deletePendingLine() {
        guard let deletedLineID else { return }
        self.deletedLineID = nil
        model.delete([deletedLineID])
    }

    // MARK: - Moneda

    private var currencyRow: some View {
        Button {
            currencyPick = CurrencyCode(rawValue: model.effectiveCurrency) ?? currencyPick
            showCurrencyPicker = true
        } label: {
            // Con texto muy grande no caben en una línea: el código, debajo.
            ViewThatFits(in: .horizontal) {
                HStack {
                    currencyTitle
                    Spacer(minLength: DS.Spacing.sm)
                    currencyValue
                }
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    currencyTitle
                    currencyValue
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dividir_boleta_currency")
    }

    private var currencyTitle: some View {
        Text(L10n.Account.currency)
            .font(DS.Typography.body)
            .foregroundStyle(Color.primary)
    }

    private var currencyValue: some View {
        HStack {
            Text(model.effectiveCurrency)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
            Image(systemName: "chevron.up.chevron.down")
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    /// «Entre todos» o «12 de 13 · Iguales».
    private func chipText(_ line: ReceiptSplitLine) -> String {
        switch DividirBoletaLogic.chip(for: line, people: model.people) {
        case .everyone:
            return L10n.ReceiptSplit.everyone
        case .people(let count, let total, let mode):
            return L10n.DividirBoleta.lineChipCount(count, total, modeName(mode))
        }
    }

    private func modeName(_ mode: DividirBoletaLineMode) -> String {
        switch mode {
        case .equal: L10n.DividirBoleta.lineModeEqual
        case .portions: L10n.DividirBoleta.lineModePortions
        case .percent: L10n.DividirBoleta.lineModePercent
        case .amount: L10n.DividirBoleta.lineModeAmount
        }
    }

    // MARK: - Hoja de propina o servicio

    @ViewBuilder
    private func extraSheet(for target: DividirBoletaExtraEditorTarget, choices: [DividirBoletaPersonChoice]) -> some View {
        let existing = target.lineID.flatMap { id in model.lines.first { $0.id == id } }
        DividirBoletaExtraSheet(
            initial: existing.map(DividirBoletaLogic.extraDraft(for:))
                ?? DividirBoletaLogic.newExtraDraft(
                    kind: target.newKind, name: DividirBoletaExtraSheet.defaultName(kind: target.newKind, percent: 10)),
            isNew: existing == nil,
            consumptionCents: ReceiptSplitLogic.consumptionCents(model.lines),
            currencyCode: model.effectiveCurrency,
            peopleText: existing.map { names($0.assignees, in: choices) },
            onSave: { model.saveExtra($0) },
            onDelete: existing.map { line in { model.delete([line.id]) } }
        )
    }

    // MARK: - Textos

    private func blockedReason(_ calculation: DividirBoletaModel.Calculation) -> String? {
        // Más descuento que consumo: tampoco hay partes, pero la salida es bajar el descuento.
        if calculation.totalCents < 0 { return L10n.DividirBoleta.discountTooBig }
        if calculation.shares.isEmpty { return L10n.ReceiptSplit.nothingToSplit }
        if calculation.shares.values.contains(where: { $0 < 0 }) { return L10n.ReceiptSplit.negativeShare }
        return nil
    }

    private var totalMismatch: String? {
        guard let printed = model.printedTotal else { return nil }
        let read = model.readLinesTotal
        guard abs(read - printed) >= 0.01 else { return nil }
        return L10n.ReceiptSplit.printedTotalMismatch(
            printed: appPreferences.currency(printed, currencyCode: model.effectiveCurrency, forceFullPrecision: true),
            lines: appPreferences.currency(read, currencyCode: model.effectiveCurrency, forceFullPrecision: true))
    }

    private func kindText(_ line: ReceiptSplitLine) -> String {
        let kind = L10n.ReceiptSplit.kindLabel(line.kind)
        guard let percent = line.percent else { return kind }
        return "\(kind) · \(DividirBoletaLogic.percentText(percent))"
    }

    private func shareText(_ line: ReceiptSplitLine, in choices: [DividirBoletaPersonChoice]) -> String {
        switch line.extraShare {
        case .excluded: L10n.ReceiptSplit.shareExcluded
        case .proportional: L10n.ReceiptSplit.shareProportional
        case .equal: L10n.ReceiptSplit.shareEqual
        case .people: line.assignees.isEmpty ? L10n.ReceiptSplit.shareExcluded : names(line.assignees, in: choices)
        }
    }

    private func displayName(_ person: DividirBoletaPerson) -> String {
        person.isMe ? L10n.DividirBoleta.whoMe : person.name
    }

    private func names(_ ids: Set<String>, in choices: [DividirBoletaPersonChoice]) -> String {
        choices.filter { ids.contains($0.id) }.map(\.name).formatted(.list(type: .and))
    }

    private func money(_ cents: Int) -> String {
        appPreferences.currency(Double(cents) / 100, currencyCode: model.effectiveCurrency, forceFullPrecision: true)
    }
}

/// Qué abre la hoja de propina, servicio o descuento.
enum DividirBoletaExtraEditorTarget: Identifiable, Hashable {
    case new
    case newDiscount
    case edit(UUID)

    var id: String {
        switch self {
        case .new: "new"
        case .newDiscount: "newDiscount"
        case .edit(let id): id.uuidString
        }
    }

    /// Con qué tipo nace la hoja al añadir.
    var newKind: ReceiptLineKind { self == .newDiscount ? .discount : .tip }

    var lineID: UUID? {
        if case .edit(let id) = self { return id }
        return nil
    }
}

/// Qué línea abre su hoja.
struct DividirBoletaLineEditorTarget: Identifiable, Hashable {
    let lineID: UUID
    /// La abrió «Agregar línea».
    var isNew = false
    var id: UUID { lineID }
}

/// Una persona tal como sale en los menús de la revisión («Yo» para quien usa la app).
nonisolated struct DividirBoletaPersonChoice: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
}

// MARK: - Filas

/// Quién paga: la cápsula que manda en cada fila. En primary, nunca en el acento (Jürgen, 29-nov-2026).
struct DividirBoletaWhoChip: View {
    let text: String
    var muted = false
    var flagged = false
    var showsChevron = true

    var body: some View {
        HStack(spacing: DS.Spacing.xs) {
            Image(systemName: flagged ? "person.fill.questionmark" : "person.2.fill")
                .font(DS.Typography.caption)
            Text(text)
                .font(DS.Typography.subheadlineEmphasized)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if showsChevron {
                Image(systemName: "chevron.up.chevron.down")
                    .font(DS.Typography.caption)
            }
        }
        .foregroundStyle(muted ? Color.secondary : flagged ? DS.Semantic.warningForeground : Color.primary)
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xs)
        .background(Capsule().fill(Color.primary.opacity(muted ? 0.05 : 0.09)))
        .contentShape(Capsule())
    }
}

/// Un gasto: su nombre, el monto en segundo plano y debajo quién lo paga. La cápsula dice cuántos van y cómo se parte
/// («12 de 13 · Iguales») y abre la hoja de la línea (`DividirBoletaLineaSheet`); hasta el 21-dic-2026 abría un menú del
/// sistema que se cerraba en cada toque.
struct DividirBoletaItemRow: View, Equatable {
    let line: ReceiptSplitLine
    let whoText: String
    let amountText: String
    let isCustom: Bool
    let onOpen: () -> Void

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.line == rhs.line && lhs.whoText == rhs.whoText && lhs.amountText == rhs.amountText
            && lhs.isCustom == rhs.isCustom
    }

    var body: some View {
        #if DEBUG
        let _ = DividirBoletaRenderProbe.countRowBody()
        #endif
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Button(action: onOpen) {
                HStack(alignment: .firstTextBaseline) {
                    Text(line.description)
                        .font(DS.Typography.body)
                        .foregroundStyle(Color.primary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: DS.Spacing.sm)
                    Text(amountText)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Image(systemName: "pencil")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityHint(L10n.DividirBoleta.lineEditHint)
            .accessibilityIdentifier("dividir_boleta_edit_line_\(line.description)")
            if isCustom {
                Button(action: onOpen) {
                    DividirBoletaWhoChip(text: whoText, flagged: line.needsReview)
                }
                .buttonStyle(.borderless)
                .tint(Color.primary)
                .accessibilityLabel(L10n.DividirBoleta.reviewWhoPays(whoText))
                .accessibilityHint(L10n.DividirBoleta.lineChipHint)
                .accessibilityIdentifier("dividir_boleta_people_\(line.description)")
            } else {
                DividirBoletaWhoChip(text: whoText, muted: true, showsChevron: false)
                    .accessibilityLabel(L10n.DividirBoleta.reviewWhoPays(whoText))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dividir_boleta_line_\(line.description)")
    }
}

/// Una propina, servicio, impuesto o descuento: tocar su nombre abre su hoja; la cápsula elige el reparto.
struct DividirBoletaExtraRow: View, Equatable {
    let line: ReceiptSplitLine
    let kindText: String
    let amountText: String
    let shareText: String
    let people: [DividirBoletaPersonChoice]
    let onEdit: () -> Void
    let onShare: (ReceiptExtraShare) -> Void
    let onTogglePerson: (String) -> Void

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.line == rhs.line && lhs.kindText == rhs.kindText && lhs.amountText == rhs.amountText
            && lhs.shareText == rhs.shareText && lhs.people == rhs.people
    }

    var body: some View {
        #if DEBUG
        let _ = DividirBoletaRenderProbe.countRowBody()
        #endif
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Button(action: onEdit) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(line.description)
                            .font(DS.Typography.body)
                            .foregroundStyle(Color.primary)
                        Text(kindText)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: DS.Spacing.sm)
                    Text(amountText)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(line.isIncluded ? Color.secondary : Color.secondary.opacity(0.6))
                        .monospacedDigit()
                    Image(systemName: "pencil")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityHint(L10n.DividirBoleta.extraEditHint)
            .accessibilityIdentifier("dividir_boleta_edit_extra_\(line.description)")
            Menu {
                shareButton(.excluded, title: L10n.ReceiptSplit.shareExcluded)
                shareButton(.proportional, title: L10n.ReceiptSplit.shareProportional)
                shareButton(.equal, title: L10n.ReceiptSplit.shareEqual)
                Section(L10n.ReceiptSplit.sharePeople) {
                    ForEach(people) { person in
                        Button { onTogglePerson(person.id) } label: {
                            if line.extraShare == .people, line.assignees.contains(person.id) {
                                Label(person.name, systemImage: "checkmark")
                            } else {
                                Text(person.name)
                            }
                        }
                    }
                }
            } label: {
                DividirBoletaWhoChip(text: shareText, muted: !line.isIncluded)
            }
            .tint(Color.primary)
            .accessibilityIdentifier("dividir_boleta_extra_\(line.description)")
        }
    }

    private func shareButton(_ share: ReceiptExtraShare, title: String) -> some View {
        Button { onShare(share) } label: {
            if line.extraShare == share {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }
}

/// Lo que le toca a una persona en «A cada uno».
struct DividirBoletaShareRow: View, Equatable {
    let person: DividirBoletaPerson
    let index: Int
    let name: String
    let amountText: String

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.person == rhs.person && lhs.index == rhs.index && lhs.name == rhs.name && lhs.amountText == rhs.amountText
    }

    var body: some View {
        #if DEBUG
        let _ = DividirBoletaRenderProbe.countRowBody()
        #endif
        HStack(spacing: DS.Spacing.sm) {
            DividirBoletaAvatar(person: person, index: index)
            Text(name)
            Spacer()
            Text(amountText)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dividir_boleta_share_\(person.isMe ? "me" : person.name)")
    }
}
