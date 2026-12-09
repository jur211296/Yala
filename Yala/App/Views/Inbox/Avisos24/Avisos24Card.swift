//
//  Avisos24Card.swift
//  Yala
//
//  Una tarjeta de Bandeja › Avisos (2.4, propuesta B1): ícono en un cuadro de 30 pt del color de su nivel, título, una
//  línea de contexto con la hora, punto índigo si no se leyó y hasta dos botones: «Abrir» relleno y «Descartar» suave.
//  «Descartar» solo vive aquí: en iOS el aviso sigue su curso.
//

import SwiftUI

struct Avisos24Card: View {
    let aviso: AvisoGuardado24
    let ahora: Date
    let onOpen: () -> Void
    let onDiscard: () -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconBox: CGFloat = 30

    private var contexto: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.unitsStyle = .short
        let cuando = formatter.localizedString(for: min(aviso.fecha, ahora), relativeTo: ahora)
        return aviso.cuerpo.isEmpty ? cuando : "\(aviso.cuerpo) · \(cuando)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Button(action: onOpen) {
                // Con texto de accesibilidad el ícono y el punto van en su propia fila y el texto toma el ancho entero:
                // al lado del ícono, a AX5, la línea de contexto se cortaba y «Descartar» se partía en sílabas.
                Group {
                    if usaAnchoEntero {
                        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                            HStack(alignment: .top) { icono; Spacer(minLength: DS.Spacing.sm); puntoSinLeer }
                            textos
                        }
                    } else {
                        HStack(alignment: .top, spacing: DS.Spacing.md) { icono; textos; puntoSinLeer }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint(aviso.destino == nil ? "" : Avisos24Text.Bandeja.abrir)
            .accessibilityIdentifier("avisos24_card_\(aviso.id)")

            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.sm) { buttons }
                VStack(alignment: .leading, spacing: DS.Spacing.sm) { buttons }
            }
            .padding(.leading, usaAnchoEntero ? 0 : iconBox + DS.Spacing.md)
        }
        .padding(DS.Spacing.lg)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.card))
    }

    private var usaAnchoEntero: Bool { dynamicTypeSize.isAccessibilitySize }

    private var icono: some View {
        Image(systemName: aviso.tipo.icono24)
            .font(DS.Typography.subheadlineEmphasized)
            .foregroundStyle(aviso.nivel.tinta(theme))
            .frame(width: iconBox, height: iconBox)
            .background(aviso.nivel.fondo(theme), in: RoundedRectangle(cornerRadius: DS.Radius.sm))
            .accessibilityHidden(true)
    }

    private var textos: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(aviso.titulo)
                .font(DS.Typography.bodyBold)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text(contexto)
                .font(DS.Typography.subheadline)
                .foregroundStyle(Color(uiColor: .secondaryLabel))
                .lineLimit(usaAnchoEntero ? nil : 3)
                .fixedSize(horizontal: false, vertical: usaAnchoEntero)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var puntoSinLeer: some View {
        if !aviso.leido {
            Circle()
                .fill(theme.accent)
                .frame(width: DS.Spacing.sm, height: DS.Spacing.sm)
                .padding(.top, DS.Spacing.xs)
                .accessibilityHidden(true)
        }
    }

    private var accessibilityLabel: String {
        var partes = [aviso.titulo, contexto, aviso.nivel.nombre]
        if !aviso.leido { partes.insert(Avisos24Text.Bandeja.sinLeer, at: 0) }
        return partes.joined(separator: ", ")
    }

    @ViewBuilder
    private var buttons: some View {
        if aviso.destino != nil {
            Button(action: onOpen) {
                Text(Avisos24Text.Bandeja.abrir)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(theme.onAccent)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.xs)
                    .frame(minHeight: 44)
                    .background(theme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            // Con VoiceOver, «Abrir» sonaba igual en todas las tarjetas: lleva el título del aviso.
            .accessibilityLabel("\(Avisos24Text.Bandeja.abrir), \(aviso.titulo)")
            .accessibilityIdentifier("avisos24_abrir_\(aviso.id)")
        }
        Button(action: onDiscard) {
            Text(Avisos24Text.Bandeja.descartar)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.thAccentText)
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xs)
                .frame(minHeight: 44)
                .background(theme.accent.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Avisos24Text.Bandeja.descartar), \(aviso.titulo)")
        .accessibilityIdentifier("avisos24_descartar_\(aviso.id)")
    }
}
