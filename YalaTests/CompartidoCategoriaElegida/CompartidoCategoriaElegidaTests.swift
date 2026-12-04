//
//  CompartidoCategoriaElegidaTests.swift
//  YalaTests
//
//  Compartido · la categoría elegida por ti se respeta (decisión A de Jürgen del 3-dic-2026, hallazgo h-73dcbb8c98).
//  Cuando el gasto de un grupo cambia de categoría —en «Editar» en tu teléfono o desde el de otro miembro— tu registro
//  sigue la nueva si no la tocaste, y conserva la tuya si la elegiste. Hasta ese día se quedaba siempre con la vieja.
//
//  Los casos del puente recorren las dos procedencias (`isRemoteSync` false y true) porque la regla no mira de dónde viene
//  la pasada: con el bug dentro, «no la tocaste y llega otra» daba la vieja en las dos.
//  Montaje: el de `GroupBridgeEditedAccountTests` (on-disk, tres stores, `shouldSave: false`, `autosaveEnabled = false`
//  y el contexto del singleton soltado al salir).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - La regla, pura

@Suite("Compartido · categoría elegida · la regla")
struct CompartidoCategoriaElegidaReglaTests {

    typealias L = GroupBridgeChosenCategoryLogic

    @Test("la tabla entera")
    func tabla() {
        let comida = UUID(), viajes = UUID(), mia = UUID()
        // Sin categoría del grupo que seguir: nada cambia, tampoco una vacía.
        #expect(L.decide(currentSubcategoryID: comida, groupSubcategoryID: nil, fromGroupRaw: comida.uuidString) == .keep)
        #expect(L.decide(currentSubcategoryID: nil, groupSubcategoryID: nil, fromGroupRaw: nil) == .keep)
        // Vacía: se rellena.
        #expect(L.decide(currentSubcategoryID: nil, groupSubcategoryID: viajes, fromGroupRaw: nil) == .fill)
        #expect(L.decide(currentSubcategoryID: nil, groupSubcategoryID: viajes, fromGroupRaw: comida.uuidString) == .fill)
        // No la tocaste (tiene la que puso el grupo) y el grupo cambió: la sigue.
        #expect(L.decide(currentSubcategoryID: comida, groupSubcategoryID: viajes, fromGroupRaw: comida.uuidString) == .follow)
        // La elegiste tú: se respeta.
        #expect(L.decide(currentSubcategoryID: mia, groupSubcategoryID: viajes, fromGroupRaw: comida.uuidString) == .keep)
        // Registro de antes, sin el campo: lo conservador, no se cambia.
        #expect(L.decide(currentSubcategoryID: comida, groupSubcategoryID: viajes, fromGroupRaw: nil) == .keep)
        // Un campo ilegible cuenta como sin campo.
        #expect(L.decide(currentSubcategoryID: comida, groupSubcategoryID: viajes, fromGroupRaw: "basura") == .keep)
        // Ya tiene la del grupo: si no estaba apuntada, se apunta; si lo estaba, nada.
        #expect(L.decide(currentSubcategoryID: viajes, groupSubcategoryID: viajes, fromGroupRaw: nil) == .adopt)
        #expect(L.decide(currentSubcategoryID: viajes, groupSubcategoryID: viajes, fromGroupRaw: comida.uuidString) == .adopt)
        #expect(L.decide(currentSubcategoryID: viajes, groupSubcategoryID: viajes, fromGroupRaw: viajes.uuidString) == .keep)
        // Mayúsculas o minúsculas: un UUID es el mismo.
        #expect(L.decide(currentSubcategoryID: comida, groupSubcategoryID: viajes,
                         fromGroupRaw: comida.uuidString.lowercased()) == .follow)
    }

    @Test("qué escribe cada decisión")
    func efectos() {
        #expect(L.setsGroupSubcategory(.fill) && L.setsGroupSubcategory(.follow))
        #expect(!L.setsGroupSubcategory(.keep) && !L.setsGroupSubcategory(.adopt))
        #expect(L.stampsFromGroup(.fill) && L.stampsFromGroup(.follow) && L.stampsFromGroup(.adopt))
        #expect(!L.stampsFromGroup(.keep))
    }
}

// MARK: - El puente

@Suite("Compartido · categoría elegida · el puente", .serialized, .privateSessionMarksIsolated)
@MainActor
struct CompartidoCategoriaElegidaPuenteTests {

    // MARK: Montaje

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CategoriaElegida-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "CE-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "CE-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "CE-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private struct Escena {
        let group: SplitGroup
        let expense: SplitExpense
        let efectivo: Account   // USD
        let soles: Account      // PEN
        let comida: Subcategory
        let viajes: Subcategory
        let restaurantes: Subcategory
    }

    /// Un gasto «Cena» de 100 USD a medias con Ana, en la categoría «Comida». `pagoYo` = Caso A; si no, paga Ana (Caso B).
    private func montar(_ context: ModelContext, pagoYo: Bool) throws -> Escena {
        let group = SplitGroup(name: "Viaje", currencyCode: "USD")
        context.insert(group)
        let yo = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana")
        context.insert(yo)
        context.insert(ana)
        let efectivo = Account(name: "Efectivo", currencyCode: "USD", colorHex: "#111111", iconName: "banknote", type: "cash")
        let soles = Account(name: "Soles", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "cash")
        context.insert(efectivo)
        context.insert(soles)
        let gastos = Category(name: "Gastos", colorHex: "#222222", isIncome: false)
        context.insert(gastos)
        let comida = Subcategory(name: "Comida", category: gastos)
        let viajes = Subcategory(name: "Viajes", category: gastos)
        let restaurantes = Subcategory(name: "Restaurantes", category: gastos)
        for sub in [comida, viajes, restaurantes] { context.insert(sub) }
        let expense = SplitExpense(groupZoneID: group.cloudKitZoneID, amount: 100, currencyCode: "USD",
                                   expenseDescription: "Cena",
                                   paidByMemberID: (pagoYo ? yo : ana).id.uuidString)
        expense.subcategoryName = "Comida"
        context.insert(expense)
        for (miembro, monto) in [(yo, 50.0), (ana, 50.0)] {
            context.insert(SplitShare(expenseID: expense.id, memberID: miembro.id.uuidString,
                                      amount: monto, groupZoneID: group.cloudKitZoneID))
        }
        try context.save()
        return Escena(group: group, expense: expense, efectivo: efectivo, soles: soles,
                      comida: comida, viajes: viajes, restaurantes: restaurantes)
    }

    private func conPuente(_ context: ModelContext, _ body: () throws -> Void) throws {
        GroupTransactionBridge.shared.setContext(context)
        let sesiónPrivadaPrevia = SessionState.shared.hasPrivateSession
        SessionState.shared.hasPrivateSession = true
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            SessionState.shared.hasPrivateSession = sesiónPrivadaPrevia
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
            GroupTransactionBridge.shared._testClearContext()
        }
        try body()
    }

    private func puentear(_ e: Escena, cuenta: Account?, remoto: Bool, _ context: ModelContext) throws {
        let atendido = try GroupTransactionBridge.shared.bridgeExpense(
            e.expense, in: e.group, accountForCurrentUser: cuenta, isRemoteSync: remoto, shouldSave: false)
        #expect(atendido)
        try context.save()
    }

    /// Tu registro: el real en tu cuenta (Caso A) o tu parte en «Grupos» (Caso B, `-50`).
    private func tuRegistro(_ e: Escena, casoA: Bool, _ context: ModelContext) throws -> TransactionItem {
        let id = e.expense.id.uuidString
        let todos = try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitExpenseID == id }))
        let mios = casoA
            ? todos.filter { $0.account?.isSystemAccount == false }
            : todos.filter { $0.account?.isSystemAccount == true && $0.amount < 0 }
        #expect(mios.count == 1, "un solo registro tuyo (\(mios.count))")
        return try #require(mios.first)
    }

    /// El gasto cambia de categoría (lo edita alguien) y el puente pasa.
    private func cambiarCategoria(_ e: Escena, a nombre: String, remoto: Bool, casoA: Bool,
                                  _ context: ModelContext) throws {
        e.expense.subcategoryName = nombre
        try context.save()
        try puentear(e, cuenta: casoA && !remoto ? e.efectivo : nil, remoto: remoto, context)
    }

    // MARK: Casos

    @Test("no la tocaste y el grupo cambia de categoría: tu registro sigue la nueva (Caso A y B, aquí y desde otro teléfono)",
          arguments: [true, false], [false, true])
    func noLaTocaste_sigueLaNueva(casoA: Bool, remoto: Bool) throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let e = try montar(context, pagoYo: casoA)
        try conPuente(context) {
            try puentear(e, cuenta: casoA ? e.efectivo : nil, remoto: false, context)
            let antes = try tuRegistro(e, casoA: casoA, context)
            #expect(antes.subcategory?.shortcutID == e.comida.shortcutID)
            #expect(antes.subcategoryFromGroupID == e.comida.shortcutID.uuidString, "nace apuntada")

            try cambiarCategoria(e, a: "Viajes", remoto: remoto, casoA: casoA, context)
            let despues = try tuRegistro(e, casoA: casoA, context)
            #expect(despues.subcategory?.shortcutID == e.viajes.shortcutID, "casoA=\(casoA) remoto=\(remoto)")
            #expect(despues.category?.name == "Gastos")
            #expect(despues.subcategoryFromGroupID == e.viajes.shortcutID.uuidString)
        }
    }

    @Test("la elegiste tú (editando tu registro) y el grupo cambia: se respeta la tuya (Caso A y B, aquí y desde otro teléfono)",
          arguments: [true, false], [false, true])
    func laElegisteTu_seRespeta(casoA: Bool, remoto: Bool) throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let e = try montar(context, pagoYo: casoA)
        try conPuente(context) {
            try puentear(e, cuenta: casoA ? e.efectivo : nil, remoto: false, context)
            // «Editar» en tu registro: eliges «Restaurantes». No marca nada: basta con que sea otra.
            let registro = try tuRegistro(e, casoA: casoA, context)
            registro.subcategory = e.restaurantes
            registro.category = e.restaurantes.safeCategory
            try context.save()

            try cambiarCategoria(e, a: "Viajes", remoto: remoto, casoA: casoA, context)
            let despues = try tuRegistro(e, casoA: casoA, context)
            #expect(despues.subcategory?.shortcutID == e.restaurantes.shortcutID, "casoA=\(casoA) remoto=\(remoto)")
            #expect(despues.subcategoryFromGroupID == e.comida.shortcutID.uuidString, "el apunte no se mueve")

            // Y si el grupo pasa justo a la tuya, desde ahí la sigue.
            try cambiarCategoria(e, a: "Restaurantes", remoto: remoto, casoA: casoA, context)
            #expect(try tuRegistro(e, casoA: casoA, context).subcategoryFromGroupID
                    == e.restaurantes.shortcutID.uuidString)
            try cambiarCategoria(e, a: "Comida", remoto: remoto, casoA: casoA, context)
            #expect(try tuRegistro(e, casoA: casoA, context).subcategory?.shortcutID == e.comida.shortcutID)
        }
    }

    @Test("registro de antes, sin el campo: no se cambia; cuando ya tiene la del grupo se apunta y desde ahí la sigue",
          arguments: [true, false])
    func registroViejo(casoA: Bool) throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let e = try montar(context, pagoYo: casoA)
        try conPuente(context) {
            try puentear(e, cuenta: casoA ? e.efectivo : nil, remoto: false, context)
            // Lo que deja una versión anterior: la categoría puesta y nada apuntado.
            try tuRegistro(e, casoA: casoA, context).subcategoryFromGroupID = nil
            try context.save()

            try cambiarCategoria(e, a: "Viajes", remoto: true, casoA: casoA, context)
            let conservado = try tuRegistro(e, casoA: casoA, context)
            #expect(conservado.subcategory?.shortcutID == e.comida.shortcutID, "sin saber de dónde salió, se conserva")
            #expect(conservado.subcategoryFromGroupID == nil)

            // El grupo vuelve a «Comida» (otra edición cualquiera): coincide, se apunta.
            try cambiarCategoria(e, a: "Comida", remoto: true, casoA: casoA, context)
            #expect(try tuRegistro(e, casoA: casoA, context).subcategoryFromGroupID == e.comida.shortcutID.uuidString)
            try cambiarCategoria(e, a: "Viajes", remoto: true, casoA: casoA, context)
            #expect(try tuRegistro(e, casoA: casoA, context).subcategory?.shortcutID == e.viajes.shortcutID)
        }
    }

    @Test("una categoría del grupo que aquí no existe no borra la tuya", arguments: [true, false])
    func categoriaQueNoResuelve(casoA: Bool) throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let e = try montar(context, pagoYo: casoA)
        try conPuente(context) {
            try puentear(e, cuenta: casoA ? e.efectivo : nil, remoto: false, context)
            try cambiarCategoria(e, a: "Mascotas", remoto: true, casoA: casoA, context)
            let registro = try tuRegistro(e, casoA: casoA, context)
            #expect(registro.subcategory?.shortcutID == e.comida.shortcutID)
            #expect(registro.subcategoryFromGroupID == e.comida.shortcutID.uuidString)
        }
    }

    @Test("Caso A, moneda nueva y otra cuenta al editar (card 8933): la categoría elegida viaja; la del grupo, se actualiza")
    func rehacerEnOtraCuenta() throws {
        for elegida in [true, false] {
            let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
            let context = try makeContext(dir)
            let e = try montar(context, pagoYo: true)
            try conPuente(context) {
                try puentear(e, cuenta: e.efectivo, remoto: false, context)
                if elegida {
                    let registro = try tuRegistro(e, casoA: true, context)
                    registro.subcategory = e.restaurantes
                    registro.category = e.restaurantes.safeCategory
                    try context.save()
                }
                e.expense.currencyCode = "PEN"
                e.expense.subcategoryName = "Viajes"
                try context.save()
                try puentear(e, cuenta: e.soles, remoto: false, context)

                let nuevo = try tuRegistro(e, casoA: true, context)
                #expect(nuevo.account?.shortcutID == e.soles.shortcutID)
                #expect(nuevo.subcategory?.shortcutID == (elegida ? e.restaurantes : e.viajes).shortcutID,
                        "elegida=\(elegida)")
                #expect(nuevo.subcategoryFromGroupID == (elegida ? e.comida : e.viajes).shortcutID.uuidString)
            }
        }
    }

    @Test("Caso B, el gasto cambia de moneda: la pata se rehace y la categoría elegida viaja con su apunte")
    func casoBRehaceLaPata() throws {
        for elegida in [true, false] {
            let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
            let context = try makeContext(dir)
            let e = try montar(context, pagoYo: false)
            try conPuente(context) {
                try puentear(e, cuenta: nil, remoto: false, context)
                if elegida {
                    let registro = try tuRegistro(e, casoA: false, context)
                    registro.subcategory = e.restaurantes
                    registro.category = e.restaurantes.safeCategory
                    try context.save()
                }
                e.expense.currencyCode = "PEN"
                e.expense.subcategoryName = "Viajes"
                try context.save()
                try puentear(e, cuenta: nil, remoto: true, context)

                let nuevo = try tuRegistro(e, casoA: false, context)
                #expect(nuevo.currencyCode == "PEN")
                #expect(nuevo.subcategory?.shortcutID == (elegida ? e.restaurantes : e.viajes).shortcutID,
                        "elegida=\(elegida)")
                #expect(nuevo.subcategoryFromGroupID == (elegida ? e.comida : e.viajes).shortcutID.uuidString)
            }
        }
    }

    @Test("una pasada sin cambios no ensucia el contexto con la categoría")
    func pasadaIdempotente() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let e = try montar(context, pagoYo: true)
        try conPuente(context) {
            try puentear(e, cuenta: e.efectivo, remoto: false, context)
            let registro = try tuRegistro(e, casoA: true, context)
            GroupTransactionBridge.applyGroupCategory(e.comida, to: registro)
            #expect(!registro.hasChanges, "reescribir lo mismo no es un cambio")
        }
    }
}
