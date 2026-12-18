//
//  ConciliadorTarjetaPantallasTests.swift
//  YalaTests
//
//  Las pantallas del conciliador en tarjetas de crédito (card YAL-566): la fila sale también en una tarjeta, el período
//  de una tarjeta con día de corte se rotula como ciclo («21 nov – 20 dic») y no como mes, y los textos nuevos están en
//  los 16 idiomas con los mismos huecos que el español. Cada regla nombra el mutante que la pone en rojo.
//

import Foundation
import Testing

@testable import Yala

struct ConciliadorTarjetaPantallasTests {

    // MARK: - Andamio

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func dia(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: 12)) ?? .distantPast
    }

    private static let repoRoot: URL = {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<3 { url.deleteLastPathComponent() }
        return url
    }()

    private static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: repoRoot.appending(path: ruta), encoding: .utf8)
    }

    // MARK: - Quién ve la fila

    /// Mutante: devolver la exclusión de tarjetas → una tarjeta activa no ofrece conciliar.
    @Test func laTarjetaActivaOfreceConciliar_laArchivadaYLaDeSistemaNo() {
        #expect(ConciliadorLogica.ofreceConciliar(esCuentaDeSistema: false, archivada: false))
        #expect(!ConciliadorLogica.ofreceConciliar(esCuentaDeSistema: false, archivada: true))
        #expect(!ConciliadorLogica.ofreceConciliar(esCuentaDeSistema: true, archivada: false))
    }

    // MARK: - El rótulo del período

    /// Mutante: `esMesCalendario` siempre `true` → el ciclo se rotularía «noviembre».
    @Test func unCicloNoEsUnMes_yUnMesSi() {
        let ciclo = ConciliadorTarjeta.periodo(que: Self.dia(2026, 12, 10), statementDay: 20, paymentDay: 10,
                                               calendar: Self.calendario)
        #expect(!ConciliadorLogica.esMesCalendario(ciclo, calendar: Self.calendario))
        let mes = ConciliadorLogica.mes(de: Self.dia(2026, 11, 10), calendar: Self.calendario)
        #expect(ConciliadorLogica.esMesCalendario(mes, calendar: Self.calendario))
    }

    /// Corte el 28 en un febrero de 28 días: el ciclo de marzo empieza el día 1 y aun así no es el mes entero.
    @Test func elCicloQueEmpiezaElDia1_tampocoEsElMes() {
        let ciclo = ConciliadorTarjeta.periodo(que: Self.dia(2027, 3, 10), statementDay: 28, paymentDay: 10,
                                               calendar: Self.calendario)
        #expect(Self.calendario.component(.day, from: ciclo.start) == 1)
        #expect(!ConciliadorLogica.esMesCalendario(ciclo, calendar: Self.calendario))
    }

    /// «21 nov – 20 dic»: los dos extremos del ciclo, el último el día de corte (no el día siguiente).
    @Test func elRangoDelCiclo_vaDelDiaSiguienteAlCorteHastaElCorte() {
        let ciclo = ConciliadorTarjeta.periodo(que: Self.dia(2026, 12, 10), statementDay: 20, paymentDay: 10,
                                               calendar: Self.calendario)
        let es = Locale(identifier: "es_PE")
        let extremos = ConciliadorTexto.extremos(ciclo, locale: es, calendar: Self.calendario)
        #expect(extremos.desde.hasPrefix("21"))
        #expect(extremos.hasta.hasPrefix("20"))
        let rango = ConciliadorTexto.rango(ciclo, locale: es, calendar: Self.calendario, ahora: Self.dia(2026, 12, 17))
        #expect(rango.contains("21") && rango.contains("20"))
        #expect(!rango.contains("2026"), "Un ciclo del año en curso no lleva año: «21 nov – 20 dic».")
    }

    /// Mutante: quitar el año del ciclo de otro año → el selector enseña dos «21 nov – 20 dic» que no se distinguen.
    @Test func elMismoCicloDelAnioPasado_llevaElAnio() {
        let ahora = Self.dia(2026, 12, 17)
        let elegibles = ConciliadorTarjeta.periodosElegibles(statementDay: 20, paymentDay: 10, ahora: ahora,
                                                             calendar: Self.calendario)
        let es = Locale(identifier: "es_PE")
        let rotulos = elegibles.map { ConciliadorTexto.rango($0, locale: es, calendar: Self.calendario, ahora: ahora) }
        #expect(Set(rotulos).count == rotulos.count, "Rótulos repetidos en el selector: \(rotulos)")
        let pasado = ConciliadorTarjeta.periodo(que: Self.dia(2025, 12, 10), statementDay: 20, paymentDay: 10,
                                                calendar: Self.calendario)
        #expect(ConciliadorTexto.rango(pasado, locale: es, calendar: Self.calendario, ahora: ahora).contains("2025"))
    }

    // MARK: - Textos

    @Test func losTextos_estanEnLos16Idiomas_conLosMismosHuecos() throws {
        let recursos = Self.repoRoot.appending(path: "Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path())
            .filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        func tabla(_ idioma: String) throws -> [String: String] {
            let url = recursos.appending(path: "\(idioma)/ConciliadorTarjeta.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String], "Falta la tabla en \(idioma)")
        }
        let regex = try NSRegularExpression(pattern: #"%(\d\$)?[@d]"#)
        func huecos(_ texto: String) -> [String] {
            let rango = NSRange(texto.startIndex..., in: texto)
            return regex.matches(in: texto, range: rango).compactMap { Range($0.range, in: texto).map { String(texto[$0]) } }
                .map { $0.replacingOccurrences(of: #"\d\$"#, with: "", options: .regularExpression) }.sorted()
        }
        let referencia = try tabla("es.lproj")
        for idioma in idiomas {
            let t = try tabla(idioma)
            #expect(t.count == L10n.ConciliadorTarjeta.claves.count, "Sobran o faltan claves en \(idioma)")
            for clave in L10n.ConciliadorTarjeta.claves {
                let completa = "conciliadorTarjeta.\(clave)"
                let valor = try #require(t[completa], "Falta \(clave) en \(idioma)")
                #expect(!valor.isEmpty)
                #expect(huecos(valor) == huecos(referencia[completa] ?? ""), "Otros huecos en \(clave) (\(idioma))")
            }
        }
    }

    @Test func elTexto_seLeeDeSuTabla() {
        #expect(L10n.ConciliadorTarjeta.ciclo != "conciliadorTarjeta.setup.cycle")
        #expect(L10n.ConciliadorTarjeta.marcaCuota(numero: 2, de: 6, compra: "PRUEBA TV").contains("PRUEBA TV"))
    }

    // MARK: - Cableado

    /// Mutante: abrir la hoja con `mesPorDefecto` → una tarjeta con corte arranca en el mes, no en su ciclo.
    @Test func laHoja_abreElConciliadorConElPeriodoDeLaTarjeta() throws {
        let hoja = try Self.codigo("Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift")
        #expect(hoja.contains("ConciliadorTarjeta.periodoPorDefecto("))
        #expect(!hoja.contains("esTarjetaDeCredito: AccountType(rawValue: account.type) == .creditCard,\n            archivada"))
    }

    /// El resultado enseña las cuotas ya registradas y sigue a la moneda elegida; «Listo» cierra por línea.
    @Test func lasPantallas_usanLoDeCadaLinea() throws {
        let resultado = try Self.codigo("Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift")
        #expect(resultado.contains("cuotasRegistradas"))
        #expect(resultado.contains("modelo.saldoFinal(resultado)"))
        let listo = try Self.codigo("Yala/App/Views/Accounts/Conciliador/ConciliadorListoView.swift")
        #expect(listo.contains("modelo.ajustar(linea:"))
    }
}
