//
//  MovimientoAccionesTests.swift
//  YalaTests / MovimientoAcciones
//
//  Las animaciones expresivas de 2.4 (YAL-29, opción C), segunda pieza: guardar un gasto, abrir un presupuesto y tocar el
//  «+». Aquí se prueba lo que decide; que se vea como debe se comprobó cuadro a cuadro en vídeo (parte del PR).
//

import CoreGraphics
import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Movimiento · el gasto vuela hasta su fila")
struct FinalDelVueloTests {
    /// Lo que se ve del Panel entre las barras, en un iPhone 17 Pro.
    private let visor = CGRect(x: 0, y: 101, width: 402, height: 690)

    @Test func aRowFullyInView_receivesIt() {
        let fila = CGRect(x: 24, y: 420, width: 354, height: 45)
        #expect(FinalDelVuelo.decidir(marco: fila, visor: visor, hojas: 1) == .enLaFila(fila))
        // Pegada al borde sigue entera.
        let alBorde = CGRect(x: 24, y: 101, width: 354, height: 45)
        #expect(FinalDelVuelo.decidir(marco: alBorde, visor: visor, hojas: 1) == .enLaFila(alBorde))
    }

    /// Bajo la barra de pestañas, bajo la de arriba o más allá del pliegue: discreto.
    @Test(arguments: [770.0, 80.0, 1_241.0, -300.0])
    func aRowOutOfView_endsDiscreetly(_ y: Double) {
        let fila = CGRect(x: 24, y: y, width: 354, height: 45)
        #expect(FinalDelVuelo.decidir(marco: fila, visor: visor, hojas: 1) == .discreto)
    }

    /// El formulario abierto desde la Bandeja o desde una foto: al cerrarse no se ve el Panel.
    @Test func withAnotherSheetUnderneath_itEndsDiscreetly() {
        let fila = CGRect(x: 24, y: 420, width: 354, height: 45)
        #expect(FinalDelVuelo.decidir(marco: fila, visor: visor, hojas: 2) == .discreto)
    }

    /// Guardado desde otra pantalla, o con una fecha que no cae entre los últimos: la fila nunca dijo dónde está.
    @Test func withoutARow_orWithoutThePanel_itEndsDiscreetly() {
        #expect(FinalDelVuelo.decidir(marco: nil, visor: visor, hojas: 1) == .discreto)
        #expect(FinalDelVuelo.decidir(marco: CGRect(x: 24, y: 420, width: 354, height: 45), visor: nil, hojas: 1) == .discreto)
        #expect(FinalDelVuelo.decidir(marco: .zero, visor: visor, hojas: 1) == .discreto)
    }
}

@MainActor
@Suite("Movimiento · quién espera el gasto", .serialized)
struct VueloDelGastoTests {
    /// Ids de verdad: SwiftData no deja fabricarlos.
    private func dosRegistros() throws -> (PersistentIdentifier, PersistentIdentifier) {
        let contexto = try makeTestContext()
        let uno = Yala.Tag(name: "uno", colorHex: "#000000"), otro = Yala.Tag(name: "otro", colorHex: "#000000")
        contexto.insert(uno)
        contexto.insert(otro)
        try contexto.save()
        return (uno.persistentModelID, otro.persistentModelID)
    }

    @Test func onlyTheSavedRecord_inItsWindow_isAwaited() throws {
        let (guardado, otro) = try dosRegistros()
        let vuelo = VueloDelGasto(), ventana = UUID()
        vuelo.preparar(guardado, ventana: ventana)
        #expect(vuelo.esperado == .init(registro: guardado, ventana: ventana))
        #expect(vuelo.esperado != .init(registro: otro, ventana: ventana))
        #expect(vuelo.esperado != .init(registro: guardado, ventana: UUID()))
    }

    /// Editar, «Registrar otro» o deslizar: ninguna fila queda escondida ni midiéndose.
    @Test func leavingWithoutAccepting_forgetsIt() throws {
        let vuelo = VueloDelGasto()
        vuelo.preparar(try dosRegistros().0, ventana: UUID())
        vuelo.olvidar()
        #expect(vuelo.esperado == nil)
        #expect(vuelo.enCamino == nil)
        #expect(vuelo.recienLlegado == nil)
    }
}

@Suite("Movimiento · la tarjeta del presupuesto se expande")
struct SalidaDeTarjetaTests {
    private let pantalla = CGRect(x: 0, y: 0, width: 402, height: 874)

    /// Al salir, el recorte del detalle cae justo encima de la tarjeta.
    @Test(arguments: [
        CGRect(x: 15, y: 657, width: 372, height: 144), CGRect(x: 15, y: 120, width: 372, height: 119),
        CGRect(x: 15, y: 780, width: 372, height: 260),
    ])
    func atTheStart_theClipSitsOnTheCard(_ tarjeta: CGRect) {
        let salida = SalidaDeTarjeta(tarjeta: tarjeta, pantalla: pantalla, bajoLaBarra: 101)
        func puesto(_ punto: CGPoint) -> CGPoint {
            let centro = CGPoint(x: pantalla.midX, y: pantalla.midY)
            let movido = CGPoint(x: punto.x - centro.x, y: punto.y - centro.y).applying(salida.transformacion)
            return CGPoint(x: movido.x + centro.x, y: movido.y + centro.y)
        }
        let origen = puesto(salida.recorte.origin)
        let fin = puesto(CGPoint(x: salida.recorte.maxX, y: salida.recorte.maxY))
        #expect(abs(origen.x - tarjeta.minX) < 0.01 && abs(origen.y - tarjeta.minY) < 0.01)
        #expect(abs(fin.x - tarjeta.maxX) < 0.01 && abs(fin.y - tarjeta.maxY) < 0.01)
    }

    @Test func aCardWithoutSize_doesNotBreakTheMath() {
        let salida = SalidaDeTarjeta(tarjeta: .zero, pantalla: pantalla, bajoLaBarra: 101)
        #expect(salida.escala == 1)
        #expect(salida.transformacion.tx.isFinite && salida.transformacion.ty.isFinite)
    }
}

@MainActor
@Suite("Movimiento · las opciones del «+» saltan")
struct SaltoDeOpcionTests {
    /// Una tras otra, y las cuatro están en camino antes de medio segundo: nadie espera para elegir.
    @Test func eachOption_waitsForTheOneBefore_andNoneIsLate() {
        let esperas = (0..<4).map(Movimiento.esperaDeOpcion)
        #expect(esperas == esperas.sorted() && Set(esperas).count == 4)
        #expect(esperas.allSatisfy { $0 < 0.5 })
    }
}

@Suite("Movimiento · cableado de las acciones (source-scan)")
struct MovimientoAccionesCableadoTests {

    private static func codigo(_ relativo: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let texto = try String(contentsOf: raiz.appendingPathComponent(relativo), encoding: .utf8)
        return texto.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// «Aceptar» cierra siempre; el vuelo es un añadido que Reducir movimiento apaga.
    @Test func accepting_alwaysCloses_andFliesOnlyWithMotion() throws {
        let formulario = try Self.codigo("Yala/App/Views/Transactions/NewTransactionView.swift")
        let cierre = try #require(formulario.components(separatedBy: "private func closeWithFlight() {").last)
            .components(separatedBy: "\n    }\n")[0]
        #expect(cierre.contains("if Movimiento.activo(reduceMotion: reduceMotion), let record = savedRecord, !record.isDeleted {"))
        #expect(cierre.hasSuffix("        }\n        dismiss()"))
        #expect(formulario.components(separatedBy: "closeWithFlight()").count - 1 == 3)
        #expect(formulario.contains(".onDisappear { VueloDelGasto.shared.olvidar() }"))
    }

    /// Lo que vuela es la fila misma: con un dibujo parecido, al llegar se veían dos textos.
    @Test func whatFlies_isTheRow() throws {
        let vuelo = try Self.codigo("Yala/App/DesignSystem/Movimiento/VueloDelGasto.swift")
        #expect(vuelo.contains("FilaUltimoRegistro(record: registro)"))
        let widget = try Self.codigo("Yala/App/Views/Panel/RecentRecordsWidget.swift")
        #expect(widget.components(separatedBy: "FilaUltimoRegistro(record: record)").count - 1 == 2)
        #expect(widget.components(separatedBy: ".llegadaDelGasto(record.persistentModelID)").count - 1 == 1)
    }

    /// El presupuesto se sigue abriendo por su enlace, en la misma pila.
    @Test func theBudget_keepsItsNavigation() throws {
        let lista = try Self.codigo("Yala/App/Views/Planning/BudgetsListView.swift")
        #expect(lista.contains(".navigationDestination(for: BudgetNavigationID.self)"))
        #expect(lista.contains(".seExpandeAlAbrirse(radio: DS.Radius.md)"))
        #expect(!lista.contains("fullScreenCover"))
    }

    /// El abanico y la mascota escondible siguen donde estaban; solo salta la hoja.
    @Test func thePlus_keepsItsFanAndItsMascot() throws {
        let boton = try Self.codigo("Yala/App/Views/Shared/BotonMas.swift")
        #expect(boton.components(separatedBy: ".saltoDeOpcion(puesto: puesto)").count - 1 == 1)
        #expect(boton.contains(".gesture(mantenerYArrastrar)"))
        #expect(boton.contains("MascotaEscondible(opcion: opcion"))
    }
}
