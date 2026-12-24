//
//  MascotaPreguntaTarjetas.swift
//  Yala
//
//  Las tarjetas de lo que se crea que «La Gota pregunta» necesitaba y no existían: la de una línea (grupo y favorito en
//  sus asistentes) y la tira del chat, que lleva dentro la flecha de volver, «2 de 4» y los tramos. Las de presupuesto,
//  pago y cuenta son las de Primeros pasos.
//

import SwiftUI

/// Icono, nombre, una línea debajo y, a la derecha, un rótulo con su cifra. El nombre va en gris mientras es provisional.
struct MascotaPreguntaLinea: View {
    let icono: String
    let color: Color
    let nombre: String
    var esProvisional = false
    var detalle: String? = nil
    var rotulo: String? = nil
    var cifra: String? = nil
    /// El color de la cifra; sin él, el del texto.
    var colorCifra: Color? = nil

    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    var body: some View {
        AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.sm) {
            MascotaPreguntaCuadro(icono: icono, color: color)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(nombre)
                    .font(DS.Typography.headline)
                    .foregroundStyle(esProvisional ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                if let detalle, !detalle.isEmpty {
                    Text(detalle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } trailing: {
            if rotulo != nil || cifra != nil {
                VStack(alignment: tipoDeLetra.isAccessibilitySize ? .leading : .trailing, spacing: DS.Spacing.xxs) {
                    if let rotulo {
                        Text(rotulo).font(DS.Typography.caption).foregroundStyle(.secondary)
                    }
                    if let cifra {
                        Text(cifra)
                            .font(DS.Typography.headline)
                            .monospacedDigit()
                            .foregroundStyle(colorCifra ?? .primary)
                            .contentTransition(.numericText())
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
            }
        }
    }
}

/// La tarjeta de lo que se crea en los asistentes de grupo y de favorito.
struct MascotaPreguntaTarjeta: View {
    let linea: MascotaPreguntaLinea
    let identificador: String

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        linea
            .padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: DS.Radius.card).fill(theme.card))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(identificador)
    }
}

/// La tarjeta de un guiado del chat: lo que se crea con su avance dentro. El identificador va en el título: puesto en la
/// tarjeta pisaría el de la flecha.
struct MascotaPreguntaTira<Extra: View>: View {
    let icono: String
    let color: Color
    /// Lo que se arma («Nuevo presupuesto»); lo reemplaza el nombre en cuanto lo tiene.
    let titulo: String
    var nombre: String? = nil
    var detalle: String? = nil
    /// El rótulo de la cifra («Te quedan»). Sin él, va «2 de 4».
    var rotulo: String? = nil
    var cifra: String? = nil
    var colorCifra: Color? = nil
    /// `false` en lo que no tiene monto (una categoría, un grupo): va solo «2 de 4».
    var llevaCifra = true
    let avance: MascotaPreguntaAvance
    var ocupado = false
    /// `nil` en la primera pregunta: no hay adónde volver.
    let alVolver: (() -> Void)?
    /// Lo que no cabe en la línea: las subcategorías de una categoría, los saldos en otras monedas.
    @ViewBuilder let extra: () -> Extra

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.sm) {
                if let alVolver { flecha(alVolver) }
                AdaptiveRowStack(spacing: DS.Spacing.sm, stackedSpacing: DS.Spacing.sm) {
                    if !tipoDeLetra.isAccessibilitySize { MascotaPreguntaCuadro(icono: icono, color: color) }
                    textos
                } trailing: {
                    lateral
                }
            }
            extra()
            MascotaPreguntaTramos(avance: avance)
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card, in: forma)
        .overlay(forma.strokeBorder(theme.cardBorder, lineWidth: 1))
    }

    private var forma: RoundedRectangle { RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous) }

    private func flecha(_ accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Image(systemName: "chevron.left")
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
                .frame(width: 32, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(ocupado)
        .accessibilityLabel(L10n.Action.back)
        .accessibilityIdentifier("chat_guided_back")
    }

    private var textos: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(nombre ?? titulo)
                .font(DS.Typography.headline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("chat_guided_header")
            if let detalle, !detalle.isEmpty {
                Text(detalle)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var lateral: some View {
        VStack(alignment: .trailing, spacing: DS.Spacing.xxs) {
            Text(rotulo ?? MascotaPreguntaTexto.deTotal(avance))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            if llevaCifra {
                Text(cifra ?? "—")
                    .font(DS.Typography.headline)
                    .monospacedDigit()
                    .foregroundStyle(colorCifra ?? .primary)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiquetaLateral)
    }

    private var etiquetaLateral: String {
        let parte = L10n.PrimerosPasos23.partOf(avance.actual, avance.total)
        guard let cifra else { return parte }
        return [rotulo, cifra, parte].compactMap { $0 }.joined(separator: ", ")
    }
}
