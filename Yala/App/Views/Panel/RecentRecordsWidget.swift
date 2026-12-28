//
//  RecentRecordsWidget.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI

struct RecentRecordsWidget: View {
    let records: [TransactionItem]
    let currencyCode: String

    // We keep 'size' compatible with init from PanelView but ignore it,
    // or we can remove it if we update PanelView.
    // Given the task is to "leave only M option", the view itself should just render M.
    // I will remove 'size' property and update PanelView callsite to be cleaner.

    var onShowMore: (() -> Void)? = nil

    /// Slot pedagógico opcional inyectado en el header (Panel Polish #2).
    var headerInfoButton: AnyView? = nil
    /// En el Panel la sección de encima ya se llama «Últimos registros»: el widget no lleva cabecera y empieza en su
    /// primera fila; el «?» va en la fila del título de la sección (UX 2.2 · L3-12, card gisw). En la vista previa
    /// del «?» sí la lleva.
    var showsTitle: Bool = true
    /// Tocar una fila abre el registro (UX 2.2 · L3-12). `nil` = filas que no se tocan (vista previa).
    var onOpenRecord: ((TransactionItem) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            if showsTitle {
                headerSection
            }

            if records.isEmpty {
                emptyState
            } else {
                mediumLayout
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panelCard()
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            Text(L10n.Records.latest)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.primary)
                .lineLimit(1)

            WidgetHeaderInfoSlot(
                injected: headerInfoButton,
                legacyTitle: L10n.WidgetType.latestRecords,
                legacyMessage: L10n.Widget.Hint.recentRecords
            )

            Spacer()
        }
    }

    // MARK: - Layout (Medium Style: 5 records)

    /// En compacta, la columna de siempre. En ancha el widget ocupa la fila entera del Panel
    /// (`WidgetConfigManager.spansRowWhenAloneTypes`) y sus filas van en pares, para no dejar concepto e importe a
    /// 900 pt; si no caben dos columnas, una.
    private var mediumLayout: some View {
        PairedCardsStack(rowSpacing: DS.Spacing.md, columnSpacing: DS.Spacing.xxl) {
            ForEach(Array(records.prefix(5).enumerated()), id: \.element.persistentModelID) {
                _, record in
                tappableRow(record)
            }
        }
    }

    // MARK: - Record Rows

    @ViewBuilder
    private func tappableRow(_ record: TransactionItem) -> some View {
        if let onOpenRecord {
            Button {
                onOpenRecord(record)
            } label: {
                FilaUltimoRegistro(record: record)
                    .contentShape(Rectangle())
                    // Solo en el Panel (las filas que se tocan): aquí llega volando lo que se acaba de guardar.
                    .llegadaDelGasto(record.persistentModelID)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("panel_latest_record_row")
            .pointerHighlight(cornerRadius: DS.Radius.md)
        } else {
            FilaUltimoRegistro(record: record)
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        YalaEmptyState(
            icon: "list.bullet.rectangle",
            title: L10n.Widget.noRecordsForFilters,
            message: L10n.Widget.recordsWillAppear,
            style: .widget
        )
    }
}

/// Una fila de «Últimos registros». Es también lo que vuela al guardar (`VueloDelGasto`): al llegar a su sitio las dos
/// son la misma y no se ve doble.
struct FilaUltimoRegistro: View {
    @Environment(AppPreferences.self) private var appPreferences
    /// «Ocultar montos» del Panel (`AmountPrivacy`).
    @Environment(\.amountsHidden) private var amountsHidden
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let record: TransactionItem

    // MARK: - Static Formatters (avoid recreation on each render)

    private static let shortDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = AppLocale.current
        formatter.setLocalizedDateFormatFromTemplate("dMMM")
        return formatter
    }()

    private static let secondaryDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = AppLocale.current
        formatter.setLocalizedDateFormatFromTemplate("dMMM")
        return formatter
    }()

    var body: some View {
        // A tamaños de accesibilidad el importe baja bajo el concepto, como en `RecordRowView`: en fila se
        // cortaba («S/-…00»).
        AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.sm) {
            // Icon
            subcategoryIcon(for: record, size: 36)

            // Lines - Note, Subcategory • Account
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                // Line 1: Note (bold) or Subcategory as fallback
                if let note = record.note, !note.isEmpty {
                    Text(note)
                        .font(DS.Typography.label)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    // Line 2: Subcategory • Account
                    Text(secondaryLine(for: record))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text(
                        record.subcategory?.name ?? record.category?.name
                            ?? L10n.Common.uncategorized
                    )
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                    // Date as secondary
                    Text(shortDateFormat(record.date))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        } trailing: {
            // Right Column: Amount + Nature (matches RecordRowView)
            VStack(alignment: .trailingUnlessStacked(dynamicTypeSize), spacing: DS.Spacing.xs) {
                AmountText(
                    value: shownAmount(for: record),
                    currencyCode: record.currencyCode,
                    font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                    tint: .color(amountColor(for: record)),
                    forceFullPrecision: true
                )

                // La necesidad, con la puesta a mano por delante (YAL-567), como `RecordRowView`.
                if record.subcategory != nil {
                    needIndicator(for: record.effectiveNeed)
                }
            }
        }
    }

    // MARK: - Nature Indicator

    private func needIndicator(for need: SubcategoryNeed) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            Circle()
                .fill(need.color)
                .frame(width: 6, height: 6)

            Text(need.displayName)
                .font(DS.Typography.labelTiny)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, DS.Spacing.xs)
        .padding(.vertical, DS.Spacing.xxs)
        .background(
            Capsule()
                .fill(need.color.opacity(0.1))
        )
    }

    // MARK: - Subcategory Icon

    private func subcategoryIcon(for record: TransactionItem, size iconSize: CGFloat) -> some View {
        let colorHex =
            record.subcategory?.colorHex
            ?? record.category?.colorHex
            ?? AppConstants.defaultColorHex

        // Use subcategory icon if available, fallback to category icon, then default tag
        let iconName =
            record.subcategory?.iconName
            ?? record.category?.iconName
            ?? "tag.fill"

        return ZStack {
            Circle()
                .fill(Color(hex: colorHex))
                .frame(width: iconSize, height: iconSize)

            Image(systemName: iconName)
                .font(.system(size: iconSize * 0.4)) // A11Y-DT: fixed size — icon from caller parameter
                .foregroundStyle(.white)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Helpers

    private func secondaryLine(for record: TransactionItem) -> String {
        var parts: [String] = []

        // Show subcategory/category
        if record.note != nil && !(record.note?.isEmpty ?? true) {
            if let subcategory = record.subcategory {
                parts.append(subcategory.name)
            } else if let category = record.category {
                parts.append(category.name)
            }
        }

        // Then date (instead of account)
        let dateStr = Self.secondaryDateFormatter.string(from: record.date).replacing(".", with: "")
        parts.append(dateStr)

        return parts.joined(separator: " • ")
    }

    /// Con «Solo gastos», un gasto sin «-»: todo lo que se ve es gasto (lote E de la auditoría 2.4).
    private func shownAmount(for record: TransactionItem) -> Double {
        SoloGastosPulidoLogic.shownAmount(record)
    }

    private func amountColor(for record: TransactionItem) -> Color {
        if record.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer { return Color(.label) }
        let isIncome = TransactionClassificationLogic.isIncome(record)
        // Sólo el ingreso lleva color. El gasto es el caso mayoritario en esta
        // lista: teñirlo pinta la pantalla entera y el color deja de avisar de
        // nada. Además ninguno de los dos tonos anteriores llegaba al mínimo AA
        // sobre tarjeta blanca (#FF0080 = 3,77 · #6366F1 = 4,47), y el símbolo
        // y los decimales que `AmountText` pinta al 60 % los dejaban en ~2,5.
        return isIncome ? Color.incomeAmount : Color.primary
    }

    private func shortDateFormat(_ date: Date) -> String {
        Self.shortDateFormatter.string(from: date).replacing(".", with: "")
    }

    private func formattedAmount(_ value: Double, currencyCode: String) -> String {
        AmountPrivacy.text(
            appPreferences.currency(value, currencyCode: currencyCode, forceFullPrecision: true),
            hidden: amountsHidden
        )
    }
}
