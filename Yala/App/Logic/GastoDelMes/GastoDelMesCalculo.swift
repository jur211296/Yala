//
//  GastoDelMesCalculo.swift
//  Yala
//
//  El widget «Tu gasto del mes» del Panel (cuentas 2.4, punto 3; decisión de Jürgen del 2026-12-09): «Dónde gastas»
//  (ranking de comercios: compras, monto y % del gasto) y «Con qué cuenta» (reparto del gasto por cuenta). Se calcula
//  AQUÍ, en un solo sitio.
//
//  Qué cuenta es la regla del gasto del hero del Panel (`HeroBucketsCalculator`): con el mismo intervalo, las dos vistas
//  suman esa misma cifra. El intervalo es el de aquí (`mes`):
//  - fuera los ajustes de saldo, los saldos iniciales, las transferencias y lo que te deben (`balanceAdjustmentType`);
//  - solo movimientos con cuenta, de una cuenta elegible (con historial y dentro del filtro de cuentas del Panel);
//  - fuera las patas de préstamo de Grupos (`GroupBridgeStatsAdjustment.isSuppressed`) y, con el ajuste apagado, lo de
//    Grupos (`BridgedTransactionFilter`);
//  - gasto o ingreso con `TransactionClassificationLogic.isIncome` (la categoría manda; sin categoría, el signo);
//  - CON SIGNO: una devolución resta de su comercio y de su cuenta (`ingreso-gasto.md`);
//  - cada importe a la divisa preferida con `CashFlowCalculator.resolvedAmount` (divisas mezcladas);
//  - el mes va del día 1 a hoy y cierra en 23:59:59 (`CLAUDE.md`, cálculos con fechas), como «Este mes» en el resto de la
//    app y como la web: es lo que ya gastaste; lo fechado más adelante no cuenta (Jürgen, 2026-12-29).
//
//  Comercio = la descripción del registro, normalizada (`MerchantCanonicalizer`, la clave de los gastos hormiga). Lo
//  registrado sin descripción no tiene comercio: va a «Sin descripción», así el ranking también suma el gasto del mes.
//

import Foundation
import SwiftData

enum GastoDelMesCalculo {

    /// Comercios que se enseñan con nombre; el resto va junto en «Y otros N comercios».
    static let comerciosVisibles = 5
    /// Cuentas que se enseñan con nombre en el reparto; el resto, en «Otras N».
    static let cuentasVisibles = 4

    struct Comercio: Equatable, Identifiable {
        /// La clave normalizada (`MerchantCanonicalizer`).
        let id: String
        /// Cómo lo escribió la persona: la descripción del gasto más grande de ese comercio.
        let nombre: String
        /// Cuántos gastos (sin contar devoluciones).
        let compras: Int
        /// Lo gastado, con signo, en la divisa preferida.
        let monto: Double
    }

    struct CuentaDelGasto: Equatable, Identifiable {
        let id: PersistentIdentifier
        let nombre: String
        let colorHex: String
        let monto: Double
    }

    struct Resultado: Equatable {
        /// El gasto del mes: la suma de todo lo de abajo, igual que el gasto del mes del Panel.
        let total: Double
        /// Todos los comercios, del que más al que menos (a igual monto, por nombre).
        let comercios: [Comercio]
        /// Lo gastado sin descripción, y cuántos gastos.
        let sinComercio: Double
        let comprasSinComercio: Int
        /// Todas las cuentas con gasto, de la que más a la que menos.
        let cuentas: [CuentaDelGasto]

        static let vacio = Resultado(total: 0, comercios: [], sinComercio: 0, comprasSinComercio: 0, cuentas: [])

        /// No hubo gastos este mes (o se compensaron con devoluciones hasta cero o menos).
        var estaVacio: Bool { comercios.isEmpty && comprasSinComercio == 0 }

        /// Los que se nombran y lo que queda en «Y otros N comercios».
        var comerciosArriba: [Comercio] { Array(comercios.prefix(GastoDelMesCalculo.comerciosVisibles)) }
        var otrosComercios: (cantidad: Int, monto: Double) {
            let resto = comercios.dropFirst(GastoDelMesCalculo.comerciosVisibles)
            return (resto.count, resto.reduce(0) { $0 + $1.monto })
        }

        /// Las cuentas que se nombran y lo que queda en «Otras N».
        var cuentasArriba: [CuentaDelGasto] { Array(cuentas.prefix(GastoDelMesCalculo.cuentasVisibles)) }
        var otrasCuentas: (cantidad: Int, monto: Double) {
            let resto = cuentas.dropFirst(GastoDelMesCalculo.cuentasVisibles)
            return (resto.count, resto.reduce(0) { $0 + $1.monto })
        }

        /// La parte de un monto en el gasto del mes (0…1). Sin gasto positivo, 0: no hay de qué hablar.
        func fraccion(_ monto: Double) -> Double {
            total > 0 ? monto / total : 0
        }
    }

    /// El mes de `fecha`, del día 1 al final de ese día (23:59:59): lo fechado más adelante no cuenta hasta que llegue.
    static func mes(de fecha: Date, calendar: Calendar = .current) -> DateInterval? {
        guard let inicio = calendar.dateInterval(of: .month, for: fecha)?.start,
              let manana = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: fecha)) else { return nil }
        return DateInterval(start: inicio, end: max(inicio, manana.addingTimeInterval(-1)))
    }

    /// Las cuentas cuyos movimientos cuentan: con historial (`keepsHistory`) y dentro del filtro de cuentas, la misma
    /// regla que la elegibilidad del Panel y de Estadísticas (`session-filters.md`).
    static func cuentasElegibles(
        _ cuentas: [Account],
        incluidas: Set<PersistentIdentifier>,
        excluidas: Set<PersistentIdentifier>
    ) -> Set<PersistentIdentifier> {
        let filtro = EntityFilter(included: incluidas, excluded: excluidas)
        return Set(cuentas.filter { $0.keepsHistory && filtro.matches($0.persistentModelID) }.map(\.persistentModelID))
    }

    static func calcular(
        movimientos: [TransactionItem],
        mes: DateInterval,
        cuentasElegibles: Set<PersistentIdentifier>,
        divisa: String,
        ajuste: GroupBridgeStatsAdjustment = .none,
        incluyeGrupos: Bool = true,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> Resultado {
        struct Acumulado {
            var nombre: String
            var mayor: Double
            var compras: Int
            var monto: Double
        }
        var porComercio: [String: Acumulado] = [:]
        var sinComercio = 0.0
        var comprasSinComercio = 0
        var porCuenta: [PersistentIdentifier: (cuenta: Account, monto: Double)] = [:]
        var total = 0.0

        for tx in movimientos where tx.balanceAdjustmentType == nil {
            guard mes.contains(tx.date),
                  let cuenta = tx.account,
                  cuentasElegibles.contains(cuenta.persistentModelID),
                  !ajuste.isSuppressed(tx),
                  BridgedTransactionFilter.shouldInclude(
                    splitExpenseID: tx.splitExpenseID,
                    splitSettlementID: tx.splitSettlementID,
                    includeGroupsToggle: incluyeGrupos),
                  !TransactionClassificationLogic.isIncome(tx)
            else { continue }

            let resuelto = CashFlowCalculator.resolvedAmount(tx, currencyCode: divisa, adjustment: ajuste, converter: converter)
            // Gasto con signo: un gasto suma, una devolución (importe positivo en categoría de gasto) resta.
            let gasto = -resuelto.value
            total += gasto
            let esCompra = gasto > 0

            let actual = porCuenta[cuenta.persistentModelID]
            porCuenta[cuenta.persistentModelID] = (cuenta, (actual?.monto ?? 0) + gasto)

            if let (clave, nombre) = comercio(de: tx) {
                var acumulado = porComercio[clave] ?? Acumulado(nombre: nombre, mayor: 0, compras: 0, monto: 0)
                acumulado.monto += gasto
                if esCompra { acumulado.compras += 1 }
                if gasto > acumulado.mayor {
                    acumulado.mayor = gasto
                    acumulado.nombre = nombre
                }
                porComercio[clave] = acumulado
            } else {
                sinComercio += gasto
                if esCompra { comprasSinComercio += 1 }
            }
        }

        var comercios: [Comercio] = []
        for (clave, acumulado) in porComercio {
            comercios.append(Comercio(id: clave, nombre: acumulado.nombre, compras: acumulado.compras, monto: acumulado.monto))
        }
        comercios.sort { a, b in antes(a.monto, a.nombre, b.monto, b.nombre) }

        var cuentas: [CuentaDelGasto] = []
        for (id, par) in porCuenta where abs(par.monto) >= 0.005 {
            cuentas.append(CuentaDelGasto(id: id, nombre: par.cuenta.name, colorHex: par.cuenta.colorHex, monto: par.monto))
        }
        cuentas.sort { a, b in antes(a.monto, a.nombre, b.monto, b.nombre) }
        return Resultado(
            total: total, comercios: comercios, sinComercio: sinComercio, comprasSinComercio: comprasSinComercio,
            cuentas: cuentas
        )
    }

    /// Del monto mayor al menor; a igual monto, por nombre (el orden no puede depender del diccionario).
    private static func antes(_ montoA: Double, _ nombreA: String, _ montoB: Double, _ nombreB: String) -> Bool {
        if montoA != montoB { return montoA > montoB }
        return nombreA.localizedStandardCompare(nombreB) == .orderedAscending
    }

    /// El comercio de un registro: su descripción normalizada. Sin descripción (o con una que no deja nada al
    /// normalizarla), `nil`.
    static func comercio(de tx: TransactionItem) -> (clave: String, nombre: String)? {
        guard let nota = tx.note?.trimmingCharacters(in: .whitespacesAndNewlines), !nota.isEmpty else { return nil }
        let clave = MerchantCanonicalizer.canonicalize(nota)
        return clave.isEmpty ? nil : (clave, nota)
    }
}
