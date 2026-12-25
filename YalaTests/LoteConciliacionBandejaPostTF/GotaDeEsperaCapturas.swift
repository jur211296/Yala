//
//  GotaDeEsperaCapturas.swift
//  YalaTests
//
//  Fotografía las esperas con la Gota grande (conciliar, voz, foto, cuenta, divisa, invitación y restaurar), en claro y en
//  oscuro, con la Gota quieta (`.mascotaSinAnimar()`): dos corridas dan los mismos píxeles, y así se comprobó que juntar las
//  tres Gotas en una no cambia lo que se ve (card YAL-742). Apagada en el gate y en el CI; se enciende con
//  `TEST_RUNNER_CAPTURAS_GOTA=<carpeta>`.
//

import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import Yala

private let carpetaDeCapturas = ProcessInfo.processInfo.environment["CAPTURAS_GOTA"]

@Suite(.serialized, .enabled(if: carpetaDeCapturas != nil))
@MainActor
struct GotaDeEsperaCapturas {

    private func fotografiar(_ nombre: String, letra: DynamicTypeSize = .large, @ViewBuilder _ vista: () -> some View) async throws {
        let carpeta = try #require(carpetaDeCapturas)
        let contexto = try makeTestContext()
        let preferencias = AppPreferences(defaults: makeIsolatedDefaults(prefix: "gota-de-espera"))
        preferencias.mascotaVisible = true
        let escena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        for esquema in [ColorScheme.light, .dark] {
            let ventana = UIWindow(windowScene: escena)
            ventana.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
            ventana.rootViewController = UIHostingController(rootView: ZStack {
                PanelBackgroundView()
                vista()
            }
            .mascotaSinAnimar()
            .environment(preferencias)
            .environment(\.yalaTheme, esquema == .dark ? .liquidGlass : .light)
            .environment(\.dynamicTypeSize, letra)
            .modelContext(contexto))
            ventana.makeKeyAndVisible()
            try await Task.sleep(for: .milliseconds(900))
            let imagen = UIGraphicsImageRenderer(bounds: ventana.bounds).image { _ in
                ventana.drawHierarchy(in: ventana.bounds, afterScreenUpdates: true)
            }
            try #require(imagen.pngData()).write(to: URL(fileURLWithPath: carpeta)
                .appendingPathComponent("\(nombre)-\(esquema == .dark ? "oscuro" : "claro").png"))
            ventana.isHidden = true
        }
    }

    @Test func conciliar() async throws {
        let cuenta = Account(name: "PRUEBA", currencyCode: "PEN", colorHex: "#5457E8", iconName: "banknote",
                             type: AccountType.checking.rawValue)
        let inicio = Date(timeIntervalSince1970: 1_793_500_000)
        let modelo = ConciliadorModelo(cuenta: cuenta, mes: ConciliadorLogica.mes(de: inicio), acceso: .libre,
                                       lectura: { _, _ in VisionResponse(imageType: "list", transactions: [],
                                                                         confidence: .init(overall: 1, imageType: 1)) })
        try await fotografiar("1-conciliar") { ConciliadorLecturaView(modelo: modelo) }
    }

    @Test func voz() async throws {
        for (paso, titulo) in [(1, "Entendiendo tu registro…"), (2, "Preparando tu registro…")] {
            try await fotografiar("2-voz-\(paso)") {
                VozProcesandoConGota(paso: paso, titulo: titulo, frase: "café 8 soles", lado: GotaDeVozYFotoLogica.ladoProcesa)
            }
        }
    }

    @Test func foto() async throws {
        let recibo = UIGraphicsImageRenderer(size: CGSize(width: 143, height: 190)).image { ctx in
            UIColor.systemGray5.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 143, height: 190))
        }
        // Con la foto, su línea de luz se mueve: la comparación exacta es la de sin foto.
        try await fotografiar("3-foto-sin-imagen") { FotoConGota(image: nil) }
        try await fotografiar("3-foto") { FotoConGota(image: recibo) }
    }

    @Test func cuentaDivisaEInvitacion() async throws {
        try await fotografiar("4-cuenta-creando") {
            EsperaDeCuentaConGota(espera: .crear, texto: "Creando tu cuenta…", enLaBienvenida: false)
        }
        try await fotografiar("4-cuenta-bienvenida") {
            Color.black.ignoresSafeArea()
            EsperaDeCuentaConGota(espera: .conectar(1), texto: "Conectando con tu cuenta…")
        }
        for (nombre, estado) in [("pensando", MascotaEstado.pensando), ("lista", .loHizo)] {
            try await fotografiar("5-divisa-\(nombre)") {
                RoundedRectangle(cornerRadius: DS.Radius.xl).fill(.thCard).frame(width: 300, height: 160).gotaSentada(estado)
            }
        }
        try await fotografiar("6-invitacion") { WelcomeInviteOpeningView() }
    }

    @Test func restaurar() async throws {
        for (nombre, letra) in [("normal", DynamicTypeSize.large), ("ax3", .accessibility3)] {
            try await fotografiar("7-restaurar-\(nombre)", letra: letra) {
                RestaurarConGota(fase: .importing, cifras: nil, textoDeFase: "Trayendo tus datos…") { EmptyView() }
            }
        }
    }

    // MARK: - Lo demás del lote que se ve

    /// La compra que la conciliación mandó a la Bandeja, abierta en su editor.
    @Test func bandejaConCuotas() async throws {
        try await fotografiar("8-bandeja-cuotas") { EditorConCuotas() }
    }

    @Test func ajusteDelCierre() async throws {
        let banco = ConciliadorMotor.FilaBanco(id: 1, fecha: Date(timeIntervalSince1970: 1_793_600_000), monto: -50,
                                               nombre: "TRATTORIA LUNA", crudo: "TRATTORIA LUNA", moneda: "PEN")
        var yala = ConciliadorMotor.RegistroYala(id: "a", fecha: banco.fecha.addingTimeInterval(-3 * 86_400), monto: -50,
                                                 nombre: "Trattoria Luna")
        yala.ajusteQueLoCompensa = "ajuste"
        let par = ConciliadorMotor.ParPosible(
            banco: banco, yala: yala, motivo: .init(dias: 3, otroNombre: false, intermediario: false, deMas: 0), previo: true)
        for (nombre, letra) in [("normal", DynamicTypeSize.large), ("ax3", .accessibility3)] {
            try await fotografiar("10-ajuste-\(nombre)", letra: letra) {
                ConciliadorMismoGastoView(pares: [par], preguntas: .init(total: 1, contestadas: 0, iguales: 0, aparte: 0),
                                          moneda: "PEN", categoria: { _ in "Restaurantes" }, alResponder: { _, _ in }, alDeshacer: {})
                    .padding(DS.Spacing.lg)
            }
        }
    }

    @Test func presupuestoAlCrear() async throws {
        try await fotografiar("9-presupuesto") {
            FirstBudgetCardPreview(
                name: "Viajes", isNamePlaceholder: false, look: ("airplane", .electricIndigo),
                caption: "≈ S/ 370.00 de S/ 1,000.00 · Mensual", limit: 1_000, spent: 370, remainingIsApproximate: true, currencyCode: "PEN",
                alert: nil)
                .padding(DS.Spacing.lg)
        }
    }
}

private struct EditorConCuotas: View {
    @Environment(\.modelContext) private var context
    @State private var borrador: InboxDraft?

    var body: some View {
        ZStack {
            if let borrador { NavigationStack { InboxDraftEditSheet(draft: borrador) } }
        }
        .environment(SceneNavigation())
        .environment(CurrencyConverter.shared)
        .environment(DraftService.shared)
        .environment(SessionState.shared)
        .onAppear {
            let visa = Account(name: "PRUEBA Visa", currencyCode: "PEN", colorHex: "#1A1F71", iconName: "creditcard",
                               type: AccountType.creditCard.rawValue)
            visa.creditCardStatementDay = 20
            visa.creditCardPaymentDay = 10
            context.insert(visa)
            let categoria = Category(name: "Hogar", colorHex: "#5457E8", isIncome: false)
            context.insert(categoria)
            let sub = Subcategory(name: "Tecnología", category: categoria)
            context.insert(sub)
            let nuevo = InboxDraft(note: "Electro Andina", amount: -2_400, date: Date(timeIntervalSince1970: 1_789_400_000),
                                   account: visa, subcategory: sub, sourceType: .bankStatement,
                                   evidence: "ELECTRO ANDINA CUOTA 03/12\ncuotas:12:0.349:2026-10-10", needsUserInput: [])
            context.insert(nuevo)
            borrador = nuevo
        }
    }
}
