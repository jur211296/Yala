//
//  ScheduledPaymentsListView.swift
//  Yala
//
//  Contenido de Pagos planificados: cabecera con lo que falta pagar, navegador de mes y tres vistas del mes (lista,
//  línea de tiempo y calendario). Lo usan las pestañas Recurrentes, Suscripciones y Todos.
//
//  Auditoría UX 2.2, lote 10 (Jürgen, 2026-10-15): la lista separa lo que falta de lo hecho (L10-1 B) y suma la línea
//  de tiempo como otra vista (L10-1 C); la cabecera contesta «¿cuánto me falta?» (L10-2 B); el calendario pinta un
//  punto por estado con leyenda y el importe del día (L10-3 B). Desde el 29-nov-2026 el calendario es la opción A:
//  celda alta con mosaico de logos, sin montos, estado con forma y el mes en tres cápsulas.
//

import SwiftData
import SwiftUI

struct ScheduledPaymentsListView: View {
    @Environment(\.yalaTheme) private var theme
    @Bindable var viewModel: ScheduledPaymentsViewModel
    let payments: [ScheduledPayment]
    let tab: ScheduledPaymentsTab
    let currencyCode: String
    let onRefresh: () -> Void
    /// «Reusar» (encargo del 15-nov; nombre del 17-nov): el selector de registros recientes para crear el recurrente a
    /// partir de uno. `nil`: no se ofrece.
    var onCreateFromRecord: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var viewModeNamespace

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// La cifra de «Te falta pagar», que crece con el texto de accesibilidad (`HeroFigureFonts`).
    private var heroFigureFonts = HeroFigureFonts()

    /// Selected day in calendar (nil = show all for the month)
    @State private var selectedDay: Int? = nil

    private var newPaymentPill: some View {
        TopPrimaryActionPill(
            title: L10n.Accessibility.newPayment,
            systemImage: "plus",
            accessibilityIdentifier: "scheduled_payments_create_button"
        ) {
            viewModel.createNewPayment()
        }
    }

    @ViewBuilder
    private var createActions: some View {
        if let onCreateFromRecord {
            // Nunca uno debajo del otro (Jürgen, 17-nov): si «Reusar» no cabe al lado con su nombre, queda solo su
            // icono, con el nombre para VoiceOver. Con texto grande el de «Nuevo» pasa a dos líneas y el icono se queda.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.sm) {
                    newPaymentPill
                    reusePill(action: onCreateFromRecord)
                }
                HStack(spacing: DS.Spacing.sm) {
                    newPaymentPill
                    reuseIconButton(action: onCreateFromRecord)
                }
            }
        } else {
            newPaymentPill
        }
    }

    private static let reuseSystemImage = "doc.on.doc"

    private func reusePill(action: @escaping () -> Void) -> some View {
        TopPrimaryActionPill(
            title: ReusarRegistroText.button,
            systemImage: Self.reuseSystemImage,
            isPrimary: false,
            accessibilityIdentifier: "scheduled_payments_create_from_record_button",
            action: action
        )
        .accessibilityHint(ReusarRegistroText.buttonHint)
    }

    /// «Reusar» sin su nombre: el mismo botón de tarjeta que la píldora, redondo y de 44 pt.
    private func reuseIconButton(action: @escaping () -> Void) -> some View {
        Button {
            DS.Haptic.selection()
            action()
        } label: {
            Image(systemName: Self.reuseSystemImage)
                .font(DS.Typography.label)
                // Topado: con texto de accesibilidad el icono se salía del círculo y le quitaba sitio a «Nuevo pago
                // planificado», que es el que tiene que leerse. El nombre lo da VoiceOver (y el visor de contenido).
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(Color.primary)
                .frame(width: DS.Button.actionSize, height: DS.Button.actionSize)
                .background(Circle().fill(theme.card))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .shadow(
            color: DS.Shadow.small.color,
            radius: DS.Shadow.small.radius,
            x: DS.Shadow.small.x,
            y: DS.Shadow.small.y
        )
        .fixedSize()
        .layoutPriority(1)
        .accessibilityShowsLargeContentViewer {
            Label(ReusarRegistroText.button, systemImage: Self.reuseSystemImage)
        }
        .accessibilityLabel(ReusarRegistroText.button)
        .accessibilityHint(ReusarRegistroText.buttonHint)
        .accessibilityIdentifier("scheduled_payments_create_from_record_button")
    }

    var body: some View {
        VStack(spacing: DS.Spacing.xs) {
            heroSection
                .padding(.bottom, DS.Spacing.xs)

            // La acción principal arriba, bajo el hero, y sin «+» flotante al bajar: la fila es la única entrada (Jürgen,
            // 2-dic-2026, encargo de fluidez). A su lado, «Reusar» (encargo del 15-nov), siempre en la misma fila.
            createActions
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.bottom, DS.Spacing.xs)

            PeriodNavigationHeader(
                currentLabel: viewModel.monthYearLabel,
                onPrevious: {
                    selectedDay = nil
                    viewModel.previousMonth()
                    onRefresh()
                },
                onNext: {
                    selectedDay = nil
                    viewModel.nextMonth()
                    onRefresh()
                },
                onTapLabel: { viewModel.showPeriodSelector = true }
            )
            .padding(.horizontal, DS.Spacing.lg)

            // Sin el rótulo de la pestaña: repetía «Todos», que ya está elegido arriba (L10-1).
            HStack {
                Spacer()
                viewModeSelector
            }
            .padding(.horizontal, DS.Spacing.lg)

            Group {
                switch appPreferences.scheduledPaymentsViewMode {
                case .list: listContent
                case .timeline: timelineContent
                case .calendar: calendarContent
                }
            }
            .padding(.top, DS.Spacing.xs)
        }
        .padding(.top, DS.Spacing.sm)
        // Sin margen de abajo propio: el sitio del «+» flotante lo reserva `ScheduledPaymentsView` DEBAJO del enlace del
        // pie. Aquí dejaba ~100 pt vacíos entre la lista y el enlace (encargo del 24-nov-2026).
        .sheet(isPresented: $viewModel.showPeriodSelector) {
            ScheduledPaymentPeriodSelectorSheet(
                viewModel: viewModel,
                payments: payments,
                onPeriodChange: { onRefresh() }
            )
            .yalaSheetDetents([.medium])
        }
    }

    /// Todas las fechas del mes (una entrada por fecha), ya filtradas por pestaña.
    private var monthSummaries: [ScheduledPaymentSummary] {
        viewModel.groupedPayments.flatMap(\.payments).sorted { ScheduledPaymentSummary.isOrderedBefore($0, $1) }
    }

    // MARK: - Hero (L10-2)

    private var heroSection: some View {
        let hero = ScheduledPaymentListLogic.Hero(
            pending: viewModel.monthlyTotalPending(preferredCurrencyCode: currencyCode),
            paid: viewModel.monthlyTotalPaid(preferredCurrencyCode: currencyCode)
        )
        let estimates = ScheduledPaymentCalendarLogic.monthEstimates(monthItems)
        let byRate = viewModel.monthlyTotalsApproximateByRate(preferredCurrencyCode: currencyCode)
        // El hero del Panel (`HeroHeader`): rótulo, cifra y detalle a la izquierda. El mes lo dice el navegador de debajo.
        return HeroHeader {
            HeroHeaderLabel(text: L10n.UXL10.heroToPay)
                .dynamicTypeSize(...HeroFigureFonts.sidesMaxTypeSize)
        } period: {
            EmptyView()
        } content: {
            AmountText(
                value: hero.pending,
                currencyCode: currencyCode,
                // Crece con el texto de accesibilidad, como la del Panel (barrido de la build 8).
                font: heroFigureFonts.figure, secondaryFont: heroFigureFonts.secondary,
                // Suma algún pago de monto variable sin pagar (YAL-773), o lo convertido con una tasa aproximada pesa.
                isEstimate: estimates.pending || byRate.pending,
                animatesValue: true
            )
            .accessibilityIdentifier("scheduled_hero_pending")

            if !hero.isEmpty {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    progressBar(fraction: hero.paidFraction)
                    Text(L10n.UXL10.heroPaidOf(
                        appPreferences.currency(hero.paid, currencyCode: currencyCode, isEstimate: estimates.paid || byRate.paid),
                        appPreferences.currency(hero.total, currencyCode: currencyCode, isEstimate: estimates.total || byRate.total)
                    ))
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("scheduled_hero_paid_of")
                    // Con «Solo gastos» no se habla de ingresos: «Sin pagos pausados» (lote E de la auditoría 2.4).
                    Text(SoloGastosPulidoLogic.scheduledHeroScope(
                        isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, DS.Spacing.xxs)
                // Detalle de la cifra: deja de crecer en AX2, como en el Panel.
                .dynamicTypeSize(...HeroFigureFonts.sidesMaxTypeSize)
            }

            // También en un mes sin nada que pagar: una suscripción anual no se cobra casi nunca (PAGO-42).
            if tab == .subscriptions,
               let perMonth = viewModel.subscriptionsPerMonth(preferredCurrencyCode: currencyCode) {
                Text(L10n.UXL10.heroMonthlyEquivalent(
                    appPreferences.currency(perMonth.amount, currencyCode: currencyCode, isEstimate: perMonth.isEstimate)
                ))
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, DS.Spacing.xs)
                .dynamicTypeSize(...HeroFigureFonts.sidesMaxTypeSize)
                .accessibilityIdentifier("scheduled_hero_monthly_equivalent")
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.md)
        .accessibilityElement(children: .contain)
    }

    private func progressBar(fraction: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(.tertiarySystemFill))
                Capsule().fill(theme.accent).frame(width: geo.size.width * fraction)
                    // Al marcar un pago, la barra de «pagado» avanza (card C2).
                    .animation(reduceMotion ? nil : DS.Animation.number, value: fraction)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    /// El logo del comercio delante del nombre, con el criterio común de Pagos planificados (`PagoLogoComercio`). Sin
    /// logo, el icono de su subcategoría (o categoría) del mismo tamaño, para que todas las filas queden alineadas
    /// (encargo del 24-nov-2026; antes no pintaba nada).
    private func timelineBrandBadge(_ summary: ScheduledPaymentSummary) -> some View {
        PagoLogoDistintivo(logo: PagoLogoComercio.logo(for: summary.payment), diameter: DS.Icon.badgeSmall) {
            PagoIconoRespaldo(icon: summary.icon, colorHex: summary.color, diameter: DS.Icon.badgeSmall)
        }
    }

    /// Fila de la insignia de estado: en línea a tamaño normal; apilada a tamaños de accesibilidad. Mismos hijos en las
    /// dos formas (`AnyLayout`).
    private func statusLineLayout<Content: View>(spacing: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: spacing))
        return layout { content() }
    }

    // MARK: - View Mode

    private var viewModeSelector: some View {
        HStack(spacing: DS.Spacing.sm) {
            ForEach(PaymentsViewMode.allCases) { mode in
                viewModeButton(for: mode)
            }
        }
        // El círculo se desliza entre Lista, Línea y Calendario (card C2); la página cambia en seco.
        .dsAnimation(DS.Animation.selection, value: appPreferences.scheduledPaymentsViewMode, reduceMotion: reduceMotion)
    }

    private func viewModeButton(for mode: PaymentsViewMode) -> some View {
        let isSelected = appPreferences.scheduledPaymentsViewMode == mode

        return Button {
            if !isSelected { DS.Haptic.selection() }
            appPreferences.scheduledPaymentsViewMode = mode
        } label: {
            Image(systemName: mode.iconName)
                .font(DS.Typography.labelSmall)
                .fontWeight(.semibold)
                .foregroundStyle(isSelected ? theme.onAccent : theme.secondaryText)
                // El círculo es de tamaño fijo: con el texto al máximo el icono crecía fuera de él y los tres se montaban
                // (QA físico 2.2, iPhone 14). Tope como el de una barra, y el visor de contenido grande al mantenerlo.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                .background {
                    if isSelected {
                        Circle()
                            .fill(theme.accent)
                            .matchedGeometryEffect(id: "viewModeSelector", in: viewModeNamespace)
                    } else {
                        Circle()
                            .fill(.thSecondaryText.opacity(0.08))
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(mode.accessibilityLabel)
        .accessibilityShowsLargeContentViewer {
            Label(mode.accessibilityLabel, systemImage: mode.iconName)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("scheduled_view_mode_\(mode.rawValue)")
    }

    // MARK: - List (L10-1 B)

    private var listContent: some View {
        let sections = ScheduledPaymentListLogic.sections(monthSummaries, date: \.dueDate, name: \.payment.name, state: \.rowState)
        // Los ids llevan su sección: la misma fila en otra sección es una que se va y otra que entra.
        let rowIDs: [String] = sections.flatMap { section in
            section.items.map { "\(section.section.rawValue)-\($0.id)" }
        }
        return VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            if sections.isEmpty {
                emptyState
            } else {
                ForEach(sections, id: \.section) { section in
                    VStack(alignment: .leading, spacing: DS.Spacing.md) {
                        Text("\(title(for: section.section)) · \(section.items.count)")
                            .font(DS.Typography.headline)
                            .foregroundStyle(.primary)
                            .accessibilityIdentifier("scheduled_section_\(section.section.rawValue)")
                            // La cuenta cambia en seco: fundida, «· 3» quedaría encima de «· 2».
                            .transaction { $0.animation = nil }

                        ForEach(section.items) { summary in
                            row(summary)
                        }
                    }
                }
            }
        }
        // Pausar, reanudar o marcar pagado mueve la fila de sección: se va de una y entra en la otra fundida (card C2).
        .animatesRowEdits(ids: rowIDs)
        .padding(.horizontal, DS.Spacing.lg)
    }

    private func title(for section: ScheduledPaymentListSection) -> String {
        switch section {
        case .toPay: return L10n.UXL10.sectionToPay
        case .paid: return L10n.UXL10.sectionPaid
        case .skipped: return L10n.UXL10.sectionSkipped
        case .paused: return L10n.UXL10.sectionPaused
        }
    }

    /// La fila, con «Pausar» / «Reanudar» en la pulsación larga (L10-7).
    private func row(_ summary: ScheduledPaymentSummary) -> some View {
        ScheduledPaymentRowView(summary: summary, currencyCode: summary.payment.currencyCode)
            .contextMenu { pauseMenu(for: summary.payment) }
    }

    @ViewBuilder
    private func pauseMenu(for payment: ScheduledPayment) -> some View {
        if payment.isPausedByUser {
            Button {
                viewModel.setPaused(payment, paused: false)
            } label: {
                Label(L10n.UXL10.actionResume, systemImage: "play.circle")
            }
        } else if payment.isActive {
            Button {
                viewModel.setPaused(payment, paused: true)
            } label: {
                Label(L10n.UXL10.actionPause, systemImage: "pause.circle")
            }
        }
    }

    // MARK: - Timeline (L10-1 C)

    private var timelineContent: some View {
        let summaries = monthSummaries
        return Group {
            if summaries.isEmpty {
                emptyState
            } else {
                VStack(alignment: .leading, spacing: DS.Spacing.none) {
                    ForEach(Array(summaries.enumerated()), id: \.element.id) { index, summary in
                        timelineRow(summary, isLast: index == summaries.count - 1)
                    }
                }
                .padding(DS.Spacing.lg)
                .panelCard()
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private func timelineAmount(_ summary: ScheduledPaymentSummary, state: ScheduledPaymentRowState) -> some View {
        Text(ScheduledPaymentRowView.amountText(
            summary, appPreferences: appPreferences, isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode))
            .font(DS.Typography.label)
            .foregroundStyle(ScheduledPaymentRowView.amountColor(state: state, isIncome: summary.payment.isIncome))
            .lineLimit(1)
    }

    private func timelineRow(_ summary: ScheduledPaymentSummary, isLast: Bool) -> some View {
        let state = summary.rowState
        let isToday = Calendar.current.isDateInToday(summary.dueDate)
        let dotColor = ScheduledPaymentListLogic.dotStatus(for: state).color(accent: theme.accent)
        let isFilled = state == .paid || state == .overdue

        return NavigationLink(value: summary.payment.persistentModelID) {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                VStack(spacing: DS.Spacing.none) {
                    ZStack {
                        Circle()
                            .fill(isFilled ? dotColor : Color(.tertiarySystemFill))
                            .frame(width: 34, height: 34)
                        if isToday {
                            Circle()
                                .stroke(theme.accent, lineWidth: 2)
                                .frame(width: 34, height: 34)
                        }
                        Text(ScheduledPaymentDateText.day(summary.dueDate))
                            .font(DS.Typography.labelSmall)
                            .fontWeight(.bold)
                            .foregroundStyle(isFilled ? theme.onFill(dotColor) : .primary)
                    }
                    if !isLast {
                        Rectangle()
                            .fill(Color(.separator))
                            .frame(width: 2)
                            .frame(minHeight: DS.Spacing.xl)
                    }
                }
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    // Con el texto al máximo el importe baja bajo el nombre, entero (barrido final 2.2): al lado se cortaba.
                    // El logo del servicio va delante del nombre en las dos formas (card 9nn7, 2.3). El día sigue en el
                    // círculo de la línea, que es lo que la ordena.
                    if dynamicTypeSize.isAccessibilitySize {
                        HStack(alignment: .center, spacing: DS.Spacing.sm) {
                            timelineBrandBadge(summary)
                            Text(summary.payment.name)
                                .font(DS.Typography.label)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                        }
                        timelineAmount(summary, state: state)
                    } else {
                        HStack(alignment: .center, spacing: DS.Spacing.sm) {
                            timelineBrandBadge(summary)
                            Text(summary.payment.name)
                                .font(DS.Typography.label)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer(minLength: DS.Spacing.sm)
                            timelineAmount(summary, state: state)
                        }
                    }
                    // Con el texto al máximo, la insignia y la cuenta una debajo de otra: al lado, «Pagado» salía «Paga…».
                    statusLineLayout(spacing: DS.Spacing.sm) {
                        ScheduledPaymentStatusPill(state: state, isIncome: summary.payment.isIncome)
                        if let account = summary.payment.account?.name, !summary.payment.isGroupPayment {
                            Text(account)
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.bottom, isLast ? DS.Spacing.none : DS.Spacing.lg)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { pauseMenu(for: summary.payment) }
        .accessibilityIdentifier("scheduled_timeline_row")
    }

    // MARK: - Calendar (opción A, Jürgen 29-nov-2026)

    /// A todo el ancho y sin tarjeta: el mes en tres cápsulas arriba, celdas altas con el día y un mosaico de logos (sin
    /// montos: se confundían con el número del día), y debajo la lista del día elegido con su total.
    private var calendarContent: some View {
        VStack(spacing: DS.Spacing.md) {
            monthTotalsCapsules
                .padding(.horizontal, DS.Spacing.lg)
            calendarGrid
                .padding(.horizontal, DS.Spacing.sm)
            monthPaymentsList
                .padding(.horizontal, DS.Spacing.lg)
        }
    }

    private var summariesByDay: [Int: [ScheduledPaymentSummary]] {
        Dictionary(grouping: monthSummaries) { Calendar.current.component(.day, from: $0.dueDate) }
    }

    /// Alto de una celda: con texto de accesibilidad crece (≈86 pt) para que quepa el día más grande; el mosaico no crece.
    private var calendarCellHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 86 : 72
    }

    // MARK: Cápsulas del mes

    /// Las fechas del mes tal como cuentan en sus totales, para la cabecera y las cápsulas.
    private var monthItems: [ScheduledPaymentCalendarLogic.MonthItem] {
        monthSummaries.map { summary in
            ScheduledPaymentCalendarLogic.MonthItem(
                amount: summary.displayAmount,
                currencyCode: summary.displayCurrencyCode,
                isIncome: summary.payment.isIncome,
                isActive: summary.payment.isActive,
                isPaid: summary.isPaidForMonth,
                isSkipped: summary.isSkippedForMonth,
                isOverdue: summary.rowState == .overdue,
                isEstimate: summary.isAmountEstimate
            )
        }
    }

    private var monthTotals: ScheduledPaymentCalendarLogic.RatedMonthTotals {
        let target = currencyCode
        // La misma conversión que la cabecera (`ScheduledPaymentsViewModel.ensureMonthlyTotalsCached`).
        return ScheduledPaymentCalendarLogic.ratedMonthTotals(monthItems) { amount, source in
            guard source != target, amount > 0 else { return (amount, false) }
            let converted = CurrencyConverter.shared.convertCheckedWithLatestRate(
                Decimal(amount), from: source, to: target, context: modelContext
            )
            return (NSDecimalNumber(decimal: converted.amount).doubleValue, !converted.quality.isExact)
        }
    }

    /// Pagado, por pagar y vencido; la de vencido solo si hay algo vencido. Si no caben en una fila, una debajo de otra.
    private var monthTotalsCapsules: some View {
        let totals = monthTotals
        let estimates = ScheduledPaymentCalendarLogic.monthEstimates(monthItems)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Spacing.sm) { monthCapsules(totals, estimates) }
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: DS.Spacing.xs) { monthCapsules(totals, estimates) }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func monthCapsules(
        _ totals: ScheduledPaymentCalendarLogic.RatedMonthTotals, _ estimates: ScheduledPaymentCalendarLogic.MonthEstimates
    ) -> some View {
        totalCapsule(
            Image(systemName: "checkmark.circle.fill"), primary: .white, secondary: theme.accent,
            label: L10n.UXL10.statePaid, value: totals.paid.total,
            isEstimate: estimates.paid || totals.paid.isApproximate,
            id: "scheduled_calendar_total_paid"
        )
        totalCapsule(
            Image(systemName: "circle"), primary: .secondary, secondary: .secondary,
            label: L10n.UXL10.sectionToPay, value: totals.toPay.total,
            isEstimate: estimates.toPay || totals.toPay.isApproximate,
            id: "scheduled_calendar_total_to_pay"
        )
        if totals.overdue.total > 0 {
            totalCapsule(
                Image(systemName: "exclamationmark.circle.fill"), primary: .white, secondary: Color.hotPink,
                label: L10n.UXL10.stateOverdue, value: totals.overdue.total,
                isEstimate: estimates.overdue || totals.overdue.isApproximate,
                id: "scheduled_calendar_total_overdue"
            )
        }
    }

    private func totalCapsule(
        _ image: Image, primary: Color, secondary: Color, label: String, value: Double, isEstimate: Bool, id: String
    ) -> some View {
        let amount = appPreferences.currency(value, currencyCode: currencyCode, isEstimate: isEstimate)
        return HStack(spacing: DS.Spacing.xs) {
            image
                .font(DS.Typography.labelSmall)
                .symbolRenderingMode(.palette)
                .foregroundStyle(primary, secondary)
            Text(amount)
                .font(DS.Typography.labelSmall)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.sm)
        .background(Capsule().fill(Color(.tertiarySystemFill)))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(amount)
        .accessibilityIdentifier(id)
    }

    // MARK: Rejilla

    private var calendarGrid: some View {
        let calendar = Calendar.current
        let month = viewModel.selectedMonth
        let daysInMonth = calendar.range(of: .day, in: .month, for: month)?.count ?? 30

        let firstDayOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
        let firstDayWeekday = calendar.component(.weekday, from: firstDayOfMonth)
        let emptyCellsCount = (firstDayWeekday - appPreferences.firstWeekday.rawValue + 7) % 7
        let byDay = summariesByDay

        var cellData: [Int?] = Array(repeating: nil, count: emptyCellsCount)
        for day in 1...daysInMonth {
            cellData.append(day)
        }

        return VStack(spacing: DS.Spacing.sm) {
            weekdayHeaders

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.xs), count: 7), spacing: DS.Spacing.xs) {
                ForEach(Array(cellData.enumerated()), id: \.offset) { _, dayOrNil in
                    if let day = dayOrNil {
                        calendarDayCell(day: day, summaries: byDay[day]?.sorted { ScheduledPaymentSummary.isOrderedBefore($0, $1) } ?? [])
                    } else {
                        Color.clear
                            .frame(height: calendarCellHeight)
                    }
                }
            }

            ScheduledPaymentCalendarLegend()
                .padding(.top, DS.Spacing.xs)
        }
        // El día elegido se marca animado (card C2); la lista de debajo cambia en seco.
        .dsAnimation(DS.Animation.selection, value: selectedDay, reduceMotion: reduceMotion)
    }

    private var weekdayHeaders: some View {
        var localeCalendar = Calendar.current
        localeCalendar.locale = AppLocale.current // las iniciales en el idioma de la app, no en el del sistema
        let symbols = localeCalendar.veryShortWeekdaySymbols
        let startIndex = appPreferences.firstWeekday.rawValue - 1
        let reorderedSymbols = Array(symbols[startIndex...]) + Array(symbols[..<startIndex])

        return HStack(spacing: DS.Spacing.xs) {
            ForEach(Array(reorderedSymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(DS.Typography.labelTiny)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    /// Una celda: el día arriba a la izquierda (hoy, en cápsula del acento), la marca de estado arriba a la derecha y el
    /// mosaico de logos debajo. Sin montos.
    private func calendarDayCell(day: Int, summaries: [ScheduledPaymentSummary]) -> some View {
        let isToday = isCurrentDay(day)
        let isSelected = selectedDay == day
        let hasPayments = !summaries.isEmpty
        let mark = ScheduledPaymentCalendarLogic.dayMark(
            summaries.map { ScheduledPaymentListLogic.dotStatus(for: $0.rowState) }
        )

        return Button {
            selectedDay = selectedDay == day ? nil : day
        } label: {
            VStack(spacing: DS.Spacing.none) {
                HStack(alignment: .top, spacing: DS.Spacing.none) {
                    calendarDayNumber(day, isToday: isToday)
                    Spacer(minLength: DS.Spacing.none)
                    if let mark {
                        ScheduledPaymentCalendarDayMarkView(mark: mark)
                    }
                }
                Spacer(minLength: DS.Spacing.none)
                if let mosaic = ScheduledPaymentCalendarLogic.mosaic(count: summaries.count) {
                    calendarMosaic(summaries, mosaic: mosaic)
                        .frame(maxWidth: .infinity)
                }
                Spacer(minLength: DS.Spacing.none)
            }
            .padding(DS.Spacing.xs)
            .frame(maxWidth: .infinity)
            .frame(height: calendarCellHeight)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                    .fill(cellBackground(isSelected: isSelected, hasPayments: hasPayments))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                    .strokeBorder(isSelected ? theme.accent : Color.clear, lineWidth: 2)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(calendarDayAccessibilityLabel(day: day, summaries: summaries))
        .accessibilityValue(calendarDayAccessibilityValue(mark))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("scheduled_calendar_day_\(day)")
    }

    private func calendarDayNumber(_ day: Int, isToday: Bool) -> some View {
        Text(verbatim: "\(day)")
            .font(DS.Typography.labelSmall)
            .fontWeight(isToday ? .bold : .semibold)
            .monospacedDigit()
            .foregroundStyle(isToday ? theme.onAccent : Color.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, isToday ? DS.Spacing.xs : DS.Spacing.none)
            .background {
                if isToday {
                    Capsule().fill(theme.accent)
                }
            }
            // Crece con el texto hasta lo que cabe en la celda alta.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// Un pago: su logo de 26 pt. De 2 a 4: rejilla de 20 pt (dos por fila). Con 5 o más: tres logos y «+N».
    @ViewBuilder
    private func calendarMosaic(
        _ summaries: [ScheduledPaymentSummary], mosaic: ScheduledPaymentCalendarLogic.Mosaic
    ) -> some View {
        let shown = Array(summaries.prefix(mosaic.logos))
        if !mosaic.isGrid, let only = shown.first {
            calendarMark(only, diameter: mosaic.diameter)
        } else {
            let slots = mosaic.logos + (mosaic.overflow > 0 ? 1 : 0)
            let rows = (slots + 1) / 2
            VStack(spacing: DS.Spacing.xxs) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: DS.Spacing.xxs) {
                        ForEach(row * 2..<min(row * 2 + 2, slots), id: \.self) { index in
                            if index < shown.count {
                                calendarMark(shown[index], diameter: mosaic.diameter)
                            } else {
                                calendarOverflowBadge(mosaic.overflow, diameter: mosaic.diameter)
                            }
                        }
                    }
                }
            }
        }
    }

    private func calendarOverflowBadge(_ count: Int, diameter: CGFloat) -> some View {
        Text(verbatim: "+\(count)")
            .font(.system(size: 9, weight: .bold, design: .rounded)) // A11Y-DT: «+N» del mosaico, del tamaño del logo
            .foregroundStyle(.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(Color(.systemGray3)))
            .accessibilityHidden(true)
    }

    /// La marca de un pago en su día: su logo (o su inicial) o, sin logo, el icono de su subcategoría, del mismo tamaño.
    /// Pagado, atenuado.
    @ViewBuilder
    private func calendarMark(_ summary: ScheduledPaymentSummary, diameter: CGFloat) -> some View {
        let isDimmed = summary.rowState == .paid
        if let logo = PagoLogoComercio.logo(for: summary.payment) {
            PaymentLogoCalendarMark(logo: logo, diameter: diameter, isDimmed: isDimmed)
        } else {
            PaymentIconCalendarMark(icon: summary.icon, colorHex: summary.color, diameter: diameter, isDimmed: isDimmed)
        }
    }

    private func cellBackground(isSelected: Bool, hasPayments: Bool) -> Color {
        if isSelected {
            return theme.accent.opacity(0.18)
        } else if hasPayments {
            return Color(.tertiarySystemFill).opacity(0.7)
        } else {
            return Color(.tertiarySystemFill).opacity(0.3)
        }
    }

    /// VoiceOver: la fecha y los pagos de ese día (la celda ya no enseña nombres ni montos).
    private func calendarDayAccessibilityLabel(day: Int, summaries: [ScheduledPaymentSummary]) -> String {
        let date = selectedDayLabel(day: day)
        guard !summaries.isEmpty else { return date }
        return ([date] + summaries.map(\.payment.name)).joined(separator: ", ")
    }

    private func calendarDayAccessibilityValue(_ mark: ScheduledPaymentCalendarLogic.DayMark?) -> String {
        switch mark {
        case .overdue: return L10n.UXL10.stateOverdue
        case .allPaid: return L10n.UXL10.statePaid
        case nil: return ""
        }
    }

    private func isCurrentDay(_ day: Int) -> Bool {
        let calendar = Calendar.current
        let today = Date.now
        let displayedMonth = viewModel.selectedMonth

        return calendar.component(.day, from: today) == day &&
               calendar.component(.month, from: today) == calendar.component(.month, from: displayedMonth) &&
               calendar.component(.year, from: today) == calendar.component(.year, from: displayedMonth)
    }

    // MARK: Lista del día

    /// El total del día elegido, una cifra por divisa («S/ 1,525.80 + US$ 17.99»). La divisa que suma algún monto
    /// estimado lleva «≈», como sus filas.
    private func dayTotalText(_ summaries: [ScheduledPaymentSummary]) -> String {
        let estimated = Set(summaries.filter(\.isAmountEstimate).map(\.displayCurrencyCode))
        return ScheduledPaymentCalendarLogic.dayTotals(summaries.map { ($0.displayAmount, $0.displayCurrencyCode) })
            .map { appPreferences.currency($0.value, currencyCode: $0.currencyCode,
                                           isEstimate: estimated.contains($0.currencyCode)) }
            .joined(separator: " + ")
    }

    private var monthPaymentsList: some View {
        let summaries: [ScheduledPaymentSummary]
        if let selectedDay {
            summaries = summariesByDay[selectedDay]?.sorted { ScheduledPaymentSummary.isOrderedBefore($0, $1) } ?? []
        } else {
            summaries = monthSummaries
        }

        return VStack(alignment: .leading, spacing: DS.Spacing.md) {
            if let day = selectedDay {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(selectedDayLabel(day: day))
                            .font(DS.Typography.headline)
                            .foregroundStyle(.primary)
                        if !summaries.isEmpty {
                            Text(dayTotalText(summaries))
                                .font(DS.Typography.subheadline)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("scheduled_calendar_day_total")
                        }
                    }

                    Spacer()

                    Button {
                        selectedDay = nil
                    } label: {
                        Text(NSLocalizedString("scheduled.calendar.show.all", comment: ""))
                            .font(DS.Typography.labelSmall)
                            .foregroundStyle(theme.accentText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("scheduled_calendar_show_all")
                }
            }

            if summaries.isEmpty {
                Text(selectedDay != nil
                     ? NSLocalizedString("scheduled.calendar.day.empty", comment: "")
                     : NSLocalizedString("scheduled.calendar.month.empty", comment: ""))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DS.Spacing.xl)
            } else {
                ForEach(summaries) { summary in
                    row(summary)
                }
            }
        }
        .padding(.top, DS.Spacing.xs)
    }

    private func selectedDayLabel(day: Int) -> String {
        let calendar = Calendar.current
        let month = viewModel.selectedMonth
        let components = calendar.dateComponents([.year, .month], from: month)

        if let date = calendar.date(from: DateComponents(year: components.year, month: components.month, day: day)) {
            let formatter = DateFormatter()
            formatter.locale = AppLocale.current // en el idioma de la app; por llamada, porque el idioma cambia en caliente
            formatter.dateStyle = .long
            formatter.timeStyle = .none
            return formatter.string(from: date)
        }
        return "\(day)"
    }

    // MARK: - Empty State

    /// Con pagos que caen otros meses, «Sin pagos este mes»: «Aún no tienes pagos planificados» se lo decía a quien
    /// acababa de crear uno para el día 1 del mes que viene.
    @ViewBuilder
    private var emptyState: some View {
        Group {
            if payments.isEmpty {
                YalaEmptyState.noScheduledPayments(icon: emptyStateIcon)
            } else {
                YalaEmptyState(
                    icon: emptyStateIcon,
                    title: NSLocalizedString("scheduled.calendar.month.empty", comment: ""),
                    message: nil
                )
            }
        }
        .padding(.top, DS.Spacing.xxxl)
    }

    private var emptyStateIcon: String {
        switch tab {
        case .recurring:
            return "arrow.trianglehead.2.clockwise.rotate.90"
        case .subscriptions:
            return "creditcard.and.123"
        case .all:
            return "calendar.badge.clock"
        }
    }
}
