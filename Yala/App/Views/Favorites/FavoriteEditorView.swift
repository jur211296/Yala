//
//  FavoriteEditorView.swift
//  Yala
//
//  Editor for favorite payment templates.
//  Based on NewTransactionView but without date. Un favorito de TRANSFERENCIA se edita como tal (card 93ta): origen y
//  destino, sin categoría ni etiquetas y sin convertirlo en gasto o ingreso. Uno nuevo desde aquí sigue siendo gasto o
//  ingreso: los de transferencia nacen en el formulario de registro.
//

import SwiftData
import SwiftUI

// MARK: - Favorite Editor View

struct FavoriteEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    @State private var viewModel = FavoriteEditorViewModel()

    // Editing mode
    let favorite: FavoritePayment?

    // Form state
    @State private var name: String = ""
    @State private var transactionType: TransactionType = .expense
    @State private var amountString: String = ""
    @State private var note: String = ""
    @State private var selectedAccount: Account?
    @State private var selectedDestinationAccount: Account?
    @State private var selectedSubcategory: Subcategory?
    @State private var selectedTags: [Tag] = []
    @State private var selectedNeed: SubcategoryNeed?

    // Initial values for change detection (edit mode)
    @State private var initialName: String = ""
    @State private var initialTransactionType: TransactionType = .expense
    @State private var initialAmountString: String = ""
    @State private var initialNote: String = ""
    @State private var initialAccountID: PersistentIdentifier?
    @State private var initialDestinationAccountID: PersistentIdentifier?
    @State private var initialSubcategoryID: PersistentIdentifier?
    @State private var initialTagIDs: Set<PersistentIdentifier> = []
    @State private var initialNeed: SubcategoryNeed?

    // Sheet states
    @State private var showAccountSelector = false
    @State private var showDestinationAccountSelector = false
    @State private var showSubcategorySelector = false
    @State private var showTagSelector = false
    @State private var showNeedSelector = false
    @State private var showDeleteConfirmation = false

    @ScaledMetric(relativeTo: .largeTitle) private var scaledAmountSize: CGFloat = 64 // A11Y-DT: @ScaledMetric
    @ScaledMetric(relativeTo: .largeTitle) private var heroAmountSize: CGFloat = 64
    @ScaledMetric(relativeTo: .title) private var currencySymbolSize: CGFloat = 28

    @FocusState private var isNameFieldFocused: Bool
    @FocusState private var isAmountFieldFocused: Bool
    /// El cursor del monto: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var amountSelection: TextSelection?

    /// Lo respondido en el asistente de «Nuevo favorito» antes de tocar «Usar formulario» (encargo del 17-nov). Con él,
    /// el formulario arranca relleno y la X o el gesto de bajar preguntan antes de tirarlo.
    let wizardPrefill: FavoriteWizardPrefill?
    @State private var showDiscardWizard = false

    init(favorite: FavoritePayment? = nil, wizardPrefill: FavoriteWizardPrefill? = nil) {
        self.favorite = favorite
        self.wizardPrefill = favorite == nil ? wizardPrefill : nil
        _opensAsTransfer = State(initialValue: Self.isTransferFavorite(favorite))
    }

    var body: some View {
        NavigationStack {
            // Con los selectores en filas que bajan (registro unificado) el editor puede crecer: va en el molde del scroll
            // con alto mínimo (`swiftui-ds.md`), que cuando cabe reparte igual con los `Spacer`s y no desplaza.
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: DS.Spacing.none) {
                        // Gasto, Ingreso o Transferencia, como el formulario (decisión 70 de 2.3)
                        transactionTypeSelector
                            .padding(.top, DS.Spacing.sm)

                        Spacer()

                        // Central content
                        centralContent

                        Spacer()

                        // Bottom selection chips
                        bottomChips
                            .padding(.bottom, favorite == nil ? DS.Spacing.lg : DS.Spacing.sm)

                        // «Eliminar favorito» al fondo del editor, donde se busca (L7-14): antes solo se borraba
                        // deslizando la fila o desde «Editar».
                        if favorite != nil {
                            Button(role: .destructive) {
                                showDeleteConfirmation = true
                            } label: {
                                Text(L10n.UXL7.Favorites.delete)
                                    .font(DS.Typography.bodyBold)
                                    .foregroundStyle(DS.Semantic.errorForeground)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, DS.Spacing.md)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .padding(.bottom, DS.Spacing.lg)
                            .accessibilityIdentifier("favorite_editor_delete")
                        }
                    }
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .dismissKeyboardOnTap()
            .yalaScreenBackground(.subtle)
            .navigationTitle(favorite != nil ? L10n.Favorites.editTitle : L10n.Favorites.newTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        if wizardPrefill != nil { showDiscardWizard = true } else { dismiss() }
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(
                        action: { saveFavorite() },
                        isDisabled: !canSave
                    )
                }
            }
            .sheet(isPresented: $showAccountSelector) {
                AccountSelectorSheet(
                    selectedAccount: $selectedAccount,
                    title: isTransfer ? L10n.Transaction.sourceAccount : L10n.Transaction.account,
                    excludeAccount: isTransfer ? selectedDestinationAccount : nil
                )
            }
            .sheet(isPresented: $showDestinationAccountSelector) {
                AccountSelectorSheet(
                    selectedAccount: $selectedDestinationAccount,
                    title: L10n.Transaction.destinationAccount,
                    excludeAccount: selectedAccount
                )
            }
            .sheet(isPresented: $showSubcategorySelector) {
                SubcategorySelectorSheet(
                    selectedSubcategory: $selectedSubcategory,
                    transactionType: transactionType
                )
            }
            .sheet(isPresented: $showTagSelector) {
                TagSelectorSheet(selectedTags: $selectedTags)
            }
            .sheet(isPresented: $showNeedSelector) {
                NeedSelectorSheet(
                    selectedNeed: Binding(
                        get: { selectedNeed ?? selectedSubcategory?.need ?? .unclassified },
                        set: { selectedNeed = $0 }
                    )
                )
                .yalaSheetDetents([.medium])
            }
            .onChange(of: showAccountSelector) { _, isPresenting in
                if isPresenting {
                    isNameFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: showDestinationAccountSelector) { _, isPresenting in
                if isPresenting {
                    isNameFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: showSubcategorySelector) { _, isPresenting in
                if isPresenting {
                    isNameFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: showTagSelector) { _, isPresenting in
                if isPresenting {
                    isNameFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: showNeedSelector) { _, isPresenting in
                if isPresenting {
                    isNameFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .alert(
                L10n.Common.error,
                isPresented: Binding(
                    get: { viewModel.showSaveError },
                    set: { _ in viewModel.dismissSaveError() }
                ),
                actions: {
                    Button(L10n.Common.understood, role: .cancel) {}
                },
                message: {
                    Text(L10n.Common.saveError)
                }
            )
        }

        .alert(L10n.UXL7.Favorites.deleteConfirmTitle, isPresented: $showDeleteConfirmation) {
            Button(L10n.Action.delete, role: .destructive) {
                guard let favorite else { return }
                if viewModel.deleteFavorite(favorite) {
                    dismiss()
                }
            }
            Button(L10n.Action.cancel, role: .cancel) {}
        } message: {
            Text(L10n.UXL7.Favorites.deleteConfirmMessage)
        }
        .modifier(FavoriteWizardDiscardPresentation(isActive: wizardPrefill != nil, isPresented: $showDiscardWizard) {
            dismiss()
        })
        .onAppear {
            viewModel.setContext(modelContext)
            loadFavoriteData()
            // Auto-focus name field for new favorites (con lo respondido en el asistente, el nombre ya viene)
            if favorite == nil && wizardPrefill == nil {
                Task {
                    try? await Task.sleep(for: .milliseconds(500))
                    isNameFieldFocused = true
                }
            }
        }
        .onChange(of: selectedSubcategory) { _, newSubcategory in
            if let subcategory = newSubcategory {
                selectedNeed = subcategory.need
            } else {
                selectedNeed = nil
            }
        }
    }

    // MARK: - Transaction Type Selector

    /// Los tres tipos del formulario (decisión 70 de la revisión 2.3): antes, «Gastos · Ingresos» y una transferencia
    /// solo se creaba desde el formulario.
    private var availableTransactionTypes: [TransactionType] {
        FavoriteEditorTypeLogic.availableTypes(isExpensesOnlyMode: sessionState.isExpensesOnlyMode)
    }

    /// El favorito que se edita es una transferencia (card 93ta). Se lee del FAVORITO y no del estado: un favorito de
    /// transferencia no se convierte en gasto o ingreso desde aquí. Copiado al crear la vista: «Eliminar» borra el
    /// favorito y el editor sigue presentado mientras se cierra, y en iOS 27.x leer un modelo borrado aborta (card 1w89).
    @State private var opensAsTransfer: Bool

    /// Origen y destino en vez de cuenta, categoría y etiquetas: un favorito de transferencia, o «Transferencia» elegida.
    private var isTransfer: Bool {
        opensAsTransfer || transactionType == .transfer
    }

    /// Mira antes de leer: si quien presenta el editor lo vuelve a crear con el favorito ya borrado, el valor se ignora
    /// (manda el `@State` de la primera vez), pero la lectura correría igual.
    private static func isTransferFavorite(_ favorite: FavoritePayment?) -> Bool {
        guard let favorite, !favorite.isDeleted, favorite.modelContext != nil else { return false }
        return favorite.type == .transfer
    }

    @ViewBuilder
    private var transactionTypeSelector: some View {
        // Una transferencia no se cambia de tipo: sin selector, como el formulario cuando solo cabe un tipo
        // (`TransactionTypeSelectorView` también se esconde con uno).
        if !opensAsTransfer { typeSelector }
    }

    private var typeSelector: some View {
        HStack(spacing: DS.Spacing.none) {
            ForEach(availableTransactionTypes, id: \.self) { type in
                Button {
                    dsWithAnimation(reduceMotion) {
                        transactionType = type
                        selectedSubcategory = nil
                    }
                } label: {
                    // Con tres tipos, la letra y el margen del selector del formulario: «Transferencia» no cabía.
                    Text(FavoriteEditorTypeLogic.title(for: type))
                        .font(DS.Typography.subheadline)
                        .fontWeight(transactionType == type ? .semibold : .regular)
                        .foregroundStyle(transactionType == type ? .white : .secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Chip.paddingH)
                        .background {
                            if transactionType == type {
                                Capsule()
                                    .fill(type.color)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(transactionType == type ? .isSelected : [])
                .accessibilityIdentifier("favorite_editor_type_\(type.rawValue)")
            }
        }
        .padding(DS.Spacing.xs)
        .background(
            Capsule()
                .fill(Color.primary.opacity(0.08))
        )
        .padding(.horizontal, DS.Spacing.lg)
    }

    // MARK: - Central Content

    private var centralContent: some View {
        VStack(spacing: DS.Spacing.xxl) {
            // Name field
            TextField(L10n.Favorites.namePlaceholder, text: $name)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("favorite_name_field")
                .focused($isNameFieldFocused)
                .padding(.horizontal, DS.Spacing.xxxxl)
                .tint(Color.primary)

            // La descripción, con el estilo de la hoja B1 de Nuevo registro.
            TextField(L10n.Favorites.descriptionPlaceholder, text: $note)
                .recordDescriptionStyle()

            // El monto con la cápsula de moneda a su izquierda (B1).
            amountDisplay

            // La subcategoría bajo el monto, rellena, con «● Categoría · ● Necesidad ▾» (B1). Una transferencia no lleva.
            if !isTransfer {
                subcategoryBlock
            }
        }
    }

    private var subcategoryBlock: some View {
        VStack(spacing: DS.Spacing.sm) {
            SelectionChip(
                icon: "tag",
                text: selectedSubcategory?.name ?? L10n.Transaction.subcategory,
                isSelected: selectedSubcategory != nil,
                color: subcategoryChipColor,
                fillsWhenSelected: true
            ) {
                showSubcategorySelector = true
            }
            .accessibilityIdentifier("favorite_editor_subcategory_chip")

            if let subcategory = selectedSubcategory {
                CategoryNeedLine(
                    category: subcategory.safeCategory,
                    need: transactionType != .income ? (selectedNeed ?? subcategory.need) : nil,
                    onNeedTap: { showNeedSelector = true }
                )
            }
        }
        .padding(.horizontal, DS.Spacing.xl)
    }

    private var amountDisplay: some View {
        // La cápsula centrada en vertical con el monto, como en Nuevo registro (Jürgen, 25-nov-2026).
        HStack(alignment: .center, spacing: DS.Spacing.sm) {
            // La moneda es la de la cuenta: la cápsula la dice y no abre nada.
            AmountCurrencyCapsule(
                label: currencySymbol,
                options: [],
                current: selectedAccount?.currencyCode ?? CurrencyDefaults.defaultCode,
                identifierPrefix: "favorite_editor",
                onChoose: { _ in }
            )

            TextField("", text: $amountString, selection: $amountSelection,
                      prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary))
                .font(.system(size: heroAmountSize, weight: .bold, design: .rounded))
                .foregroundStyle(amountColor)
                .multilineTextAlignment(.center)
                .keyboardType(.decimalPad)
                .focused($isAmountFieldFocused)
                .fixedSize(horizontal: true, vertical: false)
                .onChange(of: isAmountFieldFocused) { _, isFocused in
                    if isFocused && (amountString == "0" || amountString == "0.00" || amountString == "0,00") {
                        amountString = ""
                    }
                    if !isFocused {
                        amountSelection = nil
                        if !amountString.isEmpty {
                            let amount = AmountInputHelper.parseDecimal(amountString)
                            amountString = AmountInputHelper.formatWithGrouping(amount)
                        }
                    }
                }
                .onChange(of: amountString) { _, newValue in
                    // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
                    guard let reformatted = AmountInputHelper.reformatKeepingCaret(newValue, selection: amountSelection)
                    else { return }
                    amountString = reformatted.text
                    if isAmountFieldFocused { amountSelection = reformatted.selection }
                }
        }
    }

    private var currencySymbol: String {
        let code = selectedAccount?.currencyCode ?? CurrencyDefaults.defaultCode
        return appPreferences.currencyIdentifier(for: code)
    }

    private var amountColor: Color {
        // Una transferencia, con el color de su tipo, como en el formulario de registro.
        isTransfer ? TransactionType.transfer.color : Color.amountTint(isIncome: transactionType == .income)
    }

    // MARK: - Bottom Chips

    /// La fila de abajo de la hoja B1, siempre en una línea: Cuenta · # (sin fecha: un favorito no la tiene). En una
    /// transferencia, Origen · Destino. Si no cabe, se truncan los nombres de las cuentas.
    private var bottomChips: some View {
        OneLineChipRow(spacing: DS.Spacing.sm) {
            if isTransfer {
                RecordValueChip(
                    icon: "arrow.up.circle",
                    iconColor: Color.hotPink,
                    text: selectedAccount?.name ?? L10n.Transaction.origin,
                    isSet: selectedAccount != nil
                ) {
                    showAccountSelector = true
                }
                .accessibilityIdentifier("favorite_editor_source_chip")
                .shrinksInChipRow()

                RecordValueChip(
                    icon: "arrow.down.circle",
                    iconColor: Color.electricIndigo,
                    text: selectedDestinationAccount?.name ?? L10n.Transaction.destination,
                    isSet: selectedDestinationAccount != nil
                ) {
                    showDestinationAccountSelector = true
                }
                .accessibilityIdentifier("favorite_editor_destination_chip")
                .shrinksInChipRow()
            } else {
                RecordValueChip(
                    icon: "creditcard",
                    iconColor: selectedAccount.map { Color(hex: $0.colorHex) },
                    text: selectedAccount?.name ?? L10n.Transaction.account,
                    isSet: selectedAccount != nil
                ) {
                    showAccountSelector = true
                }
                .accessibilityIdentifier("favorite_editor_account_chip")
                .shrinksInChipRow()

                TagCountChip(tags: selectedTags) {
                    showTagSelector = true
                }
                .accessibilityIdentifier("favorite_editor_tags_chip")
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private var subcategoryChipColor: Color? {
        guard let subcategory = selectedSubcategory else { return nil }
        let colorHex = subcategory.colorHex ?? subcategory.safeCategory.colorHex
        return Color(hex: colorHex)
    }

    // MARK: - Validation

    private var canSave: Bool {
        let nameValid = !name.trimmingCharacters(in: .whitespaces).isEmpty
            && FavoriteEditorTransferLogic.accountsAreValid(
                isTransfer: isTransfer, origin: selectedAccount?.persistentModelID,
                destination: selectedDestinationAccount?.persistentModelID)

        // For new favorites, just need a name
        guard favorite != nil else { return nameValid }

        // For editing, require name + changes
        return nameValid && hasChanges
    }

    private var hasChanges: Bool {
        name != initialName || transactionType != initialTransactionType
            || amountString != initialAmountString || note != initialNote
            || selectedAccount?.persistentModelID != initialAccountID
            || selectedDestinationAccount?.persistentModelID != initialDestinationAccountID
            || selectedSubcategory?.persistentModelID != initialSubcategoryID
            || Set(selectedTags.map { $0.persistentModelID }) != initialTagIDs
            || selectedNeed != initialNeed
    }

    // MARK: - Actions

    private func loadFavoriteData() {
        if favorite == nil, let wizardPrefill {
            applyWizardPrefill(wizardPrefill)
            return
        }
        guard let favorite = favorite else { return }

        name = favorite.name
        transactionType = favorite.type
        if let amount = favorite.amount {
            amountString = AmountInputHelper.formatWithGrouping(amount)
        }
        note = favorite.note ?? ""
        selectedAccount = favorite.account
        selectedDestinationAccount = favorite.destinationAccount
        selectedSubcategory = favorite.subcategory
        // CSV-mirror SSOT via resolver + TagResolver.
        selectedTags = TagResolver.fetchOrEmpty(
            ids: favorite.resolvedTagIDs(scheduleBackfill: true) ?? [],
            in: modelContext,
            errorContext: "FavoriteEditorView/load"
        )
        if let needRaw = favorite.needOverride {
            selectedNeed = SubcategoryNeed(rawValue: needRaw)
        }

        // Store initial values for change detection
        initialName = name
        initialTransactionType = transactionType
        initialAmountString = amountString
        initialNote = note
        initialAccountID = selectedAccount?.persistentModelID
        initialDestinationAccountID = selectedDestinationAccount?.persistentModelID
        initialSubcategoryID = selectedSubcategory?.persistentModelID
        initialTagIDs = Set(selectedTags.map { $0.persistentModelID })
        initialNeed = selectedNeed
    }

    private func saveFavorite() {
        let saved = viewModel.saveFavorite(
            existing: favorite,
            name: name,
            transactionType: transactionType,
            amountString: amountString,
            note: note,
            account: selectedAccount,
            subcategory: selectedSubcategory,
            tags: selectedTags,
            needOverride: selectedNeed,
            destinationAccount: isTransfer ? selectedDestinationAccount : nil
        )
        if saved {
            dismiss()
        }
    }

    /// Rellena el formulario con lo respondido en el asistente, una sola vez (un `onAppear` repetido no pisa lo que la
    /// persona ya cambió aquí). Los ids salen de modelos ya cargados en este contexto: `registeredModel` no fabrica uno.
    private func applyWizardPrefill(_ wizard: FavoriteWizardPrefill) {
        guard !didApplyWizardPrefill else { return }
        didApplyWizardPrefill = true
        transactionType = wizard.type
        name = wizard.name
        if let amount = wizard.amount { amountString = AmountInputHelper.formatWithGrouping(amount) }
        if let id = wizard.accountID { selectedAccount = modelContext.registeredModel(for: id) as Account? }
        if let id = wizard.destinationAccountID {
            selectedDestinationAccount = modelContext.registeredModel(for: id) as Account?
        }
        if let id = wizard.subcategoryID { selectedSubcategory = modelContext.registeredModel(for: id) as Subcategory? }
    }

    @State private var didApplyWizardPrefill = false

}

/// Qué tipos ofrece el editor de favoritos y con qué nombre (decisión 70 de la revisión 2.3).
enum FavoriteEditorTypeLogic {
    /// Los tres del formulario; con «Solo gastos», solo Gasto, como hasta ahora.
    static func availableTypes(isExpensesOnlyMode: Bool) -> [TransactionType] {
        isExpensesOnlyMode ? [.expense] : [.expense, .income, .transfer]
    }

    /// El nombre del formulario, en singular («Gasto», no «Gastos»).
    static func title(for type: TransactionType) -> String {
        type.displayName
    }
}

#Preview {
    FavoriteEditorView()
}


// MARK: - Lo que llega del asistente

/// Lo respondido en el asistente de «Nuevo favorito», tal cual lo recibe el formulario
/// (`AsistenteFavoritoLogica.alFormulario`). Lo que no se contestó va vacío y el formulario lo deja como siempre.
struct FavoriteWizardPrefill: Equatable {
    var type: TransactionType
    var name: String
    var amount: Double?
    var subcategoryID: PersistentIdentifier?
    var accountID: PersistentIdentifier?
    var destinationAccountID: PersistentIdentifier?
}

/// Con lo respondido en el asistente, ni la X ni el gesto de bajar la hoja tiran nada sin preguntar (los mismos textos
/// que el asistente). En su propio modificador para no alargar el `body` (`swiftui-ds.md`, el compilador del CI).
private struct FavoriteWizardDiscardPresentation: ViewModifier {
    let isActive: Bool
    @Binding var isPresented: Bool
    let onDiscard: () -> Void

    func body(content: Content) -> some View {
        content
            .onSheetDismissAttempt(isActive: isActive) { isPresented = true }
            .alert(L10n.AsistenteFavorito.descartarTitulo, isPresented: $isPresented) {
                Button(AsistenteCreacionTexto.descartar, role: .destructive, action: onDiscard)
                    .accessibilityIdentifier("asistente_discard_confirm")
                Button(AsistenteCreacionTexto.seguir, role: .cancel) {}
                    .accessibilityIdentifier("asistente_discard_keep")
            } message: {
                Text(AsistenteCreacionTexto.descartarMensaje)
            }
    }
}
