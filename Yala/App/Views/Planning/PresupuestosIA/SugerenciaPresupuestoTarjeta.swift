//
//  SugerenciaPresupuestoTarjeta.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3 (puntos 6, 8 y 10), en el detalle del presupuesto:
//  - Tras un aviso «a punto de pasarte»: «Ajustar a S/ X», que abre el editor con el monto escrito (gratis).
//  - Pro: «Sugerencia de tu IA · Te propongo S/ X» con su porqué, «Usar S/ X» y «Ahora no». Solo sugiere.
//  - Sin Pro: «Ajusta el límite a lo real» calculado y una línea discreta hacia Pro. No llama al servidor.
//

import SwiftUI
import SwiftData

struct SugerenciaPresupuestoTarjeta: View {
    let budget: Budget
    /// El límite cambió («Usar»): el detalle recalcula sus cifras.
    let onCambio: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    @State private var servicio = PresupuestosIAServicio()
    @State private var candidata: CandidataPresupuesto?
    @State private var aPunto: AjustesAPuntoPendientes.Pendiente?
    @State private var resultado: Resultado?
    @State private var editorCon: LimitePropuesto?
    @State private var showUpgrade = false
    /// El límite del mes que se ve en Planificación: con una regla no es `limitAmount` (YAL-62, 14-dic-2026).
    @State private var limiteDelMes: Double?

    private enum Resultado: Equatable { case usada(String), pospuesta(String) }

    /// El límite que llega escrito al editor: un objeto por apertura, para `.sheet(item:)`.
    private struct LimitePropuesto: Identifiable {
        let id = UUID()
        let valor: Double
    }

    private var esPro: Bool { FeatureGateService.shared.canAccess(.budgetSuggestionsAI) }

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            if let aPunto { tarjetaAPunto(aPunto) }
            if let resultado {
                resultadoTexto(resultado)
            } else if let candidata {
                if esPro { tarjetaIA(candidata) } else { tarjetaCalculo(candidata) }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .task(id: "\(budget.limitAmount)|\(budget.limitRule)|\(budget.limitRulePercent)") { await cargar() }
        .sheet(item: $editorCon, onDismiss: onCambio) { propuesto in
            BudgetEditorView(budget: budget, proposedLimit: propuesto.valor)
        }
        .sheet(isPresented: $showUpgrade) {
            UpgradePromptSheet(feature: .budgetSuggestionsAI, context: .proFeature)
        }
    }

    // MARK: - Carga

    private func cargar() async {
        guard !budget.isDeleted, budget.modelContext != nil else { return }
        #if DEBUG
        PresupuestosIASiembra.sembrarSiHaceFalta(context: modelContext)
        #endif
        let limite = LimiteDelPresupuesto.enCurso(budget).limite
        limiteDelMes = limite
        aPunto = AjustesAPuntoPendientes().vigente(para: budget.id, limite: limite)
        guard let lectura = PresupuestosIADatos.leer(context: modelContext) else { return }
        candidata = PresupuestosIADatos.ajuste(de: budget, en: lectura)
        guard let candidata, esPro else { return }
        await servicio.cargar(
            candidatas: [candidata], esPro: true, conPermiso: appPreferences.aiInsightsConsentAccepted,
            enLaNube: CloudSyncFlags.storageMode == .cloud && appPreferences.hasCurrentAIInsightsConsent)
    }

    // MARK: - Tarjetas

    private func tarjetaAPunto(_ p: AjustesAPuntoPendientes.Pendiente) -> some View {
        let moneda = budget.currencyCode
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label(PresupuestosIAAvisosText.Aviso.aPuntoTitulo(budget.name), systemImage: "chart.pie.fill")
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(DS.FormAction.favorite)
            Text(PresupuestosIAAvisosText.Tarjeta.aPuntoCuerpo(
                prediccion: PresupuestosIAAvisosText.monto(p.prediccion, moneda),
                limite: PresupuestosIAAvisosText.monto(limiteDelMes ?? budget.limitAmount, moneda)))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.primary)
            YalaSecondaryButton(PresupuestosIAAvisosText.Aviso.ajustar(PresupuestosIAAvisosText.monto(p.ajuste, moneda))) {
                editorCon = LimitePropuesto(valor: p.ajuste)
            }
            .accessibilityIdentifier("presupuestosIA_aPunto_ajustar")
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Semantic.warningBackground, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("presupuestosIA_aPunto")
    }

    @ViewBuilder
    private func tarjetaIA(_ c: CandidataPresupuesto) -> some View {
        let monto = PresupuestosIAAvisosText.monto(c.monto, c.currencyCode)
        switch servicio.estado {
        case .listo(let sugerencias, let consejo):
            if let s = sugerencias.first(where: { $0.id == c.id }) {
                if appPreferences.muestraMascota(en: Self.sitio) {
                    // 4A (pieza 3 de la mascota, YAL-622): la sugerencia la dice la Gota, con «Usar» y «Ahora no».
                    GotaQueHabla(sitio: Self.sitio, dice: Self.dice(
                        propuesta: PresupuestosIAAvisosText.Tarjeta.propongo(monto), porque: s.porque, consejo: consejo,
                        usar: PresupuestosIAAvisosText.Tarjeta.usar(monto), alUsar: { usar(c) }, alPosponer: { ahoraNo(c) }))
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("presupuestosIA_sugerencia")
                } else {
                    tarjetaIAClasica(c, monto: monto, porque: s.porque, consejo: consejo)
                }
            }
        case .cargando:
            lineaEstado(PresupuestosIAAvisosText.Tarjeta.cargando, id: "presupuestosIA_cargando", reintentar: false)
        case .noDisponible:
            lineaEstado(PresupuestosIAAvisosText.Tarjeta.noDisponible, id: "presupuestosIA_noDisponible", reintentar: true)
        case .sinPermiso:
            lineaEstado(PresupuestosIAAvisosText.Tarjeta.sinPermiso, id: "presupuestosIA_sinPermiso", reintentar: false)
        case .sinPro:
            tarjetaCalculo(c)
        }
    }

    /// La tarjeta de la sugerencia de siempre, con la chispa: la de la mascota apagada.
    private func tarjetaIAClasica(_ c: CandidataPresupuesto, monto: String, porque: String, consejo: String?) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label(PresupuestosIAAvisosText.Tarjeta.titulo, systemImage: "sparkles")
                .font(DS.Typography.caption.weight(.semibold))
                .foregroundStyle(.thAccentText)
            Text(PresupuestosIAAvisosText.Tarjeta.propongo(monto))
                .font(DS.Typography.headline)
                .accessibilityIdentifier("presupuestosIA_sugerencia_titulo")
            Text(porque)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
            if let consejo {
                Text(consejo)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.sm) { botonesSugerencia(c, monto: monto) }
                VStack(spacing: DS.Spacing.sm) { botonesSugerencia(c, monto: monto) }
            }
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("presupuestosIA_sugerencia")
    }

    /// El interruptor que la apaga: el de «Presupuestos, estadísticas e hitos».
    static let sitio: MascotaSitio = .presupuestosHitos

    /// Lo que dice la Gota: la propuesta en negrita, su porqué y, si lo hay, el consejo. Las dos salidas, botones.
    @MainActor
    static func dice(propuesta: String, porque: String, consejo: String?, usar: String,
                     alUsar: @escaping () -> Void, alPosponer: @escaping () -> Void) -> GotaDice {
        var partes: [GotaDice.Parte] = [.destacado(propuesta), .texto(" " + porque)]
        if let consejo { partes.append(.texto("\n\n" + consejo)) }
        return GotaDice(
            id: "presupuesto-sugerencia-ia", titulo: MascotaText.nombre, estado: .propone, partes: partes,
            acciones: [
                GotaDice.Accion(id: "usar", texto: usar, estilo: .principal, identificador: "presupuestosIA_usar",
                                hacer: alUsar),
                GotaDice.Accion(id: "ahoraNo", texto: PresupuestosIAAvisosText.Tarjeta.ahoraNo, estilo: .secundaria,
                                identificador: "presupuestosIA_ahoraNo", hacer: alPosponer)
            ],
            identificador: "presupuestosIA_sugerencia_titulo")
    }

    @ViewBuilder
    private func botonesSugerencia(_ c: CandidataPresupuesto, monto: String) -> some View {
        YalaPrimaryButton(PresupuestosIAAvisosText.Tarjeta.usar(monto)) { usar(c) }
            .accessibilityIdentifier("presupuestosIA_usar")
        YalaSecondaryButton(PresupuestosIAAvisosText.Tarjeta.ahoraNo) { ahoraNo(c) }
            .accessibilityIdentifier("presupuestosIA_ahoraNo")
    }

    private func tarjetaCalculo(_ c: CandidataPresupuesto) -> some View {
        let tipico = c.totalesPorMes.isEmpty ? c.monto : c.totalesPorMes.reduce(0, +) / Double(c.totalesPorMes.count)
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(PresupuestosIAAvisosText.Tarjeta.calculoTitulo)
                .font(DS.Typography.subheadlineEmphasized)
            Text(PresupuestosIAAvisosText.Tarjeta.calculoCuerpo(
                tipico: PresupuestosIAAvisosText.monto(tipico, c.currencyCode, isEstimate: c.esAproximado),
                limite: PresupuestosIAAvisosText.monto(limiteDelMes ?? budget.limitAmount, c.currencyCode)))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
            YalaSecondaryButton(PresupuestosIAAvisosText.Aviso.ajustar(PresupuestosIAAvisosText.monto(c.monto, c.currencyCode))) {
                editorCon = LimitePropuesto(valor: c.monto)
            }
            .accessibilityIdentifier("presupuestosIA_calculo_ajustar")
            Button {
                showUpgrade = true
            } label: {
                Label(PresupuestosIAAvisosText.Tarjeta.proLinea, systemImage: "sparkles")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thAccentText)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(PresupuestosIAAvisosText.Tarjeta.proBoton)
            .accessibilityIdentifier("presupuestosIA_pro")
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("presupuestosIA_calculo")
    }

    private func lineaEstado(_ texto: String, id: String, reintentar: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
            Image(systemName: "sparkles").foregroundStyle(.secondary).accessibilityHidden(true)
            Text(texto)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if reintentar {
                Button(PresupuestosIAAvisosText.Tarjeta.reintentar) { Task { await cargar() } }
                    .font(DS.Typography.caption.weight(.semibold))
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("presupuestosIA_reintentar")
            }
        }
        .padding(DS.Spacing.lg)
        .solidCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }

    private func resultadoTexto(_ r: Resultado) -> some View {
        let texto: String
        switch r {
        case .usada(let monto): texto = PresupuestosIAAvisosText.Tarjeta.usada(monto)
        case .pospuesta(let mes): texto = PresupuestosIAAvisosText.Tarjeta.pospuesta(hasta: mes)
        }
        return Text(texto)
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.Spacing.lg)
            .solidCard()
            .accessibilityIdentifier("presupuestosIA_resultado")
    }

    // MARK: - Acciones (lo único que cambia algo, y solo con el toque)

    private func usar(_ c: CandidataPresupuesto) {
        guard AplicarSugerencia.usar(c.monto, en: budget, context: modelContext) else { return }
        DS.Haptic.success()
        resultado = .usada(PresupuestosIAAvisosText.monto(c.monto, c.currencyCode))
        onCambio()
    }

    private func ahoraNo(_ c: CandidataPresupuesto) {
        SugerenciasPospuestas().posponer(c.id)
        DS.Haptic.selection()
        resultado = .pospuesta(PresupuestosIAAvisosText.mesSiguiente())
    }
}
