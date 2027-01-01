//
//  DividirBoletaLineaSheet.swift
//  Yala
//
//  La hoja de una línea de «Revisa el reparto» (selector B y reparto B de Jürgen, 21-dic-2026, tras la cena de 13): la
//  lista entera de personas con casillas, los atajos «Todos», «Ninguno» e «Invertir» y cómo se parte la línea (Iguales,
//  Porciones, % o Monto). Arriba, el nombre y el monto de la línea, que también se escriben aquí al agregar una (YAL-942);
//  con «Por igual» solo están esos dos. Sustituye al menú del sistema, que se cerraba en cada toque: con 13 personas eran 13 vueltas.
//
//  Lo que la persona va marcando y escribiendo vive en el modelo (`DividirBoletaModel.lineDraft`), no en un `@State` de
//  la hoja: si iOS rehace el contenido sin cerrarla, no se pierde (regla de `swiftui-ds.md`). Cancelar no toca la línea;
//  Listo la cambia, y solo se activa cuando lo escrito cuadra con el total de la línea.
//

import SwiftUI

struct DividirBoletaLineaSheet: View {
    @Bindable var model: DividirBoletaModel
    let line: ReceiptSplitLine
    /// «Agregar línea»: sin borrar, y con «Guardar y agregar otra».
    var isNew = false
    /// Borrar la línea: la quita quien abrió la hoja, cuando se cierra.
    var onDelete: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var focusedPerson: String?
    @ScaledMetric(relativeTo: .body) private var fieldWidth: CGFloat = 72
    @ScaledMetric(relativeTo: .body) private var stepSide: CGFloat = 32

    /// Los campos de la línea, en el mismo foco que los de las personas (cuyas claves son ids).
    private static let nameField = "line_name"
    private static let priceField = "line_price"

    private var lineCents: Int { model.draftLineCents }
    private var order: [String] { model.people.map(\.id) }

    var body: some View {
        let draft = model.lineDraft
        let preview = DividirBoletaLogic.linePreview(draft, lines: model.linesWithDraft, people: model.people)
        let canConfirm = model.canCommitLineDraft
        let isCustom = model.mode == .byLines
        NavigationStack {
            List {
                lineSection(canConfirm: canConfirm)

                if isCustom {
                    Section {
                        Picker(L10n.DividirBoleta.lineModeLabel, selection: $model.lineDraft.mode) {
                            ForEach(DividirBoletaLineMode.allCases, id: \.self) { mode in
                                Text(modeTitle(mode)).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel(L10n.DividirBoleta.lineModeLabel)
                        .accessibilityIdentifier("dividir_boleta_linea_modo")
                        shortcuts
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: DS.Spacing.xs, leading: 0, bottom: DS.Spacing.xs, trailing: 0))

                    if let status = statusText(draft) {
                        Section {
                            Label {
                                Text(status.text)
                                    .foregroundStyle(status.fits ? Color.primary : DS.Semantic.warningForeground)
                            } icon: {
                                Image(systemName: status.fits ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                    .foregroundStyle(status.fits ? DS.Semantic.successForeground : DS.Semantic.warningForeground)
                            }
                            .font(DS.Typography.subheadlineEmphasized)
                            .monospacedDigit()
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("dividir_boleta_linea_balance")
                            if DividirBoletaLogic.canFillEmpty(draft, lineCents: lineCents, order: order) {
                                Button {
                                    model.lineDraft = DividirBoletaLogic.fillingEmpty(draft, lineCents: lineCents, order: order)
                                    DS.Haptic.selection()
                                } label: {
                                    Label(L10n.DividirBoleta.lineFillEmpty, systemImage: "wand.and.stars")
                                        .font(DS.Typography.body)
                                        .foregroundStyle(Color.primary)
                                        // Con texto grande pasa a dos líneas: sin esto, la segunda sale centrada.
                                        .multilineTextAlignment(.leading)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                                .accessibilityIdentifier("dividir_boleta_linea_repartir_vacios")
                            }
                        }
                    }

                    Section {
                        everyoneRow(isOn: draft.marked.isEmpty)
                        ForEach(Array(model.people.enumerated()), id: \.element.id) { index, person in
                            personRow(person, index: index, draft: draft, cents: preview[person.id])
                        }
                    } header: {
                        Text(L10n.DividirBoleta.reviewWhoPaysMenu)
                    } footer: {
                        if let footer = footerText(draft) {
                            Text(footer)
                                .accessibilityIdentifier("dividir_boleta_linea_pie")
                        }
                    }
                }

                if !isNew {
                    Section {
                        Button(role: .destructive) {
                            onDelete()
                            dismiss()
                        } label: {
                            Text(L10n.Action.delete)
                                .frame(maxWidth: .infinity)
                        }
                        .accessibilityIdentifier("dividir_boleta_linea_borrar")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            // Una List: el `onTapGesture` de `dismissKeyboardOnTap()` se comería los toques de las filas.
            .dividirBoletaDismissesKeyboardOnOutsideTap()
            .tint(Color.primary)
            .accessibilityIdentifier("dividir_boleta_linea_sheet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(isNew ? L10n.DividirBoleta.lineNewTitle : line.description)
                            .font(DS.Typography.subheadlineEmphasized)
                            .lineLimit(1)
                        Text(isCustom
                             ? L10n.DividirBoleta.lineSubtitle(money(lineCents), draft.marked.count, model.people.count)
                             : money(lineCents))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .accessibilityIdentifier("dividir_boleta_linea_contador")
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarTextButton(L10n.Action.cancel) { dismiss() }
                        .accessibilityIdentifier("dividir_boleta_linea_cancelar")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(
                        action: confirm,
                        isDisabled: !canConfirm,
                        accessibilityID: "dividir_boleta_linea_listo",
                        accessibilityName: L10n.Action.done
                    )
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    YalaToolbarTextButton(L10n.Action.done) { focusedPerson = nil }
                        .accessibilityIdentifier("dividir_boleta_linea_teclado_listo")
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .task { if isNew { focusedPerson = Self.nameField } }
    }

    // MARK: - Piezas

    /// El nombre a la izquierda y el monto a la derecha, como en la boleta; con texto muy grande, uno debajo del otro.
    private func lineSection(canConfirm: Bool) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.md))
        return Section {
            layout {
                TextField(
                    L10n.DividirBoleta.lineProduct,
                    text: $model.lineDraft.name,
                    prompt: Text(L10n.DividirBoleta.lineProductExample).foregroundStyle(.tertiary)
                )
                .textInputAutocapitalization(.sentences)
                .submitLabel(.next)
                .focused($focusedPerson, equals: Self.nameField)
                .onSubmit { focusedPerson = Self.priceField }
                .accessibilityLabel(L10n.DividirBoleta.lineProduct)
                .accessibilityIdentifier("dividir_boleta_linea_nombre")
                HStack(spacing: DS.Spacing.xs) {
                    Text(model.effectiveCurrency)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                    TextField(
                        L10n.DividirBoleta.linePrice,
                        text: $model.lineDraft.priceText,
                        prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary)
                    )
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .amountKeyboard()
                    .focused($focusedPerson, equals: Self.priceField)
                    .frame(width: fieldWidth * 1.2)
                    .accessibilityLabel(L10n.DividirBoleta.linePrice)
                    .accessibilityIdentifier("dividir_boleta_linea_precio")
                }
            }
            .font(DS.Typography.body)
            if isNew {
                Button(action: saveAndAddAnother) {
                    Label(L10n.DividirBoleta.lineSaveAndAdd, systemImage: "plus.circle.fill")
                        .font(DS.Typography.body)
                        .foregroundStyle(canConfirm ? Color.primary : Color.secondary)
                        .multilineTextAlignment(.leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(!canConfirm)
                .accessibilityIdentifier("dividir_boleta_linea_otra")
            }
        }
    }

    private func saveAndAddAnother() {
        model.commitLineDraft()
        model.beginNewLine()
        DS.Haptic.success()
        focusedPerson = Self.nameField
    }

    /// «Todos», «Ninguno» e «Invertir»: «Todos» y quitar a uno deja a alguien fuera en dos toques.
    private var shortcuts: some View {
        HStack(spacing: DS.Spacing.sm) {
            shortcut(L10n.DividirBoleta.lineAll, id: "dividir_boleta_linea_todos") {
                model.lineDraft.marked = Set(order)
            }
            shortcut(L10n.DividirBoleta.lineNone, id: "dividir_boleta_linea_ninguno") {
                model.lineDraft.marked = []
            }
            shortcut(L10n.DividirBoleta.lineInvert, id: "dividir_boleta_linea_invertir") {
                model.lineDraft.marked = Set(order).subtracting(model.lineDraft.marked)
            }
            Spacer(minLength: 0)
        }
    }

    private func shortcut(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            DS.Haptic.selection()
        } label: {
            Text(title)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(Color.primary)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .contentControlFill(Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier(id)
    }

    /// «Entre todos», como en el menú de antes: la línea sin nadie marcado, en partes iguales entre todos.
    private func everyoneRow(isOn: Bool) -> some View {
        Button {
            model.lineDraft.marked = []
            model.lineDraft.mode = .equal
            DS.Haptic.selection()
        } label: {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(DS.Typography.title3)
                    .foregroundStyle(isOn ? Color.primary : Color.secondary)
                    .accessibilityHidden(true)
                Image(systemName: "person.3.fill")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(L10n.ReceiptSplit.everyone)
                    .font(DS.Typography.body)
                    .foregroundStyle(Color.primary)
                Spacer(minLength: DS.Spacing.sm)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("dividir_boleta_linea_entre_todos")
    }

    private func personRow(_ person: DividirBoletaPerson, index: Int, draft: DividirBoletaLineDraft, cents: Int?) -> some View {
        let isOn = draft.marked.contains(person.id)
        let name = person.isMe ? L10n.DividirBoleta.whoMe : person.name
        let key = person.isMe ? "me" : person.name
        let detail = isOn ? money(cents ?? 0) : L10n.DividirBoleta.lineNotPaying
        // Con texto de accesibilidad el control baja a su propia línea: al lado, dejaba el nombre en una columna de una
        // letra (YAL-698). A tamaño normal, la fila de siempre.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
        return layout {
            Button {
                if isOn { model.lineDraft.marked.remove(person.id) } else { model.lineDraft.marked.insert(person.id) }
                DS.Haptic.selection()
            } label: {
                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .font(DS.Typography.title3)
                        .foregroundStyle(isOn ? Color.primary : Color.secondary)
                        .accessibilityHidden(true)
                    DividirBoletaAvatar(person: person, index: index)
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(name)
                            .font(DS.Typography.body)
                            .foregroundStyle(Color.primary)
                        Text(detail)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Spacer(minLength: DS.Spacing.sm)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityValue(detail)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            .accessibilityIdentifier("dividir_boleta_linea_persona_\(key)")

            if isOn {
                switch draft.mode {
                case .equal:
                    EmptyView()
                case .portions:
                    portionsStepper(person.id, name: name, key: key, value: draft.portions[person.id] ?? 1)
                case .percent:
                    valueField(person.id, key: "pct_\(key)", prompt: "—", label: L10n.DividirBoleta.linePercentOf(name),
                               text: $model.lineDraft[percentText: person.id], suffix: "%")
                case .amount:
                    valueField(person.id, key: "monto_\(key)", prompt: "0.00", label: L10n.DividirBoleta.lineAmountOf(name),
                               text: $model.lineDraft[amountText: person.id], suffix: nil)
                }
            }
        }
    }

    private func portionsStepper(_ id: String, name: String, key: String, value: Int) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            Button {
                model.lineDraft.portions[id] = max(0, value - 1)
                DS.Haptic.selection()
            } label: {
                Image(systemName: "minus")
                    .font(DS.Typography.subheadlineEmphasized)
                    .frame(minWidth: stepSide, minHeight: stepSide)
                    .contentControlFill(Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .disabled(value <= 0)
            .accessibilityLabel(L10n.DividirBoleta.lineLessPortions(name))
            .accessibilityIdentifier("dividir_boleta_linea_menos_\(key)")
            Text(verbatim: "×\(value)")
                .font(DS.Typography.subheadlineEmphasized)
                .monospacedDigit()
                .frame(minWidth: stepSide)
                .accessibilityIdentifier("dividir_boleta_linea_porciones_\(key)")
            Button {
                model.lineDraft.portions[id] = min(DividirBoletaLogic.maxPortions, value + 1)
                DS.Haptic.selection()
            } label: {
                Image(systemName: "plus")
                    .font(DS.Typography.subheadlineEmphasized)
                    .frame(minWidth: stepSide, minHeight: stepSide)
                    .contentControlFill(Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .disabled(value >= DividirBoletaLogic.maxPortions)
            .accessibilityLabel(L10n.DividirBoleta.lineMorePortions(name))
            .accessibilityIdentifier("dividir_boleta_linea_mas_\(key)")
        }
        .foregroundStyle(Color.primary)
    }

    private func valueField(
        _ id: String, key: String, prompt: String, label: String, text: Binding<String>, suffix: String?
    ) -> some View {
        HStack(spacing: DS.Spacing.xxs) {
            TextField(label, text: text, prompt: Text(verbatim: prompt).foregroundStyle(.tertiary))
                .font(DS.Typography.body)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .amountKeyboard()
                .focused($focusedPerson, equals: id)
                .frame(width: fieldWidth)
                .accessibilityLabel(label)
                .accessibilityIdentifier("dividir_boleta_linea_\(key)")
            if let suffix {
                Text(verbatim: suffix)
                    .font(DS.Typography.body)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
    }

    // MARK: - Textos

    private func modeTitle(_ mode: DividirBoletaLineMode) -> String {
        switch mode {
        case .equal: L10n.DividirBoleta.lineModeEqual
        case .portions: L10n.DividirBoleta.lineModePortions
        case .percent: L10n.DividirBoleta.lineModePercent
        case .amount: L10n.DividirBoleta.lineModeAmount
        }
    }

    /// La franja en vivo de % y Monto: lo que falta, lo que sobra o que cuadra.
    private func statusText(_ draft: DividirBoletaLineDraft) -> (text: String, fits: Bool)? {
        guard !draft.marked.isEmpty else { return nil }
        switch DividirBoletaLogic.balance(draft, lineCents: lineCents) {
        case nil:
            return nil
        case .fits:
            return (L10n.DividirBoleta.lineFits(money(lineCents)), true)
        case .missing(let units):
            return (L10n.DividirBoleta.lineMissing(amountText(units, draft: draft)), false)
        case .over(let units):
            return (L10n.DividirBoleta.lineOver(amountText(units, draft: draft)), false)
        }
    }

    /// En Monto, la diferencia en dinero; en %, el dinero y el porcentaje («S/ 22.00 · 10 %»).
    private func amountText(_ units: Int, draft: DividirBoletaLineDraft) -> String {
        guard draft.mode == .percent else { return money(units) }
        let cents = DividirBoletaLogic.cents(ofPercentUnits: units, lineCents: lineCents)
        return "\(money(cents)) · \(DividirBoletaLineaTexto.percent(units: units, locale: LanguageManager.resolved.locale))"
    }

    private func footerText(_ draft: DividirBoletaLineDraft) -> String? {
        if draft.marked.isEmpty { return L10n.DividirBoleta.lineEveryoneHint }
        guard draft.mode == .portions else { return nil }
        let total = DividirBoletaLogic.totalPortions(draft)
        guard total > 0 else { return L10n.DividirBoleta.lineNoPortions }
        let perPortion = DividirBoletaLineaTexto.centsPerPortion(lineCents: lineCents, portions: total)
        return L10n.DividirBoleta.linePortionsSummary(money(perPortion), total)
    }

    private func money(_ cents: Int) -> String {
        appPreferences.currency(Double(cents) / 100, currencyCode: model.effectiveCurrency, forceFullPrecision: true)
    }

    private func confirm() {
        model.commitLineDraft()
        DS.Haptic.success()
        dismiss()
    }
}

/// Las cifras de la hoja que solo se leen: no deciden el reparto (eso es `ReceiptSplitLogic.weightedSplit`).
nonisolated enum DividirBoletaLineaTexto {
    /// Lo que toca por porción, al céntimo más cercano: S/ 48.00 entre 7 son 6.86, no 6.85.
    static func centsPerPortion(lineCents: Int, portions: Int) -> Int {
        guard portions > 0 else { return 0 }
        return Int((Double(lineCents) / Double(portions)).rounded())
    }

    /// Centésimas de punto con el formato del idioma: «100%» en inglés, «100 %» en español. El espacio de iOS no se
    /// parte, así que el «%» nunca cae solo a la línea siguiente.
    static func percent(units: Int, locale: Locale) -> String {
        (Double(units) / 10_000).formatted(.percent.precision(.fractionLength(0...2)).locale(locale))
    }
}
