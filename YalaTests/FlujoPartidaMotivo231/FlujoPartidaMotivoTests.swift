//
//  FlujoPartidaMotivoTests.swift
//  YalaTests / FlujoPartidaMotivo231
//
//  Opción A de la card «Flujo de caja: elegir cómo se enseña la partida del mes» (Jürgen, 6-dic-2026): en el detalle del
//  mes, la fila de la partida nombra su motivo en vez de «Ajustes de saldo». Un motivo → su nombre; varios → «Otros
//  movimientos del saldo» y el reparto a un toque; sin desglose → «Ajustes de saldo». La cifra no cambia nunca.
//

import Foundation
import Testing

@testable import Yala


@MainActor
@Suite("Flujo de caja · la partida nombra su motivo")
struct FlujoPartidaMotivoLogicaTests {

    /// Un mes cerrado que no cuadra por `diferencia`, con la partida que dio el motor (o ninguna).
    private func mes(diferencia: Double, partida: FlujoPartidaDeSaldo.Partida?) -> CashFlowMonth {
        CashFlowMonth(
            monthKey: "2026-11", date: Date(timeIntervalSince1970: 1_793_000_000), isPast: true, isCurrent: false,
            incomeLines: [], expenseLines: [], otherExpenses: nil, otherIncome: nil,
            totalIncome: 3_000, totalExpense: 2_000, netFlow: 1_000,
            accumulatedBalance: 11_000 + diferencia, openingBalance: 10_000, balanceAdjustment: partida,
            realIncome: 3_000, realExpense: 2_000
        )
    }

    private func partida(ajustes: Double = 0, transferencias: Double = 0, grupos: Double = 0, tipo: Double = 0)
        -> FlujoPartidaDeSaldo.Partida {
        FlujoPartidaDeSaldo.Partida(
            ajustes: ajustes, transferencias: transferencias, grupos: grupos, tipoDeCambio: tipo
        )
    }

    // MARK: - Un motivo solo: la fila lleva su nombre

    @Test(arguments: [
        (FlujoPartidaDeSaldo.Motivo.ajustes, "Ajustes de saldo"),
        (.transferencias, "Transferencias con cuentas que no suman"),
        (.grupos, "Parte de gastos de grupo que no es tuya"),
        (.prestamos, "Préstamos que tu saldo ya cuenta"),
        (.tipoDeCambio, "Tipo de cambio"),
    ])
    func unMotivoSolo_laFilaLlevaSuNombre(_ motivo: FlujoPartidaDeSaldo.Motivo, _ esperado: String) throws {
        var p = FlujoPartidaDeSaldo.Partida()
        switch motivo {
        case .ajustes: p.ajustes = -592.03
        case .transferencias: p.transferencias = -592.03
        case .grupos: p.grupos = -592.03
        case .ventas: p.ventas = -592.03
        case .devoluciones: p.devoluciones = -592.03
        case .prestamos: p.prestamos = -592.03
        case .tipoDeCambio: p.tipoDeCambio = -592.03
        }
        let h = FlujoDetalleMesLogica.historia(mes(diferencia: -592.03, partida: p))
        #expect(h.partida == p)
        let rotulo = FlujoPartidaMotivoLogica.rotulo(h.partida)
        #expect(rotulo == .motivo(motivo))
        #expect(Self.es(rotulo) == esperado)
        // La cifra de la fila es la de siempre.
        #expect(abs((h.ajuste ?? 0) - (-592.03)) < 0.005)
        #expect(FlujoPartidaMotivoLogica.reparto(h.partida) == [.init(motivo: motivo, importe: -592.03)])
    }

    // MARK: - Varios: «Otros movimientos del saldo» y el reparto, de mayor a menor

    @Test func variosMotivos_otrosMovimientos_conElRepartoPorPeso() {
        let p = partida(transferencias: 1.30, grupos: 0, tipo: -790.35)
        let h = FlujoDetalleMesLogica.historia(mes(diferencia: p.total, partida: p))
        let rotulo = FlujoPartidaMotivoLogica.rotulo(h.partida)
        #expect(rotulo == .varios)
        #expect(Self.es(rotulo) == "Otros movimientos del saldo")
        let reparto = FlujoPartidaMotivoLogica.reparto(h.partida)
        #expect(reparto.map(\.motivo) == [.tipoDeCambio, .transferencias], "El de más peso, primero; el cero no sale.")
        #expect(abs(reparto.map(\.importe).reduce(0, +) - (h.ajuste ?? .nan)) < 0.005, "El reparto suma la fila.")
    }

    @Test func losCuatroMotivos_salenTodos_yANigualPesoEnElOrdenFijo() {
        let p = partida(ajustes: 50, transferencias: -50, grupos: 200, tipo: -10)
        let reparto = FlujoPartidaMotivoLogica.reparto(p)
        #expect(reparto.map(\.motivo) == [.grupos, .ajustes, .transferencias, .tipoDeCambio])
        #expect(FlujoPartidaMotivoLogica.rotulo(p) == .varios)
    }

    // MARK: - Sin desglose: el nombre de siempre

    @Test func sinPartida_dice_ajustesDeSaldo() {
        let h = FlujoDetalleMesLogica.historia(mes(diferencia: 120, partida: nil))
        #expect(h.ajuste != nil)
        #expect(FlujoPartidaMotivoLogica.rotulo(h.partida) == .generico)
        #expect(FlujoPartidaMotivoLogica.texto(.generico) == L10n.FlujoDetalleMes.ajustes)
        #expect(FlujoPartidaMotivoLogica.reparto(h.partida).isEmpty)
    }

    @Test func motivosQueSePintanComoCero_noCuentan() {
        let p = partida(transferencias: 0.001, tipo: 84)
        #expect(FlujoPartidaMotivoLogica.rotulo(p) == .motivo(.tipoDeCambio))
    }

    /// Un mes que cuadra no enseña fila, tenga lo que tenga la partida: la historia no la pasa.
    @Test func sinFila_noHayPartida() {
        let h = FlujoDetalleMesLogica.historia(mes(diferencia: 0, partida: partida(tipo: 0)))
        #expect(h.ajuste == nil)
        #expect(h.partida == nil)
    }

    // MARK: - El total no cambia

    /// Lo que ya cuadraba sigue cuadrando: «empezaste + entró − salió + fila = terminas», con cualquier rótulo.
    @Test(arguments: [
        FlujoPartidaDeSaldo.Partida(ajustes: 0, transferencias: 0, grupos: 0, tipoDeCambio: -592.03),
        FlujoPartidaDeSaldo.Partida(ajustes: 50, transferencias: -300, grupos: 200, tipoDeCambio: 0),
        FlujoPartidaDeSaldo.Partida(ajustes: 10, transferencias: 20, grupos: 30, tipoDeCambio: 40),
    ])
    func elTotalDelMes_noCambia(_ p: FlujoPartidaDeSaldo.Partida) throws {
        let h = FlujoDetalleMesLogica.historia(mes(diferencia: p.total, partida: p))
        let empezaste = try #require(h.empezaste)
        let terminas = try #require(h.terminas)
        let fila = try #require(h.ajuste)
        #expect(abs(fila - p.total) < 0.005)
        #expect(abs(empezaste + h.entro.total - h.salio.total + fila - terminas) < 0.005)
    }

    private static func es(_ rotulo: FlujoPartidaMotivoLogica.Rotulo) -> String {
        let path = Bundle.main.path(forResource: "es", ofType: "lproj") ?? ""
        let bundle = Bundle(path: path) ?? .main
        let resolution = LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: "es"))
        switch rotulo {
        case .motivo(let m):
            let clave = "flujoPartidaMotivo.\(FlujoPartidaMotivoLogica.clave(m))"
            return L10n.FlujoPartidaMotivo.string(clave, resolution: resolution)
        case .varios:
            return L10n.FlujoPartidaMotivo.string("flujoPartidaMotivo.several", resolution: resolution)
        case .generico:
            return L10n.FlujoDetalleMes.string("flujoDetalleMes.adjustment", resolution: resolution)
        }
    }
}

@MainActor
@Suite("Flujo de caja · la partida nombra su motivo · textos en los 16 idiomas")
struct FlujoPartidaMotivoTextosTests {

    static let locales = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl",
                          "pt-BR", "pt-PT", "pt", "zh-Hans"]
    static let claves = ["adjustments", "transfers", "groups", "loans", "exchangeRate", "several",
                         "showBreakdown", "hideBreakdown"].map { "flujoPartidaMotivo.\($0)" }

    nonisolated static func repoRoot(file: StaticString = #filePath) -> URL {
        URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    static func table(_ locale: String) throws -> [String: String] {
        let url = repoRoot().appending(path: "Yala/Resources/\(locale).lproj/FlujoPartidaMotivo.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(plist as? [String: String])
    }

    @Test(arguments: locales)
    func cadaIdioma_tieneCadaClave_conTexto(_ locale: String) throws {
        let textos = try Self.table(locale)
        #expect(Set(textos.keys) == Set(Self.claves), "\(locale): claves distintas.")
        for (clave, valor) in textos {
            #expect(!valor.trimmingCharacters(in: .whitespaces).isEmpty, "\(locale): \(clave) vacía.")
            #expect(!valor.contains("%"), "\(locale): \(clave) no lleva huecos.")
        }
    }

    @Test func alias_copianSuReferencia() throws {
        #expect(try Self.table("es-419") == Self.table("es"))
        #expect(try Self.table("pt") == Self.table("pt-BR"))
    }

    /// El motivo «Ajustes de saldo» dice lo mismo que la fila de siempre, en cada idioma.
    @Test(arguments: locales)
    func ajustes_diceLoMismoQueLaFilaDeSiempre(_ locale: String) throws {
        let url = Self.repoRoot().appending(path: "Yala/Resources/\(locale).lproj/FlujoDetalleMes.strings")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        let detalle = try #require(plist as? [String: String])
        #expect(try Self.table(locale)["flujoPartidaMotivo.adjustments"] == detalle["flujoDetalleMes.adjustment"])
    }

    @Test func cadaClaveDelCodigo_existe() {
        typealias T = L10n.FlujoPartidaMotivo
        var textos = [T.varios, T.verReparto, T.ocultarReparto]
        textos += FlujoPartidaDeSaldo.Motivo.allCases.map(T.motivo)
        for texto in textos {
            #expect(!texto.hasPrefix("flujoPartidaMotivo."), "Clave sin texto: \(texto)")
        }
        // «Lo que te devuelven de una venta» y «Devoluciones de tus gastos» viven en sus tablas (`LoteDinero3`,
        // `DevolucionesECalculo`).
        #expect(textos.count == Self.claves.count + 2)
    }

    @Test(arguments: locales)
    func laApp_resuelveLaTabla(_ locale: String) throws {
        let path = try #require(Bundle.main.path(forResource: locale, ofType: "lproj"), "\(locale).lproj no está.")
        let bundle = try #require(Bundle(path: path))
        let resolution = LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: locale))
        let texto = L10n.FlujoPartidaMotivo.string("flujoPartidaMotivo.exchangeRate", resolution: resolution)
        #expect(texto == (try Self.table(locale)["flujoPartidaMotivo.exchangeRate"]))
    }
}

/// El detalle del mes pinta la fila nueva, y no vuelve el rótulo fijo.
@Suite("Flujo de caja · la partida nombra su motivo · cableado")
struct FlujoPartidaMotivoCableadoTests {

    private func source(_ path: String) throws -> String {
        let root = FlujoPartidaMotivoTextosTests.repoRoot()
        let text = try String(contentsOf: root.appending(path: path), encoding: .utf8)
        return text.split(separator: "\n").filter {
            !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//")
        }.joined(separator: "\n")
    }

    @Test func laHistoria_pintaLaFilaConMotivo() throws {
        let historia = try source("Yala/App/Views/Reports/CashFlow/DetalleMes/FlujoDetalleMesHistoriaView.swift")
        #expect(historia.contains("FlujoDetalleMesPartidaFila("))
        #expect(historia.contains("partida: historia.partida"))
        #expect(!historia.contains("L10n.FlujoDetalleMes.ajustes"), "Volvió el rótulo fijo a la historia.")
    }

    @Test func laFila_animaElRepartoDentroDeLaPestaña_yRespetaReducirMovimiento() throws {
        let fila = try source("Yala/App/Views/Reports/CashFlow/DetalleMes/FlujoDetalleMesPartidaFila.swift")
        #expect(fila.contains(".dsAnimation(DS.Animation.appear, value: expandido, reduceMotion: reduceMotion)"))
        #expect(!fila.contains("withAnimation"), "Dentro de una pestaña, withAnimation no anima nada.")
        #expect(fila.contains("forceSign: true"))
        #expect(fila.contains("value: total,"), "La fila enseña el total de la partida.")
    }
}
