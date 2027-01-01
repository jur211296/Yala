//
//  InboxDraftRowView.swift
//  Yala
//
//  Fila individual para drafts en la bandeja de entrada.
//  Fase 8: Registro Inteligente
//

import SwiftData
import SwiftUI

struct InboxDraftRowView: View {
    let draft: InboxDraft
    let currencyCode: String
    var isSelectionMode: Bool = false
    var isSelected: Bool = false
    /// «Ya registrado el 15 oct · Descartar / Guardar igual» (Bandeja sin duplicados, lote 3): solo en la lista de
    /// pendientes y fuera del modo selección. Sin él, la fila de siempre.
    var alreadyRecorded: InboxAlreadyRecorded?
    var onDiscard: () -> Void = {}
    var onSaveAnyway: () -> Void = {}
    let onTap: () -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.tagCatalog) private var tagCatalog
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var modelContext
    /// UX 2.2 · L13-12: el borrador de un pago de grupo sin descripción se nombra («Pago a Ana · Viaje a Cusco»).
    @State private var settlementName: String?

    var body: some View {
        // La fila observa su `InboxDraft` y puede volver a pintarse con él ya borrado (bajo una hoja, en la animación de
        // salida, o borrado por otro camino): entonces no se lee nada de él, ni la etiqueta ni el identificador. Leerlo
        // aborta la app (crash de TestFlight 2.2 (2), card f8rj).
        if draft.isReadableInInbox {
            if let alreadyRecorded {
                recordedRow(alreadyRecorded)
            } else {
                row
            }
        }
    }

    private var row: some View {
        Button(action: onTap) {
            rowContent
                .padding(.vertical, DS.ListRow.paddingV)
                .padding(.horizontal, DS.ListRow.paddingH)
                .background(cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
                .shadow(
                    color: Color.black.opacity(theme.shadowOpacity),
                    radius: 6,
                    x: 0,
                    y: 3
                )
        }
        .buttonStyle(.plain)
        .modifier(rowIdentity)
    }

    /// La fila con «Ya registrado» debajo, en la misma tarjeta. Los dos botones van fuera del botón de la fila: dentro de
    /// su etiqueta no existirían para VoiceOver ni para XCUITest. Cada uno con su estilo, o la fila entera tocaría.
    private func recordedRow(_ recorded: InboxAlreadyRecorded) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onTap) {
                rowContent
                    .padding(.top, DS.ListRow.paddingV)
                    .padding(.bottom, DS.Spacing.sm)
                    .padding(.horizontal, DS.ListRow.paddingH)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(rowIdentity)

            InboxAlreadyRecordedFooter(recorded: recorded, onDiscard: onDiscard, onSaveAnyway: onSaveAnyway)
                .padding(.horizontal, DS.ListRow.paddingH)
                .padding(.bottom, DS.ListRow.paddingV)
        }
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
        .shadow(color: Color.black.opacity(theme.shadowOpacity), radius: 6, x: 0, y: 3)
    }

    private var rowIdentity: InboxDraftRowIdentity {
        InboxDraftRowIdentity(label: accessibilityText, identifier: "inbox_draft_row_\(draft.note)",
                              draft: draft, settlementName: $settlementName, modelContext: modelContext)
    }

    private var rowContent: some View {
            // A tamaños de accesibilidad el importe baja bajo el concepto (`AdaptiveRowStack`), como en
            // `RecordRowView`: en fila se cortaba («S/-…50»). Apilada, icono y texto quedan juntos en su propia fila.
            AdaptiveRowStack(spacing: DS.ListRow.spacing, stackedSpacing: DS.Spacing.sm) {
                // Selection circle (only in selection mode)
                if isSelectionMode {
                    selectionCircle
                }

                // Icon: status-based for archived, subcategory-based for complete pending, source for incomplete
                leadingIcon

                // Text content - different layout based on completeness
                VStack(alignment: .leading, spacing: 3) { // DS: intentional non-token value
                    if draft.hasAllRequiredFields {
                        // Complete draft: show like RecordRowView
                        completeContentView
                    } else {
                        // Incomplete draft: show missing fields
                        incompleteContentView
                    }
                }
            } trailing: {
                // Amount column
                amountColumn
            }
    }

    /// La descripción que se enseña: la del borrador, el nombre del pago de grupo (L13-12) o «Sin descripción».
    private var shownNote: String {
        if !draft.note.isEmpty { return draft.note }
        return settlementName ?? L10n.Inbox.noDescription
    }

    /// La etiqueta de siempre y, en el aviso de importe cambiado, su segunda línea: sin ella VoiceOver no dice qué cambió.
    private var accessibilityText: String {
        let origin = draft.joinedSources.map { L10n.BandejaUnir.llegoPor(fuentes: $0.map(\.name).joined(separator: ", ")) }
            ?? draft.sourceDisplayName
        var base = L10n.Accessibility.draftRow(shownNote, draft.amount.map { appPreferences.currency(shownAmount($0), currencyCode: currencyCode) } ?? L10n.Inbox.noAmount, L10n.Inbox.status(draft.status)) + ", " + origin
        if let before = draft.plannedEstimateBeforeText { base += ", " + L10n.BandejaUnir.antesEstimado(before) }
        if let installments { base += ", " + CuotasChipText.valor(installments) }
        guard let detail = settlementAmountChangeDetail else { return base }
        return "\(base), \(detail)"
    }

    /// Un borrador marcado como transferencia (YAL-362) dice entre qué cuentas va: «BCP → Ahorros». Sin la cuenta de
    /// enfrente en este teléfono, la cuenta de siempre.
    private var transferAccountsText: String? {
        guard draft.status == .pending, draft.subcategory?.systemRole == .transfer, let account = draft.account,
              let other = DraftService.transferCounterparty(of: draft, in: modelContext) else { return nil }
        let isOutflow = BandejaATransferenciaLogic.borradorEsSalida(importe: draft.amount ?? -1)
        return isOutflow ? "\(account.name) → \(other.name)" : "\(other.name) → \(account.name)"
    }

    // MARK: - Complete Content View (like RecordRowView)

    @ViewBuilder
    private var completeContentView: some View {
        // Use display properties that fall back to cached values
        // El aviso de importe cambiado no lleva cuenta ni categoría: las lee de la transacción, por la marca.
        let noticeSubcategory = draft.settlementAmountChangeSubcategory(in: modelContext)
        let subcategoryName = (draft.isSettlementAmountChangeNotice ? noticeSubcategory?.name : draft.displaySubcategoryName)
            ?? L10n.Common.uncategorized
        let accountName = (draft.isSettlementAmountChangeNotice
            ? draft.settlementAmountChangeTarget(in: modelContext)?.transaction.account?.name
            : transferAccountsText ?? draft.displayAccountName) ?? ""

        // Line 1: Note (primary text) OR Subcategory (if no note)
        if !draft.note.isEmpty {
            Text(draft.note)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .lineLimit(conceptLineLimit)

            // Line 2: Subcategory • Account (el aviso de importe cambiado: la cuenta y lo que tiene ahora)
            Text(settlementAmountChangeDetail ?? "\(subcategoryName) • \(accountName)")
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        } else {
            // Fallback: Line 1 = Subcategory
            Text(subcategoryName)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .lineLimit(1)

            // Line 2: Account name (el aviso de importe cambiado la enseña siempre: dice qué cambió)
            if let detail = settlementAmountChangeDetail {
                Text(detail)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            } else if !accountName.isEmpty {
                Text(accountName)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }

        // Line 3: Tags (if any) - only for pending drafts (archived may have invalid tag references)
        if draft.status == .pending {
            let resolvedTags = TagDisplayResolver.tags(for: draft, catalog: tagCatalog, order: appPreferences.tagsSortOrderNames)
            if !resolvedTags.isEmpty {
                tagsRow(resolvedTags)
            }
        }

        originLabel
    }

    /// De dónde llegó el borrador (UX 2.2 · L4-8): «¿de dónde salió esto?» es lo primero que se pregunta ante un gasto
    /// que no se apuntó a mano. Antes solo la fila incompleta enseñaba su origen, y solo con un icono.
    ///
    /// Un pendiente que la Bandeja unió (lote 3 de la Bandeja sin duplicados) enseña una cápsula por fuente, en el orden
    /// en que llegaron: «Apple Pay · Aviso de BCP · Correo». Si no caben en una línea, una debajo de otra.
    @ViewBuilder
    private var originLabel: some View {
        // Lote 4: el estimado de un pago planificado que tomó el cargo real («Antes S/ 120.00 estimado»).
        if let before = draft.plannedEstimateBeforeText {
            Text(L10n.BandejaUnir.antesEstimado(before))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityIdentifier("inbox_draft_estimated_before")
        }
        if let sources = draft.joinedSources {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.xs) {
                    ForEach(Array(sources.enumerated()), id: \.offset) { _, source in
                        originCapsule(name: source.name, icon: source.icon)
                    }
                }
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    ForEach(Array(sources.enumerated()), id: \.offset) { _, source in
                        originCapsule(name: source.name, icon: source.icon)
                    }
                }
            }
            .accessibilityIdentifier("inbox_draft_sources")
        } else {
            originCapsule(name: draft.sourceDisplayName, icon: draft.sourceIcon)
        }
        // La compra que la conciliación mandó en cuotas (YAL-747): sin esto solo se veía al abrirla.
        if let installments {
            originCapsule(name: CuotasChipText.valor(installments), icon: "creditcard.and.123",
                          identifier: "inbox_draft_installments")
        }
        // Lo que propuso Yala IA en un aviso del banco o un Apple Pay (2.3), mientras siga puesto (`AvisoBancoSugeridos`).
        if showsAISuggestion {
            aiSuggestionCapsule
        }
    }

    /// ¿Enseña «Sugerido por Yala IA»? Solo pendiente y solo si la cuenta o la categoría que propuso la IA siguen puestas.
    private var showsAISuggestion: Bool {
        AvisoBancoSugeridos.enseña(en: draft)
    }

    private var aiSuggestionCapsule: some View {
        HStack(spacing: DS.Spacing.xxs) {
            Image(systemName: "sparkles")
                .font(DS.Typography.captionSmall)
                .accessibilityHidden(true)
            Text(L10n.AvisoBanco.sugeridoIA)
                .font(DS.Typography.captionSmall)
                .lineLimit(1)
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xxs)
        .background(Capsule().fill(Color.secondary.opacity(0.12)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("inbox_draft_ai_suggested")
    }

    /// En cuántas cuotas entrará al aprobarla; `nil` si va de una sola vez.
    private var installments: Int? { CuotasDelBorrador.de(draft)?.cuotas }

    private func originCapsule(name: String, icon: String, identifier: String = "inbox_draft_origin") -> some View {
        HStack(spacing: DS.Spacing.xxs) {
            Image(systemName: icon)
                .font(DS.Typography.captionSmall)
                .accessibilityHidden(true)
            Text(name)
                .font(DS.Typography.captionSmall)
                .lineLimit(1)
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xxs)
        .background(Capsule().fill(Color.secondary.opacity(0.12)))
        .accessibilityIdentifier(identifier)
    }

    /// Segunda línea del aviso de importe cambiado: la cuenta de la transacción y lo que tiene ahora, leídos por la marca
    /// (`InboxDraft.settlementAmountChangeTarget(in:)`), no por el aviso, que no lleva cuenta. Pendiente y archivado: el
    /// archivado lo lee igual, porque rechazar el aviso no toca la marca. `nil` si no es un aviso.
    private var settlementAmountChangeDetail: String? {
        guard draft.isSettlementAmountChangeNotice else { return nil }
        let transaction = draft.settlementAmountChangeTarget(in: modelContext)?.transaction
        let inAccount = transaction.map {
            appPreferences.currency(abs($0.amount), currencyCode: $0.currencyCode, forceFullPrecision: true)
        }
        return Self.amountChangeDetail(status: draft.status, accountName: transaction?.account?.name, inAccount: inAccount)
    }

    /// **Qué dice la segunda línea del aviso de importe cambiado.** Pendiente: «Banco · tienes S/ 25.00». Archivado, lleva
    /// delante «Cambió el monto»: sin él, el aviso que la persona dejó como estaba se leía como un pago rechazado (ticket
    /// `settlement-amount-change-notice-archived-row-reads-as-a-rejected-payment`). Sin transacción que leer, solo el título.
    static func amountChangeDetail(status: DraftStatus, accountName: String?, inAccount: String?) -> String {
        let title = L10n.Inbox.GroupSettlementAmountChange.title
        guard let accountName, let inAccount else { return title }
        let detail = L10n.Inbox.GroupSettlementAmountChange.rowDetail(accountName, inAccount)
        return status == .pending ? detail : "\(title) · \(detail)"
    }

    /// Una línea a los tamaños normales; dos a los de accesibilidad, donde el concepto ya tiene la fila entera.
    private var conceptLineLimit: Int { dynamicTypeSize.isAccessibilitySize ? 2 : 1 }

    // MARK: - Incomplete Content View

    @ViewBuilder
    private var incompleteContentView: some View {
        // Line 1: Note or placeholder
        Text(shownNote)
            .font(DS.Typography.label)
            .foregroundStyle(draft.note.isEmpty && settlementName == nil ? .secondary : .primary)
            .lineLimit(conceptLineLimit)

        // Un ingreso con el gasto elegido (YAL-926): su categoría la pone el gasto.
        if let gasto = DraftService.gastoApuntado(de: draft, in: modelContext) {
            Text(DevolucionesEIngresoText.nombre(de: TarjetaDevolucionView.nombre(de: gasto)))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(conceptLineLimit)
                .accessibilityIdentifier("inbox_draft_refund")
        }

        // Line 2: Missing fields indicators
        if !draft.camposQueFaltan.isEmpty {
            missingFieldsRow
        }

        originLabel

        // Line 3: Date
        Text(formattedDate)
            .font(DS.Typography.caption)
            .foregroundStyle(.tertiary)
    }

    // MARK: - Amount Column

    /// Con «Solo gastos», un gasto sin «-»: todo lo que se ve es gasto (lote E de la auditoría 2.4).
    private func shownAmount(_ amount: Double) -> Double {
        SoloGastosPulidoLogic.shownAmount(
            amount, isExpense: amount < 0, isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode)
    }

    private var amountColumn: some View {
        VStack(alignment: .trailingUnlessStacked(dynamicTypeSize), spacing: DS.Spacing.xs) {
            if let amount = draft.amount {
                AmountText(
                    value: shownAmount(amount),
                    currencyCode: currencyCode,
                    font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                    tint: .color(Color.amountTint(isIncome: amount >= 0)),
                    forceFullPrecision: true
                )
            } else {
                Text(L10n.Inbox.noAmount)
                    .font(DS.Typography.label)
                    .foregroundStyle(.secondary)
            }

            // Date for complete drafts, confidence for incomplete
            if draft.hasAllRequiredFields {
                Text(formattedDate)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
            } else if let confidence = draft.confidenceAmount, confidence < 0.7 {
                // Confidence indicator for incomplete drafts with low confidence
                HStack(spacing: DS.Spacing.xxs) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(DS.Typography.captionSmall)
                    Text("\(Int(confidence * 100))%")
                        .font(DS.Typography.captionSmall)
                }
                .foregroundStyle(DS.Semantic.warningForeground)
            }
        }
    }

    // MARK: - Tags Row

    private func tagsRow(_ tags: [Tag]) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            ForEach(Array(tags.prefix(3)), id: \.persistentModelID) { tag in
                Text(tag.name)
                    .font(DS.Typography.labelTiny)
                    .foregroundStyle(Color.contrastingText(for: Color(hex: tag.colorHex)))
                    .padding(.horizontal, DS.Spacing.sm)
                    .padding(.vertical, DS.Spacing.xxs)
                    .background(
                        Capsule()
                            .fill(Color(hex: tag.colorHex))
                    )
            }

            if tags.count > 3 {
                Text("+\(tags.count - 3)")
                    .font(DS.Typography.labelTiny)
                    .foregroundStyle(.secondary)
            }
        }
    }


    // MARK: - Card Background

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
            .fill(.thCard)
    }

    // MARK: - Selection Circle

    private var selectionCircle: some View {
        ZStack {
            Circle()
                .stroke(
                    isSelected ? theme.accent : Color.secondary.opacity(0.3),
                    lineWidth: 2
                )
                .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)

            if isSelected {
                Circle()
                    .fill(theme.accent)
                    .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)

                Image(systemName: "checkmark")
                    .font(DS.Typography.badgeLabel)
                    .foregroundStyle(.thOnAccent)
            }
        }
    }

    // MARK: - Leading Icon

    @ViewBuilder
    private var leadingIcon: some View {
        switch draft.status {
        case .approved:
            // Show green check or warning if transaction was deleted
            if draft.wasTransactionDeleted {
                // Transaction was deleted - show warning icon
                ZStack {
                    Circle()
                        .fill(DS.Semantic.warningBackground)
                        .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)

                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(DS.Typography.label)
                        .foregroundStyle(DS.Semantic.warningForeground)
                }
            } else {
                // Normal approved - show green check
                ZStack {
                    Circle()
                        .fill(DS.Semantic.successBackground)
                        .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)

                    Image(systemName: "checkmark.circle.fill")
                        .font(DS.Typography.label)
                        .foregroundStyle(DS.Semantic.successForeground)
                }
            }

        case .rejected:
            // Show red X
            ZStack {
                Circle()
                    .fill(DS.Semantic.errorBackground)
                    .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)

                Image(systemName: "xmark.circle.fill")
                    .font(DS.Typography.label)
                    .foregroundStyle(DS.Semantic.errorForeground)
            }

        case .pending:
            // For pending: show subcategory icon if complete, source icon if incomplete
            if draft.hasAllRequiredFields {
                // Complete: show subcategory icon with category color (like RecordRowView)
                // Use display properties that fall back to cached values
                // El aviso de importe cambiado, con la categoría de la transacción que ajusta (por la marca).
                let noticeSubcategory = draft.settlementAmountChangeSubcategory(in: modelContext)
                let colorHex = draft.isSettlementAmountChangeNotice
                    ? (noticeSubcategory?.category?.colorHex ?? "#6366F1") : draft.displayCategoryColorHex
                let iconName = draft.isSettlementAmountChangeNotice
                    ? (noticeSubcategory?.iconName ?? noticeSubcategory?.category?.iconName ?? "tag.fill")
                    : draft.displaySubcategoryIcon

                ZStack {
                    Circle()
                        .fill(Color(hex: colorHex))
                        .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)

                    Image(systemName: iconName)
                        .font(DS.Typography.label)
                        .foregroundStyle(.white)
                }
            } else {
                // Incomplete: show source type icon
                ZStack {
                    Circle()
                        .fill(sourceColor.opacity(0.15))
                        .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)

                    Image(systemName: draft.sourceIcon)
                        .font(DS.Typography.label)
                        .foregroundStyle(sourceColor)
                }
            }
        }
    }

    private var sourceColor: Color {
        switch draft.sourceType {
        case .voice:
            return Color.essentialNeed       // amber #F59E0B — input rápido
        case .receiptPhoto, .screenshotList, .screenshotSingle:
            return Color.priorityNeedNew     // purple #8B5CF6 — análisis OCR/foto
        case .emailAlert:
            return theme.accent              // tema — datos externos parseados
        case .scheduledPayment, .subscription:
            return Color.electricIndigo      // indigo brand — recurring
        case .applePay:
            return theme.priorityNeed        // tema — Apple Pay
        case .automation:
            return theme.secondaryText       // neutro
        case .siri:
            return theme.accent              // tema — Siri AI parsed
        case .groupExpense, .groupSettlement:
            return Color.hotPink             // brand pink — grupos
        case .manual:
            return theme.secondaryText       // neutro — draft convertido (FU-02 cleanup)
        case .groupScheduledExpense:
            return Color.hotPink             // brand pink — gasto de grupo recurrente
        case .aiConnector:
            return theme.accent              // tema — lo apuntó la IA de la persona
        case .bankStatement:
            return Color.priorityNeedNew     // purple — lo leyó la IA de un estado de cuenta, como la foto
        case .yalaWeb:
            return theme.accent              // tema — lo apuntó la persona en Yala web
        }
    }

    // MARK: - Missing Fields Row

    private var missingFieldsRow: some View {
        HStack(spacing: DS.Spacing.xs) {
            Text(L10n.Inbox.missingLabel)
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)

            ForEach(draft.camposQueFaltan.prefix(2), id: \.self) { field in
                Text(localizedFieldName(field))
                    .font(DS.Typography.labelTiny)
                    .foregroundStyle(.thPrimaryText)
                    .padding(.horizontal, DS.Spacing.sm)
                    .padding(.vertical, DS.Spacing.xxs)
                    .background(
                        Capsule()
                            .fill(Color.essentialNeed.opacity(0.25))
                    )
            }

            if draft.camposQueFaltan.count > 2 {
                Text("+\(draft.camposQueFaltan.count - 2)")
                    .font(DS.Typography.labelTiny)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func localizedFieldName(_ field: String) -> String {
        InboxDraft.localizedMissingField(field)
    }

    // MARK: - Helpers

    private static let mediumDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        f.locale = AppLocale.current
        return f
    }()

    private var formattedDate: String {
        let date = draft.effectiveDate
        let calendar = Calendar.current

        if calendar.isDateInToday(date) {
            return L10n.Date.today
        } else if calendar.isDateInYesterday(date) {
            return L10n.Date.yesterday
        } else {
            return Self.mediumDateFormatter.string(from: date)
        }
    }
}

// MARK: - La identidad de la fila

/// Lo que la fila de siempre llevaba colgado de su botón: un elemento de accesibilidad con su etiqueta e identificador, y
/// el nombre del pago de grupo sin descripción (L13-12). Igual en la fila sola y en la que lleva «Ya registrado».
private struct InboxDraftRowIdentity: ViewModifier {
    let label: String
    let identifier: String
    let draft: InboxDraft
    @Binding var settlementName: String?
    let modelContext: ModelContext

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .combine)
            .accessibilityLabel(label)
            .accessibilityIdentifier(identifier)
            .task(id: draft.persistentModelID) {
                guard draft.isReadableInInbox, draft.sourceType == .groupSettlement, draft.note.isEmpty,
                      !draft.isSettlementAmountChangeNotice else { return }
                settlementName = GroupSettlementDraftNameResolver.name(for: draft, context: modelContext)
            }
    }
}

// MARK: - «Ya registrado» (Bandeja sin duplicados, lote 3)

/// «Ya registrado el 15 oct · Descartar / Guardar igual», bajo la fila de un pendiente que se parece a un registro ya
/// guardado. Es lo mismo que frenaría «Guardar los listos», dicho antes de intentarlo.
struct InboxAlreadyRecordedFooter: View {
    let recorded: InboxAlreadyRecorded
    let onDiscard: () -> Void
    let onSaveAnyway: () -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // En una fila solo si el aviso cabe entero en una línea; si no, el aviso arriba y los botones debajo.
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.md) {
                notice(singleLine: true)
                Spacer(minLength: 0)
                buttons
            }
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                notice(singleLine: false)
                buttons
            }
        }
    }

    private func notice(singleLine: Bool) -> some View {
        Label {
            Text(L10n.BandejaUnir.yaRegistrado(fecha: recorded.dateText))
                .fixedSize(horizontal: singleLine, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(DS.Semantic.warningForeground)
        }
        .font(DS.Typography.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.BandejaUnir.yaRegistradoDetalle(recorded.summary))
        .accessibilityIdentifier("inbox_already_recorded")
    }

    private var buttons: some View {
        HStack(spacing: DS.Spacing.md) {
            Button(L10n.BandejaUnir.descartar, action: onDiscard)
                .buttonStyle(.borderless)
                .accessibilityIdentifier("inbox_already_recorded_discard")
            Button(L10n.BandejaUnir.guardarIgual, action: onSaveAnyway)
                .buttonStyle(.borderless)
                .accessibilityHint(L10n.BandejaUnir.guardarIgualPista)
                .accessibilityIdentifier("inbox_already_recorded_save_anyway")
        }
        .font(DS.Typography.subheadlineEmphasized)
        .foregroundStyle(theme.accentText)
    }
}

// MARK: - «¿Es el mismo gasto?» (Bandeja sin duplicados, lote 3)

/// Dos pendientes que pueden ser el mismo consumo, juntos en una tarjeta: «¿Es el mismo gasto?» con «Es el mismo» y «Son
/// distintos». Cada fila sigue abriendo su borrador.
struct InboxSameExpensePairCard: View {
    let pair: InboxSameExpensePair
    let currencyCode: (InboxDraft) -> String
    let onOpen: (InboxDraft) -> Void
    let onSame: () -> Void
    let onDistinct: () -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        if pair.holder.isReadableInInbox && pair.arriving.isReadableInInbox {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Label(L10n.BandejaUnir.preguntaTitulo, systemImage: "square.on.square")
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("inbox_same_expense_title")

                ForEach(pair.chronological, id: \.persistentModelID) { draft in
                    InboxDraftRowView(draft: draft, currencyCode: currencyCode(draft)) { onOpen(draft) }
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: DS.Spacing.sm) { sameButton; distinctButton }
                    VStack(spacing: DS.Spacing.sm) { sameButton; distinctButton }
                }
            }
            .padding(DS.Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                    .fill(theme.accent.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                    .strokeBorder(theme.accent.opacity(0.35), lineWidth: 1)
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("inbox_same_expense_pair")
        }
    }

    private var sameButton: some View {
        Button(action: onSame) {
            Text(L10n.BandejaUnir.esElMismo)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.md)
                .background(Capsule().fill(theme.accent))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint(L10n.BandejaUnir.esElMismoPista)
        .accessibilityIdentifier("inbox_same_expense_same")
    }

    private var distinctButton: some View {
        Button(action: onDistinct) {
            Text(L10n.BandejaUnir.sonDistintos)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(theme.accentText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.md)
                .background(Capsule().fill(theme.accent.opacity(0.12)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint(L10n.BandejaUnir.sonDistintosPista)
        .accessibilityIdentifier("inbox_same_expense_distinct")
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        Color(.systemBackground).ignoresSafeArea()

        VStack(spacing: DS.Spacing.md) {
            Text("InboxDraftRowView Preview")
                .font(DS.Typography.headline)
        }
        .padding()
    }
}
