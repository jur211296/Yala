//
//  IntegracionGuiaEscuchaView.swift
//  Yala
//
//  El último paso de las guías de Integraciones (2.4, parte 2): espera el primer gasto de esa fuente y, cuando llega a la
//  Bandeja, lo celebra con confeti y el gasto a la vista (criterio 8 del ticket). Yala no ve la automatización: lo que
//  prueba que funciona es que llegue algo (`IntegracionGuiaEscucha`).
//
//  No guarda el gasto desde aquí: aprobar pide las comprobaciones de la Bandeja (cuenta archivada, posible duplicado,
//  moneda). «Verlo en la Bandeja» sale de Ajustes y la abre, como «Hacerlo ahora» de los tutoriales.
//

import SwiftData
import SwiftUI

struct IntegracionGuiaEscuchaView: View {
    let guia: IntegracionGuiaID
    let eleccion: IntegracionGuiaEleccionHecha
    let alVolver: () -> Void
    let alDejarParaDespues: () -> Void
    let alTerminar: () -> Void
    let alTenerProblemas: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme
    @Environment(\.tutorialDoItNow) private var tutorialDoItNow
    @Environment(AppPreferences.self) private var appPreferences
    @ScaledMetric(relativeTo: .largeTitle) private var anillo: CGFloat = 96 // A11Y-DT: @ScaledMetric

    @Query private var borradores: [InboxDraft]
    @State private var desde = Date.now
    @State private var latido = false
    @State private var ejemplo: String?
    @State private var probando = false

    init(
        guia: IntegracionGuiaID,
        eleccion: IntegracionGuiaEleccionHecha,
        alVolver: @escaping () -> Void,
        alDejarParaDespues: @escaping () -> Void,
        alTerminar: @escaping () -> Void,
        alTenerProblemas: @escaping () -> Void
    ) {
        self.guia = guia
        self.eleccion = eleccion
        self.alVolver = alVolver
        self.alDejarParaDespues = alDejarParaDespues
        self.alTerminar = alTerminar
        self.alTenerProblemas = alTenerProblemas
        let fuente = guia.fuente.rawValue
        _borradores = Query(filter: #Predicate<InboxDraft> { $0.sourceTypeRaw == fuente },
                            sort: \InboxDraft.createdAt, order: .reverse)
    }

    /// El primer gasto que cuenta. Un borrador ya borrado no se lee (`.claude/rules/swiftui-ds.md`).
    private var llegado: InboxDraft? {
        let vivos = borradores.filter { !$0.isDeleted && $0.modelContext != nil }
        let llegadas = vivos.map {
            IntegracionGuiaLlegada(fuente: $0.sourceType, creadoEn: $0.createdAt, evidencia: $0.evidence)
        }
        guard let primera = IntegracionGuiaEscucha.primera(llegadas, guia: guia, desde: desde, app: eleccion.app) else {
            return nil
        }
        return vivos.first { $0.createdAt == primera.creadoEn }
    }

    var body: some View {
        Group {
            if let gasto = llegado {
                celebracion(gasto)
            } else {
                esperando
            }
        }
        .task { await IntegracionGuiaSemillaUITest.sembrarLlegada(guia, app: eleccion.app, context: modelContext) }
    }

    // MARK: - Esperando

    private var esperando: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.lg) {
                ZStack {
                    Circle()
                        .stroke(theme.accent.opacity(0.25), lineWidth: 6)
                        .frame(width: anillo * 1.35, height: anillo * 1.35)
                        .scaleEffect(latido ? 1.08 : 0.94)
                        .animation(latido ? .easeInOut(duration: 1.2).repeatForever(autoreverses: true) : nil,
                                   value: latido)
                    Image(systemName: icono)
                        .font(DS.Typography.amountLarge)
                        .foregroundStyle(.white)
                        .frame(width: anillo, height: anillo)
                        .background(Circle().fill(theme.accent))
                }
                .padding(.top, DS.Spacing.xl)
                .accessibilityHidden(true)
                Text(L10n.IntegracionesGuias24.waitingTitle)
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("integracion_guia_listening")
                Text(L10n.IntegracionesGuias24.waitingTest(guia, eleccion: eleccion))
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let ejemplo {
                    Text(ejemplo)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(DS.Spacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                        .accessibilityIdentifier("integracion_guia_sample_result")
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .frame(maxWidth: DS.Adaptive.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) { botonesDeEspera }
        // El anillo late solo con la guía a la vista y la app activa (plan de eficiencia, lote 2).
        .animaSoloVisible($latido, si: !reduceMotion)
    }

    private var botonesDeEspera: some View {
        VStack(spacing: DS.Spacing.sm) {
            if guia == .avisos {
                YalaSecondaryButton(L10n.IntegracionesGuias24.sample, icon: "text.bubble", isDisabled: probando) {
                    Task { await probarEjemplo() }
                }
                .accessibilityIdentifier("integracion_guia_sample")
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.md) { volver; despues }
                VStack(spacing: DS.Spacing.sm) { despues; volver }
            }
            Button(action: alTenerProblemas) {
                Text(L10n.IntegracionesGuias24.problems)
                    .font(DS.Typography.subheadline)
                    .underline()
                    .foregroundStyle(.thPrimaryText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("integracion_guia_problems")
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    private var volver: some View {
        YalaSecondaryButton(L10n.IntegracionesGuias24.back, icon: "chevron.left", action: alVolver)
            .accessibilityIdentifier("integracion_guia_back")
    }

    private var despues: some View {
        YalaSecondaryButton(L10n.IntegracionesGuias24.later, action: alDejarParaDespues)
            .accessibilityIdentifier("integracion_guia_later")
    }

    private var icono: String {
        switch guia {
        case .avisos: "bell.badge.fill"
        case .applePay: "wallet.pass.fill"
        case .correos: "envelope.badge.fill"
        case .ia: "sparkle"
        case .siri: "mic.fill"
        }
    }

    // MARK: - Llegó

    private func celebracion(_ gasto: InboxDraft) -> some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Text(L10n.IntegracionesGuias24.arrivedTitle)
                        .font(DS.Typography.title)
                        .foregroundStyle(.thPrimaryText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, DS.Spacing.xl)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("integracion_guia_arrived")
                    Text(L10n.IntegracionesGuias24.arrivedBody)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L10n.IntegracionesGuias24.arrivedInbox)
                        .font(DS.Typography.caption.weight(.semibold))
                        .foregroundStyle(.thSecondaryText)
                        .textCase(.uppercase)
                        .accessibilityAddTraits(.isHeader)
                    filaDelGasto(gasto)
                }
                .padding(.horizontal, DS.Spacing.lg)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaBar(edge: .bottom) { botonesDeLlegada }
            if !reduceMotion {
                ConfettiView()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            DS.Haptic.success()
            UIAccessibility.post(notification: .announcement, argument: L10n.IntegracionesGuias24.arrivedTitle)
        }
    }

    private func filaDelGasto(_ gasto: InboxDraft) -> some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: icono)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(theme.accent))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(gasto.note.isEmpty ? L10n.IntegracionesGuias24.guideTitle(guia) : gasto.note)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .lineLimit(2)
                if let evidencia = gasto.evidence, !evidencia.isEmpty, evidencia != BankNoticeBank.otherEvidence {
                    Text(evidencia)
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(.thSecondaryText)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: DS.Spacing.sm)
            if let monto = gasto.amount {
                AmountText(value: monto,
                           currencyCode: gasto.cachedCurrencyCode ?? appPreferences.defaultCurrencyCode.rawValue,
                           font: DS.Typography.bodyBold)
            }
        }
        .padding(DS.Spacing.md)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("integracion_guia_arrived_draft")
    }

    private var botonesDeLlegada: some View {
        VStack(spacing: DS.Spacing.sm) {
            if let tutorialDoItNow {
                YalaPrimaryButton(L10n.IntegracionesGuias24.arrivedSee, icon: "tray") {
                    IntegracionGuiaProgresoStore.borrar(guia.progresoID)
                    tutorialDoItNow.perform(.inboxApproval)
                }
                .accessibilityIdentifier("integracion_guia_see_inbox")
            }
            YalaSecondaryButton(L10n.IntegracionesGuias24.arrivedFinish, action: alTerminar)
                .accessibilityIdentifier("integracion_guia_finish")
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Aviso de ejemplo

    /// Lee el aviso de ejemplo de la app elegida con las mismas reglas que la acción de Atajos, y dice qué entendió. No se
    /// guarda nada, como «Probar» de la pantalla de cada app.
    private func probarEjemplo() async {
        probando = true
        defer { probando = false }
        let region = Locale.current.region?.identifier
        let moneda = appPreferences.defaultCurrencyCode.rawValue
        let texto = BankNoticeChoiceLogic.sampleText(for: eleccion.app, regionCode: region, mainCurrencyCode: moneda)
        let entrada = await BankNoticeIntent.read(text: texto, bankHint: eleccion.app, modelReader: BankNoticeModelReader.read)
        switch entrada.reading {
        case .movement(let movimiento, _):
            let monto = [movimiento.currencyCode ?? movimiento.ambiguousSymbol, "\(movimiento.amount)"]
                .compactMap { $0 }.joined(separator: " ")
            let quien = movimiento.counterparty.map { " · \($0)" } ?? ""
            ejemplo = L10n.IntegracionesGuias24.sampleUnderstood(monto + quien)
        case .notAMovement, .notUnderstood:
            ejemplo = L10n.IntegracionesGuias24.sampleNotUnderstood
        }
        if let ejemplo { UIAccessibility.post(notification: .announcement, argument: ejemplo) }
    }
}
