//
//  VistaMasArmadoTests.swift
//  YalaTests
//
//  Vista Más 2.4 (opción B): qué va arriba, qué filas lleva cada sección y que nada deje huecos.
//

import Foundation
import Testing

@testable import Yala

@Suite("Vista Más 2.4 · armado de la vista")
@MainActor
struct VistaMasArmadoTests {

    /// Todos los órdenes posibles de las cuatro secciones.
    private static func permutaciones<T>(_ xs: [T]) -> [[T]] {
        guard xs.count > 1 else { return [xs] }
        return xs.indices.flatMap { i -> [[T]] in
            var resto = xs
            let x = resto.remove(at: i)
            return permutaciones(resto).map { [x] + $0 }
        }
    }

    @Test("sin elección, arriba van Panel y Registros, y no se repiten abajo")
    func porDefecto() {
        let armado = VistaMasArmado.armar(ordenSecciones: [], arribaGuardado: [], soloGastos: false)
        #expect(armado.arriba == [.panel, .records])
        #expect(armado.secciones.map(\.kind) == [.statistics, .planning, .reports, .tools])
        #expect(armado.secciones.map(\.accesos) == [
            [.insights, .trends, .categories],
            [.budgets, .scheduledPayments],
            [.comparativa, .flujoDeCaja],
            [.groups, .profile],
        ])
    }

    @Test("en cualquier orden y con o sin «Solo gastos», cada acceso sale una sola vez y ninguna sección queda vacía")
    func sinHuecosEnNingunOrden() {
        for orden in Self.permutaciones(MoreSectionKind.allCases.map(\.rawValue)) {
            for soloGastos in [false, true] {
                let armado = VistaMasArmado.armar(ordenSecciones: orden, arribaGuardado: [], soloGastos: soloGastos)
                #expect(armado.secciones.map(\.kind.rawValue) == orden, "Respeta el orden guardado")
                #expect(armado.secciones.allSatisfy { !$0.accesos.isEmpty })
                let todos = armado.arriba + armado.secciones.flatMap(\.accesos)
                #expect(Set(todos).count == todos.count, "Ningún acceso repetido")
                #expect(Set(todos) == Set(VistaMasArmado.disponibles(soloGastos: soloGastos)), "Ninguno perdido")
            }
        }
    }

    @Test("con «Solo gastos» Flujo de caja se oculta y Reportes queda con un acceso")
    func soloGastos() {
        let armado = VistaMasArmado.armar(ordenSecciones: [], arribaGuardado: [], soloGastos: true)
        let reportes = armado.secciones.first { $0.kind == .reports }
        #expect(reportes?.accesos == [.comparativa])
        #expect(!armado.secciones.flatMap(\.accesos).contains(.flujoDeCaja))
    }

    @Test("los accesos elegidos suben, salen de su sección y Panel y Registros bajan a «Más herramientas»")
    func elegidosArriba() {
        let armado = VistaMasArmado.armar(
            ordenSecciones: [], arribaGuardado: ["budgets", "insights"], soloGastos: false)
        #expect(armado.arriba == [.budgets, .insights])
        let porSeccion = Dictionary(uniqueKeysWithValues: armado.secciones.map { ($0.kind, $0.accesos) })
        #expect(porSeccion[.statistics] == [.trends, .categories])
        #expect(porSeccion[.planning] == [.scheduledPayments])
        #expect(porSeccion[.tools] == [.panel, .records, .groups, .profile])
    }

    @Test("una sección que se queda sin filas no se pinta")
    func seccionVaciaNoSale() {
        let armado = VistaMasArmado.armar(
            ordenSecciones: [], arribaGuardado: ["budgets", "scheduledPayments"], soloGastos: false)
        #expect(!armado.secciones.map(\.kind).contains(.planning))
        // Con «Solo gastos», subir Comparativa deja Reportes vacío.
        let soloGastos = VistaMasArmado.armar(ordenSecciones: [], arribaGuardado: ["comparativa"], soloGastos: true)
        #expect(soloGastos.arriba == [.comparativa, .panel])
        #expect(!soloGastos.secciones.map(\.kind).contains(.reports))
    }

    @Test("lo guardado que ya no existe o se repite se completa: arriba siempre hay dos")
    func completaHastaDos() {
        #expect(VistaMasArmado.arriba(guardado: ["flujoDeCaja", "trends"], soloGastos: true) == [.trends, .panel])
        #expect(VistaMasArmado.arriba(guardado: ["viejo", "records", "records"], soloGastos: false) == [.records, .panel])
        #expect(VistaMasArmado.arriba(guardado: ["groups", "profile", "panel"], soloGastos: false) == [.groups, .profile])
        #expect(VistaMasArmado.arriba(guardado: ["panel"], soloGastos: false) == [.panel, .records])
    }

    @Test("elegir en «Arriba, en grande»: el nuevo sube y sale el que llevaba más tiempo; uno ya elegido no cambia nada")
    func elegirArriba() {
        #expect(VistaMasArmado.elegirArriba(.budgets, actual: [.panel, .records]) == [.records, .budgets])
        #expect(VistaMasArmado.elegirArriba(.insights, actual: [.records, .budgets]) == [.budgets, .insights])
        #expect(VistaMasArmado.elegirArriba(.panel, actual: [.panel, .records]) == [.panel, .records])
        #expect(VistaMasArmado.elegirArriba(.records, actual: [.panel, .records]) == [.panel, .records])
    }

    @Test("los identificadores de siempre (`more_card_*`) se conservan")
    func identificadores() {
        #expect(MoreAccess.allCases.map(\.cardIdentifier) == [
            "more_card_panel", "more_card_records", "more_card_insights", "more_card_trends", "more_card_categories",
            "more_card_budgets", "more_card_scheduledPayments", "more_card_comparativa", "more_card_flujoDeCaja",
            "more_card_groups", "more_card_profile",
        ])
    }
}

@Suite("Vista Más 2.4 · «Arriba, en grande» se guarda y se borra", .serialized)
@MainActor
struct VistaMasArribaPersistenciaTests {

    @Test("la elección sobrevive a relanzar (otra instancia lee lo mismo)")
    func sobreviveARelanzar() {
        let defaults = makeIsolatedDefaults()
        let prefs = AppPreferences(defaults: defaults)
        #expect(prefs.moreTopAccesses.isEmpty)
        prefs.moreTopAccesses = ["budgets", "insights"]
        #expect(defaults.string(forKey: AppPreferences.Keys.moreTopAccesses) == "budgets,insights")
        let relanzada = AppPreferences(defaults: defaults)
        #expect(relanzada.moreTopAccesses == ["budgets", "insights"])
        #expect(VistaMasArmado.arriba(guardado: relanzada.moreTopAccesses, soloGastos: false) == [.budgets, .insights])
    }

    @Test("«Empezar de cero» la borra y vuelven Panel y Registros")
    func empezarDeCeroLaBorra() {
        let defaults = makeIsolatedDefaults()
        AppPreferences(defaults: defaults).moreTopAccesses = ["groups", "profile"]
        DataWipeService.removeUserPreferenceKeys(from: defaults)
        #expect(defaults.object(forKey: AppPreferences.Keys.moreTopAccesses) == nil)
        let tras = AppPreferences(defaults: defaults)
        #expect(VistaMasArmado.arriba(guardado: tras.moreTopAccesses, soloGastos: false) == [.panel, .records])
    }

    @Test("la clave es por aparato, como el orden de secciones: no viaja a la nube")
    func porAparato() throws {
        let source = try String(contentsOfFile: #filePath.replacingOccurrences(
            of: "YalaTests/VistaMas24/VistaMasArmadoTests.swift", with: "Yala/App/Services/AppPreferences.swift"),
            encoding: .utf8)
        #expect(source.contains("persistString(moreTopAccesses.joined(separator: \",\"), forKey: Keys.moreTopAccesses, synced: false)"))
    }
}
