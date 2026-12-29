//
//  Importar24Guardado.swift
//  Yala
//
//  Lo que pasa al tocar «Guardar los N» o «Mejor a la Bandeja» en «Esto leí» (Tutoriales y guías 2.4, parte 2). Crea la
//  cuenta con las piezas del paso 1 de Primeros pasos (`FirstAccountCreator`, que da por hecho «Crea tu primera cuenta»),
//  le pone los registros leídos y deja el saldo del estado de cuenta (`InitialBalanceService`). Los PDF van por los
//  borradores y la aprobación de siempre (`DraftService.approveDraft`); Excel y CSV, por la importación de hoy
//  (`TransactionCSVImportService`), que escribe registros y no pasa por la Bandeja.
//
//  Lo importado no cuenta para «Aprende a registrar» (`SetupChecklistManager.noteImportedRecords`): se apunta ANTES de
//  guardar, porque el Panel detecta los pasos mientras se guardan.
//

import Foundation
import SwiftData

@MainActor
enum Importar24Guardado {

    /// La cuenta que propone «Creamos tu cuenta».
    struct CuentaPropuesta: Equatable {
        var nombre: String
        var tipo: FirstAccountFlowLogic.Kind
        var moneda: String
        /// El saldo final que dice el estado de cuenta, si la persona lo escribió.
        var saldoFinal: Double?

        var nombreFinal: String {
            FirstAccountFlowLogic.finalName(typed: nombre, suggested: Self.nombreSugerido(tipo))
        }

        static func nombreSugerido(_ tipo: FirstAccountFlowLogic.Kind) -> String {
            FirstAccountFlowView.suggestedName(for: tipo)
        }
    }

    enum Destino: Equatable {
        case guardar
        case bandeja
    }

    struct Resultado: Equatable {
        let cuenta: String
        let registros: Int
        let destino: Destino
    }

    enum Fallo: Error {
        case sinNada
    }

    // MARK: - PDF

    /// La cuenta que «Esto leí» enseña ya puesta en cada registro: la lista de siempre solo da por listo lo que tiene
    /// cuenta. Se crea al entrar en «Esto leí» con lo propuesto y se confirma al guardar; si la persona vuelve atrás o
    /// sale sin guardar, se retira (`retirar`).
    struct Preparada {
        let cuenta: Account
        /// «Crea tu primera cuenta» ya estaba hecho antes: retirar la cuenta no lo deshace.
        let pasoUnoYaEstaba: Bool
    }

    static func prepararCuenta(
        _ propuesta: CuentaPropuesta,
        borradores: [InboxDraft],
        context: ModelContext
    ) throws -> Preparada {
        let yaEstaba = SetupChecklistManager.shared.stepCompleted[.firstAccount] == true
        let cuenta = try crearCuenta(propuesta, context: context)
        for borrador in borradores where !borrador.isDeleted {
            borrador.account = cuenta
            borrador.needsUserInput.removeAll { $0 == DraftInputRequirement.account }
        }
        try context.save()
        return Preparada(cuenta: cuenta, pasoUnoYaEstaba: yaEstaba)
    }

    /// Nada se guardó: se van lo leído que sigue pendiente y la cuenta (si no tiene nada más), y «Crea tu primera cuenta»
    /// vuelve a como estaba.
    static func retirar(_ preparada: Preparada?, borradores: [InboxDraft], context: ModelContext) {
        for borrador in borradores where !borrador.isDeleted && borrador.status == .pending {
            context.delete(borrador)
        }
        if let preparada, !preparada.cuenta.isDeleted {
            let id = preparada.cuenta.persistentModelID
            let usados: Int
            do {
                usados = try context.fetch(FetchDescriptor<TransactionItem>()).count { $0.account?.persistentModelID == id }
            } catch {
                #if DEBUG
                print("Importar24Guardado: Error: contando los registros de la cuenta: \(error)")
                #endif
                usados = 1
            }
            if usados == 0 {
                context.delete(preparada.cuenta)
                if !preparada.pasoUnoYaEstaba { SetupChecklistManager.shared.undoCompleted(.firstAccount) }
            }
        }
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("Importar24Guardado: Error: retirando lo leído: \(error)")
            #endif
        }
        SessionState.shared.incrementDataVersion()
    }

    /// Confirma la cuenta con lo último que escribió la persona y guarda (o deja en la Bandeja) los borradores.
    /// `borradores` son los que la persona dejó marcados; los demás siguen en la Bandeja con la cuenta, como en la hoja
    /// de la foto.
    static func guardar(
        borradores: [InboxDraft],
        preparada: Preparada,
        cuenta propuesta: CuentaPropuesta,
        destino: Destino,
        context: ModelContext,
        currencyConverter: CurrencyConverter
    ) throws -> Resultado {
        guard !borradores.isEmpty else { throw Fallo.sinNada }
        let cuenta = preparada.cuenta
        cuenta.name = propuesta.nombreFinal
        cuenta.type = propuesta.tipo.accountType.rawValue
        cuenta.colorHex = propuesta.tipo.colorHex
        cuenta.iconName = iconName(for: propuesta.tipo.accountType)
        for borrador in borradores where !borrador.isDeleted { borrador.account = cuenta }

        switch destino {
        case .bandeja:
            try context.save()
            let suma = borradores.compactMap(\.amount).reduce(0, +)
            try ponerSaldoInicial(propuesta, a: cuenta, sumaImportada: suma, registros: [], context: context)
            SessionState.shared.incrementDataVersion()
            return Resultado(cuenta: cuenta.name, registros: borradores.count, destino: .bandeja)

        case .guardar:
            let listos = borradores.filter { !$0.isDeleted && $0.isReadyToApprove }
            try context.save()
            // Antes de aprobar: cada aprobación sube `dataVersion` y el Panel mira los pasos con la cuenta ya hecha.
            SetupChecklistManager.shared.noteImportedRecords(listos.count)
            DraftService.shared.setContext(context)
            var guardados: [TransactionItem] = []
            for borrador in listos {
                do {
                    guardados.append(try DraftService.shared.approveDraft(borrador, currencyConverter: currencyConverter))
                } catch {
                    #if DEBUG
                    print("Importar24Guardado: Error: aprobando un registro leído: \(error)")
                    #endif
                }
            }
            SetupChecklistManager.shared.noteImportedRecords(guardados.count - listos.count)
            let suma = guardados.map(\.amount).reduce(0, +)
            try ponerSaldoInicial(propuesta, a: cuenta, sumaImportada: suma, registros: guardados, context: context)
            SessionState.shared.incrementDataVersion()
            return Resultado(cuenta: cuenta.name, registros: guardados.count, destino: .guardar)
        }
    }

    // MARK: - Excel o CSV

    /// Una fila de la tabla, para «Esto leí».
    nonisolated struct FilaDeTabla: Equatable, Identifiable {
        let id: Int
        let fecha: Date
        let monto: Double
        let nota: String
        let categoria: String
        let moneda: String
    }

    /// Lo que se lee de un Excel o CSV antes de guardar nada: las filas válidas, con la importación de hoy en un
    /// contexto aparte que se tira (el molde de `ImportPreviewService`).
    nonisolated struct VistaDeTabla {
        let tabla: ImportTable
        let filas: [FilaDeTabla]
        let moneda: String
    }

    /// Lee y valida fuera del hilo principal (YAL-102): el contexto aparte nace y muere ahí.
    static func leerTabla(url: URL, monedaPrincipal: String, container: ModelContainer) async throws -> VistaDeTabla {
        let preferida = CurrencyDefaults.currentPreferred
        return try await Task.detached(priority: .userInitiated) {
            let tabla = try ImportFileReader.readTable(from: url)
            guard !tabla.rows.isEmpty else { throw ImportError.emptyFile }
            let monedas = tabla.rows.map { TransactionCSVImportService.normalizeCurrencyInput($0.currency) }.filter { !$0.isEmpty }
            let masUsada = Dictionary(grouping: monedas, by: { $0 }).max { $0.value.count < $1.value.count }?.key
            let moneda = Importar24Logica.monedaDeLaCuenta(documento: masUsada, principal: monedaPrincipal)

            let aparte = ModelContext(container)
            aparte.autosaveEnabled = false
            defer { aparte.rollback() }
            let provisional = Account(name: "", currencyCode: moneda, colorHex: "6366F1", iconName: "building.columns", type: AccountType.savings.rawValue)
            aparte.insert(provisional)
            let resultado = TransactionCSVImportService.result(of: try TransactionCSVImportService.plan(
                tabla, destination: .account(provisional), in: aparte, preferredCode: preferida,
                allowCreatingNewCategories: true, skippingInvalidRows: true))
            let filas = resultado.drafts.enumerated().map { indice, fila in
                // Una fila sin categoría en el archivo entra sin ella (REG-56).
                let categoria = fila.subcategory?.name ?? L10n.Report.uncategorized
                return FilaDeTabla(
                    id: indice, fecha: fila.date, monto: NSDecimalNumber(decimal: fila.amount).doubleValue,
                    nota: fila.note ?? categoria, categoria: categoria,
                    moneda: fila.normalizedCurrencyCode)
            }
            return VistaDeTabla(tabla: tabla, filas: filas, moneda: moneda)
        }.value
    }

    /// Crea la cuenta e importa la tabla en ella. Escribe registros (no pasa por la Bandeja).
    static func guardarTabla(
        _ vista: VistaDeTabla,
        url: URL,
        cuenta propuesta: CuentaPropuesta,
        context: ModelContext
    ) async throws -> Resultado {
        guard !vista.filas.isEmpty else { throw Fallo.sinNada }
        let cuenta = try crearCuenta(propuesta, context: context)
        SetupChecklistManager.shared.noteImportedRecords(vista.filas.count)
        let resultado: ImportSummary
        do {
            resultado = try await ImportFueraDelHilo.importAndSave(
                from: url, destination: .account(cuenta), in: context, preparedTable: vista.tabla, remembersForUndo: false)
        } catch {
            SetupChecklistManager.shared.noteImportedRecords(-vista.filas.count)
            throw error
        }
        SetupChecklistManager.shared.noteImportedRecords(resultado.createdCount - vista.filas.count)
        let suma = vista.filas.map(\.monto).reduce(0, +)
        try ponerSaldoInicial(propuesta, a: cuenta, sumaImportada: suma, registros: [], context: context)
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
        return Resultado(cuenta: cuenta.name, registros: resultado.createdCount, destino: .guardar)
    }

    // MARK: - Piezas

    private static func crearCuenta(_ propuesta: CuentaPropuesta, context: ModelContext) throws -> Account {
        var borrador = FirstAccountDraft(mainCurrency: propuesta.moneda)
        borrador.kind = propuesta.tipo
        borrador.name = propuesta.nombre
        return try FirstAccountCreator.create(
            borrador, suggestedName: CuentaPropuesta.nombreSugerido(propuesta.tipo), in: context)
    }

    private static func ponerSaldoInicial(
        _ propuesta: CuentaPropuesta,
        a cuenta: Account,
        sumaImportada: Double,
        registros: [TransactionItem],
        context: ModelContext
    ) throws {
        guard let inicial = Importar24Logica.saldoInicial(saldoFinal: propuesta.saldoFinal, sumaImportada: sumaImportada),
              let subcategoria = InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context)
        else { return }
        _ = InitialBalanceService.setInitialBalance(
            amount: inicial, for: cuenta, subcategory: subcategoria, allTransactions: registros, context: context)
        try context.save()
    }
}
