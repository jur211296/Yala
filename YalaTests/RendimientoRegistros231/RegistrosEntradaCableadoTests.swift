//
//  RegistrosEntradaCableadoTests.swift
//  YalaTests
//
//  Tirones de 2.3.1, encargo 3: el cableado de lo que sacó trabajo del `body` y del `onAppear` de Registros, leído del
//  código. Si alguien devuelve el cálculo de meses al `body`, la pasada de la entrada al `onAppear` o el héroe a calcular
//  en la misma actualización que cambia sus entradas, uno de estos casos cae.
//

import Foundation
import Testing

@Suite("Tirones 2.3.1 · Registros · entrada y lista · cableado (source-scan)")
struct RegistrosEntradaCableadoTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// El código sin comentarios, en una línea.
    private static func code(_ path: String) throws -> String {
        let text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        return text.split(separator: "\n")
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") { return "" }
                if let range = trimmed.range(of: " //") { return String(trimmed[..<range.lowerBound]) }
                return trimmed
            }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// El cuerpo de la función que empieza con `signature`, hasta su llave de cierre.
    private static func body(of signature: String, in code: String) -> String? {
        guard let start = code.range(of: signature) else { return nil }
        var depth = 0
        var opened = false
        var result = ""
        for char in code[start.lowerBound...] {
            result.append(char)
            if char == "{" { depth += 1; opened = true }
            if char == "}" { depth -= 1; if opened && depth == 0 { break } }
        }
        return result
    }

    @Test("La lista entera pide los meses guardados; solo el día del calendario los calcula en el body")
    func lista_usaLoGuardado() throws {
        let code = try Self.code("Yala/App/Views/Statistics/RecordsTabView.swift")
        let lista = try #require(Self.body(of: "private func recordsList(", in: code))
        #expect(lista.contains("showsWholeList ? viewModel.monthSections(currencyCode: defaultCurrencyCode)"))
        let completa = try #require(Self.body(of: "private var showsWholeList: Bool", in: code))
        #expect(completa.contains("!(viewModel.recordsViewMode == .calendar && viewModel.selectedCalendarDay != nil)"))
    }

    @Test("Registros calcula por tramos: ni el onAppear ni la tarea llaman a la pasada de una vez")
    func registros_porTramos() throws {
        let code = try Self.code("Yala/App/Views/Records/RecordsStandaloneView.swift")
        #expect(!code.contains("recordsViewModel.applyFilters("), "la pasada de una vez volvió a Registros")
        let tramos = try #require(Self.body(of: "private func performCalculationInSteps() async -> Bool", in: code))
        #expect(tramos.contains("recordsViewModel.applyFiltersInSteps("))
        #expect(tramos.contains("CesionDelHilo(sigue: { !dataViewModel.isDetachedFromMountedStore })"))
        // Lo primero es ceder: el esqueleto (o la lista de antes) se pinta antes del primer tramo.
        let cede = try #require(tramos.range(of: "try await cesion.ceder()"))
        let pasada = try #require(tramos.range(of: "recordsViewModel.applyFiltersInSteps("))
        #expect(cede.lowerBound < pasada.lowerBound)
        // Cortada, no se da por terminada: la vuelta o la aparición la rehacen.
        let schedule = try #require(Self.body(of: "private func scheduleRecalculation(reload: Bool, desdeLaEntrada: Bool = false)", in: code))
        #expect(schedule.contains("guard await performCalculationInSteps() else { return } calculationInFlight = false"))
        let aparicion = try #require(Self.body(of: "private func calculateOnAppear(reload: Bool = false)", in: code))
        #expect(aparicion.contains("guard await performCalculationInSteps() else { return } calculationInFlight = false"))
        let aparecer = try #require(Self.body(of: "private func appearAfterSetContext(isNewContext: Bool)", in: code))
        #expect(aparecer.contains("calculateOnAppear()"))
    }

    @Test("El héroe calcula una vuelta después cuando cambian sus entradas, y al montarse en el acto")
    func heroe_diferido() throws {
        let code = try Self.code("Yala/App/Views/Statistics/StatsHeroView.swift")
        #expect(code.contains("if old == inputs { recalculateMoney(inputs) } else { recalculateMoneyAfterThisUpdate() }"))
        let diferido = try #require(Self.body(of: "private func recalculateMoneyAfterThisUpdate()", in: code))
        #expect(diferido.contains("guard request == moneyRequest else { return }"), "solo la última petición calcula")
        #expect(diferido.contains("recalculateMoney(moneyInputs)"), "calcula con las entradas de ese momento")
    }
}
