//
//  RecordRowView.swift
//  Yala
//
//  Created by Yala - Records Feature.
//

import SwiftData
import SwiftUI

// MARK: - Record Row View

/// Individual record card for the Records list - Card-based design with depth
struct RecordRowView: View {
    let record: TransactionItem
    let currencyCode: String
    let isSelectionMode: Bool
    let isSelected: Bool
    let onTap: () -> Void
    let onToggleSelection: () -> Void
    /// «14 oct 2026» bajo el concepto. Solo el modo duplicados lo pasa, cuando «Fecha» no está entre los criterios
    /// (`RecordsDuplicateLogic.rowDateCaption`): en la lista normal la fecha ya va en la cabecera del día.
    var dateCaption: String? = nil

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.tagCatalog) private var tagCatalog
    @Environment(\.groupNameCatalog) private var groupNameCatalog
    @Environment(\.groupZoneByTransferPair) private var groupZoneByTransferPair
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Borrar desde el editor deja esta fila montada bajo la hoja hasta que la lista recarga (por `dataVersion`), y
        // puede volver a pintarse con el registro ya borrado: leerlo aborta la app. Mismo caso que la Bandeja (card f8rj).
        if record.isDeleted || record.modelContext == nil {
            EmptyView()
        } else if let bolsa = record.refundBagID {
            ConUnionDelGasto(bolsa: bolsa) { row(papel: $0?.papel(de: record)) }
        } else {
            row(papel: nil)
        }
    }

    /// `papel`: qué es este registro en la unión de un gasto con sus devoluciones; `nil` fuera de una.
    private func row(papel: UnionDelGasto.Papel?) -> some View {
        Button {
            if isSelectionMode {
                // Sin háptico aquí: ya vibra el `sensoryFeedback(.selection, trigger: isSelected)` de la marca.
                // Con los dos, cada toque vibraba dos veces (card pjum).
                onToggleSelection()
            } else {
                onTap()
            }
        } label: {
            // A tamaños de accesibilidad el importe baja bajo el concepto (`AdaptiveRowStack`): en fila,
            // un concepto largo lo cortaba. Apilada, icono y texto quedan juntos en su propia fila.
            AdaptiveRowStack(spacing: DS.ListRow.spacing, stackedSpacing: DS.Spacing.sm) {
                // Selection circle (only in selection mode)
                if isSelectionMode {
                    selectionCircle
                }

                // Subcategory icon with category color
                if papel?.gastoDevuelto != nil {
                    IconoDevolucion(lado: DS.ListRow.iconSize)
                } else {
                    subcategoryIcon
                }

                // Text content - reordered: Note, Subcategory • Account
                VStack(alignment: .leading, spacing: 3) { // DS: intentional non-token value
                    // Line 1: Note (primary text) OR Category (if no note)
                    if let note = record.note, !note.isEmpty {
                        Text(note)
                            .font(DS.Typography.label)
                            .foregroundStyle(.primary)
                            .lineLimit(conceptLineLimit)

                        // Line 2: Category • Account (Compact)
                        // En una devolución, de qué gasto es: la cuenta ya no cabría.
                        Text(nombreDeDevolucion(papel) ?? "\(categoryName) • \(displayedAccountName ?? "")")
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(papel?.gastoDevuelto == nil ? 1 : conceptLineLimit)
                    } else {
                        // Fallback: Line 1 = Category
                        Text(nombreDeDevolucion(papel) ?? categoryName)
                            .font(DS.Typography.label)
                            .foregroundStyle(.primary)
                            .lineLimit(conceptLineLimit)

                        // Line 2: Account name
                        if let accountName = displayedAccountName {
                            // Secundario como la línea con nota: en terciario medía 1,7:1 en claro.
                            Text(accountName)
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    if let dateCaption {
                        Text(dateCaption)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    // Line 4: Tags (if any) — resolved via CSV-mirror SSOT + catalog.
                    let resolvedTags = TagDisplayResolver.tags(for: record, catalog: tagCatalog, order: appPreferences.tagsSortOrderNames)
                    if !resolvedTags.isEmpty {
                        tagsRow(resolvedTags)
                    }
                }
            } trailing: {
                // Right column: Amount + Nature
                VStack(alignment: .trailingUnlessStacked(dynamicTypeSize), spacing: DS.Spacing.xs) {
                    // Amount with currency
                    AmountText(
                        value: shownAmount,
                        currencyCode: record.currencyCode,
                        font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                        tint: .color(papel?.gastoDevuelto == nil ? amountColor : Color.amountTint(isIncome: true)),
                        forceFullPrecision: true
                    )

                    // Nature indicator + split badge
                    HStack(spacing: DS.Spacing.xs) {
                        if let groupName = groupNameForRealLeg {
                            groupBadge(groupName)
                        } else if record.splitType != nil {
                            Image(systemName: "percent")
                                .font(DS.Typography.chipIcon)
                                .padding(.horizontal, DS.Chip.paddingV)
                                .padding(.vertical, DS.Spacing.xxs)
                                .background(Capsule().fill(Color.secondary.opacity(0.1)))
                        }
                        if let cifras = papel?.cifras {
                            miPartePill(cifras)
                        } else if papel == nil, record.subcategory != nil, showsNeedPill {
                            needIndicator(for: record.effectiveNeed)
                        }
                    }
                }
            }
            .listRowCard()
        }
        .buttonStyle(.plain)
        // iPad con lista y detalle a la vez: la fila del registro abierto al lado queda marcada (lote L27).
        .marksOpenInDetailColumn(id: record.persistentModelID, cornerRadius: DS.Radius.card)
        .pointerHighlight(cornerRadius: DS.Radius.card)
        // La etiqueta lleva siempre la fecha (decisión 60 de 2.3), también en el modo duplicados: ahí ya no se le suma
        // `dateCaption`, que diría la misma fecha dos veces.
        .accessibilityLabel(accessibilityDescription(papel))
        .accessibilityIdentifier("record_row")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Accessibility

    private func accessibilityDescription(_ papel: UnionDelGasto.Papel?) -> String {
        Self.accessibilityDescription(
            for: record, appPreferences: appPreferences, groupName: groupNameForRealLeg, papel: papel)
    }

    /// La etiqueta de VoiceOver de la fila. El importe va SIEMPRE en la divisa del registro, como el texto visible: con la
    /// preferida, un gasto de 9.064.482 ₫ se leía «S/ 9.064.482,03» (card cvlu). Estática para fijarla con un registro de
    /// verdad en `RecordRowAccessibilityCurrencyTests`.
    /// `groupName`: la cápsula del grupo que la fila pinta junto al importe (pata de tu cuenta, entrada de una recarga).
    /// `papel`: en un gasto con devoluciones se lee también «Mi parte»; una devolución dice de qué gasto es, no «Gasto».
    /// `locale`: el de la fecha que cierra la etiqueta (decisión 60 de 2.3); inyectable para fijarlo en los tests.
    static func accessibilityDescription(
        for record: TransactionItem, appPreferences: AppPreferences, groupName: String? = nil,
        papel: UnionDelGasto.Papel? = nil, locale: Locale = AppLocale.current
    ) -> String {
        let isTransfer = record.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer
        // Un ajuste de saldo no es gasto ni ingreso: sin tipo y con el signo en el importe.
        let isBalanceAdjustment = record.balanceAdjustmentType != nil && !isTransfer
        let kind: TransactionType = switch TransactionDetailSheetLogic.kind(
            isTransfer: isTransfer,
            categoryIsIncome: record.category?.isIncome,
            amount: record.amount
        ) {
        case .expense: .expense
        case .income: .income
        case .transfer: .transfer
        }
        let importe = appPreferences.currencyHablada(
            isBalanceAdjustment ? record.amount : abs(record.amount), currencyCode: record.currencyCode)
        let miParte = papel?.cifras.map {
            DevolucionesEMiParteText.monto(appPreferences.currencyHablada(
                $0.resumen.miParte, currencyCode: record.currencyCode, forceFullPrecision: true,
                isEstimate: $0.miParteAproximado))
        }
        return TransactionDetailSheetLogic.rowAccessibilityLabel(
            note: record.note,
            kind: isBalanceAdjustment || papel?.gastoDevuelto != nil ? nil : kind.displayName,
            amount: [importe, miParte].compactMap(\.self).joined(separator: ", "),
            category: papel?.gastoDevuelto.map { DevolucionesEIngresoText.nombre(de: TarjetaDevolucionView.nombre(de: $0)) } ?? (record.subcategory?.name ?? record.category?.name).map {
                RecordRowPresentationLogic.categoryCaption(
                    $0, adjustmentType: record.balanceAdjustmentType, splitLinesRaw: record.splitLinesRaw)
            },
            // La cápsula del grupo en la pata de tu cuenta (y en la entrada de una recarga, card oibr) también se lee.
            account: [record.account?.name, groupName].compactMap { $0 }.joined(separator: " · "),
            date: RecordRowAccessibilityDate.text(record.date, locale: locale)
        )
    }

    // MARK: - Selection Circle

    private var selectionCircle: some View {
        ZStack {
            Circle()
                .stroke(
                    isSelected ? theme.accent : Color.secondary.opacity(0.3), lineWidth: 2
                )
                .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)

            if isSelected {
                Circle()
                    .fill(theme.accent)
                    .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)
                    .transition(.scale.combined(with: .opacity))

                Image(systemName: "checkmark")
                    .font(DS.Typography.badgeLabel)
                    .foregroundStyle(.thOnAccent)
                    .transition(.scale)
                    .accessibilityHidden(true)
            }
        }
        .sensoryFeedback(.selection, trigger: isSelected)
        .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.7), value: isSelected)
    }

    // MARK: - Subcategory Icon

    /// Registro de grupo bridgeado que aún no tiene subcategoría — al tocarlo enruta a
    /// "asignar subcategoría". Se marca con un badge para señalar la acción pendiente.
    /// Excluye los registros manuales sin clasificar (su tap NO va al Inbox).
    private var needsClassification: Bool {
        record.splitExpenseID != nil && record.subcategory == nil
    }

    private var subcategoryIcon: some View {
        // Use category color for the icon background
        let colorHex = record.category?.colorHex ?? AppConstants.defaultColorHex
        // Use subcategory icon if available, fallback to category icon, then default tag
        let iconName =
            record.subcategory?.iconName
            ?? record.category?.iconName
            ?? "tag.fill"

        return ZStack {
            Circle()
                .fill(needsClassification ? Color.hotPink : Color(hex: colorHex))
                .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)

            Image(systemName: needsClassification ? "exclamationmark" : iconName)
                .font(DS.Typography.label)
                .foregroundStyle(.white)
                .accessibilityHidden(true)
        }
        // Solo el badge de "falta clasificar" se anuncia en VoiceOver; el icono normal
        // queda oculto porque el texto de la fila ya nombra la categoría.
        .accessibilityElement()
        .accessibilityLabel(L10n.Inbox.needsSubcategory)
        .accessibilityHidden(!needsClassification)
    }

    // MARK: - Tags Row

    private func tagsRow(_ tags: [Tag]) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            // Píldora tranquila, como la de necesidad: punto del color de la etiqueta y texto en tinta sobre su tinte.
            // Rellena de color saturado pesaba más que el propio movimiento, y el blanco sobre azul daba 3,6:1.
            ForEach(Array(tags.prefix(3)), id: \.persistentModelID) { tag in
                HStack(spacing: DS.Spacing.xs) {
                    Circle()
                        .fill(Color(hex: tag.colorHex))
                        .frame(width: DS.Chip.dotSize - 2, height: DS.Chip.dotSize - 2)
                        .accessibilityHidden(true)
                    Text(tag.name)
                        .font(DS.Typography.labelTiny)
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, DS.Chip.paddingV)
                .padding(.vertical, DS.Spacing.xxs)
                .background(
                    Capsule()
                        .fill(Color(hex: tag.colorHex).opacity(0.15))
                )
                .accessibilityElement(children: .combine)
                // Traducida (decisión 61 de 2.3): decía «Tag» en inglés en los 16 idiomas.
                .accessibilityHint(L10n.RecordsVoiceOver23.tagHint)
            }

            if tags.count > 3 {
                Text("+\(tags.count - 3)")
                    .font(DS.Typography.labelTiny)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Grupo (L8-5)

    /// Nombre del grupo del que viene el registro, si se conoce (`GroupNameCatalogProvider`).
    private var groupName: String? {
        let hasPointer = record.splitExpenseID != nil || record.splitSettlementID != nil
        if hasPointer, let zone = record.splitGroupZoneID { return groupNameCatalog[zone] }
        // La entrada de una recarga de tu parte (card oibr): su grupo es el de su salida.
        return GroupSplitLineEntryGroupLogic.entryZone(
            hasGroupPointer: hasPointer, transferPairID: record.transferPairID,
            zoneByTransferPair: groupZoneByTransferPair
        ).flatMap { groupNameCatalog[$0] }
    }

    /// La cuenta que se nombra en la fila. La pata que vive en la cuenta de sistema de Grupos («Grupos PEN») nombra
    /// su grupo: esa cuenta virtual no le dice nada a quien mira la lista.
    private var displayedAccountName: String? {
        if record.account?.isSystemAccount == true, let groupName { return groupName }
        return record.account?.name
    }

    /// En la pata de tu cuenta real el grupo va en la cápsula de la derecha, donde iba una «%» que no lo nombraba: así
    /// las dos filas del mismo gasto dicen el mismo nombre.
    private var groupNameForRealLeg: String? {
        guard record.account?.isSystemAccount == false else { return nil }
        return groupName
    }

    private func groupBadge(_ name: String) -> some View {
        HStack(spacing: DS.Spacing.xxs) {
            Image(systemName: "person.2.fill")
                .font(DS.Typography.chipIcon)
                .accessibilityHidden(true)
            Text(name)
                .font(DS.Typography.labelTiny)
                .lineLimit(1)
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, DS.Chip.paddingV)
        .padding(.vertical, DS.Spacing.xxs)
        .background(Capsule().fill(Color.secondary.opacity(0.1)))
    }

    // MARK: - Devoluciones

    private var categoryName: String {
        RecordRowPresentationLogic.categoryCaption(
            record.subcategory?.name ?? record.category?.name ?? L10n.Common.uncategorized,
            adjustmentType: record.balanceAdjustmentType, splitLinesRaw: record.splitLinesRaw)
    }

    /// «Devolución de gasto • Cena con amigos».
    private func nombreDeDevolucion(_ papel: UnionDelGasto.Papel?) -> String? {
        papel?.gastoDevuelto.map { DevolucionesEIngresoText.nombre(de: TarjetaDevolucionView.nombre(de: $0)) }
    }

    /// «Mi parte S/ 15.00», en el sitio de la necesidad.
    private func miPartePill(_ cifras: UnionDelGasto.Cifras) -> some View {
        Text(DevolucionesEMiParteText.monto(appPreferences.montoDeLaUnion(
            cifras.resumen.miParte, currencyCode: record.currencyCode, aproximado: cifras.miParteAproximado)))
            .font(DS.Typography.labelTiny)
            .foregroundStyle(.primary)
            .padding(.horizontal, DS.Chip.paddingV)
            .padding(.vertical, DS.Spacing.xxs)
            .background(Capsule().fill(theme.accent.opacity(0.12)))
    }

    // MARK: - Nature Indicator

    private func needIndicator(for need: SubcategoryNeed) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            Circle()
                .fill(need.color)
                .frame(width: DS.Chip.dotSize - 2, height: DS.Chip.dotSize - 2)

            Text(need.displayName)
                .font(DS.Typography.labelTiny)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, DS.Chip.paddingV)
        .padding(.vertical, DS.Spacing.xxs)
        .background(
            Capsule()
                .fill(need.color.opacity(0.1))
        )
    }

    // MARK: - Helpers

    /// Una línea a los tamaños normales; dos a los de accesibilidad, donde el concepto ya tiene la fila
    /// entera para él y cortarlo en una palabra dejaba la fila ilegible.
    private var conceptLineLimit: Int { dynamicTypeSize.isAccessibilitySize ? 2 : 1 }

    private var formattedAmount: String {
        // Individual records always show full precision (2 decimals) regardless of user preference
        appPreferences.currency(record.amount, currencyCode: record.currencyCode, forceFullPrecision: true)
    }

    private var isIncome: Bool {
        TransactionClassificationLogic.isIncome(record)
    }

    /// Con «Solo gastos», un gasto sin «-»: todo lo que se ve es gasto (lote E de la auditoría 2.4).
    private var shownAmount: Double {
        SoloGastosPulidoLogic.shownAmount(record)
    }

    /// Ingreso en su color, gasto en el del texto, y transferencias y ajustes de saldo en gris (L8-3).
    private var amountColor: Color {
        switch RecordRowPresentationLogic.amountStyle(
            isBalanceAdjustment: record.balanceAdjustmentType != nil, isIncome: isIncome
        ) {
        case .income: return Color.amountTint(isIncome: true)
        case .expense: return Color.amountTint(isIncome: false)
        case .neutral: return Color.secondary
        }
    }

    /// La necesidad solo en los gastos (L8-3).
    private var showsNeedPill: Bool {
        RecordRowPresentationLogic.showsNeedPill(
            isBalanceAdjustment: record.balanceAdjustmentType != nil,
            isIncome: isIncome,
            subcategoryIsSystem: record.subcategory?.isAnySystem ?? false
        )
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        DS.Semantic.neutralBackground
            .ignoresSafeArea()

        VStack(spacing: DS.Spacing.md) {
            Text("RecordRowView Preview")
                .font(DS.Typography.headline)
        }
        .padding()
    }
}
