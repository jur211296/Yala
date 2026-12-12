//
//  CuotasListView.swift
//  Yala
//
//  El chip Cuotas de Planificación (Cuotas 2.4, lote P04): las compras en cuotas con tarjeta, agrupadas por tarjeta,
//  con lo que suman este mes al pago de cada una y lo que falta por venir. No crea pagos planificados: la compra contó
//  entera el día que se hizo, aquí solo se ve cómo la factura la tarjeta.
//
//  Desde la hoja de una tarjeta («Compras: N · Ver ›», card YAL-397, opción B de Jürgen del 11-dic-2026) se abre con
//  esa tarjeta elegida (`tarjeta`): solo sus compras y las de sus líneas en otra divisa, sin el selector Compras ·
//  Ventas, con el nombre de la tarjeta de título y «Este corte bajan» arriba. «Este corte» es el pago abierto de cada
//  tarjeta, no el mes del calendario (`CuotasTarjetaLogic`).
//

import SwiftData
import SwiftUI

/// Abrir una compra en cuotas desde la lista: el registro de la compra.
struct CuotaRuta: Hashable {
    let record: PersistentIdentifier
}

struct CuotasListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.isRootPageShown) private var isRootPageShown

    /// La principal de la tarjeta elegida desde su hoja; `nil` = todas (Planificación).
    var tarjeta: UUID? = nil
    /// El nombre de esa tarjeta, para el título.
    var nombreTarjeta: String? = nil

    @State private var resumen = CuotasTarjetaLogic.Resumen(grupos: [], terminadas: [], esteMesPorMoneda: [:])
    @State private var records: [UUID: PersistentIdentifier] = [:]
    @State private var hayTarjetas = true
    @State private var showsEditor = false
    @State private var recargaApuntada = false
    /// Ventas en cuotas 2.4 (decisión C2): «Compras · Ventas» arriba de Cuotas.
    @State private var segmento: CuotasAltaTipo = .compra
    @State private var ventas: [VentaCuotasLogic.Venta] = []
    @State private var nombres: [String: String] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                if tarjeta == nil {
                    Picker(VentasEnCuotas24Text.segmentLabel, selection: $segmento) {
                        Text(VentasEnCuotas24Text.segmentCompras).tag(CuotasAltaTipo.compra)
                        Text(VentasEnCuotas24Text.segmentVentas).tag(CuotasAltaTipo.venta)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel(VentasEnCuotas24Text.segmentLabel)
                    .accessibilityIdentifier("cuotas_segment")
                }
                if segmento == .venta && tarjeta == nil {
                    VentasCuotasSection(ventas: ventas, nombres: nombres, hoy: .now) { showsEditor = true }
                } else {
                    comprasContent
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .padding(.bottom, DS.Spacing.xxl)
        }
        .yalaScreenBackground(.panel)
        .modifier(TituloDeTarjeta(nombre: tarjeta == nil ? nil : nombreTarjeta))
        .sheet(isPresented: $showsEditor, onDismiss: reload) {
            CuotasAltaView(tipoInicial: segmento) { tipo in segmento = tipo }
        }
        .navigationDestination(for: CuotaRuta.self) { ruta in
            CompraEnCuotasDetailView(record: ruta.record)
                .announcesShownInDetailColumn()
        }
        .navigationDestination(for: VentaRuta.self) { ruta in
            VentaCuotasDetailView(id: ruta.id)
                .announcesShownInDetailColumn()
        }
        .onAppear(perform: reload)
        .modifier(RecargaApuntadaAlVolver(
            dataVersion: sessionState.dataVersion, paginaVisible: isRootPageShown,
            recargaApuntada: $recargaApuntada, recargar: reload))
    }

    // MARK: - Partes

    @ViewBuilder
    private var comprasContent: some View {
                if resumen.vacio {
                    emptyState
                } else {
                    hero
                    ForEach(resumen.grupos) { grupo in
                        grupoCard(grupo)
                    }
                    if !resumen.terminadas.isEmpty {
                        SectionBox(title: Cuotas24Text.sectionFinished) {
                            ForEach(resumen.terminadas) { fila in
                                filaView(fila, moneda: fila.compra.moneda)
                            }
                        }
                    }
                    YalaPrimaryButton(VentasEnCuotas24Text.addBoth, icon: "plus") { showsEditor = true }
                        .accessibilityIdentifier("cuotas_add_button")
                }
    }

    private var emptyState: some View {
        YalaEmptyState(
            icon: "creditcard",
            title: hayTarjetas ? Cuotas24Text.emptyTitle : Cuotas24Text.noCardsTitle,
            message: hayTarjetas ? Cuotas24Text.emptyMessage : Cuotas24Text.noCardsMessage,
            actionTitle: hayTarjetas ? Cuotas24Text.add : nil,
            action: hayTarjetas ? { showsEditor = true } : nil,
            actionAccessibilityIdentifier: "cuotas_empty_add_button"
        )
        .frame(maxWidth: .infinity)
        .padding(.top, DS.Spacing.xxl)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(tarjeta == nil ? Cuotas24Text.heroLabel : L10n.CuotasTarjeta.esteCorteBajan)
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
            ForEach(resumen.esteMesPorMoneda.keys.sorted(), id: \.self) { moneda in
                AmountText(value: resumen.esteMesPorMoneda[moneda] ?? 0, currencyCode: moneda,
                           font: DS.Typography.panelHeroAmount, animatesValue: true)
                    .accessibilityIdentifier("cuotas_hero_amount")
            }
            Text(Cuotas24Text.heroCount(resumen.compras))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func grupoCard(_ grupo: CuotasTarjetaLogic.Grupo) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            AdaptiveRowStack {
                Text(grupo.tarjeta)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thSecondaryText)
            } trailing: {
                Text(appPreferences.currency(grupo.esteMes, currencyCode: grupo.moneda, forceFullPrecision: true))
                    .font(DS.Typography.headline)
            }
            .padding(.horizontal, DS.Spacing.sm)

            VStack(spacing: DS.Spacing.none) {
                ForEach(grupo.filas) { fila in
                    filaView(fila, moneda: grupo.moneda)
                    if fila.id != grupo.filas.last?.id { Divider().padding(.leading, DS.Spacing.lg) }
                }
            }
            .solidCard()

            Text(Cuotas24Text.cardUpcoming(
                appPreferences.currency(grupo.porVenir, currencyCode: grupo.moneda, forceFullPrecision: true)))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, DS.Spacing.sm)
                .accessibilityIdentifier("cuotas_card_upcoming")
        }
    }

    @ViewBuilder
    private func filaView(_ fila: CuotasTarjetaLogic.Fila, moneda: String) -> some View {
        if let record = records[fila.id] {
            NavigationLink(value: CuotaRuta(record: record)) {
                CuotaFilaView(fila: fila, moneda: moneda)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cuotas_row")
        }
    }

    // MARK: - Datos

    private func reload() {
        let leidas = CompraEnCuotasService.compras(context: modelContext)
        records = Dictionary(leidas.map { ($0.compra.id, $0.record) }, uniquingKeysWith: { a, _ in a })
        resumen = CuotasTarjetaLogic.resumen(CuotasTarjetaLogic.deLaTarjeta(leidas.map(\.compra), principal: tarjeta),
                                             hoy: .now, calendar: .current)
        hayTarjetas = !CompraEnCuotasService.tarjetas(context: modelContext).isEmpty
        // Ventas: un cobro que entró por la Bandeja avanza el pago planificado un mes entero; se devuelve a lo que
        // dicen los cobros antes de pintar.
        VentaCuotasService.reconciliarTodas(context: modelContext)
        ventas = VentaCuotasService.ventas(context: modelContext).map(\.venta)
        nombres = Dictionary(VentaCuotasService.personas(context: modelContext).map { ($0.cloudKitZoneID, $0.name) },
                             uniquingKeysWith: { a, _ in a })
    }
}

/// Una compra en cuotas: «Celular · Cuota 4 de 10 · S/ 199.99», lo que queda y su avance.
struct CuotaFilaView: View {
    @Environment(\.yalaTheme) private var theme
    let fila: CuotasTarjetaLogic.Fila
    let moneda: String
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Con texto de accesibilidad `AdaptiveRowStack` apila: lo de la derecha va a la izquierda, como el resto.
    private var alineacionDerecha: HorizontalAlignment {
        dynamicTypeSize.isAccessibilitySize ? .leading : .trailing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            AdaptiveRowStack {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(fila.compra.titulo)
                        .font(DS.Typography.label)
                        .lineLimit(2)
                    Text(detalle)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } trailing: {
                VStack(alignment: alineacionDerecha, spacing: DS.Spacing.xxs) {
                    Text(trailing)
                        .font(DS.Typography.label)
                        .foregroundStyle(isFinished ? .secondary : .primary)
                    if let pie {
                        Text(pie)
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                    }
                }
            }
            ProgressView(value: fraccion)
                .tint(isFinished ? Color.secondary : theme.accent)
                .accessibilityHidden(true)
        }
        .padding(DS.Spacing.lg)
        .accessibilityElement(children: .combine)
        .modifier(EtiquetaDeVoz(texto: voz))
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)
    }

    /// «oct 2027»: el mes de la última cuota.
    private var mesFin: String { Cuotas24Text.month(fila.termina) }

    /// Bajo lo de la derecha: en curso, «queda · termina en oct 2027»; por empezar, «Termina en oct 2027».
    private var pie: String? {
        switch fila.estado {
        case .enCurso: return L10n.CuotasTarjeta.quedaTermina(mesFin)
        case .porEmpezar: return L10n.CuotasTarjeta.termina(mesFin)
        case .terminada: return nil
        }
    }

    /// VoiceOver de una compra en curso, en el orden del ticket: «Laptop, cuota 3 de 12, S/ 533.25 al mes, quedan
    /// S/ 4,799.25, termina en octubre de 2027». Las demás, lo que se ve.
    private var voz: String? {
        guard case .enCurso(let k, _, let cuota, let quedan) = fila.estado else { return nil }
        let mes = fila.termina.formatted(.dateTime.month(.wide).year().locale(LanguageManager.resolved.locale))
        return L10n.CuotasTarjeta.filaVoz(titulo: fila.compra.titulo, k: k, n: fila.compra.terminos.cuotas,
                                          cuota: dinero(cuota), quedan: dinero(quedan), mes: mes)
    }

    private var isFinished: Bool { if case .terminada = fila.estado { return true } else { return false } }

    /// A la derecha: en curso, lo que queda después de este pago; por empezar, la cuota de cada mes.
    private var trailing: String {
        switch fila.estado {
        case .enCurso(_, _, _, let quedan):
            return dinero(quedan)
        case .porEmpezar:
            let cuota = fila.compra.terminos.plan?.filas.first?.cuota ?? 0
            return Cuotas24Text.rowPerMonth(appPreferences.currency(cuota, currencyCode: moneda, forceFullPrecision: true))
        case .terminada:
            return Cuotas24Text.rowFinished
        }
    }

    private var detalle: String {
        let n = fila.compra.terminos.cuotas
        switch fila.estado {
        case .enCurso(let k, _, let cuota, _):
            return L10n.CuotasTarjeta.cuotaDe(k, n, dinero(cuota))
        case .porEmpezar(let primerPago):
            return Cuotas24Text.rowStartsOn(Cuotas24Text.month(primerPago))
        case .terminada:
            return Cuotas24Text.rowProgress(n, n)
        }
    }

    private var fraccion: Double {
        let n = Double(max(1, fila.compra.terminos.cuotas))
        switch fila.estado {
        case .enCurso(let k, _, _, _): return Double(k) / n
        case .porEmpezar: return 0
        case .terminada: return 1
        }
    }
}

/// El título de la lista cuando se abre desde la hoja de una tarjeta: su nombre. Desde Planificación no pone título
/// (lo lleva la pantalla de arriba).
private struct TituloDeTarjeta: ViewModifier {
    let nombre: String?

    func body(content: Content) -> some View {
        if let nombre {
            content
                .navigationTitle(nombre)
                .navigationBarTitleDisplayMode(.inline)
        } else {
            content
        }
    }
}

/// La etiqueta de VoiceOver de una fila, cuando la hay; sin ella, lo que combina la fila.
private struct EtiquetaDeVoz: ViewModifier {
    let texto: String?

    func body(content: Content) -> some View {
        if let texto {
            content.accessibilityLabel(texto)
        } else {
            content
        }
    }
}
