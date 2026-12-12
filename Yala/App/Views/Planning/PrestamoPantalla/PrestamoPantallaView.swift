//
//  PrestamoPantallaView.swift
//  Yala
//
//  La pantalla propia de un préstamo del banco (YAL-394, opción A de la maqueta
//  `docs/propuestas/2026-12-11-prestamo-como-recurrente`): arriba «Debes» en grande y la barra de avance; la tarjeta de
//  la próxima cuota con sus acciones; tres cifras (pagado, interés que falta, TEA); el calendario con las pagadas en gris
//  y «Ver las N cuotas»; al pie, «Terminar el préstamo».
//
//  Es el contenido del scroll de `ScheduledPaymentDetailView`, que sigue siendo el contenedor: la barra, el editor, las
//  hojas de «Ya lo pagué» y «Pagar ahora» y «Saltar» son las de siempre y llegan aquí como acciones. Las de la tarjeta
//  («Ya lo pagué / Saltar este mes», o «Reanudar» si está pausado) las pinta el contenedor en `nextActions`, para que
//  nombren el mes igual que en cualquier otro pago. El historial de fechas pagadas (con «Ver registro» y «Ya no está
//  pagado») también es del contenedor y va entre el calendario y «Terminar el préstamo».
//

import SwiftUI

struct PrestamoPantallaView<NextActions: View, History: View>: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let payment: ScheduledPayment
    let datos: PrestamoBancoLogic.Datos
    /// La próxima fecha que de verdad toca (la calcula el contenedor: salta lo pagado y lo saltado).
    let nextDate: Date
    /// «Pagar ahora»: adelantar la próxima cuota.
    let onPayNow: () -> Void
    /// «Terminar el préstamo»: el contenedor pregunta antes.
    let onFinish: () -> Void
    @ViewBuilder let nextActions: () -> NextActions
    /// El historial de fechas del pago, que pinta el contenedor.
    @ViewBuilder let history: () -> History

    @State private var showsAllInstallments = false

    private var calendar: Calendar { .current }

    var body: some View {
        if let avance = PrestamoBancoLogic.avance(datos, nextDueDate: payment.nextDueDate, calendar: calendar) {
            let finished = payment.isScheduleFinished || avance.terminado
            VStack(spacing: DS.Spacing.xxl) {
                if finished {
                    finishedHeader
                } else {
                    oweHeader(avance)
                    nextInstallmentCard(avance)
                }
                figures(avance, finished: finished)
                scheduleSection(avance)
                history()
                if !finished {
                    finishFooter
                }
            }
            .sheet(isPresented: $showsAllInstallments) {
                PrestamoCalendarioCompletoView(payment: payment, datos: datos, pagadas: avance.pagadas)
            }
        }
    }

    // MARK: - Cabecera

    private func oweHeader(_ avance: PrestamoBancoLogic.Avance) -> some View {
        let owe = money(avance.debes)
        let ends = Cuotas24Text.month(PrestamoBancoLogic.ultimoVencimiento(datos, calendar: calendar))
        return VStack(spacing: DS.Spacing.md) {
            bankLogo
            VStack(spacing: DS.Spacing.xxs) {
                Text(Cuotas24Text.prestamoDetailOwe)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                Text(owe)
                    .font(DS.Typography.largeTitle)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity)
            // La cifra en la misma etiqueta que «Debes»: VoiceOver lo lee de una vez.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Cuotas24Text.prestamoDetailOwe) \(owe)")
            .accessibilityIdentifier("prestamo_pantalla_owe")

            VStack(spacing: DS.Spacing.xs) {
                ProgressView(value: avance.fraccion)
                    .tint(theme.accent)
                AdaptiveRowStack {
                    Text(Cuotas24Text.prestamoDetailProgress(avance.pagadas, avance.cuotas))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                } trailing: {
                    Text(L10n.PrestamoPantalla.endsIn(ends))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.PrestamoPantalla.progressA11y(avance.pagadas, avance.cuotas, ends))
            .accessibilityIdentifier("prestamo_pantalla_progress")
        }
    }

    private var finishedHeader: some View {
        let finishedOn = payment.lastPaidDate ?? PrestamoBancoLogic.ultimoVencimiento(datos, calendar: calendar)
        return VStack(spacing: DS.Spacing.sm) {
            bankLogo
            Image(systemName: "checkmark.seal.fill")
                .font(DS.Typography.largeTitle)
                .foregroundStyle(theme.accentText)
                .accessibilityHidden(true)
            Text(L10n.PrestamoPantalla.finishedTitle)
                .font(DS.Typography.title2)
                .multilineTextAlignment(.center)
            Text(L10n.PrestamoPantalla.finishedDate(Cuotas24Text.month(finishedOn)))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("prestamo_pantalla_finished")
    }

    /// El logo del banco del préstamo, con la pieza común de la fila (`PagoLogoComercio`); sin logo, el icono de siempre
    /// del pago. El nombre ya va en la barra: aquí solo el distintivo, como en la maqueta.
    private var bankLogo: some View {
        PagoLogoDistintivo(logo: PagoLogoComercio.logo(for: payment), diameter: DS.Icon.badgeLarge) {
            let display = ScheduledPaymentsViewModel.paymentDisplayProperties(for: payment)
            ZStack {
                Circle()
                    .fill(Color(hex: display.color))
                    .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)
                Image(systemName: display.icon)
                    .font(DS.Typography.label)
                    .foregroundStyle(.white)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Próxima cuota

    private func nextInstallmentCard(_ avance: PrestamoBancoLogic.Avance) -> some View {
        let number = PrestamoBancoLogic.numeroDeCuota(datos, vencimiento: nextDate, calendar: calendar)
            ?? avance.actual ?? avance.cuotas
        let dateText = Cuotas24Text.day(nextDate)
        let fromText = payment.account.map { L10n.PrestamoPantalla.nextFrom(dateText, $0.name) } ?? dateText
        return VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(L10n.PrestamoPantalla.nextTitle(number, avance.cuotas))
                    .font(DS.Typography.label)
                    .foregroundStyle(.secondary)
                Text(money(abs(payment.amount)))
                    .font(DS.Typography.title2)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(fromText)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("prestamo_pantalla_next")

            nextActions()

            if canPayNow {
                Button(action: onPayNow) {
                    Label(L10n.Scheduled.Detail.advance, systemImage: "arrow.uturn.backward.circle")
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(theme.accentText)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("prestamo_pantalla_pay_now")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.xl)
        .solidCard(padding: 0, radius: DS.Panel.widgetRadius)
    }

    /// «Pagar ahora» solo con la próxima cuota aún por llegar y el préstamo en marcha (como en el detalle de un pago).
    private var canPayNow: Bool {
        !payment.isGroupPayment && !payment.isPausedByUser
            && calendar.startOfDay(for: nextDate) > calendar.startOfDay(for: .now)
    }

    // MARK: - Cifras

    @ViewBuilder
    private func figures(_ avance: PrestamoBancoLogic.Avance, finished: Bool) -> some View {
        let items: [(label: String, value: String, id: String)] = finished
            ? [(L10n.PrestamoPantalla.figurePrincipal, money(datos.monto), "principal"),
               (L10n.PrestamoPantalla.figureCount, "\(datos.cuotas)", "count"),
               (L10n.PrestamoPantalla.figureTEA, Cuotas24Text.percent(datos.tea), "tea")]
            : [(L10n.PrestamoPantalla.figurePaid,
                money(PrestamoTerminarLogic.pagado(datos, pagadas: avance.pagadas, calendar: calendar)), "paid"),
               (Cuotas24Text.prestamoDetailInterestLeft, money(avance.interesQueFalta), "interest_left"),
               (L10n.PrestamoPantalla.figureTEA, Cuotas24Text.percent(datos.tea), "tea")]
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // Tres columnas; si no caben (texto grande), una debajo de otra.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: DS.Spacing.md) {
                    ForEach(items, id: \.id) { figure($0.label, $0.value, id: $0.id) }
                }
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    ForEach(items, id: \.id) { figure($0.label, $0.value, id: $0.id) }
                }
            }
            if !finished, PrestamoBancoLogic.esCuotaDelBanco(datos) {
                Text(Cuotas24Text.prestamoDetailOtherCharges(money(PrestamoBancoLogic.otrosCargos(datos))))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                if let tcea = PrestamoBancoLogic.tcea(datos) {
                    Text(Cuotas24Text.prestamoTCEA(Cuotas24Text.percent(tcea)))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.lg)
        .solidCard(padding: 0, radius: DS.Panel.widgetRadius)
    }

    private func figure(_ label: String, _ value: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(label)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(DS.Typography.bodyBold)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("prestamo_pantalla_figure_\(id)")
    }

    // MARK: - Calendario

    private func scheduleSection(_ avance: PrestamoBancoLogic.Avance) -> some View {
        let filas = PrestamoBancoLogic.calendario(datos, calendar: calendar)
        let window = PrestamoTerminarLogic.ventana(total: filas.count, pagadas: avance.pagadas)
        return SectionBox(title: Cuotas24Text.prestamoDetailSchedule) {
            ForEach(Array(filas[window]), id: \.fila.numero) { fila in
                PrestamoCalendarioFila(fila: fila, total: datos.cuotas, pagadas: avance.pagadas,
                                       moneda: payment.currencyCode, showsSplit: false)
                Divider()
            }
            Button {
                showsAllInstallments = true
            } label: {
                Text(L10n.PrestamoPantalla.seeAll(datos.cuotas))
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(theme.accentText)
                    .frame(maxWidth: .infinity)
                    .padding(DS.Spacing.md)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("prestamo_pantalla_see_all")
        }
        // Sin identificador en el contenedor: pisaría el de «Ver las N cuotas» y el de cada fila.
    }

    // MARK: - Terminar

    private var finishFooter: some View {
        VStack(spacing: DS.Spacing.xs) {
            Button(action: onFinish) {
                Text(L10n.PrestamoPantalla.finish)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(Color.groupOweAmount)  // El rosa de marca como texto (AA en los diez temas), como en la maqueta.
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DS.Spacing.md)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(L10n.PrestamoPantalla.finishHelp)
            .accessibilityIdentifier("prestamo_pantalla_finish")
            Text(L10n.PrestamoPantalla.finishHelp)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .accessibilityHidden(true)
        }
    }

    private func money(_ value: Double) -> String {
        appPreferences.currency(value, currencyCode: payment.currencyCode, forceFullPrecision: true)
    }
}
