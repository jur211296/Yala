//
//  GroupExpenseDraftFinalizationSheet.swift
//  Yala
//
//  A0-Bridge V2.0 (P1-4): sheet dedicada para finalizar drafts source=.groupExpense.
//  Solo permite asignar subcategoría — los demás campos vienen del bridge y son read-only.
//  approveDraft sigue el path TX-puntero (UPDATE de la TX virtual existente).
//
//  El cuerpo visual usa GroupDraftFinalizationScaffold (mismo lenguaje que el editor
//  normal del Inbox): banner explicativo, monto grande read-only, chip de categoría activo.
//

import SwiftUI
import SwiftData

struct GroupExpenseDraftFinalizationSheet: View {

    // MARK: - Input

    let draft: InboxDraft
    let onApproved: () -> Void

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(CurrencyConverter.self) private var currencyConverter

    // MARK: - State

    @State private var selectedSubcategory: Subcategory? = nil
    @State private var showSubcategorySelector: Bool = false
    @State private var groupName: String = ""
    @State private var resolvedCurrency: String = ""
    @State private var saveErrorMessage: String? = nil
    @State private var showSaveError: Bool = false
    /// Card ouka: el gasto ya no existe (borrado en remoto con la hoja abierta). El «OK» del aviso cierra la hoja, y el
    /// borrador se retira al desaparecer: con la hoja montada, borrarlo la tumbaría.
    @State private var retirementOnClose: GroupExpenseDraftRetirement? = nil
    /// Grupos B (card 5): «Partir» tu parte en líneas.
    @State private var split = GroupDraftSplitState()

    @Query private var accounts: [Account]

    // MARK: - Body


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
        NavigationStack {
            GroupDraftFinalizationScaffold(
                bannerMessage: String(format: L10n.Inbox.GroupExpenseDraft.banner, groupName),
                note: draft.note,
                amount: draft.amount,
                currencyCode: resolvedCurrency,
                date: draft.effectiveDate,
                // Grupos B: el aviso de que tus líneas ya no cuadran dice por qué volvió a la Bandeja.
                hint: draft.isSplitLinesMismatchNotice
                    ? String(format: L10n.Groups.Bridge.draftReasonSplitLinesMismatch, draft.originGroupName ?? groupName)
                    : nil,
                finalizeDisabled: split.isSplitting ? !split.canApprove(accounts: accounts) : selectedSubcategory == nil,
                onFinalize: { handleFinalize() },
                accessory: split.isSplitting ? AnyView(GroupDraftSplitCard(state: split)) : nil,
                // La subcategoría por elegir sube bajo el monto, como en la hoja B1.
                categorySelector: split.isSplitting ? nil : AnyView(subcategoryChip)
            ) {
                if !split.isSplitting && split.offersSplit {
                    GroupDraftSplitChip { split.start(selectedSubcategoryID: selectedSubcategory?.shortcutID) }
                }
            }
            .navigationTitle(L10n.Inbox.GroupExpenseDraft.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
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

    // MARK: - Actions

    private func loadMetadata() {
        // Group name desde zoneID.
        if let zoneID = draft.splitGroupZoneID {
            let groupDesc = FetchDescriptor<SplitGroup>(
                predicate: #Predicate { $0.cloudKitZoneID == zoneID }
            )
            groupName = (try? modelContext.fetch(groupDesc).first?.name) ?? ""
        }
        // Currency desde el SplitExpense origen (cachedCurrencyCode no se popula al crear el draft).
        // SwiftData no soporta `$0.id.uuidString == String` con tipos valor — convertir antes.
        if let splitID = draft.splitExpenseID, let splitUUID = UUID(uuidString: splitID) {
            let expenseDesc = FetchDescriptor<SplitExpense>(
                predicate: #Predicate { $0.id == splitUUID }
            )
            resolvedCurrency = (try? modelContext.fetch(expenseDesc).first?.currencyCode) ?? ""
        }
    }

    private func handleFinalize() {
        // Con «Partir»: varias líneas van como receta; una sola línea de gasto se aprueba como siempre, con su categoría.
        let splitLines = split.isSplitting ? split.approvalLines : nil
        let subcategory = split.isSplitting && splitLines == nil
            ? split.draftSubcategory(context: modelContext) : selectedSubcategory
        if splitLines == nil {
            guard let subcategory else { return }
            draft.subcategory = subcategory
        }
        do {
            _ = try DraftService.shared.approveDraft(draft, currencyConverter: currencyConverter, splitLines: splitLines)
            DS.Haptic.success()
            onApproved()
            dismiss()
        } catch {
            #if DEBUG
            print("GroupExpenseDraftFinalizationSheet: approve failed: \(error)")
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

    /// Al desaparecer la hoja, y solo tras `groupExpenseTargetMissing`: el servicio vuelve a medir antes de borrar.
    private func retireDraftOnClose() {
        guard let retirement = retirementOnClose else { return }
        retirementOnClose = nil
        do {
            try DraftService.shared.retireGroupExpenseDraft(draft, after: retirement)
        } catch {
            #if DEBUG
            print("GroupExpenseDraftFinalizationSheet: retire failed: \(error)")
            #endif
        }
    }
}
