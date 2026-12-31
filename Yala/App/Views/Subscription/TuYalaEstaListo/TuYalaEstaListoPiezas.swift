//
//  TuYalaEstaListoPiezas.swift
//  Yala
//
//  Las piezas de «Tu Yala está listo» (card YAL-639) para la hoja de la oferta del final de Primeros pasos: la tarjeta
//  de lo configurado, la fila de lo que Pro haría, «Hoy pagas S/ 0.00» y la línea de tiempo en orden de calendario.
//  Menos texto y más visual (Jürgen, 20-dic-2026, con el ejemplo de Threads): marcas que entran una tras otra, una frase
//  que se vuelve fila anotada y la mascota que lo celebra. Con «Reducir movimiento», todo quieto y ya puesto.
//
//  Referencias de Mobbin (iOS): Buddy (lo que se activa, con marcas), Structured (el plan listo), Meetup («Due today
//  $0.00» junto al botón), Mimo, Origin y Blinkist (hoy → aviso → cobro en vertical).
//

import SwiftUI

// MARK: - Lo que configuró

/// Una fila por cosa lista, con su marca. Las marcas entran una tras otra al abrirse la hoja.
struct TuYalaListoCard: View {
    let items: [TuYalaEstaListoLogic.Item]

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var markSide: CGFloat = 22
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            ForEach(Array(items.enumerated()), id: \.element) { index, item in
                row(item)
                    .opacity(appeared || reduceMotion ? 1 : 0)
                    .offset(y: appeared || reduceMotion ? 0 : DS.Spacing.sm)
                    .animation(reduceMotion ? nil : DS.Animation.appear.delay(Double(index) * 0.12), value: appeared)
            }
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("setup_offer_ready_items")
        .onAppear { appeared = true }
    }

    private func row(_ item: TuYalaEstaListoLogic.Item) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "checkmark")
                .font(DS.Typography.caption.weight(.bold))
                .foregroundStyle(theme.onAccent)
                .frame(width: markSide, height: markSide)
                .background(Circle().fill(theme.accent))
                .accessibilityHidden(true)
            Image(systemName: item.icon)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thSecondaryText)
                .frame(minWidth: markSide)
                .accessibilityHidden(true)
            Text(TuYalaEstaListoText.item(item))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("setup_offer_ready_\(item.rawValue)")
    }
}

// MARK: - Lo que Pro haría

/// Lo que la persona diría (o fotografiaría, o le pediría a Yala IA) y, debajo, la fila que Yala anota sola, con la
/// forma de una fila de registro de la app. La fila entra un momento después; la mascota la celebra.
struct TuYalaDemoProCard: View {
    let method: RecordTutorialLogic.Method
    let onSeeAll: () -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var recorded = false

    private var methodColor: Color { Color(hex: RecordTutorialView.colorHex(method)) }
    private var showsRow: Bool { recorded || reduceMotion }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "sparkles")
                    .accessibilityHidden(true)
                Text(TuYalaEstaListoText.demoTitle)
            }
            .font(DS.Typography.subheadlineEmphasized)
            .foregroundStyle(.thAccentText)
            .accessibilityAddTraits(.isHeader)

            inputBubble
            Image(systemName: "arrow.down")
                .font(DS.Typography.caption.weight(.bold))
                .foregroundStyle(.thSecondaryText)
                .frame(maxWidth: .infinity)
                .opacity(showsRow ? 1 : 0.3)
                .accessibilityHidden(true)
            recordRow
                .opacity(showsRow ? 1 : 0)
                .scaleEffect(showsRow ? 1 : 0.96)
                .offset(y: showsRow ? 0 : -DS.Spacing.sm)

            Divider()
            Button(action: onSeeAll) {
                HStack {
                    Text(OfertaProBeneficiosText.seeAll)
                    Spacer(minLength: DS.Spacing.sm)
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thAccentText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("setup_offer_see_all")
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.top, DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("setup_offer_features")
        .task { await playOnce() }
    }

    /// La frase, la foto o el pedido, en una burbuja del color de su manera.
    private var inputBubble: some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: RecordTutorialView.icon(method))
                .font(DS.Typography.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Circle().fill(methodColor))
                .accessibilityHidden(true)
            Text(TuYalaEstaListoText.demoInput(method))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.sm)
        .background(RoundedRectangle(cornerRadius: DS.Radius.md).fill(methodColor.opacity(0.12)))
        .accessibilityElement(children: .combine)
    }

    /// La fila anotada: icono de categoría, título, «categoría · manera» e importe, como `TutorialRecordRow`.
    private var recordRow: some View {
        let amount = appPreferences.currencySinTapar(TuYalaEstaListoLogic.demoAmount(method),
                                             currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                                             forceFullPrecision: true)
        return HStack(alignment: .center, spacing: DS.Spacing.md) {
            Image(systemName: TuYalaEstaListoLogic.demoCategoryIcon(method))
                .font(DS.Typography.body.weight(.semibold))
                .foregroundStyle(theme.onAccent)
                .frame(width: 36, height: 36)
                .background(Circle().fill(theme.accent))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(TuYalaEstaListoText.demoRecord(method))
                    .font(DS.Typography.subheadline.weight(.semibold))
                    .foregroundStyle(.thPrimaryText)
                Text(TuYalaEstaListoText.demoCategory(method) + " · " + TuYalaEstaListoText.demoVia(method))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if dynamicTypeSize.isAccessibilitySize {
                    Text(amount).font(DS.Typography.subheadline.weight(.semibold))
                }
            }
            Spacer(minLength: DS.Spacing.sm)
            if !dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .trailing, spacing: DS.Spacing.xxs) {
                    Text(amount)
                        .font(DS.Typography.subheadline.weight(.semibold))
                        .foregroundStyle(.thPrimaryText)
                    doneMark
                }
            }
        }
        .padding(DS.Spacing.sm)
        .background(RoundedRectangle(cornerRadius: DS.Radius.md).fill(theme.background))
        .overlay(alignment: .topTrailing) { celebration }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("setup_offer_demo_row")
    }

    private var doneMark: some View {
        HStack(spacing: DS.Spacing.xxs) {
            Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
            Text(TuYalaEstaListoText.demoDone)
        }
        .font(DS.Typography.caption.weight(.semibold))
        .foregroundStyle(Color.incomeAmount)
    }

    /// La mascota asoma sobre la fila cuando queda anotada (se apaga con la mascota, `MascotaProFuncion`).
    private var celebration: some View {
        MascotaProFuncion()
            .scaleEffect(0.7)
            .offset(x: DS.Spacing.sm, y: -DS.Spacing.xl)
            .opacity(showsRow ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// Un solo pase: la frase ya está; la fila entra un momento después. Con «Reducir movimiento» ya está puesta.
    private func playOnce() async {
        guard !reduceMotion, !recorded else { return }
        do {
            try await Task.sleep(for: .milliseconds(900))
        } catch {
            return
        }
        withAnimation(.spring(response: DS.Animation.springResponse * 2, dampingFraction: DS.Animation.springBouncy)) {
            recorded = true
        }
    }
}

// MARK: - Hoy pagas

/// «Hoy pagas S/ 0.00» junto al botón, con la fecha y el importe del primer cobro y, si de verdad sale, el aviso.
struct TuYalaHoyPagasCard: View {
    let offer: ProPlanOffer
    let canRemind: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let charge = offer.firstChargeDate,
           TuYalaEstaListoLogic.showsTodayCard(trialDays: offer.trialDays, firstChargeDate: charge),
           let zero = TuYalaEstaListoLogic.zeroAmount(like: offer.displayPrice) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                HStack(alignment: .firstTextBaseline) {
                    Text(TuYalaEstaListoText.todayPay)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.thPrimaryText)
                    Spacer(minLength: DS.Spacing.sm)
                    Text(zero)
                        .font(DS.Typography.title.weight(.bold))
                        .foregroundStyle(Color.incomeAmount)
                        .accessibilityIdentifier("setup_offer_today_amount")
                }
                // Con texto de accesibilidad la barra fija se comería media pantalla del SE: la fecha y el importe del
                // cobro siguen en la línea de tiempo, justo encima.
                if !dynamicTypeSize.isAccessibilitySize {
                    Text(detail(charge))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("setup_offer_today")
        }
    }

    private func detail(_ charge: Date) -> String {
        let line = TuYalaEstaListoText.todayCharge(ProPresentation.longDate(charge), offer.displayPrice,
                                                   yearly: offer.isYearly)
        guard TuYalaEstaListoLogic.promisesReminder(chargeDate: charge, canRemind: canRemind, now: .now,
                                                    calendar: .current) else { return line }
        return line + " · " + TuYalaEstaListoText.todayReminder(SetupCompleteTrialOfferLogic.reminderDaysBeforeCharge)
    }
}

// MARK: - Línea de tiempo

/// Hoy → el aviso → el primer cobro, en vertical y en orden de calendario, con un hilo que los une.
struct TuYalaCalendarTimeline: View {
    let offer: ProPlanOffer
    let chargeDate: Date
    let canRemind: Bool

    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .subheadline) private var dotSide: CGFloat = 28

    private var steps: [TuYalaEstaListoLogic.TimelineStep] {
        TuYalaEstaListoLogic.timeline(chargeDate: chargeDate, canRemind: canRemind, now: .now, calendar: .current)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: DS.Spacing.md) {
                    VStack(spacing: 0) {
                        Image(systemName: icon(step))
                            .font(DS.Typography.caption.weight(.bold))
                            .foregroundStyle(index == 0 ? theme.onAccent : theme.accentText)
                            .frame(width: dotSide, height: dotSide)
                            .background(Circle().fill(index == 0 ? theme.accent : theme.accent.opacity(0.15)))
                            .accessibilityHidden(true)
                        if index < steps.count - 1 {
                            Rectangle()
                                .fill(theme.accent.opacity(0.3))
                                .frame(width: 2)
                                .frame(minHeight: DS.Spacing.lg)
                                .accessibilityHidden(true)
                        }
                    }
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(title(step))
                            .font(DS.Typography.subheadlineEmphasized)
                            .foregroundStyle(.thPrimaryText)
                        Text(detail(step))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.bottom, index < steps.count - 1 ? DS.Spacing.md : 0)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(theme.card))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("setup_offer_timeline")
    }

    private func icon(_ step: TuYalaEstaListoLogic.TimelineStep) -> String {
        switch step {
        case .today: "lock.open.fill"
        case .reminder: "bell.fill"
        case .charge: "star.fill"
        }
    }

    private func title(_ step: TuYalaEstaListoLogic.TimelineStep) -> String {
        switch step {
        case .today: TuYalaEstaListoText.timelineToday
        case .reminder(let date), .charge(let date): ProPresentation.longDate(date)
        }
    }

    private func detail(_ step: TuYalaEstaListoLogic.TimelineStep) -> String {
        switch step {
        case .today:
            if offer.trialIsOneMonth { return TuYalaEstaListoText.timelineTodayOneMonth }
            return TuYalaEstaListoText.timelineTodayDays(offer.trialDays ?? 0)
        case .reminder: return TuYalaEstaListoText.timelineReminder
        case .charge: return TuYalaEstaListoText.timelineCharge(offer.displayPrice)
        }
    }
}
