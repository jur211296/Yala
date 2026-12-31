//
//  NombresDePeriodosTests.swift
//  YalaTests / RendimientoArreglosResto (YAL-913, lote 4)
//
//  La Comparativa guarda sus formateadores de fechas. Los textos tienen que ser, letra por letra, los de un formateador
//  recién hecho, en los 16 idiomas y aunque se mezclen idiomas, años y zonas horarias.
//

import Foundation
import Testing

@testable import Yala

@Suite("Arreglos del resto · nombres de los períodos en los 16 idiomas")
@MainActor
struct NombresDePeriodosTests {

    /// Los idiomas de la app (`knownRegions` del proyecto).
    static let idiomas = ["en", "en-GB", "es", "es-419", "es-ES", "es-AR", "pt", "pt-BR", "pt-PT", "fr", "it", "de",
                          "nl", "pl", "ja", "zh-Hans"]

    private static func calendario(_ zona: String) throws -> Calendar {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = try #require(TimeZone(identifier: zona))
        return calendario
    }

    private static func dia(_ año: Int, _ mes: Int, _ dia: Int, _ calendario: Calendar) throws -> Date {
        try #require(calendario.date(from: DateComponents(year: año, month: mes, day: dia)))
    }

    /// El texto corto, con un formateador nuevo cada vez: como se hacía antes.
    private static func corto(_ intervalo: DateInterval, año: Bool, _ calendario: Calendar, _ locale: Locale) -> String {
        let formatter = DateIntervalFormatter()
        formatter.locale = locale
        formatter.calendar = calendario
        formatter.timeZone = calendario.timeZone
        formatter.dateTemplate = año ? "dMMMy" : "dMMM"
        return formatter.string(from: intervalo.start, to: PeriodStepLogic.displayEnd(of: intervalo, calendar: calendario))
    }

    private static func mes(_ fecha: Date, año: Bool, _ calendario: Calendar, _ locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendario
        formatter.timeZone = calendario.timeZone
        if año {
            formatter.setLocalizedDateFormatFromTemplate("MMMMy")
        } else {
            formatter.dateFormat = "MMMM"
        }
        return formatter.string(from: fecha)
    }

    @Test("Tramos y meses se escriben igual que con un formateador nuevo")
    func textos_igualesQueAntes() throws {
        #expect(Set(Self.idiomas).count == 16)
        // Dos vueltas: la segunda sale entera de lo guardado. Los idiomas van por dentro, para que se mezclen.
        for _ in 0..<2 {
            for zona in ["America/Lima", "Asia/Tokyo"] {
                let calendario = try Self.calendario(zona)
                let ahora = try Self.dia(2026, 11, 7, calendario)
                for (año, conAño) in [(2026, false), (2025, true)] {
                    let tramo = DateInterval(
                        start: try Self.dia(año, 9, 28, calendario),
                        end: try Self.dia(año, 10, 6, calendario).addingTimeInterval(-1))
                    let enero = try Self.dia(año, 1, 15, calendario)
                    for idioma in Self.idiomas {
                        let locale = Locale(identifier: idioma)
                        let nombre = ComparativeLabelsLogic.name(
                            of: tramo, now: ahora, calendar: calendario, locale: locale)
                        #expect(nombre.column == Self.corto(tramo, año: conAño, calendario, locale), "\(idioma) \(zona)")
                        #expect(nombre.inSentence == ComparisonPhraseLogic.rangeText(
                            tramo, now: ahora, calendar: calendario, locale: locale), "\(idioma) \(zona)")
                        #expect(nombre.isDayRange)

                        let mes = ComparativeLabelsLogic.monthName(
                            of: enero, now: ahora, calendar: calendario, locale: locale)
                        #expect(mes.inSentence == Self.mes(enero, año: conAño, calendario, locale), "\(idioma) \(zona)")
                    }
                }
            }
        }
    }

    @Test("La Comparativa resuelve los dos nombres una vez por pasada")
    func comparativa_unaVezPorPasada() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(
            contentsOf: raiz.appendingPathComponent("Yala/App/Views/Reports/FinancialReportView.swift"), encoding: .utf8)
        // Las filas y la cabecera reciben los nombres hechos: solo los leen `nombresDePeriodos` y el botón de exportar.
        #expect(fuente.components(separatedBy: "comparedPeriodName").count - 1 == 3)
        #expect(fuente.contains("pivotTable(nombres)"))
        #expect(fuente.contains("comparisonHeader(nombres)"))
    }
}
