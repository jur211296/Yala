//
//  RepartoPorComercioYCuenta.swift
//  Yala
//
//  Distribución › Detalle: el gasto del período por comercio y por cuenta (paridad con Yala web, EST-43). Las mismas reglas
//  que `repartir` de `webapp/src/worker/lecturas/estadisticas.ts`; si cambian allí, cambian aquí:
//  - el comercio es la descripción normalizada (`GastoDelMesCalculo.comercio`) y se llama como la escribió la persona en su
//    movimiento más grande, con el icono y el color de la subcategoría (o la categoría) de ese movimiento;
//  - una tarjeta con varias divisas es una sola cuenta: la principal;
//  - lo devuelto resta, y un comercio que queda en negativo no es parte del gasto (`BreakdownSide`).
//

import Foundation

/// Una fila del reparto por comercio o por cuenta.
struct FilaDeReparto: Identifiable, Equatable {
    /// El comercio normalizado o el identificador de la cuenta. `nil`: «Sin descripción» o «Sin cuenta».
    let clave: String?
    let nombre: String
    let iconName: String
    let colorHex: String
    /// Con el signo de su lado, como `CategorySpendingSummary.amount`.
    let amount: Double
    let percentage: Double
    let isApproximate: Bool
    var previousAmount: Double?

    var id: String { clave ?? "" }

    var variation: Double? {
        PreviousPeriodHelper.calculateVariation(currentAmount: amount, previousAmount: previousAmount ?? 0)
    }
}

struct RepartoPorComercioYCuenta: Equatable {
    var comercios: [FilaDeReparto] = []
    var cuentas: [FilaDeReparto] = []

    static let iconoComercio = "storefront.fill"
    static let iconoCuenta = "building.columns.fill"

    /// `transactions`: las que pasan TODOS los filtros. `accounts`: todas las cuentas, para saber qué línea es de qué tarjeta.
    /// `natures` `nil`: solo gasto, como el resto de Distribución.
    static func calcular(
        transactions: [TransactionItem],
        interval: DateInterval,
        currencyCode: String,
        natures: Set<TransactionNature>?,
        accounts: [Account],
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> RepartoPorComercioYCuenta {
        let incluidas = natures ?? [.expense]
        let roles = AccountLineLogic.resolve(accounts.map { AccountLineNode($0) })
        let cuentaPorID = Dictionary(accounts.map { ($0.shortcutID, $0) }, uniquingKeysWith: { primera, _ in primera })

        var porComercio: [String?: Monton] = [:]
        var porCuenta: [String?: Monton] = [:]
        // Normalizar una descripción cuesta, y en un período largo se repiten: una vez por texto.
        var comercioPorNota: [String: String?] = [:]

        for tx in transactions {
            guard !adjustment.isSuppressed(tx), tx.balanceAdjustmentType == nil, interval.contains(tx.date) else { continue }
            let esIngreso = TransactionClassificationLogic.isIncome(tx)
            guard incluidas.contains(esIngreso ? .income : .expense) else { continue }

            let resuelto = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            )
            let valor = esIngreso ? resuelto.value : 0 - resuelto.value

            let nota = tx.note ?? ""
            let comercio: String?
            if let conocido = comercioPorNota[nota] {
                comercio = conocido
            } else {
                comercio = GastoDelMesCalculo.comercio(de: tx)?.clave
                comercioPorNota[nota] = .some(comercio)
            }
            porComercio[comercio, default: Monton(mayor: tx, valorMayor: valor)]
                .suma(tx, valor: valor, aproximado: resuelto.approximateMagnitude)

            let cabeza = tx.account.map { AccountCardLogic.headID(of: $0.shortcutID, roles: roles).uuidString }
            porCuenta[cabeza, default: Monton(mayor: tx, valorMayor: valor)]
                .suma(tx, valor: valor, aproximado: resuelto.approximateMagnitude)
        }

        return RepartoPorComercioYCuenta(
            comercios: filas(porComercio) { clave, mayor in
                guard clave != nil else {
                    return (L10n.Inbox.noDescription, iconoComercio, AppConstants.uncategorizedColorHex)
                }
                let categoria = mayor.category
                let subcategoria = categoria == nil ? nil : mayor.subcategory
                return (
                    GastoDelMesCalculo.comercio(de: mayor)?.nombre ?? "",
                    conTexto(subcategoria?.iconName) ?? conTexto(categoria?.iconName) ?? iconoComercio,
                    conTexto(subcategoria?.colorHex) ?? conTexto(categoria?.colorHex) ?? AppConstants.uncategorizedColorHex
                )
            },
            cuentas: filas(porCuenta) { clave, mayor in
                guard let clave, let cuenta = UUID(uuidString: clave).flatMap({ cuentaPorID[$0] }) ?? mayor.account else {
                    return (L10n.Report.noAccount, iconoCuenta, AppConstants.uncategorizedColorHex)
                }
                return (
                    cuenta.name,
                    conTexto(cuenta.iconName) ?? iconoCuenta,
                    conTexto(cuenta.colorHex) ?? AppConstants.uncategorizedColorHex
                )
            }
        )
    }

    /// Le pone a cada fila lo que sumó en el período anterior. Lo que no estaba se queda sin comparación.
    mutating func comparar(con anterior: RepartoPorComercioYCuenta) {
        Self.comparar(&comercios, con: anterior.comercios)
        Self.comparar(&cuentas, con: anterior.cuentas)
    }

    private static func comparar(_ filas: inout [FilaDeReparto], con anteriores: [FilaDeReparto]) {
        let montos = Dictionary(anteriores.map { ($0.id, $0.amount) }, uniquingKeysWith: { primero, _ in primero })
        for indice in filas.indices { filas[indice].previousAmount = montos[filas[indice].id] }
    }

    // MARK: - Privado

    private struct Monton {
        /// El movimiento más grande: da el nombre y el icono de un comercio.
        var mayor: TransactionItem
        var valorMayor: Double
        var importe = 0.0
        var aproximado = 0.0

        mutating func suma(_ tx: TransactionItem, valor: Double, aproximado magnitud: Double) {
            importe += valor
            aproximado += magnitud
            // A igual importe, el más reciente: el nombre no puede depender del orden en que lleguen.
            guard valor > valorMayor || (valor == valorMayor && tx.date > mayor.date) else { return }
            mayor = tx
            valorMayor = valor
        }
    }

    private static func filas(
        _ montones: [String?: Monton],
        cara: (String?, TransactionItem) -> (nombre: String, icono: String, color: String)
    ) -> [FilaDeReparto] {
        // `isIncome: true`: el valor ya viene visto desde su lado; aquí solo quita el «−0.00».
        let importes = montones.mapValues { BreakdownSide.amount(signed: $0.importe, isIncome: true) }
        let base = BreakdownSide.base(importes.values)
        return montones.map { clave, monton in
            let importe = importes[clave] ?? 0
            let suya = cara(clave, monton.mayor)
            return FilaDeReparto(
                clave: clave,
                nombre: suya.nombre,
                iconName: suya.icono,
                colorHex: suya.color,
                amount: importe,
                percentage: BreakdownSide.percentage(importe, of: base),
                isApproximate: ApproximateMarkThreshold.marks(approximate: monton.aproximado, total: abs(importe))
            )
        }
        .sorted { antes($0, $1) }
    }

    /// Del importe mayor al menor, sin mirar el signo; a igual importe, lo que no tiene nombre detrás y luego por nombre.
    private static func antes(_ a: FilaDeReparto, _ b: FilaDeReparto) -> Bool {
        let (montoA, montoB) = ((abs(a.amount) * 100).rounded(), (abs(b.amount) * 100).rounded())
        if montoA != montoB { return montoA > montoB }
        if (a.clave == nil) != (b.clave == nil) { return b.clave == nil }
        let orden = a.nombre.localizedStandardCompare(b.nombre)
        return orden == .orderedSame ? a.id < b.id : orden == .orderedAscending
    }

    private static func conTexto(_ texto: String?) -> String? {
        texto.flatMap { $0.isEmpty ? nil : $0 }
    }
}
