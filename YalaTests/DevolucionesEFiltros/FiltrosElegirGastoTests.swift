//
//  FiltrosElegirGastoTests.swift
//  YalaTests
//
//  Los filtros de «Elige el gasto» (devoluciones, propuesta E, pieza 5; YAL-924): cada uno, sus combinaciones con el
//  texto y entre sí, los límites de las fechas y del monto, y que no tocan los filtros de la sesión ni guardan nada.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · filtros de elegir el gasto", .serialized)
struct FiltrosElegirGastoTests {
    typealias Periodo = PeriodoElegirGastoLogic.Periodo
    typealias Filtros = ElegirGastoLogic.Filtros

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima")!
        return c
    }()
    fileprivate static let ahora = dia(12, 30, hora: 18)

    fileprivate static func dia(_ mes: Int, _ dia: Int, hora: Int = 12, minuto: Int = 0, anio: Int = 2026) -> Date {
        calendario.date(from: DateComponents(year: anio, month: mes, day: dia, hour: hora, minute: minuto))!
    }

    @MainActor
    private final class Escenario {
        let context: ModelContext
        let visa = Account(name: "Visa", currencyCode: "PEN", colorHex: "#3D36B3", iconName: "creditcard", type: "credit")
        let visaUSD = Account(name: "Visa USD", currencyCode: "USD", colorHex: "#3D36B3", iconName: "creditcard", type: "credit")
        let sueldo = Account(name: "Cuenta sueldo", currencyCode: "PEN", colorHex: "#00AA88", iconName: "banknote", type: "checking")
        let vacia = Account(name: "Sin gastos", currencyCode: "PEN", colorHex: "#00AA88", iconName: "banknote", type: "checking")
        let comida = Yala.Category(name: "Alimentación", colorHex: "#22C55E", isIncome: false)
        let casa = Yala.Category(name: "Casa", colorHex: "#FF9900", isIncome: false)
        let delivery: Subcategory
        let mercado: Subcategory
        let viaje = Tag(name: "Viaje")

        init() throws {
            context = try makeTestContext()
            visaUSD.parentAccountID = visa.shortcutID
            delivery = Subcategory(name: "Delivery", category: comida)
            mercado = Subcategory(name: "Mercado", category: comida)
            for modelo in [visa, visaUSD, sueldo, vacia] { context.insert(modelo) }
            context.insert(comida)
            context.insert(casa)
            context.insert(delivery)
            context.insert(mercado)
            context.insert(viaje)
            delivery.need = .optional
            mercado.need = .essential

            gasto("Delivery de diciembre", -100, dia(12, 30), visa, comida, delivery)
            gasto("Delivery de octubre", -98.5, dia(10, 17), visa, comida, delivery)
            gasto("Delivery caro de octubre", -180, dia(10, 20), sueldo, comida, delivery)
            gasto("Mercado de octubre", -101, dia(10, 3), sueldo, comida, mercado)
            gasto("Comida suelta", -20, dia(11, 2), sueldo, comida, nil)
            gasto("Luz", -60, dia(9, 1, hora: 0), sueldo, casa, nil)
            gasto("Delivery en Miami", -100, dia(10, 10), visaUSD, comida, delivery, divisa: "USD")
            try context.save()
        }

        func gasto(_ nota: String, _ importe: Double, _ fecha: Date, _ cuenta: Account, _ categoria: Yala.Category,
                   _ subcategoria: Subcategory?, divisa: String = "PEN") {
            context.insert(TransactionItem(
                date: fecha, amount: importe, currencyCode: divisa, note: nota, category: categoria,
                subcategory: subcategoria, account: cuenta, amountInPreferredCurrency: importe,
                preferredCurrencyCode: "PEN"))
        }

        var principales: [PersistentIdentifier: Account] {
            ElegirGastoLogic.principales([visa, visaUSD, sueldo, vacia])
        }

        func candidatos() throws -> [ElegirGastoLogic.Candidato] {
            try ElegirGastoLogic.leer(context).map { tx in
                ElegirGastoLogic.candidato(
                    tx, preferida: "PEN", etiquetas: [],
                    etiquetaIDs: tx.note == "Luz" ? [viaje.id] : [],
                    cuenta: tx.account.flatMap { principales[$0.persistentModelID] },
                    converter: MockCurrencyConverter(fixedRate: 4), ahora: FiltrosElegirGastoTests.ahora)
            }
        }

        func notas(_ texto: String = "", _ cambios: (inout Filtros) -> Void) throws -> [String] {
            var filtros = Filtros(divisaBase: "PEN")
            cambios(&filtros)
            return ElegirGastoLogic.buscar(
                try candidatos(), .init(texto: texto, filtros: filtros), ahora: FiltrosElegirGastoTests.ahora,
                calendar: FiltrosElegirGastoTests.calendario).compactMap(\.nota)
        }
    }

    private static func monto(
        _ tipo: ElegirGastoLogic.Monto.Tipo, _ a: String, _ b: String = "", region: String = "es_PE"
    ) -> ElegirGastoLogic.Monto {
        var monto = ElegirGastoLogic.Monto()
        monto.tipo = tipo
        monto.textoA = a
        monto.textoB = b
        monto.leer(locale: Locale(identifier: region))
        return monto
    }

    // MARK: - El caso del encargo y las combinaciones

    @Test func delivery_conOctubreYCercaDe100_encuentraElDeOctubre() throws {
        let e = try Escenario()
        #expect(try e.notas("delivery") {
            $0.periodo = .mes(.init(anio: 2026, mes: 10))
            $0.monto = Self.monto(.cerca, "100")
        } == ["Delivery de octubre"])
    }

    @Test func cadaFiltroQueSeSumaRecorta_yQuitarloDevuelve() throws {
        let e = try Escenario()
        let octubre = Periodo.mes(.init(anio: 2026, mes: 10))
        #expect(try e.notas { $0.periodo = octubre }.count == 4)
        #expect(try e.notas { $0.periodo = octubre; $0.cuentas = [e.sueldo.persistentModelID] }
            == ["Delivery caro de octubre", "Mercado de octubre"])
        #expect(try e.notas {
            $0.periodo = octubre
            $0.cuentas = [e.sueldo.persistentModelID]
            $0.necesidades = [.essential]
        } == ["Mercado de octubre"])
        #expect(try e.notas("delivery") {
            $0.periodo = octubre
            $0.cuentas = [e.sueldo.persistentModelID]
            $0.necesidades = [.essential]
        }.isEmpty)
        #expect(try e.notas { $0.limpiar() }.count == 7)
    }

    @Test func dentroDeUnFiltroSeSumanLasOpciones() throws {
        let e = try Escenario()
        #expect(try e.notas { $0.cuentas = [e.visa.persistentModelID, e.sueldo.persistentModelID] }.count == 7)
        #expect(try e.notas { $0.necesidades = [.optional, .essential] }.count == 5)
    }

    @Test func laTarjeta_traeTambienSuLineaEnDolares() throws {
        let e = try Escenario()
        #expect(try e.notas { $0.cuentas = [e.visa.persistentModelID] }
            == ["Delivery de diciembre", "Delivery de octubre", "Delivery en Miami"])
    }

    // MARK: - Categorías

    @Test func categoriaEntera_incluyeLoQueNoTieneSubcategoria() throws {
        let e = try Escenario()
        #expect(try e.notas { $0.alternarCategoria(e.comida.persistentModelID) }.contains("Comida suelta"))
        #expect(try e.notas { $0.alternarCategoria(e.comida.persistentModelID) }.count == 6)
    }

    @Test func subcategoria_dejaSoloEsa_yAlQuitarlaVuelveLaCategoriaEntera() throws {
        let e = try Escenario()
        let (comida, mercado) = (e.comida.persistentModelID, e.mercado.persistentModelID)
        #expect(try e.notas {
            $0.alternarCategoria(comida)
            $0.alternarSubcategoria(mercado, de: comida)
        } == ["Mercado de octubre"])
        #expect(try e.notas {
            $0.alternarCategoria(comida)
            $0.alternarSubcategoria(mercado, de: comida)
            $0.alternarSubcategoria(mercado, de: comida)
        }.count == 6)
        // Otra categoría entera no se pierde por haber elegido una subcategoría.
        #expect(try e.notas {
            $0.alternarCategoria(comida)
            $0.alternarSubcategoria(mercado, de: comida)
            $0.alternarCategoria(e.casa.persistentModelID)
        } == ["Mercado de octubre", "Luz"])
    }

    // MARK: - Período

    private func tramo(_ periodo: Periodo) -> PeriodoElegirGastoLogic.Tramo {
        PeriodoElegirGastoLogic.tramo(periodo, ahora: Self.ahora, calendar: Self.calendario)
    }

    @Test func losDiasSeCuentanEnteros() {
        for (periodo, primero) in [(Periodo.hoy, 30), (.ultimos7, 24), (.ultimos30, 1)] {
            let t = tramo(periodo)
            #expect(t.contiene(Self.dia(12, primero, hora: 0)), "\(periodo)")
            #expect(!t.contiene(Self.dia(12, primero, hora: 0).addingTimeInterval(-1)), "\(periodo)")
            #expect(t.contiene(Self.dia(12, 30, hora: 23, minuto: 59)), "\(periodo)")
            #expect(!t.contiene(Self.dia(12, 31, hora: 0)), "\(periodo)")
        }
    }

    /// Un gasto del día 1 a medianoche cae en su mes y solo en ese.
    @Test func elDiaUnoAMedianoche_esDeUnSoloMes() {
        let medianoche = Self.dia(10, 1, hora: 0)
        #expect(tramo(.mes(.init(anio: 2026, mes: 10))).contiene(medianoche))
        #expect(!tramo(.mes(.init(anio: 2026, mes: 9))).contiene(medianoche))
        #expect(!tramo(.mes(.init(anio: 2025, mes: 10))).contiene(medianoche))
        #expect(tramo(.mes(.init(anio: 2026, mes: 12))).contiene(Self.dia(12, 31, hora: 23)))
        #expect(tramo(.esteAnio).contiene(Self.dia(1, 1, hora: 0)))
        #expect(!tramo(.esteAnio).contiene(Self.dia(1, 1, hora: 0, anio: 2027)))
    }

    @Test func rango_incluyeLosDosDias_admiteUnoSolo_yAlReves() {
        let (a, b) = (Self.dia(10, 3, hora: 15), Self.dia(10, 17, hora: 9))
        for periodo in [Periodo.rango(desde: a, hasta: b), .rango(desde: b, hasta: a)] {
            let t = tramo(periodo)
            #expect(t.contiene(Self.dia(10, 3, hora: 0)) && t.contiene(Self.dia(10, 17, hora: 23)))
            #expect(!t.contiene(Self.dia(10, 2, hora: 23)) && !t.contiene(Self.dia(10, 18, hora: 0)))
        }
        #expect(tramo(.rango(desde: a, hasta: nil)).contiene(Self.dia(12, 31)))
        #expect(tramo(.rango(desde: nil, hasta: b)).contiene(Self.dia(1, 1, anio: 2020)))
        #expect(!Periodo.rango(desde: nil, hasta: nil).estaActivo)
    }

    @Test func meses_elActualYLosQueTienenGastos_delMasRecienteAlMasAntiguo() {
        let meses = PeriodoElegirGastoLogic.meses(
            de: [Self.dia(10, 1, hora: 0), Self.dia(10, 9), Self.dia(3, 2, anio: 2025)], ahora: Self.ahora,
            calendar: Self.calendario)
        #expect(meses == [.init(anio: 2026, mes: 12), .init(anio: 2026, mes: 10), .init(anio: 2025, mes: 3)])
    }

    // MARK: - Monto

    @Test(arguments: [
        (ElegirGastoLogic.Monto.Tipo.cerca, "100", "", [90, 100, 110], [89.99, 110.01]),
        (.mayor, "100", "", [100.01, 500], [100, 99.99]),
        (.menor, "100", "", [99.99, 1], [100, 100.01]),
        (.entre, "50", "80", [50, 80], [49.99, 80.01]),
        (.entre, "80", "50", [50, 80], [49.99, 80.01]),
        (.entre, "", "80", [1, 80], [80.01]),
        (.entre, "50", "", [50, 9_999], [49.99]),
    ])
    func limitesDelMonto(
        tipo: ElegirGastoLogic.Monto.Tipo, a: String, b: String, dentro: [Double], fuera: [Double]
    ) throws {
        let tope = try #require(Self.monto(tipo, a, b).tope)
        for valor in dentro { #expect(tope.contiene(valor), "\(tipo) \(valor)") }
        for valor in fuera { #expect(!tope.contiene(valor), "\(tipo) \(valor)") }
    }

    @Test func sinMontoEscrito_noFiltra() {
        for tipo in ElegirGastoLogic.Monto.Tipo.allCases {
            #expect(Self.monto(tipo, "").tope == nil, "\(tipo)")
            #expect(Self.monto(tipo, "abc").tope == nil, "\(tipo)")
        }
        #expect(Filtros(monto: Self.monto(.cerca, "")).activos == 0)
    }

    @Test func elMontoSeLeeComoLoEscribeLaPersona() {
        #expect(Self.monto(.mayor, "1,234.50").a == 1234.5)
        #expect(Self.monto(.mayor, "1,000").a == 1000)
        #expect(Self.monto(.mayor, "12,5").a == 12.5)
        #expect(Self.monto(.mayor, "12,50", region: "es_ES").a == 12.5)
        #expect(Self.monto(.mayor, "1.234,50", region: "es_ES").a == 1234.5)
        #expect(Self.monto(.mayor, "12.5", region: "es_ES").a == 12.5)
        #expect(Self.monto(.mayor, "1.2.3").a == nil)
    }

    /// 100 soles no son 100 dólares: el monto mira una moneda, la del ingreso o la elegida.
    @Test func elMontoMiraUnaMoneda() throws {
        let e = try Escenario()
        #expect(try e.notas("delivery") { $0.monto = Self.monto(.cerca, "100") }
            == ["Delivery de diciembre", "Delivery de octubre"])
        #expect(try e.notas("delivery") { $0.monto = Self.monto(.cerca, "100"); $0.divisa = "USD" }
            == ["Delivery en Miami"])
        #expect(try e.notas { $0.divisa = "USD" } == ["Delivery en Miami"])
        #expect(ElegirGastoLogic.divisaBase(ingreso: "USD", preferida: "PEN", disponibles: ["PEN", "USD"]) == "USD")
        #expect(ElegirGastoLogic.divisaBase(ingreso: "EUR", preferida: "PEN", disponibles: ["PEN", "USD"]) == "PEN")
        #expect(ElegirGastoLogic.divisaBase(ingreso: "EUR", preferida: "GBP", disponibles: ["USD"]) == "USD")
    }

    // MARK: - Opciones y contador

    @Test func seOfreceSoloLoQueTieneGastos_yLaTarjetaUnaVez() throws {
        let e = try Escenario()
        let o = ElegirGastoLogic.opciones(
            try ElegirGastoLogic.leer(e.context), candidatos: try e.candidatos(), principales: e.principales,
            etiquetas: [e.viaje.id: e.viaje], ahora: Self.ahora, calendar: Self.calendario)
        #expect(o.cuentas.map(\.nombre) == ["Cuenta sueldo", "Visa"])
        #expect(o.categorias.map(\.nombre) == ["Alimentación", "Casa"])
        #expect(o.categorias.first?.subcategorias.map(\.nombre) == ["Delivery", "Mercado"])
        #expect(o.etiquetas.map(\.nombre) == ["Viaje"])
        #expect(o.divisas == ["PEN", "USD"])
        #expect(o.meses.map(\.mes) == [12, 11, 10, 9])
        #expect(try e.notas { $0.etiquetas = [e.viaje.id] } == ["Luz"])
    }

    @Test func elContadorCuentaCadaFiltroUnaVez_yLimpiarConservaLaMonedaDelIngreso() throws {
        let e = try Escenario()
        var f = Filtros(divisaBase: "PEN")
        #expect(f.activos == 0)
        f.periodo = .hoy
        f.cuentas = [e.visa.persistentModelID, e.sueldo.persistentModelID]
        f.categorias = [e.comida.persistentModelID: []]
        f.necesidades = [.optional]
        f.etiquetas = [e.viaje.id]
        f.divisa = "USD"
        f.monto = Self.monto(.cerca, "100")
        #expect(f.activos == 7)
        #expect(!ElegirGastoLogic.Criterio(filtros: f).estaVacio)
        f.limpiar()
        #expect(f == Filtros(divisaBase: "PEN"))
        #expect(ElegirGastoLogic.Criterio(filtros: f).estaVacio)
    }

    // MARK: - No toca nada más

    @Test func filtrar_noCambiaLaSesionNiGuarda() throws {
        let e = try Escenario()
        let sesion = SessionState.shared
        func foto() -> [AnyHashable] {
            [sesion.selectedAccountIDs, sesion.selectedCategoryIDs, sesion.selectedSubcategoryIDs, sesion.selectedNeeds,
             sesion.selectedCurrencies, sesion.selectedPeriod, sesion.dataVersion]
        }
        let antes = foto()
        _ = try e.notas("delivery") {
            $0.periodo = .mes(.init(anio: 2026, mes: 10))
            $0.cuentas = [e.visa.persistentModelID]
            $0.categorias = [e.comida.persistentModelID: [e.delivery.persistentModelID]]
            $0.monto = Self.monto(.cerca, "100")
        }
        #expect(foto() == antes)
        #expect(!e.context.hasChanges)
    }

    /// La pantalla y su hoja tampoco conocen la sesión ni guardan: cerrar descarta los filtros con su estado.
    @Test func laPantallaNoUsaLaSesionNiGuarda() throws {
        for ruta in ["App/Views/Records/Devoluciones/ElegirGastoView.swift",
                     "App/Views/Records/Devoluciones/FiltrosElegirGastoView.swift",
                     "App/Logic/Devoluciones/ElegirGastoLogic.swift",
                     "App/Logic/Devoluciones/PeriodoElegirGastoLogic.swift"] {
            let codigo = try String(contentsOf: Self.repo.appendingPathComponent("Yala/\(ruta)"), encoding: .utf8)
            for prohibido in ["SessionState", "UserDefaults", "AppStorage", ".save()"] {
                #expect(!codigo.contains(prohibido), "\(ruta) usa \(prohibido)")
            }
        }
    }

    // MARK: - Textos

    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    @Test func nombresDeLasFichas() throws {
        let e = try Escenario()
        let opciones = ElegirGastoLogic.opciones(
            try ElegirGastoLogic.leer(e.context), candidatos: try e.candidatos(), principales: e.principales,
            etiquetas: [:], ahora: Self.ahora, calendar: Self.calendario)
        var f = Filtros(divisaBase: "PEN")
        #expect(NombresDeFiltrosDeGasto.cuentas(f, opciones) == nil)
        f.cuentas = [e.visa.persistentModelID, e.sueldo.persistentModelID]
        f.categorias = [e.comida.persistentModelID: [e.mercado.persistentModelID], e.casa.persistentModelID: []]
        #expect(NombresDeFiltrosDeGasto.cuentas(f, opciones) == "Cuenta sueldo +1")
        #expect(NombresDeFiltrosDeGasto.categorias(f, opciones) == "Mercado +1")
        #expect(NombresDeFiltrosDeGasto.monto(Self.monto(.cerca, "100")) { "S/ \($0)" }?.contains("S/ 100.0") == true)
        #expect(NombresDeFiltrosDeGasto.monto(Self.monto(.cerca, "")) { "S/ \($0)" } == nil)
        let mes = NombresDeFiltrosDeGasto.periodo(
            .mes(.init(anio: 2025, mes: 10)), ahora: Self.ahora, calendar: Self.calendario)
        #expect(mes.contains("2025"))
    }

    @Test func textos_enLosDieciseisIdiomas() throws {
        func tabla(_ idioma: String) throws -> [String: String] {
            let url = Self.repo.appendingPathComponent("Yala/Resources/\(idioma).lproj/DevolucionesEFiltrosIphone.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String], "No se lee \(idioma)")
        }
        func huecos(_ texto: String) -> [String] {
            texto.matches(of: /%(\d\$)?[@d]/).map { String($0.output.0) }.sorted()
        }
        let base = try tabla("es-419")
        #expect(base.count == 31)
        for idioma in ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR",
                       "pt-PT", "pt", "zh-Hans"] {
            let textos = try tabla(idioma)
            #expect(Set(textos.keys) == Set(base.keys), "\(idioma)")
            for (clave, valor) in textos {
                #expect(!valor.isEmpty && huecos(valor) == huecos(base[clave] ?? ""), "\(idioma) · \(clave)")
            }
        }
    }
}
