//
//  CuentaRegresivaYTarjetaUnidaTests.swift
//  YalaTests
//
//  Card YAL-650 (auditoría de Live Activities, decisiones 1B y 2A): la tarjeta de Apple Pay y la del correo enseñan «Se
//  va en m:ss» hasta sus 5 minutos, y la de Apple Pay que completó el correo pone su título, la marca «Apple Pay + correo»
//  y solo el botón que abre Yala. Lo que el servidor manda hoy (sin hora de fin ni marca) se ve como siempre.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite
struct CuentaRegresivaYTarjetaUnidaTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func estado(terminado: Bool = false, unida: Bool? = nil) -> TarjetaVivaEstado {
        TarjetaVivaEstado(
            cabecera: "Yala · Apple Pay", icono: "creditcard.fill", tono: .accion, titulo: "Registramos tu gasto",
            cifra: "S/ 55.00", detalle: "Granja Azul", pildoras: [TarjetaVivaPildora(texto: "BCP Crédito")],
            botones: [
                TarjetaVivaBoton(titulo: "Editar", accion: .abrir, principal: false, enlace: "yala://editar",
                                 etiquetaAccesible: "Editar"),
                TarjetaVivaBoton(titulo: "Aprobar en Yala", accion: .abrir, principal: true, enlace: "yala://inbox/mail/x",
                                 etiquetaAccesible: "Aprobar en Yala"),
                TarjetaVivaBoton(titulo: "Guardar", accion: .guardarApplePay, principal: true, enlace: nil,
                                 etiquetaAccesible: "Guardar"),
            ],
            compacto: "55.00", terminado: terminado, enlace: nil, resumenAccesible: "Registramos tu gasto",
            unida: unida)
    }

    // MARK: - Cuenta regresiva

    @Test func laVidaEsLaMismaQueLaDelGestor() {
        #expect(TarjetaVivaCuentaRegresiva.vida == LiveActivities24Logica.vidaSinUsar)
    }

    @Test func elFinEsCincoMinutosDespuesDelPrimerAviso() {
        let inicio = Date(timeIntervalSince1970: 1_000)
        #expect(TarjetaVivaCuentaRegresiva.finDesde(inicio) == 1_300)
    }

    @Test func laTarjetaDeApplePayNaceConSuFin() {
        let antes = Date.now.timeIntervalSince1970
        let fin = TarjetaApplePayAtributos(referencia: "applepay:x").seVaEn
        let despues = Date.now.timeIntervalSince1970
        #expect(fin.map { $0 >= antes + 300 && $0 <= despues + 300 } == true)
    }

    @Test func mientrasEsperaCuentaHastaSuFin() {
        let ahora = Date(timeIntervalSince1970: 1_100)
        let fin = TarjetaVivaCuentaRegresiva.fin(seVaEn: 1_300, estado: estado(), pasada: false, ahora: ahora)
        #expect(fin == Date(timeIntervalSince1970: 1_300))
    }

    @Test func conElResultadoPuestoNoCuenta() {
        let ahora = Date(timeIntervalSince1970: 1_100)
        #expect(TarjetaVivaCuentaRegresiva.fin(seVaEn: 1_300, estado: estado(terminado: true), pasada: false,
                                               ahora: ahora) == nil)
    }

    @Test func pasadaDeTiempoOCumplidaNoCuenta() {
        let ahora = Date(timeIntervalSince1970: 1_100)
        #expect(TarjetaVivaCuentaRegresiva.fin(seVaEn: 1_300, estado: estado(), pasada: true, ahora: ahora) == nil)
        #expect(TarjetaVivaCuentaRegresiva.fin(seVaEn: 1_100, estado: estado(), pasada: false, ahora: ahora) == nil)
        #expect(TarjetaVivaCuentaRegresiva.fin(seVaEn: 1_000, estado: estado(), pasada: false, ahora: ahora) == nil)
    }

    @Test func sinFinNoCuenta() {
        #expect(TarjetaVivaCuentaRegresiva.fin(seVaEn: nil, estado: estado(), pasada: false) == nil)
    }

    // MARK: - Lo que manda el servidor hoy

    @Test func losAtributosDelCorreoSinFinSeLeenComoHoy() throws {
        let json = Data(#"{"referencia":"mail:5b1e7a6c-0000-4000-8000-000000000001","mascota":true}"#.utf8)
        let atributos = try JSONDecoder().decode(TarjetaBancoCorreoAtributos.self, from: json)
        #expect(atributos.seVaEn == nil)
        #expect(atributos.mascota == true)
    }

    @Test func losAtributosDelCorreoConFinLoLeen() throws {
        let json = Data(#"{"referencia":"mail:x","seVaEn":1766340000}"#.utf8)
        let atributos = try JSONDecoder().decode(TarjetaBancoCorreoAtributos.self, from: json)
        #expect(atributos.seVaEn == 1_766_340_000)
    }

    @Test func unaTarjetaDeApplePayDeAntesSeLeeSinFin() throws {
        let json = Data(#"{"referencia":"applepay:x","mascota":false}"#.utf8)
        let atributos = try JSONDecoder().decode(TarjetaApplePayAtributos.self, from: json)
        #expect(atributos.seVaEn == nil)
    }

    @Test func elEstadoSinMarcaSeLeeComoHoy() throws {
        var sinMarca = try JSONSerialization.jsonObject(with: JSONEncoder().encode(estado())) as? [String: Any] ?? [:]
        sinMarca.removeValue(forKey: "unida")
        let leido = try JSONDecoder().decode(TarjetaVivaEstado.self,
                                            from: JSONSerialization.data(withJSONObject: sinMarca))
        #expect(leido.unida == nil)
        #expect(TarjetaVivaUnida.presentar(leido, titulo: "T", marca: "M") == leido)
    }

    @Test func elEstadoConMarcaLaLee() throws {
        var conMarca = try JSONSerialization.jsonObject(with: JSONEncoder().encode(estado())) as? [String: Any] ?? [:]
        conMarca["unida"] = true
        let leido = try JSONDecoder().decode(TarjetaVivaEstado.self,
                                            from: JSONSerialization.data(withJSONObject: conMarca))
        #expect(leido.unida == true)
    }

    // MARK: - Tarjeta unida

    @Test func sinMarcaLaTarjetaEsLaDeSiempre() {
        #expect(TarjetaVivaUnida.presentar(estado(), titulo: "El banco lo confirmó", marca: "Apple Pay + correo")
                == estado())
        #expect(TarjetaVivaUnida.presentar(estado(unida: false), titulo: "T", marca: "M") == estado(unida: false))
    }

    @Test func conMarcaPoneTituloMarcaYSoloAprobarEnYala() {
        let unida = TarjetaVivaUnida.presentar(estado(unida: true), titulo: "El banco lo confirmó",
                                               marca: "Apple Pay + correo")
        #expect(unida.titulo == "El banco lo confirmó")
        #expect(unida.pildoras.map(\.texto) == ["BCP Crédito", "Apple Pay + correo"])
        #expect(unida.botones.map(\.titulo) == ["Aprobar en Yala"])
        #expect(unida.botones.allSatisfy { $0.accion == .abrir })
        #expect(unida.cifra == "S/ 55.00")
        #expect(unida.resumenAccesible.contains("Apple Pay + correo"))
    }

    @Test func laMarcaNoSeRepite() {
        let una = TarjetaVivaUnida.presentar(estado(unida: true), titulo: "T", marca: "Apple Pay + correo")
        let dos = TarjetaVivaUnida.presentar(una, titulo: "T", marca: "Apple Pay + correo")
        #expect(dos.pildoras.filter { $0.texto == "Apple Pay + correo" }.count == 1)
    }

    @Test func conElResultadoPuestoNoSeCambia() {
        let terminado = estado(terminado: true, unida: true)
        #expect(TarjetaVivaUnida.presentar(terminado, titulo: "T", marca: "M") == terminado)
    }

    @Test func sinBotonQueAbraNoQuedaNingunGuardar() {
        var soloGuardar = estado(unida: true)
        soloGuardar.botones = soloGuardar.botones.filter { $0.accion != .abrir }
        #expect(TarjetaVivaUnida.presentar(soloGuardar, titulo: "T", marca: "M").botones.isEmpty)
    }

    // MARK: - Textos y cableado

    @Test func losTextosNuevosEstanEnTodosLosIdiomasDeLaExtension() throws {
        let dir = Self.raiz.appendingPathComponent("YalaWidgets/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count >= 16)
        for idioma in idiomas {
            let url = dir.appendingPathComponent(idioma).appendingPathComponent("LiveActivities24.strings")
            let tabla = NSDictionary(contentsOf: url) as? [String: String] ?? [:]
            let antes = tabla["liveActivities24.seVaEn.antes"]
            let despues = tabla["liveActivities24.seVaEn.despues"]
            #expect(antes != nil && despues != nil, "Falta «Se va en» en \(idioma)")
            #expect(!((antes ?? "") + (despues ?? "")).isEmpty, "«Se va en» vacío en \(idioma)")
            #expect(!(tabla["liveActivities24.unida.marca"] ?? "").isEmpty, "Falta la marca en \(idioma)")
            #expect(!(tabla["liveActivities24.applePay.confirmado.titulo"] ?? "").isEmpty, "Falta el título en \(idioma)")
        }
    }

    @Test func soloApplePayYElCorreoLlevanLaCuentaRegresiva() throws {
        let fuente = try String(contentsOf: Self.raiz.appendingPathComponent(
            "YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift"), encoding: .utf8)
        #expect(fuente.components(separatedBy: "seVaEn: contexto.attributes.seVaEn").count - 1 == 2)
        // Contador explícito que cuenta hacia atrás; `style: .timer` lo resumía («4…»).
        #expect(fuente.contains("Text(timerInterval: min(Date.now, fin)...fin, countsDown: true)"))
        // Nunca un intervalo que pueda quedar al revés si se pinta justo en el fin.
        #expect(!fuente.contains("Text(timerInterval: Date.now...fin"))
        #expect(!fuente.contains("Text(fin, style: .timer)"))
        // La de Apple Pay pasa por la tarjeta unida en la pantalla bloqueada y en la isla.
        #expect(fuente.components(separatedBy: "TarjetaVivaTextos.unida(contexto.state)").count - 1 == 2)
    }
}
