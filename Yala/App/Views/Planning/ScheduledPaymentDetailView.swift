//
//  ScheduledPaymentDetailView.swift
//  Yala
//
//  Detalle de un pago planificado. Auditoría UX 2.2, lote 10 (Jürgen, 2026-10-15):
//
//  - L10-8 B: arriba, el estado de la próxima fecha en una píldora («Vence mañana · 15 de octubre») y las dos acciones a
//    las que se viene: «Ya lo pagué» (relleno) y «Saltar este mes» (cristal). Sin «PEN» sobre el importe. Si el mes en
//    curso ya está pagado, lo dice. «Próximos» e «Historial», como la línea de tiempo de C: cada fecha con su estado y
//    sus acciones al lado. Fuera la nota de «fechas estimadas», que contradecía el «Pagado» real.
//  - L10-7 B: «Pausar este pago» / «Reanudar».
//  - L10-9 B: «Ya lo pagué» abre la hoja de «Apuntarlo ahora» o «Ya lo apunté».
//  - L10-10 B: «Saltar este mes» explica qué hace, y tras saltar un aviso deja deshacerlo; el inverso es «No saltar».
//  - L10-11 B: «Pagar ahora» dice qué fecha paga y vuelve aquí al guardar.
//  - L10-12 B: «Ver registro» abre el detalle del registro, con su «Editar».
//  - Card 3zva (2026-11-03): con el mes en curso ya pagado, las acciones son de la próxima fecha y lo dicen: un
//    encabezado «Próximo: diciembre de 2026» sobre los botones, que nombran el mes («Ya pagué diciembre», «Saltar
//    diciembre») o, si ese mes tiene varias fechas, la fecha.
//  - YAL-394 (opción A): un préstamo del banco no enseña la ficha de un recurrente: enseña su pantalla
//    (`PrestamoPantallaView`), con las mismas acciones de la próxima cuota, el historial y «Terminar el préstamo».
//

import SwiftData
import SwiftUI

struct ScheduledPaymentDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let payment: ScheduledPayment
    @Bindable var viewModel: ScheduledPaymentsViewModel

    @State private var showEditor = false
    @State private var linkedTransactions: [TransactionItem] = []
    /// La fecha cuya hoja de «Ya lo pagué» está abierta.
    @State private var paidSheetDate: OccurrenceTarget?
    /// El registro abierto con «Ver registro» (L10-12).
    @State private var viewedTransaction: TransactionItem?
    /// El registro que «Editar» del detalle pidió abrir al cerrarse la hoja del detalle.
    @State private var transactionAwaitingEditor: TransactionItem?
    @State private var editingTransaction: TransactionItem?
    /// El borrador de «Pagar ahora» o «Apuntarlo ahora» en el formulario de la Bandeja (L10-11).
    @State private var payNowTarget: PayNowTarget?
    /// «Ya no está pagado» pregunta qué hacer con el registro (decisión 24 de 2.3, D2).
    @State private var unpaidQuestion: UnpaidQuestion?
    @State private var showsUnpaidQuestion = false
    /// «Terminar el préstamo» (YAL-394): la pregunta y su aviso de error.
    @State private var finishQuestion: PrestamoTerminarPregunta?
    @State private var showsFinishQuestion = false
    @State private var showsFinishError = false

    /// Los registros enlazados que se ven: sin los que esperan su borrado con «Deshacer» (`RecordPendingDeletion`, que es
    /// `@Observable`), así la fecha sale sin pagar en cuanto se pide el borrado y vuelve a pagada si se deshace.
    private var visibleLinkedTransactions: [TransactionItem] {
        RecordPendingDeletion.shared.visible(linkedTransactions)
    }

    // Fechas del calendario del pago (SSOT: `getPaymentDatesInMonth`). El historial son las que ya llegaron y las
    // próximas las que no, mire el mes que mire la lista (`ScheduledPaymentDetailLogic`).
    private var pastOccurrences: [Date] {
        ScheduledPaymentDetailLogic.pastOccurrences(selectedMonth: viewModel.selectedMonth, today: Date.now) { month in
            viewModel.getPaymentDatesInMonth(payment: payment, month: month)
        }
    }

    private var upcomingOccurrences: [Date] {
        guard payment.isRecurring else { return [] }
        return ScheduledPaymentDetailLogic.upcomingOccurrences(today: Date.now) { month in
            viewModel.getPaymentDatesInMonth(payment: payment, month: month)
        }
    }

    /// Qué gasto vinculado cubre cada fecha enseñada, con la regla de la lista (por mes y por orden).
    private var linkedByOccurrence: [Date: TransactionItem] {
        let occurrences = pastOccurrences + upcomingOccurrences
        let matches = ScheduledPaymentDetailLogic.linkedOccurrences(
            occurrences: occurrences,
            linkedDates: visibleLinkedTransactions.map(\.date),
            isSkipped: { payment.isDateSkipped($0) }
        )
        let linked = visibleLinkedTransactions
        var result: [Date: TransactionItem] = [:]
        for (occurrenceIndex, txIndex) in matches {
            result[occurrences[occurrenceIndex]] = linked[txIndex]
        }
        return result
    }

    /// La próxima fecha que de verdad toca: desde `nextDueDate`, la primera que no se saltó ni se pagó.
    private var nextDate: Date {
        ScheduledPaymentDetailLogic.nextDate(
            nextDueDate: payment.nextDueDate,
            linkedDates: visibleLinkedTransactions.map(\.date),
            isSkipped: { payment.isDateSkipped($0) }
        ) { month in
            viewModel.getPaymentDatesInMonth(payment: payment, month: month)
        }
    }

    /// Los datos del préstamo del banco, si este pago lo es y su calendario se puede calcular.
    private var prestamoDatos: PrestamoBancoLogic.Datos? {
        guard let datos = PrestamoBancoLogic.datos(
            principal: payment.loanPrincipal, annualRate: payment.loanAnnualRate,
            count: payment.loanInstallmentCount, firstDue: payment.loanFirstDueDate, amount: payment.amount),
              datos.plan != nil
        else { return nil }
        return datos
    }

    var body: some View {
        ScrollView {
            if let datos = prestamoDatos {
                prestamoContent(datos)
                    .padding(.vertical, DS.Spacing.xxl)
            } else {
                paymentContent
                    .padding(.vertical, DS.Spacing.xxl)
            }
        }
        .scrollViewGlassEdges()
        .yalaScreenBackground(.panel)
        .navigationTitle(payment.name)
        .navigationBarTitleDisplayMode(.inline)
        .swipeBack()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                    dismiss()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                YalaToolbarButton(systemName: "pencil", label: L10n.Action.edit) {
                    showEditor = true
                }
            }
        }
        .modifier(DetailSheets(
            payment: payment,
            viewModel: viewModel,
            showEditor: $showEditor,
            paidSheetDate: $paidSheetDate,
            viewedTransaction: $viewedTransaction,
            transactionAwaitingEditor: $transactionAwaitingEditor,
            editingTransaction: $editingTransaction,
            payNowTarget: $payNowTarget,
            onRecordInForm: { openPayNow(for: $0, kind: .record) },
            onDelete: { dismiss() },
            onRefresh: refreshPaymentData,
            onPaidSheetDismiss: paidSheetDismissed
        ))
        .modifier(UnpaidQuestionAlert(
            isPresented: $showsUnpaidQuestion,
            question: unpaidQuestion,
            isIncome: payment.isIncome,
            onDelete: deleteUnpaidRecords,
            onKeep: keepUnpaidRecords
        ))
        .modifier(PrestamoTerminarAlerts(
            isAsking: $showsFinishQuestion,
            question: finishQuestion,
            showsError: $showsFinishError,
            onConfirm: finishLoan
        ))
        .task {
            linkedTransactions = viewModel.fetchLinkedTransactions(for: payment)
        }
        .task { await openEditorIfALiveActivityAsked() }
    }

    /// Un préstamo del banco: su pantalla, con las acciones de la próxima cuota y el historial de siempre.
    private func prestamoContent(_ datos: PrestamoBancoLogic.Datos) -> some View {
        PrestamoPantallaView(
            payment: payment,
            datos: datos,
            nextDate: nextDate,
            onPayNow: { openPayNow(for: nextDate, kind: .payNow) },
            onFinish: { askFinish(datos) },
            nextActions: { actionButtons(topStatus) },
            history: {
                let linked = linkedByOccurrence
                // Un pago enlazado a una fecha que aún no llega también es historial: el pago final de «Terminar» se
                // empareja con la cuota de su mes, que puede caer días después de hoy.
                let pagadasProximas = upcomingOccurrences.filter { linked[$0] != nil }
                let dates = PrestamoTerminarLogic.historial(
                    pagadasProximas.sorted(by: >) + pastOccurrences, primera: datos.primerVencimiento,
                    conPago: { linked[$0] != nil }, calendar: .current)
                if !dates.isEmpty {
                    occurrencesSection(
                        title: L10n.Scheduled.Detail.history,
                        icon: "clock.arrow.circlepath",
                        dates: dates,
                        isPast: true
                    )
                }
            }
        )
    }

    /// Cualquier otro pago: la ficha de un recurrente.
    private var paymentContent: some View {
            VStack(spacing: DS.Spacing.xxl) {
                statusCard
                detailsCard

                if payment.isRecurring && !upcomingOccurrences.isEmpty {
                    occurrencesSection(
                        title: L10n.Scheduled.Detail.upcoming,
                        icon: "arrow.forward.circle.fill",
                        dates: upcomingOccurrences,
                        isPast: false
                    )
                }

                if !pastOccurrences.isEmpty {
                    occurrencesSection(
                        title: L10n.Scheduled.Detail.history,
                        icon: "clock.arrow.circlepath",
                        dates: pastOccurrences,
                        isPast: true
                    )
                }
            }
    }

    // MARK: - Terminar el préstamo (YAL-394)

    /// Copia las cifras al abrir la pregunta: si el préstamo cambia con ella abierta, dice lo que se vio.
    private func askFinish(_ datos: PrestamoBancoLogic.Datos) {
        guard let plan = PrestamoTerminarLogic.plan(datos, nextDueDate: payment.nextDueDate, calendar: .current)
        else { return }
        let interest = CuotasCalculo.cents(plan.interesQueSeAhorra) > 0 ? formatAmount(plan.interesQueSeAhorra) : nil
        finishQuestion = PrestamoTerminarPregunta(capitalText: formatAmount(plan.capital), interestText: interest)
        showsFinishQuestion = true
    }

    private func finishLoan() {
        DraftService.shared.setContext(modelContext)
        do {
            try PrestamoTerminarService.terminar(
                payment,
                note: L10n.PrestamoPantalla.finishNote(payment.name),
                draftService: DraftService.shared,
                currencyConverter: CurrencyConverter.shared,
                context: modelContext
            )
            DS.Haptic.success()
        } catch {
            #if DEBUG
            print("ScheduledPaymentDetailView: Error al terminar el préstamo: \(error)")
            #endif
            DS.Haptic.error()
            showsFinishError = true
        }
        refreshPaymentData()
    }

    /// «Editar» o «Elegir cuenta» de la tarjeta del pago (Live Activities 2.4): el detalle llega empujado y el editor se
    /// abre encima. Espera a que termine el empuje: una hoja pedida a mitad de la animación UIKit la descarta.
    private func openEditorIfALiveActivityAsked() async {
        guard LiveActivities24AbrirEditor.shared.consumir(payment.id) else { return }
        do {
            try await Task.sleep(for: .milliseconds(450))
        } catch {
            return
        }
        showEditor = true
    }

    // MARK: - Estado y acciones (L10-8 B)

    /// Lo que enseña la píldora de arriba.
    private enum TopStatus {
        case date(ScheduledPaymentRowState, Date)
        case finished
    }

    private var topStatus: TopStatus {
        if payment.isPausedByUser { return .date(.paused, nextDate) }
        if payment.isScheduleFinished {
            return payment.isRecurring ? .finished : .date(.paid, payment.lastPaidDate ?? payment.nextDueDate)
        }
        let focus = payment.isRecurring ? nextDate : payment.nextDueDate
        let isPaid = linkedByOccurrence[focus] != nil
        return .date(rowState(for: focus, isPaid: isPaid, isSkipped: payment.isDateSkipped(focus)), focus)
    }

    private func rowState(for date: Date, isPaid: Bool, isSkipped: Bool) -> ScheduledPaymentRowState {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: date)).day ?? 0
        // Pausado: las fechas que no se pagaron ni se saltaron dicen «Pausado», no «En 3 días» (L10-7).
        return ScheduledPaymentListLogic.rowState(
            isPaid: isPaid, isSkipped: isSkipped, isPaused: payment.isPausedByUser, daysUntilDue: days
        )
    }

    /// «Vence mañana · 15 de octubre», «Vencido · 14 de octubre», «Pagado · 1 de octubre», «Pausado».
    private func topPillText(_ status: TopStatus) -> String {
        switch status {
        case .finished:
            return L10n.UXL10.stateFinished
        case .date(let state, let date):
            let dateText = ScheduledPaymentDateText.dayMonthLong(date)
            switch state {
            case .overdue: return "\(L10n.UXL10.dueOverdue) · \(dateText)"
            case .dueToday: return L10n.UXL10.dueToday
            case .dueTomorrow: return "\(L10n.UXL10.dueTomorrow) · \(dateText)"
            case .dueInDays(let days): return "\(L10n.UXL10.dueInDays(days)) · \(dateText)"
            case .paid:
                return "\(payment.isIncome ? L10n.UXL10.stateReceived : L10n.UXL10.statePaid) · \(dateText)"
            case .skipped: return "\(L10n.UXL10.stateSkipped) · \(dateText)"
            case .paused: return L10n.UXL10.statePaused
            }
        }
    }

    private func topPillState(_ status: TopStatus) -> ScheduledPaymentRowState {
        switch status {
        case .finished: return .paused
        case .date(let state, _): return state
        }
    }

    /// El mes en curso ya está hecho: todas sus fechas pagadas o saltadas, y la próxima cae más adelante.
    private var currentMonthSettled: Bool {
        let linked = linkedByOccurrence
        return ScheduledPaymentDetailLogic.currentMonthSettled(
            isRecurring: payment.isRecurring,
            isActive: payment.isActive,
            datesThisMonth: viewModel.getPaymentDatesInMonth(payment: payment, month: .now),
            nextDate: nextDate,
            now: .now
        ) { linked[$0] != nil || payment.isDateSkipped($0) }
    }

    /// Con el mes en curso hecho, si se pagó, se saltó o las dos cosas: saltar no es pagar (lote 04 de mejoras
    /// necesarias 2.3; tras «Saltar este mes» el detalle decía «Noviembre de 2026 ya está pagado»).
    private var settledMonth: ScheduledPaymentDetailLogic.SettledMonth {
        let linked = linkedByOccurrence
        return ScheduledPaymentDetailLogic.settledMonth(
            datesThisMonth: viewModel.getPaymentDatesInMonth(payment: payment, month: .now)
        ) { linked[$0] != nil }
    }

    @ViewBuilder
    private var settledMonthLabel: some View {
        switch settledMonth {
        case .paid:
            Label(
                L10n.UXL10.monthAlreadyPaid(ScheduledPaymentDateText.monthYear(.now)),
                systemImage: "checkmark.circle.fill"
            )
            .font(DS.Typography.label)
            .foregroundStyle(theme.accentText)
            .accessibilityIdentifier("scheduled_detail_month_paid")
        case .skipped:
            Label(
                L10n.UXL10.monthSkipped(ScheduledPaymentDateText.monthYearInline(.now)),
                systemImage: "forward.end.fill"
            )
            .font(DS.Typography.label)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("scheduled_detail_month_skipped")
        case .mixed:
            Label(
                L10n.UXL10.monthSettled(ScheduledPaymentDateText.monthYear(.now)),
                systemImage: "checkmark.circle"
            )
            .font(DS.Typography.label)
            .foregroundStyle(theme.accentText)
            .accessibilityIdentifier("scheduled_detail_month_settled")
        }
    }

    /// A qué fecha apuntan «Ya lo pagué» y «Saltar»: con el mes en curso hecho, a la próxima, y lo dicen (card 3zva).
    private func actionTarget(for date: Date) -> ScheduledPaymentDetailLogic.ActionTarget {
        ScheduledPaymentDetailLogic.actionTarget(
            currentMonthSettled: currentMonthSettled,
            nextDate: date,
            datesInNextDateMonth: viewModel.getPaymentDatesInMonth(payment: payment, month: date).count
        )
    }

    private var statusCard: some View {
        let status = topStatus
        return VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            Text(topPillText(status))
                .font(DS.Typography.badgeLabel)
                .modifier(TopPillStyle(state: topPillState(status), accent: theme.accent))
                .accessibilityIdentifier("scheduled_detail_status")

            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(formatAmount(payment.amount, isEstimate: payment.isVariableAmount))
                    .font(DS.Typography.largeTitle)
                    // Crece con el texto del sistema y, si un importe largo no cabe, se encoge en vez de cortarse.
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(payment.isIncome ? Color.incomeAmount : .primary)

                Text(subtitle)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)

                if payment.isVariableAmount {
                    Text(L10n.Scheduled.VariableAmount.badge)
                        .font(DS.Typography.caption)
                        .padding(.horizontal, DS.Spacing.sm)
                        .padding(.vertical, DS.Spacing.xxs)
                        .background(DS.Semantic.infoBackground)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
                }

                if currentMonthSettled {
                    settledMonthLabel
                }
            }

            actionButtons(status)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.xl)
        .solidCard(padding: 0, radius: DS.Panel.widgetRadius)
    }

    @ViewBuilder
    private func actionButtons(_ status: TopStatus) -> some View {
        if payment.isPausedByUser {
            filledButton(L10n.UXL10.actionResume, identifier: "scheduled_detail_resume_button") {
                viewModel.setPaused(payment, paused: false)
                refreshPaymentData()
            }
        } else if case .date(let state, let date) = status, state != .paid, state != .skipped {
            let target = actionTarget(for: date)
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                if target != .current {
                    nextTargetHeader(target)
                }
                // Si los dos botones no caben en una fila van uno debajo del otro: con el mes o la fecha en el texto, y
                // también con el mes en curso y el texto al máximo, donde salían «Ya lo… / Salta…» (barrido final 2.2).
                // A tamaño normal, la fila de siempre.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: DS.Spacing.md) { actionButtonPair(date: date, target: target) }
                    VStack(spacing: DS.Spacing.sm) { actionButtonPair(date: date, target: target) }
                }
                if payment.isRecurring {
                    Text(skipHelp(target))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func actionButtonPair(date: Date, target: ScheduledPaymentDetailLogic.ActionTarget) -> some View {
        filledButton(paidTitle(target), identifier: "scheduled_detail_paid_button") {
            paidSheetDate = OccurrenceTarget(date: date)
        }
        if payment.isRecurring {
            glassButton(skipTitle(target), identifier: "scheduled_detail_skip_button") {
                skip(date)
            }
            // La línea de debajo explica Saltar; VoiceOver la oye en el propio botón (lote 04 de mejoras necesarias 2.3).
            .accessibilityHint(skipHelp(target))
        }
    }

    /// El encabezado de las acciones cuando no son del mes en curso: una línea que separa lo hecho de lo que toca y el
    /// mes en titular, con más peso que la ayuda gris de debajo (Jürgen pidió que se viera, no solo que se leyera).
    private func nextTargetHeader(_ target: ScheduledPaymentDetailLogic.ActionTarget) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Divider()
            Label {
                Text(nextHeaderText(target))
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)
            } icon: {
                Image(systemName: "calendar")
                    .font(DS.Typography.headline)
                    .foregroundStyle(theme.accentText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("scheduled_detail_next_target")
        }
        .padding(.bottom, DS.Spacing.xs)
    }

    private func nextHeaderText(_ target: ScheduledPaymentDetailLogic.ActionTarget) -> String {
        switch target {
        case .current: return ""
        case .nextMonth(let date): return L10n.UXL10.nextHeader(ScheduledPaymentDateText.monthYearInline(date))
        case .nextDate(let date): return L10n.UXL10.nextHeader(ScheduledPaymentDateText.dayMonthLong(date))
        }
    }

    private func paidTitle(_ target: ScheduledPaymentDetailLogic.ActionTarget) -> String {
        switch target {
        case .current:
            return payment.isIncome ? L10n.UXL10.actionReceived : L10n.UXL10.actionPaid
        case .nextMonth(let date):
            let month = ScheduledPaymentDateText.monthName(date)
            return payment.isIncome ? L10n.UXL10.actionReceivedMonth(month) : L10n.UXL10.actionPaidMonth(month)
        case .nextDate(let date):
            let day = ScheduledPaymentDateText.dayMonth(date)
            return payment.isIncome ? L10n.UXL10.actionReceivedDate(day) : L10n.UXL10.actionPaidDate(day)
        }
    }

    private func skipTitle(_ target: ScheduledPaymentDetailLogic.ActionTarget) -> String {
        switch target {
        case .current: return L10n.UXL10.actionSkipMonth
        case .nextMonth(let date): return L10n.UXL10.actionSkipNamedMonth(ScheduledPaymentDateText.monthName(date))
        case .nextDate(let date): return L10n.UXL10.actionSkipDate(ScheduledPaymentDateText.dayMonth(date))
        }
    }

    private func skipHelp(_ target: ScheduledPaymentDetailLogic.ActionTarget) -> String {
        switch target {
        case .current: return L10n.UXL10.actionSkipHelp
        case .nextMonth(let date): return L10n.UXL10.actionSkipHelpMonth(ScheduledPaymentDateText.monthName(date))
        case .nextDate(let date): return L10n.UXL10.actionSkipHelpDate(ScheduledPaymentDateText.dayMonthLong(date))
        }
    }

    private func filledButton(_ title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.bodyBold)
                .foregroundStyle(.thOnAccent)
                // Con el texto al máximo, apilado, el título baja de línea entero en vez de cortarse.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .center : .leading)
                .minimumScaleFactor(0.8)
                // Aire a los lados: con el mes en el texto, el botón no llega al borde de la cápsula y, si no cabe,
                // la pareja se apila (card 3zva).
                .padding(.horizontal, DS.Spacing.md)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.md)
                .background(Capsule().fill(theme.accent))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func glassButton(_ title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.bodyBold)
                .foregroundStyle(.primary)
                // Con el texto al máximo, apilado, el título baja de línea entero en vez de cortarse.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .center : .leading)
                .minimumScaleFactor(0.8)
                // Aire a los lados: con el mes en el texto, el botón no llega al borde de la cápsula y, si no cabe,
                // la pareja se apila (card 3zva).
                .padding(.horizontal, DS.Spacing.md)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.md)
                .glassEffect(.regular.interactive(), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    /// «Mensual · Cuenta Principal · Telefonía».
    private var subtitle: String {
        var parts = [frequencyDescription]
        if !payment.isGroupPayment, let account = payment.account?.name { parts.append(account) }
        if let subcategory = payment.subcategory?.name { parts.append(subcategory) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Ficha y pausa (L10-7)

    private var detailsCard: some View {
        VStack(spacing: DS.Spacing.md) {
            if payment.isRecurring {
                detailRow(icon: "calendar", label: L10n.Scheduled.Detail.nextDate, value: formatDate(nextDate))
                if let endDate = payment.endDate {
                    detailRow(icon: "calendar.badge.minus", label: L10n.Scheduled.Detail.endDate, value: formatDate(endDate))
                }
            } else {
                detailRow(icon: "calendar", label: L10n.Scheduled.Editor.paymentDate, value: formatDate(payment.nextDueDate))
            }
            if let reminder = ScheduledPaymentReminderText.text(
                onDueDate: payment.notifyOnDueDate, daysBefore: payment.notifyDaysBefore) {
                detailRow(icon: "bell", label: L10n.AsistentePagoPlanificado.resumenAviso, value: reminder)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("scheduled_detail_reminder")
            }
            if let note = payment.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
                noteRow(note)
            }

            if !payment.isScheduleFinished {
                Divider()
                if payment.isPausedByUser {
                    Text(L10n.UXL10.actionPauseHelp)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        glassButton(L10n.UXL10.actionPause, identifier: "scheduled_detail_pause_button") {
                            viewModel.setPaused(payment, paused: true)
                            refreshPaymentData()
                        }
                        Text(L10n.UXL10.actionPauseHelp)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(DS.Spacing.xl)
        .solidCard(padding: 0, radius: DS.Panel.widgetRadius)
    }

    /// La nota, debajo de su rótulo y entera: puede tener varias líneas (PAGO-44).
    private func noteRow(_ note: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.md) {
            Image(systemName: "note.text")
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
                .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(L10n.Transaction.note)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                Text(note)
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scheduled_detail_note")
    }

    private func detailRow(icon: String, label: String, value: String) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.xs) {
            Image(systemName: icon)
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
                .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : 24)
                .accessibilityHidden(true)

            Text(label)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            Text(value)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
        }
    }

    // MARK: - Fechas: estado y acciones por fecha (L10-8 C)

    private func occurrencesSection(title: String, icon: String, dates: [Date], isPast: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: icon)
                    .foregroundStyle(isPast ? Color.secondary : theme.accentText)
                    .accessibilityHidden(true)
                Text(title)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
            }
            .padding(.leading, DS.Spacing.xs)

            VStack(spacing: DS.Spacing.none) {
                ForEach(Array(dates.enumerated()), id: \.offset) { index, date in
                    occurrenceRow(date: date, isPast: isPast)
                    if index < dates.count - 1 {
                        SubsectionDivider()
                    }
                }
            }
            .panelCard()
        }
    }

    private func occurrenceRow(date: Date, isPast: Bool) -> some View {
        let isSkipped = payment.isDateSkipped(date)
        let linkedTx = linkedByOccurrence[date]
        let state = rowState(for: date, isPaid: linkedTx != nil, isSkipped: isSkipped)

        return Menu {
            occurrenceActions(date: date, state: state, linkedTx: linkedTx, isPast: isPast)
        } label: {
            HStack(spacing: DS.Spacing.md) {
                VStack(spacing: DS.Spacing.xxs) {
                    Text(ScheduledPaymentDateText.day(date))
                        .font(DS.Typography.title3.weight(.bold))
                        .foregroundStyle(state == .paid || state == .skipped ? .secondary : .primary)
                    Text(ScheduledPaymentDateText.monthAbbreviation(date))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.tertiary)
                }
                .frame(width: 40)

                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(ScheduledPaymentDateText.full(linkedTx?.date ?? date))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    ScheduledPaymentStatusPill(state: state, isIncome: payment.isIncome)
                }

                Spacer(minLength: DS.Spacing.sm)

                let displayAmount = linkedTx.map { abs($0.amount) } ?? payment.amount
                Text(formatAmount(displayAmount, isEstimate: linkedTx == nil && payment.isVariableAmount))
                    .font(DS.Typography.label)
                    .foregroundStyle(state == .overdue ? Color.hotPink : (state == .paid || state == .skipped ? .secondary : .primary))

                Image(systemName: "ellipsis.circle")
                    .font(DS.Typography.body)
                    .foregroundStyle(theme.accentText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(L10n.UXL10.dateActions)
        .accessibilityIdentifier("scheduled_occurrence")
    }

    @ViewBuilder
    private func occurrenceActions(date: Date, state: ScheduledPaymentRowState, linkedTx: TransactionItem?, isPast: Bool) -> some View {
        if state == .paid {
            if let linkedTx {
                Button {
                    viewedTransaction = linkedTx
                } label: {
                    Label(L10n.Scheduled.Detail.viewRecord, systemImage: "doc.text.magnifyingglass")
                }
                .accessibilityIdentifier("scheduled_view_record_button")
            }
            Button(role: .destructive) {
                askUnpaid(date: linkedTx?.date ?? date)
            } label: {
                Label(L10n.Scheduled.Detail.unlink, systemImage: "minus.circle")
            }
            .accessibilityIdentifier("scheduled_unlink_button")
        } else if state == .skipped {
            Button {
                viewModel.unskipOccurrence(payment: payment, date: date)
            } label: {
                Label(L10n.Scheduled.Detail.skipUndo, systemImage: "arrow.uturn.backward")
            }
            .accessibilityIdentifier("scheduled_unskip_button")
        } else {
            Button {
                paidSheetDate = OccurrenceTarget(date: date)
            } label: {
                Label(payment.isIncome ? L10n.UXL10.actionReceived : L10n.UXL10.actionPaid, systemImage: "checkmark.circle")
            }
            .accessibilityIdentifier("scheduled_mark_paid_button")
            // «Pagar ahora» solo en la próxima fecha que aún no llegó: pagar por adelantado (L10-11).
            let isFirstUpcoming = upcomingOccurrences.first.map { Calendar.current.isDate($0, inSameDayAs: date) } == true
            if !isPast, !payment.isGroupPayment, isFirstUpcoming || !payment.isRecurring {
                Button {
                    openPayNow(for: date, kind: .payNow)
                } label: {
                    Label(L10n.Scheduled.Detail.advance, systemImage: "arrow.uturn.backward.circle")
                }
                .accessibilityIdentifier("scheduled_pay_now_button")
            }
            if payment.isRecurring {
                Button {
                    skip(date)
                } label: {
                    Label {
                        Text(L10n.UXL10.actionSkip)
                        Text(L10n.UXL10.actionSkipHelp)
                    } icon: {
                        Image(systemName: "arrow.uturn.forward.circle")
                    }
                }
                .accessibilityIdentifier("scheduled_skip_button")
            }
        }
    }

    // MARK: - Acciones

    /// Salta la fecha y avisa con «Deshacer» (L10-10 B): explica sin añadir un paso a una acción que se puede deshacer.
    private func skip(_ date: Date) {
        viewModel.skipOccurrence(payment: payment, date: date)
        DraftDiscardUndoNotice.show(
            message: L10n.UXL10.skipped(ScheduledPaymentDateText.dayMonthLong(date)),
            systemImage: "arrow.uturn.forward.circle",
            undoTitle: L10n.Inbox.undoDiscard,
            noticeIdentifier: "scheduled_skip_notice",
            undoIdentifier: "scheduled_skip_undo"
        ) {
            // Deshacer, solo si la fecha volvió de verdad (card C3; mapa de `DS.Haptic`).
            if viewModel.unskipOccurrence(payment: payment, date: date) { DS.Haptic.success() }
        }
    }

    /// «Pagar ahora» (adelantar, L10-11) o «Apuntarlo ahora» sin cuenta o subcategoría (L10-9).
    private enum PayNowKind { case payNow, record }

    /// Abre el formulario de la Bandeja para pagar esa fecha, con un título que la nombra.
    private func openPayNow(for date: Date, kind: PayNowKind) {
        guard let (draft, isNew) = viewModel.draftForPaying(payment, occurrence: date) else { return }
        let dateText = ScheduledPaymentDateText.dayMonthLong(date)
        let title = kind == .payNow ? L10n.UXL10.payNowTitle(dateText) : L10n.UXL10.recordTitle(dateText)
        payNowTarget = PayNowTarget(draft: draft, isNew: isNew, title: title)
    }

    // MARK: - Deshacer «Apuntar» y «Ya no está pagado» (decisión 24 de 2.3)

    /// Al cerrarse «Ya lo pagué»: si «Apuntarlo ahora» guardó, el aviso «Apuntaste S/ X en <cuenta> · Deshacer» (D1).
    private func paidSheetDismissed() {
        refreshPaymentData()
        guard let undo = viewModel.takeRecordedPaymentAwaitingNotice() else { return }
        let amount = appPreferences.currency(undo.amount, currencyCode: undo.currencyCode, forceFullPrecision: true)
        let message = undo.accountName.map { L10n.Finde23.recorded(amount, $0) } ?? L10n.Finde23.recordedNoAccount(amount)
        DraftDiscardUndoNotice.show(
            message: message,
            systemImage: "checkmark.circle",
            undoTitle: L10n.Inbox.undoDiscard,
            noticeIdentifier: "scheduled_recorded_notice",
            undoIdentifier: "scheduled_recorded_undo"
        ) {
            // El borrado espera su propio aviso «Eliminaste … · Deshacer», como en Registros. El cierre de este aviso ya
            // no se lleva el nuevo (`TurnoDelAviso`), así que se pide en el acto.
            viewModel.requestUndoRecordedPayment(undo, name: "\(payment.name) · \(amount)", refresh: refreshPaymentData)
        }
    }

    /// «Ya no está pagado»: pregunta qué hacer con el registro de esa fecha (D2). Si alguno no se puede borrar desde aquí
    /// (de un grupo, que se borra desde su grupo), no hay nada que elegir: se queda suelto, como antes. Así la alerta
    /// lleva siempre los mismos tres botones (un botón que depende del estado rompía la app; regla de `swiftui-ds.md`).
    private func askUnpaid(date: Date) {
        let linked = linkedTransactions.map {
            (id: $0.persistentModelID, date: $0.date, deletable: RecordBulkActionLogic.allows(.delete, .init(record: $0)))
        }
        let records = RecordedPaymentUndoLogic.unpaidRecords(linked: linked, on: date)
        let amount = linkedTransactions
            .filter { records.ids.contains($0.persistentModelID) }
            .reduce(0) { $0 + abs($1.amount) }
        let question = UnpaidQuestion(
            date: date,
            recordIDs: records.ids,
            amountText: appPreferences.currency(amount, currencyCode: payment.currencyCode, forceFullPrecision: true)
        )
        guard records.allDeletable else {
            keepUnpaidRecords(question)
            return
        }
        unpaidQuestion = question
        showsUnpaidQuestion = true
    }

    /// «Dejarlo suelto»: lo de siempre, el registro se queda sin el pago.
    private func keepUnpaidRecords(_ question: UnpaidQuestion) {
        viewModel.unlinkTransactionsForDate(paymentID: payment.id, date: question.date)
        linkedTransactions = viewModel.fetchLinkedTransactions(for: payment)
    }

    /// «Borrar el registro»: espera su borrado con «Deshacer», como en Registros.
    private func deleteUnpaidRecords(_ question: UnpaidQuestion) {
        let entries = linkedTransactions
            .filter { question.recordIDs.contains($0.persistentModelID) }
            .map { record in
                (id: record.persistentModelID,
                 transferPairID: record.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer
                    ? record.transferPairID : nil,
                 name: "\(payment.name) · \(appPreferences.currency(abs(record.amount), currencyCode: record.currencyCode))")
            }
        viewModel.requestDeleteUnpaidRecords(entries, refresh: refreshPaymentData)
    }

    /// Refresh linked transactions and recalculate payment data after sheet dismissal
    private func refreshPaymentData() {
        linkedTransactions = viewModel.fetchLinkedTransactions(for: payment)
        viewModel.reloadAndRecalculate()
    }

    // MARK: - Helpers

    private var frequencyDescription: String {
        ScheduledPaymentDetailLogic.frequencyText(
            isRecurring: payment.isRecurring,
            recurrenceType: payment.recurrenceType,
            interval: payment.recurrenceInterval
        )
    }

    private func formatAmount(_ amount: Double, isEstimate: Bool = false) -> String {
        appPreferences.currency(amount, currencyCode: payment.currencyCode, forceFullPrecision: true, isEstimate: isEstimate)
    }

    private func formatDate(_ date: Date) -> String {
        ScheduledPaymentDateText.medium(date)
    }
}

// MARK: - Tipos de presentación

/// Una fecha del pago, para `.sheet(item:)`.
struct OccurrenceTarget: Identifiable {
    let date: Date
    var id: Date { date }
}

/// La pregunta de «Ya no está pagado» (decisión 24 de 2.3, D2): qué registros deja ir y si se pueden borrar.
struct UnpaidQuestion: Identifiable {
    let date: Date
    let recordIDs: [PersistentIdentifier]
    let amountText: String
    var id: Date { date }
}

/// «¿Qué hacemos con el gasto?»: borrar el registro, dejarlo suelto o cancelar. Una `.alert` y no un
/// `confirmationDialog`: colgado de un botón, en iOS 26 el diálogo no pinta «Cancelar» (regla de `swiftui-ds.md`), y aquí
/// la salida de no hacer nada tiene que verse. El botón de cancelar va el último, como manda la alerta.
private struct UnpaidQuestionAlert: ViewModifier {
    @Binding var isPresented: Bool
    let question: UnpaidQuestion?
    let isIncome: Bool
    let onDelete: (UnpaidQuestion) -> Void
    let onKeep: (UnpaidQuestion) -> Void

    func body(content: Content) -> some View {
        content.alert(
            isIncome ? L10n.Finde23.unpaidTitleIncome : L10n.Finde23.unpaidTitleExpense,
            isPresented: $isPresented,
            presenting: question
        ) { asked in
            Button(L10n.Finde23.unpaidDelete, role: .destructive) { onDelete(asked) }
                .accessibilityIdentifier("scheduled_unpaid_delete")
            Button(L10n.Finde23.unpaidKeep) { onKeep(asked) }
                .accessibilityIdentifier("scheduled_unpaid_keep")
            Button(L10n.Action.cancel, role: .cancel) {}
        } message: { asked in
            Text(L10n.Finde23.unpaidMessage(asked.amountText))
        }
    }
}

/// El borrador que se abre en el formulario de la Bandeja para pagar una fecha.
struct PayNowTarget: Identifiable {
    let draft: InboxDraft
    /// Creado para esta vez: si se cierra sin guardar, se descarta.
    let isNew: Bool
    let title: String
    var id: PersistentIdentifier { draft.persistentModelID }
}

/// La píldora de arriba del detalle: los mismos colores que la de la lista, algo más grande.
private struct TopPillStyle: ViewModifier {
    @Environment(\.yalaTheme) private var theme
    let state: ScheduledPaymentRowState
    let accent: Color

    func body(content: Content) -> some View {
        content
            .foregroundStyle(foreground)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.xs)
            .background(Capsule().fill(fill))
    }

    private var fill: Color {
        switch state {
        case .overdue: return Color.hotPink
        case .dueToday: return Color.hotPink.opacity(0.18)
        case .dueTomorrow, .dueInDays: return accent.opacity(0.18)
        case .paid: return accent
        case .skipped, .paused: return Color(.tertiarySystemFill)
        }
    }

    private var foreground: Color {
        switch state {
        case .overdue: return .white
        case .paid: return theme.onFill(accent)  // sobre el relleno del acento (card lbcr)
        case .dueToday, .dueTomorrow, .dueInDays: return .primary
        case .skipped, .paused: return .secondary
        }
    }
}

/// Las hojas del detalle, fuera del `body` para que el compilador lo tipe por partes (regla del CI con Xcode 26.6).
private struct DetailSheets: ViewModifier {
    let payment: ScheduledPayment
    @Bindable var viewModel: ScheduledPaymentsViewModel
    @Binding var showEditor: Bool
    @Binding var paidSheetDate: OccurrenceTarget?
    @Binding var viewedTransaction: TransactionItem?
    @Binding var transactionAwaitingEditor: TransactionItem?
    @Binding var editingTransaction: TransactionItem?
    @Binding var payNowTarget: PayNowTarget?
    let onRecordInForm: (Date) -> Void
    let onDelete: () -> Void
    let onRefresh: () -> Void
    let onPaidSheetDismiss: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showEditor, onDismiss: onRefresh) {
                // Cuotas 2.4: un préstamo del banco se edita en su propio formulario.
                if payment.loanPrincipal != nil {
                    PrestamoBancoEditorView(payment: payment, onDelete: onDelete)
                } else {
                    ScheduledPaymentEditorView(payment: payment, onDelete: onDelete)
                }
            }
            .sheet(item: $paidSheetDate, onDismiss: onPaidSheetDismiss) { target in
                ScheduledPaymentPaidSheet(
                    payment: payment,
                    occurrence: target.date,
                    viewModel: viewModel,
                    onRecordInForm: { onRecordInForm(target.date) }
                )
            }
            // «Ver registro» abre el detalle del registro, el de Registros, con su «Editar» (L10-12).
            .sheet(item: $viewedTransaction, onDismiss: openAwaitingEditor) { transaction in
                TransactionDetailSheet(transaction: transaction) {
                    transactionAwaitingEditor = transaction
                    viewedTransaction = nil
                }
            }
            .sheet(item: $editingTransaction, onDismiss: onRefresh) { transaction in
                NewTransactionView(transactionToEdit: transaction)
                    .presentationDetents([.large])
            }
            .sheet(item: $payNowTarget, onDismiss: onRefresh) { target in
                InboxDraftEditSheet(draft: target.draft, payNowTitle: target.title)
                    .presentationDetents([.large])
                    .onDisappear {
                        if target.isNew { viewModel.discardUnusedPayNowDraft(target.draft) }
                    }
            }
    }

    private func openAwaitingEditor() {
        guard let transaction = transactionAwaitingEditor else { return }
        transactionAwaitingEditor = nil
        editingTransaction = transaction
    }
}
