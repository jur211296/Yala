//
//  LecturaEnParaleloTests.swift
//  YalaTests
//
//  Las páginas de un estado de cuenta se leen hasta tres a la vez (YAL-707): el orden, la moneda heredada y el progreso no
//  dependen de cuál termina antes, el cupo agotado o la falta de conexión cortan el resto, y cada fallo dice su motivo y
//  deja su canario. Los estados de cuenta son inventados.
//

import Foundation
import Testing
import UIKit

@testable import Yala

@MainActor
struct LecturaEnParaleloTests {

    /// Lecturas que terminan cuando la prueba lo dice.
    private final class Pista {
        var pedidas: [Int] = []
        var contenidos: [Int: EstadoDeCuentaLector.Contenido] = [:]
        var enMarcha = 0
        var maximoALaVez = 0
        private var esperas: [Int: CheckedContinuation<Void, Never>] = [:]

        func leer(_ contenido: EstadoDeCuentaLector.Contenido, _ numero: Int) async {
            pedidas.append(numero)
            contenidos[numero] = contenido
            enMarcha += 1
            maximoALaVez = max(maximoALaVez, enMarcha)
            await withCheckedContinuation { esperas[numero] = $0 }
            enMarcha -= 1
        }

        func terminar(_ numero: Int) async {
            for _ in 0..<1_000 where esperas[numero] == nil { await Task.yield() }
            esperas.removeValue(forKey: numero)?.resume()
            // Deja que el lector anote la página y pida la siguiente.
            for _ in 0..<50 { await Task.yield() }
        }
    }

    private func respuesta(_ pagina: Int, moneda: String? = nil) -> VisionResponse {
        VisionResponse(
            imageType: "list",
            transactions: [VisionTransaction(amount: -Double(pagina), date: "2026-11-05", merchant: "INVENTADO \(pagina)",
                                             note: nil, currency: moneda)],
            confidence: VisionConfidence(overall: 0.9, imageType: 0.9))
    }

    private func abierto(_ lector: EstadoDeCuentaLector, paginas: Int) {
        let pdf = EstadoDeCuentaInventado.pdf(Array(repeating: .tabla(filas: 5), count: paginas))
        #expect(lector.abrir(pdf) == .abierto(paginas: paginas, fuera: 0))
    }

    // MARK: - En paralelo

    @Test("Terminan fuera de orden y quedan en orden, con la moneda heredada y el progreso siempre hacia delante")
    func fueraDeOrden() async {
        let pista = Pista()
        let lector = EstadoDeCuentaLector(leer: { contenido, numero in
            await pista.leer(contenido, numero)
            return self.respuesta(numero, moneda: numero == 1 ? "PEN" : nil)
        }, isConnected: { true })
        abierto(lector, paginas: 5)
        var progreso: [Int] = []
        let lectura = Task { @MainActor in await lector.leer { progreso.append($0) } }
        for numero in [3, 2, 4, 5, 1] { await pista.terminar(numero) }
        await lectura.value
        #expect(pista.maximoALaVez == 3)
        #expect(pista.pedidas == [1, 2, 3, 4, 5])
        #expect(progreso == [1, 2, 3, 4, 5])
        #expect(lector.respuestas.flatMap(\.transactions).map(\.merchant) == (1...5).map { "INVENTADO \($0)" })
        #expect(lector.respuestas.flatMap(\.transactions).allSatisfy { $0.currency == "PEN" })
        #expect(lector.desenlace == .completo(registros: 5))
    }

    @Test("El cupo agotado o la falta de conexión cortan lo que falta por pedir", arguments: [true, false])
    func corte(conectado: Bool) async {
        var pedidas: [Int] = []
        let lector = EstadoDeCuentaLector(leer: { _, numero in
            pedidas.append(numero)
            throw VisionError.networkError(conectado ? ProxyErrorMapper.trialExhaustedResponse() : URLError(.notConnectedToInternet))
        }, isConnected: { conectado }, avisarFallo: { _ in })
        abierto(lector, paginas: 10)
        await lector.leer()
        #expect(pedidas.count <= 5, "tras el primer fallo solo terminan las que ya iban en camino: \(pedidas)")
        #expect(lector.desenlace == .fallo(conectado ? .trialUsedUp : .noConnection))
        #expect(lector.paginasFallidas == Array(1...10))
    }

    @Test func loYaLeido_noSeVuelveAPedir() async {
        var pedidas: [Int] = []
        var falla = true
        let lector = EstadoDeCuentaLector(leer: { _, numero in
            pedidas.append(numero)
            if numero == 2, falla { throw VisionError.invalidResponse }
            return self.respuesta(numero)
        }, isConnected: { true }, avisarFallo: { _ in })
        abierto(lector, paginas: 3)
        await lector.leer()
        falla = false
        await lector.leer()
        await lector.leer(paginas: [1, 2, 3])
        #expect(pedidas == [1, 2, 3, 2])
        #expect(lector.desenlace == .completo(registros: 3))
    }

    // MARK: - Texto o imagen

    @Test func cadaPagina_llevaSuTextoOSoloSuImagen() async {
        var conTexto: [Int: Bool] = [:]
        let lector = EstadoDeCuentaLector(leer: { contenido, numero in
            conTexto[numero] = contenido.texto != nil
            return self.respuesta(numero)
        }, isConnected: { true })
        let pdf = EstadoDeCuentaInventado.pdf([.tabla(filas: 62), .escaneada(filas: 62)], conClave: true)
        #expect(lector.abrir(pdf) == .pideClave(claveIncorrecta: false))
        #expect(lector.abrir(pdf, clave: EstadoDeCuentaInventado.clave) == .abierto(paginas: 2, fuera: 0))
        await lector.leer()
        #expect(conTexto == [1: true, 2: false])
    }

    // MARK: - El motivo y el canario

    @Test("La espera agotada se distingue de la página que no se lee, y cada una deja su canario")
    func motivos() async {
        var avisos: Set<String> = []
        let lector = EstadoDeCuentaLector(leer: { _, numero in
            switch numero {
            case 1: return self.respuesta(1)
            case 2, 3: throw VisionError.networkError(URLError(.timedOut))
            default: throw VisionError.invalidResponse
            }
        }, isConnected: { true }, avisarFallo: { avisos.insert($0) })
        #expect(lector.abrir(EstadoDeCuentaInventado.pdf([.tabla(filas: 5), .tabla(filas: 5), .escaneada(filas: 5), .tabla(filas: 5)]))
                == .abierto(paginas: 4, fuera: 0))
        await lector.leer()
        #expect(lector.desenlace == .parcial(registros: 1, leidas: [1], fallidas: [2, 3, 4]))
        #expect(lector.paginasPorTiempo == [2, 3])
        #expect(avisos == ["statement-text|timeout", "statement-image|timeout", "statement-text|invalidResponse"])
        #expect(L10n.Importar24.failedReasons([2, 3, 4], timedOut: lector.paginasPorTiempo)
                == [L10n.Importar24.pagesFailed([4]), L10n.Importar24.pagesTimedOut([2, 3])])
        #expect(L10n.Importar24.failedReasons([4], timedOut: []) == [L10n.Importar24.pagesFailed([4])])
    }

    @Test func sinConexion_noSeCuentaComoEspera() async {
        let lector = EstadoDeCuentaLector(leer: { _, _ in throw VisionError.networkError(URLError(.timedOut)) },
                                          isConnected: { false }, avisarFallo: { _ in })
        abierto(lector, paginas: 1)
        await lector.leer()
        #expect(lector.desenlace == .fallo(.noConnection))
        #expect(lector.paginasPorTiempo.isEmpty)
    }

    @Test func releerBien_quitaLaMarcaDeEspera() async {
        var falla = true
        let lector = EstadoDeCuentaLector(leer: { _, numero in
            if falla { throw VisionError.networkError(URLError(.timedOut)) }
            return self.respuesta(numero)
        }, isConnected: { true }, avisarFallo: { _ in })
        abierto(lector, paginas: 2)
        await lector.leer()
        #expect(lector.desenlace == .fallo(.generic))
        #expect(lector.paginasPorTiempo == [1, 2])
        falla = false
        await lector.leer(paginas: lector.paginasFallidas)
        #expect(lector.paginasPorTiempo.isEmpty && lector.paginasFallidas.isEmpty)
    }

    /// La foto conserva su detalle: el canario del estado de cuenta no parte esa serie.
    @Test func elCanarioDeLaFoto_sigueIgual() {
        #expect(ImageEntryFlowLogic.canaryDetail(for: .networkError(URLError(.timedOut))) == "photo|url:-1001")
        let porElPermiso = VisionError.networkError(AppAttestError.network(URLError(.timedOut)))
        #expect(ImageEntryFlowLogic.canaryDetail(for: porElPermiso, path: .statementText) == "statement-text|timeout")
    }

    @Test("El texto de la espera agotada está en los 16 idiomas, con el número de página")
    func textosEnTodosLosIdiomas() throws {
        let raiz = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let recursos = raiz.appending(path: "Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let datos = try Data(contentsOf: recursos.appending(path: "\(idioma)/Importar24.strings"))
            let tabla = try #require(try PropertyListSerialization.propertyList(from: datos, format: nil) as? [String: String])
            for clave in ["importar24.read.timedOut.one", "importar24.read.timedOut.other"] {
                #expect(tabla[clave]?.contains("%@") == true, "\(idioma): \(clave)")
            }
        }
    }
}
