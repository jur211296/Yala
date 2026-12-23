//
//  LoteChicoConciliacionBandejaTests.swift
//  YalaTests
//
//  Card YAL-732: el aviso de signos al revés, el nombre de las transferencias que llegan sin él, el motivo cuando una
//  página se queda sin tiempo en «Empieza con tu último mes», el gesto final al conciliar y los textos en los 16 idiomas.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

// MARK: - Signos al revés

@Suite
struct ConciliadorSignosTarjetaTests {

    @Test
    func tarjetaConCasiTodoIngreso_avisa() {
        #expect(ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: [[10, 20, 30, 40, 50]]))
        #expect(ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: [[10, 20, 30, 40, 50, -60]]))
    }

    /// En una cuenta de ahorros un mes de ingresos es normal.
    @Test
    func otraCuenta_nuncaAvisa() {
        #expect(!ConciliadorSignosTarjeta.avisa(esTarjeta: false, paginas: [[10, 20, 30, 40, 50]]))
    }

    /// El umbral es «más del 80 %»: justo en el 80 no avisa.
    @Test
    func enElUmbral_noAvisa() {
        #expect(!ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: [[10, 20, 30, 40, -50]]))
    }

    /// Un pago y una devolución no son una página al revés.
    @Test
    func conPocosMovimientos_noAvisa() {
        #expect(!ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: [[500, 20, 30, 40]]))
        #expect(!ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: []))
    }

    @Test
    func tarjetaNormal_noAvisa() {
        #expect(!ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: [[-10, -20, 500, -40, -50], [-5, -6, -7, -8, 9]]))
    }

    /// El error es de página: con las otras bien, el total no llega al umbral y se avisa igual.
    @Test
    func unaSolaPaginaAlReves_avisa() {
        #expect(ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: [[-1, -2, -3, -4, -5, -6], [10, 20, 30, 40, 50]]))
    }
}

// MARK: - Transferencias sin nombre

@Suite
@MainActor
struct TransferenciaSinNombreTests {

    private func borrador(_ transaction: VisionTransaction, imageType: String = "list") throws -> InboxDraft {
        let contenedor = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let respuesta = VisionResponse(imageType: imageType, transactions: [transaction],
                                       confidence: VisionConfidence(overall: 0.9, imageType: 0.9))
        return try #require(VisionDraftFactory.makeDrafts(from: respuesta, rawText: nil,
                                                          context: ModelContext(contenedor)).first)
    }

    private func movimiento(comercio: String? = nil, nota: String? = nil, pago: String? = nil,
                            tipo: String? = nil) -> VisionTransaction {
        VisionTransaction(amount: -98.99, date: "2026-11-03", merchant: comercio, note: nota, currency: "PEN",
                          payment: pago, merchantKind: tipo)
    }

    @Test
    func enUnaLista_sinComercioNiNota_esTransferencia() throws {
        let nombre = LoteChicoConciliacionBandejaTexto.transferencia
        #expect(try borrador(movimiento()).note == nombre)
        #expect(try borrador(movimiento(comercio: "", nota: "  ")).note == nombre)
    }

    @Test
    func conNombre_noSePisa() throws {
        #expect(try borrador(movimiento(comercio: "R. Ejemplo")).note == "R. Ejemplo")
        #expect(try borrador(movimiento(nota: "Alquiler", pago: "Transferencia")).note == "Alquiler")
    }

    /// Si la lectura sabe qué es (una comisión), no es una transferencia; un recibo sin nombre legible, tampoco.
    @Test
    func loQueNoLoParece_sigueVacio() throws {
        #expect(try borrador(movimiento(tipo: "bank_fee")).note == "")
        #expect(try borrador(movimiento(), imageType: "receipt").note == "")
    }

    @Test
    func enUnaFoto_siElMedioDePagoLoDice() throws {
        #expect(try borrador(movimiento(pago: "Transferencia"), imageType: "single").note
            == LoteChicoConciliacionBandejaTexto.transferencia)
    }

    /// El conciliador pone su propio nombre encima del de la fábrica: vacío, no lo borra.
    @Test
    func alConciliar_laFilaSaleConNombre() async throws {
        let contenedor = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = ModelContext(contenedor)
        let cuenta = Account(name: "PRUEBA", currencyCode: "PEN", colorHex: "#5457E8", iconName: "building.columns",
                             type: AccountType.checking.rawValue)
        context.insert(cuenta)
        let sinNombre = movimiento()
        let respuesta = VisionResponse(imageType: "list", transactions: [sinNombre],
                                       confidence: VisionConfidence(overall: 0.9, imageType: 0.9))
        let dia = try #require(ConciliadorModelo.fecha(sinNombre.date, calendar: .current))
        let mes = try #require(Calendar.current.dateInterval(of: .month, for: dia))
        let modelo = ConciliadorModelo(cuenta: cuenta, mes: mes, acceso: .libre, lectura: { _, _ in respuesta })
        guard case .abierto = modelo.abrirPDF(ConciliadorSemillaUITest.pdf()) else {
            Issue.record("El PDF inventado no se abrió")
            return
        }
        await modelo.leer(context: context)
        let fila = try #require(modelo.resultado?.faltan.first)
        #expect(modelo.borrador(fila)?.note == LoteChicoConciliacionBandejaTexto.transferencia)
    }
}

// MARK: - «Empieza con tu último mes» sin tiempo

@Suite
@MainActor
struct UltimoMesSinTiempoTests {

    private func leer(_ perfil: Importar24SemillaUITest.Perfil) async -> EstadoDeCuentaLector {
        let lector = EstadoDeCuentaLector(leer: { _, numero in
            try Importar24SemillaUITest.respuesta(pagina: numero, perfil: perfil)
        })
        _ = lector.abrir(Importar24SemillaUITest.pdf(conClave: false), clave: nil)
        await lector.leer()
        return lector
    }

    @Test
    func unaPaginaSinTiempo_diceQueTardo() async throws {
        let lector = await leer(.tiempo)
        guard case .parcial(_, _, let fallidas) = lector.desenlace else {
            Issue.record("Se esperaba una lectura parcial")
            return
        }
        let linea = L10n.Importar24.failedLine(fallidas, timedOut: lector.paginasPorTiempo)
        #expect(linea == L10n.Importar24.pagesTimedOut([3]))
        #expect(linea != L10n.Importar24.pagesFailed([3]))
    }

    @Test
    func unaPaginaIlegible_sigueDiciendoQueNoSeLee() async throws {
        let lector = await leer(.parcial)
        #expect(L10n.Importar24.failedLine([3], timedOut: lector.paginasPorTiempo) == L10n.Importar24.pagesFailed([3]))
    }

    @Test
    func ningunaATiempo_diceQueTardaron() async throws {
        let lector = await leer(.tiempoTodas)
        #expect(lector.desenlace == .fallo(.generic))
        #expect(L10n.Importar24.timedOutNote(.generic, timedOut: lector.paginasPorTiempo)
            == L10n.Importar24.pagesTimedOut([1, 2, 3]))
        #expect(L10n.Importar24.timedOutNote(.generic, timedOut: []) == nil)
        #expect(L10n.Importar24.timedOutNote(.noConnection, timedOut: [1]) == nil)
    }
}

// MARK: - El gesto final al conciliar

@Suite
@MainActor
struct GestoFinalAlConciliarTests {

    @MainActor
    private final class Reloj {
        let inicio = ContinuousClock.now
        var pasado: Duration = .zero
    }

    private func pasado(reducirMovimiento: Bool, aLaVista: Bool = true,
                        desenlace: Importar24Logica.Desenlace = .completo(registros: 24)) async -> Duration {
        let reloj = Reloj()
        let espera = ConciliadorEspera(ahora: { reloj.inicio.advanced(by: reloj.pasado) }, dormir: { reloj.pasado += $0 })
        let id = UUID()
        if aLaVista { espera.entra(id, reducirMovimiento: reducirMovimiento) }
        await espera.pasos(de: id, desenlace: desenlace).gestoFinal()
        return reloj.pasado
    }

    @Test
    func seVe08() async {
        #expect(await pasado(reducirMovimiento: false) == ConciliadorEspera.minimoPorPaso)
    }

    @Test
    func conReducirMovimiento_sinDemora() async {
        #expect(await pasado(reducirMovimiento: true) == .zero)
    }

    @Test
    func sinLaGotaOConError_sinDemora() async {
        #expect(await pasado(reducirMovimiento: false, aLaVista: false) == .zero)
        #expect(await pasado(reducirMovimiento: false, desenlace: .nada) == .zero)
    }
}

// MARK: - Textos y cableado

@Suite
struct LoteChicoConciliacionBandejaCableadoTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func tabla(_ nombre: String, _ idioma: String) throws -> [String: String] {
        let datos = try Data(contentsOf: raiz.appendingPathComponent("Yala/Resources/\(idioma).lproj/\(nombre).strings"))
        return try #require(try PropertyListSerialization.propertyList(from: datos, format: nil) as? [String: String])
    }

    private static func idiomas() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: raiz.appendingPathComponent("Yala/Resources").path)
            .filter { $0.hasSuffix(".lproj") }.map { String($0.dropLast(6)) }
    }

    @Test
    func laTablaNueva_estaEnLos16Idiomas() throws {
        let idiomas = try Self.idiomas()
        #expect(idiomas.count == 16)
        let claves = Set(try Self.tabla("LoteChicoConciliacionBandeja", "es-419").keys)
        #expect(claves.count == 3)
        for idioma in idiomas {
            let tabla = try Self.tabla("LoteChicoConciliacionBandeja", idioma)
            #expect(Set(tabla.keys) == claves, "\(idioma)")
            #expect(tabla.values.allSatisfy { !$0.isEmpty }, "\(idioma)")
        }
    }

    /// La puerta de la Bandeja nombra a los tres asistentes en todos los idiomas.
    @Test
    func apuntaDesdeTuIA_nombraALosTres() throws {
        for idioma in try Self.idiomas() {
            let texto = try #require(try Self.tabla("ConectaTuIA", idioma)["conectaTuIA.inbox.message"])
            for nombre in ["Claude", "ChatGPT", "Grok"] { #expect(texto.contains(nombre), "\(idioma): \(texto)") }
        }
        #expect(try Self.tabla("ConectaTuIA", "es-419")["conectaTuIA.inbox.message"]
            == "Dile a Claude, ChatGPT o Grok «apunta 25 de almuerzo» y llega aquí.")
    }

    /// El aviso va en las dos pantallas desde las que se guarda, y el gesto final, justo antes del resultado.
    @Test
    func elAvisoYElGesto_estanConectados() throws {
        func codigo(_ ruta: String) throws -> String {
            try String(contentsOf: Self.raiz.appendingPathComponent(ruta), encoding: .utf8)
        }
        for vista in ["ConciliadorResultadoView", "ConciliadorEstadoView"] {
            #expect(try codigo("Yala/App/Views/Accounts/Conciliador/\(vista).swift")
                .contains("ConciliadorAvisoSignos(modelo: modelo)"), "\(vista)")
        }
        #expect(try codigo("Yala/App/Logic/Conciliador/ConciliadorModelo.swift")
            .contains("await espera.gestoFinal()\n        fase = .resultado"))
    }
}
