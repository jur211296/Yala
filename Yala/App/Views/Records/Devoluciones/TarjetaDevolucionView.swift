//
//  TarjetaDevolucionView.swift
//  Yala
//
//  Marcar un ingreso como devolución de un gasto (devoluciones, propuesta E, pieza 6): el botón fijo al pie de
//  «Categoría» y la tarjeta con el gasto elegido, cómo queda tu parte y el aviso si te devuelven de más. Nada de aquí
//  guarda: el ingreso y su unión se guardan con «Guardar».
//

import SwiftData
import SwiftUI

/// El botón grande al pie de «Categoría». Solo sale en la pantalla que lo pide (`SubcategorySelectorSheet.onDevolucion`).
struct BotonDevolucionDeGasto: View {
    let action: () -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.md) {
                // Con texto de accesibilidad el rótulo necesita todo el ancho.
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "arrow.uturn.backward")
                        .font(DS.Typography.bodyBold)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(theme.onAccent.opacity(0.2)))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(DevolucionesEIngresoText.botonTitulo)
                        .font(DS.Typography.subheadlineEmphasized)
                    // A media altura, con texto de accesibilidad, las dos líneas taparían las categorías.
                    if !dynamicTypeSize.isAccessibilitySize {
                        Text(DevolucionesEIngresoText.botonTexto)
                            .font(DS.Typography.caption)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DS.Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.labelSmall)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(theme.onAccent)
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(theme.accent, in: RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(DevolucionesEIngresoText.botonTitulo)
        .accessibilityHint(DevolucionesEIngresoText.botonTexto)
        .accessibilityIdentifier("subcategory_selector_refund")
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .readableColumn()
    }
}

/// Cómo queda el gasto si este ingreso es su devolución, en la moneda del gasto.
struct VistaPreviaDevolucion: Equatable {
    /// Tu parte hoy, con las demás devoluciones del gasto.
    let antes: Double
    /// Tu parte al guardar esta.
    let despues: Double
    /// Cuánto más de lo que pagaste te habrán devuelto; 0 si no se pasa.
    let deMas: Double
    /// «≈» de cada número: lleva lo bastante de una tasa que no es la exacta, con el umbral de toda la app.
    let antesAproximado: Bool
    let despuesAproximado: Bool
    let deMasAproximado: Bool

    /// Todo en la moneda del gasto. Las dudas son lo que salió de una tasa aproximada, en magnitud.
    init(gasto: Double, otras: [Double], esta: Double, dudaDeOtras: Double = 0, dudaDeEsta: Double = 0) {
        let hoy = BolsaDelGastoLogic.resumen(gasto: gasto, devoluciones: otras)
        let luego = hoy.sumando(esta)
        antes = hoy.miParte
        despues = luego.miParte
        deMas = luego.deMas
        let duda = dudaDeOtras + dudaDeEsta
        antesAproximado = ApproximateMarkThreshold.marks(approximate: dudaDeOtras, total: abs(antes))
        despuesAproximado = ApproximateMarkThreshold.marks(approximate: duda, total: abs(despues))
        deMasAproximado = ApproximateMarkThreshold.marks(approximate: duda, total: deMas)
    }
}

/// El gasto elegido bajo el monto del ingreso: tocarlo lo cambia y la X lo quita.
struct TarjetaDevolucionView: View {
    let gasto: TransactionItem
    /// `nil` mientras el ingreso no tiene monto.
    let previa: VistaPreviaDevolucion?
    let onCambiar: () -> Void
    let onQuitar: () -> Void

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Un gasto que se borró por la nube con el formulario abierto ya no se puede leer.
        if !gasto.isDeleted, gasto.modelContext != nil {
            contenido
        }
    }

    private var contenido: some View {
        let nombre = Self.nombre(de: gasto)
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.md) {
                Button(action: onCambiar) {
                    HStack(spacing: DS.Spacing.md) {
                        // Con texto de accesibilidad el ícono se sale de su círculo y el nombre necesita el ancho.
                        if !dynamicTypeSize.isAccessibilitySize { icono }
                        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                            Text(nombre)
                                .font(DS.Typography.bodyBold)
                                .foregroundStyle(.primary)
                            Text(detalle)
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: DS.Spacing.none)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(DevolucionesEIngresoText.cambiar(nombre))
                .accessibilityValue(detalle)
                .accessibilityIdentifier("refund_card_change")

                Button(action: onQuitar) {
                    Image(systemName: "xmark")
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(DevolucionesEIngresoText.quitar(nombre))
                .accessibilityIdentifier("refund_card_remove")
            }

            if let previa {
                Divider()
                Text(DevolucionesEIngresoText.parte(
                    antes: monto(previa.antes, aproximado: previa.antesAproximado),
                    despues: monto(previa.despues, aproximado: previa.despuesAproximado)))
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("refund_card_preview")
                if previa.deMas > 0 {
                    Label {
                        Text(DevolucionesEIngresoText.deMas(
                            monto(previa.deMas, aproximado: previa.deMasAproximado)))
                            .foregroundStyle(.primary)
                    } icon: {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(DS.Semantic.warningForeground)
                    }
                    .font(DS.Typography.caption)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("refund_card_over")
                }
            }
        }
        .padding(DS.Spacing.md)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
    }

    private var icono: some View {
        let color = Color(hex: gasto.subcategory?.colorHex ?? gasto.category?.colorHex ?? AppConstants.defaultColorHex)
        return Image(systemName: gasto.subcategory?.effectiveIconName ?? "tag.fill")
            .font(DS.Typography.label)
            .foregroundStyle(color)
            .frame(width: 40, height: 40)
            .background(Circle().fill(color.opacity(0.15)))
            .accessibilityHidden(true)
    }

    /// «17 oct 2026 • Visa • S/ 100.00».
    private var detalle: String {
        let fecha = gasto.date.formatted(
            Date.FormatStyle(date: .abbreviated, time: .omitted).locale(AppLocale.current))
        return [fecha, gasto.account?.name, monto(abs(gasto.amount))].compactMap(\.self).joined(separator: " • ")
    }

    private func monto(_ importe: Double, aproximado: Bool = false) -> String {
        (aproximado ? "≈ " : "")
            + appPreferences.currency(importe, currencyCode: gasto.currencyCode, forceFullPrecision: true)
    }

    /// La nota del gasto; sin nota, su categoría.
    static func nombre(de gasto: TransactionItem) -> String {
        let nota = (gasto.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !nota.isEmpty { return nota }
        return gasto.subcategory?.name ?? gasto.category?.name ?? L10n.Transaction.expense
    }
}
