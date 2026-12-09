//
//  Importar24LogicaTests.swift
//  YalaTests
//
//  Tutoriales y guías 2.4, parte 2: lo que decide «Empieza con tu último mes» sin pantalla. Cuándo se ofrece al llegar,
//  el aviso del Panel vacío, el desenlace de la lectura página a página, el saldo inicial, el saldo escrito, la puerta de
//  Pro y que lo importado no cuente para «Aprende a registrar».
//

import Foundation
import Testing

@testable import Yala

@MainActor
struct Importar24LogicaTests {

    private func llegada(
        deck: Bool = true, ready: Bool = true, pending: Bool = true, accounts: Int = 0, records: Int = 0,
        offered: Bool = false, uiTestBlocks: Bool = false
    ) -> Importar24Logica.Llegada {
        Importar24Logica.Llegada(deckShown: deck, panelReady: ready, firstAccountPending: pending,
                                 accountCount: accounts, userRecordCount: records, alreadyOffered: offered,
                                 uiTestBlocks: uiTestBlocks)
    }

    // MARK: - Al llegar

    @Test func seOfrece_alLlegarSinNada() {
        #expect(Importar24Logica.ofreceAlLlegar(llegada()))
    }

    @Test(arguments: [
        (false, true, true, 0, 0, false, false),
        (true, false, true, 0, 0, false, false),
        (true, true, false, 0, 0, false, false),
        (true, true, true, 1, 0, false, false),
        (true, true, true, 0, 1, false, false),
        (true, true, true, 0, 0, true, false),
        (true, true, true, 0, 0, false, true),
    ])
    func noSeOfrece_conCualquierCondicionQueFalte(
        _ c: (Bool, Bool, Bool, Int, Int, Bool, Bool)
    ) {
        #expect(!Importar24Logica.ofreceAlLlegar(llegada(deck: c.0, ready: c.1, pending: c.2, accounts: c.3,
                                                         records: c.4, offered: c.5, uiTestBlocks: c.6)))
    }

    // MARK: - Aviso del Panel vacío

    @Test func aviso_saleTrasRecordar_ySeVaConElPrimerRegistro() {
        let desde = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(Importar24Logica.muestraAviso(deckShown: true, recordatorioDesde: desde, userRecordCount: 0))
        #expect(!Importar24Logica.muestraAviso(deckShown: true, recordatorioDesde: desde, userRecordCount: 1))
        #expect(!Importar24Logica.muestraAviso(deckShown: true, recordatorioDesde: nil, userRecordCount: 0))
        #expect(!Importar24Logica.muestraAviso(deckShown: false, recordatorioDesde: desde, userRecordCount: 0))
    }

    @Test func aviso_alDiaSiguienteEsRecordatorio() throws {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = try #require(TimeZone(identifier: "America/Lima"))
        let desde = try #require(calendario.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 21)))
        let mismoDia = try #require(calendario.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 23)))
        let manana = try #require(calendario.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 7)))
        #expect(!Importar24Logica.avisoEsRecordatorio(desde: desde, now: mismoDia, calendar: calendario))
        #expect(Importar24Logica.avisoEsRecordatorio(desde: desde, now: manana, calendar: calendario))
    }

    // MARK: - Desenlace de la lectura

    @Test func desenlace_todasLeidas_esCompleto() {
        #expect(Importar24Logica.desenlace([.leida(registros: 3), .leida(registros: 3), .leida(registros: 2)])
                == .completo(registros: 8))
    }

    /// La maqueta: «Leí 28 de las páginas 1 y 2» · «Seguir con los 28» · «Subir otra vez la página 3».
    @Test func desenlace_unaPaginaFalla_esParcialConSusNumeros() {
        let resultado = Importar24Logica.desenlace([.leida(registros: 20), .leida(registros: 8), .fallo(.generic)])
        #expect(resultado == .parcial(registros: 28, leidas: [1, 2], fallidas: [3]))
    }

    /// Una portada sin registros junto a páginas leídas no es un fallo (la regla de la hoja de la foto).
    @Test func desenlace_portadaVacia_noEsUnFallo() {
        #expect(Importar24Logica.desenlace([.vacia, .leida(registros: 5)]) == .completo(registros: 5))
    }

    @Test func desenlace_sinRegistros_esNada() {
        #expect(Importar24Logica.desenlace([.vacia, .vacia]) == .nada)
    }

    @Test func desenlace_todoFallaPorLaRed_esElFalloDeLaRed() {
        #expect(Importar24Logica.desenlace([.fallo(.noConnection), .fallo(.noConnection)]) == .fallo(.noConnection))
    }

    // MARK: - La cuenta

    /// El saldo del estado de cuenta es el del final: el inicial descuenta lo importado.
    @Test func saldoInicial_descuentaLoImportado() {
        #expect(Importar24Logica.saldoInicial(saldoFinal: 3_482.60, sumaImportada: -369.70) == 3_852.30)
        #expect(Importar24Logica.saldoInicial(saldoFinal: nil, sumaImportada: -369.70) == nil)
        #expect(Importar24Logica.saldoInicial(saldoFinal: 100, sumaImportada: 100) == nil)
    }

    @Test(arguments: [
        ("3,482.60", 3_482.60), ("3.482,60", 3_482.60), ("3482.6", 3_482.6), ("-120", -120.0), ("1.234", 1_234.0),
        ("S/ 3 482,60", 3_482.60), ("−45,5", -45.5),
    ])
    func saldo_seLeeEnSuFormaLocal(_ caso: (String, Double)) throws {
        let valor = try #require(Importar24Logica.saldo(desde: caso.0))
        #expect(abs(valor - caso.1) < 0.001)
    }

    @Test func saldo_vacioONoNumerico_esNil() {
        #expect(Importar24Logica.saldo(desde: "") == nil)
        #expect(Importar24Logica.saldo(desde: "  ") == nil)
        #expect(Importar24Logica.saldo(desde: "-") == nil)
    }

    @Test func moneda_laDelDocumento_oLaPrincipal() {
        #expect(Importar24Logica.monedaDeLaCuenta(documento: "USD", principal: "PEN") == "USD")
        #expect(Importar24Logica.monedaDeLaCuenta(documento: nil, principal: "PEN") == "PEN")
        #expect(Importar24Logica.monedaDeLaCuenta(documento: "XXX", principal: "PEN") == "PEN")
    }

    // MARK: - Sin Pro

    @Test func pdf_sinPro_laPrimeraVaDeRegalo_yLaSegundaOfrecePro() {
        #expect(Importar24Logica.accesoPDF(isPro: true, regaloUsado: true) == .libre)
        #expect(Importar24Logica.accesoPDF(isPro: false, regaloUsado: false) == .regalo)
        #expect(Importar24Logica.accesoPDF(isPro: false, regaloUsado: true) == .oferta)
    }

    @Test func elRegalo_soloSeGastaSiSeLeyoAlgo() {
        #expect(Importar24Logica.gastaElRegalo(.completo(registros: 3)))
        #expect(Importar24Logica.gastaElRegalo(.parcial(registros: 2, leidas: [1], fallidas: [2])))
        #expect(!Importar24Logica.gastaElRegalo(.nada))
        #expect(!Importar24Logica.gastaElRegalo(.fallo(.noConnection)))
    }

    // MARK: - Primeros pasos en «2 de 7»

    @Test func loImportado_noDaPorHechoAprendeARegistrar() {
        #expect(!SetupImportedRecordsLogic.countsAsFirstRecord(transactionCount: 41, importedRecords: 41))
        #expect(SetupImportedRecordsLogic.countsAsFirstRecord(transactionCount: 42, importedRecords: 41))
        #expect(SetupImportedRecordsLogic.countsAsFirstRecord(transactionCount: 1, importedRecords: 0))
        #expect(!SetupImportedRecordsLogic.countsAsFirstRecord(transactionCount: 0, importedRecords: 0))
    }
}
