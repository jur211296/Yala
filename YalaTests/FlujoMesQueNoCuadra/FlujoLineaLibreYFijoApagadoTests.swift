//
//  FlujoLineaLibreYFijoApagadoTests.swift
//  YalaTests / FlujoMesQueNoCuadra
//
//  Hallazgos 3 y 4 del encargo «el mes que no cuadra» (6-dic-2026), sobre el motor del mes (`FlujoMotorMes.calcular`)
//  con el «ahora» en noviembre de 2026 en Lima y plan (`soloFijosEnMesesFuturos`):
//  3. Una línea libre de gastos (sin categoría ni pago) ya no se come lo que les falta a los gastos fijos de los meses
//     que vienen. En ingresos sigue absorbiendo: una línea libre «Sueldo» y el sueldo fijo son el mismo dinero.
//  4. Un fijo apagado en «Considerar a futuro» se queda apagado aunque pase de detectarse por su grupo a por un comercio
//     de ese grupo, o al revés (su clave estable cambia).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Flujo de caja · el mes que no cuadra · línea libre y fijo apagado", .serialized)
struct FlujoLineaLibreYFijoApagadoTests {

    // MARK: - Fixture

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return calendar
    }()

    private static func mes(_ year: Int, _ month: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? .distantPast
    }

    private static let noviembre = mes(2026, 11)
    private static let diciembre = mes(2026, 12)
    /// Seis meses completos de historia: de mayo a octubre.
    private static let ventana = (5...10).map { mes(2026, $0) }

    private static func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.001 }

    private static func gimnasio() throws -> YalaCategory {
        let context = try makeTestContext()
        let category = YalaCategory(name: "Gimnasio", colorHex: "#000000", isIncome: false)
        context.insert(category)
        try context.save()
        return category
    }

    private static func mov(
        _ mes: Date, _ importe: Double, ingreso: Bool = false, _ categoria: YalaCategory?, dia: Int, nota: String? = nil
    ) -> FlujoMotorMes.Movimiento {
        var movimiento = FlujoMotorMes.Movimiento(
            mes: mes, importe: importe, esIngreso: ingreso, categoriaID: categoria?.persistentModelID,
            subcategoriaID: nil, categoria: categoria, pagoID: nil, esFechado: false
        )
        movimiento.dia = dia
        movimiento.nota = nota
        return movimiento
    }

    private static func motor(
        _ movimientos: [FlujoMotorMes.Movimiento], lineas: [FlujoMotorMes.Linea] = [], limite: Double = 0,
        excluidos: Set<String> = []
    ) -> [FlujoMotorMes.Mes] {
        FlujoMotorMes.calcular(FlujoMotorMes.Entrada(
            meses: [noviembre, diciembre], mesEnCurso: noviembre, quedanDiasEnElMes: true, lineas: lineas,
            limite: { _, _ in limite }, movimientos: movimientos, pendientes: [], calendar: calendar,
            soloFijosEnMesesFuturos: true, excluidosAFuturo: excluidos
        ))
    }

    // MARK: - Hallazgo 3: la línea libre

    /// Gimnasio de 150 el día 5 de cada mes (un gasto fijo de «otros») y una línea libre de gastos de 300. Diciembre
    /// proyecta los dos: 450. Antes, la línea se comía el gimnasio y diciembre salía en 300.
    @Test func lineaLibreDeGastos_noSeComeElGastoFijoDeLosMesesQueVienen() throws {
        let gym = try Self.gimnasio()
        let movs = Self.ventana.map { Self.mov($0, 150, gym, dia: 5) }
        let libre = FlujoMotorMes.Linea(id: UUID(), esIngreso: false, categoriaID: nil, subcategoriaID: nil, pagoID: nil)
        let dic = try #require(Self.motor(movs, lineas: [libre], limite: 300).last)
        // Control del escenario: el gimnasio es un gasto fijo a futuro.
        #expect(dic.gastos.deteccion.fijosAFuturo.count == 1)
        #expect(Self.near(dic.gastos.lineas[libre.id]?.falta ?? -1, 300))
        #expect(Self.near(dic.gastos.otros.faltaFijos, 150), "El gimnasio sigue en diciembre: \(dic.gastos.otros.faltaFijos)")
        #expect(Self.near(dic.gastos.total, 450), "Línea libre + gimnasio, no el mayor de los dos: \(dic.gastos.total)")
    }

    /// El mes en curso, igual: la línea libre absorbe lo variable de «otros», no lo que le falta al gimnasio.
    @Test func lineaLibreDeGastos_enElMesEnCurso_tampocoSeComeElFijo() throws {
        let gym = try Self.gimnasio()
        let movs = Self.ventana.map { Self.mov($0, 150, gym, dia: 5) }
        let libre = FlujoMotorMes.Linea(id: UUID(), esIngreso: false, categoriaID: nil, subcategoriaID: nil, pagoID: nil)
        let nov = try #require(Self.motor(movs, lineas: [libre], limite: 300).first)
        let fijos = nov.gastos.otros.fijos.reduce(0.0) { $0 + $1.falta }
        let sinLinea = try #require(Self.motor(movs).first)
        let fijosSinLinea = sinLinea.gastos.otros.fijos.reduce(0.0) { $0 + $1.falta }
        #expect(Self.near(fijos, fijosSinLinea), "La línea libre no cambia lo que les falta a los fijos: \(fijos)")
    }

    /// Ingresos no cambian: una línea libre «Sueldo» y el sueldo fijo de «otros» son el mismo dinero (no se suman).
    @Test func lineaLibreDeIngresos_sigueAbsorbiendoElSueldoFijo() throws {
        let context = try makeTestContext()
        let sueldo = YalaCategory(name: "Sueldo", colorHex: "#000000", isIncome: true)
        context.insert(sueldo)
        try context.save()
        let movs = Self.ventana.map { Self.mov($0, 3_000, ingreso: true, sueldo, dia: 30) }
        let libre = FlujoMotorMes.Linea(id: UUID(), esIngreso: true, categoriaID: nil, subcategoriaID: nil, pagoID: nil)
        let dic = try #require(Self.motor(movs, lineas: [libre], limite: 3_000).last)
        #expect(Self.near(dic.ingresos.total, 3_000), "Una vez, no 6,000: \(dic.ingresos.total)")
    }

    // MARK: - Hallazgo 4: el fijo apagado

    /// Un gimnasio que siempre va a SmartFit: se detecta por el grupo entero («out|c:Gimnasio»).
    private static func gimnasioDelGrupo(_ gym: YalaCategory) -> [FlujoMotorMes.Movimiento] {
        ventana.map { mov($0, 150, gym, dia: 5, nota: "SmartFit") }
    }

    /// El mismo SmartFit, pero el grupo lleva además compras sueltas de montos muy distintos: el grupo entero ya no es
    /// fijo y el fijo pasa a ser el comercio («out|c:Gimnasio|smartfit»).
    private static func gimnasioPorComercio(_ gym: YalaCategory) -> [FlujoMotorMes.Movimiento] {
        var movs = gimnasioDelGrupo(gym)
        for (i, m) in ventana.enumerated() {
            movs.append(mov(m, i.isMultiple(of: 2) ? 40 : 900, gym, dia: 20, nota: "Tienda deportes \(i)"))
        }
        return movs
    }

    @Test func fijoApagadoPorGrupo_siguenApagadoAlDetectarsePorComercio() throws {
        let gym = try Self.gimnasio()
        // Se apaga cuando se detectaba por el grupo.
        let antes = try #require(Self.motor(Self.gimnasioDelGrupo(gym)).last)
        let fijoDelGrupo = try #require(antes.gastos.deteccion.fijosAFuturo.first)
        #expect(fijoDelGrupo.clave.comercio == nil, "Control: se detecta por el grupo")
        let apagados: Set<String> = [fijoDelGrupo.claveEstable]
        // Después se detecta por el comercio: su clave cambia y debe seguir apagado.
        let despues = try #require(Self.motor(Self.gimnasioPorComercio(gym), excluidos: apagados).last)
        let fijoDelComercio = try #require(despues.gastos.deteccion.fijosAFuturo.first)
        #expect(fijoDelComercio.clave.comercio != nil, "Control: ahora se detecta por el comercio")
        #expect(fijoDelComercio.claveEstable != fijoDelGrupo.claveEstable)
        #expect(Self.near(despues.gastos.otros.faltaFijos, 0), "Volvió: \(despues.gastos.otros.faltaFijos)")
        #expect(despues.gastos.otros.fijosApagados.map(\.fijo.claveEstable) == [fijoDelComercio.claveEstable])
        // Control: sin nada apagado, el comercio sí se proyecta.
        let encendido = try #require(Self.motor(Self.gimnasioPorComercio(gym)).last)
        #expect(Self.near(encendido.gastos.otros.faltaFijos, 150))
    }

    @Test func fijoApagadoPorComercio_sigueApagadoAlDetectarsePorElGrupo() throws {
        let gym = try Self.gimnasio()
        let antes = try #require(Self.motor(Self.gimnasioPorComercio(gym)).last)
        let fijoDelComercio = try #require(antes.gastos.deteccion.fijosAFuturo.first)
        #expect(fijoDelComercio.clave.comercio != nil)
        let despues = try #require(Self.motor(Self.gimnasioDelGrupo(gym), excluidos: [fijoDelComercio.claveEstable]).last)
        let fijoDelGrupo = try #require(despues.gastos.deteccion.fijosAFuturo.first)
        #expect(fijoDelGrupo.clave.comercio == nil)
        #expect(Self.near(despues.gastos.otros.faltaFijos, 0), "Volvió: \(despues.gastos.otros.faltaFijos)")
        let encendido = try #require(Self.motor(Self.gimnasioDelGrupo(gym)).last)
        #expect(Self.near(encendido.gastos.otros.faltaFijos, 150))
    }

    /// Apagar un fijo de OTRO grupo no apaga éste, ni por prefijo: «out|c:Gim» no es el grupo de «out|c:Gimnasio».
    @Test func apagarOtroGrupo_noApagaEste() throws {
        let gym = try Self.gimnasio()
        let base = try #require(Self.motor(Self.gimnasioDelGrupo(gym)).last)
        let fijo = try #require(base.gastos.deteccion.fijosAFuturo.first)
        let grupo = fijo.claveEstableDelGrupo
        let otro = String(grupo.dropLast(2))
        #expect(FlujoFijosAFuturo.estaApagado(fijo, en: [otro, otro + "|smartfit", "in|n"]) == false)
        #expect(FlujoFijosAFuturo.estaApagado(fijo, en: [grupo + "|smartfit"]))
        #expect(FlujoFijosAFuturo.estaApagado(fijo, en: [grupo]))
    }

    /// Encender desde la hoja vuelve a proyectarlo, aunque lo que lo apagaba fuera la clave del otro nivel: si no, el
    /// interruptor no volvería a encenderse nunca.
    @Test func encender_retiraTambienLaClaveDelOtroNivel() {
        let defaults = makeIsolatedDefaults()
        let grupo = "out|c:abc"
        let comercio = grupo + "|smartfit"
        FlujoFijosAFuturo.considerar(grupo, false, defaults: defaults)
        FlujoFijosAFuturo.considerar("out|c:otro", false, defaults: defaults)
        #expect(FlujoFijosAFuturo.excluidos(defaults: defaults) == [grupo, "out|c:otro"])
        let quedan = FlujoFijosAFuturo.considerar(comercio, true, defaults: defaults)
        #expect(quedan == ["out|c:otro"], "Encender el comercio retira su grupo y nada más: \(quedan)")
        FlujoFijosAFuturo.considerar(comercio, false, defaults: defaults)
        #expect(FlujoFijosAFuturo.considerar(grupo, true, defaults: defaults) == ["out|c:otro"])
        #expect(FlujoFijosAFuturo.grupoDe(comercio) == grupo)
        #expect(FlujoFijosAFuturo.grupoDe("in|n") == "in|n")
    }
}
