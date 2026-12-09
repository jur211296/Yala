//
//  Avisos24AprobarAlmacenTests.swift
//  YalaTests
//
//  La cola del App Group por la que la vista ampliada del aviso le pasa a la app lo elegido. Con un almacén aislado.
//

import Foundation
import Testing
@testable import Yala

struct Avisos24AprobarAlmacenTests {

    private static func decision(_ clave: String, cuenta: String = "c1") -> Avisos24AprobarDecision {
        Avisos24AprobarDecision(clave: clave, cuentaID: cuenta, subcategoriaID: "s1", accion: .aprobar,
                                creada: Date(timeIntervalSinceReferenceDate: 820_000_000))
    }

    @Test func encolarLeerYQuitar() {
        let defaults = makeIsolatedDefaults(prefix: "avisos24aprobar")
        #expect(Avisos24AprobarAlmacen.encolar(Self.decision("A"), en: defaults))
        #expect(Avisos24AprobarAlmacen.encolar(Self.decision("B"), en: defaults))
        #expect(Avisos24AprobarAlmacen.encolar(Self.decision("A", cuenta: "c2"), en: defaults))
        #expect(Avisos24AprobarAlmacen.cola(en: defaults).map(\.clave) == ["B", "A"])
        let deA = Avisos24AprobarAlmacen.decision(para: "A", en: defaults)
        #expect(deA?.cuentaID == "c2")
        Avisos24AprobarAlmacen.quitar(ids: [deA?.id ?? UUID()], en: defaults)
        #expect(Avisos24AprobarAlmacen.cola(en: defaults).map(\.clave) == ["B"])
    }

    /// Sin App Group no hay dónde dejar lo elegido: la vista lo dice («No se pudo guardar»), no finge.
    @Test func sinAlmacen_encolarDevuelveFalse() {
        #expect(!Avisos24AprobarAlmacen.encolar(Self.decision("A"), en: nil))
        #expect(Avisos24AprobarAlmacen.cola(en: nil).isEmpty)
    }

    @Test func colaIlegible_seLeeVaciaSinRomper() {
        let defaults = makeIsolatedDefaults(prefix: "avisos24aprobar")
        defaults.set(Data("no es json".utf8), forKey: Avisos24AprobarAlmacen.claveCola)
        #expect(Avisos24AprobarAlmacen.cola(en: defaults).isEmpty)
    }

    @Test func resueltos_seAcumulanYBorrarTodoLimpia() {
        let defaults = makeIsolatedDefaults(prefix: "avisos24aprobar")
        Avisos24AprobarAlmacen.marcarResueltos(["A"], en: defaults)
        Avisos24AprobarAlmacen.marcarResueltos(["B"], en: defaults)
        #expect(Avisos24AprobarAlmacen.resueltos(en: defaults) == ["A", "B"])
        Avisos24AprobarAlmacen.encolar(Self.decision("C"), en: defaults)
        Avisos24AprobarAlmacen.borrarTodo(en: defaults)
        #expect(Avisos24AprobarAlmacen.resueltos(en: defaults).isEmpty)
        #expect(Avisos24AprobarAlmacen.cola(en: defaults).isEmpty)
    }
}
