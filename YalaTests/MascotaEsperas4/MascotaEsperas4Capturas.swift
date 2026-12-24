//
//  MascotaEsperas4Capturas.swift
//  YalaTests
//
//  Fotografía las esperas de entrar a la cuenta, Restaurar, la nube, la divisa y la invitación (card YAL-728) en claro y
//  oscuro. No afirma nada del diseño: es la herramienta de las capturas de antes y después. Apagada en el gate y en el CI;
//  se enciende con `TEST_RUNNER_CAPTURAS_ESPERAS4=<carpeta>`.
//
//  Monta la vista de verdad en una ventana del host en vez de llegar a ella conduciendo la app: varias de estas esperas
//  (crear la cuenta, conectar, restaurar) piden una sesión o un iCloud que el simulador no tiene.
//

import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import Yala

private let carpetaDeCapturas = ProcessInfo.processInfo.environment["CAPTURAS_ESPERAS4"]

@Suite(.serialized, .enabled(if: carpetaDeCapturas != nil))
@MainActor
struct MascotaEsperas4Capturas {

    private func fotografiar(_ nombre: String, espera: Duration = .milliseconds(1300), mascota: Bool = true,
                             letra: DynamicTypeSize = .large, esquemas: [ColorScheme] = [.light, .dark],
                             @ViewBuilder _ vista: () -> some View) async throws {
        let carpeta = try #require(carpetaDeCapturas)
        let contexto = try makeTestContext()
        let preferencias = AppPreferences(defaults: makeIsolatedDefaults(prefix: "esperas4"))
        preferencias.mascotaVisible = mascota
        let escena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        for esquema in esquemas {
            let ventana = UIWindow(windowScene: escena)
            ventana.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
            ventana.rootViewController = UIHostingController(rootView: vista()
                .environment(preferencias)
                .environment(\.yalaTheme, esquema == .dark ? .liquidGlass : .light)
                .environment(\.dynamicTypeSize, letra)
                .modelContext(contexto))
            ventana.makeKeyAndVisible()
            try await Task.sleep(for: espera)
            let imagen = UIGraphicsImageRenderer(bounds: ventana.bounds).image { _ in
                ventana.drawHierarchy(in: ventana.bounds, afterScreenUpdates: true)
            }
            let destino = URL(fileURLWithPath: carpeta)
                .appendingPathComponent("\(nombre)-\(esquema == .dark ? "oscuro" : "claro").png")
            try #require(imagen.pngData()).write(to: destino)
            ventana.isHidden = true
        }
    }

    // MARK: - Las pantallas enteras

    @Test func cuenta_puertaDeICloud() async throws {
        // La puerta de verdad pregunta a iCloud al aparecer y en el simulador contesta enseguida: a veces ya respondió.
        try await fotografiar("1-cuenta-icloud-puerta", espera: .milliseconds(20), esquemas: [.dark]) {
            WelcomePrivateICloudGateView(onProceed: {}, onRestore: {}, onBack: {}, performWipe: { nil }, deviceCorpus: nil,
                                         unverifiedExit: .returnWithoutClaimingAWipe, halfwayWipe: .nothingLeftBehind)
        }
    }

    @Test func cuenta_activando() async throws {
        try await fotografiar("1-cuenta-activando") {
            FullModeActivationFinaleView(finale: .promoting, onShowHistory: {}, onKeepHistoryInGroups: {}, onRetry: {},
                                         onLeave: {})
        }
    }

    @Test func restaurar() async throws {
        let turno = ICloudRestoreSessionSignal.noteRestoreStarted(hasLiveImportActivity: false)
        try await fotografiar("2-restaurar") {
            ZStack {
                PanelBackgroundView()
                RestoreProgressView(flowToken: turno) { _, _ in }
            }
        }
        ICloudRestoreSessionSignal.noteRestoreFinished(turno)
    }

    private static let subiendo: [CloudProgressStepsLogic.Step] = [
        .init(kind: .connect, state: .done), .init(kind: .prepare, state: .done),
        .init(kind: .upload, state: .active, count: .uploaded(done: 1980, total: 3100, fraction: 0.64)),
        .init(kind: .confirm, state: .pending),
    ]

    private func tarjetaDeLaNube(_ titulo: String, _ pasos: [CloudProgressStepsLogic.Step]) -> some View {
        VStack {
            CloudProgressStepsView(title: titulo, steps: pasos)
                .padding(DS.Spacing.lg)
                .background(.thCard)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xl))
                .padding(DS.Spacing.lg)
            Spacer()
        }
        .padding(.top, DS.Spacing.xxxl)
        .yalaScreenBackground(.subtle)
    }

    @Test func nube() async throws {
        try await fotografiar("3-nube") { tarjetaDeLaNube(L10n.Storage.Steps.forwardTitle, Self.subiendo) }
    }

    private func divisa(_ fase: CambioDeDivisaAvance.Fase) -> some View {
        CambioDeDivisaPantalla(
            avance: CambioDeDivisaAvance(nombreCuenta: "Ahorros", desde: "PEN", hacia: "USD", diasDeTasas: 30, registros: 312,
                                         empezo: .now.addingTimeInterval(-12), fase: fase),
            onCancel: {}, onClose: {})
    }

    @Test func divisa() async throws {
        try await fotografiar("4-divisa") { divisa(.registros(hechos: 196, total: 312)) }
        try await fotografiar("4-divisa-lista") {
            divisa(.terminada(.init(registros: 312, aproximados: 0, planes: 0, borradores: 0)))
        }
    }

    @Test func invitacion() async throws {
        try await fotografiar("5-invitacion", esquemas: [.dark]) { WelcomeInviteOpeningView() }
    }

    // MARK: - Los estados a los que el simulador no llega

    /// `barra`: la de «Conectando con tu cuenta…» con su porcentaje, como en `WelcomeCloudSignInView.adoptingContent`.
    private func cuenta(_ espera: EsperaDeCuenta, _ texto: String, barra: Double? = nil) -> some View {
        WelcomeFlowScreen { aire in
            VStack(spacing: 0) {
                Spacer(minLength: aire)
                Image("YalaLogo").resizable().scaledToFit().frame(height: 128).colorMultiply(.white)
                Spacer(minLength: DS.Spacing.lg)
                VStack(spacing: DS.Spacing.md) {
                    EsperaDeCuentaConGota(espera: espera, texto: texto)
                    if let barra {
                        ProgressView(value: barra).tint(.white).padding(.horizontal, DS.Spacing.xl)
                        Text(barra.formatted(.percent.precision(.fractionLength(0))))
                            .font(DS.Typography.subheadline.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
                .cercaDelLogo(aire: barra == nil ? CercaDelLogo.aire : CercaDelLogo.aireConBarra)
                Spacer(minLength: DS.Spacing.xl)
            }
        }
    }

    @Test func cuenta_lasDemas() async throws {
        try await fotografiar("1-cuenta-icloud", esquemas: [.dark]) {
            cuenta(.revisarICloud, L10n.Welcome.PrivateICloud.checking)
        }
        try await fotografiar("1-cuenta-verificando", esquemas: [.dark]) { cuenta(.verificar, L10n.Welcome.Cloud.checking) }
        try await fotografiar("1-cuenta-creando", esquemas: [.dark]) { cuenta(.crear, L10n.Welcome.BornCloud.creating) }
        try await fotografiar("1-cuenta-conectando", esquemas: [.dark]) {
            cuenta(.conectar(0.45), L10n.Welcome.Cloud.adopting, barra: 0.45)
        }
    }

    private func restaurando(_ fase: OnboardingRestorePhase, _ texto: String) -> some View {
        ZStack {
            PanelBackgroundView()
            RestaurarConGota(fase: fase, cifras: ICloudAccountSummary(
                userName: nil, accountsCount: 2, transactionsCount: 2351, budgetsCount: 6, groupsCount: 0,
                primaryCurrencyCode: nil, categoriesCount: 62), textoDeFase: texto) {
                    ProgressView(value: OnboardingRestoreProgress.fraction(for: fase)).padding(.horizontal, DS.Spacing.xxxxl)
                }
        }
    }

    @Test func restaurar_conCifras() async throws {
        try await fotografiar("2-restaurar-trayendo") { restaurando(.importing, L10n.Welcome.Restore.Progress.importing) }
        try await fotografiar("2-restaurar-volvieron") { restaurando(.completed, "") }
        try await fotografiar("2-restaurar-volvieron-ax3", letra: .accessibility3, esquemas: [.dark]) {
            restaurando(.completed, "")
        }
    }

    @Test func nube_lista_yConTextoGrande() async throws {
        let lista = Self.subiendo.map { CloudProgressStepsLogic.Step(kind: $0.kind, state: .done) }
        try await fotografiar("3-nube-lista", esquemas: [.dark]) { tarjetaDeLaNube(L10n.Storage.Steps.forwardTitle, lista) }
        try await fotografiar("3-nube-xxxl", letra: .xxxLarge, esquemas: [.dark]) {
            tarjetaDeLaNube(L10n.Storage.Steps.forwardTitle, Self.subiendo)
        }
        try await fotografiar("3-nube-ax3", letra: .accessibility3, esquemas: [.dark]) {
            tarjetaDeLaNube(L10n.Storage.Steps.forwardTitle, Self.subiendo)
        }
    }

    /// Con la mascota apagada, las de hoy: se comparan con las de antes.
    @Test func conLaMascotaApagada() async throws {
        try await fotografiar("apagada-1-cuenta-activando", mascota: false) {
            FullModeActivationFinaleView(finale: .promoting, onShowHistory: {}, onKeepHistoryInGroups: {}, onRetry: {},
                                         onLeave: {})
        }
        try await fotografiar("apagada-3-nube", mascota: false) {
            tarjetaDeLaNube(L10n.Storage.Steps.forwardTitle, Self.subiendo)
        }
        try await fotografiar("apagada-4-divisa", mascota: false) { divisa(.registros(hechos: 196, total: 312)) }
        try await fotografiar("apagada-4-divisa-lista", mascota: false) {
            divisa(.terminada(.init(registros: 312, aproximados: 0, planes: 0, borradores: 0)))
        }
        try await fotografiar("apagada-5-invitacion", mascota: false, esquemas: [.dark]) { WelcomeInviteOpeningView() }
        let turno = ICloudRestoreSessionSignal.noteRestoreStarted(hasLiveImportActivity: false)
        try await fotografiar("apagada-2-restaurar", mascota: false) {
            ZStack {
                PanelBackgroundView()
                RestoreProgressView(flowToken: turno) { _, _ in }
            }
        }
        ICloudRestoreSessionSignal.noteRestoreFinished(turno)
    }
}
