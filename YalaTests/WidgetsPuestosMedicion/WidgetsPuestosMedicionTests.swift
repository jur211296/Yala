//
//  WidgetsPuestosMedicionTests.swift
//  YalaTests
//
//  YAL-689: qué widgets hay puestos (una vez al día, solo tipo y tamaño), y la tarjeta en vivo de presupuesto, que ya no
//  se abre.
//

import Foundation
import Testing
import WidgetKit
@testable import Yala

private struct SinRed: SyncHTTPSession {
    func data(for request: URLRequest) async throws -> (Data, URLResponse) { throw URLError(.notConnectedToInternet) }
}

/// Las respuestas de iOS, una por lectura. Sin más respuestas, `nil` (no contesta).
private actor Lecturas {
    private var respuestas: [[MetricsPlacedWidgets.Placed]?]
    private(set) var hechas = 0
    init(_ respuestas: [[MetricsPlacedWidgets.Placed]?]) { self.respuestas = respuestas }
    func siguiente() -> [MetricsPlacedWidgets.Placed]? {
        hechas += 1
        return respuestas.isEmpty ? nil : respuestas.removeFirst()
    }
}

private func fuente(_ ruta: String) throws -> String {
    let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
}

private func fuentes(en carpeta: String) throws -> [(nombre: String, texto: String)] {
    let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent(carpeta)
    let archivos = try #require(FileManager.default.enumerator(at: raiz, includingPropertiesForKeys: nil))
    return try archivos.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        .map { ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8)) }
}

@Suite("Widgets puestos — nombres")
struct WidgetsPuestosNombresTests {
    typealias W = MetricsPlacedWidgets

    private static let tamanos: [WidgetFamily] = {
        var todos: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .accessoryCircular,
                                     .accessoryRectangular, .accessoryInline]
        if #available(iOS 27.0, *) { todos.append(.systemExtraLargePortrait) }
        return todos
    }()

    @Test func soloTipoYTamano_yLosRepetidosCuentanUnaVez() {
        let nombres = W.names([
            .init(kind: "BalanceWidget", family: .systemSmall),
            .init(kind: "BalanceWidget", family: .systemSmall),
            .init(kind: "BalanceWidget", family: .systemMedium),
            .init(kind: "AccessoryBudgetWidget", family: .accessoryRectangular),
        ])
        #expect(nombres == [
            "widgetPuesto.AccessoryBudgetWidget.rectangulo",
            "widgetPuesto.BalanceWidget.M",
            "widgetPuesto.BalanceWidget.S",
        ])
    }

    @Test func sinWidgets_loDice() {
        #expect(W.names([]) == ["widgetPuesto.ninguno"])
    }

    /// Un tipo que hoy no existe también se mide, y su nombre siempre lo acepta el gateway.
    @Test func unTipoNuevoORaro_saleConNombreValido() {
        let tipos = ["WidgetDelFuturo", "con espacio/ñ", String(repeating: "Largo", count: 30), ""]
        for tipo in tipos {
            for tamano in Self.tamanos {
                let nombre = W.name(.init(kind: tipo, family: tamano))
                #expect(MetricsEventSanitizer.isValidName(nombre), "\(nombre)")
                #expect(nombre.hasSuffix("." + W.size(tamano)), "\(nombre)")
            }
        }
        #expect(W.name(.init(kind: "WidgetDelFuturo", family: .systemLarge)) == "widgetPuesto.WidgetDelFuturo.L")
    }

    /// Todo widget de la extensión y todo tamaño tienen nombre legible en el panel.
    @Test func elPanelLesPoneNombre() throws {
        let panel = try fuente("panel/src/labels.ts")
        let patron = /let kind(?:: String)? = "([A-Za-z0-9]+)"/
        let tipos = try fuentes(en: "YalaWidgets").flatMap { $0.texto.matches(of: patron).map { String($0.1) } }
        #expect(tipos.count >= 19, "el patrón dejó de encontrar los widgets")
        for tipo in tipos { #expect(panel.contains("\n    \(tipo): \""), "falta \(tipo) en panel/src/labels.ts") }
        for tamano in Self.tamanos {
            #expect(panel.contains("\n    \(W.size(tamano)): \""), "falta \(W.size(tamano)) en panel/src/labels.ts")
        }
        #expect(panel.contains("\"\(W.none)\": \""))
    }
}

@Suite("Widgets puestos — una vez al día", .serialized)
@MainActor
struct WidgetsPuestosEnvioTests {
    private let dia = Date(timeIntervalSince1970: 1_760_000_000)

    private func conServicio(_ lecturas: Lecturas, _ cuerpo: (UserDefaults) async throws -> Void) async throws {
        let defaults = makeIsolatedDefaults()
        MetricsService._testReset()
        MetricsService.start(
            client: MetricsClient(baseURL: try #require(URL(string: "https://gw.test")), urlSession: SinRed()),
            defaults: defaults, placedWidgets: { await lecturas.siguiente() })
        defer { MetricsService._testReset() }
        try await cuerpo(defaults)
    }

    private func enviados(_ defaults: UserDefaults) -> [MetricsEvent] {
        MetricsSpool.pending(defaults).filter { $0.n?.hasPrefix(MetricsPlacedWidgets.prefix) == true }
    }

    @Test func unaVezAlDia_ySoloElNombre() async throws {
        let saldo = MetricsPlacedWidgets.Placed(kind: "BalanceWidget", family: .systemSmall)
        let lecturas = Lecturas([[saldo], [saldo], [saldo]])
        try await conServicio(lecturas) { defaults in
            await MetricsService.placedWidgetsIfNeeded(now: dia)?.value
            #expect(enviados(defaults) == [MetricsEvent(e: "use", n: "widgetPuesto.BalanceWidget.S")])
            #expect(MetricsService.placedWidgetsIfNeeded(now: dia.addingTimeInterval(3600)) == nil)
            await MetricsService.placedWidgetsIfNeeded(now: dia.addingTimeInterval(86_400))?.value
            #expect(enviados(defaults).count == 2)
            #expect(await lecturas.hechas == 2)
        }
    }

    /// «No se midió» no manda nada y se reintenta el mismo día; «no tiene ninguno» sí se manda.
    @Test func siIOSNoContesta_noMandaNada_yLoReintenta() async throws {
        try await conServicio(Lecturas([nil, []])) { defaults in
            await MetricsService.placedWidgetsIfNeeded(now: dia)?.value
            #expect(enviados(defaults).isEmpty)
            await MetricsService.placedWidgetsIfNeeded(now: dia)?.value
            #expect(enviados(defaults).map(\.n) == [MetricsPlacedWidgets.none])
        }
    }

    /// El arranque y cada vuelta a Yala pasan por el ping diario: de ahí sale la medición.
    @Test func elPingDiarioLaDispara() async throws {
        let lecturas = Lecturas([[]])
        try await conServicio(lecturas) { defaults in
            MetricsService.dailyActivePingIfNeeded(now: dia)
            for _ in 0..<100 where enviados(defaults).isEmpty { try await Task.sleep(for: .milliseconds(10)) }
            #expect(enviados(defaults).count == 1)
        }
    }
}

@Suite("Presupuesto — solo la notificación")
struct PresupuestoSinTarjetaTests {

    /// Cruzar varios umbrales de golpe manda un solo aviso, el del más alto.
    @MainActor @Test func variosUmbrales_unSoloAviso() async {
        let servicio = BudgetAlertService(tracker: BudgetAlertTracker(defaults: makeIsolatedDefaults()))
        var avisos: [Int] = []
        servicio.sendOverride = { _, umbral, _, _, _ in avisos.append(umbral); return true }
        await servicio.notifyCrossedThresholds(
            budgetID: UUID(), budgetName: "PRUEBA-Comida", periodKey: "2026-12", newThresholds: [50, 75, 90, 100],
            spent: 560, limit: 500, currencyCode: "PEN")
        #expect(avisos == [100])
    }

    /// Un umbral que se reintenta (avisos de iOS denegados) lleva siempre el mismo identificador, y así la Bandeja no lo
    /// repite; otro umbral, otro período u otro presupuesto son otro aviso. Y sigue contando como aviso de presupuesto.
    @MainActor @Test func unIdentificadorPorUmbral() {
        typealias S = BudgetAlertService
        let id = UUID()
        let aviso = S.notificationIdentifier(budgetID: id, periodKey: "2026-12", threshold: 90)
        #expect(aviso == S.notificationIdentifier(budgetID: id, periodKey: "2026-12", threshold: 90))
        #expect(aviso != S.notificationIdentifier(budgetID: id, periodKey: "2026-12", threshold: 100))
        #expect(aviso != S.notificationIdentifier(budgetID: id, periodKey: "2027-01", threshold: 90))
        #expect(aviso != S.notificationIdentifier(budgetID: UUID(), periodKey: "2026-12", threshold: 90))

        let enlace = BudgetAlertRouting.deepLink(for: id)
        for cuerpo in [L10n.Budgets.alertMessage90("PRUEBA", "S/90", "S/100"),
                       L10n.Budgets.alertMessage100("PRUEBA", "S/110", "S/100")] {
            #expect(Avisos24Envio.tipo(identificador: aviso, enlace: enlace, userInfo: [:], cuerpo: cuerpo)
                    == Avisos24Envio.tipo(identificador: nil, enlace: enlace, userInfo: [:], cuerpo: cuerpo))
        }
    }

    /// Nadie abre la tarjeta: solo el gancho de pruebas, que finge la que dejó una versión anterior.
    @Test func nadieAbreLaTarjeta() throws {
        let quien = try fuentes(en: "Yala").filter { $0.texto.contains("TarjetaPresupuestoAtributos(") }.map(\.nombre)
        #expect(quien == ["LiveActivities24PruebaUI.swift"])
        #expect(!(try fuente("Yala/Services/BudgetAlertService.swift")).contains("LiveActivities24"))
    }

    /// La que siga viva al actualizar se cierra al volver a Yala, sin mirar si venció.
    @Test func laQueQuedoAbiertaSeCierra() throws {
        let gestor = try fuente("Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift")
        #expect(gestor.contains("""
                    for actividad in Activity<TarjetaPresupuestoAtributos>.activities {
                        await cerrar(actividad)
                    }
            """))
    }
}
