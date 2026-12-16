//
//  GroupOpeningBalanceDetailSheet.swift
//  Yala
//
//  Detalle read-only de un saldo inicial (deuda de apertura). Detent medium
//  (iPhone) / large (iPad). El owner puede Editar (sube el editor vía el onDismiss
//  del padre) o Eliminar; un no-owner solo ve el vistazo, sin acciones.
//  Espejo simplificado de GroupExpenseDetailSheet.
//

import SwiftData
import SwiftUI

struct GroupOpeningBalanceDetailSheet: View {
    private static let dateFormatter = AppLocale.dateFormatter(dateFormat: "d MMM yyyy")

    private static let rowIconWidth: CGFloat = 20

    let expense: SplitExpense
    /// memberID del deudor (la única share del saldo inicial).
    let debtorMemberID: String?
    let memberNameLookup: [String: String]
    /// El dueño o un admin que puede escribir en el grupo (card yd2w): enseña Editar y Eliminar.
    let canManage: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showDeleteConfirm = false
    /// Lo que la hoja pinta del saldo inicial, copiado al crearla. «Eliminar» lo borra del todo (`onDelete`) y la hoja
    /// sigue presentada mientras baja: en iOS 27.x leer un modelo borrado aborta (card 1w89).
    @State private var shownAtOpen: Shown

    /// El saldo inicial vivo mientras se puede leer (un cambio que llega por sync se sigue viendo); borrado, la copia.
    private var shown: Shown {
        !expense.isDeleted && expense.modelContext != nil ? Shown(reading: expense) : shownAtOpen
    }

    /// Lo que se ve del saldo inicial.
    struct Shown {
        let amount: Double
        let currencyCode: String
        let paidByMemberID: String
        let date: Date

        /// Mira antes de leer: quien presenta la hoja puede volver a crearla con el saldo ya borrado (manda el `@State`
        /// de la primera vez, pero el `init` corre igual).
        init(reading expense: SplitExpense) {
            guard !expense.isDeleted, expense.modelContext != nil else {
                self.init(amount: 0, currencyCode: "", paidByMemberID: "", date: .distantPast)
                return
            }
            self.init(
                amount: expense.amount, currencyCode: expense.currencyCode,
                paidByMemberID: expense.paidByMemberID, date: expense.date)
        }

        init(amount: Double, currencyCode: String, paidByMemberID: String, date: Date) {
            self.amount = amount
            self.currencyCode = currencyCode
            self.paidByMemberID = paidByMemberID
            self.date = date
        }
    }

    init(
        expense: SplitExpense,
        debtorMemberID: String?,
        memberNameLookup: [String: String],
        canManage: Bool,
        onEdit: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.expense = expense
        self.debtorMemberID = debtorMemberID
        self.memberNameLookup = memberNameLookup
        self.canManage = canManage
        self.onEdit = onEdit
        self.onDelete = onDelete
        _shownAtOpen = State(initialValue: Shown(reading: expense))
    }

    private var detent: PresentationDetent {
        usesLargeSheets ? .large : .medium
    }

    private var debtorName: String {
        debtorMemberID.flatMap { memberNameLookup[$0] } ?? "?"
    }

    private var creditorName: String {
        memberNameLookup[shown.paidByMemberID] ?? "?"
    }

    var body: some View {
        detailContent
            .presentationDetents([detent])
            .presentationDragIndicator(.hidden)
    }

    private var detailContent: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.lg) {
                    hero
                    detailsCard
                    if canManage {
                        deleteButton
                    }
                }
                .padding(.horizontal, DS.Spacing.xl)
                .padding(.top, DS.Spacing.md)
                .padding(.bottom, DS.Spacing.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                    .accessibilityIdentifier("group_opening_balance_detail_close")
                }
                if canManage {
                    ToolbarItem(placement: .topBarTrailing) {
                        YalaToolbarTextButton(L10n.Action.edit) {
                            onEdit()
                        }
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.primary)
                        .accessibilityIdentifier("group_opening_balance_detail_edit")
                    }
                }
            }
            .yalaScreenBackground(.partialSheet)
            .confirmationDialog(
                L10n.Action.delete,
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(L10n.Action.delete, role: .destructive) {
                    onDelete()
                    dismiss()
                }
                .accessibilityIdentifier("group_opening_balance_detail_delete_confirm")
                // Lote 13: sin esta salida el diálogo solo se cerraba tocando fuera. Sin `role: .cancel`: con él,
                // el diálogo (sale como popover en iOS 26) no la pinta (.claude/rules/swiftui-ds.md).
                Button(L10n.Common.cancel) {}
            }
        }
        .accessibilityIdentifier("group_opening_balance_detail_sheet")
    }

    private var hero: some View {
        VStack(spacing: DS.Spacing.xs) {
            HStack(spacing: DS.Spacing.sm) {
                ZStack {
                    Circle()
                        .fill(Color(.secondaryLabel))
                        .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)
                    Image(systemName: "arrow.left.arrow.right")
                        .font(DS.Typography.label)
                        .foregroundStyle(.white)
                        .accessibilityHidden(true)
                }

                AmountText(
                    value: shown.amount,
                    currencyCode: shown.currencyCode,
                    font: DS.Typography.largeTitle,
                    secondaryFont: DS.Typography.body,
                    tint: .primary,
                    forceFullPrecision: true
                )
            }

            Text(L10n.Groups.OpeningBalance.entryDescription)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var detailsCard: some View {
        VStack(spacing: DS.Spacing.none) {
            detailRow(icon: "arrow.up.circle", label: L10n.Groups.OpeningBalance.debtorLabel, value: debtorName)
            detailRow(icon: "arrow.down.circle", label: L10n.Groups.OpeningBalance.creditorLabel, value: creditorName)
            detailRow(
                icon: "calendar",
                label: L10n.Groups.OpeningBalance.dateLabel,
                value: Self.dateFormatter.string(from: shown.date)
            )
        }
        .padding(.vertical, DS.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                .fill(.thCard)
        )
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteConfirm = true
        } label: {
            Label(L10n.Action.delete, systemImage: "trash")
                .font(DS.Typography.label)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.FormRow.paddingV)
        }
        .accessibilityIdentifier("group_opening_balance_detail_delete")
    }

    private func detailRow(icon: String, label: String, value: String) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.xs) {
            Image(systemName: icon)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : Self.rowIconWidth)
                .accessibilityHidden(true)

            Text(label)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            Text(value)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
    }
}
