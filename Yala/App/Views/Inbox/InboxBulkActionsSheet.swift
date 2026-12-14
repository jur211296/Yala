//
//  InboxBulkActionsSheet.swift
//  Yala
//
//  Sheet para acciones en lote sobre drafts seleccionados.
//  Fase 8: Registro Inteligente - Subfase 8.2
//

import SwiftData
import SwiftUI

// MARK: - Bulk Action Option

enum InboxBulkOption: String, Identifiable {
    case account
    case subcategory
    case approve
    case reject
    case delete
    case returnToPending

    var id: String { rawValue }

    var title: String {
        switch self {
        case .account: return L10n.Settings.accounts
        case .subcategory: return L10n.Transaction.subcategory
        case .approve: return L10n.Inbox.approve
        case .reject: return L10n.Inbox.reject
        case .delete: return L10n.Inbox.delete
        case .returnToPending: return L10n.Inbox.returnToPending
        }
    }

    var icon: String {
        switch self {
        case .account: return "building.columns"
        case .subcategory: return "folder"
        case .approve: return "checkmark.circle"
        case .reject: return "xmark.circle"
        case .delete: return "trash"
        case .returnToPending: return "arrow.uturn.backward"
        }
    }

    var iconColor: Color {
        switch self {
        case .account: return DS.Semantic.infoForeground
        case .subcategory: return DS.Semantic.infoForeground
        case .approve: return DS.Semantic.successForeground
        case .reject: return DS.Semantic.warningForeground
        case .delete: return DS.Semantic.errorForeground
        case .returnToPending: return DS.Semantic.undoForeground
        }
    }
}

// MARK: - Inbox Bulk Actions Sheet

struct InboxBulkActionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(DraftService.self) private var draftService

    let selectedDrafts: [InboxDraft]
    let filter: InboxFilter
    let onComplete: () -> Void

    /// Callback for navigating to Records tab
    var onNavigateToRecords: (() -> Void)?

    private var availableOptions: [InboxBulkOption] {
        switch filter {
        case .pending, .fromAI:
            return [.account, .subcategory, .approve, .reject, .delete]
        case .archived:
            return [.returnToPending, .delete]
        case .avisos:
            return []
        }
    }

    // Sheet navigation state
    @State private var showAccountSelector = false
    @State private var showSubcategorySelector = false
    @State private var showDeleteConfirmation = false

    // Track applied changes
    @State private var appliedChanges: Set<InboxBulkOption> = []

    // Selected values
    @State private var selectedAccount: Account?
    @State private var selectedSubcategory: Subcategory?

    // Bulk approve success
    @State private var showBulkSuccessView = false
    @State private var bulkApprovedCount = 0
    @State private var bulkApprovedSummary = InboxBulkApproveSummaryLogic.Summary(total: nil, currencyCode: nil, accountName: nil)
    @State private var bulkLeftoverLine: String?
    /// Lo que «Aprobar» dejó en la Bandeja por posible duplicado (lote 03 de las necesarias 2.3).
    @State private var bulkDuplicatesLine: String?

    private var approveableCount: Int {
        selectedDrafts.count(where: { $0.isReadyToApprove })
    }

    var body: some View {
        NavigationStack {
            Group {
                if showBulkSuccessView {
                    InboxBulkApproveSuccessView(
                        approvedCount: bulkApprovedCount,
                        summary: bulkApprovedSummary,
                        leftoverLine: bulkLeftoverLine,
                        duplicatesLine: bulkDuplicatesLine,
                        onViewRecords: {
                            onNavigateToRecords?()
                            finishEditing()
                        },
                        onBackToInbox: {
                            finishEditing()
                        }
                    )
                } else {
                    ZStack {
                        ScrollView {
                            VStack(spacing: DS.Spacing.xxl) {
                                // Header with count
                                Text(L10n.Inbox.selectedCount(selectedDrafts.count))
                                    .font(DS.Typography.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                // Options list
                                SectionBox(title: "") {
                                    VStack(spacing: DS.Spacing.none) {
                                        ForEach(Array(availableOptions.enumerated()), id: \.element.id) { index, option in
                                            if index > 0 {
                                                SubsectionDivider()
                                            }

                                            bulkOptionRow(option)
                                        }
                                    }
                                }

                                // Applied changes summary
                                if !appliedChanges.isEmpty {
                                    appliedChangesSummary
                                }
                            }
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.vertical, DS.Spacing.xxl)
                        }
                    }
                    .yalaScreenBackground(.subtle)
                    .navigationTitle(L10n.Action.edit)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                                finishEditing()
                            }
                        }

                        if !appliedChanges.isEmpty {
                            ToolbarItem(placement: .topBarTrailing) {
                                YalaToolbarTextButton(L10n.Action.done) {
                                    finishEditing()
                                }
                                .fontWeight(.semibold)
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $showAccountSelector) {
                AccountSelectorSheet(selectedAccount: $selectedAccount)
                    .onDisappear {
                        if let account = selectedAccount {
                            applyAccountChange(account)
                        }
                    }
            }
            .sheet(isPresented: $showSubcategorySelector) {
                SubcategorySelectorSheet(
                    selectedSubcategory: $selectedSubcategory,
                    transactionType: selectedDrafts.allSatisfy({ ($0.amount ?? 0) > 0 }) ? .income : .expense
                )
                .onDisappear {
                    if let subcategory = selectedSubcategory {
                        applySubcategoryChange(subcategory)
                    }
                }
            }
            .alert(L10n.Alert.confirmDelete, isPresented: $showDeleteConfirmation) {
                Button(L10n.Action.cancel, role: .cancel) {}
                Button(L10n.Action.delete, role: .destructive) {
                    deleteSelected()
                }
            } message: {
                Text(L10n.Inbox.deleteConfirmMessage(selectedDrafts.count))
            }
        }

    }

    // MARK: - Option Row

    private func bulkOptionRow(_ option: InboxBulkOption) -> some View {
        let isApplied = appliedChanges.contains(option)
        let isDisabled = option == .approve && approveableCount == 0

        return Button {
            handleOptionTap(option)
        } label: {
            HStack(spacing: DS.Spacing.md) {
                // Icon
                Circle()
                    .fill(option.iconColor.opacity(0.15))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Image(systemName: option.icon)
                            .font(DS.Typography.body).fontWeight(.medium)
                            .foregroundStyle(option.iconColor)
                    )

                // Title with subtitle for approve
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(option.title)
                        .font(DS.Typography.body)
                        .foregroundStyle(isDisabled ? .tertiary : .primary)

                    if option == .approve && approveableCount < selectedDrafts.count {
                        Text(L10n.Inbox.approveableCount(approveableCount, selectedDrafts.count))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                // Applied checkmark or chevron
                if isApplied {
                    Image(systemName: "checkmark.circle.fill")
                        .font(DS.Typography.body)
                        .foregroundStyle(DS.Semantic.successForeground)
                } else if !isDisabled {
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.labelSmall.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.FormRow.paddingV)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityHint(isDisabled ? L10n.Accessibility.noDraftsToApprove : "")
    }

    // MARK: - Applied Changes Summary

    private var appliedChangesSummary: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(DS.Semantic.successForeground)

            Text(L10n.BulkEdit.successMessage)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Semantic.successBackground)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    // MARK: - Actions

    private func handleOptionTap(_ option: InboxBulkOption) {
        switch option {
        case .account:
            selectedAccount = nil
            showAccountSelector = true
        case .subcategory:
            selectedSubcategory = nil
            showSubcategorySelector = true
        case .approve:
            approveSelected()
        case .reject:
            rejectSelected()
        case .delete:
            showDeleteConfirmation = true
        case .returnToPending:
            returnToPendingSelected()
        }
    }

    private func applyAccountChange(_ account: Account) {
        draftService.setContext(modelContext)
        do {
            try draftService.bulkUpdateAccount(selectedDrafts, account: account)
            appliedChanges.insert(.account)
        } catch {
            #if DEBUG
            print("InboxBulkActionsSheet: Error applying account: \(error)")
            #endif
        }
    }

    private func applySubcategoryChange(_ subcategory: Subcategory) {
        draftService.setContext(modelContext)
        do {
            try draftService.bulkUpdateSubcategory(selectedDrafts, subcategory: subcategory)
            appliedChanges.insert(.subcategory)
        } catch {
            #if DEBUG
            print("InboxBulkActionsSheet: Error applying subcategory: \(error)")
            #endif
        }
    }

    private func approveSelected() {
        draftService.setContext(modelContext)
        // Lo elegido que no se puede guardar se queda en pendientes; la pantalla final lo dice (UX 2.2 · L4-7).
        bulkLeftoverLine = InboxSaveReadyLogic.leftoverLine(selectedDrafts.filter { !$0.isReadyToApprove })
        do {
            let outcome = try draftService.bulkApproveOutcome(
                selectedDrafts,
                currencyConverter: currencyConverter
            )
            let transactions = outcome.transactions
            appliedChanges.insert(.approve)
            bulkDuplicatesLine = InboxBulkDuplicatesLogic.skippedLine(outcome.skippedAsPossibleDuplicate)

            // Show bulk success view
            // También con nada guardado si algo se quedó por parecido: la pantalla final lo dice (antes no salía nada).
            if InboxBulkDuplicatesLogic.showsSummary(saved: transactions.count, skipped: outcome.skippedAsPossibleDuplicate) {
                bulkApprovedCount = transactions.count
                bulkApprovedSummary = InboxBulkApproveSummaryLogic.summary(
                    of: transactions.map {
                        .init(amount: $0.amount, currencyCode: $0.currencyCode, accountName: $0.account?.name)
                    }
                )
                dsWithAnimation(reduceMotion) {
                    showBulkSuccessView = true
                }
            }
        } catch {
            #if DEBUG
            print("InboxBulkActionsSheet: Error approving drafts: \(error)")
            #endif
        }
    }

    private func rejectSelected() {
        draftService.setContext(modelContext)
        do {
            try draftService.bulkReject(selectedDrafts)
            appliedChanges.insert(.reject)
            finishEditing()
        } catch {
            #if DEBUG
            print("InboxBulkActionsSheet: Error rejecting drafts: \(error)")
            #endif
        }
    }

    private func deleteSelected() {
        draftService.setContext(modelContext)
        do {
            try draftService.bulkDelete(selectedDrafts)
            appliedChanges.insert(.delete)
            finishEditing()
        } catch {
            #if DEBUG
            print("InboxBulkActionsSheet: Error deleting drafts: \(error)")
            #endif
        }
    }

    private func returnToPendingSelected() {
        draftService.setContext(modelContext)
        do {
            try draftService.bulkReturnToPending(selectedDrafts)
            appliedChanges.insert(.returnToPending)
            finishEditing()
        } catch {
            #if DEBUG
            print("InboxBulkActionsSheet: Error returning drafts to pending: \(error)")
            #endif
        }
    }

    private func finishEditing() {
        onComplete()
        dismiss()
    }
}

#Preview {
    InboxBulkActionsSheet(
        selectedDrafts: [],
        filter: .pending,
        onComplete: {}
    )
}
