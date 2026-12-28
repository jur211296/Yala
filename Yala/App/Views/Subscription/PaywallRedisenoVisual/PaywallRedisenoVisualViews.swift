//
//  PaywallRedisenoVisualViews.swift
//  Yala
//
//  Las piezas del rediseño visual del paywall (card YAL-637, aprobado por Jürgen el 20-dic-2026 a partir de la revisión
//  YAL-609 y del ejemplo de Threads de @karim_mp4): la vitrina de funciones con Yala IA, los planes con «Sale a X al mes ·
//  ahorras N %» y la tarjeta «Hoy pagas» junto al botón. Las usa `ProPaywallBody` (página de Pro y oferta tras registrar).
//
//  Referencias de Mobbin: Buddy y Yazio (mascota grande arriba, titular corto), AllTrails y komoot («Billed today $0.00»
//  junto al botón), Blinkist y Headspace (la prueba en orden de calendario).
//

import StoreKit
import SwiftUI

// MARK: - Importes en la moneda de la tienda

@MainActor
enum PaywallMontos {
    /// `valor` en la moneda y el formato del plan: con el `Product` de la tienda, su `priceFormatStyle`; con precios de
    /// prueba, la forma de su precio (`PaywallMontoLogic`).
    static func monto(_ valor: Decimal, como offer: ProPlanOffer?) -> String {
        guard let offer else { return valor.formatted(.number.precision(.fractionLength(2))) }
        #if DEBUG
        if UITestHooks.fakePrices != nil {
            return PaywallMontoLogic.monto(valor, comoEn: offer.displayPrice) ?? offer.displayPrice
        }
        #endif
        if let product = StoreKitManager.shared.products.first(where: { $0.id == offer.id }) {
            return valor.formatted(product.priceFormatStyle)
        }
        return PaywallMontoLogic.monto(valor, comoEn: offer.displayPrice) ?? valor.formatted(.number.precision(.fractionLength(2)))
    }

    /// El ahorro del anual frente a doce meses del mensual, con los precios reales de la tienda.
    static var ahorroAnual: Int? {
        #if DEBUG
        if UITestHooks.fakePrices != nil { return PaywallPricingLogic.yearlySavingsPercent(monthly: 4.99, yearly: 29.99) }
        #endif
        return StoreKitManager.shared.yearlySavingsPercent
    }

    /// La línea bajo el importe anual, ya en palabras.
    static func lineaAnual(_ offer: ProPlanOffer) -> String? {
        switch PaywallPlanLineaLogic.linea(esAnual: offer.isYearly, equivalenteMensual: offer.monthlyEquivalent,
                                           ahorroPorcentaje: ahorroAnual) {
        case .equivalenteYAhorro(let equivalente, let ahorro):
            return PaywallRedisenoVisualText.Plan.anualEquivalenteAhorro(equivalente, ahorro)
        case .soloEquivalente(let equivalente):
            return L10n.UXPro.monthlyEquivalent(equivalente)
        case nil:
            return nil
        }
    }
}

// MARK: - Planes

/// Los dos planes, el anual primero, con «Sale a S/ 8.32 al mes · ahorras 35 %» bajo el importe anual. La tarjeta es la
/// de siempre (`ProPlanCard`): solo cambia su línea de abajo, por su propio parámetro.
struct PaywallPlanesPicker: View {
    let offers: [ProPlanOffer]
    @Binding var selectedID: String
    /// La oferta de una campaña, en su plan (YAL-42).
    var rebaja: OfertaProPrecio?

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            ForEach(offers) { offer in
                let suya = rebaja?.productID == offer.id ? rebaja : nil
                ProPlanCard(
                    offer: offer,
                    isSelected: selectedID == offer.id,
                    secondaryLineOverride: suya.map(OfertasProText.despues)
                        ?? (offer.isYearly ? PaywallMontos.lineaAnual(offer) : nil),
                    rebaja: suya
                ) { selectedID = offer.id }
            }
        }
    }
}

// MARK: - Hoy pagas

/// «Hoy pagas S/ 0.00» y el primer cobro, junto al botón (referencias: AllTrails y komoot). Con la prueba, el aviso de
/// 2 días antes solo si de verdad se agenda; si no, cuándo se puede cancelar sin pagar.
struct PaywallHoyPagasCard: View {
    let offer: ProPlanOffer
    /// Con la oferta de una campaña: lo que se cobra hoy y desde cuándo vuelve el precio de siempre (YAL-42).
    var rebaja: OfertaProPrecio?

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @State private var puedeAvisar = false

    private var cobroDeLaPrueba: Date? { offer.trialDays != nil ? offer.firstChargeDate : nil }

    private var hoy: String {
        if let rebaja { return rebaja.modo == .gratis ? PaywallMontos.monto(0, como: offer) : rebaja.precio }
        return cobroDeLaPrueba != nil ? PaywallMontos.monto(0, como: offer) : offer.displayPrice
    }

    /// El aviso se agenda: hay permiso y su fecha aún no pasó (la misma regla que la línea de Yala IA).
    private var avisoSeAgenda: Bool {
        MascotaProAvisoLogic.dice(mascota: true, puedeAvisar: puedeAvisar, cobro: cobroDeLaPrueba)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            fila(PaywallRedisenoVisualText.Hoy.titulo, valor: hoy, destacada: true)
                .accessibilityIdentifier("paywall_hoy_pagas_hoy")
            Divider()
            if let rebaja {
                if let fin = rebaja.termina(desde: .now) {
                    fila(OfertasProText.desde(fin),
                         valor: ProPresentation.priceWithPeriod(offer.displayPrice, yearly: offer.isYearly),
                         destacada: false)
                        .accessibilityIdentifier("paywall_hoy_pagas_despues")
                }
                Text(OfertasProText.cancela)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let cobro = cobroDeLaPrueba {
                fila(PaywallRedisenoVisualText.Hoy.primerCobro(ProPresentation.longDate(cobro)),
                     valor: ProPresentation.priceWithPeriod(offer.displayPrice, yearly: offer.isYearly),
                     destacada: false)
                    .accessibilityIdentifier("paywall_hoy_pagas_cobro")
                pie
            } else {
                Text(offer.isYearly ? PaywallRedisenoVisualText.Hoy.renuevaAnual : PaywallRedisenoVisualText.Hoy.renuevaMensual)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard(padding: DS.Spacing.lg, radius: DS.Radius.lg)
        .midePermisoDeAvisos($puedeAvisar)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("paywall_hoy_pagas")
    }

    /// El aviso: con Yala IA encendida lo dice ella («Te aviso 2 días antes…»); sin ella, en plural.
    @ViewBuilder private var pie: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            Image(systemName: avisoSeAgenda ? "bell.fill" : "checkmark.circle.fill")
                .font(DS.Typography.caption)
                .foregroundStyle(theme.accentText)
                .accessibilityHidden(true)
            if avisoSeAgenda, appPreferences.muestraMascota(en: .pro) {
                MascotaProAvisoLinea(cobro: cobroDeLaPrueba, puedeAvisar: puedeAvisar)
                    .font(DS.Typography.caption)
            } else {
                Text(avisoSeAgenda ? PaywallRedisenoVisualText.Hoy.aviso : PaywallRedisenoVisualText.Hoy.cancelaGratis)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall_hoy_pagas_pie")
            }
        }
    }

    private func fila(_ etiqueta: String, valor: String, destacada: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                etiquetaTexto(etiqueta, destacada: destacada)
                Spacer(minLength: DS.Spacing.sm)
                valorTexto(valor, destacada: destacada)
            }
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                etiquetaTexto(etiqueta, destacada: destacada)
                valorTexto(valor, destacada: destacada)
            }
        }
    }

    private func etiquetaTexto(_ texto: String, destacada: Bool) -> some View {
        Text(texto)
            .font(destacada ? DS.Typography.headline : DS.Typography.subheadline)
            .foregroundStyle(destacada ? .thPrimaryText : .thSecondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func valorTexto(_ texto: String, destacada: Bool) -> some View {
        Text(texto)
            .font(destacada ? DS.Typography.amountLarge : DS.Typography.amountSmall)
            .foregroundStyle(.thPrimaryText)
            .monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Vitrina de funciones con Yala IA

/// Lo más vendedor de Pro en demostraciones cortas, con la Gota al lado haciendo el gesto de cada una (pedido de Jürgen
/// del 20-dic-2026, a partir del ejemplo de Threads de @karim_mp4): apunta hablando, apunta con una foto, pregúntale a Yala
/// IA y sin límites. Rota sola; con «Reducir movimiento» se queda quieta en el resultado y se cambia con los puntos. Con la
/// mascota apagada, el icono de la función en su sitio. Para VoiceOver es una sola frase con las cuatro funciones.
struct PaywallVitrinaPro: View {
    /// El plan de referencia para escribir los importes de ejemplo en la moneda de la tienda.
    let referencia: ProPlanOffer?

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var actual: PaywallVitrinaLogic.Funcion = .voz
    @State private var inicio: Date = .now

    private typealias Funcion = PaywallVitrinaLogic.Funcion

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            // Todas montadas y una a la vista: la tarjeta mide lo que la más alta y no salta al rotar.
            ZStack(alignment: .topLeading) {
                ForEach(Funcion.allCases) { funcion in
                    escena(funcion)
                        .opacity(funcion == actual ? 1 : 0)
                }
            }
            .dsAnimation(DS.Animation.appear, value: actual, reduceMotion: reduceMotion)
            puntos
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity)
        .solidCard(padding: 0, radius: DS.Radius.lg)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Funcion.allCases.map(titulo).joined(separator: ". "))
        .accessibilityIdentifier("paywall_vitrina")
        .task(id: actual) { await pasarALaSiguiente() }
    }

    // MARK: Rotación

    private func pasarALaSiguiente() async {
        inicio = .now
        guard !reduceMotion else { return }
        do {
            try await Task.sleep(for: .seconds(PaywallVitrinaLogic.segundosPorFuncion + 0.8))
        } catch {
            return // la vitrina se fue de la pantalla o cambió de función: nada que avanzar
        }
        actual = PaywallVitrinaLogic.siguiente(actual)
    }

    private var puntos: some View {
        HStack(spacing: DS.Spacing.xs) {
            ForEach(Funcion.allCases) { funcion in
                Button {
                    actual = funcion
                } label: {
                    Capsule()
                        .fill(funcion == actual ? AnyShapeStyle(theme.accent) : AnyShapeStyle(Color.primary.opacity(0.18)))
                        .frame(width: funcion == actual ? 18 : 7, height: 7)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("paywall_vitrina_punto_\(funcion.rawValue)")
            }
        }
        .dsAnimation(DS.Animation.selection, value: actual, reduceMotion: reduceMotion)
    }

    // MARK: Escena

    private func titulo(_ funcion: Funcion) -> String {
        switch funcion {
        case .voz: PaywallRedisenoVisualText.Vitrina.vozTitulo
        case .foto: PaywallRedisenoVisualText.Vitrina.fotoTitulo
        case .ia: PaywallRedisenoVisualText.Vitrina.iaTitulo
        case .sinLimites: PaywallRedisenoVisualText.Vitrina.limitesTitulo
        }
    }

    private func estado(_ funcion: Funcion) -> MascotaEstado {
        switch funcion {
        case .voz: .escucha
        case .foto: .pensando
        case .ia: .propone
        case .sinLimites: .insigniaPro
        }
    }

    private func icono(_ funcion: Funcion) -> (String, Color) {
        // A11Y-DM: rellenos de marca y de sistema con el icono blanco encima, sin texto; los mismos que «Qué incluye Pro».
        switch funcion {
        case .voz: ("waveform", .hotPink)
        case .foto: ("camera.fill", .teal)
        case .ia: ("sparkles", .electricIndigo)
        case .sinLimites: ("infinity", .blue)
        }
    }

    @ViewBuilder
    private func escena(_ funcion: Funcion) -> some View {
        let activa = funcion == actual
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.md))
            : AnyLayout(HStackLayout(alignment: .center, spacing: DS.Spacing.lg))
        layout {
            figura(funcion, activa: activa)
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text(titulo(funcion))
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !activa || reduceMotion)) { contexto in
                    let avance = PaywallVitrinaLogic.avance(
                        segundos: activa ? contexto.date.timeIntervalSince(inicio) : PaywallVitrinaLogic.segundosPorFuncion,
                        reducirMovimiento: reduceMotion)
                    demo(funcion, avance: avance, segundo: contexto.date.timeIntervalSinceReferenceDate)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func figura(_ funcion: Funcion, activa: Bool) -> some View {
        if appPreferences.muestraMascota(en: .pro) {
            // Una sola mascota se mueve a la vez (`MascotaReglas.animadasALaVez`): la de la función a la vista.
            MascotaGota(estado: estado(funcion), lado: MascotaLado.mediano, paleta: MascotaPaleta(tema: theme),
                        animada: activa)
        } else {
            let (simbolo, color) = icono(funcion)
            Image(systemName: simbolo)
                .font(DS.Typography.title3)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous).fill(color))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
        }
    }

    // MARK: Demostraciones

    /// 0 antes de `desde`, 1 después de `desde + dura`, suave en medio.
    private func tramo(_ avance: Double, desde: Double, dura: Double = 0.18) -> Double {
        let f = min(max((avance - desde) / dura, 0), 1)
        return f * f * (3 - 2 * f)
    }

    @ViewBuilder
    private func demo(_ funcion: Funcion, avance: Double, segundo: Double) -> some View {
        switch funcion {
        case .voz:
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                ondas(activas: 1 - tramo(avance, desde: 0.45), segundo: segundo)
                filaEjemplo(icono: "fork.knife", color: .orange, nombre: PaywallRedisenoVisualText.Vitrina.almuerzo,
                            monto: PaywallMontos.monto(Decimal(string: "18.50") ?? 0, como: referencia))
                    .opacity(tramo(avance, desde: 0.5))
                    .offset(y: 8 * (1 - tramo(avance, desde: 0.5)))
            }
        case .foto:
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                recibo(barrido: min(avance / 0.45, 1), visible: 1 - tramo(avance, desde: 0.48))
                filaEjemplo(icono: "cart.fill", color: .teal, nombre: PaywallRedisenoVisualText.Vitrina.supermercado,
                            monto: PaywallMontos.monto(Decimal(string: "84.30") ?? 0, como: referencia))
                    .opacity(tramo(avance, desde: 0.5))
                    .offset(y: 8 * (1 - tramo(avance, desde: 0.5)))
            }
        case .ia:
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                globo(PaywallRedisenoVisualText.Vitrina.iaPregunta, propio: true)
                    .opacity(tramo(avance, desde: 0.05))
                globo(PaywallRedisenoVisualText.Vitrina.iaRespuesta(
                    PaywallMontos.monto(Decimal(string: "420.00") ?? 0, como: referencia)), propio: false)
                    .opacity(tramo(avance, desde: 0.5))
                    .offset(y: 6 * (1 - tramo(avance, desde: 0.5)))
            }
        case .sinLimites:
            let nombres = [PaywallRedisenoVisualText.Vitrina.ahorros, PaywallRedisenoVisualText.Vitrina.tarjeta,
                           PaywallRedisenoVisualText.Vitrina.viajes]
            FlowChips(nombres: nombres, avance: avance, tramo: tramo, acento: theme.accent, sobreAcento: theme.onAccent)
        }
    }

    private func ondas(activas: Double, segundo: Double) -> some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(0..<14, id: \.self) { i in
                let fase = segundo * 7 + Double(i) * 0.7
                let alto = 6 + 14 * activas * (0.5 + 0.5 * sin(fase))
                Capsule()
                    .fill(Color.hotPink.opacity(0.35 + 0.65 * activas))
                    .frame(width: 3, height: alto)
            }
        }
        .frame(height: 22, alignment: .center)
        .accessibilityHidden(true)
    }

    private func recibo(barrido: Double, visible: Double) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: DS.Radius.xs, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule().fill(Color.primary.opacity(0.18)).frame(width: i == 2 ? 18 : 28, height: 3)
                    }
                }
                .padding(.top, 5)
                Rectangle()
                    .fill(Color.teal)
                    .frame(height: 2)
                    .offset(y: 20 * barrido)
                    .opacity(visible)
            }
            .frame(width: 36, height: 22)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs, style: .continuous))
        }
        .frame(height: 22, alignment: .leading)
        .accessibilityHidden(true)
    }

    private func filaEjemplo(icono: String, color: Color, nombre: String, monto: String) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: icono)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(color)) // A11Y-DM: relleno con icono blanco, sin texto encima
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            Text(nombre)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .lineLimit(1)
            Spacer(minLength: DS.Spacing.xs)
            Text(monto)
                .font(DS.Typography.amountSmall)
                .foregroundStyle(.thPrimaryText)
                .monospacedDigit()
                .lineLimit(1)
        }
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xs)
        .background(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous).fill(Color.primary.opacity(0.05)))
    }

    private func globo(_ texto: String, propio: Bool) -> some View {
        Text(texto)
            .font(DS.Typography.caption)
            .foregroundStyle(propio ? theme.onAccent : Color.primary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xs)
            .background(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                .fill(propio ? AnyShapeStyle(theme.accent) : AnyShapeStyle(Color.primary.opacity(0.07))))
            .frame(maxWidth: .infinity, alignment: propio ? .trailing : .leading)
    }
}

/// Cuentas que se suman una tras otra y, al final, el infinito: «sin límite».
private struct FlowChips: View {
    let nombres: [String]
    let avance: Double
    let tramo: (Double, Double, Double) -> Double
    let acento: Color
    let sobreAcento: Color

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Spacing.xs) { chips }
            VStack(alignment: .leading, spacing: DS.Spacing.xs) { chips }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var chips: some View {
        ForEach(Array(nombres.enumerated()), id: \.offset) { indice, nombre in
            let f = tramo(avance, 0.1 + Double(indice) * 0.18, 0.16)
            Text(nombre)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .padding(.horizontal, DS.Spacing.sm)
                .padding(.vertical, DS.Spacing.xs)
                .background(Capsule().fill(Color.primary.opacity(0.07)))
                .opacity(f)
                .scaleEffect(0.85 + 0.15 * f)
        }
        let f = tramo(avance, 0.68, 0.16)
        Image(systemName: "infinity")
            .font(DS.Typography.labelSmall.weight(.bold))
            .foregroundStyle(sobreAcento)
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xs)
            .background(Capsule().fill(acento))
            .opacity(f)
            .scaleEffect(0.85 + 0.15 * f)
    }
}
