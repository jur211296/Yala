//
//  SavingsGoal.swift
//  Yala
//
//  Una meta de ahorro (Metas 2.4, lote P06). Se ata a una o varias cuentas («una cubeta es una cuenta», Jürgen,
//  9-dic-2026) y se llena con lo que entra en ellas. Gratis y sin límite.
//
//  Qué guarda: lo que decide la persona. Lo que la meta lleva se CALCULA (`MetasCalculo.estado`): el apartado inicial
//  más el reparto de lo que entró a sus cuentas, más los movimientos manuales. El reparto no se guarda, así que dos
//  teléfonos no pueden repartir dos veces el mismo ingreso.
//
//  CloudKit: todo con valor por defecto u opcional, sin relaciones (las cuentas van por `Account.shortcutID` en texto).
//  Los movimientos van en un JSON dentro de la meta: dos teléfonos que editen la MISMA meta sin conexión se pisan
//  (gana el último), riesgo aceptado en el Paso 0 del encargo.
//

import Foundation
import SwiftData

@Model
final class SavingsGoal {
    /// Identidad estable (y de sync en el Modo Nube: `sync_id_source = SavingsGoal.id`).
    @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()
    var name: String = ""
    /// El objetivo, en la divisa de la meta.
    var targetAmount: Double = 0
    /// Fecha opcional: «Te faltan S/ 250 al mes para jul».
    var targetDate: Date?
    /// `reparto: A`: cuánto de lo que entra a sus cuentas va a la meta cada mes, en la divisa de la meta.
    var monthlyAmount: Double = 0
    var currencyCode: String = "PEN"
    /// Las cuentas que la llenan, por `Account.shortcutID`, separadas por coma, en el orden elegido.
    var accountIDsRaw: String = ""
    /// `metas_base: A`: lo apartado de lo que ya había en cada cuenta al crearla. JSON `{ "<shortcutID>": céntimos }`.
    var initialAllocationsRaw: String = ""
    /// Agregar, Retirar, Usar, la respuesta a «¿de qué meta salen?» y el interés. JSON `[MetasCalculo.Ajuste]`.
    var movementsRaw: String = ""
    var colorHex: String = "#0E9F8A"
    var iconName: String = "target"
    var sortOrder: Int = 0
    /// Cuándo se cumplió (la meta pasa a Cumplidas; su dinero sigue apartado hasta usarlo o liberarlo).
    var completedAt: Date?
    var isArchived: Bool = false
    var createdAt: Date = Date.now

    init(
        name: String,
        targetAmount: Double,
        targetDate: Date? = nil,
        monthlyAmount: Double = 0,
        currencyCode: String = "PEN",
        accountIDs: [UUID] = [],
        sortOrder: Int = 0,
        createdAt: Date = Date.now
    ) {
        self.name = name
        self.targetAmount = targetAmount
        self.targetDate = targetDate
        self.monthlyAmount = monthlyAmount
        self.currencyCode = currencyCode
        self.accountIDsRaw = SavingsGoal.encodeAccountIDs(accountIDs)
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }
}

// MARK: - Lectura y escritura de los campos de texto

extension SavingsGoal {
    var accountIDs: [UUID] {
        get { accountIDsRaw.split(separator: ",").compactMap { UUID(uuidString: String($0).trimmingCharacters(in: .whitespaces)) } }
        set { accountIDsRaw = SavingsGoal.encodeAccountIDs(newValue) }
    }

    /// Céntimos por cuenta. Un JSON que no se lee da vacío (y se registra en DEBUG).
    var initialAllocations: [UUID: Int64] {
        get {
            guard !initialAllocationsRaw.isEmpty, let data = initialAllocationsRaw.data(using: .utf8) else { return [:] }
            do {
                let raw = try JSONDecoder().decode([String: Int64].self, from: data)
                var result: [UUID: Int64] = [:]
                for (key, value) in raw { if let id = UUID(uuidString: key) { result[id] = value } }
                return result
            } catch {
                #if DEBUG
                print("SavingsGoal: Error: apartado inicial ilegible: \(error)")
                #endif
                return [:]
            }
        }
        set {
            let raw = Dictionary(uniqueKeysWithValues: newValue.filter { $0.value != 0 }.map { ($0.key.uuidString, $0.value) })
            initialAllocationsRaw = SavingsGoal.encode(raw) ?? ""
        }
    }

    var movements: [MetasCalculo.Ajuste] {
        get {
            guard !movementsRaw.isEmpty, let data = movementsRaw.data(using: .utf8) else { return [] }
            do {
                return try SavingsGoal.decoder.decode([MetasCalculo.Ajuste].self, from: data)
            } catch {
                #if DEBUG
                print("SavingsGoal: Error: movimientos ilegibles: \(error)")
                #endif
                return []
            }
        }
        set { movementsRaw = newValue.isEmpty ? "" : (SavingsGoal.encode(newValue) ?? movementsRaw) }
    }

    /// La meta como la lee el cálculo, en céntimos.
    /// La meta para `MetasCalculo`. `factor`: cuenta → divisa de la meta (`MetasServicio` lo calcula con la tasa de hoy).
    func calculo(factor: [UUID: Double] = [:]) -> MetasCalculo.Meta {
        MetasCalculo.Meta(
            id: id,
            objetivo: MetasCalculo.cents(targetAmount),
            montoMensual: MetasCalculo.cents(monthlyAmount),
            cuentas: accountIDs,
            creada: createdAt,
            inicial: initialAllocations,
            ajustes: movements,
            factor: factor
        )
    }

    static func encodeAccountIDs(_ ids: [UUID]) -> String {
        var seen = Set<UUID>()
        return ids.filter { seen.insert($0).inserted }.map(\.uuidString).joined(separator: ",")
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()

    private static func encode<T: Encodable>(_ value: T) -> String? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        do {
            return String(data: try encoder.encode(value), encoding: .utf8)
        } catch {
            #if DEBUG
            print("SavingsGoal: Error: no se pudo codificar: \(error)")
            #endif
            return nil
        }
    }
}
