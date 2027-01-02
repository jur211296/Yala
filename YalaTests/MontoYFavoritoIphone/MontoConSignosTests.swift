//
//  MontoConSignosTests.swift
//  YalaTests
//
//  Sumar y restar en el monto de Nuevo registro (YAL-940), con las reglas de la web (`importe.ts`).
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite("Monto con + y −", .serialized)
struct MontoConSignosTests {
    private let punto = Locale(identifier: "en_US")
    private let coma = Locale(identifier: "es_ES")

    @Test(arguments: [
        ("12+8.50", 20.5), ("100-15", 85), ("100−15", 85), ("1,234.50+10", 1244.5), ("10-2-3+1", 6),
        ("0.1+0.2", 0.3), ("12+", 12), ("12−", 12), ("12+.", 12), ("12.+3", 15),
    ])
    func sumaYResta(_ texto: String, _ esperado: Double) {
        #expect(MontoConSignosLogic.estado(texto, locale: punto) == .resultado(esperado))
        #expect(MontoConSignosLogic.monto(texto, locale: punto) == esperado)
    }

    @Test func elSeparadorDecimalEsElDeLaRegion() {
        #expect(MontoConSignosLogic.monto("12,00+8,50", locale: coma) == 20.5)
        #expect(MontoConSignosLogic.monto("1.234,50−0,50", locale: coma) == 1234)
        #expect(MontoConSignosLogic.monto("12.00+8.50", locale: punto) == 20.5)
        #expect(MontoConSignosLogic.cerrado("12+8,5", locale: coma) == "20,50")
        #expect(MontoConSignosLogic.cerrado("12+8.5", locale: punto) == "20.50")
    }

    @Test func ceroONegativo_noSeGuarda() {
        #expect(MontoConSignosLogic.estado("5-8", locale: punto) == .noPositivo(-3))
        #expect(MontoConSignosLogic.estado("5-5", locale: punto) == .noPositivo(0))
        #expect(MontoConSignosLogic.monto("5-8", locale: punto) == 0)
        #expect(MontoConSignosLogic.cerrado("5-8", locale: punto) == "5-8", "Lo escrito se queda para corregirlo.")
    }

    @Test func dosSignosEnMedio_noSeAdivina() {
        #expect(MontoConSignosLogic.estado("5+-3", locale: punto) == .noSeEntiende)
        #expect(MontoConSignosLogic.monto("5+-3", locale: punto) == 0)
    }

    @Test("Una cuenta de números que no caben en un monto no se guarda ni cierra la app")
    func numerosEnormes() {
        let enorme = "9" + String(repeating: "9", count: 306)
        for texto in ["\(enorme)+\(enorme)", "\(String(repeating: "9", count: 144))+\(String(repeating: "9", count: 144))"] {
            let monto = MontoConSignosLogic.monto(texto, locale: punto)
            #expect(monto == 0 || AmountInputHelper.representable(monto) != nil)
        }
    }

    @Test(arguments: ["", "12", "1,234.50", "0", "0.5"])
    func sinSignos_seLeeComoSiempre(_ texto: String) {
        #expect(MontoConSignosLogic.estado(texto, locale: punto) == .sinCuenta)
        #expect(MontoConSignosLogic.monto(texto, locale: punto) == AmountInputHelper.parseDecimal(texto, locale: punto))
        #expect(MontoConSignosLogic.cerrado(texto, locale: punto) == texto)
        #expect(MontoConSignosLogic.filtrar(texto) == AmountInputHelper.filterAmountInput(texto))
    }

    // MARK: - Escribir

    @Test func elBoton_agregaElSigno_yOtroLoCambia() {
        #expect(MontoConSignosLogic.agregar(.mas, a: "12") == "12+")
        #expect(MontoConSignosLogic.agregar(.menos, a: "12+") == "12−")
        #expect(MontoConSignosLogic.agregar(.mas, a: "12+8") == "12+8+")
        #expect(MontoConSignosLogic.agregar(.mas, a: "") == "")
    }

    @Test func elFiltro_guardaLosSignos_yLimpiaCadaNumero() {
        #expect(MontoConSignosLogic.filtrar("12-5") == "12−5")
        #expect(MontoConSignosLogic.filtrar("-5") == "5")
        #expect(MontoConSignosLogic.filtrar("12+−") == "12−")
        #expect(MontoConSignosLogic.filtrar("5+-3") == "5+−3", "Pegado en medio se conserva: lo explica el aviso.")
        #expect(MontoConSignosLogic.filtrar("12+007") == "12+7")
        let miles = AmountInputHelper.filterAmountInput("1234")
        #expect(MontoConSignosLogic.filtrar("1234+1234") == "\(miles)+\(miles)")
    }

    @Test("Con una cuenta el cursor queda detrás de lo que se acaba de escribir, también con la coma de miles")
    func elCursor_noRetrocede() throws {
        // Se añade un 4 al primer número de «123+5».
        let escrito = "1234+5"
        let cursor = TextSelection(insertionPoint: escrito.index(escrito.startIndex, offsetBy: 4))
        let nuevo = try #require(AmountInputHelper.reformatKeepingCaret(
            escrito, selection: cursor, filter: MontoConSignosLogic.filtrar))
        let miles = AmountInputHelper.filterAmountInput("1234")
        #expect(nuevo.text == "\(miles)+5")
        #expect(AmountInputHelper.caretOffset(of: nuevo.selection, in: nuevo.text) == miles.count)
    }

    // MARK: - El formulario

    private func formulario(_ texto: String) throws -> NewTransactionViewModel {
        let context = try makeTestContext()
        let vm = NewTransactionViewModel()
        vm.amountLocale = punto
        vm.setContext(context)
        vm.amountString = texto
        return vm
    }

    @Test func elFormulario_usaElResultado_yExplicaLoQueNoSeGuarda() throws {
        #expect(try formulario("12+8.50").amount == 20.5)
        #expect(try formulario("12+8.50").isAmountValid)
        let negativo = try formulario("5-8")
        #expect(!negativo.canSave)
        #expect(negativo.saveBlockedMessage == MontoYFavoritoText.noPositivo)
        #expect(try formulario("5+-3").saveBlockedMessage == MontoYFavoritoText.noSeEntiende)
    }

    @Test func elBorrador_guardaLaCuentaHecha() throws {
        let borrador = try formulario("12+8.50").makeDraft()
        #expect(borrador.amountString == "20.50")
        #expect(borrador.hasContent)
    }

    @Test(arguments: [
        "monto.sumar", "monto.restar", "monto.resultado %@", "monto.noPositivo", "monto.noSeEntiende",
        "favorito.registrar", "favorito.registrado %1$@ %2$@", "favorito.pista",
    ])
    func losTextos_estanEnLos16Idiomas(_ clave: String) throws {
        let idiomas = Bundle.main.localizations.filter { $0 != "Base" }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let ruta = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj"))
            let texto = try #require(Bundle(path: ruta)).localizedString(
                forKey: clave, value: "FALTA", table: MontoYFavoritoText.tabla)
            #expect(texto != "FALTA", "\(idioma): \(clave)")
            #expect(texto.filter { $0 == "%" }.count == clave.filter { $0 == "%" }.count, "\(idioma): \(clave)")
        }
    }
}
