//
//  LiveActivities24CuentaYCierreTests.swift
//  YalaTests
//
//  La tarjeta de Apple Pay con la app cerrada: qué cuenta y qué categoría enseña sin SwiftData (la de la tarjeta de Wallet
//  y la sugerencia del comercio con una clave tolerante a los códigos de terminal), cómo se pone al día cuando la app crea
//  el borrador, y cuándo se retira de la pantalla (ticket `2026-12-12-live-activity-cuenta-categoria-y-cierre`).
//

import Foundation
import Testing
@testable import Yala

struct LiveActivities24CuentaYCierreTests {

    private let cuentaTarjeta = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1") ?? UUID()
    private let otraCuenta = UUID(uuidString: "00000000-0000-0000-0000-0000000000B2") ?? UUID()

    private func sugerencia(_ comercio: String, tarjeta: String? = nil, cuenta: UUID? = nil, cuentaNombre: String = "BCP",
                            sub: String = "Restaurantes", en: Double = 1) -> ApplePaySugerencia {
        ApplePaySugerencia(cuentaID: (cuenta ?? otraCuenta).uuidString, cuentaNombre: cuentaNombre,
                           subcategoriaID: "sub-\(sub)", subcategoriaNombre: sub, comercio: comercio, tarjeta: tarjeta,
                           apuntadaEn: en)
    }

    private func mapa(_ sugerencias: [ApplePaySugerencia]) -> [String: ApplePaySugerencia] {
        Dictionary(sugerencias.map { (ApplePaySugerenciasTarjeta.clave(comercio: $0.comercio, tarjeta: $0.tarjeta), $0) },
                   uniquingKeysWith: { a, _ in a })
    }

    // MARK: La clave tolerante

    @Test func lasPalabrasDelComercioNoLlevanCodigosDeTerminal() {
        #expect(ApplePaySugerenciasTarjeta.palabras("El Pv Miraflores M095 3") == ["miraflores"])
        #expect(ApplePaySugerenciasTarjeta.palabras("EL PV MIRAFLORES M011 1") == ["miraflores"])
        #expect(ApplePaySugerenciasTarjeta.palabras("Tambo+ Larco 0423") == ["tambo", "larco"])
        #expect(ApplePaySugerenciasTarjeta.palabras("123 45") == [])
    }

    @Test func elComercioConRuidoDeTerminalEncuentraSuSugerencia() {
        let m = mapa([sugerencia("El Pv Miraflores M011 1")])
        #expect(ApplePaySugerenciasTarjeta.buscar(comercio: "El Pv Miraflores M095 3", tarjeta: "Interbank Visa", en: m)?
            .subcategoriaNombre == "Restaurantes")
    }

    @Test func otrasPalabrasNoCasanAunqueCompartanUna() {
        let m = mapa([sugerencia("Wong Miraflores")])
        #expect(ApplePaySugerenciasTarjeta.buscar(comercio: "El Pv Miraflores M095 3", tarjeta: nil, en: m) == nil)
    }

    @Test func elNombreExactoGanaYLuegoLaMismaTarjetaYLaMasNueva() {
        let exacta = sugerencia("El Pv Miraflores M095 3", sub: "Exacta", en: 1)
        let conTarjeta = sugerencia("El Pv Miraflores M001", tarjeta: "Interbank Visa", sub: "Misma tarjeta", en: 2)
        let nueva = sugerencia("EL PV MIRAFLORES M002", sub: "Más nueva", en: 3)
        #expect(ApplePaySugerenciasTarjeta.buscar(
            comercio: "El Pv Miraflores M095 3", tarjeta: nil, en: mapa([exacta, conTarjeta, nueva]))?
            .subcategoriaNombre == "Exacta")
        #expect(ApplePaySugerenciasTarjeta.buscar(
            comercio: "El Pv Miraflores M777", tarjeta: "interbank visa", en: mapa([conTarjeta, nueva]))?
            .subcategoriaNombre == "Misma tarjeta")
        #expect(ApplePaySugerenciasTarjeta.buscar(
            comercio: "El Pv Miraflores M777", tarjeta: nil, en: mapa([conTarjeta, nueva]))?
            .subcategoriaNombre == "Más nueva")
    }

    // MARK: Cuenta y categoría sin la app

    @Test func tablaDeResolucionSinLaApp() {
        let nombres = [cuentaTarjeta.uuidString: "Interbank Soles"]
        let conSugerencia = mapa([sugerencia("El Pv Miraflores M011 1")])

        // Tarjeta conocida y comercio con ruido de terminal: la cuenta de la tarjeta y la categoría de la sugerencia.
        let ambas = ApplePaySinApp.resolver(comercio: "El Pv Miraflores M095 3", tarjeta: "Interbank Visa",
                                            cuentaDeTarjeta: cuentaTarjeta, sugerencias: conSugerencia, nombres: nombres)
        #expect(ambas.cuentaID == cuentaTarjeta.uuidString)
        #expect(ambas.cuentaNombre == "Interbank Soles")
        #expect(ambas.subcategoriaNombre == "Restaurantes")

        // Tarjeta conocida y comercio nuevo: la cuenta sí, la categoría no.
        let soloCuenta = ApplePaySinApp.resolver(comercio: "Comercio nuevo", tarjeta: "Interbank Visa",
                                                 cuentaDeTarjeta: cuentaTarjeta, sugerencias: [:], nombres: nombres)
        #expect(soloCuenta.cuentaNombre == "Interbank Soles")
        #expect(soloCuenta.subcategoriaNombre == nil)

        // Tarjeta desconocida: la cuenta de la sugerencia, con su nombre de hoy si la app lo apuntó.
        let deSugerencia = ApplePaySinApp.resolver(
            comercio: "El Pv Miraflores M095 3", tarjeta: nil, cuentaDeTarjeta: nil, sugerencias: conSugerencia,
            nombres: [otraCuenta.uuidString: "BCP Ahorros"])
        #expect(deSugerencia.cuentaID == otraCuenta.uuidString)
        #expect(deSugerencia.cuentaNombre == "BCP Ahorros")

        // El nombre de la cuenta de la tarjeta también sale de una sugerencia de otro comercio con esa cuenta.
        let nombreDeOtra = ApplePaySinApp.resolver(
            comercio: "Comercio nuevo", tarjeta: "Interbank Visa", cuentaDeTarjeta: cuentaTarjeta,
            sugerencias: mapa([sugerencia("Tambo", cuenta: cuentaTarjeta, cuentaNombre: "Interbank")]), nombres: [:])
        #expect(nombreDeOtra.cuentaNombre == "Interbank")

        // Sin datos: nada, y la tarjeta dice «Sin cuenta» y «Sin categoría» porque de verdad no se sabe.
        #expect(ApplePaySinApp.resolver(comercio: "Comercio nuevo", tarjeta: nil, cuentaDeTarjeta: nil,
                                        sugerencias: [:], nombres: [:]) == ApplePaySinApp.Resuelto())
    }

    @Test func laTarjetaDeWalletSeLeeDeLoQueLaAppApunto() throws {
        let defaults = try #require(testDefaults(suiteName: "LiveActivities24CuentaYCierreTests.\(UUID().uuidString)"))
        TarjetasConocidas.apuntar(tarjeta: "Interbank  Visa", cuenta: cuentaTarjeta, defaults: defaults)
        #expect(TarjetasConocidas.cuenta(de: "interbank visa", defaults: defaults) == cuentaTarjeta)
        #expect(TarjetasConocidas.cuenta(de: "BCP Visa", defaults: defaults) == nil)
    }

    // MARK: La tarjeta se pone al día

    private func datos(cuenta: String? = nil, sub: String? = nil) -> ApplePayTarjetaDatos {
        ApplePayTarjetaDatos(referencia: "applepay:prueba", monto: "S/ 954.00", comercio: "El Pv Miraflores M095 3",
                             tarjeta: "Interbank Visa", cuentaID: cuenta.map { _ in "id-cuenta" }, cuentaNombre: cuenta,
                             subcategoriaID: sub.map { _ in "id-sub" }, subcategoriaNombre: sub, clave: nil,
                             creadaEn: 1_000_000)
    }

    @MainActor @Test func alCrearseElBorradorLaTarjetaPasaAEditarYGuardar() {
        let antes = LiveActivities24ApplePay.estado(datos(), fase: .propuesta)
        #expect(antes.botones.map(\.accion) == [.abrir])

        let alDia = datos().reconocido(clave: "clave", cuentaID: "c", cuentaNombre: "Interbank Soles",
                                       subcategoriaID: "s", subcategoriaNombre: "Restaurantes", pideFormulario: false)
        let despues = LiveActivities24ApplePay.estado(alDia, fase: .propuesta)
        #expect(despues.botones.map(\.accion) == [.abrir, .guardarApplePay])
        #expect(despues.pildoras.map(\.texto) == ["Interbank Soles", "Restaurantes"])
        #expect(alDia.clave == "clave")
        #expect(alDia.creadaEn == 1_000_000)
    }

    @Test func loQueElBorradorNoTraeNoBorraLoQueLaTarjetaEnseñaba() {
        let alDia = datos(cuenta: "Interbank Soles").reconocido(
            clave: "clave", cuentaID: nil, cuentaNombre: nil, subcategoriaID: "s", subcategoriaNombre: "Restaurantes",
            pideFormulario: false)
        #expect(alDia.cuentaNombre == "Interbank Soles")
        #expect(alDia.subcategoriaNombre == "Restaurantes")
    }

    @MainActor @Test func unBorradorQuePideSuFormularioEnseñaLaCuentaYSoloOfreceCompletar() {
        let alDia = datos().reconocido(clave: "clave", cuentaID: "c", cuentaNombre: "Interbank Soles",
                                       subcategoriaID: "s", subcategoriaNombre: "Restaurantes", pideFormulario: true)
        let estado = LiveActivities24ApplePay.estado(alDia, fase: .propuesta)
        #expect(estado.pildoras.first?.texto == "Interbank Soles")
        #expect(estado.botones.map(\.accion) == [.abrir])
        #expect(estado.tono == .saber)
    }

    @Test func soloSePoneAlDiaLaTarjetaQueSigueProponiendo() {
        #expect(LiveActivities24Logica.ponerAlDia(enPantalla: true, guardarPendiente: false))
        #expect(!LiveActivities24Logica.ponerAlDia(enPantalla: true, guardarPendiente: true))
        #expect(!LiveActivities24Logica.ponerAlDia(enPantalla: false, guardarPendiente: false))
    }

    @Test func losDatosGuardadosAntesDeLaMarcaSeSiguenLeyendo() throws {
        let viejo = #"{"referencia":"applepay:x","comercio":"Tambo","creadaEn":5}"#
        let leido = try JSONDecoder().decode(ApplePayTarjetaDatos.self, from: Data(viejo.utf8))
        #expect(leido.pideFormulario == nil)
        #expect(leido.abierta == Date(timeIntervalSince1970: 5))
    }

    // MARK: El cierre al vencer

    @Test func sinUsarSeRetiraALosCincoMinutosDeAbrirseAunqueSePongaAlDia() {
        let abierta = Date(timeIntervalSince1970: 1_000_000)
        let alDia = abierta.addingTimeInterval(90)
        #expect(LiveActivities24Logica.retiroApplePay(abierta: abierta, terminado: false, ahora: alDia)
            == abierta.addingTimeInterval(5 * 60))
    }

    @Test func usadaEnseñaSuResultadoDosMinutos() {
        let abierta = Date(timeIntervalSince1970: 1_000_000)
        let toque = abierta.addingTimeInterval(200)
        #expect(LiveActivities24Logica.retiroApplePay(abierta: abierta, terminado: true, ahora: toque)
            == toque.addingTimeInterval(2 * 60))
    }

    @Test func alVolverSeRetiraLaTarjetaVencidaAunqueYaEsteTerminada() {
        let ahora = Date(timeIntervalSince1970: 1_000_000)
        #expect(LiveActivities24Logica.retirarAlVolver(enPantalla: true, staleDate: ahora, ahora: ahora))
        #expect(!LiveActivities24Logica.retirarAlVolver(enPantalla: true, staleDate: ahora.addingTimeInterval(1), ahora: ahora))
        #expect(!LiveActivities24Logica.retirarAlVolver(enPantalla: false, staleDate: ahora, ahora: ahora))
    }
}
