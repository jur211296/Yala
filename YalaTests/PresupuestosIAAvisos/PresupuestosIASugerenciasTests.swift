//
//  PresupuestosIASugerenciasTests.swift
//  YalaTests
//
//  Presupuestos y avisos con IA 2.4, lote 3: las propuestas de la IA. Ningún límite cambia sin «Usar»; los meses pasados
//  no cambian al usar una sugerencia; «Ahora no» hasta el mes siguiente; «Crear 2 y ajustar 1»; sin Pro no se llama al
//  servidor; sin la tarea desplegada no se rompe nada; y lo que viaja en privado y en la nube.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

/// Un cliente de IA que cuenta las llamadas y contesta lo que se le pide.
private final class ClienteContador: ClienteSugerenciasPresupuesto {
    var llamadas = 0
    var ultima: PresupuestosIAPeticion?
    var respuesta: Result<PresupuestosIARespuesta, Error>

    init(_ respuesta: Result<PresupuestosIARespuesta, Error>) { self.respuesta = respuesta }

    func pedir(_ peticion: PresupuestosIAPeticion) async throws -> PresupuestosIARespuesta {
        llamadas += 1
        ultima = peticion
        return try respuesta.get()
    }
}

/// Lo que devuelve un gateway sin la tarea desplegada: 404/400 de tarea desconocida.
private struct TareaDesconocida: Error {}

@MainActor
@Suite(.serialized)
struct PresupuestosIASugerenciasTests {

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func fecha(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .now
    }

    private static let hoy = fecha(2026, 12, 10)

    private static func mes(_ n: Int, total: Double, limite: Double = 900) -> MesDelPresupuesto {
        MesDelPresupuesto(inicio: fecha(2026, n, 1, 0), total: total,
                          acumuladoPorDia: (1...30).map { Double($0) * total / 30 }, limite: limite)
    }

    private static func ajuste(_ id: UUID = UUID()) -> CandidataPresupuesto {
        CandidataPresupuesto(id: "a-\(id.uuidString)", clase: .ajuste, nombre: "Comida fuera", monto: 1_050,
                             limiteActual: 900, currencyCode: "PEN", totalesPorMes: [1_040, 1_040], budgetID: id)
    }

    // MARK: - Candidatas

    @Test("ajuste: hace falta 2 meses, y solo si lo típico se sale del límite más de un 10 %")
    func ajuste_reglas() {
        let id = UUID()
        #expect(PresupuestosIACandidatas.ajuste(nombre: "x", budgetID: id, limite: 900, currencyCode: "PEN",
                                                meses: [Self.mes(11, total: 1_040)]) == nil)
        let c = PresupuestosIACandidatas.ajuste(nombre: "x", budgetID: id, limite: 900, currencyCode: "PEN",
                                                meses: [Self.mes(10, total: 1_040), Self.mes(11, total: 1_040)])
        #expect(c?.monto == 1_050)
        #expect(c?.limiteActual == 900)
        #expect(PresupuestosIACandidatas.ajuste(nombre: "x", budgetID: id, limite: 900, currencyCode: "PEN",
                                                meses: [Self.mes(10, total: 950), Self.mes(11, total: 950)]) == nil)
    }

    @Test("lo típico lleva «≈» solo si en buena parte salió de una tasa aproximada")
    func ajuste_marcaDeAproximado() {
        func meses(dudosoPorMes: Double) -> [MesDelPresupuesto] {
            [Self.mes(10, total: 1_040), Self.mes(11, total: 1_040)].map { var m = $0; m.dudoso = dudosoPorMes; return m }
        }
        func marca(_ dudosoPorMes: Double) -> Bool? {
            PresupuestosIACandidatas.ajuste(nombre: "x", budgetID: UUID(), limite: 900, currencyCode: "PEN",
                                            meses: meses(dudosoPorMes: dudosoPorMes))?.esAproximado
        }
        // 80 dudosos sobre 2.080 mostrados: 3,8 %, sin marca (sobre el límite de 900 sería 8,9 % y marcaría; con
        // «hay algo dudoso», también).
        #expect(marca(40) == false)
        // 200 sobre 2.080: 9,6 %, con marca.
        #expect(marca(100) == true)
        #expect(marca(0) == false)
    }

    @Test("«Crear 2 y ajustar 1»: el botón sale de lo marcado")
    func crearDosYAjustarUno() {
        let nuevos = PresupuestosIACandidatas.nuevos([
            .init(subcategoryID: UUID(), nombre: "Taxis y apps", totalesPorMes: [180, 180, 180]),
            .init(subcategoryID: UUID(), nombre: "Supermercado", totalesPorMes: [450, 450, 450]),
            .init(subcategoryID: UUID(), nombre: "Una vez", totalesPorMes: [0, 0, 300]),
        ], gastoTipicoDelMes: 1_670, currencyCode: "PEN")
        #expect(nuevos.map(\.nombre) == ["Supermercado", "Taxis y apps"])
        let cuenta = PresupuestosIACandidatas.cuenta(nuevos + [Self.ajuste()])
        #expect(cuenta.crear == 2)
        #expect(cuenta.ajustar == 1)
        #expect(PresupuestosIAAvisosText.ParaTi.boton(crear: 2, ajustar: 1)
                != PresupuestosIAAvisosText.ParaTi.boton(crear: 1, ajustar: 2))
    }

    @Test("«Presupuestos para ti»: con menos de un mes, vacío explicado; con uno, solo nuevos")
    func listaSegunHistoria() {
        let nuevo = CandidataPresupuesto(id: "n-1", clase: .nuevo, nombre: "Taxis", monto: 180, limiteActual: nil,
                                         currencyCode: "PEN", totalesPorMes: [180])
        #expect(PresupuestosIACandidatas.lista(mesesCompletos: 0, ajustes: [Self.ajuste()], nuevos: [nuevo])
                == .failure(.pocaHistoria))
        #expect(PresupuestosIACandidatas.lista(mesesCompletos: 1, ajustes: [Self.ajuste()], nuevos: [nuevo])
                == .success([nuevo]))
        #expect(PresupuestosIACandidatas.lista(mesesCompletos: 2, ajustes: [], nuevos: []) == .failure(.nadaQueProponer))
    }

    // MARK: - «Ahora no»

    @Test("«Ahora no»: no se vuelve a proponer hasta el 1 del mes siguiente")
    func ahoraNo_hastaEnero() {
        let d = makeIsolatedDefaults()
        let pospuestas = SugerenciasPospuestas(defaults: d)
        pospuestas.posponer("a-x", now: Self.hoy, calendar: Self.calendario)
        #expect(pospuestas.estaPospuesta("a-x", now: Self.hoy))
        #expect(pospuestas.estaPospuesta("a-x", now: Self.fecha(2026, 12, 31, 23)))
        #expect(!pospuestas.estaPospuesta("a-x", now: Self.fecha(2027, 1, 1, 0)))
        #expect(!pospuestas.estaPospuesta("otra", now: Self.hoy))
        #expect(SugerenciasPospuestas.hasta(now: Self.hoy, calendar: Self.calendario) == Self.fecha(2027, 1, 1, 0))
    }

    // MARK: - «Usar»: el límite cambia desde el mes en curso, los meses pasados no

    @Test("«Usar»: cambia el límite desde este mes y los meses pasados conservan el suyo")
    func usar_mesesPasadosNoCambian() throws {
        let context = try makeTestContext()
        let d = makeIsolatedDefaults()
        let limites = LimitesAnterioresDelPresupuesto(defaults: d)
        let budget = Budget(currencyCode: "PEN", limitAmount: 900, name: "Comida fuera")
        context.insert(budget)
        try context.save()

        #expect(AplicarSugerencia.usar(1_050, en: budget, context: context, now: Self.hoy, calendar: Self.calendario,
                                       limites: limites))
        #expect(budget.limitAmount == 1_050)
        #expect(limites.limite(de: budget.id, enElMes: Self.fecha(2026, 11, 15), calendar: Self.calendario) == 900)
        #expect(limites.limite(de: budget.id, enElMes: Self.fecha(2026, 9, 15), calendar: Self.calendario) == 900)
        #expect(limites.limite(de: budget.id, enElMes: Self.hoy, calendar: Self.calendario) == nil)
    }

    @Test("ningún límite cambia sin «Usar»: pedir sugerencias y evaluar avisos no tocan el presupuesto")
    func ningunLimiteCambiaSolo() async throws {
        let context = try makeTestContext()
        let budget = Budget(currencyCode: "PEN", limitAmount: 900, name: "Comida fuera")
        context.insert(budget)
        try context.save()
        let cliente = ClienteContador(.success(.init(suggestions: [.init(id: Self.ajuste(budget.id).id, reason: "x")],
                                                     advice: nil)))
        let servicio = PresupuestosIAServicio(cliente: cliente)
        await servicio.cargar(candidatas: [Self.ajuste(budget.id)], esPro: true, conPermiso: true, enLaNube: false)
        let tracker = BudgetAlertTracker(defaults: makeIsolatedDefaults())
        await AvisosInteligentesMotor.evaluarYEnviar(budgets: [budget], transacciones: [], ajuste: .none,
                                                     tracker: tracker, now: Self.hoy, calendar: Self.calendario,
                                                     enviar: { _, _ in true })
        #expect(budget.limitAmount == 900)
        #expect(!context.hasChanges)
    }

    // MARK: - Pro y gateway

    @Test("sin Pro: la línea hacia Pro y CERO llamadas al servidor")
    func sinPro_noLlama() async {
        let cliente = ClienteContador(.success(.init(suggestions: [], advice: nil)))
        let servicio = PresupuestosIAServicio(cliente: cliente)
        await servicio.cargar(candidatas: [Self.ajuste()], esPro: false, conPermiso: true, enLaNube: false)
        #expect(cliente.llamadas == 0)
        #expect(servicio.estado == .sinPro)
        await servicio.cargar(candidatas: [Self.ajuste()], esPro: true, conPermiso: false, enLaNube: false)
        #expect(cliente.llamadas == 0)
        #expect(servicio.estado == .sinPermiso)
        await servicio.cargar(candidatas: [Self.ajuste()], esPro: true, conPermiso: true, enLaNube: false)
        #expect(cliente.llamadas == 1)
    }

    @Test("Pro es Pro-only: la puerta de las sugerencias no se abre en Free")
    func puertaPro() {
        #expect(ProFeature.budgetSuggestionsAI.isProOnly)
    }

    @Test("sin la tarea desplegada (404/400) no se rompe nada: «aún no disponible»")
    func sinDesplegar() async {
        let cliente = ClienteContador(.failure(TareaDesconocida()))
        let servicio = PresupuestosIAServicio(cliente: cliente)
        await servicio.cargar(candidatas: [Self.ajuste()], esPro: true, conPermiso: true, enLaNube: false)
        #expect(cliente.llamadas == 1)
        #expect(servicio.estado == .noDisponible)
    }

    @Test("la IA no inventa: ids que no se mandaron, repetidos y razones vacías se descartan; la cifra es la calculada")
    func respuestaFiltrada() {
        let c = Self.ajuste()
        let r = PresupuestosIARespuesta(suggestions: [
            .init(id: "inventado", reason: "x"), .init(id: c.id, reason: "  Gastas más  "),
            .init(id: c.id, reason: "otra vez"), .init(id: "n-2", reason: " "),
        ], advice: nil)
        let s = PresupuestosIARespuestaLogica.sugerencias(r, candidatas: [c])
        #expect(s.count == 1)
        #expect(s.first?.porque == "Gastas más")
        #expect(s.first?.candidata.monto == 1_050)
    }

    @Test("privacidad: en iCloud privado no viajan comercios; con la cuenta en la nube, sí")
    func privacidad() throws {
        var c = Self.ajuste()
        c.comercios = ["Pardos", "La Lucha"]
        let privado = PresupuestosIAPeticion.armar([c], enLaNube: false, idioma: "es-PE")
        let nube = PresupuestosIAPeticion.armar([c], enLaNube: true, idioma: "es-PE")
        #expect(privado.candidates.first?.merchants == nil)
        #expect(nube.candidates.first?.merchants == ["Pardos", "La Lucha"])
        let json = String(decoding: try JSONEncoder().encode(privado), as: UTF8.self)
        #expect(!json.contains("Pardos"))
        #expect(privado.candidates.first?.monthlyTotals == [1_040, 1_040])
    }

    // MARK: - Tope

    @Test("tope: un aviso de cada clase por presupuesto y período, con la clave que barre la limpieza")
    func tope() {
        let tracker = BudgetAlertTracker(defaults: makeIsolatedDefaults())
        let id = UUID()
        #expect(tracker.avisosInteligentesEnviados(budgetID: id, periodKey: "2026-12").isEmpty)
        tracker.marcarAvisoInteligente("aPunto", budgetID: id, periodKey: "2026-12")
        tracker.marcarAvisoInteligente("aPunto", budgetID: id, periodKey: "2026-12")
        #expect(tracker.avisosInteligentesEnviados(budgetID: id, periodKey: "2026-12") == ["aPunto"])
        #expect(tracker.avisosInteligentesEnviados(budgetID: id, periodKey: "2027-01").isEmpty)
        let clave = BudgetAlertTracker.inteligentesKey(budgetID: id, periodKey: "2026-12")
        #expect(clave.hasPrefix(BudgetAlertTracker.keyPrefix))
        #expect(clave.hasSuffix("_2026-12"))
    }

    @Test("el aviso «a punto» lleva el nombre, las cifras, los días que quedan y un id por presupuesto y período")
    func textoDelAviso() throws {
        let context = try makeTestContext()
        let budget = Budget(currencyCode: "PEN", limitAmount: 900, name: "Comida fuera")
        context.insert(budget)
        let meses = [Self.mes(10, total: 1_100), Self.mes(11, total: 1_100)]
        let envios = AvisosInteligentesMotor.envios(budget: budget, gastado: 612.40, meses: meses, yaAvisados: [],
                                                    periodKey: "2026-12", now: Self.hoy, calendar: Self.calendario)
        let aPunto = try #require(envios.first { $0.aviso.clave == "aPunto" })
        #expect(aPunto.titulo.contains("Comida fuera"))
        #expect(aPunto.cuerpo.contains("21"))
        #expect(aPunto.identificador == "presupuestoIA-aPunto-\(budget.id.uuidString)-2026-12")
        #expect(aPunto.aviso.tipo == .presupuestoAPunto)
        context.delete(budget)
    }

    // MARK: - Las sumas de «Presupuestos para ti»

    @Test("un gasto en otra divisa sin conversión escrita no se suma crudo ni como cero; una liquidación de grupo no suma")
    func paraTi_conversionSinEscribir() throws {
        let context = try makeTestContext()
        let cat = Category(name: "Gastos", colorHex: "#000000", isIncome: false, isDefaultSeed: false)
        let sub = Subcategory(name: "Viajes", isDefaultSeed: false, category: cat)
        context.insert(cat)
        context.insert(sub)
        // Noviembre entero cuenta: el primer movimiento cae el día 1.
        let gasto = TransactionItem(date: Self.fecha(2026, 11, 1), amount: -100, currencyCode: "USD", category: cat,
                                    subcategory: sub, amountInPreferredCurrency: 0, preferredCurrencyCode: "PEN")
        let liquidacion = TransactionItem(date: Self.fecha(2026, 11, 2), amount: -500, currencyCode: "PEN",
                                          category: cat, subcategory: sub, amountInPreferredCurrency: -500,
                                          preferredCurrencyCode: "PEN")
        liquidacion.splitSettlementID = "liq-1"
        context.insert(gasto)
        context.insert(liquidacion)
        try context.save()
        let lectura = PresupuestosIADatos.Lectura(budgets: [], transacciones: [gasto, liquidacion], ajuste: .none)
        let r = PresupuestosIADatos.paraTi(lectura, moneda: "PEN", enLaNube: false,
                                           converter: MockCurrencyConverter(fixedRate: 3.7), now: Self.hoy,
                                           calendar: Self.calendario, pospuestas: SugerenciasPospuestas(defaults: makeIsolatedDefaults()))
        #expect(r.mesesCompletos == 1)
        guard case .success(let lista) = r.lista, let viajes = lista.first(where: { $0.nombre == "Viajes" }) else {
            Issue.record("No salió el presupuesto nuevo de Viajes: \(r.lista)")
            return
        }
        let total = viajes.totalesPorMes.reduce(0, +)
        // 100 USD a 3.7: 370. Crudo daría 100; el guardado, 0; con la liquidación, 870.
        #expect(abs(total - 370) < 0.01, "Se sumó crudo, cero o con la liquidación: \(total)")
        context.delete(gasto)
        context.delete(liquidacion)
        context.delete(sub)
        context.delete(cat)
    }
}
