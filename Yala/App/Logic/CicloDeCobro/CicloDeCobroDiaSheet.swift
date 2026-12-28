//
//  CicloDeCobroDiaSheet.swift
//  Yala
//
//  «¿Qué día te pagan?»: el día en que empieza «Mi mes» (YAL-788). Sale la primera vez que se toca «Mi mes» y, después,
//  desde la fila «Día en que te pagan» del mismo menú. Enseña al momento las fechas que saldrían con cada día.
//

import SwiftUI

struct CicloDeCobroDiaSheet: View {
    let onSave: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    /// Sin nada elegido la primera vez: un día puesto por la app se guardaría sin querer.
    @State private var selectedDay: Int? = CicloDeCobroStore.shared.day

    /// Alto del contenido, para que la hoja lo enseñe entero: a media altura, en un iPhone SE la explicación y lo de las
    /// tarjetas quedaban fuera de la vista.
    @State private var contentHeight: CGFloat = 0
    /// La barra del título.
    private static let barHeight: CGFloat = 64

    private static let columns = Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.xs), count: 7)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    dayGrid
                    explanation
                }
                .padding(DS.Spacing.lg)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .yalaScreenBackground(.partialSheet)
            .navigationTitle(CicloDeCobroText.Day.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    YalaSaveButton {
                        guard let selectedDay else { return }
                        onSave(selectedDay)
                        dismiss()
                    }
                    .disabled(selectedDay == nil)
                    .accessibilityIdentifier("pay_cycle_day_save")
                }
            }
        }
        .tint(theme.accent)
        .yalaSheetDetents(contentHeight > 0 ? [.height(contentHeight + Self.barHeight), .large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var dayGrid: some View {
        LazyVGrid(columns: Self.columns, spacing: DS.Spacing.xs) {
            ForEach(1...31, id: \.self) { day in
                dayButton(day)
            }
        }
        .solidCard(padding: DS.Spacing.md, radius: DS.Radius.lg)
    }

    private func dayButton(_ day: Int) -> some View {
        let isSelected = day == selectedDay
        return Button {
            DS.Haptic.selection()
            selectedDay = day
        } label: {
            Text(day, format: .number.locale(AppLocale.current))
                .font(DS.Typography.body.monospacedDigit().weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? AnyShapeStyle(.thOnAccent) : AnyShapeStyle(.thPrimaryText))
                // Siete columnas en un iPhone SE: más grande, los números de dos cifras se tocan.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isSelected ? theme.accent : .clear, in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(CicloDeCobroText.Day.option(day))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("pay_cycle_day_\(day)")
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if let selectedDay {
                Text("\(CicloDeCobroText.name): \(dates(for: selectedDay))")
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.thPrimaryText)
                    .accessibilityIdentifier("pay_cycle_day_preview")
            }
            Text(CicloDeCobroText.Day.explanation)
            if let selectedDay, selectedDay > 28 {
                Text(CicloDeCobroText.Day.shortMonths)
            }
            Text(CicloDeCobroText.Day.cards)
                .accessibilityIdentifier("pay_cycle_day_cards")
        }
        .font(DS.Typography.caption)
        .foregroundStyle(.thSecondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, DS.Spacing.sm)
    }

    private func dates(for day: Int) -> String {
        let calendar = userConfiguredCalendar()
        let cycle = CicloDeCobroLogic.cycle(containing: .now, day: day, calendar: calendar)
        return CicloDeCobroLogic.datesText(cycle, calendar: calendar, locale: AppLocale.current)
    }
}
