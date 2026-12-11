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
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(summary.payment.name)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                // Con el texto al máximo, dos líneas: en una salía «Recibo ven…».
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)

            // Cuotas 2.4: un préstamo del banco dice qué cuota es la de esa fecha («Cuota 8 de 24»).
            if let cuota = Self.loanInstallmentText(summary.payment, dueDate: summary.dueDate) {
                Text(cuota)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("scheduled_payment_row_loan_installment")
            }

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
        }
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

    /// «Cuota 8 de 24» para la cuota de un préstamo que vence en `dueDate`; `nil` si el pago no es un préstamo.
    static func loanInstallmentText(_ payment: ScheduledPayment, dueDate: Date) -> String? {
        guard let datos = PrestamoBancoLogic.datos(
            principal: payment.loanPrincipal, annualRate: payment.loanAnnualRate, count: payment.loanInstallmentCount,
            firstDue: payment.loanFirstDueDate, amount: payment.amount),
            let k = PrestamoBancoLogic.numeroDeCuota(datos, vencimiento: dueDate, calendar: .current)
        else { return nil }
        return Cuotas24Text.prestamoRowProgress(k, datos.cuotas)
    }

    // MARK: - Shared formatting (lista y línea de tiempo)

    /// «-S/ 45.00» (o «+» en un ingreso); con «≈» si el monto es estimado y aún no se pagó. Con «Solo gastos», un gasto
    /// va sin el «-»: todo lo que se ve es gasto (lote E de la auditoría 2.4).
    static func amountText(
        _ summary: ScheduledPaymentSummary, appPreferences: AppPreferences, isExpensesOnlyMode: Bool
    ) -> String {
        let prefix = SoloGastosPulidoLogic.scheduledPrefix(
            isIncome: summary.payment.isIncome, isExpensesOnlyMode: isExpensesOnlyMode)
        let isEstimate = summary.paidAmount == nil && summary.payment.isVariableAmount
        return prefix + appPreferences.currency(
            summary.displayAmount, currencyCode: summary.displayCurrencyCode,
            forceFullPrecision: true, isEstimate: isEstimate
        )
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
