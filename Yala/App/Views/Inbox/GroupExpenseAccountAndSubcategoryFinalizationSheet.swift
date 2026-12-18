//
//  GroupExpenseAccountAndSubcategoryFinalizationSheet.swift
//  Yala
//
//  Enfoque B: sheet de finalización para drafts source=.groupExpense con
//  needsUserInput=["account","subcategory"]. Caso A bridgeado en el que NO hay cuenta personal
//  disponible Y el auto-match de subcategoría falló (nombre del grupo sin equivalente personal).
//
//  El user elige una cuenta compatible con la moneda del expense Y una subcategoría para
//  clasificarlo. La finalización crea la TX cuenta real con ambas (vía
//  approveGroupExpenseAccountDraft, que usa draft.subcategory como override del auto-match).
//
//  Cuerpo visual: GroupDraftFinalizationScaffold con DOS SelectionChip (cuenta + subcategoría).
//  Hint contextual leído de draft.originReasonKey (igual que el sheet de solo-cuenta).
//

import SwiftUI
import SwiftData

struct GroupExpenseAccountAndSubcategoryFinalizationSheet: View {

    // MARK: - Input

    let draft: InboxDraft
    let onApproved: () -> Void
    /// UX 2.2 · L13-7: quien abre la hoja justo tras «Sí, registrar» necesita saber en qué cuenta quedó (la pantalla de
    /// éxito lo dice). Recibe el nombre de la cuenta al aprobar o al enlazar un movimiento.
    var onRegistered: ((String) -> Void)? = nil

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(CurrencyConverter.self) private var currencyConverter

    // MARK: - State

    @State private var selectedAccount: Account? = nil
    @State private var selectedSubcategory: Subcategory? = nil
    @State private var showAccountSelector: Bool = false
    @State private var showSubcategorySelector: Bool = false
    @State private var groupName: String = ""
    @State private var resolvedCurrency: String = ""
    @State private var saveErrorMessage: String? = nil
    @State private var showSaveError: Bool = false
    /// Cards 9o4n y ouka: el gasto ya estaba en las cuentas (otro borrador lo aprobó) o ya no existe (borrado en remoto
    /// con la hoja abierta). El «OK» del aviso cierra la hoja, y el borrador se retira al desaparecer: con la hoja
    /// montada, borrarlo la tumbaría.
    @State private var retirementOnClose: GroupExpenseDraftRetirement? = nil
    /// UX 2.2 · L13-15: movimientos que ya apuntaste y pueden ser este gasto.
    @State private var linkCandidates: [TransactionItem] = []
    /// Grupos B (card 5): «Partir» tu parte en líneas.
    @State private var split = GroupDraftSplitState()

    @Query private var accounts: [Account]

    // MARK: - Body

    /// Bug del 2026-11-09: la limpieza tras una sincronización puede retirar este borrador con la hoja abierta (ya lo
    /// tenía la de iCloud). Leer un `InboxDraft` borrado aborta en el iPhone (regla de filas montadas de `swiftui-ds.md`):
    /// sin borrador, la hoja no pinta nada y se cierra.

    /// La subcategoría bajo el monto (hoja B1): el chip relleno de su color y, elegida, «● Categoría».
    private var subcategoryChip: some View {
        VStack(spacing: DS.Spacing.sm) {
            SelectionChip(
                icon: selectedSubcategory?.effectiveIconName ?? "tag",
                text: selectedSubcategory?.name ?? L10n.Inbox.GroupExpenseDraft.assignSubcategory,
                isSelected: selectedSubcategory != nil,
                color: selectedSubcategory.map { Color(hex: $0.safeCategory.colorHex) },
                fillsWhenSelected: true
            ) {
                showSubcategorySelector = true
            }
            .accessibilityIdentifier("group_draft_subcategory_chip")
            if let subcategory = selectedSubcategory {
                CategoryNeedLine(category: subcategory.safeCategory, need: nil, onNeedTap: {})
            }
        }
    }

    var body: some View {
        if draft.isDeleted || draft.modelContext == nil {
            Color.clear.onAppear { dismiss() }
        } else {
            content
        }
    }

    private var content: some View {
        NavigationStack {
            GroupDraftFinalizationScaffold(
                bannerMessage: String(format: L10n.Inbox.GroupExpenseAccountSubcategoryDraft.banner, groupName),
                note: draft.note,
                amount: draft.amount,
                currencyCode: resolvedCurrency,
                date: draft.effectiveDate,
                hint: hintMessage,
                finalizeDisabled: selectedAccount == nil
                    || (split.isSplitting ? !split.canApprove(accounts: accounts, sourceAccount: selectedAccount) : selectedSubcategory == nil),
                onFinalize: { handleFinalize() },
                // Con «Partir» abierto, la tarjeta ocupa el sitio de «¿Ya lo apuntaste?»: enlazar un movimiento no parte nada.
                accessory: split.isSplitting
                    ? AnyView(GroupDraftSplitCard(state: split, sourceAccount: selectedAccount))
                    : linkCandidates.isEmpty ? nil : AnyView(
                        GroupDraftLinkCandidatesView(candidates: linkCandidates) { link($0) }
                    ),
                // La subcategoría por elegir sube bajo el monto, como en la hoja B1.
                categorySelector: split.isSplitting ? nil : AnyView(subcategoryChip)
            ) {
                // La cuenta, neutra con su icono de color, en la fila de una línea (hoja B1).
                RecordValueChip(
                    icon: "creditcard",
                    iconColor: selectedAccount.map { Color(hex: $0.colorHex) },
                    text: selectedAccount?.name ?? L10n.Inbox.GroupExpenseAccountDraft.assignAccount,
                    isSet: selectedAccount != nil
                ) {
                    showAccountSelector = true
                }
                .accessibilityIdentifier("group_draft_account_chip")
                .shrinksInChipRow()
                if !split.isSplitting && split.offersSplit {
                    GroupDraftSplitChip { split.start(selectedSubcategoryID: selectedSubcategory?.shortcutID) }
                }
            }
            .navigationTitle(L10n.Inbox.GroupExpenseAccountSubcategoryDraft.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showAccountSelector) {
                AccountSelectorSheet(
                    selectedAccount: $selectedAccount,
                    title: L10n.Inbox.GroupExpenseAccountDraft.assignAccount,
                    currencyFilter: resolvedCurrency.isEmpty ? nil : resolvedCurrency
                )
            }
            .sheet(isPresented: $showSubcategorySelector) {
                let txType: TransactionType = (draft.amount ?? 0) >= 0 ? .income : .expense
                SubcategorySelectorSheet(
                    selectedSubcategory: $selectedSubcategory,
                    transactionType: txType
                )
            }
            .alert(L10n.Common.error, isPresented: $showSaveError) {
                Button(L10n.Common.ok) { closeIfDraftRetires() }
            } message: {
                Text(saveErrorMessage ?? L10n.Common.unknownError)
            }
            .onAppear {
                loadMetadata()
                split.load(draft: draft, context: modelContext)
            }
            .onDisappear { retireDraftOnClose() }
        }
    }

    // MARK: - Contextual Hint

    /// Hint warning de causa específica (debajo del selector). Solo cuando hay `originReasonKey`.
    private var hintMessage: String? {
        guard let reasonKey = draft.originReasonKey else { return nil }
        return resolveHintCopy(reasonKey: reasonKey)
    }

    /// Resuelve el copy contextual con interpolación de actor + group según el reasonKey.
    /// `currencyChanged` → impersonal (sync remoto no expone "modifiedBy").
    /// `remoteCreate` → con actor name (payer original snapshot).
    private func resolveHintCopy(reasonKey: String) -> String {
        guard let reason = DraftOriginReason(rawValue: reasonKey) else { return "" }
        let group = draft.originGroupName ?? groupName
        switch reason {
        case .currencyChanged:
            return String(format: L10n.Groups.Bridge.draftReasonCurrencyChanged, group)
        case .remoteCreate:
            let actor = draft.originActorName ?? "?"
            return String(format: L10n.Groups.Bridge.draftReasonRemoteCreate, actor, group)
        case .settlementAmountChanged:
            // Solo lo llevan avisos de liquidación, que tienen su hoja (`GroupSettlementAmountChangeSheet`); un gasto no.
            return ""
        case .splitLinesMismatch:
            // Grupos B: lo lleva un aviso que solo pide la categoría (`GroupExpenseDraftFinalizationSheet`); por si llegara.
            return String(format: L10n.Groups.Bridge.draftReasonSplitLinesMismatch, group)
        }
    }

    // MARK: - Actions

    /// Resuelve groupName + currency desde SplitGroup/SplitExpense origen (snapshot fallback
    /// a draft.originGroupName si SplitGroup no se encuentra — caso edge race).
    private func loadMetadata() {
        // Currency desde SplitExpense origen (fuente de verdad).
        // SwiftData no soporta `$0.id.uuidString == String` con tipos valor — convertir antes.
        if let splitID = draft.splitExpenseID, let splitUUID = UUID(uuidString: splitID) {
            let descriptor = FetchDescriptor<SplitExpense>(
                predicate: #Predicate { $0.id == splitUUID }
            )
            resolvedCurrency = (try? modelContext.fetch(descriptor).first?.currencyCode) ?? ""
        }
        // Group name desde SplitGroup live; fallback al snapshot del draft.
        if let zoneID = draft.splitGroupZoneID {
            let descriptor = FetchDescriptor<SplitGroup>(
                predicate: #Predicate { $0.cloudKitZoneID == zoneID }
            )
            groupName = (try? modelContext.fetch(descriptor).first?.name) ?? draft.originGroupName ?? ""
        } else {
            groupName = draft.originGroupName ?? ""
        }
        do {
            linkCandidates = try DraftService.shared.groupExpenseLinkCandidates(for: draft)
        } catch {
            #if DEBUG
            print("GroupExpenseAccountAndSubcategoryFinalizationSheet: link candidates failed: \(error)")
            #endif
            linkCandidates = []
        }
    }

    /// UX 2.2 · L13-15: enlaza el movimiento elegido con el gasto y cierra, como al finalizar.
    private func link(_ transaction: TransactionItem) {
        do {
            let linked = try DraftService.shared.linkGroupExpenseDraft(draft, to: transaction)
            DS.Haptic.success()
            onRegistered?(linked.account?.name ?? "")
            onApproved()
            dismiss()
        } catch {
            #if DEBUG
            print("GroupExpenseAccountAndSubcategoryFinalizationSheet: link failed: \(error)")
            #endif
            retirementOnClose = GroupExpenseDraftRetirement(after: error)
            saveErrorMessage = GroupsUserFacingErrorLogic.message(for: error)
            DS.Haptic.error()
            showSaveError = true
        }
    }

    private func handleFinalize() {
        guard let account = selectedAccount else { return }
        // Con «Partir»: la categoría la llevan las líneas (la primera de gasto va a la pata real) y, si hay varias, la
        // receta. Sin «Partir», la de siempre.
        let splitLines = split.isSplitting ? split.approvalLines : nil
        let subcategory = split.isSplitting ? split.draftSubcategory(context: modelContext) : selectedSubcategory
        guard split.isSplitting || subcategory != nil else { return }
        draft.account = account
        draft.subcategory = subcategory
        do {
            _ = try DraftService.shared.approveDraft(draft, currencyConverter: currencyConverter, splitLines: splitLines)
            DS.Haptic.success()
            onRegistered?(account.name)
            onApproved()
            dismiss()
        } catch {
            #if DEBUG
            print("GroupExpenseAccountAndSubcategoryFinalizationSheet: approve failed: \(error)")
            #endif
            retirementOnClose = GroupExpenseDraftRetirement(after: error)
            saveErrorMessage = GroupsUserFacingErrorLogic.message(for: error)
            DS.Haptic.error()
            showSaveError = true
        }
    }

    private func closeIfDraftRetires() {
        guard retirementOnClose != nil else { return }
        dismiss()
    }

    /// Al desaparecer la hoja, y solo tras `groupExpenseAlreadyRegistered` o `groupExpenseTargetMissing`: el servicio
    /// vuelve a medir antes de borrar.
    private func retireDraftOnClose() {
        guard let retirement = retirementOnClose else { return }
        retirementOnClose = nil
        do {
            try DraftService.shared.retireGroupExpenseDraft(draft, after: retirement)
        } catch {
            #if DEBUG
            print("GroupExpenseAccountAndSubcategoryFinalizationSheet: retire failed: \(error)")
            #endif
        }
    }
}
