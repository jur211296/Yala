//
//  DesgloseDelSaldo.swift
//  Yala
//
//  PANEL-33 (YAL-891): cuánto pone cada cuenta en «Tu saldo hoy» y cuáles no suman, para la hoja del «?», como «Por qué
//  este monto» de Yala web. Cada cuenta se suma con la misma regla que el saldo grande (`SumaSaldoVivo`), así las filas
//  dan su total.
//

import Foundation
import SwiftData

struct DesgloseDelSaldo: Equatable {

    /// Por qué una cuenta queda fuera.
    enum Motivo: Equatable { case archivada, excluida, gruposApagados }

    struct Aporte: Equatable, Identifiable {
        let id: PersistentIdentifier
        let nombre: String
        /// Lo que pone en el saldo, en la divisa principal y al cambio de hoy.
        let importe: Double
        let esAproximado: Bool
        /// Su saldo en su propia divisa; `nil` si es la principal.
        let nativo: Nativo?
        /// De quién sale «Suma en Tu dinero hoy»: la tarjeta si es una línea suya, si no la propia cuenta.
        let duenaID: UUID
        let cuentaPorTipo: Bool

        /// Si suma también en «Tu dinero hoy», con lo que la persona haya cambiado.
        func esDinero(_ cambios: [UUID: Bool]) -> Bool { cambios[duenaID] ?? cuentaPorTipo }
    }

    struct Nativo: Equatable {
        let importe: Double
        let divisa: String
        /// Puede serlo aunque la fila no lo sea: miden cifras distintas (una cuenta en dólares con movimientos en soles).
        let esAproximado: Bool
    }

    struct Fuera: Equatable, Identifiable {
        let id: PersistentIdentifier
        let nombre: String
        let motivo: Motivo
    }

    let suman: [Aporte]
    let fuera: [Fuera]
    /// El saldo grande del Panel, no la suma de las filas: es la misma cifra que la persona acaba de tocar.
    let total: Double
    let totalEsAproximado: Bool

    // MARK: - Qué cuentas

    /// Las que no suman, con su motivo. `filtro` es el del Panel: filtrado por cuentas, salen solo esas.
    static func fuera(
        _ cuentas: [Account], totalAccountIDs: Set<PersistentIdentifier>, filtro: EntityFilter<PersistentIdentifier>
    ) -> [Fuera] {
        cuentas.compactMap { cuenta in
            let id = cuenta.persistentModelID
            guard !totalAccountIDs.contains(id), filtro.matches(id) else { return nil }
            let motivo: Motivo
            if cuenta.isArchivedByThePerson {
                motivo = .archivada
            } else if cuenta.excludeFromStatistics {
                motivo = .excluida
            } else if cuenta.isSystemAccount {
                motivo = .gruposApagados
            } else {
                return nil
            }
            return Fuera(id: id, nombre: cuenta.name, motivo: motivo)
        }
    }

    // MARK: - Cuánto pone cada una

    /// Una suma por cuenta, con la regla del saldo grande.
    struct Suma {
        private var porCuenta: [PersistentIdentifier: LiveBalanceCalculator.SumaSaldoVivo]

        init(cuentas: [Account], totalAccountIDs: Set<PersistentIdentifier>, asOf now: Date = .now) {
            porCuenta = [:]
            for cuenta in cuentas where totalAccountIDs.contains(cuenta.persistentModelID) {
                porCuenta[cuenta.persistentModelID] = .init(accounts: [cuenta], asOf: now)
            }
        }

        mutating func sumar(_ tx: TransactionItem) {
            guard let id = tx.account?.persistentModelID else { return }
            porCuenta[id]?.sumar(tx)
        }

        func aportes(
            cuentas: [Account], divisaPrincipal: String, converter: CurrencyConverting = CurrencyConverter.shared
        ) -> [Aporte] {
            cuentas.compactMap { cuenta in
                guard let suma = porCuenta[cuenta.persistentModelID] else { return nil }
                let enPrincipal = suma.desglose(preferredCurrencyCode: divisaPrincipal, converter: converter)
                let importe = (enPrincipal.convertedTotal as NSDecimalNumber).doubleValue
                // Una cuenta de Grupos que archivó la propia app no se ve en ningún sitio: solo sale si pone algo.
                if cuenta.isSystemAccount, cuenta.isArchived, abs(importe) < 0.005 { return nil }
                var nativo: Nativo?
                if cuenta.currencyCode != divisaPrincipal {
                    let enLaSuya = suma.desglose(preferredCurrencyCode: cuenta.currencyCode, converter: converter)
                    nativo = Nativo(
                        importe: (enLaSuya.convertedTotal as NSDecimalNumber).doubleValue,
                        divisa: cuenta.currencyCode, esAproximado: enLaSuya.amountsAreApproximate)
                }
                let duena = PanelMoneyScopeLogic.owner(of: cuenta, among: cuentas)
                return Aporte(
                    id: cuenta.persistentModelID, nombre: cuenta.name, importe: importe,
                    esAproximado: enPrincipal.amountsAreApproximate, nativo: nativo, duenaID: duena.shortcutID,
                    cuentaPorTipo: PanelMoneyScopeLogic.countsByDefault(type: PanelMoneyScopeLogic.accountType(duena)))
            }
        }
    }
}

extension PanelViewModel {
    /// El desglose del saldo que el Panel enseña ahora, con los movimientos que ya cargó. Recorre el historial por tramos;
    /// `nil` si el almacén cambió a medio camino.
    func desgloseDelSaldo(filtro: EntityFilter<PersistentIdentifier>) async -> DesgloseDelSaldo? {
        let cuentas = accounts
        let ids = panelTotalAccountIDs
        let total = panelTotalBalance
        let totalEsAproximado = panelTotalBalanceIsApproximate
        let cesion = CesionDelHilo(sigue: { [weak self] in self?.isDetachedFromMountedStore == false })
        var suma = DesgloseDelSaldo.Suma(cuentas: cuentas, totalAccountIDs: ids)
        do {
            try await CalculadorasPorTramos.recorrer(transactions, cesion: cesion) { suma.sumar($0) }
        } catch {
            return nil // cancelada: la hoja se cerró o el almacén cambió
        }
        let vivas = cuentas.filter { !$0.isDeleted && $0.modelContext != nil }
        return DesgloseDelSaldo(
            suman: suma.aportes(cuentas: vivas, divisaPrincipal: defaultCurrencyCode),
            fuera: DesgloseDelSaldo.fuera(vivas, totalAccountIDs: ids, filtro: filtro),
            total: total,
            totalEsAproximado: totalEsAproximado
        )
    }
}
