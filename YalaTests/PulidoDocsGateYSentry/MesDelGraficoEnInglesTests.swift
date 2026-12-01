//
//  MesDelGraficoEnInglesTests.swift
//  YalaTests
//
//  El globo de la gráfica de Tendencias agrupada por meses pasaba la fecha a minúscula en todos los idiomas, y en
//  inglés salía «oct 2024». En inglés el mes va con mayúscula («Oct 2024»); los demás idiomas siguen como estaban
//  (pulido del 1-dic-2026).
//

import Foundation
import Testing

@testable import Yala

@MainActor @Suite struct MesDelGraficoEnInglesTests {

    /// 15 de octubre de 2024 a mediodía, en UTC: lejos de cualquier borde de día o de mes.
    private let octubre2024 = Date(timeIntervalSince1970: 1_728_993_600)

    @Test(arguments: ["en_US", "en_GB"])
    func enIngles_elMesVaConMayuscula(_ identificador: String) {
        let texto = TrendChartView.monthLabel(for: octubre2024, locale: Locale(identifier: identificador))
        #expect(texto == "Oct 2024")
    }

    @Test func enEspanol_sigueEnMinuscula() {
        let texto = TrendChartView.monthLabel(for: octubre2024, locale: Locale(identifier: "es_PE"))
        #expect(texto == "oct 2024")
    }

    @Test(arguments: ["pt_BR", "de_DE", "fr_FR"])
    func otrosIdiomas_noCambian(_ identificador: String) {
        let locale = Locale(identifier: identificador)
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("MMMyyyy")
        let comoAntes = formatter.string(from: octubre2024).lowercased().replacing(".", with: "")
        #expect(TrendChartView.monthLabel(for: octubre2024, locale: locale) == comoAntes)
    }

    // MARK: - El eje (SmartAxisHelper, compartido por seis gráficas)

    /// Un eje de dos años por meses: el que enseña Tendencias con «Todo el tiempo».
    private func etiquetaDelEje(_ identificador: String) -> String {
        SmartAxisHelper.formatAxisLabel(
            for: octubre2024,
            startDate: Date(timeIntervalSince1970: 1_701_432_000),   // 1-dic-2023
            endDate: Date(timeIntervalSince1970: 1_764_590_400),     // 1-dic-2025
            forceGrouping: .month,
            locale: Locale(identifier: identificador)
        )
    }

    @Test(arguments: ["en_US", "en_GB"])
    func eje_enIngles_elMesVaConMayuscula(_ identificador: String) {
        #expect(etiquetaDelEje(identificador) == "Oct 2024")
    }

    @Test func eje_enEspanol_sigueEnMinuscula() {
        #expect(etiquetaDelEje("es_PE") == "oct 2024")
    }

    @Test(arguments: ["pt_BR", "de_DE", "fr_FR"])
    func eje_otrosIdiomas_noCambian(_ identificador: String) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: identificador)
        formatter.setLocalizedDateFormatFromTemplate("MMMyyyy")
        let comoAntes = formatter.string(from: octubre2024).lowercased().replacing(".", with: "")
        #expect(etiquetaDelEje(identificador) == comoAntes)
    }

    @Test func soloElInglesConservaLaMayuscula() {
        #expect(SmartAxisHelper.chartDateCased("Okt. 2024", locale: Locale(identifier: "de_DE")) == "okt 2024")
        #expect(SmartAxisHelper.chartDateCased("Oct 2024", locale: Locale(identifier: "en_US")) == "Oct 2024")
    }
}
