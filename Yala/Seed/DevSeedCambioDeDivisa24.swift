//
//  DevSeedCambioDeDivisa24.swift
//  Yala
//
//  Cuentas 2.4 · cambio de divisa con progreso y Cancelar. `-uitest-seed-cambio-divisa` siembra una cuenta en soles con
//  muchos registros repartidos en ocho tandas de días de 2022 y 2023, lejos de las tasas que siembra el perfil y del año
//  que precarga el arranque: así convertirla tiene que bajar tasas en varias peticiones, y con el proveedor lento de
//  prueba (`-uitest-cambio-divisa-tasas-lentas`) la pantalla enseña el avance y deja tiempo para tocar «Cancelar».
//
//  Sin categorías ni transferencias a propósito: nada de lo que bloquea un cambio de divisa. Idempotente por el nombre
//  de la cuenta. Solo en DEBUG.
//

#if DEBUG
import Foundation
import SwiftData

@MainActor
enum DevSeedCambioDeDivisa24 {

    static let argumento = "-uitest-seed-cambio-divisa"

    /// Nombre fijo, sin localizar: es un asidero del XCUITest. Lleva el prefijo de los datos de prueba.
    static let accountName = "PRUEBA-Cambio de divisa"
    static let currencyCode = "PEN"

    /// Ocho tandas de seis días seguidos, nueve registros por día: 432 registros y ocho peticiones de tasas.
    static let tandas = 8
    static let diasPorTanda = 6
    static let registrosPorDia = 9
    static var totalRegistros: Int { tandas * diasPorTanda * registrosPorDia }

    static var sePide: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains(argumento)
    }

    static func sembrarSiSePide(in context: ModelContext) {
        guard sePide else { return }
        sembrar(in: context)
    }

    static func sembrar(in context: ModelContext) {
        let target = accountName
        let existentes = FetchDescriptor<Account>(predicate: #Predicate { $0.name == target })
        do {
            if try !context.fetch(existentes).isEmpty { return }
        } catch {
            print("DevSeedCambioDeDivisa24: Error al buscar la cuenta: \(error)")
            return
        }

        let account = Account(
            name: accountName,
            currencyCode: currencyCode,
            colorHex: "#0EA5E9",
            iconName: "banknote",
            type: AccountType.cash.rawValue
        )
        context.insert(account)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        guard let inicio = calendar.date(from: DateComponents(year: 2022, month: 2, day: 1, hour: 12)) else { return }

        var n = 0
        for tanda in 0..<tandas {
            // Una tanda cada ~70 días: entre una y otra hay huecos, así que cada tanda es una petición aparte.
            guard let primerDia = calendar.date(byAdding: .day, value: tanda * 70, to: inicio) else { continue }
            for dia in 0..<diasPorTanda {
                guard let fecha = calendar.date(byAdding: .day, value: dia, to: primerDia) else { continue }
                for registro in 0..<registrosPorDia {
                    let importe = Double(12 + (n * 37) % 180)
                    let tx = TransactionItem(
                        date: fecha,
                        amount: -importe,
                        currencyCode: currencyCode,
                        note: "PRUEBA-\(n + 1)",
                        account: account
                    )
                    tx.createdAt = fecha.addingTimeInterval(Double(registro))
                    context.insert(tx)
                    tx.recalculatePreferredCurrency(context: context)
                    n += 1
                }
            }
        }

        do { try context.save() } catch {
            print("DevSeedCambioDeDivisa24: Error al guardar: \(error)")
        }
    }
}
#endif
