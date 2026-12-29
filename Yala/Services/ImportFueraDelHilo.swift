//
//  ImportFueraDelHilo.swift
//  Yala
//
//  Importar sin dejar la pantalla quieta (card YAL-102). Hasta el 25-dic-2026 «Importar» leía, validaba, creaba y guardaba
//  en el hilo principal: con 10.000 filas la pantalla no respondía durante más de dos segundos.
//
//  Ahora todo eso corre fuera de él, en un contexto PROPIO del import que guarda UNA sola vez. Eso es también lo que lo hace
//  todo o nada: lo creado no existe para nadie hasta ese guardado, así que otro que guarde en medio (la nube, otra
//  pantalla) no se lo lleva a medias, y si algo falla no queda nada. Justo antes, y solo si hace falta, un guardado corto
//  retrocede la fecha del saldo inicial, y se deshace si el grande falla (`adelantarSaldos`, con lo que no cubre).
//
//  Lo único que vuelve al hilo principal es convertir a la moneda preferida, porque las tasas viven ahí: se hace de una ida,
//  por valor y a tramos cortos.
//
//  Las reglas del import (duplicados, transferencias, saldos iniciales) no están aquí: son las piezas de
//  `TransactionCSVImportService`, las mismas que compone `importTable`.
//

import Foundation
import SwiftData
import UIKit

/// Lo que el import cuenta al terminar. Por valor: los objetos creados son del contexto del import.
nonisolated struct ImportSummary: Sendable {
    let createdCount: Int
    let failures: [ImportError]
    let skippedDuplicateCount: Int
    let initialBalanceCount: Int
    /// De la fecha más antigua a la más reciente de lo que entró; `nil` si no entró nada.
    let dateRange: DateInterval?
}

@MainActor
enum ImportFueraDelHilo {

    nonisolated enum Failure: LocalizedError {
        /// Las cuentas o categorías del archivo no dejaron de cambiar mientras se importaba. No entró nada.
        case keepsChanging

        var errorDescription: String? { L10n.Common.saveError }
    }

    /// Cuántas veces se prueba si otro toca lo mismo en medio (`ownersChanged`).
    nonisolated static let maxAttempts = 4

    /// Los puntos donde una prueba se mete en medio. En producción no hacen nada.
    nonisolated struct Seams: Sendable {
        var beforeSave: @Sendable () async throws -> Void = {}
        var save: @Sendable (ModelContext) throws -> Void = { try $0.save() }
    }

    /// Importa y guarda. Si algo falla, no queda nada del import y se relanza el error.
    ///
    /// - Parameters:
    ///   - context: el de la pantalla. Lo que tuviera pendiente se guarda antes (igual que hacía el import), para que el
    ///     contexto propio lo vea; de él salen también las tasas.
    ///   - preparedTable: la tabla que leyó la vista previa, para no leer el archivo dos veces.
    ///   - remembersForUndo: apunta lo creado para poder deshacerlo (`ImportUndoService`).
    static func importAndSave(
        from url: URL,
        destination: ImportDestination,
        in context: ModelContext,
        allowCreatingNewCategories: Bool = true,
        skippingDuplicates: Bool = false,
        preparedTable: ImportTable? = nil,
        remembersForUndo: Bool,
        seams: Seams = Seams()
    ) async throws -> ImportSummary {
        if context.hasChanges { try context.save() }
        // Después de guardar: una cuenta recién creada tiene hasta entonces un identificador temporal.
        let target = DestinationByID(destination)
        let container = context.container
        let preferredCode = CurrencyDefaults.currentPreferred
        let undoURL = remembersForUndo ? ImportUndoService.fileURL : nil
        let convert: @MainActor @Sendable ([Creation.Request]) async throws -> [Creation.Outcome] = { requests in
            try await convertInSteps(requests, to: preferredCode, in: context)
        }

        // Si la persona sale de Yala a mitad, iOS deja terminar.
        let background = UIApplication.shared.beginBackgroundTask(withName: "importar")
        defer { if background != .invalid { UIApplication.shared.endBackgroundTask(background) } }

        let summary = try await Task.detached(priority: .userInitiated) {
            try await run(
                url: url, target: target, container: container, preferredCode: preferredCode,
                allowCreatingNewCategories: allowCreatingNewCategories, skippingDuplicates: skippingDuplicates,
                preparedTable: preparedTable, undoURL: undoURL, seams: seams, convert: convert)
        }.value
        refresh(context)
        // Telemetría propia: «usó esta función» (uno al día), con lo importado ya guardado. «Importa tu último mes» no la
        // cuenta: es otra función.
        if remembersForUndo { MetricsService.used(.importar) }
        return summary
    }

    /// La pantalla tiene ya leídas las cuentas y las categorías, y un guardado de otro contexto no le actualiza sus listas:
    /// `account.transactions` seguía en las de antes hasta volver a consultar la cuenta (medido el 2026-12-25, iOS 27.2).
    /// Los saldos iniciales, porque el import puede haberles movido la fecha o el importe.
    ///
    /// No lanza: el import ya está guardado, y contarlo como fallo invitaría a repetirlo.
    private static func refresh(_ context: ModelContext) {
        do {
            _ = try context.fetch(FetchDescriptor<Account>())
            _ = try context.fetch(FetchDescriptor<Category>())
            _ = try context.fetch(FetchDescriptor<Subcategory>())
            _ = try context.fetch(FetchDescriptor<Tag>())
            _ = try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.balanceAdjustmentType != nil }))
        } catch {
            #if DEBUG
            print("ImportFueraDelHilo: Error: releyendo tras importar: \(error)")
            #endif
        }
    }

    private typealias Creation = TransactionCSVImportService.Creation

    /// Lee el archivo y lo intenta; si otro tocó en medio lo que el import usa, tira lo hecho y empieza de nuevo con lo
    /// último, que es barato: nadie había visto nada.
    nonisolated private static func run(
        url: URL,
        target: DestinationByID,
        container: ModelContainer,
        preferredCode: String,
        allowCreatingNewCategories: Bool,
        skippingDuplicates: Bool,
        preparedTable: ImportTable?,
        undoURL: URL?,
        seams: Seams,
        convert: @MainActor @Sendable ([TransactionCSVImportService.Creation.Request]) async throws
            -> [TransactionCSVImportService.Creation.Outcome]
    ) async throws -> ImportSummary {
        let table = try preparedTable ?? ImportFileReader.readTable(from: url)
        guard !table.rows.isEmpty else { throw ImportError.emptyFile }
        for _ in 0..<maxAttempts {
            if let summary = try await attempt(
                table, target: target, container: container, preferredCode: preferredCode,
                allowCreatingNewCategories: allowCreatingNewCategories, skippingDuplicates: skippingDuplicates,
                undoURL: undoURL, seams: seams, convert: convert) { return summary }
        }
        throw Failure.keepsChanging
    }

    /// Una pasada entera en un contexto nuevo. `nil` si otro cambió en medio algo de lo que usa: no guardó nada.
    nonisolated private static func attempt(
        _ table: ImportTable,
        target: DestinationByID,
        container: ModelContainer,
        preferredCode: String,
        allowCreatingNewCategories: Bool,
        skippingDuplicates: Bool,
        undoURL: URL?,
        seams: Seams,
        convert: @MainActor @Sendable ([TransactionCSVImportService.Creation.Request]) async throws
            -> [TransactionCSVImportService.Creation.Outcome]
    ) async throws -> ImportSummary? {
        let own = ModelContext(container)
        own.autosaveEnabled = false
        do {
            let windowStart = Date.now
            let plan = try TransactionCSVImportService.plan(
                table, destination: target.resolved(in: own), in: own, preferredCode: preferredCode,
                allowCreatingNewCategories: allowCreatingNewCategories, skippingInvalidRows: true,
                skippingDuplicates: skippingDuplicates)
            let creation = try TransactionCSVImportService.create(plan, in: own, aplazandoSaldos: true)
            creation.apply(try await convert(creation.requests))
            try await seams.beforeSave()
            let porAdelantar = Dictionary(
                creation.saldosPorAdelantar.map { ($0.cuenta, $0.fecha) }, uniquingKeysWith: { first, _ in first })
            let adelanto = try await prepararAdelanto(porAdelantar, container: container, convert: convert)
            // Desde aquí hasta guardar no se espera a nadie: lo que se comprueba es lo que se guarda.
            guard try !ownersChanged(owners(of: own), since: windowStart, in: container),
                  try adelantarSaldos(adelanto, porAdelantar, container: container, preferredCode: preferredCode) else {
                own.rollback()
                return nil
            }
            let adelantados = adelanto.map(\.datos)
            let initialBalanceChanges = creation.saldosPorAdelantar.compactMap { cambio in
                adelantados.first { $0.esSaldo && $0.cuenta == cambio.cuenta }
                    .map { ImportInitialBalanceChange(transaction: cambio.saldo, previousDate: $0.antes) }
            }
            let result = TransactionCSVImportService.result(of: plan, initialBalanceChanges: initialBalanceChanges)
            // El registro se arma antes de guardar (después, `insertedModelsArray` está vacío) y se escribe después.
            let record = undoURL == nil ? nil : ImportUndoService.record(
                of: own.insertedModelsArray, initialBalanceChanges: initialBalanceChanges,
                windowStart: windowStart, windowEnd: .now)
            do {
                try seams.save(own)
            } catch {
                devolverSaldos(adelantados, container: container)
                throw error
            }
            if let record, let undoURL { ImportUndoService.save(record, to: undoURL) }
            let dates = result.drafts.map(\.date)
            return ImportSummary(
                createdCount: result.createdCount,
                failures: result.failures,
                skippedDuplicateCount: result.skippedDuplicateCount,
                initialBalanceCount: result.initialBalances.count,
                dateRange: dates.min().flatMap { first in dates.max().map { DateInterval(start: first, end: $0) } })
        } catch {
            own.rollback()
            throw error
        }
    }

    /// Lo que el import cambia y lo que usa: las cuentas, categorías y etiquetas de los movimientos que crea. Hay que
    /// nombrarlas aparte porque enlazarles un movimiento no las cuenta como cambiadas (`AltaDeMovimiento.enlazarEnLote`).
    nonisolated private static func owners(of own: ModelContext) -> Set<PersistentIdentifier> {
        var owners = Set(own.changedModelsArray.map(\.persistentModelID))
        for case let transaction as TransactionItem in own.insertedModelsArray {
            if let account = transaction.account { owners.insert(account.persistentModelID) }
            if let category = transaction.category { owners.insert(category.persistentModelID) }
            if let subcategory = transaction.subcategory { owners.insert(subcategory.persistentModelID) }
            for tag in transaction.tags ?? [] { owners.insert(tag.persistentModelID) }
        }
        for case let subcategory as Subcategory in own.insertedModelsArray {
            if let category = subcategory.category { owners.insert(category.persistentModelID) }
        }
        return owners
    }

    /// Si otro contexto guardó algo sobre lo que este import usa: la pasada se hizo con una cuenta que ya es otra. También
    /// caza lo borrado, y una cuenta, categoría o etiqueta NUEVA, que el import podría estar creando también: se repetiría.
    /// El contexto propio aún no guardó, así que todo lo que haya en el historial desde `start` es de otro.
    ///
    /// Lo que llega DESPUÉS de esta comprobación, mientras se guarda (~1 s con 10.000 filas), no se pierde: SwiftData guarda
    /// la fila entera de lo que cambió, y el import no cambia nada que ya existiera: ni la cuenta, la categoría o la etiqueta
    /// de lo que crea (YAL-785), ni la categoría que estrena subcategoría (`AltaDeMovimiento.colgar`). El saldo inicial que
    /// retrocede de fecha va aparte, sobre lo último que haya (`adelantarSaldos`).
    nonisolated private static func ownersChanged(
        _ owners: Set<PersistentIdentifier>, since start: Date, in container: ModelContainer
    ) throws -> Bool {
        let creatable = Set([
            Schema.entityName(for: Account.self), Schema.entityName(for: Category.self),
            Schema.entityName(for: Subcategory.self), Schema.entityName(for: Tag.self)
        ])
        let history = ModelContext(container)
        history.autosaveEnabled = false
        return try history.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>(predicate: #Predicate { $0.timestamp > start }))
            .contains { transaction in
                transaction.changes.contains { change in
                    let id = change.changedPersistentIdentifier
                    if case .insert = change, creatable.contains(id.entityName) { return true }
                    return owners.contains(id)
                }
            }
    }

    // MARK: - El saldo inicial que retrocede

    /// Un saldo inicial, o una de sus partes en cuotas, al que el import le cambia la fecha: cómo estaba y a dónde va.
    nonisolated private struct FilaAdelantada: Sendable, Hashable {
        let id: PersistentIdentifier
        let cuenta: PersistentIdentifier
        let esSaldo: Bool
        let antes: Date
        let ahora: Date
        /// `nil` si no es un número: no se convierte (`leaveUnconverted`).
        let importe: Decimal?
        let moneda: String
        let tasa: Double
        let convertido: Decimal?
        let preferida: String
        let provisional: Bool

        init(_ fila: TransactionItem, cuenta: PersistentIdentifier, esSaldo: Bool, ahora: Date) {
            id = fila.persistentModelID
            self.cuenta = cuenta
            self.esSaldo = esSaldo
            antes = fila.date
            self.ahora = ahora
            importe = AmountInputHelper.representable(fila.amount)
            moneda = fila.currencyCode
            tasa = fila.exchangeRate
            convertido = AmountInputHelper.representable(fila.amountInPreferredCurrency)
            preferida = fila.preferredCurrencyCode
            provisional = fila.isExchangeRateProvisional
        }
    }

    /// Lo que habrá que cambiar y su conversión en la fecha nueva. Aparte porque convertir espera al hilo principal.
    nonisolated private static func prepararAdelanto(
        _ fechas: [PersistentIdentifier: Date], container: ModelContainer,
        convert: @MainActor @Sendable ([TransactionCSVImportService.Creation.Request]) async throws
            -> [TransactionCSVImportService.Creation.Outcome]
    ) async throws -> [(datos: FilaAdelantada, conversion: TransactionCSVImportService.Creation.Outcome)] {
        guard !fechas.isEmpty else { return [] }
        let leidas = try filasPorAdelantar(fechas, in: ModelContext(container)).map(\.datos)
        let outcomes = try await convert(leidas.map {
            Creation.Request(amount: $0.importe ?? 0, currencyCode: $0.moneda, date: $0.ahora)
        })
        return zip(leidas, outcomes).map { (datos: $0, conversion: $1) }
    }

    /// Lleva a su fecha el saldo inicial de cada cuenta (y sus partes en cuotas), en un guardado propio y corto. `false` si
    /// ya no son como se prepararon: no guardó nada y la pasada se repite.
    ///
    /// Es lo único que el import cambia de lo que ya había. En el guardado grande, su fila entera volvía a como estaba al
    /// empezar y se perdía lo que otro le cambiara mientras se escribía el archivo. Aquí se lee, se cambia y se guarda en el
    /// acto. Va ANTES del grande para que el archivo no entre nunca a medias: si el grande falla, `devolverSaldos` lo deshace.
    /// Lo que no cubre: si iOS cierra la app entre los dos, o el disco tampoco admite la vuelta, del archivo no entra nada pero
    /// el saldo se queda en la fecha nueva. No se pierde dinero, y repetir la importación lo deja como toca.
    nonisolated private static func adelantarSaldos(
        _ adelanto: [(datos: FilaAdelantada, conversion: TransactionCSVImportService.Creation.Outcome)],
        _ fechas: [PersistentIdentifier: Date], container: ModelContainer, preferredCode: String
    ) throws -> Bool {
        guard !fechas.isEmpty else { return true }
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let filas = try filasPorAdelantar(fechas, in: context)
        guard Set(filas.map(\.datos)) == Set(adelanto.map(\.datos)) else { return false }
        let conversiones = Dictionary(adelanto.map { ($0.datos, $0.conversion) }, uniquingKeysWith: { first, _ in first })
        for (fila, datos) in filas {
            fila.date = datos.ahora
            if datos.importe != nil, let conversion = conversiones[datos] {
                fila.applyConversion(conversion.amount, isExact: conversion.isExact, preferredCode: preferredCode)
            } else {
                fila.leaveUnconverted(preferredCode: preferredCode)
            }
        }
        if context.hasChanges { try context.save() }
        return true
    }

    nonisolated private static func filasPorAdelantar(
        _ fechas: [PersistentIdentifier: Date], in context: ModelContext
    ) throws -> [(fila: TransactionItem, datos: FilaAdelantada)] {
        let ajustes = try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.balanceAdjustmentType != nil }))
        return fechas.flatMap { cuenta, fecha -> [(fila: TransactionItem, datos: FilaAdelantada)] in
            let suyas = ajustes.filter { $0.account?.persistentModelID == cuenta }
            guard let saldo = suyas.first(where: { $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance }),
                  saldo.date > fecha else { return [] }
            let partes = suyas.filter { SaldoInicialEnCuotasService.esParte($0) && $0.date != fecha }
            return [(saldo, FilaAdelantada(saldo, cuenta: cuenta, esSaldo: true, ahora: fecha))]
                + partes.map { ($0, FilaAdelantada($0, cuenta: cuenta, esSaldo: false, ahora: fecha)) }
        }
    }

    /// El archivo no entró: los saldos vuelven a su fecha, y lo que otro les haya cambiado desde entonces se queda.
    nonisolated private static func devolverSaldos(_ filas: [FilaAdelantada], container: ModelContainer) {
        guard !filas.isEmpty else { return }
        let context = ModelContext(container)
        context.autosaveEnabled = false
        do {
            let ajustes = Dictionary(
                try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.balanceAdjustmentType != nil }))
                    .map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
            for datos in filas {
                guard let fila = ajustes[datos.id], fila.date == datos.ahora else { continue }
                fila.date = datos.antes
                if AmountInputHelper.representable(fila.amount) != datos.importe || fila.currencyCode != datos.moneda {
                    // Otro le cambió el importe: su conversión, hecha con otra fecha, queda pendiente de repasar.
                    fila.isExchangeRateProvisional = true
                } else if datos.importe != nil, let convertido = datos.convertido {
                    fila.applyConversion(convertido, isExact: !datos.provisional, preferredCode: datos.preferida)
                    // Tal cual: la de una conversión sin escribir (0 con importe) no sale de dividir.
                    fila.exchangeRate = datos.tasa
                }
            }
            try context.save()
        } catch {
            #if DEBUG
            print("ImportFueraDelHilo: Error: devolviendo la fecha del saldo inicial: \(error)")
            #endif
        }
    }

    /// Convierte por tramos cortos, dejando que la pantalla atienda entre uno y otro.
    private static func convertInSteps(
        _ requests: [Creation.Request], to preferredCode: String, in context: ModelContext
    ) async throws -> [Creation.Outcome] {
        let cesion = CesionDelHilo { true }
        return try await cesion.porTrozos(requests, tamano: 32) { slice in
            slice.map { TransactionCSVImportService.convert($0, to: preferredCode, in: context) }
        }
    }
}

/// A qué cuentas va el import, sin objetos: los de la pantalla son de otro contexto.
nonisolated enum DestinationByID: Sendable {
    case account(PersistentIdentifier)
    case byCurrency([String: PersistentIdentifier])
    case accountColumn(allowedNewAccountKeys: Set<String>?)

    init(_ destination: ImportDestination) {
        switch destination {
        case .account(let account): self = .account(account.persistentModelID)
        case .byCurrency(let map): self = .byCurrency(map.mapValues(\.persistentModelID))
        case .accountColumn(let allowed): self = .accountColumn(allowedNewAccountKeys: allowed)
        }
    }

    /// Las mismas cuentas, leídas en `context`. Por consulta y no con `model(for:)`, que fabrica la cuenta aunque ya no
    /// exista.
    func resolved(in context: ModelContext) throws -> ImportDestination {
        if case .accountColumn(let allowed) = self { return .accountColumn(allowedNewAccountKeys: allowed) }
        let accounts = Dictionary(
            try context.fetch(FetchDescriptor<Account>()).map { ($0.persistentModelID, $0) },
            uniquingKeysWith: { first, _ in first })
        func account(_ id: PersistentIdentifier) throws -> Account {
            guard let account = accounts[id] else { throw ImportPreviewService.Failure.accountUnavailable }
            return account
        }
        switch self {
        case .account(let id): return .account(try account(id))
        case .byCurrency(let map): return .byCurrency(try map.mapValues(account))
        case .accountColumn(let allowed): return .accountColumn(allowedNewAccountKeys: allowed)
        }
    }
}
