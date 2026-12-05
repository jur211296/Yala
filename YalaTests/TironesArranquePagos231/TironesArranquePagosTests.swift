//
//  TironesArranquePagosTests.swift
//  YalaTests / TironesArranquePagos231
//
//  Tirones 2.3.1 · 5 (5-dic-2026). Tres arreglos de tirones en el hilo principal:
//  (1) las marcas de suscripciones se normalizan una vez y no por cada cobro — mismo resultado que antes, nombre a nombre;
//  (2) la foto de los widgets y Spotlight del arranque esperan a que el Panel enseñe sus cifras, con techo;
//  (3) las dos tarjetas de arriba de Pagos planificados detectan después de pintar, no en su `onAppear`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - 1. Marcas: el índice da lo mismo que la búsqueda de antes

@Suite("Tirones 5 · las marcas se buscan con el índice y dan lo mismo")
@MainActor
struct MarcasIndiceParidadTests {

    /// `SubscriptionBrandCatalog.match` tal como era antes del índice: normaliza cada alias en cada llamada.
    private static func matchDeAntes(_ name: String) -> SubscriptionBrand? {
        let n = SubscriptionBrandCatalog.normalize(name)
        guard !n.isEmpty else { return nil }
        var best: (brand: SubscriptionBrand, length: Int)?
        for brand in SubscriptionBrandCatalog.all {
            for candidate in [brand.name] + brand.aliases {
                let c = SubscriptionBrandCatalog.normalize(candidate)
                guard !c.isEmpty else { continue }
                if n == c || n.hasPrefix(c + " ") {
                    if best.map({ c.count > $0.length }) ?? true { best = (brand, c.count) }
                }
            }
        }
        return best?.brand
    }

    /// `RecurringPaymentDetector.brand(forChargeName:)` tal como era antes del índice.
    private static func marcaDeCobroDeAntes(_ name: String) -> SubscriptionBrand? {
        guard let brand = matchDeAntes(name) else { return nil }
        let normalized = RecurringPaymentDetector.merchantName(name)
        for candidate in [brand.name] + brand.aliases {
            let alias = RecurringPaymentDetector.merchantName(candidate)
            guard !alias.isEmpty else { continue }
            if normalized == alias { return brand }
            guard normalized.hasPrefix(alias + " ") else { continue }
            let rest = normalized.dropFirst(alias.count + 1).split(separator: " ").map(String.init)
            if rest.allSatisfy({ RecurringPaymentDetector.brandTrailingNoise.contains($0) }) { return brand }
        }
        return nil
    }

    /// Todos los nombres y alias del catálogo, con variaciones que tocan cada rama: mayúsculas y tildes, sufijos de
    /// plan, referencias numéricas, una palabra pegada que no es sufijo y nombres que no son de ninguna marca.
    private static var nombres: [String] {
        var out: [String] = ["", "   ", "Bodega Don Lucho", "Pago tarjeta 4321", "Uber Eats", "Apple", "Google",
                             "YouTube", "YouTube Music", "youtube premium familiar", "Disney", "DISNEY+ ANUAL",
                             "star+", "amazon", "Prime Video 12345", "spotify premium duo", "netflix.com"]
        for brand in SubscriptionBrandCatalog.all {
            for candidate in [brand.name] + brand.aliases {
                out.append(candidate)
                out.append(candidate.uppercased())
                out.append(candidate + " Premium")
                out.append(candidate + " mensual 0099")
                out.append(candidate + " Lima")
                out.append("Cargo " + candidate)
                out.append(candidate + "x")
            }
        }
        return out
    }

    @Test("match: la misma marca que antes para cada nombre")
    func matchParidad() {
        let nombres = Self.nombres
        #expect(nombres.count > 300, "el barrido tiene que cubrir todo el catálogo")
        for nombre in nombres {
            #expect(SubscriptionBrandCatalog.match(name: nombre)?.id == Self.matchDeAntes(nombre)?.id, "\(nombre)")
        }
    }

    @Test("brand(forChargeName:): la misma marca que antes para cada nombre")
    func marcaDeCobroParidad() {
        var conMarca = 0
        for nombre in Self.nombres {
            let ahora = RecurringPaymentDetector.brand(forChargeName: nombre)?.id
            #expect(ahora == Self.marcaDeCobroDeAntes(nombre)?.id, "\(nombre)")
            if ahora != nil { conMarca += 1 }
        }
        // Control: si todos dieran nil, la paridad no probaría nada.
        #expect(conMarca > 100)
    }

    @Test("El índice trae cada nombre y alias no vacío, en el orden del catálogo")
    func indiceCompleto() {
        let esperado = SubscriptionBrandCatalog.all.flatMap { brand in
            ([brand.name] + brand.aliases).map(SubscriptionBrandCatalog.normalize).filter { !$0.isEmpty }
                .map { "\(brand.id)|\($0)" }
        }
        #expect(SubscriptionBrandCatalog.matchKeys.map { "\($0.brand.id)|\($0.key)" } == esperado)
    }
}

// MARK: - 2. La foto del arranque espera al Panel

@Suite("Tirones 5 · la foto de widgets y Spotlight esperan a que el Panel enseñe sus cifras", .serialized)
@MainActor
struct PanelConCifrasTests {

    @Test("Cerrada: quien espera no sigue hasta que el Panel marca")
    func marcarAbre() async {
        PanelConCifras.reiniciarParaTests(abierto: false, techo: .seconds(60))
        defer { PanelConCifras.reiniciarParaTests(abierto: true) }
        var siguio = false
        let tarea = Task { @MainActor in
            await PanelConCifras.esperar()
            siguio = true
        }
        for _ in 0..<20 where PanelConCifras.esperandoParaTests == 0 { await Task.yield() }
        #expect(PanelConCifras.esperandoParaTests == 1)
        #expect(!siguio)
        PanelConCifras.marcar()
        await tarea.value
        #expect(siguio)
        #expect(PanelConCifras.abierto)
    }

    @Test("Sin Panel que marque, el techo abre igual")
    func techoAbre() async {
        PanelConCifras.reiniciarParaTests(abierto: false, techo: .milliseconds(100))
        defer { PanelConCifras.reiniciarParaTests(abierto: true) }
        let inicio = ContinuousClock.now
        await PanelConCifras.esperar()
        #expect(PanelConCifras.abierto)
        #expect(ContinuousClock.now - inicio >= .milliseconds(90))
    }

    @Test("Abierta, una petición posterior no espera nada")
    func abiertaNoEspera() async {
        PanelConCifras.reiniciarParaTests(abierto: false, techo: .seconds(60))
        defer { PanelConCifras.reiniciarParaTests(abierto: true) }
        PanelConCifras.marcar()
        let inicio = ContinuousClock.now
        await PanelConCifras.esperar()
        #expect(ContinuousClock.now - inicio < .milliseconds(50))
        #expect(PanelConCifras.esperandoParaTests == 0)
    }

    @Test("Varios esperando: el mismo marcar los suelta a todos")
    func variosEsperando() async {
        PanelConCifras.reiniciarParaTests(abierto: false, techo: .seconds(60))
        defer { PanelConCifras.reiniciarParaTests(abierto: true) }
        let a = Task { @MainActor in await PanelConCifras.esperar() }
        let b = Task { @MainActor in await PanelConCifras.esperar() }
        for _ in 0..<20 where PanelConCifras.esperandoParaTests < 2 { await Task.yield() }
        #expect(PanelConCifras.esperandoParaTests == 2)
        PanelConCifras.marcar()
        await a.value
        await b.value
        #expect(PanelConCifras.esperandoParaTests == 0)
    }
}

// MARK: - 3. Pagos planificados detecta después de pintar

@Suite("Tirones 5 · Pagos planificados detecta después de pintar", .serialized)
@MainActor
struct RefrescoTrasPintarTests {

    @Test("Pedir no corre el trabajo en el acto; corre después")
    func noCorreEnElActo() async throws {
        let context = try makeTestContext()
        let refresco = RefrescoTrasPintar()
        var corridas = 0
        refresco.pedir(context: context) { _ in corridas += 1 }
        #expect(corridas == 0, "el onAppear no puede detectar antes de pintar")
        #expect(refresco.estaPendiente)
        try await Task.sleep(for: RefrescoTrasPintar.espera * 4)
        #expect(corridas == 1)
        #expect(!refresco.estaPendiente)
    }

    @Test("Dos peticiones seguidas dan un solo trabajo")
    func dosPeticionesUnTrabajo() async throws {
        let context = try makeTestContext()
        let refresco = RefrescoTrasPintar()
        var corridas = 0
        refresco.pedir(context: context) { _ in corridas += 1 }
        refresco.pedir(context: context) { _ in corridas += 1 }
        try await Task.sleep(for: RefrescoTrasPintar.espera * 4)
        #expect(corridas == 1)
        // Control: tras correr, otra petición sí trabaja.
        refresco.pedir(context: context) { _ in corridas += 1 }
        try await Task.sleep(for: RefrescoTrasPintar.espera * 4)
        #expect(corridas == 2)
    }
}

// MARK: - 4. El cableado que la lógica no ve

@Suite("Tirones 5 · cableado (source-scan)")
struct TironesArranquePagosCableadoTests {

    private static func repoFile(_ path: String, file: StaticString = #filePath) throws -> String {
        let root = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    /// Sin comentarios y con los espacios colapsados.
    private static func codeOnly(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
    }

    /// El cuerpo entre la primera llave después de `marker` y su pareja.
    private static func block(after marker: String, in code: String) -> String {
        guard let range = code.range(of: marker), let open = code[range.upperBound...].firstIndex(of: "{") else {
            return ""
        }
        var depth = 0
        var index = open
        while index < code.endIndex {
            if code[index] == "{" { depth += 1 }
            if code[index] == "}" { depth -= 1; if depth == 0 { return String(code[open...index]) } }
            index = code.index(after: index)
        }
        return ""
    }

    @Test("La foto de los widgets espera al Panel después de su retardo y antes de los tramos")
    func widgetsEsperan() throws {
        let code = Self.codeOnly(try Self.repoFile("Yala/Services/WidgetDataCache.swift"))
        let body = Self.block(after: "pendingRebuild = Task", in: code)
        let sleep = try #require(body.range(of: "Task.sleep(for: rebuildDelay)"))
        let wait = try #require(body.range(of: "await PanelConCifras.esperar()"))
        let stages = try #require(body.range(of: "rebuildPendingInStages()"))
        #expect(sleep.upperBound <= wait.lowerBound && wait.upperBound <= stages.lowerBound)
        // Al irse a segundo plano la foto se hace en el acto: ahí no se espera al Panel.
        let flush = Self.block(after: "static func flushPendingUpdate()", in: code)
        #expect(flush.contains("rebuildPendingInStages()"))
        #expect(!flush.contains("PanelConCifras"))
    }

    @Test("Spotlight espera al Panel antes de reconciliar")
    func spotlightEspera() throws {
        let code = Self.codeOnly(try Self.repoFile("Yala/Services/Spotlight/SpotlightIndexService.swift"))
        let body = Self.block(after: "func scheduleReconcile", in: code)
        let wait = try #require(body.range(of: "await PanelConCifras.esperar()"))
        let guardGen = try #require(body.range(of: "requestedGeneration == generation"))
        #expect(wait.upperBound <= guardGen.lowerBound)
    }

    @Test("El Panel marca al terminar su cálculo")
    func panelMarca() throws {
        let code = Self.codeOnly(try Self.repoFile("Yala/App/ViewModels/PanelViewModel.swift"))
        #expect(code.components(separatedBy: "PanelConCifras.marcar()").count - 1 == 1)
    }

    @Test("Las dos tarjetas de Pagos planificados no detectan en su onAppear: piden el refresco tras pintar")
    func pagosTrasPintar() throws {
        for path in ["Yala/App/Views/Planning/PagosRecurrentes/RecurringChangesCards.swift",
                     "Yala/App/Views/Planning/PagosRecurrentes/RecurringProposalsBanner.swift"] {
            let code = Self.codeOnly(try Self.repoFile(path))
            let body = Self.block(after: "func refreshIfNeeded(context: ModelContext, isEnabled: Bool)", in: code)
            #expect(body.contains("afterPaint.pedir(context: context)"), "\(path)")
            #expect(!body.contains("refresh(context: context"), "\(path): detecta en el acto")
        }
    }
}
