import SwiftUI

// MARK: - Equatable Period Selectors
// Extracted to prevent view re-evaluation during async data updates

struct TrendsPeriodMenu: View, Equatable {
    let selectedPeriod: DetailPeriod
    let customDateRange: DateInterval?
    let onSelect: (DetailPeriod) -> Void
    let onCustomTapped: () -> Void
    /// Ofrece «Mi mes», el mes desde el día en que te pagan (YAL-788): Panel, Estadísticas e Informes.
    var offersPayCycle = false
    /// Las fechas de «Mi mes» bajo la píldora (Panel e Informes). Estadísticas ya escribe las suyas.
    var showsPayCycleDates = false
    /// El margen de la píldora y sus fechas: Informes la lleva a la izquierda.
    var datesAlignment: HorizontalAlignment = .trailing
    /// `nil`: el título cambia sin animación (Panel, Informes). Ver `PeriodTitleMotion`.
    var titleMotion: PeriodTitleMotion? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isChoosingPayday = false
    private var payday: Int? { CicloDeCobroStore.shared.day }

    static func == (lhs: TrendsPeriodMenu, rhs: TrendsPeriodMenu) -> Bool {
        lhs.selectedPeriod == rhs.selectedPeriod
            && lhs.titleMotion == rhs.titleMotion
            && lhs.offersPayCycle == rhs.offersPayCycle
            && lhs.showsPayCycleDates == rhs.showsPayCycleDates
            && lhs.customDateRange?.start == rhs.customDateRange?.start
            && lhs.customDateRange?.end == rhs.customDateRange?.end
    }

    /// Todos menos el personalizado. «Mi mes pasado» va dentro de «Mi mes» (`payCycleItem`).
    private var standardPeriods: [DetailPeriod] {
        DetailPeriod.allCases.filter { period in
            switch period {
            case .custom, .lastPayCycle: false
            case .payCycle: offersPayCycle
            default: true
            }
        }
    }

    /// Display title for the selector button
    private var displayTitle: String {
        if selectedPeriod == .custom, let range = customDateRange {
            return formattedRange(range)
        }
        if selectedPeriod.isPayCycle, !offersPayCycle, let dates = selectedPeriod.payCycleDates() {
            return dates
        }
        return selectedPeriod.shortName
    }

    /// Las fechas del ciclo que van bajo la píldora, si toca ponerlas aquí.
    private var datesBelowPill: String? {
        // Leer el día aquí engancha la vista a su cambio: la preferencia sola no avisa.
        guard showsPayCycleDates, payday != nil else { return nil }
        return selectedPeriod.payCycleDates()
    }

    /// Lo que dice VoiceOver: el nombre y sus fechas en una frase.
    private var spokenTitle: String {
        guard let datesBelowPill else { return displayTitle }
        return "\(displayTitle), \(datesBelowPill)"
    }

    var body: some View {
        // Con letra grande la píldora baja bajo el rótulo y todo va al margen izquierdo; en fila, a la derecha.
        VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : datesAlignment, spacing: DS.Spacing.xxs) {
            pill
            if let datesBelowPill {
                Text(datesBelowPill)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.thSecondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    // Su ancho, no el que sobra en la fila: con las flechas del Panel, en un iPhone SE salían «25 dic – 24 e…».
                    .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
                    // La píldora ya las dice (`spokenTitle`).
                    .accessibilityHidden(true)
            }
        }
        .sheet(isPresented: $isChoosingPayday) {
            CicloDeCobroDiaSheet { day in
                SessionState.shared.savePayday(day)
                onSelect(.payCycle)
            }
        }
    }

    @ViewBuilder
    private var pill: some View {
        if let titleMotion {
            // La píldora se pinta FUERA del `Menu`, y el `Menu` va encima, transparente, solo para abrirse. El tamaño del
            // label de un `Menu` lo calcula el sistema en una pasada aparte y sin animación (medido en el simulador,
            // iOS 27.0): con la píldora dentro, por mucha animación que llevara el cambio, la píldora y las flechas de al
            // lado saltaban al ancho nuevo en un fotograma.
            PeriodSelectorLabel(title: displayTitle, titleMotion: titleMotion)
                .accessibilityHidden(true)
                .overlay {
                    Menu {
                        menuItems
                    } label: {
                        Color.clear
                            .contentShape(Capsule())
                    }
                    .accessibilityLabel(spokenTitle)
                    .accessibilityIdentifier("period_menu")
                }
        } else {
            Menu {
                menuItems
            } label: {
                PeriodSelectorLabel(title: displayTitle)
            }
            .accessibilityLabel(spokenTitle)
            .transaction { $0.animation = nil }
            .id("\(selectedPeriod.rawValue)-\(customDateRange?.start.timeIntervalSince1970 ?? 0)")
        }
    }

    @ViewBuilder
    private var menuItems: some View {
        // Standard periods
        ForEach(standardPeriods) { period in
            if period == .payCycle {
                payCycleItem
            } else {
                Button {
                    onSelect(period)
                } label: {
                    HStack {
                        Text(period.displayName)
                        if selectedPeriod == period {
                            Image(systemName: "checkmark")
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }

        Divider()

        // En la sección de «Personalizado» y en una línea: con separador propio el menú no cabía entero.
        // Con un rango propio puesto hay una fila más («Editar») y pasa dentro de «Mi mes».
        if offersPayCycle, ownRange == nil {
            paydayRow
        }

        // Custom period section
        if let range = ownRange {
            // Show current range with checkmark if selected
            Button {
                onSelect(.custom)
            } label: {
                HStack {
                    Text(formattedRange(range))
                    if selectedPeriod == .custom {
                        Image(systemName: "checkmark")
                            .accessibilityHidden(true)
                    }
                }
            }

            // Edit option
            Button {
                onCustomTapped()
            } label: {
                Text(L10n.Action.edit)
            }
        } else {
            // No range yet - show "Personalizado" to create one
            Button {
                onCustomTapped()
            } label: {
                HStack {
                    Text(L10n.Period.custom)
                    if selectedPeriod == .custom, olderCycle == nil {
                        Image(systemName: "checkmark")
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }

    /// El ciclo de cobro más antiguo al que llevaron las flechas, guardado como rango. En el menú cuenta como «Mi mes», no
    /// como un rango que la persona eligió.
    private var olderCycle: DateInterval? {
        guard offersPayCycle, payday != nil, let customDateRange,
              CicloDeCobroLogic.isCycle(customDateRange, calendar: userConfiguredCalendar()) else { return nil }
        return customDateRange
    }

    /// El rango que la persona eligió en «Personalizado» (o un mes al que llevaron las flechas).
    private var ownRange: DateInterval? { olderCycle == nil ? customDateRange : nil }

    @ViewBuilder
    private var paydayRow: some View {
        if let payday {
            Button(CicloDeCobroText.Day.row(payday)) {
                isChoosingPayday = true
            }
        }
    }

    /// «Mi mes», nunca a secas. Sin día elegido dice qué es y pregunta «¿Qué día te pagan?»; con él, se despliega en el ciclo actual
    /// y el anterior, cada uno con sus fechas.
    ///
    /// Van en una fila que se despliega y no en dos: iOS no deja que un menú pase de unos 518 pt de alto (medido en el
    /// iPhone SE y en el 17 Pro, iOS 27.2), y con las dos «Personalizado» quedaba fuera. Dos `Text` sueltos en el label:
    /// iOS pinta el segundo en chico bajo el primero.
    @ViewBuilder
    private var payCycleItem: some View {
        if payday == nil {
            Button {
                isChoosingPayday = true
            } label: {
                payCycleLabel(.payCycle, caption: CicloDeCobroText.whatItIs, isSelected: false)
            }
        } else {
            Menu {
                ForEach([DetailPeriod.payCycle, .lastPayCycle]) { period in
                    Button {
                        onSelect(period)
                    } label: {
                        payCycleLabel(period, caption: expandedCaption(period), isSelected: selectedPeriod == period)
                    }
                }
                if ownRange != nil {
                    paydayRow
                }
            } label: {
                // Aquí solo las fechas: con la marca y la flecha al lado, la explicación pasa a dos líneas y «Personalizado»
                // sale cortado. Qué es lo dicen la fila del día, en el mismo menú, y el primer ciclo al desplegarla.
                if selectedPeriod == .custom, let olderCycle {
                    payCycleLabel(.payCycle, caption: PeriodStepLogic.customTitle(olderCycle), isSelected: true)
                } else {
                    let shown = selectedPeriod.isPayCycle ? selectedPeriod : .payCycle
                    payCycleLabel(shown, caption: shown.payCycleDates(), isSelected: selectedPeriod.isPayCycle)
                }
            }
        }
    }

    /// «Desde el día que te pagan · 25 nov – 24 dic» en el actual; en el pasado, sus fechas.
    private func expandedCaption(_ period: DetailPeriod) -> String? {
        guard let dates = period.payCycleDates() else { return nil }
        return period == .payCycle ? CicloDeCobroText.whatItIsWithDates(dates) : dates
    }

    @ViewBuilder
    private func payCycleLabel(_ period: DetailPeriod, caption: String?, isSelected: Bool) -> some View {
        Text(period.shortName)
        if let caption {
            Text(caption)
        }
        if isSelected {
            Image(systemName: "checkmark")
        }
    }

    /// «agosto de 2026» si el rango es un mes entero, «2024» si es un año, y si no «1–27 dic» (con el año solo si no es
    /// el actual). Antes salía «1 dic. 25 - 27 dic. 25» siempre, también para los meses a los que llevan las flechas de
    /// Estadísticas (UX 2.2 · L11-3).
    private func formattedRange(_ range: DateInterval) -> String {
        PeriodStepLogic.customTitle(range)
    }
}

// MARK: - Custom Period Picker Sheet

struct CustomPeriodPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionState.self) private var sessionState
    @Environment(\.yalaTheme) private var theme

    /// Límites del calendario: cualquier fecha hasta hoy (UX 2.2 · L3-4). Antes iban del primer al último movimiento,
    /// y una cuenta nueva solo podía elegir un día, con el resto en gris y sin explicación. Si hay movimientos con
    /// fecha futura (pagos planificados ya registrados), el tope llega hasta el último.
    let minDate: Date
    let maxDate: Date

    /// Suelo del calendario: el primer movimiento o veinte años atrás, lo que sea antes. «Cualquier fecha» sin un
    /// suelo dejaría la rueda del año en el año 1.
    static func pickerBounds(firstRecord: Date, lastRecord: Date, now: Date = .now, calendar: Calendar = .current) -> (min: Date, max: Date) {
        let floor = calendar.date(byAdding: .year, value: -20, to: calendar.startOfDay(for: now)) ?? firstRecord
        let lower = min(firstRecord, lastRecord, floor)
        let upper = max(firstRecord, lastRecord, now)
        return (lower, upper)
    }

    /// Local state for editingPer
    @State private var startDate: Date
    @State private var endDate: Date

    /// Con él, lo elegido no toca el período de toda la app: lo recibe quien abre la hoja (la de una cuenta, CTA-39).
    private let onChoose: ((DateInterval) -> Void)?

    init(minDate: Date, maxDate: Date, currentRange: DateInterval?, onChoose: ((DateInterval) -> Void)? = nil) {
        self.onChoose = onChoose
        // Ensure minDate <= maxDate to prevent range crashes
        let bounds = Self.pickerBounds(firstRecord: minDate, lastRecord: maxDate)
        let safeMinDate = bounds.min
        let safeMaxDate = bounds.max

        self.minDate = safeMinDate
        self.maxDate = safeMaxDate

        // Initialize with current range or default to last 30 days
        if let range = currentRange {
            // Clamp dates to valid range (currentRange may be outside transaction bounds)
            let clampedStart = max(safeMinDate, min(range.start, safeMaxDate))
            let clampedEnd = min(safeMaxDate, max(range.end, safeMinDate))

            // Ensure start <= end after clamping
            if clampedStart <= clampedEnd {
                _startDate = State(initialValue: clampedStart)
                _endDate = State(initialValue: clampedEnd)
            } else {
                // Fallback: use full available range
                _startDate = State(initialValue: safeMinDate)
                _endDate = State(initialValue: safeMaxDate)
            }
        } else {
            let defaultStart =
                Calendar.current.date(byAdding: .day, value: -30, to: safeMaxDate) ?? safeMinDate
            _startDate = State(initialValue: max(defaultStart, safeMinDate))
            _endDate = State(initialValue: safeMaxDate)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DatePicker(
                        L10n.Period.startDate,
                        selection: $startDate,
                        in: min(minDate, endDate)...max(minDate, endDate),
                        displayedComponents: .date
                    )
                    .listRowBackground(theme.card)

                    DatePicker(
                        L10n.Period.endDate,
                        selection: $endDate,
                        in: min(startDate, maxDate)...max(startDate, maxDate),
                        displayedComponents: .date
                    )
                    .listRowBackground(theme.card)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .yalaScreenBackground(.partialSheet)
            .navigationTitle(L10n.Period.custom)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    YalaSaveButton {
                        applyRange()
                    }
                }
            }
        }
        // El color de marca, no el que herede: Estadísticas pone `.tint(.primary)` a sus barras y desde sus pestañas el ✓
        // salía blanco sobre blanco en modo oscuro (auditoría UX 2.2 · lote 11 · B6).
        .tint(theme.accent)
        .yalaSheetDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func applyRange() {
        // Ensure end is at end of day
        let calendar = Calendar.current
        let endOfDay =
            calendar.date(bySettingHour: 23, minute: 59, second: 59, of: endDate) ?? endDate
        let range = DateInterval(start: calendar.startOfDay(for: startDate), end: endOfDay)

        // Un rango propio es una elección de la persona: si un aviso había puesto su período para esa visita, deja de
        // valer (UX 2.2 · L11-2).
        if let onChoose {
            onChoose(range)
        } else {
            sessionState.choosePeriod(.custom, customRange: range)
        }
        dismiss()
    }
}
