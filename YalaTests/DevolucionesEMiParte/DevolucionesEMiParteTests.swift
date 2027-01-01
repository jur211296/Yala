//
//  DevolucionesEMiParteTests.swift
//  YalaTests / DevolucionesEMiParte
//
//  «Mi parte» en el detalle y en la fila (propuesta E, pieza 8, YAL-927): las cifras, quién es quién en la unión, lo que lee
//  VoiceOver, quitar una devolución sin tocar el dinero y los textos en los 16 idiomas.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · «Mi parte» en el iPhone", .serialized)
struct DevolucionesEMiParteTests {

    private typealias Escenario = MiParteDelGastoTests.Escenario
    private typealias Cambio = MiParteDelGastoTests.Cambio
    private func dia(_ mes: Int, _ dia: Int) -> Date { MiParteDelGastoTests.dia(2026, mes, dia) }

    /// Un gasto de 100 con 30, 30 y 25 devueltos.
    private func cena(_ e: Escenario) -> TransactionItem {
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1), bolsa: "b")
        gasto.note = "Cena con amigos"
        // A propósito, desordenadas: la lista va de la más antigua a la más nueva.
        e.tx(25, e.restaurantes, dia(3, 4), bolsa: "b")
        e.tx(30, e.restaurantes, dia(3, 2), bolsa: "b")
        e.tx(30, e.restaurantes, dia(3, 3), bolsa: "b")
        return gasto
    }

    @Test("100 con 85 devueltos: total 100, devuelto 85, mi parte 15")
    func cifras() throws {
        let e = try Escenario()
        let gasto = cena(e)
        try e.context.save()
        let union = try #require(UnionDelGasto(filas: e.filas))
        #expect(union.gasto === gasto)
        #expect(union.devoluciones.map(\.amount) == [30, 30, 25])
        let cifras = try #require(union.papel(de: gasto, converter: Cambio())?.cifras)
        #expect(cifras.resumen.total == 100 && cifras.resumen.devuelto == 85 && cifras.resumen.miParte == 15)
        #expect(cifras.resumen.cantidad == 3 && !cifras.resumen.superaElGasto)
        #expect(!cifras.miParteAproximado && !cifras.devueltoAproximado)
        #expect(union.papel(de: union.devoluciones[0])?.gastoDevuelto === gasto)
    }

    @Test("Quitar una devolución recalcula, la deja en «Reembolsos» y no mueve el dinero")
    func quitar() throws {
        let e = try Escenario()
        let gasto = cena(e)
        try e.context.save()
        let saldo = e.filas.reduce(0) { $0 + $1.amount }
        let quitada = try #require(e.filas.first { $0.amount == 25 })
        try DevolucionesService.quitarUnion(quitada, context: e.context)
        let filas = e.filas.filter { $0.refundBagID == "b" }
        let cifras = try #require(UnionDelGasto(filas: filas)?.papel(de: gasto, converter: Cambio())?.cifras)
        #expect(cifras.resumen.devuelto == 60 && cifras.resumen.miParte == 40)
        #expect(quitada.refundBagID == nil && quitada.subcategory === e.reembolsos && quitada.amount == 25)
        #expect(e.filas.reduce(0) { $0 + $1.amount } == saldo)
    }

    @Test("Sin gasto o sin devoluciones no hay unión, y un segundo gasto cuenta como uno suelto")
    func loQueNoEsUnion() throws {
        let e = try Escenario()
        let huerfana = e.tx(30, e.restaurantes, dia(3, 2), bolsa: "x")
        let solo = e.tx(-50, e.restaurantes, dia(3, 2), bolsa: "y")
        let gasto = cena(e)
        let segundo = e.tx(-20, e.restaurantes, dia(3, 9), bolsa: "b")
        try e.context.save()
        #expect(UnionDelGasto(filas: [huerfana]) == nil)
        #expect(UnionDelGasto(filas: [solo]) == nil)
        #expect(UnionDelGasto(filas: []) == nil)
        let union = try #require(UnionDelGasto(filas: e.filas.filter { $0.refundBagID == "b" }))
        let elOtro = union.gasto === gasto ? segundo : gasto
        #expect(union.papel(de: elOtro) == nil)
    }

    @Test("Una devolución en otra moneda entra al cambio de su día, con «≈» si la tasa no es la exacta")
    func otraMoneda() throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, dia(3, 1), bolsa: "b")
        e.tx(10, e.restaurantes, dia(3, 2), divisa: "USD", preferido: 40, bolsa: "b")
        try e.context.save()
        let union = try #require(UnionDelGasto(filas: e.filas))
        let exacta = union.cifras(converter: Cambio())
        #expect(exacta.resumen.devuelto == 40 && exacta.resumen.miParte == 60)
        #expect(union.gasto === gasto)
    }

    @Test("El «≈» se mide sobre el número que se enseña, no sobre el total del gasto")
    func marcaAproximada() {
        // 4 dudosos: de mi parte son todo; de lo devuelto y del total, menos del umbral.
        let poca = UnionDelGasto.Cifras(gasto: -100, devoluciones: [(92, 0), (4, 4)])
        #expect(poca.resumen.miParte == 4 && poca.miParteAproximado && !poca.devueltoAproximado)
        let deMas = UnionDelGasto.Cifras(gasto: -100, devoluciones: [(100, 0), (4, 4)])
        #expect(deMas.resumen.deMas == 4 && deMas.deMasAproximado && !deMas.devueltoAproximado)
        #expect(!UnionDelGasto.Cifras(gasto: -100, devoluciones: [(40, 0)]).miParteAproximado)
    }

    @Test("Un gasto de grupo se ve como siempre: su parte no es solo el total menos lo devuelto")
    func gastoDeGrupo() throws {
        let e = try Escenario()
        let gasto = e.tx(-300, e.restaurantes, dia(3, 1), bolsa: "b")
        gasto.splitExpenseID = "grupo"
        let yape = e.tx(30, e.restaurantes, dia(3, 2), bolsa: "b")
        try e.context.save()
        let union = try #require(UnionDelGasto(filas: e.filas))
        #expect(union.papel(de: gasto, converter: Cambio()) == nil)
        #expect(union.papel(de: yape)?.gastoDevuelto === gasto, "La devolución sigue diciendo de qué gasto es")
    }

    @Test("VoiceOver dice «Mi parte» en el gasto y de qué gasto es en la devolución; un gasto suelto no cambia")
    func voiceOver() throws {
        let e = try Escenario()
        let gasto = cena(e)
        let suelto = e.tx(-40, e.otra, dia(3, 5))
        try e.context.save()
        let union = try #require(UnionDelGasto(filas: e.filas.filter { $0.refundBagID == "b" }))
        let prefs = AppPreferences()
        func etiqueta(_ tx: TransactionItem, _ papel: UnionDelGasto.Papel?) -> String {
            RecordRowView.accessibilityDescription(for: tx, appPreferences: prefs, papel: papel)
        }
        let delGasto = etiqueta(gasto, union.papel(de: gasto, converter: Cambio()))
        #expect(delGasto.contains(DevolucionesEMiParteText.titulo) && delGasto.contains("15"))
        let devolucion = union.devoluciones[0]
        let deLaDevolucion = etiqueta(devolucion, union.papel(de: devolucion))
        #expect(deLaDevolucion.contains(DevolucionesEIngresoText.nombre(de: "Cena con amigos")))
        #expect(!deLaDevolucion.contains(TransactionType.expense.displayName + ","))
        #expect(!etiqueta(suelto, nil).contains(DevolucionesEMiParteText.titulo))
    }

    @Test(arguments: [
        "titulo", "monto %@", "pagado", "pagadoCon %@", "devuelto", "una", "varias %d", "deMas %@", "cuentaEn %1$@ %2$@",
        "delGasto", "baja %@", "quitar", "quitar.pregunta", "quitar.mensaje %@", "quitar.boton", "fallo", "de %@", "otra", "tipo",
    ])
    func losTextos_estanEnLos16Idiomas(_ clave: String) throws {
        let idiomas = Bundle.main.localizations.filter { $0 != "Base" }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let ruta = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj"))
            let texto = try #require(Bundle(path: ruta)).localizedString(
                forKey: "devolucion.miParte.\(clave)", value: "FALTA", table: DevolucionesEMiParteText.tabla)
            #expect(texto != "FALTA", "\(idioma): \(clave)")
            #expect(texto.filter { $0 == "%" }.count == clave.filter { $0 == "%" }.count, "\(idioma): \(clave)")
        }
    }

    @Test("El menú de Nuevo registro dice «Calcular mi parte», no «Mi parte»")
    func elMenuNoSeConfunde() {
        #expect(L10n.UXL2B.splitButton != DevolucionesEMiParteText.titulo)
        #expect(L10n.UXL2B.splitButton != "split.title")
    }
}
