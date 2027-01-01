//
//  NewTransactionView.swift
//  Yala
//
//  Created by Yala - New Transaction Form.
//

import SwiftData
import SwiftUI
import UIKit

// MARK: - New Transaction View

/// Vista minimalista para registrar una nueva transacción
struct NewTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SceneNavigation.self) private var navigation: SceneNavigation?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.yalaTheme) private var theme
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(EntityDeletionService.self) private var deletionService
    /// Quién abre el registro cuando se toca «Editar» en el aviso tras guardar (UX 2.2 · L2-5).
    @Environment(\.savedRecordEditorOpener) private var savedRecordEditorOpener

    /// El modelo del formulario. Con `draft`, el de quien presenta la hoja: si SwiftUI rehace el contenido de la hoja sin
    /// cerrarla (entrada desde fuera con el formulario a medias), el formulario nuevo retoma lo escrito.
    @State private var viewModel: NewTransactionViewModel
    /// Lo escrito mientras la hoja siga abierta, guardado por quien la presenta (`NewRecordDraft`). Solo en un registro nuevo.
    private let draft: NewRecordDraft?
    @FocusState private var isNoteFieldFocused: Bool
    @FocusState private var isAmountFieldFocused: Bool
    /// Lo seleccionado en el importe: tras tocar un favorito, todo (F1, decisión 22 de 2.3).
    @State private var amountSelection: TextSelection?
    /// Un favorito pide el importe seleccionado con el teclado abierto; lo consume el campo de importe a la vista.
    @State private var favoriteAmountSelectionRequest = false
    /// El favorito se eligió en «Ver todos»: la petición espera a que se cierre la hoja.
    @State private var favoriteAmountAwaitsSheetDismiss = false

    // Autocomplete mention state
    @State private var currentMentionState: MentionState?

    // Success screen state
    @State private var showSuccessScreen = false
    /// «Favorito» de la pantalla de éxito ya se guardó (B1).
    @State private var successFavorited = false
    /// La frecuencia con que se guardó desde «Hacer recurrente»: la pantalla de éxito marca «Recurrente» con ella.
    @State private var successRecurrence: RecurrenceType?
    @State private var successData: TransactionSuccessData?
    @State private var isCreatingAnother = false
    @State private var isEditingFromSuccess = false
    @State private var isDuplicating = false
    /// Título y mensaje de la pregunta de borrado, copiados al abrirla (`askToDelete`).
    @State private var deleteConfirmationText: (title: String, message: String)?
    /// Las devoluciones que se quedarían sin el gasto que se edita, medidas al abrir la pregunta.
    @State private var refundsOnDelete: DevolucionesAlEliminar?

    @ScaledMetric(relativeTo: .largeTitle) private var baseAmountSize: CGFloat = 64 // A11Y-DT: @ScaledMetric
    /// El ancho de la fila del monto: con texto de accesibilidad decide si la cápsula va al lado o encima y cuánto cabe.
    @State private var amountRowWidth: CGFloat = 0
    /// El ancho de la cápsula «S/ ▾»: el monto baja un poco de letra para seguir a su lado antes de apilarse.
    @State private var amountCapsuleWidth: CGFloat = 0

    // Split calculator state
    @State private var splitFieldState = SplitCalculatorFieldState()

    // A0-Bridge V2.0: cached fetch del draft pendiente (evita re-fetch en hot path).
    @State private var cachedPendingGroupDraft: InboxDraft?

    /// ¿El puntero de grupo de la TX en edición apunta a un gasto/liquidación que EXISTE?
    ///
    /// Arranca en `true` —la dirección segura— y lo corrige el fetch del `onAppear`: abrir un frame
    /// como de-grupo y liberarlo es inocuo; lo contrario permitiría editar el monto de un gasto
    /// compartido vivo durante ese frame.
    @State private var bridgedPointerResolves = true

    /// Grupos B · card 6u5f: el registro es la pata que lleva tu parte partida en líneas. Su categoría la pone el puente
    /// desde las líneas, así que la pastilla abre «Tu parte» (`GroupSplitLinesSheet`) en vez del selector: un cambio suelto
    /// se pisaría en la pasada siguiente. Lo resuelve el `onAppear` (`resolveCategoryOpensSplit`).
    @State private var categoryOpensSplit = false
    @State private var showsSplitLinesFromEditor = false
    /// «Tu parte» se guardó: el puente ya reescribió la pata (importe de la línea ancla, categoría, quizá su forma de
    /// recarga). El editor cierra al volver, porque guardar con lo que cargó al abrir pisaría todo eso (review de 6u5f).
    @State private var splitLinesSavedFromEditor = false

    // Quick action states
    @State private var showSavedToast = false
    @State private var savedToastMessage = ""
    @State private var duplicateAnimationVisible = true

    // Notification primer
    @State private var showingNotificationPrimer = false

    // MARK: Lote decidido 2.2 · 02 (formulario de registro)

    /// La foto del formulario al abrirse, ya con lo precargado (UX 2.2 · L2-4): si lo de ahora es distinto, hay algo
    /// escrito o elegido a mano y cerrar pregunta.
    @State private var formBaseline: NewTransactionViewModel.FormSnapshot?
    /// El favorito marcado en la fila de favoritos. Vive aquí y no en la fila porque la fila se pliega con el teclado
    /// (pulido 2.3.1); se quita al cambiar de tipo de registro y al empezar un registro nuevo.
    @State private var chosenFavorite: PersistentIdentifier?
    /// El formulario abrió con lo que se escribía antes de que iOS cerrara Yala (card 77j1): sale la línea que lo dice.
    @State private var restoredDraft = false
    /// Este formulario escribió o recuperó el borrador guardado, y por eso lo borra al cerrarse. Otro formulario (uno
    /// abierto con una cuenta precargada, o la edición de un registro) no toca el borrador pendiente. Con `draft` la marca
    /// vive en él (`ownsSavedDraft`), porque sobrevive a que la hoja se rehaga; esta es la de quien presenta sin `draft`.
    @State private var ownsSavedDraftHere = false
    @State private var showDiscardAlert = false
    /// «Hacer recurrente» (L2-15): la hoja corta, y si se pidió el editor completo al cerrarla.
    @State private var showRecurringQuickSheet = false
    /// El buscador «Elige el gasto» de una devolución. Desde Categoría espera a que esa hoja se cierre: las dos cuelgan
    /// del formulario y UIKit no presenta una sobre otra que se va.
    @State private var showsExpensePicker = false
    @State private var opensExpensePickerAfterSelector = false
    @State private var opensFullRecurringEditor = false
    /// La frecuencia tocada en la hoja corta: se crea al cerrarse la hoja, con el formulario ya delante.
    @State private var pendingRecurrence: RecurrenceType?
    /// El cierre con aviso tras el editor completo: espera a que su hoja se cierre (puede pedir antes las notificaciones).
    @State private var closeAfterRecurringEditor: (() -> Void)?
    /// El permiso de notificaciones cuando el formulario se cierra con el aviso breve (L2-5): sale sobre el formulario y,
    /// al cerrarse, sigue el cierre con su aviso.
    @State private var primerBeforeClosing = false
    @State private var closeAfterPrimer: (() -> Void)?

    // MARK: Lote decidido 2.2 · 02, sesión B (textos y visual)

    /// La pista de los atajos de esta apertura (L2-8): rota entre ! # @ y desaparece tras 6 aperturas o al usar uno.
    @State private var descriptionHint: DescriptionShortcutHintLogic.Shortcut?
    /// «Guardar» crece un instante al quedar completo (L2-21).
    @State private var saveButtonPulse = false
    /// Con el teclado puesto, «Guardar» vuelve dentro del scroll (ver `saveArea`).
    @State private var isKeyboardVisible = false
    /// El campo al que vuelve el teclado al cerrarse una hoja abierta desde la barra de encima del teclado (G1).
    @State private var keyboardBarReturnField: KeyboardBarReturnField?
    /// Poco alto (un iPhone SE): menos aire entre bloques. Se mide sin contar el teclado, para que el formulario no se
    /// apriete al escribir en un iPhone grande.
    @State private var isCompactHeight = false
    /// «Ahora en dólares (USD), la moneda de Ahorros USD» (mejoras necesarias 2.3 · M1): el importe ya escrito pasó a
    /// otra moneda al elegir la cuenta. Lo decide `AmountCurrencyNoticeLogic`.
    @State private var amountCurrencyNotice: AmountCurrencyNotice?

    // MARK: «Convertir a gasto compartido» (2.3)

    /// Si el registro guardado se puede pasar a un grupo; lo resuelve el `onAppear` (`resolveGroupConversion`).
    @State private var groupConversionVerdict: PersonalToGroupConversionLogic.Verdict = .notOffered
    /// Los grupos donde puedes apuntar un gasto. Vacío ⇒ no se ofrece.
    @State private var groupConversionGroups: [SplitGroup] = []
    @State private var groupConversionRequest: PersonalToGroupConversionRequest?
    /// La hoja del botón «Compartido» (Compartido estándar, 29-nov-2026) y, en un registro nuevo, el paso al formulario
    /// compartido con lo escrito.
    @State private var showsSharedSheet = false
    /// Chip de cuotas (3B de Jürgen, 11-dic-2026): lo elegido antes de guardar, lo que el registro tenía al abrirlo y el
    /// formulario de cuotas abierto.
    @State private var cuotasElegidas: CuotasElegidas?
    @State private var cuotasIniciales: CuotasElegidas?
    @State private var cuotasPrevia: CompraEnCuotasEditorView.CuotasPrevia?
    @State private var newRecordSharedRequest: NuevoRegistroACompartidoRequest?

    // Prefill parameters
    let prefillAccountID: PersistentIdentifier?
    let prefillCategoryID: PersistentIdentifier?
    let prefillSubcategoryName: String?
    let prefillFromChatDraft: ChatDraftPrefill?

    // Transaction being edited (if any)
    let transactionToEdit: TransactionItem?

    /// Menú contextual «Duplicar» de una fila (iPad, fase 3): el editor arranca ya convertido en un registro nuevo,
    /// igual que tras pulsar su botón Duplicar. Solo si ese botón estaría habilitado (ver `openAsDuplicateIfAsked`).
    let startsAsDuplicate: Bool
    @State private var didStartAsDuplicate = false

    // MARK: «Aprender a registrar» (Y23-08)

    /// Se avisa de lo guardado (todas sus filas: una transferencia son dos) a quien abrió el formulario desde el tutorial
    /// del paso 2.
    let onTutorialSaved: (([PersistentIdentifier]) -> Void)?
    /// La guía de foco del tutorial está en marcha (`NewRecordTutorialGuide`). «Omitir guía» la apaga.
    @State private var tutorialGuideActive: Bool
    @State private var tutorialGuideIndex = 0

    init(
        prefillAccountID: PersistentIdentifier? = nil,
        prefillCategoryID: PersistentIdentifier? = nil,
        prefillSubcategoryName: String? = nil,
        prefillFromChatDraft: ChatDraftPrefill? = nil,
        transactionToEdit: TransactionItem? = nil,
        startsAsDuplicate: Bool = false,
        draft: NewRecordDraft? = nil,
        showsTutorialGuide: Bool = false,
        onTutorialSaved: (([PersistentIdentifier]) -> Void)? = nil
    ) {
        _tutorialGuideActive = State(initialValue: showsTutorialGuide)
        self.onTutorialSaved = onTutorialSaved
        // El borrador solo vale para un registro nuevo sin precarga de chat: editar carga siempre el guardado.
        let draft = (transactionToEdit == nil && prefillFromChatDraft == nil && !startsAsDuplicate) ? draft : nil
        self.draft = draft
        _viewModel = State(initialValue: draft?.resolveViewModel() ?? NewTransactionViewModel())
        self.prefillAccountID = prefillAccountID
        self.prefillCategoryID = prefillCategoryID
        self.prefillSubcategoryName = prefillSubcategoryName
        self.prefillFromChatDraft = prefillFromChatDraft
        self.transactionToEdit = transactionToEdit
        self.startsAsDuplicate = startsAsDuplicate
    }

    // MARK: - A0-Bridge V2.0 Read-Only Mode (P1-3)

    /// Se está editando el registro guardado. Tras «Duplicar» ya no: el formulario es un registro nuevo con sus datos,
    /// aunque `transactionToEdit` siga apuntando al original (es un `let`).
    private var isEditingSavedRecord: Bool {
        transactionToEdit != nil && !isDuplicating
    }

    /// El registro en edición mientras se puede leer. «Eliminar» lo borra y el formulario sigue presentado durante el
    /// cierre, con el `body` evaluándose otra vez al cerrarse la alerta: en iOS 27.x leer una propiedad de un modelo
    /// borrado aborta (card 1w89, molde de #687). Todo lo que el `body` lea del registro pasa por aquí; comparar
    /// `transactionToEdit` con `nil` no lo lee y puede seguir directo.
    private var readableTransactionToEdit: TransactionItem? {
        guard let tx = transactionToEdit, !tx.isDeleted, tx.modelContext != nil else { return nil }
        return tx
    }

    /// True si la TX en edición viene del bridge de grupos (no editable manualmente).
    ///
    /// **Exige que el puntero RESUELVA, no solo que exista.** Mirar solo `!= nil` es lo que convertía
    /// una TX huérfana —su gasto de grupo fue borrado y el des-puenteo no llegó— en algo atrapado para
    /// siempre: ni editable (manda el grupo) ni borrable (ver `isBridgedCasoA`), con un banner que
    /// ofrece abrir un grupo donde ya no hay nada. Si mañana se abre otro hueco, el usuario puede
    /// arreglarlo él en vez de quedarse sin salida.
    private var isBridgedReadOnly: Bool {
        guard let tx = readableTransactionToEdit, bridgedPointerResolves else { return false }
        // Grupos B: también la pata de una línea de tu parte, aunque sea la entrada de una recarga, sin puntero (D4, D8).
        return tx.splitExpenseID != nil || tx.splitSettlementID != nil
            || GroupSplitLinesBridgeLogic.isDerivedMarker(tx.splitLinesRaw)
    }

    /// M6: True si la TX bridgeada es Caso A (cuenta personal real, no virtual).
    /// En este caso el form permite **edit parcial** — campos personales editables
    /// (cuenta/note/subcat/tags), campos del grupo read-only (monto/fecha/moneda/tipo).
    ///
    /// Gobierna además los botones **Duplicar y Borrar** (`.disabled(isBridgedCasoA)`), y ese Borrar es
    /// el atrapamiento: su motivo declarado —«reaparece como draft vía el próximo sync»— deja de ser
    /// cierto justo cuando el `SplitExpense` ya no existe. De ahí el mismo guard del puntero.
    private var isBridgedCasoA: Bool {
        guard let tx = readableTransactionToEdit,
              bridgedPointerResolves,
              tx.splitExpenseID != nil,
              let account = tx.account,
              !account.isSystemAccount
        else { return false }
        return true
    }

    /// Forma de la TX en edición para `BridgedEditPolicy` (qué campos son editables + banner).
    private var bridgedPolicyShape: BridgedEditPolicy.TxShape {
        let tx = readableTransactionToEdit
        return BridgedEditPolicy.TxShape(
            hasSplitExpenseID: tx?.splitExpenseID != nil,
            hasSplitSettlementID: tx?.splitSettlementID != nil,
            accountIsNil: tx != nil && tx?.account == nil,
            accountIsSystem: tx?.account?.isSystemAccount == true,
            subcategoryIsSystem: tx?.subcategory?.isAnySystem == true,
            hasPendingPointerDraft: cachedPendingGroupDraft != nil,
            pointerResolves: bridgedPointerResolves,
            // Las patas de una venta —por cobrar (card 8) y cobradas (card 10)— también las escribe entera el puente.
            isSplitLineLeg: GroupSplitLinesBridgeLogic.isDerivedMarker(tx?.splitLinesRaw)
                || GroupCollectedLegLogic.isBridgeWrittenSaleLeg(
                    adjustmentType: tx?.balanceAdjustmentType, splitLinesRaw: tx?.splitLinesRaw)
        )
    }

    private var bridgedClassification: BridgedEditPolicy.Classification {
        BridgedEditPolicy.classify(bridgedPolicyShape)
    }

    /// Cuenta editable (no bridgeada o Caso A real). Caso B usa cuenta de sistema → bloqueada.
    private var canEditBridgedAccount: Bool {
        BridgedEditPolicy.canEditAccount(bridgedClassification)
    }

    /// Subcategoría y tags editables (no bridgeada, Caso A real, o Caso B clasificable).
    private var canEditBridgedSubcategoryAndTags: Bool {
        BridgedEditPolicy.canEditSubcategoryAndTags(bridgedClassification)
    }

    /// Botón guardar habilitado (algún campo personal es editable).
    private var canSaveBridged: Bool {
        BridgedEditPolicy.canSave(bridgedClassification)
    }

    /// Comprueba UNA vez al aparecer si el puntero de grupo de la TX en edición resuelve a una fila que
    /// existe. Un fetch por apertura del editor, y solo cuando hay puntero que comprobar.
    ///
    /// **Un fetch VACÍO no es «no existe»: puede ser «el canal de Grupos todavía no lo ha traído».** Los dos
    /// stores bajan por canales INDEPENDIENTES, y en un device recién reinstalado el de Grupos arranca
    /// literalmente vacío (`cloudKitDatabase: .none`, se repuebla por el pull) mientras el espejo personal ya
    /// entregó las transacciones. Tomar el vacío por «no existe» habilitaba Borrar y Duplicar sobre un gasto
    /// de grupo VIVO — y ese borrado se exporta por el espejo personal a los demás devices. Por eso el vacío
    /// solo cuenta con evidencia de que el canal de esa zona agotó su entrega: el MISMO criterio, y la misma
    /// primitiva, que usa `OrphanedBridgedTxSweeper` para decidir si una transacción es huérfana.
    ///
    /// Ante un fetch fallido se queda en `true` (sigue tratándose como de grupo): un error del store no
    /// debe abrir la edición del monto de un gasto compartido que sí está vivo.
    private func resolveBridgedPointer() {
        guard let tx = transactionToEdit else { return }
        do {
            let found: Bool
            if let raw = tx.splitExpenseID, let id = UUID(uuidString: raw) {
                // `#Predicate` CONCRETO por tipo (nunca genérico-protocolo: crashea al ejecutar el fetch).
                found = try !modelContext.fetch(
                    FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == id })
                ).isEmpty
            } else if let raw = tx.splitSettlementID, let id = UUID(uuidString: raw) {
                found = try !modelContext.fetch(
                    FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.id == id })
                ).isEmpty
            } else {
                return  // sin puntero que comprobar: se queda como estaba (`true`, inocuo).
            }
            bridgedPointerResolves = found
                || !GroupChannelFreshness.isFresh(zone: tx.splitGroupZoneID, context: modelContext)
        } catch {
            #if DEBUG
            print("NewTransactionView: resolución del puntero de grupo falló: \(error)")
            #endif
            bridgedPointerResolves = true
        }
    }

    /// Si la pastilla de categoría abre «Tu parte» (card 6u5f). Un fetch por apertura, solo con una receta guardada. Ante
    /// un fallo se queda en el selector de siempre: la categoría se puede pisar, pero no se bloquea nada.
    private func resolveCategoryOpensSplit() {
        guard let tx = readableTransactionToEdit, let expenseID = tx.splitExpenseID,
              GroupSplitLinesEntryLogic.holdsRecipe(tx.splitLinesRaw)
        else {
            categoryOpensSplit = false
            return
        }
        do {
            let target = try GroupSplitLinesService.target(splitExpenseID: expenseID, context: modelContext)
            categoryOpensSplit = GroupSplitLinesEntryLogic.editorCategoryOpensSplit(
                holdsRecipe: true,
                isTheHolder: target?.holder?.persistentModelID == tx.persistentModelID,
                offersSplit: target?.offersSplit ?? false)
        } catch {
            #if DEBUG
            print("NewTransactionView: Error: resolving the split recipe of the record: \(error)")
            #endif
            categoryOpensSplit = false
        }
    }

    /// Al volver de «Tu parte»: si se guardó, el editor se cierra (lo que tenía cargado ya no es la pata); si se canceló,
    /// sigue como estaba.
    private func closeEditorIfSplitWasSaved() {
        guard splitLinesSavedFromEditor else { return }
        splitLinesSavedFromEditor = false
        dismiss()
    }

    /// «Tu parte» abierta desde la barra del teclado: si guardó, el editor se cierra como siempre; si no, el teclado vuelve.
    private func closeEditorIfSplitWasSavedOrReturn() {
        if splitLinesSavedFromEditor {
            keyboardBarReturnField = nil
            closeEditorIfSplitWasSaved()
        } else {
            returnToKeyboardBarField()
        }
    }

    /// Hidrata `cachedPendingGroupDraft` una vez al aparecer (evita fetch en hot path del body).
    private func loadPendingGroupDraftIfNeeded() {
        guard isBridgedReadOnly,
              let splitID = transactionToEdit?.splitExpenseID,
              cachedPendingGroupDraft == nil else { return }
        let descriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitExpenseID == splitID && $0.subcategory == nil }
        )
        do {
            // Sin los quitados de la Bandeja en este teléfono: si no, el banner mandaría a la Bandeja a buscar un
            // borrador que ahí ya no sale (`InboxGroupDraftsHiddenHere`).
            cachedPendingGroupDraft = InboxGroupDraftsHiddenHere.visible(
                try modelContext.fetch(descriptor), context: modelContext).first
        } catch {
            #if DEBUG
            print("NewTransactionView: pending group draft fetch failed: \(error)")
            #endif
            cachedPendingGroupDraft = nil
        }
    }

    @ViewBuilder
    private var bridgedTxReadOnlyBanner: some View {
        if isBridgedReadOnly {
            // Mensaje y CTA salen del MISMO `banner` de la policy — una sola fuente de verdad
            // (si su precedencia cambia, no se desincronizan).
            let banner = BridgedEditPolicy.banner(bridgedPolicyShape)
            let message: String = {
                switch banner {
                case .assignFromInbox: return L10n.Groups.Bridge.assignFromInbox
                case .editSettlementInGroup: return L10n.Groups.Bridge.editSettlementInGroup
                case .editPartial: return L10n.Groups.Bridge.editPartialBanner
                case .editPartialCaseB: return L10n.Groups.Bridge.editPartialBannerCaseB
                // .none inalcanzable (solo se renderiza bajo isBridgedReadOnly); fallback inofensivo.
                case .editFromGroup, .none: return L10n.Groups.Bridge.editFromGroup
                }
            }()
            let hasPendingDraft = banner == .assignFromInbox
            let ctaLabel: String = hasPendingDraft
                ? L10n.Inbox.openInbox
                : L10n.Groups.Detail.openGroup

            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                HStack(alignment: .top, spacing: DS.Spacing.sm) {
                    InfoConMascota {
                        Image(systemName: "info.circle.fill")
                            .font(DS.Typography.body)
                            .foregroundStyle(.thAccentText)
                    }
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        Text(message)
                            .font(DS.Typography.body)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        // Duplicar, Eliminar y Recurrente ya no salen en lo que viene de un grupo: se dice dónde se
                        // borra en vez de dejar dos botones grises que no responden (auditoría UX 2.2, L8-6).
                        Text(L10n.UXL8.deleteFromGroupHint)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .accessibilityIdentifier("new_transaction_group_delete_hint")
                    }
                }
                Button {
                    handleBridgedCTA(hasPendingDraft: hasPendingDraft)
                } label: {
                    Text(ctaLabel)
                        .font(DS.Typography.body)
                        .fontWeight(.semibold)
                        .foregroundStyle(.thAccentText)
                }
                .buttonStyle(.plain)
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(.thCard))
            .padding(.horizontal, DS.Spacing.md)
            .padding(.top, DS.Spacing.sm)
        }
    }

    private func handleBridgedCTA(hasPendingDraft: Bool) {
        dismiss()
        if hasPendingDraft {
            RouterEntryGate.shared.submit(.navigate(.inbox))
        } else if let zoneID = transactionToEdit?.splitGroupZoneID {
            // Si tenemos zoneID, intentar deeplink directo al grupo.
            RouterEntryGate.shared.submit(.navigate(.groupDetail(groupID: zoneID)))
        } else {
            // Fallback: lista genérica de grupos.
            RouterEntryGate.shared.submit(.navigate(.groups))
        }
    }

    var body: some View {
        if showSuccessScreen, let data = successData {
            TransactionSuccessView(
                data: data,
                isFavorited: successFavorited,
                onAccept: {
                    if viewModel.showNotificationPrimer {
                        showingNotificationPrimer = true
                    } else {
                        closeWithFlight()
                    }
                },
                onCreateAnother: {
                    // Reset form for new transaction
                    let newViewModel = NewTransactionViewModel()
                    newViewModel.setContext(modelContext)
                    // «Registrar otro» repite la regla de la cuenta precargada (UX 2.2 · L2-1): antes la vaciaba.
                    if let accountID = prefillAccountID {
                        let allSubs = newViewModel.categories.flatMap { $0.subcategories ?? [] }
                        newViewModel.prefill(
                            accountID: accountID,
                            categoryID: nil,
                            subcategoryName: nil,
                            accounts: newViewModel.accounts,
                            subcategories: allSubs
                        )
                    }
                    applyAccountPrefillRule(to: newViewModel)
                    viewModel = newViewModel
                    draft?.adopt(newViewModel)
                    // «Registrar otro» empieza la calculadora de cero (L2-12): antes arrastraba la del registro anterior.
                    splitFieldState.reset()
                    descriptionHint = DescriptionShortcutHintLogic.registerOpening()
                    // El formulario nuevo vuelve a empezar vacío: su foto es la de ahora (L2-4).
                    formBaseline = newViewModel.formSnapshot
                    draft?.baseline = formBaseline
                    isCreatingAnother = true
                    cuotasElegidas = nil
                    cuotasIniciales = nil
                    successFavorited = false
                    successRecurrence = nil
                    dsWithAnimation(reduceMotion) {
                        showSuccessScreen = false
                        successData = nil
                    }
                },
                onEdit: {
                    // Go back to form with current data (flag prevents prefillFromContext from resetting)
                    isEditingFromSuccess = true
                    // Ya es la edición de un registro guardado: cerrar sin cambios no pregunta (L2-4).
                    formBaseline = viewModel.formSnapshot
                    draft?.baseline = formBaseline
                    dsWithAnimation(reduceMotion) {
                        showSuccessScreen = false
                        successData = nil
                    }
                },
                // Las dos ofertas del éxito (B1): abren las hojas de siempre sobre el registro ya guardado.
                // Una devolución es de un gasto concreto: no se repite ni se guarda como favorito.
                onFavorite: viewModel.gastoDevuelto != nil ? nil : { viewModel.showSaveAsFavoriteSheet = true },
                onRecurring: data.isTransfer || viewModel.gastoDevuelto != nil ? nil : { showRecurringQuickSheet = true },
                recurrence: successRecurrence
            )
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            // Editar, «Registrar otro» o deslizar: sin «Aceptar» no hay vuelo.
            .onDisappear { VueloDelGasto.shared.olvidar() }
            .sheet(isPresented: $showingNotificationPrimer, onDismiss: { closeWithFlight() }) {
                NotificationPrimerSheet()
            }
            .modifier(SuccessOfferSheets(
                showsFavorite: $viewModel.showSaveAsFavoriteSheet,
                showsRecurringQuick: $showRecurringQuickSheet,
                showsRecurringEditor: $viewModel.showSaveAsRecurringSheet,
                favorite: { successFavoriteSheetContent },
                recurringQuick: { recurringQuickSheetContent },
                recurringEditor: { recurringSheetContent },
                onRecurringQuickDismiss: openFullRecurringEditorIfAsked,
                onRecurringEditorDismiss: closeAfterRecurringEditorIfPending
            ))
            .modifier(NewTransactionClosePresentations(
                hasUnsavedInput: false,
                showDiscardAlert: $showDiscardAlert,
                showPrimer: $primerBeforeClosing,
                onDiscard: { dismiss() },
                onPrimerClosed: finishAfterPrimer
            ))
        } else {
            transactionFormView
                .transition(.opacity)
                .modifier(NewRecordDraftKeeper(scenePhase: scenePhase, onBackground: keepDraftForRelaunch,
                                               onLeave: dropOwnDraft))
        }
    }

    private var transactionFormView: some View {
        NavigationStack {
            // El formulario reparte su alto con `Spacer`s y no tenía scroll: en un iPhone SE con el texto en
            // tamaños de accesibilidad no cabía, el selector de tipo quedaba bajo la barra y «Guardar» y los
            // chips de cuenta y subcategoría, fuera de la pantalla — no se podía guardar (medido el
            // 2026-09-28). Ahora va en un scroll que solo se mueve si hace falta (`.basedOnSize`), con el
            // alto mínimo de la pantalla para que los `Spacer`s sigan repartiendo igual cuando cabe.
            GeometryReader { proxy in
              ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: DS.Spacing.none) {
                        // El tipo ya no va en un segmentado: lo elige el título-menú de la barra (hoja B1).

                        // Favoritos del tipo elegido (UX 2.2 · L2-13; decisión 69 de 2.3), de solo icono (B1). En edición no
                        // salen. Con el teclado abierto se pliegan: así descripción y monto suben con aire sobre él (ajuste 1).
                        if !isEditingSavedRecord && !isBridgedReadOnly && viewModel.editingTransaction == nil
                            && !isKeyboardVisible {
                            IconFavoritesRow(
                                transactionType: viewModel.transactionType,
                                onSelect: { prefillFromFavorite($0) },
                                onSeeAll: { viewModel.showFavoritesSheet = true },
                                chosen: $chosenFavorite
                            )
                            .padding(.top, DS.Spacing.sm)
                        }

                        // P1-3: banner CTA contextual cuando la TX es bridgeada.
                        bridgedTxReadOnlyBanner

                        restoredDraftLine

                        // Contextual guide for new users (oculto en read-only).
                        if !isBridgedReadOnly {
                            ContextualGuideBanner.transaction()
                                .padding(.horizontal, DS.Spacing.md)
                                .padding(.top, DS.Spacing.xs)
                        }

                        // Resto del form: disabled granular según tipo bridged (M5 vs M6 Caso A).
                        Group {
                            Spacer()

                            // Central content area. El disabled es GRANULAR (dentro de `centralContent`): monto, fecha
                            // y descripción siempre apagados si bridged (M5 + M6 Caso A: el grupo es la fuente de
                            // verdad); la subcategoría, que ahora vive aquí (B1), según `BridgedEditPolicy`.
                            centralContent(compact: isCompactHeight)

                            Spacer()
                            // Con teclado, el bloque central sube: el doble de aire abajo que arriba (B1). Un marco
                            // condicional en el espaciador de arriba se quedaba con todo el alto (medido en el 17 Pro).
                            if isKeyboardVisible { Spacer() }

                            // La fila de abajo (Hoy · Cuenta · #), en una sola línea. Con el teclado puesto la lleva la
                            // barra de encima del teclado, junto a «Agregar otro» y «Guardar» (B1).
                            if !isKeyboardVisible {
                                bottomChips
                                    .padding(.bottom, DS.Spacing.lg)
                                if missingLineGoesInForm { saveBlockedLine }
                            }
                        }
                    }
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
                .modifier(TutorialGuideScrollFollower(scroller: scroller, target: tutorialGuideScrollTarget,
                                                      reduceMotion: reduceMotion))
              }
            }
            // «Guardar» y lo que falta para guardar (UX 2.2 · L2-2) van FUERA del scroll mientras no hay teclado, como los
            // botones de salida de las pantallas de éxito (`swiftui-ds.md`): con la equivalencia, la tasa, la pregunta del
            // monto, la pista y los chips en dos filas (lote decidido 2.2 · 02, sesión B), un gasto en dólares con
            // favoritos dejaba «Guardar» bajo el borde de un iPhone 17 Pro y su toque se perdía (medido en
            // `QuickActionsFavoritesUITests`). Cuando todo cabe se ve igual que antes: los `Spacer`s ya lo dejaban abajo.
            .modifier(SaveAreaPlacement(
                isKeyboardVisible: $isKeyboardVisible,
                isCompactHeight: $isCompactHeight,
                saveArea: saveArea,
                keyboardBar: keyboardSaveBar
            ))
            .scaleEffect(duplicateAnimationVisible ? 1.0 : 0.92)
            .opacity(duplicateAnimationVisible ? 1.0 : 0.0)
            .dismissKeyboardOnTap()
            .yalaScreenBackground(.subtle)
            .modifier(NewRecordTutorialGuideHost(
                isActive: $tutorialGuideActive,
                index: $tutorialGuideIndex,
                isShowing: NewRecordTutorialGuide.isShowing(
                    isActive: tutorialGuideActive, keyboardVisible: isKeyboardVisible, sheetOpen: isAnySelectorOpen),
                hasAmount: viewModel.amount > 0,
                hasCategory: viewModel.isSubcategoryValid,
                hasSingleAccount: NewRecordTutorialGuide.hasSingleAccount(viewModel.accounts),
                onWriteName: { isNoteFieldFocused = true }
            ))
            .navigationTitle(formTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    // Con algo escrito, la X pregunta (UX 2.2 · L2-4). La ★ de usar favoritos ya no está: la estrella
                    // solo significa guardar, y los favoritos se usan desde su fila (L2-13).
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        closeOrAskToDiscard()
                    }
                    .accessibilityIdentifier("new_transaction_close")
                }
                // El título dice el tipo y, en un registro nuevo, abre el menú para cambiarlo (B1).
                ToolbarItem(placement: .principal) {
                    typeTitle
                }
                // «···»: Mi parte, favorito y recurrente; al editar, Duplicar y Eliminar (B1).
                ToolbarItem(placement: .topBarTrailing) {
                    moreOptionsMenu
                }
            }
            .sheet(isPresented: $viewModel.showAccountSelector, onDismiss: returnToKeyboardBarField) {
                // M6: en edit Caso A bridgeado, limitar a cuentas de la misma moneda del expense
                // (la moneda viene del grupo y no es editable desde aquí — read-only).
                AccountSelectorSheet(
                    selectedAccount: $viewModel.selectedAccount,
                    title: L10n.Transaction.account,
                    currencyFilter: isBridgedCasoA ? readableTransactionToEdit?.currencyCode : nil,
                    // Tarjeta con varias divisas (entrega 3): elegir la tarjeta guarda su línea en la divisa del importe. En
                    // un gasto de grupo (Caso A) la divisa es la del grupo.
                    routingCurrency: isBridgedCasoA ? readableTransactionToEdit?.currencyCode : viewModel.currencyCode,
                    // Solo las cuentas de la moneda junto al monto (Jürgen, 23-nov-2026); para cambiarla, la cápsula
                    // «S/ ▾». En Caso A ya manda la divisa fija del grupo.
                    currencyScope: isBridgedCasoA ? nil : viewModel.amountCurrencyCode,
                    sizing: .mediumFirst,
                    onCreatedAccount: { adoptCreatedAccount($0, into: \.selectedAccount) }
                )
            }
            .sheet(isPresented: $viewModel.showSourceAccountSelector, onDismiss: returnToKeyboardBarField) {
                AccountSelectorSheet(
                    selectedAccount: $viewModel.sourceAccount,
                    title: L10n.Transaction.sourceAccount,
                    excludeAccount: viewModel.destinationAccount,
                    sizing: .mediumFirst,
                    onCreatedAccount: { adoptCreatedAccount($0, into: \.sourceAccount) }
                )
            }
            .sheet(isPresented: $viewModel.showDestinationAccountSelector, onDismiss: returnToKeyboardBarField) {
                AccountSelectorSheet(
                    selectedAccount: $viewModel.destinationAccount,
                    title: L10n.Transaction.destinationAccount,
                    excludeAccount: viewModel.sourceAccount,
                    sizing: .mediumFirst,
                    offersCreatingAccount: true,
                    onCreatedAccount: { adoptCreatedAccount($0, into: \.destinationAccount) }
                )
            }
            .sheet(isPresented: $viewModel.showSubcategorySelector, onDismiss: afterSubcategorySelector) {
                SubcategorySelectorSheet(
                    selectedSubcategory: $viewModel.selectedSubcategory,
                    transactionType: viewModel.transactionType,
                    sizing: .mediumFirst,
                    onDevolucion: offersRefund ? { opensExpensePickerAfterSelector = true } : nil
                )
            }
            .fullScreenCover(isPresented: $showsExpensePicker, onDismiss: returnToKeyboardBarField) {
                expensePickerContent
            }
            .sheet(isPresented: $viewModel.showTagSelector, onDismiss: returnToKeyboardBarField) {
                TagSelectorSheet(selectedTags: $viewModel.selectedTags, sizing: .mediumFirst)
            }
            .sheet(isPresented: $showsSplitLinesFromEditor, onDismiss: closeEditorIfSplitWasSavedOrReturn) {
                if let expenseID = readableTransactionToEdit?.splitExpenseID {
                    GroupSplitLinesSheet(splitExpenseID: expenseID) { splitLinesSavedFromEditor = true }
                }
            }
            .sheet(isPresented: $viewModel.showFavoritesSheet, onDismiss: requestFavoriteAmountAfterSheet) {
                FavoritesListView(mode: .select) { favorite in
                    prefillFromFavorite(favorite)
                }
            }
            .sheet(isPresented: $viewModel.showDatePicker, onDismiss: returnToKeyboardBarField) {
                DatePickerSheet(selectedDate: $viewModel.transactionDate, quickPick: true)
                    .onChange(of: viewModel.transactionDate) { _, _ in
                        Task {
                            await viewModel.loadExchangeRate(context: modelContext)
                            await viewModel.loadForeignExchangeRate(context: modelContext, keepManual: true)
                        }
                    }
            }
            .sheet(isPresented: $viewModel.showNeedSelector) {
                NeedSelectorSheet(
                    selectedNeed: Binding(
                        get: {
                            viewModel.selectedNeed ?? viewModel.selectedSubcategory?.need
                                ?? .unclassified
                        },
                        set: { viewModel.selectedNeed = $0 }
                    ),
                    sizing: .mediumFirst
                )
            }
            .onChange(of: viewModel.showAccountSelector) { _, isPresenting in
                if isPresenting {
                    isNoteFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: viewModel.showSourceAccountSelector) { _, isPresenting in
                if isPresenting {
                    isNoteFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: viewModel.showDestinationAccountSelector) { _, isPresenting in
                if isPresenting {
                    isNoteFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: viewModel.showSubcategorySelector) { _, isPresenting in
                if isPresenting {
                    isNoteFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: viewModel.showTagSelector) { _, isPresenting in
                if isPresenting {
                    isNoteFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: viewModel.showFavoritesSheet) { _, isPresenting in
                if isPresenting {
                    isNoteFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: viewModel.showDatePicker) { _, isPresenting in
                if isPresenting {
                    isNoteFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            .onChange(of: viewModel.showNeedSelector) { _, isPresenting in
                if isPresenting {
                    isNoteFieldFocused = false
                    isAmountFieldFocused = false
                }
            }
            // La misma pregunta que el menú de la fila y el detalle: nombra el registro (L8-7).
            .alert(
                deleteConfirmationText?.title ?? L10n.Alert.confirmDelete,
                isPresented: $viewModel.showDeleteConfirmation
            ) {
                RecordDeleteButtons.buttons(refunds: refundsOnDelete, delete: deleteTransaction)
            } message: {
                Text(deleteConfirmationText?.message ?? L10n.Common.cannotUndo)
            }
            .alert(
                L10n.Validation.futureDateTitle,
                isPresented: $viewModel.showFutureDateAlert
            ) {
                Button(L10n.Common.understood, role: .cancel) {}
            } message: {
                Text(L10n.Validation.futureDateMessage)
            }
            .alert(
                L10n.Common.error,
                isPresented: Binding(
                    get: { viewModel.saveError != nil },
                    set: { if !$0 { viewModel.saveError = nil } }
                )
            ) {
                Button(L10n.Common.understood, role: .cancel) {}
            } message: {
                Text(viewModel.saveError ?? "")
            }
            .sheet(isPresented: $viewModel.showSaveAsFavoriteSheet) {
                favoriteSheetContent
            }
            .sheet(isPresented: $viewModel.showSaveAsRecurringSheet, onDismiss: closeAfterRecurringEditorIfPending) {
                recurringSheetContent
            }
            .sheet(isPresented: $viewModel.showSplitCalculator) {
                splitCalculatorSheetContent
            }
            .personalToGroupConversionFlow($groupConversionRequest, onFinished: afterGroupConversion)
            .modifier(CuotasChipPresentacion(
                previa: $cuotasPrevia,
                cuentaID: viewModel.selectedAccount?.persistentModelID,
                alCambiarCuenta: accountChangedForInstallments
            ))
            .modifier(CompartidoAccesoRegistro(
                showsSheet: $showsSharedSheet,
                newRecordRequest: $newRecordSharedRequest,
                groups: groupConversionGroups,
                onCreateGroup: createGroupFromSharedSheet,
                onPick: sharedTargetPicked,
                onNewRecordFinished: afterGroupConversion
            ))
            .modifier(NewTransactionClosePresentations(
                hasUnsavedInput: hasUnsavedInput,
                showDiscardAlert: $showDiscardAlert,
                showPrimer: $primerBeforeClosing,
                onDiscard: { dismiss() },
                onPrimerClosed: finishAfterPrimer
            ))
            .sheet(isPresented: $showRecurringQuickSheet, onDismiss: openFullRecurringEditorIfAsked) {
                recurringQuickSheetContent
            }
        }
        .onAppear {
            // La hoja se rehízo con el formulario a medias: se retoma lo escrito, sin volver a precargar (pisaría la
            // cuenta o la categoría que la persona ya eligió).
            let resumesDraft = formBaseline == nil && (draft?.isResumable ?? false)
            viewModel.setContext(modelContext)
            if !resumesDraft { prefillFromContext() }
            // ANTES del draft: `loadPendingGroupDraftIfNeeded` abre con `guard isBridgedReadOnly`, que ya
            // depende de esta resolución.
            resolveBridgedPointer()
            resolveCategoryOpensSplit()
            loadPendingGroupDraftIfNeeded()
            resolveGroupConversion()
            openAsDuplicateIfAsked()
            // Force expense type in expenses-only mode
            // Una devolución guardada sigue siendo un ingreso: como gasto perdería la unión.
            if sessionState.isExpensesOnlyMode, viewModel.gastoDevuelto == nil {
                viewModel.transactionType = .expense
            }
            // La foto de lo precargado, una vez: el `onAppear` vuelve a correr al cerrarse una hoja encima (L2-4). Es
            // también la primera aparición: ahí cuenta la apertura para la pista de los atajos (L2-8), solo en uno nuevo.
            if formBaseline == nil, resumesDraft, let saved = draft?.baseline {
                formBaseline = saved
                UITestHooks.shared.traceLifecycle("formulario retomado")
            } else if formBaseline == nil {
                formBaseline = viewModel.formSnapshot
                draft?.baseline = formBaseline
                // Después de la foto: lo recuperado cuenta como escrito, y cerrar pregunta antes de descartarlo.
                restoreDraftIfAny()
                UITestHooks.shared.noteLifecycle(.freshForm)
                if transactionToEdit == nil {
                    descriptionHint = DescriptionShortcutHintLogic.registerOpening()
                }
                Task { await viewModel.loadForeignExchangeRate(context: modelContext, keepManual: true) }
            }
            // Auto-focus field based on user preference (only for new transactions)
            // Con la guía del tutorial, el teclado no sale solo: la guía empieza señalando el monto.
            if transactionToEdit == nil, !tutorialGuideActive, appPreferences.autoFocusField != .none {
                Task {
                    try? await Task.sleep(for: .milliseconds(50))
                    switch appPreferences.autoFocusField {
                    case .none: break
                    case .amount: isAmountFieldFocused = true
                    case .description: isNoteFieldFocused = true
                    }
                }
            }
        }
        .onChange(of: viewModel.sourceAccount) { _, _ in
            Task {
                await viewModel.loadExchangeRate(context: modelContext)
            }
        }
        // La divisa y la tasa siguen a la cuenta desde el formulario, no desde la hoja (L2-11): colgado de la hoja, su
        // `onChange` no corría si la hoja ya se había cerrado, y el formulario se quedaba en la divisa vieja.
        .modifier(NewTransactionFormFollowers(
            account: viewModel.selectedAccount?.persistentModelID,
            canSave: viewModel.canSave,
            type: viewModel.transactionType,
            onAccountChange: followSelectedAccount,
            onCanSaveChange: celebrateCompleteIfNeeded,
            onTypeChange: followTypeChange
        ))
        .onChange(of: viewModel.destinationAccount) { _, _ in
            Task {
                await viewModel.loadExchangeRate(context: modelContext)
            }
        }
    }

    /// «Nuevo gasto», «Editar ingreso» o, tras Duplicar, «Duplicar transferencia»: el título dice el tipo (B1) y que es
    /// una copia (L8-8).
    private var formTitle: String {
        NewRecordTitleLogic.title(type: viewModel.transactionType, mode: titleMode)
    }

    private var titleMode: NewRecordTitleLogic.Mode {
        if isDuplicating { return .duplicate }
        return isEditingSavedRecord ? .edit : .new
    }

    private var availableTypes: [TransactionType] {
        sessionState.isExpensesOnlyMode ? [.expense] : TransactionType.allCases
    }

    /// El título de la barra. En un registro nuevo es un menú con los tres tipos (hace lo que hacía el segmentado); al
    /// editar, tras Duplicar, en «solo gastos» y en lo que viene de un grupo es solo texto.
    @ViewBuilder
    private var typeTitle: some View {
        let label = HStack(spacing: DS.Spacing.xs) {
            Text(formTitle)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if NewRecordTitleLogic.opensTypeMenu(
                mode: titleMode, isExpensesOnly: sessionState.isExpensesOnlyMode, isFromGroup: isBridgedReadOnly) {
                Image(systemName: "chevron.down")
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        if NewRecordTitleLogic.opensTypeMenu(
            mode: titleMode, isExpensesOnly: sessionState.isExpensesOnlyMode, isFromGroup: isBridgedReadOnly) {
            Menu {
                ForEach(availableTypes, id: \.self) { type in
                    Button {
                        guard type != viewModel.transactionType else { return }
                        DS.Haptic.selection()
                        viewModel.transactionType = type
                        changedType(to: type)
                    } label: {
                        if type == viewModel.transactionType {
                            Label(type.displayName, systemImage: "checkmark")
                        } else {
                            Label(type.displayName, systemImage: type.iconName)
                        }
                    }
                    .accessibilityIdentifier("new_transaction_type_\(type.rawValue)")
                }
            } label: {
                label
                    .padding(.horizontal, DS.Spacing.sm)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // En la barra, un `Menu` toma el tinte del tema (índigo) aunque su etiqueta diga `.primary` (Jürgen, 20-nov).
            .tint(Color.primary)
            .accessibilityLabel(NuevoRegistroB1Text.string("title.a11yChangeType"))
            .accessibilityValue(formTitle)
            .accessibilityIdentifier("new_transaction_type_menu")
        } else {
            label
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("new_transaction_title")
        }
    }

    /// «···» a la altura de la X y del mismo tamaño. Lleva un punto cuando «Mi parte» está puesta (lo único que queda
    /// activo sin guardar: «Hacer recurrente» guarda al elegir la frecuencia).
    private var moreOptionsMenu: some View {
        Menu {
            // «Mi parte» (L2-12), solo en gastos.
            if viewModel.transactionType == .expense {
                Button {
                    viewModel.showSplitCalculator = true
                } label: {
                    Text(L10n.UXL2B.splitButton)
                    Text(moreSplitState)
                    Image(systemName: "percent")
                }
                .accessibilityIdentifier("new_transaction_split_action")
            }

            // Una devolución es de un gasto concreto: ni favorito ni recurrente.
            if viewModel.gastoDevuelto == nil {
                Button {
                    viewModel.showSaveAsFavoriteSheet = true
                } label: {
                    Text(NuevoRegistroB1Text.string("more.favorite"))
                    Image(systemName: "star")
                }
                .accessibilityIdentifier("new_transaction_favorite_action")
            }

            // No en transferencias ni en lo que viene de un grupo (B7 del lote 2 de 2.2, L8-6).
            if !viewModel.isTransfer && !isBridgedReadOnly {
                // Una devolución es de un gasto concreto: no se repite.
                if viewModel.gastoDevuelto == nil {
                    Button {
                        startRecurring()
                    } label: {
                        Text(NuevoRegistroB1Text.string("more.recurring"))
                        if readableTransactionToEdit?.scheduledPaymentID == nil {
                            Text(NuevoRegistroB1Text.string("more.recurringState.once"))
                        }
                        Image(systemName: "repeat")
                    }
                    .accessibilityIdentifier("new_transaction_recurring_action")
                }
            }

            // Duplicar y Eliminar solo mientras se edita el registro guardado, y nunca en lo que viene de un grupo
            // (auditoría UX 2.2, lote 8; L8-6). Un huérfano sí los ofrece: es su salida.
            if isEditingSavedRecord && !isBridgedReadOnly {
                Divider()
                Button(L10n.Action.duplicate, systemImage: "doc.on.doc") {
                    duplicateTransaction()
                }
                .accessibilityIdentifier("new_transaction_duplicate_action")
                Button(L10n.Action.delete, systemImage: "trash", role: .destructive) {
                    askToDelete()
                }
                .accessibilityIdentifier("new_transaction_delete_action")
            }
        } label: {
            Image(systemName: "ellipsis")
                .overlay(alignment: .topTrailing) {
                    if viewModel.hasSplitData {
                        Circle()
                            .fill(theme.accent)
                            .frame(width: 8, height: 8)
                            .offset(x: 6, y: -6)
                            .accessibilityHidden(true)
                    }
                }
        }
        // «···» en primary, como el título: con el tinte del tema salía índigo (Jürgen, 20-nov).
        .tint(Color.primary)
        .disabled(isBridgedReadOnly)
        .accessibilityLabel(NuevoRegistroB1Text.string("more.a11y"))
        .accessibilityIdentifier("new_transaction_more")
    }

    /// «Todo es tuyo» o «Tu parte: S/ 7.25».
    private var moreSplitState: String {
        guard viewModel.hasSplitData else { return NuevoRegistroB1Text.string("more.splitState.all") }
        return String(format: NuevoRegistroB1Text.string("more.splitState.mine"), formattedAmount(viewModel.amount))
    }

    /// «Hacer recurrente» (L2-15): la hoja corta si el registro está completo; si no, marca lo que falta.
    private func startRecurring() {
        if viewModel.canSave {
            showRecurringQuickSheet = true
        } else {
            viewModel.showValidationErrors = true
            DS.Haptic.error()
            showToast(L10n.Validation.completeFieldsFirst)
        }
    }

    /// Copia el título y el mensaje de la pregunta de borrado y la abre. Se copian aquí, con el registro vivo, porque la
    /// alerta se vuelve a evaluar al cerrarse, cuando el registro ya está borrado (`readableTransactionToEdit`). Si un
    /// borrado anterior no llegó a guardarse, el registro ya no se puede leer: se pregunta con la copia de entonces.
    private func askToDelete() {
        if let transaction = readableTransactionToEdit {
            refundsOnDelete = DevolucionesAlEliminar.medir([transaction], context: modelContext)
            deleteConfirmationText = (
                title: RecordDeleteConfirmationText.title(for: transaction, preferences: appPreferences),
                message: RecordDeleteConfirmationText.message(for: transaction, refunds: refundsOnDelete)
            )
        }
        viewModel.showDeleteConfirmation = true
    }

    // MARK: - Cambio de tipo

    /// Lo que hacía el segmentado al cambiar de tipo: vacía la categoría y, en una transferencia, prepara origen y destino.
    private func changedType(to type: TransactionType) {
        viewModel.selectedSubcategory = nil
        if type == .transfer {
            viewModel.prepareForTransfer(allAccounts: viewModel.accounts)
            Task {
                await viewModel.loadExchangeRate(context: modelContext)
            }
        }
    }

    // MARK: - Central Content

    /// - Parameter compact: con poco alto (un iPhone SE) el aire entre bloques baja de `xxl` a `md`, para que la pregunta
    ///   del monto, la pista y los chips en dos filas (lote decidido 2.2 · 02, sesión B) quepan sin desplazar: la card de
    ///   L2-10 pide «Etiquetas» a la vista sin deslizar también en el SE. En un iPhone normal no cambia nada.
    /// Las descripciones anteriores como cápsulas. Tocar una pone su texto exacto. La fila es la misma que la de la hoja de
    /// un pendiente de la Bandeja (`DescriptionSuggestionChipsRow`).
    private func descriptionSuggestionsRow(_ suggestions: [String]) -> some View {
        DescriptionSuggestionChipsRow(
            suggestions: suggestions,
            rowIdentifier: "new_transaction_description_suggestions",
            chipIdentifier: "new_transaction_description_suggestion"
        ) { text in
            // En un registro nuevo, también la cuenta, la subcategoría y las etiquetas en las que coinciden los
            // anteriores con ese texto, sin pisar lo elegido a mano (ajuste 4 de la hoja B1).
            viewModel.applyDescriptionSuggestion(
                text, baselineAccount: formBaseline?.account,
                autofills: transactionToEdit == nil && viewModel.editingTransaction == nil && !isBridgedReadOnly)
        }
    }

    private func centralContent(compact: Bool) -> some View {
        VStack(spacing: compact ? DS.Spacing.md : DS.Spacing.xl) {
            // Transferencia: la fecha va sobre la descripción y la fila de abajo queda para las dos cuentas (ajuste 2 de
            // Jürgen; sobre la descripción y no bajo la tasa, para no sumar una fila, 2026-11-20).
            if viewModel.isTransfer {
                RecordDateValueChip(text: dateChipText) { viewModel.showDatePicker = true }
                    .accessibilityIdentifier("new_transaction_date_chip")
                    .disabled(isBridgedReadOnly)
            }

            // «Compartido» arriba de la descripción (Jürgen, 29-nov-2026, opción B): la fila de abajo queda como antes y la
            // cuenta se lee entera; «Yo» mientras el gasto es solo tuyo. Con un gasto de tarjeta de crédito, a su derecha
            // el chip de cuotas (3B, 11-dic-2026).
            sharedAndInstallmentsRow

            descriptionBlock
                .disabled(isBridgedReadOnly)
                .opacity(isBridgedReadOnly ? 0.5 : 1.0)

            // El monto con la pregunta según el tipo encima (L2-16), la cápsula de moneda a su izquierda y, en otra
            // moneda, el estimado pequeño a su derecha; debajo, la tasa en una sola fila (ajuste 5, B1).
            VStack(spacing: DS.Spacing.sm) {
                Text(AmountQuestionLogic.question(for: viewModel.transactionType))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("new_transaction_amount_question")
                if viewModel.needsExchangeRate {
                    transferAmountDisplay
                } else {
                    amountDisplay
                }
                // Sin la línea «Ahora en dólares (USD)…» (Jürgen, 20-nov): la cápsula «$» y el «≈ S/ …» ya lo dicen. A
                // VoiceOver se le sigue anunciando el cambio (`amountCurrencyChanged`).
                if viewModel.showsForeignEquivalence, viewModel.exchangeRate != 1.0 {
                    foreignRateCapsule
                }
            }
            .onChange(of: amountCurrencySnapshot) { old, new in amountCurrencyChanged(from: old, to: new) }
            .disabled(isBridgedReadOnly)
            .opacity(isBridgedReadOnly ? 0.5 : 1.0)

            // La subcategoría sube bajo el monto (ajuste 2): el chip relleno de su color y, elegida, su categoría y su
            // necesidad como texto con puntito (B1).
            if !viewModel.isTransfer {
                if let gasto = viewModel.gastoDevuelto {
                    refundBlock(gasto)
                } else {
                    subcategoryBlock
                }
            }

            // «Tu parte», con el total del que sale (L2-12). Se toca para cambiarla.
            if viewModel.hasSplitData, let desc = viewModel.splitChipText(format: { formattedAmount($0) }) {
                Button { viewModel.showSplitCalculator = true } label: {
                    Label(desc, systemImage: "percent")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .opacity(viewModel.isSplitStale ? 0.5 : 1.0)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isBridgedReadOnly)
                .accessibilityIdentifier("new_transaction_split_chip")
            }

            groupConversionEntry
        }
        .onChange(of: viewModel.selectedSubcategory) { _, newSubcategory in
            // Sync nature when subcategory changes
            if let subcategory = newSubcategory {
                viewModel.selectedNeed = subcategory.need
            } else {
                viewModel.selectedNeed = nil
            }
        }
    }

    /// La descripción con su pista de atajos o las sugerencias de registros anteriores.
    private var descriptionBlock: some View {
        VStack(spacing: DS.Spacing.xs) {
            // El campo da un ejemplo (UX 2.2 · L2-8): antes decía solo «Descripción».
            TextField(L10n.Transaction.description, text: $viewModel.note, prompt: Text(L10n.UXL2B.noteExample))
                .recordDescriptionStyle()
                .autocorrectionDisabled(false)
                .focused($isNoteFieldFocused)
                .accessibilityIdentifier("new_transaction_note")
                .coachMarkAnchor(NewRecordTutorialGuide.descriptionAnchor)
                .onChange(of: viewModel.note) { _, newValue in
                    dsWithAnimation(reduceMotion) {
                        // Disable #!@ shortcuts for transfers
                        if viewModel.isTransfer {
                            currentMentionState = nil
                        } else {
                            currentMentionState = MentionState.detect(in: newValue)
                        }
                    }
                }
                .popover(isPresented: showAutocompletePopover, arrowEdge: .bottom) {
                    autocompletePopoverContent
                        .presentationCompactAdaptation(.popover)
                }

            // Sugerencias de registros anteriores mientras se escribe (card y6du, 2.3): ocupan el sitio de la
            // pista, que vuelve en cuanto no hay nada que sugerir. Con una mención (#, !, @) manda su popover.
            if isNoteFieldFocused, currentMentionState == nil, !viewModel.descriptionSuggestions.isEmpty {
                descriptionSuggestionsRow(viewModel.descriptionSuggestions)
            } else if !viewModel.isTransfer, let descriptionHint {
                Text(descriptionHint.hint)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, DS.Spacing.xl)
                    .accessibilityIdentifier("new_transaction_shortcut_hint")
            }
        }
    }

    /// El chip de subcategoría bajo el monto y, elegida, «● Alimentación · ● Opcional ▾». Editable según
    /// `BridgedEditPolicy` (Caso A real y Caso B clasificable); la necesidad, solo fuera de un grupo, como antes.
    private var subcategoryBlock: some View {
        VStack(spacing: DS.Spacing.sm) {
            SelectionChip(
                icon: viewModel.selectedSubcategory?.effectiveIconName ?? "tag",
                text: viewModel.selectedSubcategory?.name ?? L10n.Transaction.subcategory,
                isSelected: viewModel.selectedSubcategory != nil,
                color: subcategoryChipColor,
                isMissing: viewModel.marksMissing(.category),
                fillsWhenSelected: true
            ) {
                leaveKeyboardForSelector()
                if categoryOpensSplit {
                    showsSplitLinesFromEditor = true
                } else {
                    viewModel.showSubcategorySelector = true
                }
            }
            .padding(.horizontal, DS.Spacing.xl)
            .accessibilityIdentifier("new_transaction_subcategory_chip")
            .coachMarkAnchor(NewRecordTutorialGuide.categoryAnchor)
            .disabled(!canEditBridgedSubcategoryAndTags)
            .opacity(canEditBridgedSubcategoryAndTags ? 1.0 : 0.5)

            if let subcategory = viewModel.selectedSubcategory {
                CategoryNeedLine(
                    category: subcategory.safeCategory,
                    need: viewModel.transactionType != .income ? (viewModel.selectedNeed ?? subcategory.need) : nil,
                    onNeedTap: { viewModel.showNeedSelector = true }
                ) {
                    if isEditingSavedRecord, readableTransactionToEdit?.scheduledPaymentID != nil {
                        Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                            .font(DS.Typography.labelTiny)
                            .foregroundStyle(.purple)
                            .accessibilityHidden(true)
                    }
                }
                .disabled(isBridgedReadOnly)
                .padding(.horizontal, DS.Spacing.xl)
            }
        }
    }

    // MARK: - Devolución de un gasto

    /// Con el gasto elegido, el sitio de la categoría dice «Devolución de gasto • Cena» y debajo va la tarjeta.
    private func refundBlock(_ gasto: TransactionItem) -> some View {
        VStack(spacing: DS.Spacing.sm) {
            SelectionChip(
                icon: "arrow.uturn.backward",
                text: DevolucionesEIngresoText.nombre(de: TarjetaDevolucionView.nombre(de: gasto)),
                isSelected: true,
                color: Color.incomeFill
            ) {
                leaveKeyboardForSelector()
                viewModel.showSubcategorySelector = true
            }
            .accessibilityIdentifier("new_transaction_subcategory_chip")
            Text(DevolucionesEIngresoText.noCuenta)
                .font(DS.Typography.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            TarjetaDevolucionView(
                gasto: gasto,
                previa: viewModel.previaDevolucion,
                onCambiar: {
                    leaveKeyboardForSelector()
                    showsExpensePicker = true
                },
                onQuitar: {
                    DS.Haptic.selection()
                    dsWithAnimation(reduceMotion) { viewModel.quitarGasto() }
                })
        }
        .padding(.horizontal, DS.Spacing.xl)
    }

    /// Un ingreso a mano, nuevo o guardado. No el que llega del chat, ni lo que viene de un grupo.
    private var offersRefund: Bool {
        prefillFromChatDraft == nil && !isBridgedReadOnly && !isBridgedCasoA && viewModel.puedeSerDevolucion
    }

    private var expensePickerContent: some View {
        ElegirGastoView(ingreso: .init(
            nombre: viewModel.note,
            importe: viewModel.amount > 0 ? viewModel.amount : nil,
            divisa: viewModel.amountCurrencyCode,
            fecha: viewModel.transactionDate
        )) { gasto in
            // Sin teclado de vuelta: taparía cómo queda tu parte.
            keyboardBarReturnField = nil
            viewModel.elegirGasto(gasto)
        }
    }

    private func afterSubcategorySelector() {
        guard opensExpensePickerAfterSelector else {
            returnToKeyboardBarField()
            return
        }
        opensExpensePickerAfterSelector = false
        showsExpensePicker = true
    }

    /// El tamaño del monto: el de siempre y, con texto de accesibilidad, el que cabe (con CHF a AccessibilityXL «1,249.50»
    /// medía más que la pantalla del iPhone 17 Pro). Primero baja un poco para seguir junto a la cápsula; si haría falta
    /// más, la cápsula se apila y el monto cabe solo en la fila (`AmountCapsuleRowFit`). A tamaño normal, el de siempre.
    private var fittedAmountFontSize: CGFloat {
        let preferred = amountFontSize
        guard dynamicTypeSize.isAccessibilitySize, amountRowWidth > 0 else { return preferred }
        let text = viewModel.amountString.isEmpty ? "0.00" : viewModel.amountString
        let reference: CGFloat = 100
        let base = UIFont.systemFont(ofSize: reference, weight: .bold)
        let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: reference) } ?? base
        let widthPerPoint = (text as NSString).size(withAttributes: [.font: font]).width / reference
        return AmountCapsuleRowFit.fontSize(
            preferred: preferred, widthPerPoint: widthPerPoint, rowWidth: amountRowWidth,
            capsuleWidth: amountCapsuleWidth, spacing: DS.Spacing.sm, margin: DS.Spacing.lg)
    }

    /// Dynamic font size for amount based on length (scales with Dynamic Type via baseAmountSize)
    private var amountFontSize: CGFloat {
        let length = viewModel.amountString.count
        let ratio: CGFloat
        switch length {
        case 0...7: ratio = 1.0       // 64pt base
        case 8...9: ratio = 54.0 / 64.0
        case 10...11: ratio = 46.0 / 64.0
        case 12...13: ratio = 38.0 / 64.0
        default: ratio = 32.0 / 64.0
        }
        return baseAmountSize * ratio
    }

    /// La cápsula «S/ ▾» y el monto en una línea de base y, en otra moneda, el estimado «≈ S/ 91.50» pequeño a su
    /// derecha; si no cabe a lo ancho (texto grande, un monto de muchas cifras), baja bajo el monto (ajuste 5, B1).
    private var amountDisplay: some View {
        AmountWithEstimateLayout(spacing: DS.Spacing.sm) {
            amountDisplayRow
                .coachMarkAnchor(NewRecordTutorialGuide.amountAnchor)
            if viewModel.showsForeignEquivalence, viewModel.exchangeRate != 1.0 {
                foreignEstimate
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { amountRowWidth = $0 }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private var amountDisplayRow: some View {
        // La cápsula centrada en vertical con el monto: por la línea de base quedaba muy abajo (Jürgen, 25-nov-2026).
        // Con texto de accesibilidad, si no caben a lo ancho, la cápsula sube encima del monto (`AmountCapsuleRowLayout`).
        AmountCapsuleRowLayout(
            spacing: DS.Spacing.sm,
            stacksWhenTight: dynamicTypeSize.isAccessibilitySize,
            maxWidth: amountRowWidth > 0 ? amountRowWidth : nil
        ) {
            AmountCurrencyCapsule(
                label: currencySymbol ?? displayCurrencyCode,
                options: currencyCapsuleOptions,
                current: displayCurrencyCode,
                onChoose: chooseAmountCurrency
            )
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { amountCapsuleWidth = $0 }

            // «0.00» gris de ejemplo, no un monto escrito; al escribir toma el color del tipo (L2-16).
            TextField(
                "", text: $viewModel.amountString, selection: $amountSelection.onlyWhenRequested,
                prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary)
            )
                .font(.system(size: fittedAmountFontSize, weight: .bold, design: .rounded))
                .foregroundStyle(viewModel.amountColor)
                .multilineTextAlignment(.center)
                .amountKeyboard()
                .focused($isAmountFieldFocused)
                .accessibilityIdentifier("new_transaction_amount")
                .fixedSize(horizontal: true, vertical: false)  // Dynamic width based on content
                .selectsAmountOnRequest(
                    $favoriteAmountSelectionRequest, isActive: !viewModel.needsExchangeRate,
                    select: focusAndSelectAmount)
                .onChange(of: isAmountFieldFocused) { _, isFocused in
                    // When field gets focus and value is just "0" or "0.00", clear it
                    if isFocused
                        && (viewModel.amountString == "0" || viewModel.amountString == "0.00" || viewModel.amountString == "0,00")
                    {
                        viewModel.amountString = ""
                    }
                    // When field loses focus
                    if !isFocused {
                        amountSelection = nil
                        if viewModel.amountString.isEmpty || viewModel.amount == 0 {
                            viewModel.amountString = ""
                        } else {
                            viewModel.amountString = AmountInputHelper.formatWithGrouping(viewModel.amount)
                        }
                    }
                }
                .onChange(of: viewModel.amountString) { _, newValue in
                    // Filter to only allow digits and one decimal separator
                    reformatAmountKeepingCaret(newValue)
                    // Mark split as stale only on manual edits
                    if isAmountFieldFocused && viewModel.hasSplitData {
                        viewModel.isSplitStale = true
                    }
                }
        }
        .animation(.easeInOut(duration: DS.Animation.fast), value: viewModel.transactionType)
    }

    /// Solo dígitos y un separador decimal, con los de miles puestos. Con la coma de miles el cursor quedaba un espacio
    /// atrás (Jürgen, 28-nov-2026): se recoloca con lo mismo detrás que tenía antes de reformatear. Va por la pieza
    /// común, que lee el cursor con guarda: un índice del texto de antes, más largo, cerraba la app. El cursor lo pone
    /// ella en el campo: pasarlo por `amountSelection` hacía perder teclas (`onlyWhenRequested`, card YAL-483).
    private func reformatAmountKeepingCaret(_ newValue: String) {
        guard let reformatted = AmountInputHelper.reformatKeepingCaret(newValue, selection: amountSelection) else { return }
        viewModel.amountString = reformatted.text
    }

    /// La divisa del monto, siempre (L2-16): la de la cuenta, o la principal si aún no hay. Símbolo o código según la
    /// preferencia de formato de moneda. Antes, sin cuenta no había símbolo.
    private var displayCurrencyCode: String {
        viewModel.effectiveAccount != nil ? viewModel.amountCurrencyCode : appPreferences.defaultCurrencyCode.rawValue
    }

    private var currencySymbol: String? {
        appPreferences.currencyIdentifier(for: displayCurrencyCode)
    }

    // MARK: - M1 · El cambio de moneda del importe, con palabras (mejoras necesarias 2.3)

    /// La moneda del importe que se ve y el número escrito: lo que mira el aviso para saber si una cifra cambió de moneda.
    private var amountCurrencySnapshot: AmountCurrencySnapshot {
        AmountCurrencySnapshot(currencyCode: displayCurrencyCode, amount: viewModel.amount)
    }

    private func amountCurrencyChanged(from old: AmountCurrencySnapshot, to new: AmountCurrencySnapshot) {
        let next = AmountCurrencyNoticeLogic.notice(
            from: old, to: new, current: amountCurrencyNotice,
            accountName: viewModel.selectedAccount?.name, isTransfer: viewModel.isTransfer)
        guard next != amountCurrencyNotice else { return }
        amountCurrencyNotice = next
        // VoiceOver no ve cambiar el símbolo: se le dice, como al resto.
        if let next, old.currencyCode.uppercased() != new.currencyCode.uppercased() {
            AccessibilityNotification.Announcement(AmountCurrencyNoticeLogic.text(for: next)).post()
        }
    }

    /// Un importe con la divisa del formulario y la preferencia de símbolo o código.
    private func formattedAmount(_ value: Double) -> String {
        appPreferences.currency(value, currencyCode: displayCurrencyCode, forceFullPrecision: true)
    }

    /// Las monedas de la cápsula: en una transferencia la moneda la fijan sus dos cuentas, y en un gasto de grupo (Caso A)
    /// la del grupo: ahí la cápsula no abre nada.
    /// También sin cuenta elegida (Jürgen, 23-nov-2026): el selector de cuenta enseña solo las de la moneda del monto, y la
    /// cápsula es la forma de pasar a otra. Elegir una moneda pone la primera cuenta en ella.
    private var currencyCapsuleOptions: [AmountCurrencyOption] {
        guard !viewModel.isTransfer, !isBridgedReadOnly else { return [] }
        return viewModel.amountCurrencyOptions
    }

    private func chooseAmountCurrency(_ code: String) {
        DS.Haptic.selection()
        viewModel.chooseAmountCurrency(code)
    }

    /// «≈ S/ 44.38», pequeño junto al monto (ajuste 5). Usa la divisa del IMPORTE (`amountCurrencyCode`), no la de la
    /// cuenta: 50 USD en una cuenta en soles siguen siendo dólares.
    private var foreignEstimate: some View {
        let preferred = appPreferences.defaultCurrencyCode.rawValue
        let converted = viewModel.amount * viewModel.exchangeRate
        return Text("≈ \(appPreferences.currency(converted, currencyCode: preferred, forceFullPrecision: true))")
            .font(DS.Typography.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .contentTransition(.numericText(value: converted))
            // Sin la animación detrás, `numericText` no rueda (card C2).
            .animation(reduceMotion ? nil : DS.Animation.number, value: converted)
            .accessibilityIdentifier("new_transaction_equivalence")
    }

    /// La cápsula «Tipo de cambio de hoy: 1 US$ = S/ 3.55 ✎» (L2-11), en una sola fila bajo el monto (ajuste 5).
    private var foreignRateCapsule: some View {
        ExchangeRateCapsule(
            caption: ExchangeRateCaptionLogic.caption(for: viewModel.transactionDate),
            captionInside: true,
            fromCurrency: viewModel.amountCurrencyCode,
            toCurrency: appPreferences.defaultCurrencyCode.rawValue,
            rate: viewModel.exchangeRate
        ) { newRate in
            viewModel.setManualForeignRate(newRate)
        }
    }

    // MARK: - Compartido (2.3; botón estándar desde el 29-nov-2026)

    /// Cómo va el botón «Compartido»: en un registro guardado, las reglas de convertir de siempre
    /// (`PersonalToGroupConversionLogic`); en uno nuevo, un gasto con algún grupo o persona, apagado con «Mi parte».
    private var sharedButtonState: AccesoCompartidoLogic.EstadoBoton {
        guard !isBridgedReadOnly else { return .oculto }
        if isEditingSavedRecord {
            return AccesoCompartidoLogic.estadoEditar(
                veredicto: groupConversionVerdict, esGasto: viewModel.transactionType == .expense,
                hayDestinos: !groupConversionGroups.isEmpty, haySinGuardar: hasUnsavedInput)
        }
        return AccesoCompartidoLogic.estadoNuevoRegistro(
            esGasto: viewModel.transactionType == .expense, esTransferencia: viewModel.isTransfer,
            hayDestinos: !groupConversionGroups.isEmpty, usaMiParte: viewModel.hasSplitData)
    }

    /// El botón «Compartido», arriba de la descripción (reemplaza al enlace «Convertir a gasto compartido», que iba bajo
    /// las acciones). Conserva los identificadores de antes: el de editar y su motivo.
    @ViewBuilder
    private var sharedButton: some View {
        let state = sharedButtonState
        if state != .oculto {
            CompartidoBoton(apagado: state != .activo) {
                openSharedSheet()
            }
            .accessibilityIdentifier(isEditingSavedRecord ? "new_transaction_convert_to_group" : "new_transaction_shared_button")
        }
    }

    // MARK: - Cuotas (3B, 11-dic-2026)

    /// «Yo» y, con un gasto de tarjeta de crédito, el chip de cuotas a su derecha.
    @ViewBuilder
    private var sharedAndInstallmentsRow: some View {
        if showsInstallmentsChip {
            CompartidoYCuotasRow {
                sharedButton
            } cuotas: {
                CuotasChip(cuotas: cuotasElegidas?.cuotas ?? 1, action: openInstallments)
                    .accessibilityIdentifier("new_transaction_installments_chip")
            }
        } else {
            sharedButton
        }
    }

    /// Gasto de tarjeta de crédito, sin «Mi parte» y que no sea un ajuste de saldo (un registro de grupo es de solo
    /// lectura aquí). Elegir un grupo en «Yo» lleva a otro formulario, así que aquí nunca hay compartido elegido.
    private var showsInstallmentsChip: Bool {
        guard !isBridgedReadOnly else { return false }
        let isAdjustment = isEditingSavedRecord && readableTransactionToEdit?.balanceAdjustmentType != nil
        return CuotasChipLogic.muestraChip(
            esGasto: viewModel.transactionType == .expense, esTransferencia: viewModel.isTransfer,
            esTarjeta: CompraEnCuotasService.esTarjeta(viewModel.selectedAccount), tieneCompartido: false,
            usaMiParte: viewModel.hasSplitData, esAjusteDeSaldo: isAdjustment)
    }

    /// El formulario de cuotas entero, antes de guardar: lo elegido vuelve al chip y se guarda con el gasto.
    private func openInstallments() {
        dismissKeyboard()
        let editing = viewModel.editingTransaction.flatMap { $0.isDeleted ? nil : $0 }
        cuotasPrevia = CompraEnCuotasEditorView.CuotasPrevia(
            monto: viewModel.amount,
            moneda: viewModel.amountCurrencyCode,
            fechaCompra: viewModel.transactionDate,
            tarjeta: viewModel.selectedAccount,
            yaGuardada: editing != nil,
            tieneCuotas: editing?.installmentCount != nil,
            elegidas: cuotasElegidas
        ) { elegidas in
            cuotasElegidas = elegidas
        }
    }

    /// Una cuenta que no es de crédito no lleva cuotas: el chip vuelve a 1 y lo dice.
    private func accountChangedForInstallments() {
        let result = CuotasChipLogic.alCambiarCuenta(
            cuotasElegidas, nuevaEsTarjeta: CompraEnCuotasService.esTarjeta(viewModel.selectedAccount))
        cuotasElegidas = result.elegidas
        if result.avisa { showToast(CuotasChipText.soloCredito) }
    }

    /// Por qué el botón va apagado, bajo las acciones (donde iba el enlace).
    @ViewBuilder
    private var groupConversionEntry: some View {
        if case .apagado(let motivo) = sharedButtonState {
            Text(sharedDisabledReason(motivo))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.sm)
                .accessibilityIdentifier("new_transaction_convert_to_group_hint")
        }
    }

    private func sharedDisabledReason(_ motivo: AccesoCompartidoLogic.Motivo) -> String {
        switch motivo {
        case .sinGuardar: L10n.Groups.Convert.saveFirstHint
        case .miParte: isEditingSavedRecord ? L10n.Groups.Convert.personalSplitHint : L10n.AccesoCompartido.miParteNuevo
        }
    }

    /// Una vez al abrir: dónde se puede apuntar el gasto y, en un registro guardado, si se puede pasar a un grupo. Un
    /// fallo al leer los grupos no ofrece nada.
    private func resolveGroupConversion() {
        loadSharedTargets()
        guard isEditingSavedRecord, let tx = readableTransactionToEdit else {
            groupConversionVerdict = .notOffered
            return
        }
        groupConversionVerdict = GroupExpenseService.conversionVerdict(for: tx)
    }

    private func loadSharedTargets() {
        do {
            groupConversionGroups = try GroupService.shared.eligibleGroupsForExpense(context: modelContext)
        } catch {
            #if DEBUG
            print("NewTransactionView: Error: fetching groups for the shared button: \(error)")
            #endif
            groupConversionGroups = []
        }
    }

    /// Los grupos se vuelven a leer al tocar: con el editor abierto te pudieron sacar de uno, y su fila ya no existe.
    private func openSharedSheet() {
        if isEditingSavedRecord {
            guard let tx = readableTransactionToEdit,
                  GroupExpenseService.conversionVerdict(for: tx) == .eligible else { return }
        }
        loadSharedTargets()
        guard !groupConversionGroups.isEmpty else { return }
        dismissKeyboard()
        showsSharedSheet = true
    }

    /// Lo elegido en la hoja, ya cerrada. Un registro guardado sigue la conversión de siempre con ese grupo; uno nuevo
    /// pasa al formulario compartido con lo escrito.
    private func sharedTargetPicked(_ group: SplitGroup) {
        if isEditingSavedRecord {
            guard let tx = readableTransactionToEdit,
                  GroupExpenseService.conversionVerdict(for: tx) == .eligible else { return }
            groupConversionRequest = PersonalToGroupConversionRequest(transaction: tx, groups: [group])
        } else {
            newRecordSharedRequest = NuevoRegistroACompartidoRequest(
                group: group,
                amount: viewModel.amount,
                currencyCode: viewModel.amountCurrencyCode,
                note: viewModel.note,
                date: viewModel.transactionDate,
                account: viewModel.selectedAccount,
                subcategory: viewModel.selectedSubcategory
            )
        }
    }

    /// «Crear grupo» (opción A de Jürgen, 29-nov-2026): el formulario se cierra y Compartido abre crear grupo; lo escrito
    /// en un registro nuevo no viaja, y un registro guardado queda como estaba.
    private func createGroupFromSharedSheet() {
        AccesoCompartidoCrearGrupo.pedir(navigation: navigation, cerrando: { dismiss() })
    }

    /// Al cerrar la revisión: si se pasó, el editor se cierra (el registro ya es del grupo) y sale el aviso con «Ver»;
    /// si se canceló, el editor sigue igual y el registro no cambió. «Ver» va por el router, como el «Abrir grupo» del
    /// aviso de un registro de grupo (`handleBridgedCTA`): el editor puede venir de otra hoja (la Bandeja, el flujo de
    /// caja), y cambiar de pestaña por debajo de ella no se vería.
    private func afterGroupConversion(_ group: SplitGroup?) {
        // Sin háptico aquí: la revisión ya vibró al guardar (`GroupExpenseFormView.handleSave`).
        guard let group else { return }
        let zoneID = group.cloudKitZoneID
        let name = group.name
        dismiss()
        DraftDiscardUndoNotice.show(
            message: L10n.Groups.Convert.done(name),
            systemImage: "person.2",
            undoTitle: L10n.Inbox.movedToGroupView,
            noticeIdentifier: "record_converted_to_group_notice",
            undoIdentifier: "record_converted_to_group_view"
        ) {
            RouterEntryGate.shared.submit(.navigate(.groupDetail(groupID: zoneID)))
        }
    }

    // MARK: - Sheet Content (extracted to help type-checker)

    private var favoriteSheetContent: some View {
        SaveAsFavoriteSheet(
            transactionType: viewModel.transactionType,
            amount: viewModel.amount,
            note: viewModel.note,
            // De una transferencia, origen y destino (UX 2.2 · L2-14).
            account: viewModel.isTransfer ? viewModel.sourceAccount : viewModel.selectedAccount,
            destinationAccount: viewModel.isTransfer ? viewModel.destinationAccount : nil,
            subcategory: viewModel.selectedSubcategory,
            tags: viewModel.selectedTags,
            needOverride: viewModel.selectedNeed,
            // La divisa del importe, la que enseña la pantalla, no la de la cuenta (card 4k2q): sin convertir.
            currencyCode: viewModel.amountCurrencyCode,
            onSaved: { message in
                showToast(message)
            }
        )
    }

    /// La hoja corta «Hacer recurrente» (L2-15), desde «···» o desde la pantalla de éxito.
    private var recurringQuickSheetContent: some View {
        RecurringQuickSheet(
            record: recurringFormRecord,
            onPick: { recurrence in
                pendingRecurrence = recurrence
                showRecurringQuickSheet = false
            },
            onMoreOptions: {
                opensFullRecurringEditor = true
                showRecurringQuickSheet = false
            }
        )
    }

    /// «Favorito» desde la pantalla de éxito: al guardarlo, el botón pasa a «En favoritos».
    private var successFavoriteSheetContent: some View {
        SaveAsFavoriteSheet(
            transactionType: viewModel.transactionType,
            amount: viewModel.amount,
            note: viewModel.note,
            account: viewModel.isTransfer ? viewModel.sourceAccount : viewModel.selectedAccount,
            destinationAccount: viewModel.isTransfer ? viewModel.destinationAccount : nil,
            subcategory: viewModel.selectedSubcategory,
            tags: viewModel.selectedTags,
            needOverride: viewModel.selectedNeed,
            currencyCode: viewModel.amountCurrencyCode,
            onSaved: { _ in successFavorited = true }
        )
    }

    /// Lo que el formulario tiene del registro, para «Hacer recurrente»: la hoja corta lo resume y sus dos salidas lo
    /// copian entero (`RecurringFromRecordService.FormRecord`).
    private var recurringFormRecord: RecurringFromRecordService.FormRecord {
        RecurringFromRecordService.FormRecord(
            transactionType: viewModel.transactionType,
            amount: viewModel.amount,
            currencyCode: viewModel.amountCurrencyCode,
            note: viewModel.note,
            account: viewModel.selectedAccount,
            subcategory: viewModel.selectedSubcategory,
            tags: viewModel.selectedTags,
            need: viewModel.selectedNeed,
            date: viewModel.transactionDate)
    }

    private var recurringSheetContent: some View {
        ScheduledPaymentEditorView(
            payment: nil,
            // Todo lo del registro, de la misma fuente que la opción rápida (23-nov).
            prefill: RecurringFromRecordService.moreOptionsPrefill(from: recurringFormRecord),
            onSaved: { paymentID in
                handleRecurringSaved(paymentID: paymentID, fromFullEditor: true)
            },
            // El éxito lo vibra este formulario al cerrarse la hoja (`closeAfterRecurringEditor`): pantalla o aviso.
            hostVibratesOnSave: true
        )
    }

    private var splitCalculatorSheetContent: some View {
        SplitCalculatorSheet(
            // Con moneda siempre: la de la cuenta o la principal (L2-17).
            currencyCode: displayCurrencyCode,
            fieldState: splitFieldState,
            onUseSplit: { amount, splitType, totalAmount, myValue, divisor in
                viewModel.applySplitResult(
                    amount: amount,
                    splitType: splitType,
                    totalAmount: totalAmount,
                    myValue: myValue,
                    divisor: divisor
                )
            },
            onDismiss: {
                viewModel.showSplitCalculator = false
            }
        )
        .onAppear {
            // Prefill from existing split data if editing
            if let total = viewModel.splitTotalAmount,
               let type = viewModel.splitType,
               let myValue = viewModel.splitMyValue {
                splitFieldState.prefill(
                    totalAmount: total,
                    splitType: type,
                    myValue: myValue,
                    divisor: viewModel.splitDivisor
                )
            } else if !viewModel.hasSplitData {
                // Prefill total from current amount for new splits
                splitFieldState.prefillTotal(viewModel.amount)
                // «Iguales» la primera vez y, después, el último modo usado (L2-12). Antes abría en «Porcentaje».
                let type = SplitSummaryLogic.initialType(lastUsedRaw: UserDefaults.standard.string(forKey: "lastSplitType"))
                splitFieldState.splitType = type
                if type == .percentage {
                    let lastPct = UserDefaults.standard.double(forKey: "lastSplitPercentage")
                    if lastPct > 0 {
                        splitFieldState.percentageText = lastPct == lastPct.rounded()
                            ? String(Int(lastPct))
                            : String(format: "%.1f", lastPct)
                    }
                }
            }
        }
    }

    // MARK: - Bottom Chips

    /// La fila de abajo de la hoja B1, SIEMPRE en una línea (ajuste 1 de Jürgen): Hoy · Cuenta · # (en una
    /// transferencia, Origen · Destino). Si no cabe, encoge y trunca el nombre de la cuenta; «Hoy» y «#2» conservan su
    /// ancho (`OneLineChipRow`). El disabled es granular según `BridgedEditPolicy`: la cuenta, editable solo en Caso A
    /// real; las etiquetas, también en Caso B clasificable; la fecha, nunca en lo que viene de un grupo.
    private var bottomChips: some View {
        OneLineChipRow(spacing: DS.Spacing.sm) {
            if viewModel.isTransfer {
                RecordValueChip(
                    icon: "arrow.up.circle",
                    iconColor: Color.hotPink,
                    text: viewModel.sourceAccount?.name ?? L10n.Transaction.origin,
                    isSet: viewModel.sourceAccount != nil,
                    isMissing: viewModel.marksMissing(.sourceAccount)
                ) {
                    leaveKeyboardForSelector()
                    viewModel.showSourceAccountSelector = true
                }
                .accessibilityIdentifier("new_transaction_source_chip")
                .shrinksInChipRow()

                RecordValueChip(
                    icon: "arrow.down.circle",
                    iconColor: Color.electricIndigo,
                    text: viewModel.destinationAccount?.name ?? L10n.Transaction.destination,
                    isSet: viewModel.destinationAccount != nil,
                    isMissing: viewModel.marksMissing(.destinationAccount)
                ) {
                    leaveKeyboardForSelector()
                    viewModel.showDestinationAccountSelector = true
                }
                .accessibilityIdentifier("new_transaction_destination_chip")
                .shrinksInChipRow()
            } else {
                // Hoy siempre primero (ajuste 3), como valor ya puesto.
                RecordDateValueChip(text: dateChipText) {
                    leaveKeyboardForSelector()
                    viewModel.showDatePicker = true
                }
                .accessibilityIdentifier("new_transaction_date_chip")
                .disabled(isBridgedReadOnly)
                .opacity(isBridgedReadOnly ? 0.5 : 1.0)

                // Una tarjeta con varias monedas dice la tarjeta; su línea la elige la cápsula de moneda (B1).
                let cardMembers = canEditBridgedAccount && !isBridgedCasoA
                    ? viewModel.cardMembers(of: viewModel.selectedAccount) : []
                RecordValueChip(
                    icon: "creditcard",
                    iconColor: viewModel.selectedAccount.map { Color(hex: $0.colorHex) },
                    text: cardMembers.first?.name ?? viewModel.selectedAccount?.name ?? L10n.Transaction.account,
                    isSet: viewModel.selectedAccount != nil,
                    isMissing: viewModel.marksMissing(.account)
                ) {
                    leaveKeyboardForSelector()
                    viewModel.showAccountSelector = true
                }
                .accessibilityIdentifier("new_transaction_account_chip")
                .coachMarkAnchor(NewRecordTutorialGuide.accountAnchor)
                .disabled(!canEditBridgedAccount)
                .opacity(canEditBridgedAccount ? 1.0 : 0.5)
                .shrinksInChipRow()

                // «#» con su número (B1): las pastillas con ✕ viven en la hoja de etiquetas.
                TagCountChip(tags: viewModel.selectedTags) {
                    leaveKeyboardForSelector()
                    viewModel.showTagSelector = true
                }
                .accessibilityIdentifier("new_transaction_tags_chip")
                .disabled(!canEditBridgedSubcategoryAndTags)
                .opacity(canEditBridgedSubcategoryAndTags ? 1.0 : 0.5)
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale.current
        f.setLocalizedDateFormatFromTemplate("dMMM")
        return f
    }()

    private var dateChipText: String {
        if Calendar.current.isDateInToday(viewModel.transactionDate) {
            return L10n.Date.today
        } else if Calendar.current.isDateInYesterday(viewModel.transactionDate) {
            return L10n.Date.yesterday
        } else {
            return Self.shortDateFormatter.string(from: viewModel.transactionDate)
        }
    }

    private var transferAccountsText: String {
        if let source = viewModel.sourceAccount, let dest = viewModel.destinationAccount {
            return "\(source.name) → \(dest.name)"
        } else if let source = viewModel.sourceAccount {
            return "\(source.name) → ?"
        } else {
            return L10n.Panel.accounts
        }
    }

    /// Text for the tags chip - comma-separated list of tag names
    private var tagsChipText: String {
        if viewModel.selectedTags.isEmpty {
            return L10n.Transaction.tags
        } else {
            return viewModel.selectedTags.map { $0.name }.joined(separator: ", ")
        }
    }

    /// Color for the subcategory chip - uses the category's color when selected
    private var subcategoryChipColor: Color? {
        guard let subcategory = viewModel.selectedSubcategory else {
            return nil
        }
        // Use subcategory color if it has one, otherwise use category color
        let colorHex = subcategory.colorHex ?? subcategory.safeCategory.colorHex
        return Color(hex: colorHex)
    }

    // MARK: - Transfer Amount Display

    private var transferAmountDisplay: some View {
        TransferAmountInputView(viewModel: viewModel, favoriteAmountSelectionRequest: $favoriteAmountSelectionRequest)
    }

    // MARK: - Autocomplete

    /// Current autocomplete suggestions based on mention state
    private var autocompleteSuggestions: [AutocompleteSuggestion] {
        guard let mentionState = currentMentionState else { return [] }

        switch mentionState.type {
        case .tag:
            return AutocompleteHelper.getTagSuggestions(
                query: mentionState.query,
                allTags: viewModel.tags,
                recentTransactions: viewModel.transactions
            )
        case .subcategory:
            return AutocompleteHelper.getSubcategorySuggestions(
                query: mentionState.query,
                allSubcategories: viewModel.subcategories,
                recentTransactions: viewModel.transactions,
                transactionType: viewModel.transactionType
            )
        case .account:
            return AutocompleteHelper.getAccountSuggestions(
                query: mentionState.query,
                allAccounts: viewModel.accounts,
                recentTransactions: viewModel.transactions
            )
        }
    }

    /// Binding to control popover visibility
    private var showAutocompletePopover: Binding<Bool> {
        Binding(
            get: { currentMentionState != nil },
            set: { if !$0 { currentMentionState = nil } }
        )
    }

    /// Content for the autocomplete popover - clean list style (max 5 items)
    private var autocompletePopoverContent: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            if autocompleteSuggestions.isEmpty {
                Label(L10n.Search.noResults, systemImage: "tag")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.sm)
            } else {
                ForEach(Array(autocompleteSuggestions.prefix(5))) { suggestion in
                    Button {
                        handleAutocompleteSuggestion(suggestion)
                    } label: {
                        HStack(spacing: DS.Spacing.sm) {
                            Circle()
                                .fill(Color(hex: suggestion.colorHex))
                                .frame(width: 10, height: 10)

                            Text(suggestion.name)
                                .font(DS.Typography.subheadline)
                                .foregroundStyle(.primary)

                            Spacer()
                        }
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Spacing.sm)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, DS.Spacing.sm)
        .frame(minWidth: 200, idealWidth: 240)
        .background(.thCard)
    }

    /// Title for current mention type
    private var mentionTypeTitle: String {
        guard let mentionState = currentMentionState else { return "" }
        switch mentionState.type {
        case .tag: return L10n.Transaction.tags
        case .subcategory: return L10n.Widget.subcategories
        case .account: return L10n.Panel.accounts
        }
    }

    /// Handle selection of an autocomplete suggestion
    private func handleAutocompleteSuggestion(_ suggestion: AutocompleteSuggestion) {
        guard let mentionState = currentMentionState else { return }

        // Remove the trigger and query from the note
        let triggerIndex = mentionState.triggerIndex
        var newNote = viewModel.note
        newNote.removeSubrange(triggerIndex...)

        // If there's content before, add a space
        if !newNote.isEmpty && !newNote.hasSuffix(" ") {
            newNote += " "
        }

        viewModel.note = newNote
        currentMentionState = nil
        // Usó un atajo: la pista ya no hace falta (L2-8).
        DescriptionShortcutHintLogic.markShortcutUsed()
        descriptionHint = nil

        // Apply the selection based on type
        switch suggestion.type {
        case .tag:
            if let tag = suggestion.tag {
                if !viewModel.selectedTags.contains(where: {
                    $0.persistentModelID == tag.persistentModelID
                }) {
                    viewModel.selectedTags.append(tag)
                }
            }
        case .subcategory:
            if let subcategory = suggestion.subcategory {
                viewModel.selectedSubcategory = subcategory
            }
        case .account:
            if let account = suggestion.account {
                if viewModel.isTransfer {
                    if viewModel.sourceAccount == nil {
                        viewModel.sourceAccount = account
                    } else {
                        viewModel.destinationAccount = account
                    }
                } else {
                    viewModel.selectedAccount = account
                }
            }
        }
    }

    // MARK: - Saved Toast

    /// Aviso breve («Guardado como favorito», «Completa monto, cuenta y categoría primero»). Va colgado
    /// ENCIMA de «Guardar» y con fondo opaco: hasta 2.2 iba en la base de la pantalla con un fondo al 20 %
    /// y caía justo sobre el botón, así que su texto y el de «Guardar» se pisaban y no se leía ninguno.
    /// Auditoría UX 2.2, lote 2, B5.
    @ViewBuilder
    private var savedToast: some View {
        if showSavedToast {
            Text(savedToastMessage)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.sm)
                .background(.thickMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.25), radius: 8, y: 2)
                // Marco de alto cero anclado abajo: el aviso crece HACIA ARRIBA desde el borde superior del
                // botón. Un `alignmentGuide` dentro del `overlay` no se aplicaba (medido en el simulador).
                .frame(height: 0, alignment: .bottom)
                .offset(y: -DS.Spacing.sm)
                .transition(.opacity)
        }
    }

    // MARK: - Register Button

    /// La línea de lo que falta (L2-2) y, lado a lado, «Agregar otro» y «Guardar S/ 45.50» (B1). Nunca uno debajo del
    /// otro: si no caben, «Agregar otro» queda como «+» con su etiqueta.
    private var saveArea: some View {
        VStack(spacing: DS.Spacing.none) {
            if !missingLineGoesInForm { saveBlockedLine }

            // Habilitado si algún campo personal es editable (Caso A y Caso B clasificable). Solo toca campos personales
            // en SwiftData, no invoca service del grupo.
            saveButtonsRow
                .padding(.horizontal, DS.Spacing.xl)
                .padding(.bottom, DS.Spacing.xxl)
        }
    }

    /// Poco alto y texto de accesibilidad: la línea de lo que falta va al final del formulario (`NewTransactionFormLayout`).
    private var missingLineGoesInForm: Bool {
        NewTransactionFormLayout.missingLineGoesInForm(
            isCompactHeight: isCompactHeight, isAccessibilityText: dynamicTypeSize.isAccessibilitySize)
    }

    /// «Agregar otro» solo en un registro nuevo: al editar se guarda lo que hay, y lo que viene de un grupo tampoco lo
    /// ofrece.
    private var offersAddAnother: Bool {
        transactionToEdit == nil && viewModel.editingTransaction == nil && !isBridgedReadOnly && onTutorialSaved == nil
    }

    private var saveButtonsRow: some View {
        ViewThatFits(in: .horizontal) {
            saveButtons(addAnotherShowsTitle: true)
            saveButtons(addAnotherShowsTitle: false)
        }
        .overlay(alignment: .top) { savedToast }
    }

    private func saveButtons(addAnotherShowsTitle: Bool) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            if offersAddAnother {
                addAnotherButton(showsTitle: addAnotherShowsTitle)
            }
            registerButton
                .disabled(!canSaveBridged)
                .opacity(canSaveBridged ? 1.0 : 0.5)
        }
    }

    /// «Agregar otro»: guarda, vibra, avisa «Gasto guardado» y deja la hoja vacía con el mismo tipo, cuenta, moneda y
    /// fecha. No pasa por la pantalla de éxito (B1).
    private func addAnotherButton(showsTitle: Bool) -> some View {
        let isDisabled = !viewModel.canSave || viewModel.isSaving
        return Button {
            saveTransaction(addAnother: true)
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "plus")
                    .font(DS.Typography.label)
                    .accessibilityHidden(true)
                if showsTitle {
                    Text(NuevoRegistroB1Text.string("addAnother"))
                        .font(DS.Typography.label)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(isDisabled ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
            .padding(.horizontal, DS.Spacing.lg)
            .frame(minWidth: 50, minHeight: 50)
            .background(Capsule().fill(.thCard))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(NuevoRegistroB1Text.string("addAnother"))
        .accessibilityIdentifier("new_transaction_add_another")
    }

    /// «Guardar S/ 45.50»: con el monto y su moneda (B1). Sin monto, «Guardar» a secas; con texto grande, también.
    /// El número va con la regla del campo del monto (`MontoDelBotonGuardar`), no con la del idioma: en español
    /// «1049.50» salía sin separador junto a un campo que decía «1,049.50» (pulido de la build 14).
    private var registerButtonTitle: String {
        guard viewModel.amount > 0, !dynamicTypeSize.isAccessibilitySize else { return L10n.Action.save }
        let importe = MontoDelBotonGuardar.importe(
            viewModel.amount, identificador: appPreferences.currencyIdentifier(for: displayCurrencyCode))
        return String(format: NuevoRegistroB1Text.string("save.withAmount"), importe)
    }

    /// Apagado en gris; completo, relleno del acento con el blanco encima ≥ 4,5:1 (L2-20), y crece un instante al quedar
    /// completo (L2-21, `celebrateCompleteIfNeeded`). Sin brillo.
    private var registerButton: some View {
        YalaPrimaryButton(
            registerButtonTitle,
            icon: "checkmark.circle.fill",
            isDisabled: !viewModel.canSave || viewModel.isSaving,
            isLoading: viewModel.isSaving,
            disabledHint: !viewModel.canSave ? L10n.Accessibility.completeFormHint : nil,
            enabledFill: Color.selectedFill(theme.accent),
            keepsDisabledToneInBar: true
        ) {
            saveTransaction()
        }
        .accessibilityIdentifier("new_transaction_save")
        .coachMarkAnchor(NewRecordTutorialGuide.saveAnchor)
        .scaleEffect(saveButtonPulse ? 1.03 : 1)
        .dsAnimation(.easeInOut(duration: 0.2), value: viewModel.canSave, reduceMotion: reduceMotion)
    }

    // MARK: - Barra sobre el teclado (B1; antes G1, decisión 20 de la revisión 2.3)

    /// El campo que tenía el teclado cuando se tocó un chip de la barra: al cerrarse su hoja, el teclado vuelve ahí.
    private enum KeyboardBarReturnField {
        case amount, note
    }

    /// Con el teclado abierto, encima de él: la fila Hoy · Cuenta · # (o Origen · Destino) y debajo la pareja «Agregar
    /// otro» y «Guardar» (B1). Sustituye a la fila y a los botones de abajo, que el teclado tapaba. Lo que falta no va en
    /// una línea: lo marcan los chips con el borde de acento (la subcategoría, bajo el monto).
    private var keyboardSaveBar: some View {
        VStack(spacing: DS.Spacing.sm) {
            bottomChips
            saveButtonsRow
                .padding(.horizontal, DS.Spacing.lg)
        }
        .padding(.vertical, DS.Spacing.sm)
        // Para las pruebas: el borde de arriba de la barra es lo que tapa al formulario con el teclado abierto.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("new_transaction_keyboard_bar")
    }

    /// Un chip de la fila abre su hoja: apunta qué campo tenía el teclado (al cerrarla se vuelve a escribir donde se
    /// estaba, maqueta G1, pantalla 3) y lo cierra. Sin teclado no apunta nada.
    private func leaveKeyboardForSelector() {
        noteKeyboardReturnField()
        dismissKeyboard()
    }

    private func noteKeyboardReturnField() {
        if isAmountFieldFocused {
            keyboardBarReturnField = .amount
        } else if isNoteFieldFocused {
            keyboardBarReturnField = .note
        } else {
            keyboardBarReturnField = nil
        }
    }

    /// `onDismiss` de las hojas que abre la barra. Solo si la hoja se abrió desde ella: desde la fila del formulario
    /// el teclado estaba cerrado y así se queda.
    private func returnToKeyboardBarField() {
        guard let field = keyboardBarReturnField else { return }
        keyboardBarReturnField = nil
        switch field {
        case .amount: isAmountFieldFocused = true
        case .note: isNoteFieldFocused = true
        }
    }

    // MARK: - Actions

    /// Dismisses keyboard by clearing focus states
    private func dismissKeyboard() {
        isNoteFieldFocused = false
        isAmountFieldFocused = false
    }

    /// - Parameter addAnother: «Agregar otro» (B1): tras guardar, la hoja queda vacía para el siguiente en vez de cerrar.
    private func saveTransaction(addAnother: Bool = false) {
        // Antes de guardar: después `editingTransaction` ya apunta a lo guardado.
        let wasEdit = viewModel.editingTransaction != nil || viewModel.editingTransferPair != nil
        // Una parte del saldo inicial en cuotas (card YAL-399) es un ajuste de saldo: sin chip, pero sus cuotas se quedan.
        let esParteDelSaldoInicial = viewModel.editingTransaction.map(SaldoInicialEnCuotasService.esParte) ?? false
        let installmentsAction: CuotasChipLogic.AccionAlGuardar = esParteDelSaldoInicial ? .nada
            : CuotasChipLogic.accionAlGuardar(
            elegidas: cuotasElegidas, iniciales: wasEdit ? cuotasIniciales : nil, muestraChip: showsInstallmentsChip,
            teniaCuotas: viewModel.editingTransaction?.installmentCount != nil)
        if let saved = viewModel.save(context: modelContext), let first = saved.first {
            // Las cuotas del chip van con el gasto (3B): un solo guardado para la persona.
            if saved.count == 1,
               CompraEnCuotasService.aplicar(installmentsAction, en: first, yaGuardada: wasEdit, context: modelContext) {
                switch installmentsAction {
                case .poner(let elegidas): cuotasIniciales = elegidas
                case .quitar: cuotasIniciales = nil
                case .nada: break
                }
            }
            // Mark setup checklist step 2 with practice cleanup option
            if SetupChecklistManager.shared.stepCompleted[.firstExpense] != true {
                // «¿Era de prueba?» solo si este es el ÚNICO registro: la marca del paso puede
                // seguir sin poner con historial (ver `markFirstCreation`). Mismo criterio que
                // `autoDetect` desde el Panel: lo que apuntó la persona, sin el «Saldo inicial» ni los
                // ajustes (`SetupChecklistManager.countsAsUserRecord`).
                do {
                    let total = try modelContext.fetchCount(SetupChecklistManager.userRecordsDescriptor())
                    SetupChecklistManager.shared.markFirstCreation(
                        .firstExpense,
                        totalOfKind: total,
                        justSaved: saved.count,
                        practiceItem: PracticeCleanupItem(
                            stepID: .firstExpense,
                            itemName: first.note ?? "",
                            persistentID: first.persistentModelID
                        )
                    )
                } catch {
                    #if DEBUG
                    print("NewTransactionView: Error counting transactions: \(error)")
                    #endif
                    // Sin recuento no se sabe si es el primero: no se ofrece borrarlo como prueba.
                    SetupChecklistManager.shared.markCompleted(.firstExpense)
                }
            } else {
                SetupChecklistManager.shared.markCompleted(.firstExpense)
            }

            // Si la NTV se abrió desde un draft del chat, broadcastear el
            // signal para que ChatAssistantViewModel marque el card como
            // `.saved` con el ID de la transacción real.
            if let chatDraft = prefillFromChatDraft, transactionToEdit == nil {
                SessionState.shared.chatDraftSavedSignal = SessionState.ChatDraftSavedSignal(
                    messageID: chatDraft.originMessageID,
                    draftID: chatDraft.originDraftID,
                    transactionID: first.persistentModelID
                )
            }

            // «Aprender a registrar» (Y23-08): el registro de la manera «a mano» entra en la hoja del final.
            if !wasEdit, let onTutorialSaved {
                tutorialGuideActive = false
                onTutorialSaved(saved.map(\.persistentModelID))
            }

            if addAnother && !wasEdit {
                startAnotherAfterSave()
            } else {
                finishSave(wasEdit: wasEdit)
            }
        }
    }

    /// «Agregar otro» (B1): vibra, avisa «Gasto guardado» y deja la hoja vacía con el mismo tipo, cuenta, moneda y fecha,
    /// con el teclado en el monto. Un formulario nuevo de cero, como «Registrar otro»: el guardado deja al de ahora
    /// apuntando al registro guardado.
    private func startAnotherAfterSave() {
        let type = viewModel.transactionType
        let account = viewModel.selectedAccount
        let source = viewModel.sourceAccount
        let destination = viewModel.destinationAccount
        let date = viewModel.transactionDate
        let amountCurrency = viewModel.amountCurrencyCode

        let next = NewTransactionViewModel()
        next.setContext(modelContext)
        cuotasElegidas = nil
        cuotasIniciales = nil
        next.transactionType = type
        if type == .transfer {
            next.sourceAccount = source
            next.destinationAccount = destination
        } else if let account {
            next.selectedAccount = account
            next.currencyCode = account.currencyCode
            next.keepAmountCurrency(amountCurrency, for: account)
        }
        next.transactionDate = date
        viewModel = next
        draft?.adopt(next)
        splitFieldState.reset()
        formBaseline = next.formSnapshot
        chosenFavorite = nil
        draft?.baseline = formBaseline

        DS.Haptic.success()
        showToast(addAnotherToast(for: type))
        Task {
            await next.loadExchangeRate(context: modelContext)
            await next.loadForeignExchangeRate(context: modelContext, keepManual: true)
        }
        isAmountFieldFocused = true
    }

    private func addAnotherToast(for type: TransactionType) -> String {
        switch type {
        case .expense: return NuevoRegistroB1Text.string("saved.toast.expense")
        case .income: return NuevoRegistroB1Text.string("saved.toast.income")
        case .transfer: return NuevoRegistroB1Text.string("saved.toast.transfer")
        }
    }

    /// Alguna hoja de selector está abierta encima del formulario: la guía se esconde mientras tanto.
    /// Lo que señala la guía de foco mientras se ve. En un iPhone SE el formulario no cabe y la barra de «Guardar» tapaba el
    /// chip de «Categoría» justo cuando la guía lo señalaba: el aro caía sobre «Guardar» y la capa de la guía no deja
    /// desplazar a mano (medido el 2026-11-16, iOS 27.2). Con esto el formulario se desplaza hasta lo que se señala.
    private var tutorialGuideScrollTarget: String? {
        let showing = NewRecordTutorialGuide.isShowing(
            isActive: tutorialGuideActive, keyboardVisible: isKeyboardVisible, sheetOpen: isAnySelectorOpen)
        return NewRecordTutorialGuide.scrollTarget(isShowing: showing, index: tutorialGuideIndex)
    }

    private var isAnySelectorOpen: Bool {
        viewModel.showAccountSelector || viewModel.showSubcategorySelector || viewModel.showTagSelector
            || viewModel.showDatePicker || viewModel.showNeedSelector || viewModel.showFavoritesSheet
            || viewModel.showSourceAccountSelector || viewModel.showDestinationAccountSelector
    }

    // MARK: - Tras guardar

    /// Un registro nuevo enseña siempre la pantalla completa «¡Listo!» (decisión de Jürgen del 2026-11-23); una edición
    /// cierra con «Cambios guardados».
    private func finishSave(wasEdit: Bool) {
        switch TransactionSaveFeedbackLogic.feedback(isEdit: wasEdit) {
        case .fullScreen:
            successRecurrence = nil
            showTransactionSuccess()
        case .editedNotice, .recurringNotice:
            DS.Haptic.success()
            dismissKeyboard()
            dismiss()
            SavedRecordNotice.showEdited()
        }
    }

    /// Cierra el formulario y enseña el aviso sobre la pantalla de origen. Si toca pedir el permiso de notificaciones
    /// (el respaldo del tercer registro, o el primer pago planificado), la hoja sale antes sobre el formulario y el
    /// cierre espera a que se conteste: si no, el one-shot se quemaba sin enseñarse.
    private func closeWithSavedNotice(
        message: String,
        recordIDs: [PersistentIdentifier],
        scheduledPaymentID: UUID?,
        undoable: Bool = true,
        primer: NotificationPrimerContext = .records
    ) {
        DS.Haptic.success()
        dismissKeyboard()
        let context = modelContext
        let opener = savedRecordEditorOpener
        let close: () -> Void = {
            dismiss()
            if undoable {
                SavedRecordNotice.showSaved(
                    message: message, recordIDs: recordIDs, scheduledPaymentID: scheduledPaymentID,
                    context: context, opener: opener)
            } else {
                SavedRecordNotice.showInfo(message: message)
            }
        }
        Task { @MainActor in
            if await NotificationPrimerMoments.claim(primer) {
                closeAfterPrimer = close
                primerBeforeClosing = true
            } else {
                close()
            }
        }
    }

    private func finishAfterPrimer() {
        let close = closeAfterPrimer
        closeAfterPrimer = nil
        close?()
    }

    /// El registro recién guardado; en una transferencia, la pata que sale.
    private var savedRecord: TransactionItem? {
        viewModel.editingTransaction ?? viewModel.editingTransferPair?.out
    }

    /// Cierra «Gasto guardado» y manda el registro volando a su fila (`VueloDelGasto`).
    private func closeWithFlight() {
        if Movimiento.activo(reduceMotion: reduceMotion), let record = savedRecord, !record.isDeleted {
            VueloDelGasto.shared.lanzar(record, tema: theme, preferencias: appPreferences)
        }
        dismiss()
    }

    /// - Parameter primer: el momento del permiso de notificaciones que se pide al salir de la pantalla («Aceptar»): el
    ///   tercer registro, o el primer pago planificado si se guardó con «Hacer recurrente».
    private func showTransactionSuccess(primer: NotificationPrimerContext = .records) {
        DS.Haptic.success()
        dismissKeyboard()

        let account = viewModel.isTransfer ? viewModel.sourceAccount : viewModel.selectedAccount
        let destAccount = viewModel.destinationAccount

        // Su fila de «Últimos registros» empieza a decir dónde está: cuando se acepte, ya se sabe.
        if Movimiento.activo(reduceMotion: reduceMotion), let navigation, let record = savedRecord {
            VueloDelGasto.shared.preparar(record.persistentModelID, ventana: navigation.id)
        }

        let refundName = viewModel.gastoDevuelto.map {
            DevolucionesEIngresoText.nombre(de: TarjetaDevolucionView.nombre(de: $0))
        }
        successData = TransactionSuccessData(
            transactionType: viewModel.transactionType,
            date: viewModel.transactionDate,
            accountName: account?.name ?? L10n.Transaction.account,
            accountColorHex: account?.colorHex ?? AppConstants.defaultColorHex,
            note: viewModel.note,
            amount: Decimal(viewModel.amount),
            currencyCode: viewModel.amountCurrencyCode,
            subcategoryName: refundName ?? viewModel.selectedSubcategory?.name,
            subcategoryColorHex: refundName == nil ? viewModel.selectedSubcategory?.colorHex : Color.incomeAmountLightHex,
            categoryName: viewModel.selectedSubcategory?.safeCategory.name,
            categoryColorHex: viewModel.selectedSubcategory?.safeCategory.colorHex,
            tags: viewModel.selectedTags.map { ($0.name, $0.colorHex) },
            need: viewModel.selectedNeed ?? viewModel.selectedSubcategory?.need,
            isTransfer: viewModel.isTransfer,
            destinationAccountName: destAccount?.name,
            destinationAccountColorHex: destAccount?.colorHex,
            destinationAmount: Decimal(viewModel.destinationAmount),
            destinationCurrencyCode: destAccount?.currencyCode
        )

        // Delay animation to let keyboard dismiss
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            dsWithAnimation(reduceMotion) {
                showSuccessScreen = true
            }

            // Check notification primer AFTER animation completes (~800ms)
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            await viewModel.checkNotificationPrimer(primer)
        }
    }

    private func prefillFromContext() {
        // Skip prefill if user chose "Create another" - viewModel already reset
        if isCreatingAnother {
            isCreatingAnother = false
            return
        }

        // Skip prefill if returning from success screen via "Edit" - viewModel already has saved data
        if isEditingFromSuccess {
            isEditingFromSuccess = false
            return
        }

        let allSubcategories = viewModel.categories.flatMap { $0.subcategories ?? [] }

        // Reset viewModel if opening for new transaction (prevents stale data from previous edit)
        if transactionToEdit == nil && viewModel.editingTransaction != nil {
            let newViewModel = NewTransactionViewModel()
            newViewModel.setContext(modelContext)
            viewModel = newViewModel
            draft?.adopt(newViewModel)
        }

        // La regla de la cuenta precargada lee el filtro de cuentas y la última usada de ahora (UX 2.2 · L2-1). Se ponen
        // también al editar: pasar a transferencia elige el destino con ellos.
        loadAccountPrefillInputs(into: viewModel)

        // If we're editing an existing transaction, load all its data
        if let tx = transactionToEdit {
            viewModel.editingTransaction = tx

            // Load amount (absolute value, since we store signed amounts)
            viewModel.amountString = AmountInputHelper.formatWithGrouping(abs(tx.amount))

            // Load account
            viewModel.selectedAccount = tx.account
            viewModel.sourceAccount = tx.account
            // Sus cuotas, en el chip (3B): se reescriben al guardar solo si cambian.
            cuotasIniciales = CompraEnCuotasService.elegidas(de: tx)
            cuotasElegidas = cuotasIniciales
            viewModel.currencyCode = tx.currencyCode

            // Load category/subcategory
            viewModel.selectedSubcategory = tx.subcategory

            // Ingreso o gasto con la regla de toda la app (la categoría manda; sin categoría, el signo). Con el `||` de
            // antes, un gasto con importe positivo (una devolución) se abría para editar como Ingreso.
            if TransactionClassificationLogic.isIncome(tx) {
                viewModel.transactionType = .income
            } else {
                viewModel.transactionType = .expense
            }

            // La devolución de un gasto sí es un ingreso para quien la edita: se abre con su gasto.
            viewModel.cargarDevolucion(de: tx)

            // Load date
            viewModel.transactionDate = tx.date

            // Load tags — CSV-mirror SSOT via resolver + TagResolver.
            viewModel.selectedTags = TagResolver.fetchOrEmpty(
                ids: tx.resolvedTagIDs(scheduleBackfill: true) ?? [],
                in: modelContext,
                errorContext: "NewTransactionView/edit"
            )

            // Load note
            viewModel.note = tx.note ?? ""

            // If this is a transfer, load the paired transaction
            if let pair = TransferPartnerLookup.partner(of: tx, in: modelContext) {
                viewModel.transactionType = .transfer
                // Defensive sign assignment — si ambos amounts >= 0 (corrupción), outTx default
                // a tx; el invariante out<0/in>0 puede estar violado pero el form sigue funcional.
                let outTx: TransactionItem
                let inTx: TransactionItem
                if tx.amount < 0 {
                    outTx = tx
                    inTx = pair
                } else if pair.amount < 0 {
                    outTx = pair
                    inTx = tx
                } else {
                    // Caso degenerado: ningún amount negativo.
                    outTx = tx
                    inTx = pair
                    #if DEBUG
                    print("prefillFromContext: sign invariant violated for pairID \(tx.transferPairID ?? "?") — both amounts >= 0")
                    #endif
                }
                viewModel.sourceAccount = outTx.account
                viewModel.destinationAccount = inTx.account
                viewModel.editingTransferPair = (out: outTx, in: inTx)
                // Use absolute amount from the outflow side
                viewModel.amountString = AmountInputHelper.formatWithGrouping(abs(outTx.amount))
            } else if tx.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer, tx.transferPairID != nil {
                // Partner no local. Puede ser CloudKit sync pendiente (partner llegará pronto) o
                // genuinely orphan. NO mutar/save destructivamente aquí: clear durante sync race
                // haría que CKSyncEngine resuelva conflicto contra el partner remoto recién subido,
                // destruyendo un pair legítimo. El reconciler boot-time decide post-sync con todos
                // los datos. Dejamos el form como TX normal (transactionType asignado por sign).
                #if DEBUG
                print("prefillFromContext: transfer partner not found locally for \(tx.persistentModelID) — deferring to boot reconciler")
                #endif
            }

            // Load exchange rate (for display chip when currency differs from preferred)
            // For non-transfers: shows rate from transaction currency to preferred currency
            if tx.currencyCode != appPreferences.defaultCurrencyCode.rawValue {
                if tx.exchangeRate != 1.0 {
                    // Use stored rate
                    viewModel.exchangeRate = tx.exchangeRate
                } else {
                    // Stored rate is 1.0 but currencies differ - load from CurrencyConverter
                    if let rate = CurrencyConverter.shared.getDisplayRate(
                        from: tx.currencyCode,
                        to: appPreferences.defaultCurrencyCode.rawValue,
                        date: tx.date,
                        context: modelContext
                    ) {
                        viewModel.exchangeRate = rate
                    } else {
                        // Fallback: use static rates from CurrencyCode enum
                        if let fromCurrency = CurrencyCode(rawValue: tx.currencyCode),
                           let toCurrency = CurrencyCode(rawValue: appPreferences.defaultCurrencyCode.rawValue) {
                            let fromRate = fromCurrency.fallbackRateToUSD
                            let toRate = toCurrency.fallbackRateToUSD
                            if fromRate > 0 {
                                viewModel.exchangeRate = toRate / fromRate
                            }
                        }
                    }
                }
            }

            // Load split data
            if let splitTypeRaw = tx.splitType, let splitType = SplitType(rawValue: splitTypeRaw) {
                viewModel.splitTotalAmount = tx.splitTotalAmount
                viewModel.splitType = splitType
                viewModel.splitMyValue = tx.splitMyValue
                viewModel.splitDivisor = tx.splitDivisor
            }

            return
        }

        // Chat draft prefill takes precedence (carries amount, date, note, IDs)
        if let chatDraft = prefillFromChatDraft {
            viewModel.prefill(
                fromChatDraft: chatDraft,
                accounts: viewModel.accounts,
                subcategories: allSubcategories
            )
            return
        }

        // La cuenta explícita (si alguien la pasa) y, si no, la regla de la cuenta precargada (UX 2.2 · L2-1): filtro de
        // una cuenta → la última usada si el filtro no la deja fuera → la única → vacía. Antes el Panel pasaba
        // `selectedAccountIDs.first` (al azar con dos, la excluida en modo excluir) y las demás pantallas, nada.
        viewModel.prefill(
            accountID: prefillAccountID,
            categoryID: prefillCategoryID,
            subcategoryName: prefillSubcategoryName,
            accounts: viewModel.accounts,
            subcategories: allSubcategories
        )
        viewModel.applyAccountPrefillRule()
    }

    // MARK: - Cuenta precargada (UX 2.2 · L2-1)

    /// El filtro de cuentas de `SessionState` (el del Panel, compartido con Registros y Estadísticas) y la última cuenta
    /// usada (`LastUsedAccountStore`, la de Siri y Apple Pay).
    private func loadAccountPrefillInputs(into model: NewTransactionViewModel) {
        let selection = sessionState.selectedAccountIDs
        model.accountPrefillFilter = TransactionAccountPrefillLogic.Filter(
            accountIDs: selection,
            shownAccountIDs: sessionState.shownAccountSelection(selection),
            excludedAccountIDs: sessionState.excludedAccountIDs
        )
        model.lastUsedAccountShortcutID = LastUsedAccountStore.read()
    }

    private func applyAccountPrefillRule(to model: NewTransactionViewModel) {
        loadAccountPrefillInputs(into: model)
        model.applyAccountPrefillRule()
    }

    // MARK: - La cuenta, la tasa y «Guardar» (lote decidido 2.2 · 02, sesión B)

    /// La divisa sigue a la cuenta elegida y la tasa se carga de nuevo (L2-11). Una tasa escrita a mano era de la cuenta
    /// anterior: se descarta.
    private func followSelectedAccount() {
        if let account = viewModel.selectedAccount {
            viewModel.currencyCode = account.currencyCode
        }
        viewModel.isExchangeRateManual = false
        reloadForeignRate()
    }

    /// Otro tipo de registro: la tasa se recarga y el favorito marcado deja de valer (pulido 2.3.1). Va por el observador
    /// del formulario, no por la fila, que con el teclado puesto no está montada.
    private func followTypeChange() {
        chosenFavorite = nil
        reloadForeignRate()
    }

    private func reloadForeignRate() {
        Task { await viewModel.loadForeignExchangeRate(context: modelContext, keepManual: false) }
    }

    /// Al pasar de incompleto a completo, «Guardar» crece un instante con una vibración ligera (L2-21). Con «Reducir
    /// movimiento», sin escala: solo el fundido de color de siempre, y la vibración se queda. No celebra lo que ya venía
    /// completo al abrir (editar un registro).
    private func celebrateCompleteIfNeeded(was: Bool, isNow: Bool) {
        guard !was, isNow, viewModel.formSnapshot != formBaseline else { return }
        DS.Haptic.light()
        guard !reduceMotion else { return }
        withAnimation(.spring(response: 0.18, dampingFraction: 0.6)) { saveButtonPulse = true }
        Task {
            do {
                try await Task.sleep(for: .milliseconds(180))
            } catch {
                saveButtonPulse = false  // Cancelada: sin animación, pero sin quedarse grande.
                return
            }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { saveButtonPulse = false }
        }
    }

    // MARK: - Borrador que sobrevive al cierre (card 77j1)

    /// Un registro nuevo abierto a secas: sin cuenta ni categoría precargadas, sin venir del chat ni de duplicar. Solo
    /// ese recupera el borrador; los demás traen ya lo que la persona pidió.
    private var opensPlainNewRecord: Bool {
        transactionToEdit == nil && prefillAccountID == nil && prefillCategoryID == nil
            && prefillSubcategoryName == nil && prefillFromChatDraft == nil && !startsAsDuplicate
    }

    /// Se guarda lo de un registro nuevo (también el duplicado de uno guardado), nunca la edición de uno guardado.
    private var keepsDraft: Bool {
        !isEditingSavedRecord && !isBridgedReadOnly && !showSuccessScreen
    }

    private func restoreDraftIfAny() {
        guard opensPlainNewRecord, let draft = NewRecordDraftStore.load() else { return }
        viewModel.apply(draft)
        if sessionState.isExpensesOnlyMode { viewModel.transactionType = .expense }
        restoredDraft = true
        setOwnsSavedDraft(true)
    }

    private var ownsSavedDraft: Bool { draft?.ownsSavedDraft ?? ownsSavedDraftHere }

    private func setOwnsSavedDraft(_ owns: Bool) {
        if let draft { draft.ownsSavedDraft = owns } else { ownsSavedDraftHere = owns }
    }

    /// Al pasar a segundo plano: iOS puede cerrar Yala desde ahí sin avisar, y lo escrito se perdía.
    private func keepDraftForRelaunch() {
        guard keepsDraft else { return }
        if hasUnsavedInput {
            NewRecordDraftStore.save(viewModel.makeDraft())
            setOwnsSavedDraft(true)
        } else if ownsSavedDraft {
            NewRecordDraftStore.clear()
        }
    }

    /// Al cerrarse el formulario (guardado, descartado o cerrado sin cambios) su borrador ya no hace falta. Con `draft`
    /// lo borra quien presenta, en el `onDismiss` de la hoja (`NewRecordDraft.discard`): este `onDisappear` corre también
    /// cuando la hoja solo se rehace, y tiraría el borrador con el formulario aún abierto.
    private func dropOwnDraft() {
        guard draft == nil, ownsSavedDraftHere else { return }
        NewRecordDraftStore.clear()
        ownsSavedDraftHere = false
    }

    /// «Empezar de cero»: el formulario vuelve a como abre siempre y el borrador se borra.
    private func startOverFromDraft() {
        let fresh = NewTransactionViewModel()
        fresh.setContext(modelContext)
        applyAccountPrefillRule(to: fresh)
        if sessionState.isExpensesOnlyMode { fresh.transactionType = .expense }
        viewModel = fresh
        draft?.adopt(fresh)
        splitFieldState.reset()
        formBaseline = fresh.formSnapshot
        chosenFavorite = nil
        draft?.baseline = formBaseline
        NewRecordDraftStore.clear()
        setOwnsSavedDraft(false)
        dsWithAnimation(reduceMotion) { restoredDraft = false }
    }

    @ViewBuilder
    private var restoredDraftLine: some View {
        if restoredDraft && !isBridgedReadOnly {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "arrow.uturn.backward.circle")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(L10n.UXL2.draftRestored)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DS.Spacing.sm)
                Button(L10n.UXL2.draftStartOver, action: startOverFromDraft)
                    .font(DS.Typography.label)
                    .accessibilityIdentifier("new_transaction_draft_start_over")
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.top, DS.Spacing.sm)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("new_transaction_draft_restored")
            .transition(.opacity)
        }
    }

    // MARK: - Cerrar con algo escrito (UX 2.2 · L2-4)

    /// Hay algo escrito o elegido a mano: lo de ahora no es lo que se precargó al abrir. Lo que viene de un grupo no se
    /// edita aquí, así que no cuenta.
    private var hasUnsavedInput: Bool {
        guard !isBridgedReadOnly, let formBaseline else { return false }
        return viewModel.formSnapshot != formBaseline
    }

    /// La cuenta que la hoja de cuentas acaba de crear no cuenta como cambio (pulido 2.3.1): se pone y entra en la foto de
    /// partida (también la del borrador) si hasta entonces nada había cambiado. Con algo cambiado, cerrar sigue preguntando.
    private func adoptCreatedAccount(
        _ account: Account, into slot: ReferenceWritableKeyPath<NewTransactionViewModel, Account?>
    ) {
        let before = viewModel.formSnapshot
        viewModel[keyPath: slot] = account
        formBaseline = GroupFormDiscardLogic.baselineAfterCreatedAccount(
            baseline: formBaseline, beforePick: before, afterPick: viewModel.formSnapshot)
        draft?.baseline = formBaseline
    }

    private func closeOrAskToDiscard() {
        if hasUnsavedInput {
            dismissKeyboard()
            showDiscardAlert = true
        } else {
            dismiss()
        }
    }

    // MARK: - Lo que falta para guardar (UX 2.2 · L2-2)

    /// La línea viva sobre «Guardar» mientras está apagado. Desaparece en cuanto el registro está completo.
    @ViewBuilder
    private var saveBlockedLine: some View {
        if !isBridgedReadOnly, let message = viewModel.saveBlockedMessage {
            Text(message)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DS.Spacing.xl)
                .padding(.bottom, DS.Spacing.sm)
                .accessibilityIdentifier("new_transaction_missing_line")
                .transition(.opacity)
        }
    }

    /// Tras `resolveBridgedPointer`: con la MISMA condición que deshabilita el botón Duplicar (`isBridgedCasoA`) y la
    /// del modo solo lectura. Una vez por editor: el `onAppear` vuelve a correr al cerrarse una hoja encima.
    private func openAsDuplicateIfAsked() {
        guard startsAsDuplicate, !didStartAsDuplicate, !isBridgedCasoA, !isBridgedReadOnly else { return }
        didStartAsDuplicate = true
        duplicateTransaction()
    }

    private func duplicateTransaction() {
        guard isEditingSavedRecord else { return }

        // Ya es un registro nuevo: en el acto, no tras la animación, o un toque rápido en Eliminar o en Guardar durante
        // esos 150 ms seguiría apuntando al original (Guardar lo reescribía en vez de crear la copia).
        isDuplicating = true
        // La copia conserva la divisa del importe aunque no sea la de su cuenta (card 4k2q): sin esto, 50 USD en una
        // cuenta en soles se copiaban como 50 PEN.
        if !viewModel.isTransfer {
            viewModel.keepAmountCurrency(viewModel.amountCurrencyCode, for: viewModel.selectedAccount)
        }
        viewModel.editingTransaction = nil
        viewModel.editingTransferPair = nil
        viewModel.transactionDate = Date.now
        // La original también cuenta: la copia sería otra devolución del mismo gasto.
        if let gasto = viewModel.gastoDevuelto { viewModel.elegirGasto(gasto) }

        // Animate form out
        dsWithAnimation(reduceMotion) {
            duplicateAnimationVisible = false
        }

        // After animation out, update state and animate back in
        Task {
            try? await Task.sleep(for: .milliseconds(150))

            // Animate form back in
            dsWithAnimation(reduceMotion) {
                duplicateAnimationVisible = true
            }

            // Aviso. El aviso dice qué pasó, fecha incluida (L8-8): antes «Duplicado - guarda
            // para crear nueva», y la fecha pasaba a hoy sin decirlo.
            showToast(L10n.UXL8.duplicateReady, duration: .seconds(4))
            // Sin foco en el monto: el teclado tapaba «Guardar» y, con él, este aviso (medido en el simulador el
            // 17-oct). La copia se revisa y se guarda; si hay que cambiar el monto, se toca.
            isNoteFieldFocused = false
            isAmountFieldFocused = false
        }
    }

    private func deleteTransaction(_ alcance: DevolucionesService.AlcanceDelBorrado) {
        guard isEditingSavedRecord, let transaction = transactionToEdit else { return }
        DS.Haptic.warning()

        do {
            // If this is a transfer, also delete the paired transaction
            if transaction.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer, let pairID = transaction.transferPairID {
                let fetchPairID = pairID
                let descriptor = FetchDescriptor<TransactionItem>(
                    predicate: #Predicate { $0.transferPairID == fetchPairID }
                )
                do {
                    let pairs = try modelContext.fetch(descriptor)
                    for pair in pairs where pair.persistentModelID != transaction.persistentModelID {
                        modelContext.delete(pair)
                    }
                } catch {
                    #if DEBUG
                    print("NewTransactionView: Error fetching transfer pairs for deletion: \(error)")
                    #endif
                }
            }

            // La divisa que se enseña, leída ANTES de borrar: después el ViewModel suelta el registro y la conserva.
            let shownAmountCurrency = viewModel.amountCurrencyCode
            switch alcance {
            case .soloElGasto:
                try DevolucionesService.soltarDevoluciones(deLosQueSeBorran: [transaction], context: modelContext)
            case .conSusDevoluciones:
                let refunds = try DevolucionesService.devolucionesQueQuedan(alEliminar: [transaction], context: modelContext)
                // Una que espera su propio borrado puede volver con «Deshacer»: vuelve suelta.
                try DevolucionesService.soltarDevoluciones(
                    deLosQueSeBorran: [transaction] + refunds, context: modelContext)
                for refund in refunds { modelContext.delete(refund) }
            }
            modelContext.delete(transaction)
            try modelContext.save()
            viewModel.releaseDeletedRecord(keepingAmountCurrency: shownAmountCurrency)
            WidgetDataCache.updateCache(context: modelContext)
            SessionState.shared.incrementDataVersion()
            dismiss()
        } catch {
            #if DEBUG
            print("Error deleting transaction: \(error)")
            #endif
        }
    }

    /// - Parameter fromFullEditor: lo guardó el editor completo, que sigue presentado y pide él el permiso de
    ///   notificaciones; el cierre espera a que su hoja se cierre.
    private func handleRecurringSaved(paymentID: UUID, fromFullEditor: Bool = false) {
        // Antes de guardar: con «Hacer recurrente» sobre un registro ya guardado, «Deshacer» no puede borrarlo.
        let wasEdit = viewModel.editingTransaction != nil || viewModel.editingTransferPair != nil
        // Always save the transaction (new or edited) before linking
        let saved = viewModel.save(context: modelContext) ?? []
        guard let txToLink = saved.first else { return }

        // El registro queda como el primer pago, ya pagado, y la próxima fecha avanza con la misma regla que «Hacer
        // recurrente» de un registro guardado (23-nov): antes avanzaba una vez, y un registro de mañana dejaba mañana
        // un borrador duplicado; uno de hace meses, borradores de lo de en medio.
        var recurrence: RecurrenceType = .monthly
        if let payment = RecurringFromRecordService.linkAsFirstPayment(
            txToLink, paymentID: paymentID, context: modelContext) {
            recurrence = RecurrenceType(rawValue: payment.recurrenceType) ?? .monthly
        }
        // Un registro nuevo enseña la pantalla de éxito, como el guardado normal, con «Recurrente» marcado (decisión de
        // Jürgen del 2026-11-23). Sin el aviso breve: saldría duplicado con la pantalla.
        if TransactionSaveFeedbackLogic.recurringFeedback(isEdit: wasEdit, successScreenShown: showSuccessScreen)
            == .fullScreen {
            if fromFullEditor {
                // El editor completo ya pidió el permiso de notificaciones del pago: queda el respaldo de registros.
                closeAfterRecurringEditor = {
                    successRecurrence = recurrence
                    showTransactionSuccess()
                }
            } else {
                successRecurrence = recurrence
                showTransactionSuccess(primer: .scheduledPayment)
            }
            return
        }
        // Una edición, o la oferta de la propia pantalla de éxito: cierra con el aviso de L2-5 (UX 2.2 · L2-15),
        // «Guardado · se repetirá cada mes». Sin «Deshacer» si el registro ya existía: se borraría lo que tenía.
        let message = SavedRecordNotice.recurringMessage(for: recurrence)
        let recordIDs = saved.map(\.persistentModelID)
        if fromFullEditor {
            let context = modelContext
            let opener = savedRecordEditorOpener
            closeAfterRecurringEditor = {
                DS.Haptic.success()
                dismiss()
                if wasEdit {
                    SavedRecordNotice.showInfo(message: message)
                } else {
                    SavedRecordNotice.showSaved(
                        message: message, recordIDs: recordIDs, scheduledPaymentID: paymentID,
                        context: context, opener: opener)
                }
            }
            return
        }
        closeWithSavedNotice(
            message: message,
            recordIDs: recordIDs,
            scheduledPaymentID: paymentID,
            undoable: !wasEdit,
            primer: .scheduledPayment
        )
    }

    // MARK: - Hacer recurrente (UX 2.2 · L2-15)

    /// Al cerrarse la hoja corta: la frecuencia tocada se crea ahora, con el formulario ya delante (así el permiso de
    /// notificaciones puede salir sobre él); «Más opciones…» abre el editor completo de siempre, precargado.
    private func openFullRecurringEditorIfAsked() {
        if let recurrence = pendingRecurrence {
            pendingRecurrence = nil
            createRecurringPayment(recurrence)
            return
        }
        guard opensFullRecurringEditor else { return }
        opensFullRecurringEditor = false
        viewModel.showSaveAsRecurringSheet = true
    }

    /// Al cerrarse el editor completo, el cierre con aviso que dejó su guardado.
    private func closeAfterRecurringEditorIfPending() {
        let close = closeAfterRecurringEditor
        closeAfterRecurringEditor = nil
        close?()
    }

    /// Una fila de la hoja corta: crea el pago planificado con la frecuencia y el ancla de la fecha del registro, guarda
    /// el de hoy y cierra con el aviso. El pago no crea registros: deja un borrador en la Bandeja y avisa el día.
    private func createRecurringPayment(_ recurrence: RecurrenceType) {
        guard viewModel.canSave, viewModel.selectedAccount != nil else { return }
        guard let paymentID = RecurringFromRecordService.createQuickPayment(
            from: recurringFormRecord, recurrence: recurrence, context: modelContext, deletionService: deletionService
        ) else {
            // Sin háptico aquí: `ScheduledPaymentEditorViewModel.savePayment` ya vibra error() al fallar, y el éxito lo
            // vibra `closeWithSavedNotice` al cerrar con el aviso (card C4, uno por gesto).
            showToast(L10n.Common.saveError)
            return
        }
        SetupChecklistManager.shared.markCompleted(.scheduledPayment)
        handleRecurringSaved(paymentID: paymentID)
    }

    private func showToast(_ message: String, duration: Duration = .seconds(2)) {
        savedToastMessage = message
        dsWithAnimation(reduceMotion) {
            showSavedToast = true
        }
        Task {
            do {
                try await Task.sleep(for: duration)
            } catch {
                return  // Cancelada: el aviso se queda hasta el próximo.
            }
            dsWithAnimation(reduceMotion) {
                showSavedToast = false
            }
        }
    }

    /// Un toque en un favorito rellena el formulario: tipo, cuenta, categoría, monto, descripción y etiquetas (UX 2.2 ·
    /// L2-13), y deja el monto seleccionado con el teclado abierto (F1, 2.3). La persona escribe encima o toca «Guardar».
    private func prefillFromFavorite(_ favorite: FavoritePayment) {
        if favorite.type == .transfer {
            prefillTransferFromFavorite(favorite)
            return
        }

        // Set transaction type
        viewModel.transactionType = favorite.type

        // Set amount if available
        if let amount = favorite.amount, amount > 0 {
            viewModel.amountString = AmountInputHelper.formatWithGrouping(amount)
        }

        // Set account if available
        if let account = favorite.account {
            // Con una tarjeta, la divisa del favorito decide la línea (entrega 3).
            let favoriteCurrency = favorite.currencyCode ?? account.currencyCode
            let target = viewModel.routed(account, toCurrency: favoriteCurrency)
            viewModel.selectedAccount = target
            viewModel.sourceAccount = account
            viewModel.currencyCode = target.currencyCode
            // Si la cuenta no tiene esa divisa, el importe la conserva sin convertir (card 4k2q).
            viewModel.keepAmountCurrency(favoriteCurrency, for: target)
        }

        // Set subcategory if available
        viewModel.quitarGasto()
        viewModel.selectedSubcategory = favorite.subcategory

        // Set nature override if available
        if let needRaw = favorite.needOverride {
            viewModel.selectedNeed = SubcategoryNeed(rawValue: needRaw)
        } else {
            viewModel.selectedNeed = favorite.subcategory?.need
        }

        // Set tags — CSV-mirror SSOT via resolver + TagResolver.
        viewModel.selectedTags = TagResolver.fetchOrEmpty(
            ids: favorite.resolvedTagIDs(scheduleBackfill: true) ?? [],
            in: modelContext,
            errorContext: "NewTransactionView/clone-favorite"
        )

        // Set note if available
        if let note = favorite.note, !note.isEmpty {
            viewModel.note = note
        }
        requestFavoriteAmountSelection()
    }

    /// Un favorito de transferencia pone el tipo con su origen y su destino (L2-14), por el mismo camino que elegir
    /// «Transferencia». Uno guardado antes de 2.2 no tiene destino: va con el destino vacío, que la línea de lo que
    /// falta sobre «Guardar» ya señala. Nunca «Sin configurar».
    private func prefillTransferFromFavorite(_ favorite: FavoritePayment) {
        viewModel.selectedSubcategory = nil
        viewModel.sourceAccount = favorite.account
        // Una cuenta archivada después de guardar el favorito no se ofrece: el selector tampoco la enseña.
        viewModel.destinationAccount = favorite.destinationAccount.flatMap { $0.isArchived ? nil : $0 }
        viewModel.transactionType = .transfer
        viewModel.prepareForTransfer(allAccounts: viewModel.accounts)
        if favorite.destinationAccount == nil || favorite.destinationAccount?.isArchived == true {
            viewModel.destinationAccount = nil
        }
        if let amount = favorite.amount, amount > 0 {
            viewModel.amountString = AmountInputHelper.formatWithGrouping(amount)
        }
        if let note = favorite.note, !note.isEmpty {
            viewModel.note = note
        }
        Task {
            await viewModel.loadExchangeRate(context: modelContext)
        }
        requestFavoriteAmountSelection()
    }

    /// F1 (decisión 22 de la revisión 2.3): tras rellenar con un favorito, el importe queda seleccionado con el teclado
    /// abierto. Desde «Ver todos», cuando la hoja termina de cerrarse: con ella delante el campo no toma el foco.
    private func requestFavoriteAmountSelection() {
        amountSelection = nil
        if viewModel.showFavoritesSheet {
            favoriteAmountAwaitsSheetDismiss = true
        } else {
            favoriteAmountSelectionRequest = true
        }
    }

    private func requestFavoriteAmountAfterSheet() {
        guard favoriteAmountAwaitsSheetDismiss else { return }
        favoriteAmountAwaitsSheetDismiss = false
        favoriteAmountSelectionRequest = true
    }

    /// Foco en el importe y todo su texto seleccionado: escribir lo sustituye.
    private func focusAndSelectAmount() {
        Task { @MainActor in
            do {
                try await Task.sleep(for: FavoriteAmountSelection.focusDelay)
            } catch {
                return
            }
            isAmountFieldFocused = true
            await Task.yield()
            amountSelection = FavoriteAmountSelection.all(of: viewModel.amountString)
        }
    }
}

/// Cuándo el formulario va con poco alto (lote decidido 2.2 · 02, sesión B). El alto es el del formulario bajo la barra
/// de navegación, «Guardar» incluido y sin contar el teclado (estimado en las capturas: ~580 pt en un iPhone SE, ~715 en
/// un 17 Pro).
enum NewTransactionFormLayout {
    static let compactHeightThreshold: CGFloat = 650

    static func isCompact(height: CGFloat) -> Bool {
        height > 0 && height < compactHeightThreshold
    }

    /// Con poco alto y texto de accesibilidad, la línea de lo que falta para guardar va al final del formulario y no en
    /// la barra de «Guardar» (lote 2.4, 7-dic-2026). En el iPhone SE con el texto al máximo medía 204 pt y la barra,
    /// ~290: tapaba el monto, y arrastrar sobre él tocaba la barra en vez de desplazar el formulario. En el resto de
    /// tamaños de pantalla y de letra, la línea sigue sobre «Guardar».
    static func missingLineGoesInForm(isCompactHeight: Bool, isAccessibilityText: Bool) -> Bool {
        isCompactHeight && isAccessibilityText
    }
}

/// «Guardar» abajo, fuera del scroll: sin teclado, la línea de lo que falta y el botón de siempre; con teclado, la barra
/// fina con lo que falta y «Guardar», que el área segura del teclado deja justo encima de él (G1, decisión 20 de la
/// revisión 2.3). El teclado se ve por sus notificaciones, y el alto del formulario se mide sin contar el teclado
/// (`NewTransactionFormLayout`). En su propio modificador: en la cadena del `body` el compilador tardaba 1,4 s en tipar
/// la expresión (medido con `-warn-long-expression-type-checking`).
private struct SaveAreaPlacement<SaveArea: View, KeyboardBar: View>: ViewModifier {
    @Binding var isKeyboardVisible: Bool
    @Binding var isCompactHeight: Bool
    let saveArea: SaveArea
    let keyboardBar: KeyboardBar

    func body(content: Content) -> some View {
        content
            // Barra y no inset (barrido final 2.2): con el texto al máximo el formulario se desplaza por debajo de «Guardar»,
            // y la barra difumina ese borde del scroll en vez de dejar los dos textos uno encima del otro.
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.none) { inset }
            .modifier(KeyboardVisibilityReader(isVisible: $isKeyboardVisible))
            // Poco alto (un iPhone SE): se mide el contenedor ignorando el teclado, así que escribir no lo cambia.
            .background { heightProbe }
    }

    @ViewBuilder
    private var inset: some View {
        if isKeyboardVisible {
            keyboardBar
        } else {
            saveArea
        }
    }

    private var heightProbe: some View {
        Color.clear
            .ignoresSafeArea(.keyboard)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                isCompactHeight = NewTransactionFormLayout.isCompact(height: height)
            }
    }
}

/// Lleva el scroll del formulario hasta lo que señala la guía de foco cuando cambia de paso o vuelve a verse. Sin guía,
/// `target` es `nil` y no hace nada. En su propio modificador: el `body` del formulario va al límite de lo que tipa el
/// compilador del CI.
private struct TutorialGuideScrollFollower: ViewModifier {
    let scroller: ScrollViewProxy
    let target: String?
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content.onChange(of: target, initial: true) { _, newTarget in follow(newTarget) }
    }

    private func follow(_ target: String?) {
        guard let target else { return }
        // Una vuelta después: al cerrarse el teclado, el formulario aún está recolocándose cuando la guía vuelve.
        Task { @MainActor in
            await Task.yield()
            dsWithAnimation(reduceMotion) { scroller.scrollTo(target, anchor: .center) }
        }
    }
}

/// Si el teclado está en pantalla, por sus notificaciones: cubre todos los campos (monto, descripción, destino de una
/// transferencia, la tasa de la cápsula), que no comparten un `FocusState`. Sin animación: el cambio de sitio de «Guardar»
/// ya va dentro de la del teclado.
private struct KeyboardVisibilityReader: ViewModifier {
    @Binding var isVisible: Bool

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in set(true) }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in set(false) }
    }

    private func set(_ visible: Bool) {
        guard isVisible != visible else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { isVisible = visible }
    }
}

/// Lo que el formulario observa además de lo de siempre (lote decidido 2.2 · 02, sesión B). En su propio modificador y con
/// cierres de una línea: el compilador del CI (Xcode 26.6) no tipa más `onChange` en la cadena del `body`.
/// Guarda el borrador al pasar a segundo plano y lo suelta al cerrarse el formulario (card 77j1). En su propio
/// modificador, con dos piezas: el `body` del formulario ya va al límite de lo que tipa el compilador del CI.
private struct NewRecordDraftKeeper: ViewModifier {
    let scenePhase: ScenePhase
    let onBackground: () -> Void
    let onLeave: () -> Void

    func body(content: Content) -> some View {
        content
            // Ya en `.inactive` (abrir el multitarea, bajar el Centro de Control): si iOS cierra Yala justo después de
            // mandarla a segundo plano, la escritura de `.background` podía no llegar a disco (medido en XCUITest).
            .onChange(of: scenePhase) { _, phase in if phase != .active { onBackground() } }
            .onDisappear { onLeave() }
    }
}

/// Las hojas de «Favorito» y «Recurrente» de la pantalla de éxito (B1). En su propio modificador: el `body` del formulario
/// va al límite de lo que tipa el compilador del CI.
private struct SuccessOfferSheets<Favorite: View, RecurringQuick: View, RecurringEditor: View>: ViewModifier {
    @Binding var showsFavorite: Bool
    @Binding var showsRecurringQuick: Bool
    @Binding var showsRecurringEditor: Bool
    @ViewBuilder let favorite: () -> Favorite
    @ViewBuilder let recurringQuick: () -> RecurringQuick
    @ViewBuilder let recurringEditor: () -> RecurringEditor
    let onRecurringQuickDismiss: () -> Void
    let onRecurringEditorDismiss: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showsFavorite) { favorite() }
            .sheet(isPresented: $showsRecurringQuick, onDismiss: onRecurringQuickDismiss) { recurringQuick() }
            .sheet(isPresented: $showsRecurringEditor, onDismiss: onRecurringEditorDismiss) { recurringEditor() }
    }
}

private struct NewTransactionFormFollowers: ViewModifier {
    let account: PersistentIdentifier?
    let canSave: Bool
    let type: TransactionType
    let onAccountChange: () -> Void
    let onCanSaveChange: (Bool, Bool) -> Void
    let onTypeChange: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: account) { _, _ in onAccountChange() }
            .onChange(of: canSave) { was, isNow in onCanSaveChange(was, isNow) }
            .onChange(of: type) { _, _ in onTypeChange() }
    }
}

#Preview {
    NewTransactionView()
        .previewAppPreferences()
        .environment(SceneNavigation())
}
