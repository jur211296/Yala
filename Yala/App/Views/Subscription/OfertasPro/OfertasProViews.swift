//
//  OfertasProViews.swift
//  Yala
//
//  Ofertas de Yala Pro (YAL-42, propuesta B elegida por Jürgen el 27-dic-2026): la banda con fecha límite arriba de la página
//  de Pro, la misma pieza para pasar del mensual al anual, y «¿Tienes un código?», que abre la hoja de canje de Apple. Sin
//  cuenta atrás: se dice la fecha.
//
//  Referencias de Mobbin: LinkedIn (el precio de antes tachado junto al nuevo, sin reloj), Givingli (dice a cuánto renueva),
//  DailyArt y Lifesum (el código como enlace junto a «Restaurar compras»).
//

import StoreKit
import SwiftUI

/// «Oferta de Año Nuevo · hasta el 6 de enero», sobre el color de acento.
struct OfertaProChip: View {
    @Environment(\.yalaTheme) private var theme
    let texto: String

    var body: some View {
        Text(texto)
            .font(DS.Typography.badgeLabel)
            .foregroundStyle(.thOnAccent)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xxs)
            .background(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous).fill(theme.accent))
    }
}

/// La banda de quien vuelve, arriba de la página de Pro.
struct OfertaProBanda: View {
    @Environment(\.yalaTheme) private var theme
    let oferta: OfertaProVisible

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            OfertaProChip(texto: OfertasProText.chip(oferta))
            Text(OfertasProText.tituloDeBanda(oferta))
                .font(DS.Typography.title3)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text(OfertasProText.detalleDeBanda(oferta.precio))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.lg)
        .background(DS.Semantic.infoBackground, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous).strokeBorder(theme.accent.opacity(0.35)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pro_offer_band")
    }
}

/// Pro hoy con el plan mensual: pasar al anual con la oferta, bajo la tarjeta del plan. Dice que se cobra hoy.
struct OfertaProPasarAlAnual: View {
    let oferta: OfertaProVisible
    let comprando: Bool
    let alComprar: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                OfertaProChip(texto: OfertasProText.chip(oferta))
                Text(OfertasProText.tituloDeBanda(oferta))
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                Text(OfertasProText.lineaDePlan(oferta.precio))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thPrimaryText)
                    .accessibilityLabel(OfertasProText.lineaDePlanHablada(oferta.precio))
                Text(OfertasProText.despues(oferta.precio))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                Text(OfertasProText.anualEmpiezaHoy)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("pro_offer_yearly_card")
            YalaPrimaryButton(comprando ? L10n.Subscription.processing : OfertasProText.anualCTA, isDisabled: comprando) {
                alComprar()
            }
            .accessibilityIdentifier("pro_offer_yearly_cta")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard(padding: DS.Spacing.lg, radius: DS.Radius.lg)
    }
}

// MARK: - «¿Tienes un código?»

extension View {
    /// La hoja de canje de Apple. Desde iOS 27 devuelve la compra; antes solo dice que terminó, y la compra llega por
    /// `Transaction.updates`.
    func canjeDeCodigoPro(isPresented: Binding<Bool>) -> some View {
        modifier(CanjeDeCodigoPro(isPresented: isPresented))
    }
}

private struct CanjeDeCodigoPro: ViewModifier {
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            content.offerCodeRedemption(options: [], isPresented: $isPresented) { resultado in
                terminar(resultado.map { $0 })
            }
        } else {
            content.offerCodeRedemption(isPresented: $isPresented) { resultado in
                terminar(resultado.map { nil })
            }
        }
    }

    private func terminar(_ resultado: Result<VerificationResult<StoreKit.Transaction>?, any Error>) {
        Task { await StoreKitManager.shared.finishCodeRedemption(resultado) }
    }
}
