//
//  BankNoticesView.swift
//  Yala
//
//  Ajustes › Integraciones › Avisos de apps › «Empezar» y «Añadir otra app» (2.4, parte 2). Hasta la parte 1 era la
//  pantalla «Avisos del banco», con los bancos activos arriba y «¿De qué banco?» abajo; desde 2.4 lo activo vive en el
//  detalle de la integración (`IntegracionDetalleView`) y aquí se abre la guía de pasos exactos, que empieza por elegir
//  la APP que avisa (decisión 6 de la ronda 2). `BankNoticeBankBadge` sigue aquí: lo usa el detalle.
//

import SwiftUI

struct BankNoticesView: View {
    var body: some View {
        IntegracionGuiaView(.avisos)
    }
}

struct BankNoticeBankBadge: View {
    let bank: BankNoticeBank
    var diameter: CGFloat = DS.Icon.badgeLarge

    var body: some View {
        ZStack {
            Circle().fill(Self.color(for: bank))
            if bank == .other {
                Image(systemName: "building.columns.fill")
                    .font(DS.Typography.label)
                    .foregroundStyle(.white)
            } else {
                Text(String(bank.brandName.prefix(1)))
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.white)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }

    /// Un color fijo por banco, oscuro para que el blanco de la inicial se lea (AA).
    // A11Y-DM: colores de marca de cada banco, oscuros en los dos modos para que la inicial blanca pase AA.
    static func color(for bank: BankNoticeBank) -> Color {
        switch bank {
        case .bcp: return Color(red: 0.0, green: 0.27, blue: 0.62)
        case .yape: return Color(red: 0.45, green: 0.13, blue: 0.55)
        case .interbank: return Color(red: 0.0, green: 0.45, blue: 0.27)
        case .plin: return Color(red: 0.0, green: 0.38, blue: 0.55)
        case .bbva: return Color(red: 0.0, green: 0.27, blue: 0.51)
        case .scotiabank: return Color(red: 0.70, green: 0.05, blue: 0.10)
        case .other: return Color(red: 0.33, green: 0.33, blue: 0.38)
        }
    }
}
