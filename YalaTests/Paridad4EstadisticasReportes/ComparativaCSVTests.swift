//
//  ComparativaCSVTests.swift
//  YalaTests
//
//  EST-58 (YAL-891): el archivo de la Comparativa lleva las columnas, los signos y la última fila del de Yala web.
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite("Paridad 4 · La Comparativa en CSV")
struct ComparativaCSVTests {

    private let textos = ComparativaCSV.Textos(
        nivel: "Nivel", nombre: "Nombre", divisa: "Moneda", actual: "Período", anterior: "Período anterior",
        cambio: "Cambio", neto: "Te quedó")

    private func lineas(_ texto: String) -> [String] { texto.components(separatedBy: "\n") }

    private func nodo(
        _ nombre: String, _ importe: Double, antes: Double?, variacion: Double? = nil, ingreso: Bool = false,
        divisa: String? = nil
    ) -> PivotNode {
        PivotNode(
            label: nombre, iconName: nil, colorHex: nil, amount: importe, previousAmount: antes, variation: variacion,
            currencyCode: divisa, children: [], isIncome: ingreso, dimension: .categoria)
    }

    /// Gastos de 500 a 400: en la tabla suben sin signo, y el cambio es la resta de lo que se lee.
    @Test func conComparacion_gastoSinSigno_yTeQuedoConElSuyo() {
        let filas = [
            PivotFlatRow(id: UUID(), node: nodo("Gastos", -500, antes: -400, variacion: 25), level: 0),
            PivotFlatRow(id: UUID(), node: nodo("Comida, bar", -120.5, antes: nil, divisa: "USD"), level: 1),
            PivotFlatRow(id: UUID(), node: nodo("Ingresos", 300, antes: 300, variacion: 0, ingreso: true), level: 0),
        ].map { ComparativaCSV.Fila($0, divisaPrincipal: "PEN") }
        let texto = ComparativaCSV.texto(
            filas: filas, neto: .init(actual: -200, anterior: -100, variacion: -100, divisa: "PEN"),
            periodo: "Noviembre", periodoAnterior: "Octubre", textos: textos)

        #expect(texto.hasPrefix("\u{FEFF}"), "Sin la marca, Excel lee mal las tildes.")
        #expect(texto.hasSuffix("\n"))
        #expect(lineas(String(texto.dropFirst())) == [
            "Nivel,Nombre,Moneda,Período (Noviembre),Período anterior (Octubre),Cambio,%",
            "1,Gastos,PEN,500.00,400.00,100.00,25.00",
            "2,\"Comida, bar\",USD,120.50,,,",
            "1,Ingresos,PEN,300.00,300.00,0.00,0.00",
            ",Te quedó,PEN,-200.00,-100.00,-100.00,-100.00",
            "",
        ])
    }

    @Test func todoElTiempo_noLlevaColumnasDeComparacion() {
        let texto = ComparativaCSV.texto(
            filas: [.init(nivel: 1, nombre: "Gastos", divisa: "PEN", actual: 10, anterior: nil, variacion: nil)],
            neto: .init(actual: -10, anterior: nil, variacion: nil, divisa: "PEN"),
            periodo: "Todo el tiempo", periodoAnterior: nil, textos: textos)
        #expect(lineas(String(texto.dropFirst())) == [
            "Nivel,Nombre,Moneda,Período (Todo el tiempo)", "1,Gastos,PEN,10.00", ",Te quedó,PEN,-10.00", "",
        ])
    }

    /// «Solo gastos» no enseña «Te quedó»: el archivo tampoco.
    @Test func soloGastos_noLlevaTeQuedo() {
        let texto = ComparativaCSV.texto(
            filas: [.init(nivel: 1, nombre: "Gastos", divisa: "PEN", actual: 10, anterior: 5, variacion: 100)],
            neto: nil, periodo: "nov", periodoAnterior: "oct", textos: textos)
        #expect(!texto.contains("Te quedó"))
    }

    /// 10,005 − 5,004 no puede dar un cambio que no cuadre con las dos cifras escritas al lado.
    @Test func elCambioCuadraConLoQueSeLee() {
        let texto = ComparativaCSV.texto(
            filas: [.init(nivel: 1, nombre: "x", divisa: "PEN", actual: 10.006, anterior: 5.004, variacion: nil)],
            neto: nil, periodo: "a", periodoAnterior: "b", textos: textos)
        #expect(texto.contains("10.01,5.00,5.01,"))
    }

    @Test func dosDecimales_sinMenosCero_yVacioSinCifra() {
        #expect(ComparativaCSV.dos(-0.001) == "0.00")
        #expect(ComparativaCSV.dos(1_234_567.891) == "1234567.89")
        #expect(ComparativaCSV.dos(nil) == "")
        #expect(ComparativaCSV.dos(.infinity) == "")
    }

    @Test func seEscribe_conNombreLegibleYSuContenido() throws {
        let url = try ComparativaCSV.escribir("hola", nombre: "Comparativa")
        defer { do { try FileManager.default.removeItem(at: url) } catch { Issue.record(error) } }
        #expect(url.lastPathComponent.hasPrefix("Yala_Comparativa_"))
        #expect(url.pathExtension == "csv")
        #expect(try String(contentsOf: url, encoding: .utf8) == "hola")
    }
}
