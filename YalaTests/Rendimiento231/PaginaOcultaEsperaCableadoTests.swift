//
//  PaginaOcultaEsperaCableadoTests.swift
//  YalaTests
//
//  El cableado de `PaginaOcultaEspera` en las tres páginas más caras, leído del código (tirones de 2.3.1). Reportes ya
//  esperaba desde el 20-nov; el Panel, Estadísticas y Registros recalculaban ocultos en cada `dataVersion` y cada filtro.
//  Si alguien quita la puerta de una, este caso cae; y si la aparición deja de pasar `desdeLaEntrada: true`, la página
//  apunta el trabajo y nadie lo hace.
//

import Foundation
import Testing

@Suite("Tirones 2.3.1 · la página oculta espera · cableado (source-scan)")
struct PaginaOcultaEsperaCableadoTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static func code(_ path: String) throws -> String {
        let text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        return text.split(separator: "\n")
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") || trimmed.hasPrefix("///") { return "" }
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

    @Test("Estadísticas: la puerta va antes de la tarea, y la entrada pasa desdeLaEntrada")
    func estadisticas() throws {
        let code = try Self.code("Yala/App/Views/Statistics/DetailContainerView.swift")
        let schedule = try #require(Self.body(of: "private func scheduleRecalculation(reload: Bool, desdeLaEntrada: Bool = false)", in: code))
        let puerta = try #require(schedule.range(of: "PaginaOcultaEspera.decidir(paginaVisible: isRootPageShown, desdeLaEntrada: desdeLaEntrada) == .calcularAhora"))
        let tarea = try #require(schedule.range(of: "recalculateTask = Task"))
        #expect(puerta.lowerBound < tarea.lowerBound)
        let marca = try #require(schedule.range(of: "calculationInFlight = true"))
        #expect(marca.lowerBound < puerta.lowerBound, "lo apuntado tiene que quedar marcado antes de salir")
        let entrada = try #require(Self.body(of: "private func requestCalculationOnEntry()", in: code))
        #expect(entrada.contains("scheduleRecalculation(reload: reload, desdeLaEntrada: true)"))
    }

    @Test("Registros: la puerta va antes de la tarea, y la aparición recarga lo apuntado")
    func registros() throws {
        let code = try Self.code("Yala/App/Views/Records/RecordsStandaloneView.swift")
        let schedule = try #require(Self.body(of: "private func scheduleRecalculation(reload: Bool, desdeLaEntrada: Bool = false)", in: code))
        let puerta = try #require(schedule.range(of: "PaginaOcultaEspera.decidir(paginaVisible: isRootPageShown, desdeLaEntrada: desdeLaEntrada) == .calcularAhora"))
        let tarea = try #require(schedule.range(of: "recalculateTask = Task"))
        #expect(puerta.lowerBound < tarea.lowerBound)
        let aparicion = try #require(Self.body(of: "private func appearAfterSetContext(isNewContext: Bool)", in: code))
        #expect(aparicion.contains("if reload == true || pendingReload { reloadAndRecalculate(desdeLaEntrada: true) }"))
        let vuelta = try #require(Self.body(of: "private func reloadIfChangedWhileAway()", in: code))
        #expect(vuelta.contains("reloadAndRecalculate(desdeLaEntrada: true)"))
    }

    @Test("Panel: la puerta va antes de la espera, y la vista dice cuándo se ve")
    func panel() throws {
        let viewModel = try Self.code("Yala/App/ViewModels/PanelViewModel.swift")
        let schedule = try #require(Self.body(of: "private func scheduleRecalculation(reload: Bool)", in: viewModel))
        let puerta = try #require(schedule.range(of: "PaginaOcultaEspera.decidir(paginaVisible: isPageShown) == .calcularAhora"))
        let tarea = try #require(schedule.range(of: "recalculateTask = Task"))
        #expect(puerta.lowerBound < tarea.lowerBound)
        #expect(schedule.contains("else { return apuntarOculto(reload) }"), "oculto, lo pedido se apunta para la vuelta")
        let apunta = try #require(Self.body(of: "private func apuntarOculto(_ reload: Bool)", in: viewModel))
        #expect(apunta.contains("hasInterruptedWork = true") && apunta.contains("if reload { pendingReload = true }"))

        let vista = try Self.code("Yala/App/Views/Panel/PanelView.swift")
        let aparece = try #require(Self.body(of: ".onAppear { LoadTimeMarks.begin(.panel)", in: vista))
        let visible = try #require(aparece.range(of: "viewModel.setPageShown(true)"))
        let recarga = try #require(aparece.range(of: "viewModel.reloadOnAppearIfStale()"))
        #expect(visible.lowerBound < recarga.lowerBound, "la vuelta tiene que poder calcular")
        let desaparece = try #require(Self.body(of: ".onDisappear { viewModel.setPageShown(false)", in: vista))
        #expect(desaparece.contains("viewModel.setPageShown(false)"))
    }
}
