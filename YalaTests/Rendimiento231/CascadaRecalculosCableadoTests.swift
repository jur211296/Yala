//
//  CascadaRecalculosCableadoTests.swift
//  YalaTests
//
//  Tirones de 2.3.1 · encargo 1 (5-dic-2026): el cableado, leído del código. Las seis páginas de la barra están montadas
//  desde el arranque y cada `dataVersion` las recalculaba todas; el Panel, Estadísticas y Registros ya esperaban
//  (`PaginaOcultaEsperaCableadoTests`). Aquí, las otras: Grupos, el detalle de grupo, el detalle de persona de
//  Compartido, Presupuestos y Pagos planificados; y los dos sitios que marcaban «cambio remoto pendiente» sin que cambiara
//  nada visible (el observador de `AppBootstrapper` y el pull de Grupos). La Bandeja no lleva puerta porque solo existe
//  mientras se ve: es una hoja del Panel; si un día se monta como página, el último caso cae.
//

import Foundation
import Testing

@Suite("Tirones 2.3.1 · cascada de recálculos · cableado (source-scan)")
struct CascadaRecalculosCableadoTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// El fichero sin comentarios, con las líneas recortadas y unidas por un espacio.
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

    /// El bloque que empieza con `signature`, hasta su llave de cierre.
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

    private static let puerta = "guard PaginaOcultaEspera.decidir(paginaVisible: isRootPageShown) == .calcularAhora else { return }"

    // MARK: - Las dos fuentes de «pendiente»

    @Test("AppBootstrapper: la contabilidad de la nube se descarta antes de marcar nada")
    func observadorDelAviso() throws {
        let code = try Self.code("Yala/App/AppBootstrapper.swift")
        let observador = try #require(Self.body(of: "private func observeRemoteStoreChanges()", in: code))
        let filtro = try #require(observador.range(of: "{ aviso in guard AvisoCambioRemoto.cuentaParaLaApp(aviso) else { return }"))
        let marca = try #require(observador.range(of: "markRemoteChangePending()"))
        #expect(filtro.lowerBound < marca.lowerBound)
    }

    @Test("Grupos: la página marca pendiente solo si cambió algo, y después de saberlo")
    func pullDeGrupos() throws {
        let code = try Self.code("Yala/Services/CloudSync/Groups/GroupsSyncClient.swift")
        let apply = try #require(Self.body(
            of: "func applyPulledPage(_ page: GroupPulledPage, cursor: GroupSyncCursor, context: ModelContext) -> Bool",
            in: code))
        let calculo = try #require(apply.range(of: "lastAppliedPageChangedData = echo.changedData"))
        let despuente = try #require(apply.range(of: "settlementIDs: unbridgeSettlementIDs) { lastAppliedPageChangedData = true }"))
        let marca = try #require(apply.range(of: "if lastAppliedPageChangedData { SessionState.shared.markRemoteChangePending() }"))
        #expect(calculo.lowerBound < marca.lowerBound)
        #expect(despuente.lowerBound < marca.lowerBound, "el des-puenteo también cambia lo que se ve: la marca va detrás")
        #expect(apply.components(separatedBy: "markRemoteChangePending()").count == 2, "una sola marca, la condicionada")
    }

    // MARK: - Páginas que cargan siempre al aparecer: basta con callar el observador

    @Test("Grupos (lista): oculta no recarga con dataVersion, y su aparición carga siempre")
    func gruposLista() throws {
        let code = try Self.code("Yala/App/Views/Groups/GroupsContainerView.swift")
        let observador = try #require(Self.body(of: ".onChange(of: sessionState.dataVersion) {", in: code))
        let puerta = try #require(observador.range(of: Self.puerta))
        let recarga = try #require(observador.range(of: "viewModel.reloadAndRecalculate()"))
        #expect(puerta.lowerBound < recarga.lowerBound)
        let aparece = try #require(Self.body(of: ".onAppear { #if DEBUG", in: code))
        #expect(aparece.contains("viewModel.setContext(modelContext)"), "sin la carga de la aparición, lo callado se perdería")
    }

    @Test("Detalle de grupo: cerrar un grupo borrado va antes de la puerta; la recarga, después")
    func detalleDeGrupo() throws {
        let code = try Self.code("Yala/App/Views/Groups/GroupDetailView.swift")
        let observador = try #require(Self.body(of: ".onChange(of: sessionState.dataVersion) {", in: code))
        let cierre = try #require(observador.range(of: "close()"))
        let puerta = try #require(observador.range(of: Self.puerta))
        let recarga = try #require(observador.range(of: "viewModel.reloadAndRecalculate()"))
        #expect(cierre.lowerBound < puerta.lowerBound, "un grupo borrado se cierra aunque la pestaña esté oculta")
        #expect(puerta.lowerBound < recarga.lowerBound)
        let aparece = try #require(Self.body(of: ".onAppear { wasArchivedOnAppear", in: code))
        #expect(aparece.contains("viewModel.setContext(modelContext)"))
    }

    @Test("Compartido (detalle de persona): la puerta va en su ciclo de vida, con la visibilidad de la vista")
    func compartido() throws {
        let code = try Self.code("Yala/App/Views/Compartido/CompartidoPersonDetailView.swift")
        #expect(code.contains("dataVersion: sessionState.dataVersion, paginaVisible: isRootPageShown))"))
        let ciclo = try #require(Self.body(of: "private struct CompartidoPersonLifecycle: ViewModifier {", in: code))
        #expect(ciclo.contains(".onChange(of: dataVersion) { reloadIfShown() }"))
        let recarga = try #require(Self.body(of: "private func reloadIfShown()", in: ciclo))
        let puerta = try #require(recarga.range(of:
            "guard PaginaOcultaEspera.decidir(paginaVisible: paginaVisible) == .calcularAhora else { return }"))
        let llamada = try #require(recarga.range(of: "model.reloadAndRecalculate()"))
        #expect(puerta.lowerBound < llamada.lowerBound)
        let inicio = try #require(Self.body(of: "private func start()", in: ciclo))
        #expect(inicio.contains("model.setContext(modelContext)"))
    }

    // MARK: - Planificación: apunta oculta y recarga al volver

    @Test("El modificador común: oculta apunta, a la vista recarga, y volver a la vista recoge lo apuntado una vez")
    func modificadorComun() throws {
        let code = try Self.code("Yala/App/Logic/Rendimiento231/RecargaApuntadaAlVolver.swift")
        let cuerpo = try #require(Self.body(of: "func body(content: Content) -> some View", in: code))
        #expect(cuerpo.contains(".onChange(of: dataVersion) { alLlegarDatos() }"))
        #expect(cuerpo.contains(".onChange(of: paginaVisible) { _, visible in alVolverALaVista(visible) }"))
        let llegar = try #require(Self.body(of: "private func alLlegarDatos()", in: code))
        let puerta = try #require(llegar.range(of:
            "guard PaginaOcultaEspera.decidir(paginaVisible: paginaVisible) == .calcularAhora else { recargaApuntada = true return }"))
        let recarga = try #require(llegar.range(of: "recargar()"))
        #expect(puerta.lowerBound < recarga.lowerBound)
        let volver = try #require(Self.body(of: "private func alVolverALaVista(_ visible: Bool)", in: code))
        #expect(volver.contains("guard visible, recargaApuntada else { return } recargaApuntada = false recargar()"))
    }

    @Test("Presupuestos y Pagos: usan el modificador, y la aparición recarga lo apuntado ANTES de calcular",
          arguments: [
            // Presupuestos: desde los tirones 2.3.1 · 8 la primera aparición lee y calcula un cuadro después
            // (`primeraCargaTrasPintar`), con el mismo orden; las siguientes, en el `onAppear`.
            ("Yala/App/Views/Planning/BudgetsListView.swift", "viewModel.refreshBudgetData(", "viewModel.loadData()",
             [".onAppear { guard viewModel.hasLoadedOnce else {", "private func primeraCargaTrasPintar()"]),
            ("Yala/App/Views/Planning/ScheduledPaymentsView.swift", "viewModel.calculatePaymentData(", "viewModel.loadPayments()",
             [".onAppear { viewModel.setContext(modelContext)"]),
          ])
    func planificacion(fichero: String, calculo: String, recargaSincrona: String, apariciones: [String]) throws {
        let code = try Self.code(fichero)
        #expect(code.contains(
            ".modifier(RecargaApuntadaAlVolver( dataVersion: sessionState.dataVersion, paginaVisible: isRootPageShown, recargaApuntada: $recargaApuntada, recargar: refreshData))"))
        #expect(!code.contains(".onChange(of: sessionState.dataVersion)"), "un observador suelto volvería a recalcular oculto")
        for apertura in apariciones {
            let aparece = try #require(Self.body(of: apertura, in: code), "\(apertura)")
            let recoge = try #require(aparece.range(of: "cargarLoApuntado()"), "\(apertura)")
            let calcula = try #require(aparece.range(of: calculo), "\(apertura)")
            #expect(recoge.lowerBound < calcula.lowerBound, "calcular antes de recargar enseñaría lo de antes")
        }
        let cargar = try #require(Self.body(of: "private func cargarLoApuntado()", in: code))
        #expect(cargar.contains("guard recargaApuntada else { return } recargaApuntada = false \(recargaSincrona)"))
    }

    // MARK: - La Bandeja

    @Test("La Bandeja solo se monta como hoja del Panel: no puede estar montada y oculta")
    func bandejaSoloComoHoja() throws {
        let yala = Self.root.appendingPathComponent("Yala")
        var montajes: [String] = []
        let enumerator = try #require(FileManager.default.enumerator(at: yala, includingPropertiesForKeys: nil))
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            let relative = String(file.path.dropFirst(Self.root.path.count + 1))
            let code = try Self.code(relative)
            if code.contains("InboxView(onNavigateToRecords:") { montajes.append(relative) }
        }
        #expect(montajes == ["Yala/App/Views/Panel/PanelSheetsModifier.swift"], "la Bandeja se monta en: \(montajes)")
        let panel = try Self.code("Yala/App/Views/Panel/PanelSheetsModifier.swift")
        // Entre la hoja de la Bandeja y la presentación siguiente: ahí y en ningún otro sitio.
        let hoja = try #require(panel.range(of: ".sheet(isPresented: $sheets.showInbox"))
        let montaje = try #require(panel.range(of: "InboxView(onNavigateToRecords:"))
        let siguiente = panel.range(of: ".sheet(", range: hoja.upperBound..<panel.endIndex)?.lowerBound ?? panel.endIndex
        #expect(hoja.upperBound <= montaje.lowerBound && montaje.lowerBound < siguiente)
    }
}
