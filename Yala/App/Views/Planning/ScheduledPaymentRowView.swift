//
//  ScheduledPaymentRowView.swift
//  Yala
//
//  Fila de un pago planificado. Auditoría UX 2.2 · L10-1 B (Jürgen, 2026-10-15): bajo el nombre, una píldora rellena con
//  el estado de la fecha («Vence hoy», «En 4 días», «Vencido», «Pagado») y la fecha; el importe en color de texto y en
//  rosa solo si está vencido. Ya no dice «Mensual» en cada fila (el dato que menos cambia) ni esconde el estado en
//  letra de 11 pt.
//

import SwiftData
import SwiftUI

struct ScheduledPaymentRowView: View {
    let summary: ScheduledPaymentSummary
    let currencyCode: String

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        NavigationLink(value: summary.payment.persistentModelID) {
            rowContent
                .contentShape(Rectangle())
                .panelCard(small: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("scheduled_payment_row")
    }

    /// Con el texto al máximo el importe baja a su propia línea, entero: al lado del nombre se cortaba («-S/ 60…», iPad
    /// Pro 13, barrido final 2.2). A tamaño normal, la fila de siempre, con los mismos hijos en el mismo `HStack`.
    @ViewBuilder
    private var rowContent: some View {
        let state = summary.rowState
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                HStack(spacing: DS.Spacing.md) {
                    distintivo
                        .opacity(ScheduledPaymentListLogic.section(for: state) == .toPay ? 1 : 0.55)
                    nameAndStatus(state)
                }
                amountLabel(state)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: DS.Spacing.md) {
                distintivo
                    // Lo hecho, saltado o pausado, atenuado: lo que falta es lo que llama la atención.
                    .opacity(ScheduledPaymentListLogic.section(for: state) == .toPay ? 1 : 0.55)

                nameAndStatus(state)

                Spacer(minLength: DS.Spacing.sm)

                amountLabel(state)
            }
        }
    }

    private func nameAndStatus(_ state: ScheduledPaymentRowState) -> some View {
        let prestamo = Self.prestamoFila(summary)
        return VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            nameLine(isLoan: prestamo != nil)

            // Con el texto al máximo, la insignia y la fecha una debajo de otra: al lado, «Pagado» salía «Paga…» (QA físico
            // 2.2, iPhone 14). A tamaño normal, la fila de siempre.
            statusLineLayout {
                ScheduledPaymentStatusPill(state: state, isIncome: summary.payment.isIncome)
                Text(ScheduledPaymentDateText.dayMonth(summary.dueDate))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if summary.payment.isGroupPayment {
                    // Gasto compartido (F6): la cuenta es solo un prefill, así que se dice que es compartido.
                    Image(systemName: "person.2.fill")
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(L10n.Scheduled.GroupExpense.sharedBadge)
                }
            }

            // Préstamo del banco (opción 1A, 11-dic-2026): qué cuota es, cuánto debes hoy y la barra de avance. La barra
            // no se lee aparte: el texto ya lo dice.
            if let prestamo {
                Text(Self.prestamoLineText(prestamo, currencyCode: summary.payment.currencyCode,
                                           appPreferences: appPreferences))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.85)
                    .accessibilityIdentifier("scheduled_payment_row_loan_installment")
                ProgressView(value: prestamo.fraccion)
                    .tint(theme.accent)
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("scheduled_payment_row_loan_progress")
            }
        }
    }

    /// El nombre y, si es un préstamo, la etiqueta «Préstamo» a su lado. Si no caben enteros los dos (un nombre largo, o
    /// el texto al máximo), la etiqueta baja bajo el nombre: a su lado cortaba «Préstamo BCP» en «Préstamo…» (medido en
    /// el iPhone 17 Pro con el importe a la derecha).
    @ViewBuilder
    private func nameLine(isLoan: Bool) -> some View {
        if isLoan {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.sm) {
                    nameText.fixedSize(horizontal: true, vertical: false)
                    PrestamoFilaBadge()
                }
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    nameText
                    PrestamoFilaBadge()
                }
            }
        } else {
            nameText
        }
    }

    private var nameText: some View {
        Text(summary.payment.name)
            .font(DS.Typography.label)
            .foregroundStyle(.primary)
            // Con el texto al máximo, dos líneas: en una salía «Recibo ven…».
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
    }

    private var statusLineLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.xs))
    }

    private func amountLabel(_ state: ScheduledPaymentRowState) -> some View {
        Text(Self.amountText(
            summary, appPreferences: appPreferences, isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode))
            .font(DS.Typography.headline)
            .foregroundStyle(Self.amountColor(state: state, isIncome: summary.payment.isIncome))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    // MARK: - Components

    /// El logo del comercio, si lo hay; si no, el icono de su subcategoría. El mismo en las dos formas de la fila: con
    /// letra grande también (antes la de accesibilidad pintaba siempre el icono). Criterio común de Pagos planificados.
    private var distintivo: some View {
        PagoLogoDistintivo(logo: PagoLogoComercio.logo(for: summary.payment)) { paymentIcon }
    }

    private var paymentIcon: some View {
        ZStack {
            Circle()
                .fill(Color(hex: summary.color))
                .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)

            Image(systemName: summary.icon)
                .font(DS.Typography.label)
                .foregroundStyle(.white)
        }
        .accessibilityHidden(true)
    }

    /// Lo que dice la fila de un préstamo del banco; `nil` si el pago no es un préstamo.
    static func prestamoFila(_ summary: ScheduledPaymentSummary) -> PrestamoFilaLogic.Fila? {
        let payment = summary.payment
        return PrestamoFilaLogic.fila(
            principal: payment.loanPrincipal, annualRate: payment.loanAnnualRate, count: payment.loanInstallmentCount,
            firstDue: payment.loanFirstDueDate, amount: payment.amount, dueDate: summary.dueDate,
            nextDueDate: payment.nextDueDate, calendar: .current)
    }

    /// «Cuota 9 de 24 · Debes S/ 7,035.97»; terminado, «Terminado». Lo que debes, en la moneda del préstamo.
    static func prestamoLineText(_ fila: PrestamoFilaLogic.Fila, currencyCode: String,
                                 appPreferences: AppPreferences) -> String {
        if fila.terminado { return Cuotas24Text.prestamoRowFinished }
        let debes = Cuotas24Text.prestamoRowOwe(
            appPreferences.currency(fila.debes, currencyCode: currencyCode, forceFullPrecision: true))
        guard let cuota = fila.cuota else { return debes }
        return Cuotas24Text.prestamoRowProgress(cuota, fila.cuotas) + " · " + debes
    }

    // MARK: - Shared formatting (lista y línea de tiempo)

    /// «-S/ 45.00» (o «+» en un ingreso); con «≈» delante de todo si el monto es estimado y aún no se pagó: «≈ -S/ 90.00»,
    /// como el resto de la app (salía «-≈ S/ 90.00», YAL-773). Con «Solo gastos», un gasto va sin el «-»: todo lo que se ve
    /// es gasto (lote E de la auditoría 2.4).
    static func amountText(
        _ summary: ScheduledPaymentSummary, appPreferences: AppPreferences, isExpensesOnlyMode: Bool
    ) -> String {
        let prefix = SoloGastosPulidoLogic.scheduledPrefix(
            isIncome: summary.payment.isIncome, isExpensesOnlyMode: isExpensesOnlyMode)
        let amount = appPreferences.currency(
            summary.displayAmount, currencyCode: summary.displayCurrencyCode, forceFullPrecision: true)
        return (summary.isAmountEstimate ? "≈ " : "") + prefix + amount
    }

    /// Color de texto; rosa solo lo vencido (L10-1). Un ingreso conserva su tono, el único que se colorea en una lista
    /// de movimientos. Lo pagado o saltado, en gris.
    static func amountColor(state: ScheduledPaymentRowState, isIncome: Bool) -> Color {
        switch state {
        case .paid, .skipped, .paused: return .secondary
        case .overdue: return isIncome ? Color.incomeAmount : Color.hotPink
        case .dueToday, .dueTomorrow, .dueInDays: return isIncome ? Color.incomeAmount : .primary
        }
    }
}

/// La etiqueta «Préstamo» de la fila de un préstamo del banco: rellena con el acento suave, como la de las maquetas.
private struct PrestamoFilaBadge: View {
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Text(PrestamoFilaText.badge)
            .font(DS.Typography.badgeLabel)
            .foregroundStyle(.thAccentText)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xxs)
            .background(Capsule().fill(theme.accent.opacity(0.18)))
            .accessibilityIdentifier("scheduled_payment_row_loan_badge")
    }
}
