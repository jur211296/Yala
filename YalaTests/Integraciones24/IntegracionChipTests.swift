//
//  IntegracionChipTests.swift
//  YalaTests
//
//  Integraciones 2.4 (parte 1): el chip de cada fila sale de un dato real. Tabla de casos por fuente y escenario.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct IntegracionChipTests {
    private let ahora = Date(timeIntervalSince1970: 1_765_200_000)

    private func app(_ bank: BankNoticeBank, _ status: BankNoticeStatus) -> IntegracionesFoto.AppAviso {
        .init(bank: bank, status: status, leidosEsteMes: 0)
    }

    // MARK: Avisos de apps

    @Test func avisos_sinApps_esSinConectar() {
        #expect(IntegracionChipLogic.chip(.avisos, foto: IntegracionesFoto()) == .sinConectar)
    }

    @Test func avisos_dosAppsLeyendo_cuentaLasApps() {
        var foto = IntegracionesFoto()
        foto.avisos = [app(.yape, .working(lastArrival: ahora)), app(.bcp, .waiting)]
        #expect(IntegracionChipLogic.chip(.avisos, foto: foto) == .apps(2))
    }

    @Test func avisos_todasEnPausa_esEnPausa_yUnaSolaNoBasta() {
        var foto = IntegracionesFoto()
        foto.avisos = [app(.yape, .paused), app(.bcp, .paused)]
        #expect(IntegracionChipLogic.chip(.avisos, foto: foto) == .enPausa)
        foto.avisos = [app(.yape, .paused), app(.bcp, .working(lastArrival: ahora))]
        #expect(IntegracionChipLogic.chip(.avisos, foto: foto) == .apps(2))
    }

    @Test func avisos_unaAppCallada_esRevisar() {
        var foto = IntegracionesFoto()
        foto.avisos = [app(.yape, .working(lastArrival: ahora)), app(.bcp, .silent(days: 9, lastArrival: ahora))]
        #expect(IntegracionChipLogic.chip(.avisos, foto: foto) == .revisar)
    }

    // MARK: Apple Pay

    @Test(arguments: [
        (false, false, IntegracionChip.sinConectar),
        (false, true, IntegracionChip.sinConectar),
        (true, false, IntegracionChip.conectado),
        (true, true, IntegracionChip.enPausa),
    ])
    func applePay(conectado: Bool, enPausa: Bool, esperado: IntegracionChip) {
        var foto = IntegracionesFoto()
        foto.applePayConectado = conectado
        foto.applePayEnPausa = enPausa
        #expect(IntegracionChipLogic.chip(.applePay, foto: foto) == esperado)
    }

    // MARK: Correos

    @Test func correos_sinCuenta_pideLaCuenta_aunqueEsteListo() {
        var foto = IntegracionesFoto()
        foto.correosPreparados = true
        foto.correosLeidos = 3
        #expect(IntegracionChipLogic.chip(.correos, foto: foto) == .necesitaTuCuenta)
    }

    @Test func correos_conCuentaSinPreparar_esSinConectar() {
        var foto = IntegracionesFoto()
        foto.correosTieneCuenta = true
        #expect(IntegracionChipLogic.chip(.correos, foto: foto) == .sinConectar)
    }

    @Test func correos_preparadoYNuncaLlegoNada_esRevisar() {
        var foto = IntegracionesFoto()
        foto.correosTieneCuenta = true
        foto.correosPreparados = true
        foto.ultimoCorreo = .nunca
        #expect(IntegracionChipLogic.chip(.correos, foto: foto) == .revisar)
    }

    @Test func correos_conCorreosLeidos_diceCuantos() {
        var foto = IntegracionesFoto()
        foto.correosTieneCuenta = true
        foto.correosPreparados = true
        foto.ultimoCorreo = .el(ahora)
        foto.correosLeidos = 3
        #expect(IntegracionChipLogic.chip(.correos, foto: foto) == .leyendoCorreos(3))
        foto.correosLeidos = 0
        #expect(IntegracionChipLogic.chip(.correos, foto: foto) == .conectado)
    }

    @Test func correos_sinRespuestaDelServidor_noDiceRevisar() {
        var foto = IntegracionesFoto()
        foto.correosTieneCuenta = true
        foto.correosPreparados = true
        #expect(IntegracionChipLogic.chip(.correos, foto: foto) == .conectado)
    }

    // MARK: Asistentes

    @Test func ia_sinCuenta_pideLaCuenta() {
        var foto = IntegracionesFoto()
        foto.iaConectadas = [.claude]
        #expect(IntegracionChipLogic.chip(.claude, foto: foto) == .necesitaTuCuenta)
    }

    @Test func ia_conectada_noConectada_yLaQuePerdioElAcceso() {
        var foto = IntegracionesFoto()
        foto.iaTieneCuenta = true
        foto.iaConectadas = [.claude]
        foto.iaVistas = [.claude, .chatgpt]
        #expect(IntegracionChipLogic.chip(.claude, foto: foto) == .conectado)
        #expect(IntegracionChipLogic.chip(.chatgpt, foto: foto) == .vuelveAConectar)
        #expect(IntegracionChipLogic.chip(.grok, foto: foto) == .sinConectar)
    }

    @Test func ia_sinRespuestaDelConector_mantieneLoVisto() {
        var foto = IntegracionesFoto()
        foto.iaTieneCuenta = true
        foto.iaVistas = [.grok]
        #expect(IntegracionChipLogic.chip(.grok, foto: foto) == .conectado)
        #expect(IntegracionChipLogic.chip(.claude, foto: foto) == .sinConectar)
    }

    // MARK: Siri y la forma del chip

    @Test func siri_siempreListo() {
        #expect(IntegracionChipLogic.chip(.siri, foto: IntegracionesFoto()) == .listo)
    }

    @Test func soloSinConectarYSinCuentaAbrenElDetalleSinConectar() {
        let todos: [IntegracionChip] = [.sinConectar, .apps(1), .conectado, .leyendoCorreos(1), .enPausa, .revisar,
                                        .vuelveAConectar, .necesitaTuCuenta, .listo]
        #expect(todos.filter { !$0.estaConectada } == [.sinConectar, .necesitaTuCuenta])
    }

    @Test func gruposDeLaPagina() {
        #expect(IntegracionKind.de(.seAnotanSolos) == [.avisos, .applePay, .correos])
        #expect(IntegracionKind.de(.asistentes) == [.siri, .claude, .chatgpt, .grok])
        #expect(IntegracionKind.allCases.filter(\.necesitaCuenta) == [.correos, .claude, .chatgpt, .grok])
    }
}
