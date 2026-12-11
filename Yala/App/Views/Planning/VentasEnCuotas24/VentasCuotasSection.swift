//
//  VentasCuotasSection.swift
//  Yala
//
//  El segmento «Ventas · te pagan» de Cuotas (Ventas en cuotas 2.4, decisión C2 de Jürgen): lo que te pagan este mes,
//  con lo atrasado aparte, y cada venta con su avance. Las cobradas del todo pasan a «Cobradas».
//

import SwiftData
import SwiftUI

/// Abrir una venta desde la lista: el `id` del pago planificado.
struct VentaRuta: Hashable {
    let id: UUID
}

struct VentasCuotasSection: View {
    let ventas: [VentaCuotasLogic.Venta]
    /// El nombre de cada persona, por la zona de su grupo de dos.
    let nombres: [String: String]
    let hoy: Date
    let onAdd: () -> Void

    @Environment(AppPreferences.self) private var appPreferences

    private var calendar: Calendar { .current }

    private var porCobrar: [VentaCuotasLogic.Venta] {
        ventas.filter { VentaCuotasLogic.avance($0, hoy: hoy, calendar: calendar) != .terminada }
    }

    private var cobradas: [VentaCuotasLogic.Venta] {
        ventas.filter { VentaCuotasLogic.avance($0, hoy: hoy, calendar: calendar) == .terminada }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            if ventas.isEmpty {
                YalaEmptyState(
                    icon: "arrow.down.circle",
                    title: VentasEnCuotas24Text.emptyTitle,
                    message: VentasEnCuotas24Text.emptyMessage,
                    actionTitle: VentasEnCuotas24Text.addVenta,
                    action: onAdd,
                    actionAccessibilityIdentifier: "ventas_empty_add_button"
                )
                .frame(maxWidth: .infinity)
                .padding(.top, DS.Spacing.xl)
            } else {
                hero
                if !porCobrar.isEmpty {
                    SectionBox(title: VentasEnCuotas24Text.sectionPorCobrar) {
                        filas(porCobrar)
                    }
                }
                if !cobradas.isEmpty {
                    SectionBox(title: VentasEnCuotas24Text.sectionCobradas) {
                        filas(cobradas)
                    }
                }
                YalaPrimaryButton(VentasEnCuotas24Text.addBoth, icon: "plus", action: onAdd)
                    .accessibilityIdentifier("ventas_add_button")
            }
        }
    }

    // MARK: - Partes

    private var hero: some View {
        let delMes = VentaCuotasLogic.porCobrarDelMes(ventas, hoy: hoy, calendar: calendar)
        let faltan = VentaCuotasLogic.teDebenPorVentas(ventas)
        let monedas = Set(delMes.keys).union(faltan.keys).sorted()
        return VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(VentasEnCuotas24Text.heroLabel(VentasEnCuotas24Text.mesNombre(hoy)))
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
            ForEach(monedas, id: \.self) { moneda in
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    AmountText(value: delMes[moneda]?.total ?? 0, currencyCode: moneda,
                               font: DS.Typography.panelHeroAmount, animatesValue: true)
                        .foregroundStyle(Color.incomeAmount)
                        .accessibilityIdentifier("ventas_hero_amount")
                    Text(detalleHero(atrasado: delMes[moneda]?.atrasado ?? 0, falta: faltan[moneda] ?? 0,
                                     moneda: moneda))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("ventas_hero_detail")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func detalleHero(atrasado: Double, falta: Double, moneda: String) -> String {
        var partes: [String] = []
        if VentaCuotasLogic.centimos(atrasado) > 0 {
            partes.append(VentasEnCuotas24Text.heroAtrasados(dinero(atrasado, moneda)))
        }
        partes.append(VentasEnCuotas24Text.heroFalta(dinero(falta, moneda)))
        return partes.joined(separator: " · ")
    }

    private func filas(_ lista: [VentaCuotasLogic.Venta]) -> some View {
        VStack(spacing: DS.Spacing.none) {
            ForEach(lista) { venta in
                NavigationLink(value: VentaRuta(id: venta.id)) {
                    VentaFilaView(venta: venta, persona: venta.personaZoneID.flatMap { nombres[$0] }, hoy: hoy)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ventas_row")
                if venta.id != lista.last?.id { Divider().padding(.leading, DS.Spacing.lg) }
            }
        }
        .solidCard()
    }

    private func dinero(_ valor: Double, _ moneda: String) -> String {
        appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)
    }
}

/// Una venta: «iPhone 13 · Diego», «3 de 6 · 15 dic · faltan S/ 1,200.00», lo de este mes y la barra de lo cobrado.
struct VentaFilaView: View {
    let venta: VentaCuotasLogic.Venta
    let persona: String?
    let hoy: Date

    @Environment(AppPreferences.self) private var appPreferences

    private var calendar: Calendar { .current }

    var body: some View {
        let avance = VentaCuotasLogic.avance(venta, hoy: hoy, calendar: calendar)
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            AdaptiveRowStack {
                Text(titulo)
                    .font(DS.Typography.label)
                    .lineLimit(2)
            } trailing: {
                if let esteMes {
                    VStack(alignment: .trailing, spacing: DS.Spacing.none) {
                        Text("+" + dinero(esteMes))
                            .font(DS.Typography.label)
                            .foregroundStyle(Color.incomeAmount)
                            .monospacedDigit()
                        Text(VentasEnCuotas24Text.rowEsteMes)
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            HStack(spacing: DS.Spacing.xs) {
                chip(avance)
                Text(detalle(avance))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("ventas_row_detail")
            }
            ProgressView(value: VentaCuotasLogic.fraccionCobrada(venta))
                .tint(Color.incomeAmount)
                .accessibilityHidden(true)
        }
        .padding(DS.Spacing.lg)
        .accessibilityElement(children: .combine)
    }

    private var titulo: String {
        guard let persona, !persona.isEmpty else { return venta.titulo }
        return venta.titulo + " · " + persona
    }

    /// Lo que falta cobrar de las cuotas de este mes (y de las atrasadas, que siguen en el mes de hoy).
    private var esteMes: Double? {
        let lineas = VentaCuotasLogic.lineasDelMes([venta], mes: hoy, hoy: hoy, calendar: calendar)
        let total = lineas.reduce(Int64(0)) { $0 + VentaCuotasLogic.centimos($1.falta) }
        return total > 0 ? VentaCuotasLogic.centimosAMonto(total) : nil
    }

    @ViewBuilder
    private func chip(_ avance: VentaCuotasLogic.Avance) -> some View {
        switch avance {
        case .enCurso(let numero, _, _, let atrasada):
            if atrasada {
                chipTexto(VentasEnCuotas24Text.rowAtrasada(diasDeAtraso), fondo: Color.emphasisPinkFill, texto: .white)
            } else {
                chipTexto(VentasEnCuotas24Text.rowProgress(numero, venta.cuotas),
                          fondo: Color.incomeAmount.opacity(0.15), texto: .primary)
            }
        case .terminada:
            chipTexto(VentasEnCuotas24Text.rowCobrada, fondo: Color.secondary.opacity(0.15), texto: .secondary)
        }
    }

    private func chipTexto(_ texto: String, fondo: Color, texto color: Color) -> some View {
        Text(texto)
            .font(DS.Typography.captionSmall)
            .foregroundStyle(color)
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xxs)
            .background(fondo, in: Capsule())
            .accessibilityIdentifier("ventas_row_chip")
    }

    private func detalle(_ avance: VentaCuotasLogic.Avance) -> String {
        switch avance {
        case .enCurso(let numero, let fecha, let faltan, let atrasada):
            if atrasada { return VentasEnCuotas24Text.rowCuotaDe(numero, venta.cuotas) }
            return VentasEnCuotas24Text.rowFaltan(VentasEnCuotas24Text.dia(fecha), dinero(faltan))
        case .terminada:
            return dinero(venta.total)
        }
    }

    private var diasDeAtraso: Int {
        let cuotas = VentaCuotasLogic.calendario(venta, hoy: hoy, calendar: calendar)
        for cuota in cuotas {
            if case .atrasada(let dias, _) = cuota.estado { return dias }
        }
        return 0
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: venta.moneda, forceFullPrecision: true)
    }
}

/// «Por cobrar · ventas» de Pagos planificados: las ventas en cuotas que siguen por cobrar, con lo que te pagan este mes.
/// Cada una abre su detalle; la lista general de pagos ya no las repite (`VentasEnFlujo.sinVentas`).
struct VentasPlanificadosSection: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences

    @State private var ventas: [VentaCuotasLogic.Venta] = []
    @State private var nombres: [String: String] = [:]

    private var calendar: Calendar { .current }

    var body: some View {
        let hoy = Date.now
        let abiertas = ventas.filter { VentaCuotasLogic.avance($0, hoy: hoy, calendar: calendar) != .terminada }
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if !abiertas.isEmpty {
                Text(VentasEnCuotas24Text.planificadosSeccion)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thSecondaryText)
                    .padding(.leading, DS.Spacing.sm)
                    .accessibilityIdentifier("ventas_planned_section")
                ForEach(heroLineas(abiertas, hoy: hoy), id: \.self) { linea in
                    Text(linea)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, DS.Spacing.sm)
                        .accessibilityIdentifier("ventas_planned_hero")
                }
                VStack(spacing: DS.Spacing.none) {
                    ForEach(abiertas) { venta in
                        NavigationLink(value: VentaRuta(id: venta.id)) {
                            VentaFilaView(venta: venta, persona: venta.personaZoneID.flatMap { nombres[$0] }, hoy: hoy)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("ventas_planned_row")
                        if venta.id != abiertas.last?.id { Divider().padding(.leading, DS.Spacing.lg) }
                    }
                }
                .solidCard()
            }
        }
        .padding(.horizontal, abiertas.isEmpty ? DS.Spacing.none : DS.Spacing.lg)
        .padding(.top, abiertas.isEmpty ? DS.Spacing.none : DS.Spacing.md)
        .task(id: sessionState.dataVersion) { cargar() }
    }

    private func heroLineas(_ abiertas: [VentaCuotasLogic.Venta], hoy: Date) -> [String] {
        let delMes = VentaCuotasLogic.porCobrarDelMes(abiertas, hoy: hoy, calendar: calendar)
        return delMes.keys.sorted().compactMap { moneda in
            guard let total = delMes[moneda]?.total, VentaCuotasLogic.centimos(total) > 0 else { return nil }
            return VentasEnCuotas24Text.planificadosHero(
                appPreferences.currency(total, currencyCode: moneda, forceFullPrecision: true))
        }
    }

    private func cargar() {
        VentaCuotasService.reconciliarTodas(context: modelContext)
        ventas = VentaCuotasService.ventas(context: modelContext).map(\.venta)
        nombres = Dictionary(VentaCuotasService.personas(context: modelContext).map { ($0.cloudKitZoneID, $0.name) },
                             uniquingKeysWith: { a, _ in a })
    }
}
