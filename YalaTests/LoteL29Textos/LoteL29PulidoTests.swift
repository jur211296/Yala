//
//  LoteL29PulidoTests.swift
//  YalaTests
//
//  Lote L29 · YAL-106, los dos puntos de la app:
//  - La fecha bajo la gráfica del Panel sigue la regla del eje y del globo: mayúscula en inglés («Oct 20»), minúscula y
//    sin puntos en los demás idiomas (`SmartAxisHelper.chartDateCased`).
//  - Yala IA no se da por «no disponible» por un primer fallo suelto de las sugerencias: dos reintentos cortos, solo con
//    red (`ChatAvailabilityLogic.suggestionsWithRetries`).
//

import Foundation
import Testing

@testable import Yala

@MainActor
struct LoteL29PulidoTests {

    private var calendario: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return cal
    }

    private func fecha(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: 12)) ?? .distantPast
    }

    // MARK: - Fecha corta de la gráfica

    @Test("En inglés la fecha bajo la gráfica lleva el mes con mayúscula")
    func fechaCortaEnIngles() {
        let hoy = fecha(2026, 11, 20)
        let ingles = Locale(identifier: "en_US")
        let mismoAno = PanelTrendSummaryLogic.shortDate(fecha(2026, 10, 20), today: hoy, calendar: calendario, locale: ingles)
        let otroAno = PanelTrendSummaryLogic.shortDate(fecha(2025, 11, 20), today: hoy, calendar: calendario, locale: ingles)
        #expect(mismoAno == "Oct 20")
        #expect(otroAno.hasPrefix("Nov"))
        #expect(otroAno.contains("2025"))
    }

    @Test("En español sigue en minúscula y sin puntos")
    func fechaCortaEnEspanol() {
        let hoy = fecha(2026, 11, 20)
        let corta = PanelTrendSummaryLogic.shortDate(
            fecha(2026, 10, 20), today: hoy, calendar: calendario, locale: Locale(identifier: "es_PE")
        )
        #expect(corta == corta.lowercased())
        #expect(!corta.contains("."))
        #expect(corta == "20 oct")
    }

    // MARK: - Reintentos de las sugerencias

    @Test("Un primer fallo de las sugerencias se reintenta y el chat queda disponible")
    func primerFalloSeReintenta() async {
        var intentos = 0
        var esperas: [Duration] = []
        let resultado: [Int] = await ChatAvailabilityLogic.suggestionsWithRetries(
            isConnected: { true },
            sleep: { esperas.append($0) },
            attempt: {
                intentos += 1
                return intentos == 1 ? [] : [1, 2, 3]
            }
        )
        #expect(resultado == [1, 2, 3])
        #expect(intentos == 2)
        #expect(esperas == [.milliseconds(1_500)])
        #expect(ChatAvailabilityLogic.state(isConnected: true, suggestionsFailed: resultado.isEmpty) == .available)
    }

    @Test("Si falla las tres veces, el chat dice que no está disponible")
    func tresFallosDejanElAviso() async {
        var intentos = 0
        let resultado: [Int] = await ChatAvailabilityLogic.suggestionsWithRetries(
            isConnected: { true }, sleep: { _ in }, attempt: { intentos += 1; return [] }
        )
        #expect(intentos == 3)
        #expect(ChatAvailabilityLogic.state(isConnected: true, suggestionsFailed: resultado.isEmpty) == .serverDown)
    }

    @Test("Sin red no se reintenta")
    func sinRedNoReintenta() async {
        var intentos = 0
        _ = await ChatAvailabilityLogic.suggestionsWithRetries(
            isConnected: { false }, sleep: { _ in }, attempt: { () -> [Int] in intentos += 1; return [] }
        )
        #expect(intentos == 1)
    }

    @Test("Una espera cancelada corta los reintentos")
    func esperaCanceladaCorta() async {
        var intentos = 0
        _ = await ChatAvailabilityLogic.suggestionsWithRetries(
            isConnected: { true }, sleep: { _ in throw CancellationError() },
            attempt: { () -> [Int] in intentos += 1; return [] }
        )
        #expect(intentos == 1)
    }

    @Test("El chat pide las sugerencias por los reintentos")
    func cableadoDelChat() throws {
        let raiz = URL(fileURLWithPath: "\(#filePath)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let codigo = try String(
            contentsOf: raiz.appending(path: "Yala/App/ViewModels/ChatAssistantViewModel.swift"), encoding: .utf8
        )
        let cuerpo = try #require(codigo.range(of: "func loadSuggestions() async {")).upperBound
        let resto = String(codigo[cuerpo...].prefix(1_200))
        #expect(resto.contains("ChatAvailabilityLogic.suggestionsWithRetries("))
    }
}
