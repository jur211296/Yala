//
//  VentasFichaBloque.swift
//  Yala
//
//  Ventas en cuotas 2.4 en la ficha de una persona (decisión «persona A»): las ventas en que la elegiste, con lo que te
//  debe de cada una. Solo lee: no crea un grupo de dos ni un préstamo, y la cifra de la ficha (lo de los grupos) no
//  cambia. Tocar una venta abre su detalle en una hoja.
//

import SwiftData
import SwiftUI

struct VentasFichaBloque: View {
    /// La zona del grupo de dos de la persona (`SplitGroup.cloudKitZoneID`).
    let personaZoneID: String?

    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences

    @State private var ventas: [VentaCuotasLogic.Venta] = []
    @State private var abierta: VentaRuta?

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if !ventas.isEmpty {
                Text(VentasEnCuotas24Text.fichaSeccion)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thSecondaryText)
                    .accessibilityIdentifier("ventas_ficha_section")
                VStack(spacing: DS.Spacing.none) {
                    ForEach(ventas) { venta in
                        Button {
                            abierta = VentaRuta(id: venta.id)
                        } label: {
                            fila(venta)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("ventas_ficha_row")
                        if venta.id != ventas.last?.id { Divider().padding(.leading, DS.Spacing.lg) }
                    }
                }
                .solidCard()
            }
        }
        .task(id: sessionState.dataVersion) { cargar() }
        .sheet(item: $abierta, onDismiss: cargar) { ruta in
            NavigationStack {
                VentaCuotasDetailView(id: ruta.id)
            }
        }
    }

    private func fila(_ venta: VentaCuotasLogic.Venta) -> some View {
        AdaptiveRowStack {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(VentasEnCuotas24Text.fichaDesglose(venta.titulo))
                    .font(DS.Typography.label)
                    .lineLimit(2)
                Text(VentasEnCuotas24Text.detailTeFalta)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        } trailing: {
            Text(appPreferences.currency(VentaCuotasLogic.faltan(venta), currencyCode: venta.moneda,
                                         forceFullPrecision: true))
                .font(DS.Typography.label)
                .foregroundStyle(Color.incomeAmount)
                .monospacedDigit()
                .accessibilityIdentifier("ventas_ficha_left")
        }
        .padding(DS.Spacing.lg)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func cargar() {
        guard let personaZoneID, !personaZoneID.isEmpty else {
            ventas = []
            return
        }
        VentaCuotasService.reconciliarTodas(context: modelContext)
        ventas = VentaCuotasService.ventas(context: modelContext).map(\.venta).filter {
            $0.personaZoneID == personaZoneID && VentaCuotasLogic.centimos(VentaCuotasLogic.faltan($0)) > 0
        }
    }
}

extension VentaRuta: Identifiable {}
