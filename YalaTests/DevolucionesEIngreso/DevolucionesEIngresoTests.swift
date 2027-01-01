//
//  DevolucionesEIngresoTests.swift
//  YalaTests
//
//  Marcar un ingreso como devolución de un gasto (propuesta E, pieza 6; YAL-925): nada se une hasta guardar, al guardar
//  quedan el ingreso y su unión, y se puede convertir uno ya guardado, cambiar de gasto y quitarlo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · marcar un ingreso", .serialized)
struct DevolucionesEIngresoTests {

    @MainActor
    private final class Escenario {
        let context: ModelContext
        let cuenta: Account
        let restaurantes: Subcategory
        let taxi: Subcategory
        let salario: Subcategory
        let reembolsos: Subcategory
        let cena: TransactionItem

        init() throws {
            context = try makeTestContext()
            cuenta = makeTestAccount(context: context, name: "Sueldo", currencyCode: "PEN")
            let comida = Yala.Category(name: "Alimentación", colorHex: "#22C55E", isIncome: false)
            let transporte = Yala.Category(name: "Transporte", colorHex: "#0EA5E9", isIncome: false)
            let ingresos = Yala.Category(name: "Ingresos", colorHex: "#00AA88", isIncome: true)
            for categoria in [comida, transporte, ingresos] { context.insert(categoria) }
            restaurantes = Subcategory(name: "Restaurantes", category: comida)
            taxi = Subcategory(name: "Taxi", category: transporte)
            salario = Subcategory(name: "Salario", category: ingresos)
            reembolsos = Subcategory(name: L10n.Subcategory.refunds, category: ingresos)
            for sub in [restaurantes, taxi, salario, reembolsos] { context.insert(sub) }
            cena = TransactionItem(
                date: .now, amount: -100, currencyCode: "PEN", note: "Cena", category: comida, subcategory: restaurantes,
                account: cuenta)
            context.insert(cena)
            try context.save()
        }

        func formulario(_ importe: String = "85") -> NewTransactionViewModel {
            let vm = NewTransactionViewModel()
            vm.setContext(context)
            vm.transactionType = .income
            vm.amountString = importe
            vm.selectedAccount = cuenta
            vm.currencyCode = "PEN"
            return vm
        }

        /// Lo que hace `prefillFromContext` al editar.
        func edicion(de tx: TransactionItem) -> NewTransactionViewModel {
            let vm = formulario(AmountInputHelper.formatWithGrouping(abs(tx.amount)))
            vm.editingTransaction = tx
            vm.selectedSubcategory = tx.subcategory
            vm.transactionType = TransactionClassificationLogic.isIncome(tx) ? .income : .expense
            vm.cargarDevolucion(de: tx)
            vm.transactionDate = tx.date
            return vm
        }

        func ingreso(_ importe: Double, _ sub: Subcategory) throws -> TransactionItem {
            let tx = TransactionItem(
                date: .now, amount: importe, currencyCode: "PEN", note: "Yape", category: sub.category, subcategory: sub,
                account: cuenta)
            context.insert(tx)
            try context.save()
            return tx
        }

        func miParte(_ gasto: TransactionItem) throws -> Double? {
            try DevolucionesService.resumen(de: gasto, context: context)?.miParte
        }

        func registros() throws -> Int { try context.fetchCount(FetchDescriptor<TransactionItem>()) }
    }

    @Test func crear_guardaElIngresoYSuUnion() throws {
        let e = try Escenario()
        let vm = e.formulario()
        #expect(vm.missingFieldsForSave.contains(.category))
        vm.elegirGasto(e.cena)
        #expect(!vm.missingFieldsForSave.contains(.category))
        #expect(vm.previaDevolucion == VistaPreviaDevolucion(gasto: -100, otras: [], esta: 85))
        #expect(vm.previaDevolucion?.antes == 100)
        #expect(vm.previaDevolucion?.despues == 15)

        let guardado = try #require(vm.save(context: e.context)?.first)

        #expect(guardado.amount == 85)
        #expect(guardado.account?.persistentModelID == e.cuenta.persistentModelID)
        #expect(guardado.subcategory?.name == "Restaurantes")
        #expect(guardado.refundBagID != nil)
        #expect(guardado.refundBagID == e.cena.refundBagID)
        #expect(try e.miParte(e.cena) == 15)
        #expect(e.cena.amount == -100)
        #expect(!e.context.hasChanges)
    }

    @Test func elegirSinGuardar_noUneNada() throws {
        let e = try Escenario()
        let vm = e.formulario()
        vm.elegirGasto(e.cena)
        #expect(e.cena.refundBagID == nil)
        #expect(!e.context.hasChanges)
        #expect(try e.registros() == 1)
    }

    @Test func devuelvenDeMas_avisaYSeGuardaIgual() throws {
        let e = try Escenario()
        let vm = e.formulario("120")
        vm.elegirGasto(e.cena)
        #expect(vm.previaDevolucion?.deMas == 20)
        #expect(vm.previaDevolucion?.despues == -20)
        #expect(vm.save(context: e.context) != nil)
        #expect(try e.miParte(e.cena) == -20)
    }

    @Test func otraDevolucion_cuentaEnLaVistaPrevia() throws {
        let e = try Escenario()
        try DevolucionesService.enlazar(try e.ingreso(30, e.salario), con: e.cena, context: e.context)
        let vm = e.formulario("20")
        vm.elegirGasto(e.cena)
        #expect(vm.previaDevolucion?.antes == 70)
        #expect(vm.previaDevolucion?.despues == 50)
    }

    /// «≈» sigue el umbral de la app, número a número.
    @Test func laMarcaAproximada_esDeCadaNumero() {
        let pequena = VistaPreviaDevolucion(gasto: -1_000, otras: [], esta: 3.5, dudaDeEsta: 3.5)
        #expect(!pequena.despuesAproximado)
        let conOtraDudosa = VistaPreviaDevolucion(gasto: -100, otras: [24.5], esta: 20, dudaDeOtras: 24.5)
        #expect(conOtraDudosa.antesAproximado && conOtraDudosa.despuesAproximado)
        let soloEsta = VistaPreviaDevolucion(gasto: -100, otras: [], esta: 140, dudaDeEsta: 140)
        #expect(!soloEsta.antesAproximado)
        #expect(soloEsta.despuesAproximado && soloEsta.deMasAproximado)
        let exacta = VistaPreviaDevolucion(gasto: -100, otras: [10], esta: 20)
        #expect(!exacta.antesAproximado && !exacta.despuesAproximado && !exacta.deMasAproximado)
    }

    @Test func unIngresoGuardado_seConvierte() throws {
        let e = try Escenario()
        let yape = try e.ingreso(85, e.salario)
        let vm = e.edicion(de: yape)
        #expect(vm.puedeSerDevolucion)
        vm.elegirGasto(e.cena)
        #expect(vm.save(context: e.context) != nil)
        #expect(yape.amount == 85)
        #expect(yape.subcategory?.name == "Restaurantes")
        #expect(try e.miParte(e.cena) == 15)
        #expect(try e.registros() == 2)
    }

    @Test func reabrirUnaDevolucion_traeSuGastoYGuardaIgual() throws {
        let e = try Escenario()
        let yape = try e.ingreso(85, e.salario)
        try DevolucionesService.enlazar(yape, con: e.cena, context: e.context)
        let vm = e.edicion(de: yape)
        #expect(vm.transactionType == .income)
        #expect(vm.gastoDevuelto?.persistentModelID == e.cena.persistentModelID)
        // Ella misma no cuenta entre las demás.
        #expect(vm.previaDevolucion?.antes == 100)
        vm.amountString = "40"
        #expect(vm.save(context: e.context) != nil)
        #expect(yape.amount == 40)
        #expect(try e.miParte(e.cena) == 60)
    }

    @Test func quitarElGasto_pasaAReembolsosAlGuardar() throws {
        let e = try Escenario()
        let yape = try e.ingreso(85, e.salario)
        try DevolucionesService.enlazar(yape, con: e.cena, context: e.context)
        let vm = e.edicion(de: yape)
        vm.quitarGasto()
        #expect(vm.selectedSubcategory?.persistentModelID == e.reembolsos.persistentModelID)
        #expect(yape.refundBagID != nil)
        #expect(vm.save(context: e.context) != nil)
        #expect(yape.refundBagID == nil)
        #expect(yape.amount == 85)
        #expect(try e.miParte(e.cena) == nil)
    }

    @Test func cambiarDeGasto_llevaLaUnionAlNuevo() throws {
        let e = try Escenario()
        let yape = try e.ingreso(20, e.salario)
        try DevolucionesService.enlazar(yape, con: e.cena, context: e.context)
        let viaje = TransactionItem(
            date: .now, amount: -50, currencyCode: "PEN", note: "Viaje", category: e.taxi.category, subcategory: e.taxi,
            account: e.cuenta)
        e.context.insert(viaje)
        try e.context.save()
        let vm = e.edicion(de: yape)
        vm.elegirGasto(viaje)
        #expect(vm.save(context: e.context) != nil)
        #expect(yape.subcategory?.name == "Taxi")
        #expect(try e.miParte(viaje) == 30)
        #expect(try e.miParte(e.cena) == nil)
    }

    @Test func convertirLaDevolucionEnGasto_laSuelta() throws {
        let e = try Escenario()
        let yape = try e.ingreso(20, e.salario)
        try DevolucionesService.enlazar(yape, con: e.cena, context: e.context)
        let vm = e.edicion(de: yape)
        vm.transactionType = .expense
        #expect(vm.gastoDevuelto == nil)
        vm.selectedSubcategory = e.taxi
        #expect(vm.save(context: e.context) != nil)
        #expect(yape.amount == -20)
        #expect(yape.refundBagID == nil)
        #expect(try e.miParte(e.cena) == nil)
    }

    @Test func siCambiaLaCategoriaDelGasto_laDevolucionLaSigue() throws {
        let e = try Escenario()
        let yape = try e.ingreso(85, e.salario)
        try DevolucionesService.enlazar(yape, con: e.cena, context: e.context)
        let vm = e.edicion(de: e.cena)
        #expect(vm.gastoDevuelto == nil)
        vm.selectedSubcategory = e.taxi
        #expect(vm.save(context: e.context) != nil)
        #expect(yape.subcategory?.name == "Taxi")
        #expect(yape.category?.name == "Transporte")
        #expect(try e.miParte(e.cena) == 15)
    }

    @Test func elGastoQuePasaAIngreso_sueltaSusDevoluciones() throws {
        let e = try Escenario()
        let yape = try e.ingreso(85, e.salario)
        try DevolucionesService.enlazar(yape, con: e.cena, context: e.context)
        let vm = e.edicion(de: e.cena)
        vm.transactionType = .income
        vm.selectedSubcategory = e.salario
        #expect(vm.save(context: e.context) != nil)
        #expect(yape.refundBagID == nil)
        #expect(yape.subcategory?.name == L10n.Subcategory.refunds)
        #expect(e.cena.refundBagID == nil)
    }

    /// El gasto aún no llegó por la nube: guardar no rompe la unión.
    @Test func unaDevolucionSinSuGasto_conservaLaUnion() throws {
        let e = try Escenario()
        let suelta = try e.ingreso(30, e.restaurantes)
        suelta.refundBagID = "bolsa-de-otro-telefono"
        try e.context.save()
        let vm = e.edicion(de: suelta)
        #expect(vm.gastoDevuelto == nil)
        #expect(vm.save(context: e.context) != nil)
        #expect(suelta.refundBagID == "bolsa-de-otro-telefono")
        #expect(suelta.amount == 30)
    }

    @Test func elGastoDejoDeServir_noGuardaNadaYLoDice() throws {
        let e = try Escenario()
        let vm = e.formulario()
        vm.elegirGasto(e.cena)
        e.cena.amount = 100
        try e.context.save()
        #expect(vm.save(context: e.context) == nil)
        #expect(vm.saveError == DevolucionesEIngresoText.fallo)
        #expect(try e.registros() == 1)
        #expect(!e.context.hasChanges)
    }

    @Test func elegirCategoria_quitaElGasto_yAlReves() throws {
        let e = try Escenario()
        let vm = e.formulario()
        vm.elegirGasto(e.cena)
        vm.selectedSubcategory = e.salario
        #expect(vm.gastoDevuelto == nil)
        vm.elegirGasto(e.cena)
        #expect(vm.selectedSubcategory == nil)
        vm.quitarGasto()
        #expect(vm.gastoDevuelto == nil)
        #expect(vm.selectedSubcategory == nil)
    }

    @Test func elBorrador_recuperaElGasto() throws {
        let e = try Escenario()
        let vm = e.formulario("")
        let vacio = vm.formSnapshot
        vm.elegirGasto(e.cena)
        #expect(vm.formSnapshot != vacio)
        let datos = try JSONEncoder().encode(vm.makeDraft())
        let leido = try JSONDecoder().decode(SavedNewRecordDraft.self, from: datos)
        #expect(leido.hasContent)
        let nuevo = NewTransactionViewModel()
        nuevo.setContext(e.context)
        nuevo.loadData()
        nuevo.apply(leido)
        #expect(nuevo.transactionType == .income)
        #expect(nuevo.gastoDevuelto?.persistentModelID == e.cena.persistentModelID)
    }

    /// Un borrador guardado por la versión anterior no trae el gasto y se sigue leyendo.
    @Test func unBorradorDeAntes_seLee() throws {
        let e = try Escenario()
        let datos = try JSONEncoder().encode(e.formulario().makeDraft())
        var json = try #require(JSONSerialization.jsonObject(with: datos) as? [String: Any])
        json["refundExpense"] = nil
        let leido = try JSONDecoder().decode(
            SavedNewRecordDraft.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(leido.refundExpense == nil)
    }

    /// Solo Nuevo registro y la Bandeja encienden el botón: las demás pantallas que usan la hoja no lo pasan.
    @Test func elBoton_soloLoEnciendenNuevoRegistroYLaBandeja() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App")
        let archivos = try #require(FileManager.default.enumerator(at: raiz, includingPropertiesForKeys: nil))
        var quienes: [String] = []
        for case let url as URL in archivos where url.pathExtension == "swift" {
            let texto = try String(contentsOf: url, encoding: .utf8)
            if texto.replacingOccurrences(of: "var onDevolucion: ", with: "").contains("onDevolucion: ") { quienes.append(url.lastPathComponent) }
        }
        #expect(quienes.sorted() == ["InboxDraftEditSheet.swift", "NewTransactionView.swift"])
    }

    @Test(arguments: [
        "boton.titulo", "boton.texto", "nombre", "noCuenta", "cambiar %@", "quitar %@", "parte %1$@ %2$@", "deMas %@", "fallo",
    ])
    func losTextos_estanEnLos16Idiomas(_ clave: String) throws {
        let idiomas = Bundle.main.localizations.filter { $0 != "Base" }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let ruta = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj"))
            let texto = try #require(Bundle(path: ruta)).localizedString(
                forKey: "devolucion.ingreso.\(clave)", value: "FALTA", table: DevolucionesEIngresoText.tabla)
            #expect(texto != "FALTA", "\(idioma): \(clave)")
            #expect(texto.filter { $0 == "%" }.count == clave.filter { $0 == "%" }.count, "\(idioma): \(clave)")
        }
    }
}
