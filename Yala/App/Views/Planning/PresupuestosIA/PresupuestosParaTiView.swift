//
//  PresupuestosParaTiView.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3 (punto 7): Planificación › Presupuestos › «Presupuestos para ti». Ajustes de
//  límite y presupuestos nuevos que propone la IA, cada uno con su porqué y su casilla, y «Crear 2 y ajustar 1». Con un
//  mes de historia, solo presupuestos nuevos; con menos, el vacío explicado. Pro (P1): sin Pro no se llama al servidor.
//

import SwiftUI
import SwiftData

/// La entrada en la lista de presupuestos.
struct PresupuestosParaTiEntrada: View {
    let onTap: () -> Void
    /// Solo XCUITest: la semilla sembró algo y la lista tiene que recargar.
    var onSembrado: () -> Void = {}

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "sparkles")
                    .font(DS.Typography.body)
                    .foregroundStyle(.thAccentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(PresupuestosIAAvisosText.ParaTi.titulo)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                    Text(PresupuestosIAAvisosText.ParaTi.entrada)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: DS.Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard()
        .padding(.horizontal, DS.Spacing.lg)
        .accessibilityIdentifier("presupuestosIA_paraTi_entrada")
        .onAppear {
            #if DEBUG
            if PresupuestosIASiembra.escenarioActivo != nil {
                PresupuestosIASiembra.sembrarSiHaceFalta(context: modelContext)
                onSembrado()
            }
            #endif
        }
    }
}

/// La hoja, colgada de la lista con su propio modificador (`swiftui-ds.md`: pocos modificadores por cadena).
struct PresupuestosParaTiPresentacion: ViewModifier {
    @Binding var isPresented: Bool
    let onCambio: () -> Void

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: onCambio) {
            PresupuestosParaTiView()
        }
    }
}

struct PresupuestosParaTiView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var servicio = PresupuestosIAServicio()
    @State private var mesesCompletos = 0
    @State private var lista: Result<[CandidataPresupuesto], PresupuestosParaTiVacio>?
    @State private var marcadas: Set<String> = []
    @State private var listo = false
    @State private var showUpgrade = false

    private var esPro: Bool { FeatureGateService.shared.canAccess(.budgetSuggestionsAI) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    contenido
                }
                .padding(DS.Spacing.lg)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) { barraAplicar }
            .navigationTitle(PresupuestosIAAvisosText.ParaTi.titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: PresupuestosIAAvisosText.ParaTi.cerrar) { dismiss() }
                        .accessibilityIdentifier("presupuestosIA_paraTi_cerrar")
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .task { await cargar() }
        .sheet(isPresented: $showUpgrade) {
            UpgradePromptSheet(feature: .budgetSuggestionsAI, context: .proFeature)
        }
        .accessibilityIdentifier("presupuestosIA_paraTi")
    }

    // MARK: - Contenido

    @ViewBuilder
    private var contenido: some View {
        if listo {
            aviso(PresupuestosIAAvisosText.ParaTi.listo, cuerpo: nil, icono: "checkmark.circle.fill",
                  id: "presupuestosIA_paraTi_listo")
        } else {
            switch lista {
            case nil:
                ProgressView().frame(maxWidth: .infinity)
            case .failure(.pocaHistoria):
                aviso(PresupuestosIAAvisosText.ParaTi.pocaHistoriaTitulo,
                      cuerpo: PresupuestosIAAvisosText.ParaTi.pocaHistoriaCuerpo(mes: PresupuestosIAAvisosText.mesSiguiente()),
                      icono: "calendar", id: "presupuestosIA_paraTi_vacio")
            case .failure(.nadaQueProponer):
                aviso(PresupuestosIAAvisosText.ParaTi.nadaTitulo, cuerpo: PresupuestosIAAvisosText.ParaTi.nadaCuerpo,
                      icono: "checkmark.seal", id: "presupuestosIA_paraTi_nada")
            case .success:
                if esPro { listaIA } else { lineaPro }
            }
        }
    }

    @ViewBuilder
    private var listaIA: some View {
        switch servicio.estado {
        case .listo(let sugerencias, let consejo):
            if mesesCompletos == 1 {
                Text(PresupuestosIAAvisosText.ParaTi.unMes)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("presupuestosIA_paraTi_unMes")
            }
            if let consejo {
                Text(consejo).font(DS.Typography.subheadline).foregroundStyle(.secondary)
            }
            if sugerencias.isEmpty {
                aviso(PresupuestosIAAvisosText.ParaTi.nadaTitulo, cuerpo: PresupuestosIAAvisosText.ParaTi.nadaCuerpo,
                      icono: "checkmark.seal", id: "presupuestosIA_paraTi_nada")
            }
            ForEach(sugerencias) { s in fila(s) }
        case .cargando:
            aviso(PresupuestosIAAvisosText.Tarjeta.cargando, cuerpo: nil, icono: "sparkles", id: "presupuestosIA_cargando")
        case .noDisponible:
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                aviso(PresupuestosIAAvisosText.Tarjeta.noDisponible, cuerpo: nil, icono: "sparkles",
                      id: "presupuestosIA_noDisponible")
                YalaSecondaryButton(PresupuestosIAAvisosText.Tarjeta.reintentar) { Task { await cargar() } }
                    .accessibilityIdentifier("presupuestosIA_reintentar")
            }
        case .sinPermiso:
            aviso(PresupuestosIAAvisosText.Tarjeta.sinPermiso, cuerpo: nil, icono: "lock", id: "presupuestosIA_sinPermiso")
        case .sinPro:
            lineaPro
        }
    }

    private func fila(_ s: SugerenciaIA) -> some View {
        let c = s.candidata
        let marcada = marcadas.contains(c.id)
        let etiqueta = c.clase == .ajuste
            ? PresupuestosIAAvisosText.ParaTi.ajuste(hoy: PresupuestosIAAvisosText.monto(c.limiteActual ?? 0, c.currencyCode))
            : PresupuestosIAAvisosText.ParaTi.nuevo
        return Button {
            if marcada { marcadas.remove(c.id) } else { marcadas.insert(c.id) }
            DS.Haptic.selection()
        } label: {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                Image(systemName: marcada ? "checkmark.circle.fill" : "circle")
                    .font(DS.Typography.title3)
                    .foregroundStyle(marcada ? AnyShapeStyle(.thAccent) : AnyShapeStyle(.tertiary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    AdaptiveRowStack {
                        Text(c.nombre).font(DS.Typography.subheadlineEmphasized).foregroundStyle(.primary)
                    } trailing: {
                        Text(PresupuestosIAAvisosText.monto(c.monto, c.currencyCode))
                            .font(DS.Typography.subheadlineEmphasized)
                            .foregroundStyle(.primary)
                    }
                    Text(etiqueta).font(DS.Typography.caption).foregroundStyle(.secondary)
                    Text(s.porque).font(DS.Typography.caption).foregroundStyle(.secondary)
                }
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard()
        .accessibilityAddTraits(marcada ? [.isSelected] : [])
        .accessibilityIdentifier("presupuestosIA_paraTi_fila_\(c.clase.rawValue)")
    }

    private var lineaPro: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Label(PresupuestosIAAvisosText.Tarjeta.proLinea, systemImage: "sparkles")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.primary)
            YalaSecondaryButton(PresupuestosIAAvisosText.Tarjeta.proBoton) { showUpgrade = true }
                .accessibilityIdentifier("presupuestosIA_pro")
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("presupuestosIA_paraTi_pro")
    }

    private func aviso(_ titulo: String, cuerpo: String?, icono: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label(titulo, systemImage: icono)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.primary)
            if let cuerpo {
                Text(cuerpo).font(DS.Typography.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: - Aplicar

    private var sugeridas: [SugerenciaIA] {
        if case .listo(let s, _) = servicio.estado { return s }
        return []
    }

    @ViewBuilder
    private var barraAplicar: some View {
        if esPro, !listo, !sugeridas.isEmpty {
            let elegidas = sugeridas.map(\.candidata).filter { marcadas.contains($0.id) }
            let cuenta = PresupuestosIACandidatas.cuenta(elegidas)
            YalaPrimaryButton(PresupuestosIAAvisosText.ParaTi.boton(crear: cuenta.crear, ajustar: cuenta.ajustar),
                              isDisabled: elegidas.isEmpty, keepsDisabledToneInBar: true) {
                aplicar(elegidas)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .accessibilityIdentifier("presupuestosIA_paraTi_aplicar")
        }
    }

    private func aplicar(_ elegidas: [CandidataPresupuesto]) {
        let r = AplicarSugerencia.aplicar(elegidas, context: modelContext)
        guard r.creados + r.ajustados > 0 else { return }
        DS.Haptic.success()
        listo = true
    }

    // MARK: - Carga

    private func cargar() async {
        #if DEBUG
        PresupuestosIASiembra.sembrarSiHaceFalta(context: modelContext)
        #endif
        guard let lectura = PresupuestosIADatos.leer(context: modelContext) else {
            lista = .failure(.nadaQueProponer)
            return
        }
        let enLaNube = CloudSyncFlags.storageMode == .cloud && appPreferences.hasCurrentAIInsightsConsent
        let r = PresupuestosIADatos.paraTi(lectura, moneda: appPreferences.defaultCurrencyCode.rawValue, enLaNube: enLaNube,
                                          incluirGrupos: appPreferences.includeGroupTransactionsInStats)
        mesesCompletos = r.mesesCompletos
        lista = r.lista
        guard case .success(let candidatas) = r.lista, esPro else { return }
        await servicio.cargar(candidatas: candidatas, esPro: true,
                              conPermiso: appPreferences.aiInsightsConsentAccepted, enLaNube: enLaNube)
        if case .listo(let s, _) = servicio.estado { marcadas = Set(s.map(\.id)) }
    }
}
