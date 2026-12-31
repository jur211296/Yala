//
//  DividirBoletaExtraSheet.swift
//  Yala
//
//  La hoja de una propina, servicio, impuesto o descuento de «Dividir una boleta» (encargo del 29-nov-2026): nombre editable,
//  porcentaje del subtotal o monto fijo, y cómo se reparte. La misma hoja añade una nueva y edita o borra una que ya está,
//  venga de la IA (la boleta, el texto o la voz) o de la persona: antes, la de la IA no se podía editar. Un descuento a toda
//  la cuenta (YAL-908) es la misma hoja con su título y sin el selector Propina/Servicio: resta en vez de sumar.
//

import SwiftUI

struct DividirBoletaExtraSheet: View {
    let initial: DividirBoletaExtraDraft
    let isNew: Bool
    /// Lo consumido, en céntimos: la base del porcentaje.
    let consumptionCents: Int
    let currencyCode: String
    /// «Carla y Martín» si hoy la pagan solo ellos (el reparto «solo para» se elige en la revisión).
    let peopleText: String?
    let onSave: (DividirBoletaExtraDraft) -> Void
    let onDelete: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(AppPreferences.self) private var appPreferences

    @State private var draft: DividirBoletaExtraDraft
    @State private var valueText: String
    /// El último nombre puesto solo. Si el nombre ya no es ese, lo escribió la persona y cambiar el tipo o el % no lo toca.
    @State private var automaticName: String?
    @FocusState private var valueFocused: Bool

    init(
        initial: DividirBoletaExtraDraft,
        isNew: Bool,
        consumptionCents: Int,
        currencyCode: String,
        peopleText: String?,
        onSave: @escaping (DividirBoletaExtraDraft) -> Void,
        onDelete: (() -> Void)?
    ) {
        self.initial = initial
        self.isNew = isNew
        self.consumptionCents = consumptionCents
        self.currencyCode = currencyCode
        self.peopleText = peopleText
        self.onSave = onSave
        self.onDelete = onDelete
        _draft = State(initialValue: initial)
        _valueText = State(initialValue: DividirBoletaLogic.valueText(initial.value, isPercent: initial.isPercent))
        let usesDefaultName = isNew || initial.name == Self.defaultName(
            kind: initial.kind, percent: initial.isPercent ? initial.value : nil)
        _automaticName = State(initialValue: usesDefaultName ? initial.name : nil)
    }

    /// Las formas de repartir que ofrece la hoja. «Solo para» se elige en la revisión; aquí sale si ya lo era.
    private var shareOptions: [(share: ReceiptExtraShare, title: String)] {
        var options: [(share: ReceiptExtraShare, title: String)] = [
            (.proportional, L10n.ReceiptSplit.shareProportional),
            (.equal, L10n.ReceiptSplit.shareEqual),
        ]
        if let peopleText, initial.share == .people { options.append((.people, peopleText)) }
        options.append((.excluded, L10n.ReceiptSplit.shareExcluded))
        return options
    }

    private var parsedValue: Double? { DividirBoletaLogic.parseValue(valueText, isPercent: draft.isPercent) }

    private var canSave: Bool { parsedValue != nil }

    private var title: String {
        guard isNew else { return L10n.ReceiptSplit.kindLabel(draft.kind) }
        return draft.kind == .discount ? L10n.DividirBoleta.addDiscount : L10n.ReceiptSplit.addSurcharge
    }

    var body: some View {
        NavigationStack {
            List {
                if draft.kind == .tip || draft.kind == .service {
                    Section {
                        Picker(L10n.ReceiptSplit.addSurcharge, selection: $draft.kind) {
                            Text(L10n.ReceiptSplit.kindLabel(.tip)).tag(ReceiptLineKind.tip)
                            Text(L10n.ReceiptSplit.kindLabel(.service)).tag(ReceiptLineKind.service)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel(L10n.ReceiptSplit.addSurcharge)
                        .accessibilityIdentifier("dividir_boleta_extra_kind")
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                }

                Section {
                    TextField(L10n.DividirBoleta.extraName, text: $draft.name)
                        .textInputAutocapitalization(.sentences)
                        .accessibilityIdentifier("dividir_boleta_extra_name")
                } header: {
                    Text(L10n.DividirBoleta.extraName)
                }

                Section {
                    Picker(L10n.DividirBoleta.extraValue, selection: $draft.isPercent) {
                        Text(L10n.DividirBoleta.extraPercent).tag(true)
                        Text(L10n.DividirBoleta.extraAmount).tag(false)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel(L10n.DividirBoleta.extraValue)
                    .accessibilityIdentifier("dividir_boleta_extra_mode")
                    HStack(spacing: DS.Spacing.sm) {
                        if !draft.isPercent {
                            Text(currencyCode)
                                .font(DS.Typography.headline)
                                .foregroundStyle(.secondary)
                        }
                        TextField(
                            L10n.DividirBoleta.extraValue,
                            text: $valueText,
                            prompt: Text(verbatim: draft.isPercent ? "10" : "0.00").foregroundStyle(.tertiary)
                        )
                        .font(DS.Typography.title3)
                        .amountKeyboard()
                        .focused($valueFocused)
                        .accessibilityIdentifier("dividir_boleta_extra_value")
                        if draft.isPercent {
                            Text(verbatim: "%")
                                .font(DS.Typography.headline)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text(L10n.DividirBoleta.extraValue)
                } footer: {
                    if draft.isPercent, let percent = parsedValue {
                        Text(L10n.DividirBoleta.extraEquivalent(money(ReceiptSplitLogic.percentCents(percent, ofConsumption: consumptionCents))))
                            .accessibilityIdentifier("dividir_boleta_extra_equivalent")
                    }
                }

                Section {
                    ForEach(shareOptions, id: \.share) { option in
                        Button {
                            draft.share = option.share
                        } label: {
                            HStack {
                                Text(option.title)
                                    .foregroundStyle(Color.primary)
                                Spacer(minLength: DS.Spacing.sm)
                                if draft.share == option.share {
                                    Image(systemName: "checkmark")
                                        .font(DS.Typography.subheadlineEmphasized)
                                        .foregroundStyle(Color.primary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(draft.share == option.share ? .isSelected : [])
                        .accessibilityIdentifier("dividir_boleta_extra_share_\(option.share.rawValue)")
                    }
                } header: {
                    Text(L10n.DividirBoleta.extraShare)
                }

                if let onDelete {
                    Section {
                        Button(role: .destructive) {
                            onDelete()
                            dismiss()
                        } label: {
                            Text(L10n.Action.delete)
                                .frame(maxWidth: .infinity)
                        }
                        .accessibilityIdentifier("dividir_boleta_extra_delete")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            // Tocar fuera del campo baja el teclado (QA guiado de la 2.3 build 13). Es una List: el `onTapGesture` de
            // `dismissKeyboardOnTap()` se comería los toques de las filas, así que va el reconocedor que no los quita.
            .dividirBoletaDismissesKeyboardOnOutsideTap()
            .accessibilityIdentifier("dividir_boleta_extra_sheet")
            .tint(Color.primary)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                        .accessibilityIdentifier("dividir_boleta_extra_cancel")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: save, isDisabled: !canSave, accessibilityID: "dividir_boleta_extra_save")
                }
                // Con el teclado abierto, «Cómo se reparte» queda debajo: «Listo» lo baja.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    YalaToolbarTextButton(L10n.Action.done) { valueFocused = false }
                        .accessibilityIdentifier("dividir_boleta_extra_keyboard_done")
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .onChange(of: draft.kind) { _, _ in refreshAutomaticName() }
        .onChange(of: draft.isPercent) { _, isPercent in switchUnit(toPercent: isPercent) }
        .onChange(of: valueText) { _, _ in refreshAutomaticName() }
    }

    // MARK: - Acciones

    /// Mientras la persona no escriba el nombre, sigue al tipo y al %: «Propina 10 %» → «Servicio 15 %».
    private func refreshAutomaticName() {
        guard let automaticName, draft.name == automaticName else {
            automaticName = nil
            return
        }
        let name = Self.defaultName(kind: draft.kind, percent: draft.isPercent ? parsedValue : nil)
        draft.name = name
        self.automaticName = name
    }

    /// «Propina 10 %», «Servicio 15 %», «Descuento 20 %»; sin un % entero, el tipo a secas.
    static func defaultName(kind: ReceiptLineKind, percent: Double?) -> String {
        guard let percent, percent == percent.rounded(), percent >= 1 else { return L10n.ReceiptSplit.kindLabel(kind) }
        switch kind {
        case .tip, .service: return L10n.ReceiptSplit.surchargeTitle(kind: kind, percent: Int(percent))
        case .discount: return L10n.DividirBoleta.discountPercentName(Int(percent))
        case .item, .tax: return L10n.ReceiptSplit.kindLabel(kind)
        }
    }

    /// Pasar de % a monto (o al revés) conserva lo que vale: 10 % de 237,00 pasa a 23,70.
    private func switchUnit(toPercent isPercent: Bool) {
        if let value = parsedValue {
            let converted = DividirBoletaLogic.converted(value, toPercent: isPercent, consumptionCents: consumptionCents)
            valueText = DividirBoletaLogic.valueText(converted, isPercent: isPercent)
        }
        refreshAutomaticName()
    }

    private func save() {
        guard let value = parsedValue else { return }
        var result = draft
        result.value = value
        if result.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.name = L10n.ReceiptSplit.kindLabel(result.kind)
        }
        onSave(result)
        DS.Haptic.success()
        dismiss()
    }

    private func money(_ cents: Int) -> String {
        appPreferences.currency(Double(cents) / 100, currencyCode: currencyCode, forceFullPrecision: true)
    }
}
