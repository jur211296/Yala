//
//  AccountFormView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI

// MARK: - Formulario "Configurar cuenta"

struct AccountFormView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Environment(EntityDeletionService.self) private var deletionService
    @Environment(SessionState.self) private var sessionState
    /// «Sumar en Tu dinero hoy» vive en una preferencia sincronizada, no en la cuenta (2026-11-16).
    @Environment(AppPreferences.self) private var appPreferences

    @State private var viewModel: AccountFormViewModel
    @State private var showBalanceCalculator: Bool = false
    /// «Agregar un gasto que faltó» de «Gastado hasta hoy» (solo gastos, lote A de la auditoría 2.4).
    @State private var showsMissingExpense: Bool = false
    /// «Eliminar cuenta» pregunta antes de borrar (ticket `deleting-an-account-asks-nothing`).
    @State private var showDeleteConfirmation: Bool = false
    /// El nombre de la cuenta, copiado al pedir eliminarla. El título de la alerta se vuelve a evaluar al cerrarse, con la
    /// cuenta ya eliminada y el formulario aún presentado: leerla ahí aborta en iOS 27.x (card 1w89).
    @State private var deleteDialogAccountName = ""
    @State private var calcFieldState = BalanceCalculatorFieldState()
    /// La hoja «¿Qué hacemos con lo que hay dentro?» de eliminar una cuenta con movimientos: la cuenta, con su
    /// nombre y su divisa leídos al tocar «Eliminar» (la hoja se sigue pintando con la cuenta ya eliminada).
    @State private var removalTarget: AccountRemovalTarget?
    /// La hoja eliminó la cuenta: al cerrarse, se cierra también el formulario (en su `onDismiss`, no
    /// mientras la hoja sigue montada — dos `dismiss` a la vez dejan presentaciones colgadas).
    @State private var accountWasRemoved: Bool = false
    /// La X o el gesto de cerrar con algo escrito (L7-5).
    @State private var showDiscardChangesAlert: Bool = false
    /// «Más opciones» plegado al crear la cuenta (L7-4).
    @State private var showsMoreOptions: Bool = false
    /// Tarjeta con varias divisas: las hojas de añadir una línea y de vincular una cuenta existente.
    @State private var showsAddLine: Bool = false
    @State private var showsLinkAccount: Bool = false
    /// Desvincular convierte la línea en otra cuenta que cuenta para el límite Free: sin hueco, se ofrece Pro.
    @State private var showsUpgradeToUnlink: Bool = false
    /// Cuenta ya creada: la hoja pregunta si añadirle otra divisa en vez de cerrarse (S12j). Es una fase de esta hoja y
    /// no un `.alert`: tras el aviso de divisa secundaria, dos alertas seguidas del mismo ancla pueden perder la segunda
    /// (`swiftui-ds.md`), y el formulario se quedaría abierto con la cuenta guardada y un «Guardar» que la duplica.
    @State private var isOfferingLine: Bool = false
    /// «Añadir línea» sobre la cuenta recién creada, con su propio ViewModel de edición. `item` y no `isPresented`: la
    /// hoja saca su contenido de este estado (`swiftui-ds.md`, hojas vacías).
    @State private var lineOfferTarget: AccountLineOfferTarget?
    @FocusState private var focusedField: Field?
    /// El cursor del monto: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var balanceSelection: TextSelection?
    /// El cursor del límite: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var creditLimitSelection: TextSelection?
    /// Crear abre a media altura (ticket `account-form-as-medium-detent-sheet`) y se puede tirar hacia arriba; editar abre
    /// a pantalla completa (S30, Jürgen 2026-10-30): ahí se revisa todo lo de la cuenta, no un solo campo.
    @State private var selectedDetent: PresentationDetent
    /// Eliminar una línea desde el selector de moneda (S30): la línea vacía que espera su confirmación corta, y la que
    /// se está eliminando con la hoja de «¿Qué hacemos con lo que hay dentro?» (al cerrarse, el formulario sigue abierto).
    @State private var lineAwaitingDeleteConfirmation: Account?
    @State private var lineAwaitingDeleteCurrency: String = ""
    @State private var showsLineDeleteConfirmation: Bool = false
    @State private var lineBeingRemoved: UUID?
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Abierto con «Usar formulario» desde el asistente de «Nueva cuenta» (encargo del 18-nov): llega grande, como el
    /// asistente, y con lo respondido pregunta antes de descartar aunque no se haya tocado nada aquí.
    private let openedFromWizard: Bool
    private let hasPrefill: Bool

    /// Editar abre grande (S30). Al crear, con un tamaño de texto de accesibilidad, media altura enseña un solo campo: la
    /// hoja también abre grande.
    private var sheetDetents: Set<PresentationDetent> {
        viewModel.isEditing || openedFromWizard || dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large]
    }

    /// Grande si el usuario la arrastró o si no hay medium que mostrar: la ventana ancha
    /// (`.yalaSheetDetents` presenta `[.large]`) o el texto de accesibilidad. En esos dos casos
    /// `selectedDetent` no tiene por qué dejar `.medium`.
    private var isLargeDetent: Bool {
        usesLargeSheets || !sheetDetents.contains(.medium) || selectedDetent == .large
    }

    private enum Field {
        case name, accountNumber, balance, creditLimit
    }

    init(
        existingNames: [String],
        accountToEdit: Account? = nil,
        prefill: AccountFormPrefill? = nil,
        openedFromWizard: Bool = false
    ) {
        self.openedFromWizard = openedFromWizard
        hasPrefill = prefill != nil && accountToEdit == nil
        _selectedDetent = State(initialValue: accountToEdit == nil && !openedFromWizard ? .medium : .large)
        // Mira antes de leer: quien presenta el formulario puede volver a crearlo con la cuenta ya eliminada mientras se
        // cierra (manda el `@State` de la primera vez, pero el ViewModel se construye igual y lee la cuenta), y en iOS
        // 27.x leer un modelo borrado aborta (card 1w89). Esa construcción se descarta: da igual que sea un alta.
        let readableAccount = accountToEdit.flatMap { !$0.isDeleted && $0.modelContext != nil ? $0 : nil }
        let model = AccountFormViewModel(accountToEdit: readableAccount, existingNames: existingNames)
        if let prefill, readableAccount == nil { Self.apply(prefill, to: model) }
        _viewModel = State(initialValue: model)
    }

    /// Lo respondido en el asistente, en los campos del formulario. Va antes del contexto: la foto de partida
    /// (`hasUnsavedChanges`) lo incluye, y por eso la X pregunta con `hasPrefill`.
    private static func apply(_ prefill: AccountFormPrefill, to model: AccountFormViewModel) {
        model.name = prefill.name
        model.selectedType = prefill.kind.accountType
        model.selectedColorHex = prefill.kind.colorHex
        model.customColor = Color(hex: prefill.kind.colorHex)
        if let currency = CurrencyCode(rawValue: prefill.currencyCode) { model.selectedCurrency = currency }
        if let magnitude = prefill.balanceMagnitude {
            model.isPositive = !prefill.balanceIsNegative
            model.balanceText = AmountInputHelper.formatWithGrouping(magnitude)
        }
        guard prefill.kind.isCard else { return }
        model.creditCardStatementDay = prefill.statementDay
        if let paymentDay = prefill.paymentDay { model.creditCardPaymentDay = paymentDay }
        model.creditCardPaymentReminder = prefill.paymentDay != nil && prefill.reminderDaysBefore != nil
        model.creditCardReminderDaysBefore = prefill.reminderDaysBefore ?? 0
    }

    // MARK: Body

    var body: some View {
        NavigationStack {
            Group {
                if isOfferingLine {
                    AccountLineOfferView(
                        accountName: viewModel.createdAccount?.name ?? viewModel.trimmedName,
                        onAdd: openLineOnCreatedAccount,
                        onSkip: { dismiss() }
                    )
                } else {
                    formContent
                }
            }
            .yalaScreenBackground(isLargeDetent ? .subtle : .transparent)
            // «Nueva cuenta» o «Editar cuenta»: alta y edición compartían «Configurar cuenta» (L7-4).
            .navigationTitle(viewModel.isEditing ? L10n.Account.edit : L10n.Account.new)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        requestClose()
                    }
                }
                // Con la cuenta ya creada no hay nada que guardar: otro toque la crearía dos veces.
                if !isOfferingLine {
                    ToolbarItem(placement: .topBarTrailing) {
                        YalaSaveButton(action: { saveAccount() }, isDisabled: !viewModel.canSave)
                    }
                }
            }
            .sheet(isPresented: $viewModel.isPresentingColorPicker) {
                NavigationStack {
                    VStack(spacing: DS.Spacing.xxl) {
                        ColorPicker(
                            L10n.Common.selectColor,
                            selection: $viewModel.customColor,
                            supportsOpacity: false
                        )
                        .padding()

                        Button(L10n.Common.useThisColor) {
                            viewModel.updateColorFromCustom()
                        }
                        .buttonStyle(.borderedProminent)
                        .foregroundStyle(.thOnAccent)

                        Spacer()
                    }
                    .padding()
                    .navigationTitle(L10n.Common.newColor)
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
            .sheet(isPresented: $showBalanceCalculator) {
                BalanceCalculatorSheet(
                    accountType: viewModel.selectedType,
                    mindset: SessionState.shared.financialMindset,
                    currencySymbol: viewModel.selectedCurrency.symbol,
                    fieldState: calcFieldState,
                    onUseBalance: { amount in
                        if amount >= 0 {
                            viewModel.isPositive = true
                            viewModel.balanceText = AmountInputHelper.formatWithGrouping(amount)
                        } else {
                            viewModel.isPositive = false
                            viewModel.balanceText = AmountInputHelper.formatWithGrouping(abs(amount))
                        }
                    },
                    onDismiss: { showBalanceCalculator = false }
                )
            }
            .sheet(isPresented: $showsAddLine) {
                AddAccountLineSheet(viewModel: viewModel)
            }
            .sheet(isPresented: $showsLinkAccount) {
                LinkAccountLineSheet(viewModel: viewModel)
            }
            // Al cerrar «Añadir línea» (con la línea o sin ella) termina el alta: se cierra el formulario.
            .sheet(item: $lineOfferTarget, onDismiss: { dismiss() }) { target in
                AddAccountLineSheet(viewModel: target.viewModel)
            }
            // Si compra Pro ahí, al cerrarse se desvincula la línea, que es lo que se quería (UX 2.2 · L17-9).
            .proUpgradeSheet(isPresented: $showsUpgradeToUnlink, feature: .accounts, context: .limitReached) {
                viewModel.unlink()
            }
            .onChange(of: viewModel.isPresentingColorPicker) { _, isPresenting in
                if isPresenting { focusedField = nil }
            }
            .onChange(of: viewModel.selectedType) {
                calcFieldState.reset()
                viewModel.followTypeForCountsInMoney()
            }
            .onAppear {
                // Antes del contexto: decide qué pide el campo del saldo al abrir una cuenta ya creada (L7-6), y el
                // interruptor de «Tu dinero hoy», que entra en la foto de partida del formulario.
                viewModel.editsTodayBalance = !sessionState.isExpensesOnlyMode
                viewModel.hidesBalances = sessionState.isExpensesOnlyMode
                viewModel.loadCountsInMoney(overrides: PanelMoneyScopeLogic.decode(appPreferences.panelMoneyAccountOverrides))
                viewModel.setContext(modelContext)
                // Auto-focus name field for new accounts (no con lo respondido en el asistente: ya trae nombre)
                if !viewModel.isEditing && !hasPrefill {
                    Task {
                        try? await Task.sleep(for: .milliseconds(500))
                        focusedField = .name
                    }
                }
            }
        }
        .yalaSheetDetents(sheetDetents, selection: $selectedDetent)
        // Tamaño de página, como Ajustes: en el iPad la ficha dejaba de ser una hoja centrada de media pantalla
        // (decisión 7 de la revisión 2.3). En el iPhone es la hoja de siempre.
        .presentationSizing(.page)
        .presentationDragIndicator(.visible)
        .modifier(MissingExpenseSheet(
            isPresented: $showsMissingExpense,
            accountID: viewModel.accountToEdit?.persistentModelID,
            onDismissed: { viewModel.loadTransactions() }
        ))
        .modifier(AccountRemovalPresentation(
            target: $removalTarget,
            accountWasRemoved: $accountWasRemoved,
            deleteAccount: removeAccount,
            onDismissed: removalSheetDismissed
        ))
        .alert(
            L10n.Account.deleteError,
            isPresented: $viewModel.isShowingDeleteError,
            actions: {
                Button(L10n.Common.understood, role: .cancel) {}
            },
            message: {
                Text(viewModel.deleteErrorMessage)
            }
        )
        .alert(
            L10n.Common.error,
            isPresented: $viewModel.isShowingSaveError,
            actions: {
                Button(L10n.Common.understood, role: .cancel) {}
            },
            message: {
                // No «no se guardó»: parte de lo escrito puede verse ya en el resto de la app (decisión A del 2026-11-05).
                Text(L10n.Account.saveErrorPartial)
            }
        )
        .modifier(SecondaryCurrencySuggestionAlert(
            suggestion: $viewModel.secondaryCurrencySuggestion,
            preferred: CurrencyDefaults.currentPreferred,
            onAccept: { new, old in
                acceptSecondaryCurrency(new, replacing: old)
                closeOrOfferLine()
            },
            onDecline: { closeOrOfferLine() }
        ))
        .modifier(DiscardAccountChangesAlert(isPresented: $showDiscardChangesAlert) { dismiss() })
        .modifier(AccountLinesAlerts(viewModel: viewModel))
        .modifier(AccountLineDeleteConfirmation(
            isPresented: $showsLineDeleteConfirmation, line: lineAwaitingDeleteConfirmation,
            currencyCode: lineAwaitingDeleteCurrency, onConfirm: deleteEmptyLine))
        .alert(
            viewModel.pendingCurrencyConversion.map { Self.currencyConversionTitle($0) } ?? "",
            isPresented: Binding(
                get: { viewModel.pendingCurrencyConversion != nil },
                // **El setter solo cierra el alert; NO revierte la divisa.** En iOS un alert no tiene
                // gesto de descarte: se cierra pulsando un botón, y SwiftUI escribe `false` aquí al
                // pulsar CUALQUIERA de ellos — Convertir incluido. Si este setter cancelara, competiría
                // con la acción del propio botón que lo disparó. Revertir es trabajo de Cancelar, que
                // lo hace explícitamente.
                set: { if !$0 { viewModel.pendingCurrencyConversion = nil } }
            ),
            actions: {
                // El dato se lee AQUÍ, síncronamente, y viaja en la llamada: el cuerpo `async` no
                // puede depender de un estado que el setter de arriba está a punto de limpiar.
                // (Sin `accessibilityIdentifier`: dentro del closure de un `.alert` no llega al árbol
                // de accesibilidad — `docs/aprendizajes-tecnicos.md`, 2026-09-04.)
                let pending = viewModel.pendingCurrencyConversion
                Button(L10n.Account.CurrencyChange.confirmAction) {
                    guard let pending else { return }
                    confirmCurrencyConversion(pending)
                }

                Button(L10n.Common.cancel, role: .cancel) {
                    viewModel.cancelCurrencyConversion()
                }
            },
            message: {
                if let pending = viewModel.pendingCurrencyConversion {
                    Text(Self.currencyConversionMessage(pending, expensesOnly: viewModel.hidesBalances))
                }
            }
        )
        .alert(
            L10n.Account.CurrencyChange.blockedTitle,
            isPresented: $viewModel.isShowingCurrencyChangeBlocked,
            actions: {
                Button(L10n.Common.understood, role: .cancel) {
                    viewModel.cancelCurrencyConversion()
                }
            },
            message: {
                Text(L10n.Account.CurrencyChange.blockedMessage(blockedReasonsText))
            }
        )
        .alert(
            L10n.Account.CurrencyChange.ratesUnavailableTitle,
            isPresented: $viewModel.isShowingCurrencyRatesUnavailable,
            actions: {
                Button(L10n.Common.understood, role: .cancel) {}
            },
            message: {
                Text(L10n.Account.CurrencyChange.ratesUnavailableMessage)
            }
        )
        .modifier(AccountDeleteConfirmation(
            isPresented: $showDeleteConfirmation,
            accountName: deleteDialogAccountName,
            recordCount: viewModel.accountTransactions.count,
            onConfirm: handleDeleteTapped
        ))
        .overlay {
            if viewModel.isConvertingCurrency {
                currencyConversionOverlay
            }
        }
        // A media conversión el histórico está partido entre dos divisas: cerrar el formulario ahí
        // dejaría la cuenta en un estado que ninguna pantalla sabe leer. Y con algo escrito, el gesto de
        // cerrar pregunta antes de tirarlo, como la X (L7-5).
        // Con la cuenta ya creada (la pregunta de otra divisa) no queda nada que descartar.
        .onSheetDismissAttempt(isActive: !isOfferingLine && (viewModel.isConvertingCurrency || hasDiscardableChanges)) {
            guard !viewModel.isConvertingCurrency else { return }
            showDiscardChangesAlert = true
        }
    }

    /// El formulario de siempre. Fuera del `body` desde S12j, que lo alterna con la pregunta de otra divisa: anidado
    /// en el `if` del `body`, la expresión crecía (el CI compila con Xcode 26.6, que tipa peor: `swiftui-ds.md`).
    private var formContent: some View {
            ScrollView {
                VStack(spacing: DS.Spacing.xxl) {
                        // Cuentas 2.4 · 6: la tarjeta tal como se verá, que cambia con cada tecla, tipo y color.
                        if showsPreview {
                            preview
                        }
                        generalSection
                        // El color vuelve al formulario (cuentas 2.4 · 6): la sección existía sin montar.
                        if !viewModel.isCurrencyLockedAsLine {
                            colorSection
                        }
                        // Reglas de captura (parte 2 de la cuenta sola al leer): junto al número de cuenta, que también
                        // elige la cuenta al leer.
                        if viewModel.showsCaptureRules {
                            CuentaSolaReglasSection(viewModel: viewModel)
                        }
                        ContextualGuideBanner.accountForm(accountType: viewModel.selectedType)
                        currencySection
                        // Tarjeta con varias divisas: una línea dice de qué tarjeta es; una tarjeta de crédito (o una
                        // cuenta que ya tiene líneas) enseña «Otras divisas» a la vista (decisión 3 de Jürgen).
                        if viewModel.isCurrencyLockedAsLine || viewModel.hasBrokenLink {
                            lineMembershipSection
                        } else if showsLinesUpFront {
                            cardLinesSection
                        }
                        // Recordatorio y día de pago: solo la principal, o la notificación llegaría doble.
                        if viewModel.selectedType == .creditCard && viewModel.ownsCardSettings {
                            creditCardSection
                        }
                        // «Solo gastos» (lote A de la auditoría 2.4): sin saldos. Al editar, «Gastado hasta hoy»; al crear,
                        // nada (la cuenta nace en 0). Ni el segmento por divisa ni el saldo de cada línea.
                        if viewModel.hidesBalances {
                            if viewModel.balanceArea == .spentToDate {
                                spentToDateSection
                            }
                        } else {
                            balanceFields
                        }

                        if viewModel.isEditing {
                            actionsSection
                            // En el resto de tipos, «Otras divisas» está disponible pero más discreta: al final.
                            if viewModel.canManageLines && !showsLinesUpFront {
                                cardLinesSection
                            }
                        } else {
                            // Al crear, «Archivar» no tiene sentido y «Excluir» es una decisión avanzada: va
                            // plegado bajo «Más opciones», como en el rediseño aprobado (L7-4).
                            newAccountMoreOptionsSection
                        }
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.xxl)
                    // A tamaño de página (abajo, `presentationSizing`), el formulario a 700 pt y centrado.
                    .readableColumn()
                    .dismissKeyboardOnTap()
                }
                .scrollDismissesKeyboard(.interactively)
    }

    /// Con «Solo gastos» al editar no hay saldo que enseñar (la cifra de la tarjeta sería lo gastado del período, que el
    /// formulario no calcula): sin vista previa. Una línea de otra divisa no tiene tarjeta propia.
    private var showsPreview: Bool {
        !(viewModel.isEditing && sessionState.isExpensesOnlyMode) && !viewModel.isCurrencyLockedAsLine
    }

    private var preview: some View {
        VistaPreviaCuenta24(
            nombre: VistaPreviaCuenta24Logica.nombre(viewModel.name, porDefecto: L10n.Account.accountName),
            tipo: viewModel.selectedType,
            colorHex: viewModel.selectedColorHex,
            divisa: viewModel.balanceDisplayCurrency.rawValue,
            saldo: VistaPreviaCuenta24Logica.saldo(
                esEdicion: viewModel.isEditing,
                editaSaldoDeHoy: usesBalanceEditor,
                saldoActual: viewModel.isEditing ? viewModel.currentBalance : 0,
                escrito: viewModel.parsedBalanceAmount
            ),
            limite: LimiteTarjetaLogica.desdeTexto(viewModel.creditLimitText),
            cuentaEditada: viewModel.accountToEdit,
            soloGastos: sessionState.isExpensesOnlyMode
        )
    }

    /// El saldo fuera de «Solo gastos»: el segmento por divisa de una tarjeta con líneas, el editor que toque y la
    /// ayuda para calcular el saldo al crear. Fuera de `formContent` para no alargar su expresión (`swiftui-ds.md`).
    @ViewBuilder
    private var balanceFields: some View {
        // Una tarjeta con líneas: un segmento por divisa, y cada línea con su saldo inicial (S30).
        if viewModel.showsLineCurrencyPicker {
            lineCurrencyPicker
        }
        if let line = viewModel.selectedLine {
            // Sin borrador no se pinta nada: el bloque de la principal bajo el segmento de una línea
            // haría que lo escrito fuera a la cuenta equivocada.
            if let draft = viewModel.lineDraft(for: line) {
                AccountLineBalanceEditor(
                    draft: draft,
                    currencyCode: normalizeCurrencyCode(line.currencyCode),
                    isCreditCard: viewModel.selectedType == .creditCard,
                    onDelete: { requestDeleteLine(line) }
                )
                // Una vista por línea: con la misma, el foco y lo escrito pasaban de USD a EUR.
                .id(line.shortcutID)
            }
        } else if usesBalanceEditor {
            // «Editar el saldo» (pantalla 8 del rediseño, auditoría UX 2.2, L7-6).
            balanceEditSection
        } else {
            if viewModel.showAdjustmentMode {
                adjustmentSection
            }
            balanceSection
        }

        // La ayuda para calcular el saldo, con la tarjeta rosa del onboarding (L7-2, variante 1):
        // el enlace índigo de 15 pt que había aquí no se veía, y es donde la gente se atasca.
        if !viewModel.isEditing && !sessionState.isExpensesOnlyMode {
            guidedBalanceCard
        }
    }

    /// «Gastado hasta hoy» con «Solo gastos»: lo gastado en la cuenta, de solo lectura, y el botón para anotar un gasto
    /// que faltó (lote A de la auditoría 2.4, R4). Sustituye a «Ajuste» y «Nuevo saldo», que hablaban de un saldo que el
    /// modo no enseña.
    private var spentToDateSection: some View {
        let resumen = viewModel.gastadoHastaHoy
        // Los importes siguen en la divisa de la cuenta hasta convertirlos, aunque el selector ya enseñe otra.
        let currency = viewModel.balanceDisplayCurrency
        return SectionBox(title: L10n.AsistenteCuenta.SoloGastos.gastadoHastaHoy) {
            VStack(spacing: DS.Spacing.none) {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(formatAmount(resumen.total, currency: currency))
                        .font(DS.Typography.headline)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    if let desde = resumen.desde {
                        Text(L10n.AsistenteCuenta.SoloGastos.desdeEsteMes(
                            fecha: desde.formatted(
                                .dateTime.day().month(.abbreviated).year().locale(LanguageManager.resolved.locale)
                            ),
                            monto: formatAmount(resumen.esteMes, currency: currency)
                        ))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("account_spent_to_date")

                SubsectionDivider()

                Button {
                    showsMissingExpense = true
                } label: {
                    Label(L10n.AsistenteCuenta.SoloGastos.agregarGastoQueFalto, systemImage: "plus.circle")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.thAccentText)
                .accessibilityIdentifier("account_add_missing_expense")
            }
        }
    }

    /// Algo escrito aquí, o lo respondido en el asistente: cerrar lo tiraría.
    private var hasDiscardableChanges: Bool {
        hasPrefill || viewModel.hasUnsavedChanges
    }

    /// La X: con algo escrito pregunta «¿Descartar cambios?», como la Bandeja y Categorías (L7-5).
    private func requestClose() {
        if !isOfferingLine && hasDiscardableChanges {
            focusedField = nil
            showDiscardChangesAlert = true
        } else {
            dismiss()
        }
    }

    /// Edición fuera del modo «solo gastos»: el saldo se edita con la pantalla «Editar el saldo» (L7-6).
    private var usesBalanceEditor: Bool {
        viewModel.isEditing && viewModel.editsTodayBalance
    }

    // MARK: - Texto del aviso de conversión

    /// Con movimientos, el título de siempre («¿Convertir N movimientos?»); sin ellos —solo
    /// programados, favoritos o borradores—, «¿Cambiar la divisa a USD?».
    static func currencyConversionTitle(
        _ pending: AccountFormViewModel.PendingCurrencyConversion
    ) -> String {
        pending.rowCount > 0
            ? L10n.Account.CurrencyChange.confirmTitle(pending.rowCount)
            : L10n.Account.CurrencyChange.confirmTitleNoHistory(pending.toCurrencyCode)
    }

    /// El cuerpo del aviso: qué se convierte y con qué tasa (decisión D7).
    ///
    /// Va en un solo `Text` con saltos de línea: es el `message` de un `.alert`, y ahí no caben
    /// vistas propias. Los importes se rotulan con el código ISO, no con el símbolo: el aviso pone
    /// dos divisas una al lado de la otra y «$» no dice cuál de las dos es.
    /// «Solo gastos» (opción A de Jürgen del 4-dic-2026): la cuenta no enseña saldo en el modo, así que el aviso habla de
    /// los gastos y no del saldo. Medido en el código: el aviso solo sale si el cambio no está bloqueado
    /// (`AccountCurrencyChangeLogic`: transferencias, gastos o pagos de grupo lo bloquean entero) y con las tasas
    /// disponibles; entonces TODOS los registros de la cuenta pasan a la moneda nueva con la tasa de su fecha. Sin el modo,
    /// el aviso de siempre.
    static func currencyConversionMessage(
        _ pending: AccountFormViewModel.PendingCurrencyConversion,
        expensesOnly: Bool = false
    ) -> String {
        var paragraphs: [String] = []
        if expensesOnly {
            // Con el modo, lo primero es dónde se verán los gastos (no el saldo, que el modo no enseña).
            if pending.rowCount > 0 {
                paragraphs.append(SoloGastosDivisaText.expensesLine(pending.toCurrencyCode))
            }
        } else if let balance = pending.balancePreview {
            // Lo primero, la cifra que la persona entiende: en cuánto queda su saldo (L7-7).
            paragraphs.append(L10n.UXL7.currencyBalanceLine(
                formatPlanAmount(balance.before, currencyCode: pending.fromCurrencyCode, isEstimate: false),
                formatPlanAmount(balance.after, currencyCode: pending.toCurrencyCode, isEstimate: !balance.isExact)
            ))
        }
        if pending.rowCount > 0 {
            var line = L10n.Account.CurrencyChange.confirmMessage(pending.fromCurrencyCode, pending.toCurrencyCode)
            // Con una cuenta recién creada, el único «registro» es el saldo de partida: se nombra (L7-7). Con «Solo
            // gastos» no: el modo no habla del saldo.
            if pending.includesInitialBalance && !expensesOnly {
                line += " " + L10n.UXL7.currencyIncludesInitialBalance
            }
            paragraphs.append(line)
        }
        if pending.draftCount > 0 {
            paragraphs.append(L10n.Account.CurrencyChange.draftsLine(
                pending.draftCount, pending.toCurrencyCode))
        }
        if pending.planCount > 0 {
            var lines = [L10n.Account.CurrencyChange.plansHeader(pending.toCurrencyCode)]
            for item in pending.planPreview {
                lines.append(L10n.Account.CurrencyChange.planItem(
                    item.name,
                    formatPlanAmount(item.fromAmount, currencyCode: item.fromCurrencyCode, isEstimate: false),
                    formatPlanAmount(item.toAmount, currencyCode: pending.toCurrencyCode, isEstimate: item.isEstimate)
                ))
            }
            let more = pending.planCount - pending.planPreview.count
            if more > 0 { lines.append(L10n.Account.CurrencyChange.plansMore(more)) }
            paragraphs.append(lines.joined(separator: "\n"))
        }
        // El «no se puede deshacer» ya va dentro del texto de los movimientos; sin ellos, se dice aparte.
        if pending.rowCount == 0 {
            paragraphs.append(L10n.Account.CurrencyChange.cannotUndo)
        }
        return paragraphs.joined(separator: "\n\n")
    }

    private static func formatPlanAmount(_ value: Double, currencyCode: String, isEstimate: Bool) -> String {
        CurrencyFormattingHelper.currency(
            value,
            decimals: AccountCurrencyPlanLogic.fractionDigits(for: currencyCode),
            identifier: currencyCode,
            forceSign: false,
            isEstimate: isEstimate
        )
    }

    /// Tapa la pantalla mientras se reexpresa el histórico. Espeja el overlay del cambio de divisa
    /// preferida (`CurrencySettingsView`), que resuelve el mismo problema.
    private var currencyConversionOverlay: some View {
        ZStack {
            Color.black.opacity(DS.Opacity.overlay)
                .ignoresSafeArea()

            VStack(spacing: DS.Spacing.lg) {
                ProgressView()

                Text(L10n.Account.CurrencyChange.progressTitle)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)

                Text(L10n.Account.CurrencyChange.progressSubtitle)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(DS.Spacing.xxl)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
        }
        .accessibilityIdentifier("account_currency_converting")
    }

    // MARK: Secciones de la vista

    private var generalSection: some View {
        SectionBox(title: L10n.Common.general) {
            VStack(spacing: DS.Spacing.none) {
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "textformat")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField(L10n.Account.accountName, text: $viewModel.name)
                        .textContentType(.name)
                        .focused($focusedField, equals: .name)
                        .accessibilityIdentifier("account_name_field")
                }
                .padding()

                SubsectionDivider()

                AccountTypeChips(selectedType: $viewModel.selectedType)

                SubsectionDivider()

                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "number")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField(L10n.Account.accountNumber, text: $viewModel.accountNumber)
                        .keyboardType(.numbersAndPunctuation)
                        .focused($focusedField, equals: .accountNumber)
                }
                .padding(.horizontal)
                .padding(.top)
                .padding(.bottom, DS.Spacing.xs)

                // Para qué sirve el número aquí: sus últimos 4 eligen la cuenta al leer capturas y avisos
                // (`CuentaSolaAlLeer`, 2026-11-20).
                Text(L10n.CuentaSolaAlLeer.Account.numberHelp)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.bottom)
                    .accessibilityIdentifier("account_number_help")
            }
        }
    }

    private var currencySection: some View {
        SectionBox(title: L10n.Account.currency) {
            VStack(alignment: .leading, spacing: DS.Spacing.none) {
                if viewModel.isCurrencyLockedAsLine {
                    // Una línea de tarjeta no cambia de divisa: es lo que la hace línea.
                    currencyRow(showsChevron: false, currency: viewModel.balanceDisplayCurrency)
                        .accessibilityIdentifier("account_currency_locked")

                    Text(L10n.Account.Lines.currencyLocked)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal)
                        .padding(.bottom)
                        .accessibilityIdentifier("account_currency_locked_reason")
                } else if viewModel.isCurrencyEditable {
                    NavigationLink {
                        CurrencySelectorView(selectedCurrency: $viewModel.selectedCurrency)
                            .swipeBack()
                    } label: {
                        currencyRow(showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("account_currency_link")

                    // La tarjeta no puede pasar a la divisa de una de sus líneas: el guardado se bloquea y aquí dice por qué.
                    if let collision = viewModel.currencyCollidingLine {
                        Text(L10n.Account.Lines.currencyCollision(collision))
                            .font(DS.Typography.caption)
                            .foregroundStyle(DS.Semantic.errorForeground)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal)
                            .padding(.bottom)
                            .accessibilityIdentifier("account_currency_line_collision")
                    }
                } else {
                    // Sin `NavigationLink`: no hay destino al que llegar, así que tampoco hay tap.
                    // El motivo va debajo y no en un alert porque se puede leer ANTES de intentarlo
                    // — un alert solo aparecería después de un toque que no lleva a ninguna parte.
                    // La divisa de la CUENTA, no `selectedCurrency`: si el bloqueo aparece por una
                    // fila que llegó por sync mientras el selector estaba abierto, enseñar la
                    // elección del usuario junto a «no se puede cambiar» afirmaría algo falso.
                    currencyRow(showsChevron: false, currency: viewModel.balanceDisplayCurrency)
                        .accessibilityIdentifier("account_currency_locked")

                    Text(L10n.Account.CurrencyChange.blockedMessage(blockedReasonsText))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal)
                        .padding(.bottom)
                        .accessibilityIdentifier("account_currency_locked_reason")
                }
            }
        }
    }

    private func currencyRow(showsChevron: Bool, currency: CurrencyCode? = nil) -> some View {
        let shown = currency ?? viewModel.selectedCurrency
        return HStack(spacing: DS.Spacing.md) {
            Text(currencyInfo(for: shown).flag)
                .font(DS.Typography.title)

            Text(L10n.Account.currency)
                .font(DS.Typography.body)
                .foregroundStyle(showsChevron ? .primary : .secondary)

            Spacer()

            Text(currencyInfo(for: shown).name.capitalized)
                .foregroundStyle(.secondary)

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding()
        // Dentro del label y tras el padding: sin esto el `Spacer` deja el centro de la fila muerto y solo
        // respondían la bandera y el chevron (`swiftui-ds.md`, medido el 2026-10-17 con XCUITest).
        .contentShape(Rectangle())
    }

    /// Los motivos del bloqueo, como lista legible. El orden lo fija el ViewModel para que el texto
    /// no cambie entre aperturas.
    private var blockedReasonsText: String {
        viewModel.blockedCurrencyReasons
            .map { reason in
                switch reason {
                case .transfer: return L10n.Account.CurrencyChange.blockedReasonTransfer
                case .groupExpense: return L10n.Account.CurrencyChange.blockedReasonGroupExpense
                case .groupSettlement: return L10n.Account.CurrencyChange.blockedReasonGroupSettlement
                }
            }
            .formatted(.list(type: .and))
    }

    private var adjustmentSection: some View {
        SectionBox(title: L10n.Account.adjustment) {
            VStack(spacing: DS.Spacing.none) {
                NavigationLink {
                    AdjustmentModeSelectorView(
                        selectedAdjustmentMode: $viewModel.selectedAdjustmentMode)
                } label: {
                    HStack {
                        Text(L10n.Account.adjustment)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(viewModel.selectedAdjustmentMode.displayName)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(DS.Typography.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                SubsectionDivider()

                Text(viewModel.selectedAdjustmentMode.description)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Date picker for "Ajustar por registro" mode
                if viewModel.selectedAdjustmentMode == .byEntry && viewModel.isEditing {
                    SubsectionDivider()

                    HStack {
                        Text(L10n.Account.adjustmentDate)
                            .font(DS.Typography.body)
                        Spacer()
                        // Hasta hoy, como en «Editar el saldo»: un ajuste fechado mañana no cuenta en el saldo de hoy.
                        DateFieldButton(
                            date: $viewModel.adjustmentDate,
                            maxDate: nil,
                            title: L10n.Account.adjustmentDate
                        )
                    }
                    .padding()
                }
            }
        }
        .onChange(of: viewModel.selectedAdjustmentMode) {
            viewModel.adjustmentModeChanged()
        }
        .disabled(viewModel.isCurrencyChangeRequested)
    }

    private var balanceSection: some View {
        SectionBox(
            title: viewModel.isEditing
                ? (viewModel.selectedAdjustmentMode == .changeInitialBalance
                    ? L10n.Account.initialBalance : L10n.Account.newBalance) : L10n.Account.initialBalance
        ) {
            VStack(spacing: DS.Spacing.none) {
                // Show current balance (read-only) when editing (hidden in expenses-only mode)
                if viewModel.isEditing && !sessionState.isExpensesOnlyMode {
                    HStack {
                        Text(L10n.Account.currentBalance)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(
                            formatAmount(
                                viewModel.currentBalance, currency: viewModel.balanceDisplayCurrency)
                        )
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                    }
                    .padding()

                    SubsectionDivider()
                }

                // Sign selector (contextual labels for credit cards)
                HStack(spacing: DS.Spacing.md) {
                    Text(L10n.Account.sign)
                        .font(DS.Typography.subheadline)
                    Spacer()
                    Picker(L10n.Account.sign, selection: $viewModel.isPositive) {
                        if viewModel.selectedType == .creditCard {
                            Text(L10n.Account.Sign.inFavor).tag(true)
                            Text(L10n.Account.Sign.consumed).tag(false)
                        } else {
                            Text(L10n.Account.positive).tag(true)
                            Text(L10n.Account.negative).tag(false)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding()

                SubsectionDivider()

                // Balance input
                balanceInput(
                    caption: viewModel.selectedAdjustmentMode == .changeInitialBalance
                        ? L10n.Account.initialBalance : L10n.Account.newBalance
                )
                .padding()

                // Por qué «Guardar» sigue apagado en una cuenta nueva: falta el saldo (L7-1, molde del onboarding).
                if !viewModel.isEditing && viewModel.parsedBalanceAmount == nil {
                    Text(L10n.UXL7.balanceRequiredHint)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal)
                        .padding(.bottom)
                        .accessibilityIdentifier("account_balance_required_hint")
                }

                // Show calculated final balance for "Cambiar saldo inicial" mode
                if viewModel.isEditing
                    && viewModel.selectedAdjustmentMode == .changeInitialBalance,
                    let finalBalance = viewModel.calculatedFinalBalance
                {
                    SubsectionDivider()

                    HStack {
                        Text(L10n.Account.finalBalance + ":")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(formatAmount(finalBalance, currency: viewModel.selectedCurrency))
                            .font(DS.Typography.headline)
                            .foregroundStyle(
                                finalBalance >= 0 || CurrencyFormattingHelper.isShownAsZero(finalBalance)
                                    ? Color.primary : DS.Semantic.errorForeground
                            )
                    }
                    .padding()
                }

                // Adjustment preview for "Ajustar por registro" mode
                if viewModel.isEditing && viewModel.selectedAdjustmentMode == .byEntry,
                    let adjustment = viewModel.adjustmentAmount, viewModel.needsAdjustment
                {
                    SubsectionDivider()

                    HStack {
                        Text(L10n.Account.adjustment + ":")
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(formatAdjustment(adjustment, currency: viewModel.selectedCurrency))
                            .font(DS.Typography.label)
                            .foregroundStyle(adjustment >= 0 ? DS.Semantic.successForeground : DS.Semantic.errorForeground)
                    }
                    .padding()
                }
            }
        }
    }

    private var colorSection: some View {
        SectionBox(title: L10n.Common.color) {
            VStack(spacing: DS.Spacing.none) {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    HStack(spacing: DS.Spacing.lg) {
                        ForEach(viewModel.colorOptions, id: \.self) { hex in
                            Button {
                                viewModel.selectedColorHex = hex
                            } label: {
                                Circle()
                                    .fill(colorForHex(hex))
                                    .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                                    .overlay(
                                        Circle()
                                            .stroke(
                                                // A11Y-DM: anillo blanco decorativo de selección sobre muestras de color arbitrarias
                                                Color.white,
                                                lineWidth: viewModel.selectedColorHex == hex ? 3 : 1)
                                    )
                                    .shadow(radius: viewModel.selectedColorHex == hex ? 4 : 0)
                            }
                            .buttonStyle(.plain)
                            .contentShape(Circle())
                            .accessibilityLabel(L10n.Accessibility.colorOption(hex))
                        }

                        Button {
                            viewModel.isPresentingColorPicker = true
                        } label: {
                            Circle()
                                .fill(DS.Colors.borderDark)
                                .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                                .overlay(
                                    Image(systemName: "plus")
                                        .font(DS.Typography.labelSmall)
                                        .foregroundStyle(.primary)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.Accessibility.selectColor)
                    }

                    Text(L10n.Tag.colorSelected(viewModel.selectedColorHex))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
        }
    }

    private var actionsSection: some View {
        SectionBox(title: L10n.Common.actions) {
            VStack(spacing: DS.Spacing.none) {
                // Con la cuenta archivada «Excluir» no haría nada: no suma en el saldo y su historial se ve igual
                // (`AccountScopeLogic`, decisión 6 de 2.3). El valor guardado se conserva y vuelve a mandar al desarchivar.
                if viewModel.showsCountsInMoneyToggle {
                    countsInMoneyToggle

                    SubsectionDivider()
                }

                if !viewModel.isArchived {
                    Toggle(isOn: $viewModel.excludeFromStatistics) {
                        Text(L10n.Account.excludeFromStats)
                    }
                    .accessibilityIdentifier("account_exclude_stats_toggle")

                    .padding()

                    SubsectionDivider()
                }

                Toggle(isOn: $viewModel.isArchived) {
                    Text(L10n.Account.archive)
                }
                .onChange(of: viewModel.isArchived) { _, archived in viewModel.setArchived(archived) }
                .accessibilityIdentifier("account_archive_toggle")

                .padding()

                // Avisar sin confirmar: archivar no borra nada; saca la cuenta del saldo, de las cuentas del Panel y del
                // registro, y sus gastos e ingresos siguen contando.
                if viewModel.showsArchiveKeepsHistoryNotice {
                    Text(L10n.Account.archiveKeepsHistoryNotice)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom)
                        .accessibilityIdentifier("account_archive_keeps_history_notice")
                }

                if viewModel.isEditing {
                    SubsectionDivider()

                    Button(role: .destructive) {
                        requestDelete()
                    } label: {
                        HStack {
                            Spacer()
                            Text(L10n.Account.delete)
                            Spacer()
                        }
                    }
                    .accessibilityIdentifier("account_delete_button")
                    .padding()
                }
            }
        }
    }

    /// El campo grande del saldo, con su rótulo encima. Lo comparten el alta y «Editar el saldo».
    private func balanceInput(caption: String) -> some View {
        HStack {
            Spacer()
            VStack(alignment: .trailing, spacing: DS.Spacing.xs) {
                if !caption.isEmpty {
                    Text(caption)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }

                ZStack(alignment: .trailing) {
                    // «Ej. 1500», como el onboarding (L7-1): el «0.00» gris se leía como un valor ya puesto.
                    if viewModel.balanceText.isEmpty {
                        Text(L10n.Onboarding.balancePlaceholder)
                            .font(DS.Typography.largeTitle)
                            .foregroundStyle(DS.Semantic.disabledForeground.opacity(DS.Opacity.overlay))
                            .accessibilityHidden(true)
                    }

                    TextField("", text: $viewModel.balanceText, selection: $balanceSelection)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(DS.Typography.largeTitle)
                        .focused($focusedField, equals: .balance)
                        .accessibilityIdentifier("account_balance_field")
                }
                .onChange(of: focusedField) { _, newField in
                    let isFocused = newField == .balance
                    if !isFocused { balanceSelection = nil }
                    // When field gains focus, clear placeholder values
                    if isFocused
                        && (viewModel.balanceText == "0" || viewModel.balanceText == "0.00" || viewModel.balanceText == "0,00")
                    {
                        viewModel.balanceText = ""
                    }
                    // When field loses focus, format if has value
                    if !isFocused && !viewModel.balanceText.isEmpty {
                        let amount = AmountInputHelper.parseDecimal(viewModel.balanceText)
                        viewModel.balanceText = AmountInputHelper.formatWithGrouping(amount)
                    }
                }
                .onChange(of: viewModel.balanceText) { _, newValue in
                    // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
                    guard let reformatted = AmountInputHelper.reformatKeepingCaret(
                        newValue, selection: balanceSelection) else { return }
                    viewModel.balanceText = reformatted.text
                    if focusedField == .balance { balanceSelection = reformatted.selection }
                }
            }
        }
    }

    /// El selector de signo, con los rótulos de tarjeta cuando toca.
    private var signPicker: some View {
        HStack(spacing: DS.Spacing.md) {
            Text(L10n.Account.sign)
                .font(DS.Typography.subheadline)
            Spacer()
            Picker(L10n.Account.sign, selection: $viewModel.isPositive) {
                if viewModel.selectedType == .creditCard {
                    Text(L10n.Account.Sign.inFavor).tag(true)
                    Text(L10n.Account.Sign.consumed).tag(false)
                } else {
                    Text(L10n.Account.positive).tag(true)
                    Text(L10n.Account.negative).tag(false)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    // MARK: - Nueva cuenta: ayuda del saldo y «Más opciones» (L7-2, L7-4)

    /// La tarjeta rosa del onboarding («¿No sabes tu saldo? Toca aquí y te ayudamos a calcularlo»), a todo el
    /// ancho bajo la caja del saldo (L7-2, variante 1). Rosa de marca sólido, sin degradado ni halo.
    private var guidedBalanceCard: some View {
        Button {
            focusedField = nil
            showBalanceCalculator = true
        } label: {
            HStack(spacing: DS.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .fill(Color.white)
                        .frame(width: 44, height: 44)
                    Image(systemName: "plus.forwardslash.minus")
                        .font(.system(size: 20, weight: .semibold)) // A11Y-DT: icono de la tarjeta, como el onboarding
                        .foregroundStyle(Color.emphasisPinkFill)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(L10n.Onboarding.balanceGuidedTitle)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(Color.white)
                    Text(L10n.Onboarding.balanceGuidedSubtitle)
                        .font(DS.Typography.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.white)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold)) // A11Y-DT: chevron de la tarjeta destacada
                    .foregroundStyle(Color.white)
                    .accessibilityHidden(true)
            }
            .padding(DS.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.emphasisPinkFill)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("account_balance_guided_card")
    }

    /// Al crear: solo «Excluir de las estadísticas», plegado (L7-4). Archivar llega al editar la cuenta.
    private var newAccountMoreOptionsSection: some View {
        SectionBox(title: "") {
            VStack(spacing: DS.Spacing.none) {
                Button {
                    dsWithAnimation(reduceMotion, DS.Animation.appear) { showsMoreOptions.toggle() }
                } label: {
                    HStack {
                        Text(L10n.Common.moreOptions)
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(DS.Typography.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(showsMoreOptions ? 180 : 0))
                            .accessibilityHidden(true)
                    }
                    .padding()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("account_more_options")

                if showsMoreOptions {
                    if viewModel.showsCountsInMoneyToggle {
                        SubsectionDivider()
                        countsInMoneyToggle
                    }
                    SubsectionDivider()
                    Toggle(isOn: $viewModel.excludeFromStatistics) {
                        Text(L10n.Account.excludeFromStats)
                    }
                    .accessibilityIdentifier("account_exclude_stats_toggle")
                    .padding()
                }
            }
        }
    }

    /// «Sumar en Tu dinero hoy»: si la cuenta cuenta como dinero para usar en la cifra chica del Panel. Por defecto
    /// encendido, salvo en tarjetas de crédito (`PanelMoneyScopeLogic.countsByDefault`).
    private var countsInMoneyToggle: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Toggle(isOn: $viewModel.countsInMoney) {
                Text(L10n.SaldoPanel.countsToggle)
            }
            .accessibilityIdentifier("account_counts_in_money_toggle")
            Text(L10n.SaldoPanel.countsHint)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
    }

    // MARK: - Editar el saldo (L7-6)

    /// La pantalla 8 del rediseño de cuentas, adelantada sola: lo que dice Yala, cuánto tiene la persona de
    /// verdad hoy, la diferencia, cómo se corrige (las dos opciones de siempre, contadas en llano) y en
    /// cuánto queda la cuenta al guardar. El cálculo vive en `AccountBalanceCorrectionLogic`.
    private var balanceEditSection: some View {
        // Con un cambio de moneda pendiente el campo se vacía al guardar y el ajuste no se aplica: enseñar la
        // diferencia o «queda en» prometería una cifra que no queda (review de L7-6). Solo el saldo de hoy.
        let correction = viewModel.isCurrencyChangeRequested ? nil : viewModel.balanceCorrection
        let fixes = correction?.needsCorrection == true
        let currency = viewModel.balanceDisplayCurrency
        return VStack(spacing: DS.Spacing.xxl) {
            SectionBox(title: L10n.UXL7.BalanceEdit.sectionTitle) {
                VStack(spacing: DS.Spacing.none) {
                    HStack {
                        Text(L10n.UXL7.BalanceEdit.yalaSays)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(formatAmount(viewModel.currentBalance, currency: currency))
                            .font(DS.Typography.headline)
                            .strikethrough(fixes)
                            .foregroundStyle(fixes ? Color.secondary : Color.primary)
                            .accessibilityIdentifier("account_balance_yala_says")
                    }
                    .padding()

                    SubsectionDivider()

                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        Text(L10n.UXL7.BalanceEdit.question)
                            .font(DS.Typography.bodyBold)
                            .foregroundStyle(.primary)
                        Text(L10n.UXL7.BalanceEdit.questionHint)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.top)

                    signPicker
                        .padding()

                    balanceInput(caption: "")
                        .padding(.horizontal)
                        .padding(.bottom)

                    if let correction {
                        SubsectionDivider()
                        if fixes {
                            HStack {
                                Text(L10n.UXL7.BalanceEdit.difference)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(formatAdjustment(correction.difference, currency: currency))
                                    .font(DS.Typography.headline)
                                    .foregroundStyle(correction.difference >= 0
                                        ? DS.Semantic.successForeground : DS.Semantic.errorForeground)
                                    .accessibilityIdentifier("account_balance_difference")
                            }
                            .padding(.horizontal)
                            .padding(.top)
                            // Cuentas 2.4 · 6: qué quiere decir la diferencia, en llano.
                            Text(CorregirSaldo24Logica.explicacion(diferencia: correction.difference))
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal)
                                .padding(.bottom)
                                .accessibilityIdentifier("account_balance_difference_explained")
                        } else {
                            Text(L10n.UXL7.BalanceEdit.matches)
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                        }
                    }
                }
            }

            if let correction, fixes {
                SectionBox(title: L10n.UXL7.BalanceEdit.howTitle) {
                    VStack(spacing: DS.Spacing.sm) {
                        correctionOption(
                            .byEntry,
                            title: L10n.UXL7.BalanceEdit.byEntryTitle,
                            description: L10n.UXL7.BalanceEdit.byEntryDesc,
                            icon: "plus.forwardslash.minus"
                        )
                        if viewModel.selectedAdjustmentMode == .byEntry {
                            HStack {
                                Text(L10n.Account.adjustmentDate)
                                    .font(DS.Typography.body)
                                Spacer()
                                // Hasta hoy: un ajuste fechado mañana no cuenta en el «Saldo hoy» de la ficha,
                                // y «Al guardar, queda en» no sería verdad hoy.
                                DateFieldButton(
                                    date: $viewModel.adjustmentDate,
                                    maxDate: nil,
                                    title: L10n.Account.adjustmentDate
                                )
                            }
                            .padding(.horizontal, DS.Spacing.sm)
                        }
                        correctionOption(
                            .changeInitialBalance,
                            title: L10n.UXL7.BalanceEdit.initialTitle,
                            description: L10n.UXL7.BalanceEdit.initialDesc,
                            icon: "flag"
                        )
                        if viewModel.selectedAdjustmentMode == .changeInitialBalance {
                            Text(L10n.UXL7.BalanceEdit.initialChange(
                                formatAmount(correction.currentInitialBalance, currency: currency),
                                formatAmount(correction.newInitialBalance, currency: currency)
                            ))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, DS.Spacing.sm)
                            .accessibilityIdentifier("account_balance_initial_change")
                        }
                    }
                    .padding()
                }

                Text(L10n.UXL7.BalanceEdit.result(
                    viewModel.trimmedName.isEmpty ? (viewModel.accountToEdit?.name ?? "") : viewModel.trimmedName,
                    formatAmount(correction.resultingBalance, currency: currency)
                ))
                .font(DS.Typography.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DS.Spacing.xs)
                .accessibilityIdentifier("account_balance_result")
            }
        }
        .onChange(of: viewModel.selectedAdjustmentMode) {
            viewModel.adjustmentModeChanged()
        }
        .disabled(viewModel.isCurrencyChangeRequested)
    }

    /// Una de las dos formas de corregir, como tarjeta: la elegida, rellena de índigo (criterio de foco).
    private func correctionOption(
        _ mode: AdjustmentMode, title: String, description: String, icon: String
    ) -> some View {
        let isSelected = viewModel.selectedAdjustmentMode == mode
        return Button {
            dsWithAnimation(reduceMotion, DS.Animation.selection) { viewModel.selectedAdjustmentMode = mode }
        } label: {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                Image(systemName: icon)
                    .font(DS.Typography.headline)
                    .foregroundStyle(isSelected ? Color.white : Color.electricIndigo)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(title)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                    Text(description)
                        .font(DS.Typography.caption)
                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(DS.Typography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.white)
                        .accessibilityHidden(true)
                }
            }
            .padding(DS.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                    .fill(isSelected ? Color.selectedIndigoFill : Color.primary.opacity(0.06))
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("account_balance_fix_\(mode == .byEntry ? "entry" : "initial")")
    }

    /// Tarjeta de crédito (card nmtk, D1-A de Jürgen): día de corte y día de pago siempre a la vista, y el aviso en su
    /// propia sección. Antes el día de pago solo salía con el aviso encendido: quien no quería aviso no podía guardarlo.
    private var creditCardSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            SectionBox(title: L10n.Account.CreditCard.sectionTitle) {
                VStack(alignment: .leading, spacing: DS.Spacing.none) {
                    HStack {
                        Text(L10n.Account.CreditCard.statementDay)
                            .foregroundStyle(.primary)
                        Spacer()
                        Picker(L10n.Account.CreditCard.statementDay, selection: $viewModel.creditCardStatementDay) {
                            Text(L10n.Account.CreditCard.statementDayNone).tag(Int?.none)
                            ForEach(CreditCardStatementLogic.dayRange, id: \.self) { day in
                                Text("\(day)").tag(Int?.some(day))
                            }
                        }
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("account_cc_statement_day")
                    }
                    .padding()

                    SubsectionDivider()

                    HStack {
                        Text(L10n.Account.CreditCard.paymentDay)
                            .foregroundStyle(.primary)
                        Spacer()
                        Picker(L10n.Account.CreditCard.paymentDay, selection: $viewModel.creditCardPaymentDay) {
                            ForEach(CreditCardStatementLogic.dayRange, id: \.self) { day in
                                Text("\(day)").tag(day)
                            }
                        }
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("account_cc_payment_day")
                    }
                    .padding()

                    Text(cycleFooter)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal)
                        .padding(.bottom)
                        .accessibilityIdentifier("account_cc_cycle_footer")

                    SubsectionDivider()

                    creditLimitRow
                }
            }

            SectionBox(title: L10n.Account.CreditCard.reminderSection) {
                VStack(alignment: .leading, spacing: DS.Spacing.none) {
                    Toggle(isOn: $viewModel.creditCardPaymentReminder) {
                        Text(L10n.Account.CreditCard.paymentReminder)
                    }
                    .padding()
                    .accessibilityIdentifier("account_cc_reminder_toggle")

                    if viewModel.creditCardPaymentReminder {
                        if viewModel.creditCardStatementDay != nil {
                            SubsectionDivider()

                            HStack {
                                Text(L10n.Account.CreditCard.reminderWhen)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Picker(L10n.Account.CreditCard.reminderWhen,
                                       selection: $viewModel.creditCardReminderDaysBefore) {
                                    ForEach(viewModel.creditCardReminderLeadOptions, id: \.self) { days in
                                        Text(Self.reminderLeadLabel(days)).tag(days)
                                    }
                                }
                                .pickerStyle(.menu)
                                .accessibilityIdentifier("account_cc_reminder_when")
                            }
                            .padding()
                        }

                        if let footer = reminderFooter {
                            Text(footer)
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal)
                                .padding(.bottom)
                                .accessibilityIdentifier("account_cc_reminder_footer")
                        }
                    }
                }
            }
        }
    }

    /// El límite de la tarjeta (opcional, decisión de Jürgen del 22-nov-2026): con él, la hoja de la cuenta dice «X % usado ·
    /// disponible de N». En la divisa de la cuenta, que va al lado del número.
    private var creditLimitRow: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            AdaptiveRowStack(spacing: DS.Spacing.md) {
                Text(L10n.LimiteTarjeta.campo)
                    .foregroundStyle(.primary)
            } trailing: {
                HStack(spacing: DS.Spacing.xs) {
                    TextField(L10n.LimiteTarjeta.opcional, text: $viewModel.creditLimitText, selection: $creditLimitSelection)
                        .amountKeyboard()
                        .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                        .focused($focusedField, equals: .creditLimit)
                        .accessibilityLabel(L10n.LimiteTarjeta.campo)
                        .accessibilityIdentifier("account_cc_credit_limit")
                    Text(viewModel.selectedCurrency.rawValue)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            Text(L10n.LimiteTarjeta.pie)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("account_cc_credit_limit_footer")
        }
        .padding()
        .onChange(of: viewModel.creditLimitText) { _, newValue in
            // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
            guard let reformatted = AmountInputHelper.reformatKeepingCaret(
                newValue, selection: creditLimitSelection) else { return }
            viewModel.creditLimitText = reformatted.text
            if focusedField == .creditLimit { creditLimitSelection = reformatted.selection }
        }
        .onChange(of: focusedField) { old, new in
            if new != .creditLimit { creditLimitSelection = nil }
            // Al salir del campo, el número con sus separadores; un 0 se lee como «sin límite» y se vacía.
            guard old == .creditLimit, new != .creditLimit else { return }
            viewModel.creditLimitText = LimiteTarjetaLogica.texto(LimiteTarjetaLogica.desdeTexto(viewModel.creditLimitText))
        }
    }

    /// «Lo que gastes hasta el 15 lo pagas el 5 del mes siguiente.», o qué da el día de corte si no lo hay.
    private var cycleFooter: String {
        guard let statementDay = viewModel.creditCardStatementDay else {
            return L10n.Account.CreditCard.cycleFooterNoStatement
        }
        let payment = viewModel.creditCardPaymentDay
        return payment > statementDay
            ? L10n.Account.CreditCard.cycleFooterSameMonth(statementDay, payment)
            : L10n.Account.CreditCard.cycleFooterNextMonth(statementDay, payment)
    }

    /// «Te avisamos el lunes 2 de noviembre con lo que tienes que pagar.»; sin día de corte, que avisa el mismo día y sin
    /// importe.
    private var reminderFooter: String? {
        guard viewModel.creditCardStatementDay != nil else { return L10n.Account.CreditCard.reminderFooterNoStatement }
        guard let day = viewModel.nextCreditCardReminderDay() else { return nil }
        return L10n.Account.CreditCard.reminderFooterNext(
            day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(AppLocale.current)))
    }

    static func reminderLeadLabel(_ days: Int) -> String {
        switch days {
        case 0: return L10n.Account.CreditCard.reminderSameDay
        case 1: return L10n.Account.CreditCard.reminderOneDayBefore
        default: return L10n.Account.CreditCard.reminderDaysBefore(days)
        }
    }

    // MARK: Helpers

    /// El formato de moneda de la app («S/ -1,626.50»), el mismo que la hoja de la cuenta: con el `NumberFormatter` del
    /// sistema el mismo saldo salía «-S/ 1626.50» aquí y «S/ -1,626.50» en la hoja (barrido antes de la build 7).
    private func formatAmount(_ amount: Double, currency: CurrencyCode) -> String {
        appPreferences.currency(amount, currencyCode: currency.rawValue)
    }

    /// La diferencia de un ajuste, siempre con su signo: «S/ +200.00» o «S/ -200.00» (sin signo si se pinta como cero).
    private func formatAdjustment(_ amount: Double, currency: CurrencyCode) -> String {
        appPreferences.currency(amount, currencyCode: currency.rawValue, forceSign: true)
    }

    // MARK: Guardado

    private func saveAccount() {
        if viewModel.saveAccount(context: modelContext) {
            persistCountsInMoney()
            DS.Haptic.success()
            if viewModel.secondaryCurrencySuggestion == nil {
                closeOrOfferLine()
            }
            // else: alert will show and dismiss after user responds
        }
    }

    /// Tras guardar bien: «Sumar en Tu dinero hoy» va a su preferencia, con el `shortcutID` de la cuenta guardada (la
    /// nueva ya lo tiene). Solo si el formulario lo enseñaba: en una archivada o excluida no hay nada que guardar.
    private func persistCountsInMoney() {
        guard let saved = viewModel.createdAccount ?? viewModel.accountToEdit else { return }
        let next = viewModel.moneyOverridesAfterSave(for: saved, stored: appPreferences.panelMoneyAccountOverrides)
        if next != appPreferences.panelMoneyAccountOverrides { appPreferences.panelMoneyAccountOverrides = next }
    }

    /// Tras guardar: si se acaba de crear una cuenta que puede tener líneas, la hoja pregunta por otra divisa
    /// (S12j); si no —editar, o una cuenta que no admite líneas—, se cierra como siempre.
    private func closeOrOfferLine() {
        if viewModel.offersLineAfterCreate {
            focusedField = nil
            isOfferingLine = true
        } else {
            dismiss()
        }
    }

    /// «Añadir línea en otra divisa» sobre la cuenta recién creada: la hoja de siempre, con un ViewModel que la edita.
    private func openLineOnCreatedAccount() {
        guard let account = viewModel.createdAccount else {
            dismiss()
            return
        }
        let lineViewModel = AccountFormViewModel(accountToEdit: account, existingNames: [])
        // Con «Solo gastos» la línea nueva tampoco pregunta su saldo aquí (opción B del 4-dic-2026).
        lineViewModel.hidesBalances = viewModel.hidesBalances
        lineViewModel.setContext(modelContext)
        lineOfferTarget = AccountLineOfferTarget(viewModel: lineViewModel)
    }

    /// El usuario dijo que sí: convierte y guarda.
    ///
    /// El `Task` no es decorativo — la conversión refresca tasas antes de tocar importes, y eso hace
    /// red. Cerrar solo si el guardado salió bien deja el formulario abierto cuando algo falló, que
    /// es lo mismo que hace el guardado normal.
    private func confirmCurrencyConversion(
        _ pending: AccountFormViewModel.PendingCurrencyConversion
    ) {
        Task {
            if await viewModel.confirmCurrencyConversion(pending, context: modelContext) {
                persistCountsInMoney()
                if viewModel.secondaryCurrencySuggestion == nil {
                    dismiss()
                }
            }
        }
    }

    /// Añade la moneda nueva a las que enseña el Panel, o la pone en el sitio de `old` (L7-8).
    private func acceptSecondaryCurrency(_ code: String, replacing old: String?) {
        let raw = UserDefaults.standard.string(forKey: "secondaryCurrencies") ?? ""
        let newValue = SecondaryCurrencySuggestionLogic.applying(code, replacing: old, to: raw)
        PreferenceSyncService.shared.set(string: newValue, forKey: "secondaryCurrencies")
        SessionState.shared.needsExchangeRateWidgetRefresh = true

        Task {
            // Load historical exchange rates for the new currency
            let calendar = Calendar.current
            let today = Date.now
            guard let oneYearAgo = calendar.date(byAdding: .year, value: -1, to: today) else { return }
            let dateInterval = DateInterval(start: oneYearAgo, end: today)
            await ExchangeRateService.shared.forceUpdateToday(context: modelContext)
            await ExchangeRateService.shared.forceRefreshRates(for: dateInterval, context: modelContext)
            SessionState.shared.needsExchangeRateWidgetRefresh = true
        }
    }

    // MARK: - Eliminación de cuenta

    /// El toque en «Eliminar cuenta». Con algo dentro abre directamente la hoja de mover o borrar, que ya
    /// pregunta y dice qué pasa con cada cosa; vacía, pide la confirmación corta (`AccountDeleteConfirmation`).
    /// Merge 2.1 → 2.2 (2026-10-17): la alerta del lote 7 decía que los registros «quedan en Registros, sin
    /// cuenta», y con la hoja de 2.1 eso ya no pasa nunca; delante de la hoja habría sido una segunda pregunta
    /// que contradice a la primera.
    private func requestDelete() {
        guard let account = viewModel.accountToEdit else { return }
        lineBeingRemoved = nil
        do {
            let inventory = try AccountRemovalService.inventory(of: account, context: modelContext)
            if inventory.shape.needsQuestion {
                accountWasRemoved = false
                removalTarget = AccountRemovalTarget(
                    account: account, name: account.name, currencyCode: account.currencyCode)
            } else {
                deleteDialogAccountName = account.name
                showDeleteConfirmation = true
            }
        } catch {
            #if DEBUG
            print("AccountFormView: Error reading account inventory: \(error)")
            #endif
            viewModel.deleteErrorMessage = L10n.Account.Removal.failedUnreadable
            viewModel.isShowingDeleteError = true
        }
    }

    /// Con algo dentro (movimientos, programados, favoritos o borradores pendientes) pregunta qué hacer con ello;
    /// vacía, se elimina como siempre. Card `tablero-al-eliminar-una-cuenta-sus-movimientos-q-ofst`.
    ///
    /// Lo que cuelga se LEE del store (`AccountRemovalService.inventory`), no de las relaciones inversas, y un
    /// fallo al leer no se toma por «vacía»: se avisa y no se elimina nada.
    private func handleDeleteTapped() {
        guard let account = viewModel.accountToEdit else { return }
        deletionService.setContext(modelContext)
        do {
            let inventory = try AccountRemovalService.inventory(of: account, context: modelContext)
            if inventory.shape.needsQuestion {
                accountWasRemoved = false
                removalTarget = AccountRemovalTarget(
                    account: account, name: account.name, currencyCode: account.currencyCode)
                return
            }
            try deletionService.deleteAccount(account)
            viewModel.releaseDeletedAccount()
            dismiss()
        } catch AccountRemovalService.Failure.unreadable {
            viewModel.deleteErrorMessage = L10n.Account.Removal.failedUnreadable
            viewModel.isShowingDeleteError = true
        } catch {
            #if DEBUG
            print("AccountFormView: Error deleting account: \(error)")
            #endif
            viewModel.deleteErrorMessage = error.localizedDescription
            viewModel.isShowingDeleteError = true
        }
    }

    /// Elimina la cuenta y guarda todo lo que la hoja dejó en el contexto (`EntityDeletionService.deleteAccount`).
    /// Antes suelta las filas que el formulario tenía cargadas: sigue montado mientras la hoja se cierra, y su
    /// `body` no debe leer filas ya borradas.
    private func removeAccount(_ account: Account) throws {
        // Una línea (S30) se elimina con la tarjeta delante: el formulario sigue editándola. Se mira ANTES de eliminar.
        let removesTheEditedAccount = lineBeingRemoved == nil
        viewModel.releaseLoadedRows()
        deletionService.setContext(modelContext)
        try deletionService.deleteAccount(account)
        // Eliminada la cuenta del formulario, la hoja de eliminar sigue encima hasta cerrarse y el formulario debajo se
        // repinta: lo suelta para no leerla (card 1w89).
        if removesTheEditedAccount {
            viewModel.releaseDeletedAccount()
        }
    }

    /// La hoja se cerró. Si eliminó la cuenta, se cierra también el formulario; si no (cancelar, o un error que
    /// deshizo todo), el formulario vuelve a leer sus filas, que soltó antes de guardar.
    private func removalSheetDismissed() {
        // Era una línea (S30): la tarjeta sigue, así que el formulario se queda abierto con lo que haya ahora.
        if lineBeingRemoved != nil {
            // Cancelar deja la divisa que estaba elegida; eliminar vuelve a la de la cuenta.
            let removed = accountWasRemoved
            lineBeingRemoved = nil
            accountWasRemoved = false
            viewModel.afterLineRemoved(keepingSelection: !removed)
            return
        }
        if accountWasRemoved {
            accountWasRemoved = false
            dismiss()
        } else {
            viewModel.loadAccounts()
            viewModel.loadTransactions()
            viewModel.loadPlans()
        }
    }

    // MARK: - Editar cuenta con varias divisas (S30)

    /// Un segmento por divisa: la de la cuenta primero, luego sus líneas.
    private var lineCurrencyPicker: some View {
        Picker(L10n.Account.Lines.currencyPicker, selection: $viewModel.selectedLineID) {
            Text(currencySegmentLabel(viewModel.selectedCurrency.rawValue)).tag(UUID?.none)
            ForEach(viewModel.cardLines, id: \.shortcutID) { line in
                Text(currencySegmentLabel(line.currencyCode)).tag(UUID?.some(line.shortcutID))
            }
        }
        .pickerStyle(.segmented)
        .onChange(of: viewModel.selectedLineID) { focusedField = nil }
        .accessibilityIdentifier("account_line_currency_picker")
    }

    private func currencySegmentLabel(_ rawCode: String) -> String {
        let code = normalizeCurrencyCode(rawCode)
        guard let currency = CurrencyCode(rawValue: code) else { return code }
        return "\(currencyInfo(for: currency).flag) \(code)"
    }

    /// «Eliminar la línea»: con algo dentro abre la hoja que pregunta qué hacer con ello (la misma de eliminar una
    /// cuenta); vacía, la confirmación corta. Un fallo al leer no se toma por «vacía».
    private func requestDeleteLine(_ line: Account) {
        focusedField = nil
        do {
            if try viewModel.lineRemovalNeedsQuestion(line) {
                accountWasRemoved = false
                lineBeingRemoved = line.shortcutID
                removalTarget = AccountRemovalTarget(account: line, name: line.name, currencyCode: line.currencyCode)
            } else {
                lineAwaitingDeleteConfirmation = line
                lineAwaitingDeleteCurrency = normalizeCurrencyCode(line.currencyCode)
                showsLineDeleteConfirmation = true
            }
        } catch {
            #if DEBUG
            print("AccountFormView: Error reading line inventory: \(error)")
            #endif
            viewModel.deleteErrorMessage = L10n.Account.Removal.failedUnreadable
            viewModel.isShowingDeleteError = true
        }
    }

    /// La línea vacía, confirmada: se elimina y el formulario vuelve a la divisa de la cuenta.
    private func deleteEmptyLine(_ line: Account) {
        lineAwaitingDeleteConfirmation = nil
        deletionService.setContext(modelContext)
        do {
            try deletionService.deleteAccount(line)
            viewModel.afterLineRemoved()
        } catch {
            #if DEBUG
            print("AccountFormView: Error deleting line: \(error)")
            #endif
            // Una vuelta del main actor después: se pide desde el botón de la confirmación, y dos alertas encadenadas en
            // el mismo ancla pierden la segunda (`swiftui-ds.md`).
            let message = error.localizedDescription
            Task { @MainActor in
                viewModel.deleteErrorMessage = message
                viewModel.isShowingDeleteError = true
            }
        }
    }

    // MARK: - Tarjeta con varias divisas (entrega 2)

    /// «Otras divisas» va a la vista en una tarjeta de crédito, o en cualquier cuenta que ya tenga líneas.
    private var showsLinesUpFront: Bool {
        viewModel.canManageLines && (viewModel.selectedType == .creditCard || !viewModel.cardLines.isEmpty)
    }

    /// Las líneas de la tarjeta y las dos formas de añadir una: crear una nueva o vincular una cuenta que ya existe.
    private var cardLinesSection: some View {
        SectionBox(title: L10n.Account.Lines.sectionTitle) {
            VStack(alignment: .leading, spacing: DS.Spacing.none) {
                ForEach(viewModel.cardLines, id: \.persistentModelID) { line in
                    HStack(spacing: DS.Spacing.md) {
                        let code = normalizeCurrencyCode(line.currencyCode)
                        Text(currencyInfo(for: CurrencyCode(rawValue: code) ?? .usd).flag)
                            .font(DS.Typography.title)
                            .accessibilityHidden(true)
                        Text(L10n.Account.Lines.lineLabel(code))
                            .font(DS.Typography.body)
                        Spacer()
                    }
                    .padding()
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("account_line_\(normalizeCurrencyCode(line.currencyCode))")
                    SubsectionDivider()
                }

                if !viewModel.addableLineCurrencies.isEmpty {
                    lineActionRow(title: L10n.Account.Lines.add, icon: "plus.circle", id: "account_lines_add") {
                        focusedField = nil
                        showsAddLine = true
                    }
                    SubsectionDivider()
                }
                lineActionRow(title: L10n.Account.Lines.link, icon: "link", id: "account_lines_link") {
                    focusedField = nil
                    showsLinkAccount = true
                }

                if viewModel.selectedType == .creditCard {
                    Text(L10n.Account.Lines.sectionFooter)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal)
                        .padding(.bottom)
                }
            }
        }
    }

    private func lineActionRow(title: String, icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: icon)
                    .font(DS.Typography.body)
                    .accessibilityHidden(true)
                Text(title)
                    .font(DS.Typography.body)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.thAccentText)
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    /// Una línea: de qué tarjeta es y «Desvincular». Una cuenta con un enlace que ya no vale: por qué se ve suelta.
    private var lineMembershipSection: some View {
        SectionBox(title: L10n.Account.Lines.sectionTitle) {
            VStack(alignment: .leading, spacing: DS.Spacing.none) {
                Group {
                    if let principal = viewModel.principalOfLine {
                        Text(L10n.Account.Lines.isLineOf(
                            currencyCode: normalizeCurrencyCode(viewModel.accountToEdit?.currencyCode ?? ""),
                            cardName: principal.name))
                    } else {
                        Text(L10n.Account.Lines.broken)
                    }
                }
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding()
                .accessibilityIdentifier("account_line_membership")

                SubsectionDivider()

                Button {
                    if viewModel.unlinkFitsTheFreeLimit {
                        viewModel.unlink()
                    } else {
                        showsUpgradeToUnlink = true
                    }
                } label: {
                    HStack(spacing: DS.Spacing.md) {
                        Image(systemName: "minus.circle")
                            .accessibilityHidden(true)
                        Text(L10n.Account.Lines.unlink)
                        Spacer()
                    }
                    .foregroundStyle(.thAccentText)
                    .padding()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("account_line_unlink")

                Text(L10n.Account.Lines.unlinkFooter)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal)
                    .padding(.bottom)
            }
        }
    }
}

// MARK: - Avisos de la tarjeta con varias divisas

/// «¿Archivar también sus líneas?» y el error de añadir, vincular o desvincular. Los botones de un `.alert` van con
/// texto fijo (`swiftui-ds.md`); lo que cambia es el título y el mensaje.
private struct AccountLinesAlerts: ViewModifier {
    @Bindable var viewModel: AccountFormViewModel

    func body(content: Content) -> some View {
        content
            .alert(L10n.Account.Lines.archiveTitle, isPresented: $viewModel.isAskingArchiveLines) {
                Button(L10n.Account.Lines.archiveAll) { viewModel.answerArchiveLines(true) }
                Button(L10n.Account.Lines.archiveOnlyCard) { viewModel.answerArchiveLines(false) }
                Button(L10n.Common.cancel, role: .cancel) { viewModel.answerArchiveLines(nil) }
            } message: {
                Text(L10n.Account.Lines.archiveMessage(viewModel.accountToEdit?.name ?? viewModel.trimmedName))
            }
            .alert(L10n.Common.error, isPresented: $viewModel.isShowingLineActionError) {
                Button(L10n.Common.understood, role: .cancel) {}
            } message: {
                Text(viewModel.lineActionError ?? "")
            }
    }
}

// MARK: - Confirmación de eliminar una línea vacía (S30)

/// «¿Eliminar la línea en USD?» para una línea sin nada dentro. Botones literales: el builder de `actions` de un `.alert`
/// no admite etiquetas que dependan del estado (`swiftui-ds.md`); el título y el mensaje sí pueden variar.
private struct AccountLineDeleteConfirmation: ViewModifier {
    @Binding var isPresented: Bool
    /// La línea y su divisa, leídas al tocar «Eliminar»: el aviso se sigue pintando mientras se cierra.
    let line: Account?
    let currencyCode: String
    let onConfirm: (Account) -> Void

    func body(content: Content) -> some View {
        content.alert(
            L10n.Account.Lines.deleteConfirmTitle(currencyCode), isPresented: $isPresented, presenting: line
        ) { target in
            Button(L10n.Common.cancel, role: .cancel) {}
            Button(L10n.Action.delete, role: .destructive) { onConfirm(target) }
        } message: { _ in
            Text(L10n.Account.Lines.deleteConfirmMessage)
        }
    }
}

// MARK: - Hoja de eliminar con algo dentro

/// La cuenta que se va a eliminar, con lo que la hoja necesita leído ANTES de eliminarla.
struct AccountRemovalTarget: Identifiable {
    let account: Account
    let name: String
    let currencyCode: String
    var id: PersistentIdentifier { account.persistentModelID }
}

/// Presenta `AccountRemovalSheet` desde el formulario. Va en su propio modificador: la cadena del `body` ya es
/// larga y el compilador del CI (Xcode 26.6) deja de tiparla con un modificador más (`swiftui-ds.md`).
private struct AccountRemovalPresentation: ViewModifier {
    @Binding var target: AccountRemovalTarget?
    @Binding var accountWasRemoved: Bool
    let deleteAccount: (Account) throws -> Void
    let onDismissed: () -> Void

    func body(content: Content) -> some View {
        content.sheet(item: $target, onDismiss: onDismissed) { target in
            AccountRemovalSheet(
                account: target.account, name: target.name, currencyCode: target.currencyCode,
                deleteAccount: deleteAccount
            ) { accountWasRemoved = true }
        }
    }
}

// MARK: - Gasto que faltó («Solo gastos»)

/// «Agregar un gasto que faltó» de «Gastado hasta hoy»: Nuevo registro con la cuenta ya puesta. Al cerrarse, el
/// formulario recarga sus movimientos para que la cifra incluya lo anotado. En un modificador propio: la cadena del
/// `body` ya es larga para el compilador del CI (`swiftui-ds.md`).
struct MissingExpenseSheet: ViewModifier {
    @Binding var isPresented: Bool
    let accountID: PersistentIdentifier?
    let onDismissed: () -> Void
    /// Lo escrito en el gasto que faltó mientras la hoja siga abierta: si SwiftUI rehace su contenido (entrada desde
    /// fuera con el formulario a medias), el formulario lo retoma. Se descarta al cerrarse la hoja (`swiftui-ds.md`).
    @State private var draft = NewRecordDraft()

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: {
            draft.discard()
            onDismissed()
        }) {
            NewTransactionView(prefillAccountID: accountID, draft: draft)
                .newRecordSheetIdentity()
                .presentationDetents([.large])
        }
    }
}

// MARK: - Confirmación de borrado

/// La alerta de «Eliminar cuenta» para una cuenta VACÍA (`requestDelete`). Con algo dentro la pregunta es la hoja
/// de mover o borrar, así que aquí `recordCount` llega a 0 y la rama con registros no se alcanza desde la app.
///
/// Va en un modificador propio y no en la cadena del `body`, que ya lleva siete alertas: el compilador del CI
/// (Xcode 26.6) se rinde antes con cadenas largas (`swiftui-ds.md`). Los botones van con texto fijo: el
/// builder de `actions` de un `.alert` no admite etiquetas que dependan del estado.
///
struct AccountDeleteConfirmation: ViewModifier {
    @Binding var isPresented: Bool
    let accountName: String
    let recordCount: Int
    let onConfirm: () -> Void

    func body(content: Content) -> some View {
        content.alert(L10n.Account.deleteConfirmTitle(accountName), isPresented: $isPresented) {
            Button(L10n.Action.delete, role: .destructive) { onConfirm() }
            Button(L10n.Action.cancel, role: .cancel) {}
        } message: {
            Text(Self.message(recordCount: recordCount))
        }
    }

    static func message(recordCount: Int) -> String {
        recordCount > 0
            ? L10n.Account.deleteConfirmMessage(recordCount)
            : L10n.Account.deleteConfirmMessageEmpty
    }
}
