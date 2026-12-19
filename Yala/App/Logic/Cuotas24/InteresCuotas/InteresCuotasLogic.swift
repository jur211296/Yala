//
//  InteresCuotasLogic.swift
//  Yala
//
//  Compras en cuotas con intereses (card YAL-400, punto 5 del ticket `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`,
//  opción a de Jürgen del 11-dic-2026). El banco cobra en cada cuota capital + interés; la deuda de Yala solo tiene el
//  capital (la compra entera). Cada corte, el interés de la cuota se apunta como un gasto de la tarjeta el día del corte,
//  y así «Pagas en el corte» cuadra con el banco y pagar la cuota no baja la deuda de más.
//
//  El gasto de interés se reconoce por `TransactionItem.metaRef`: «cuotaInteres:<ms>:<k>», con el `createdAt` de la compra
//  en milisegundos y el número de cuota. `metaRef` ya viaja por iCloud y por el Modo Nube; los lectores de metas
//  (`MetaRef`) solo miran «uso:» e «interes» exactos. La compra se reconoce por su `createdAt` y no por `syncID`, que en
//  iCloud es `nil`.
//
//  Pura: recibe los datos, no lee SwiftData ni la hora.
//

import Foundation

nonisolated enum InteresCuotasLogic {

    // MARK: - La marca del gasto de interés

    static let prefijo = "cuotaInteres:"

    struct Ref: Equatable, Sendable {
        /// El `createdAt` de la compra, en milisegundos.
        let compraMs: Int64
        /// 1…n.
        let cuota: Int
    }

    static func milisegundos(_ fecha: Date) -> Int64 {
        let ms = (fecha.timeIntervalSince1970 * 1_000).rounded(.down)
        guard ms.isFinite, abs(ms) < 9e15 else { return 0 }
        return Int64(ms)
    }

    static func ref(compraCreada: Date, cuota: Int) -> String {
        "\(prefijo)\(milisegundos(compraCreada)):\(cuota)"
    }

    /// La marca de un gasto de interés, o `nil` si el registro no es uno.
    static func leer(_ metaRef: String?) -> Ref? {
        guard let metaRef, metaRef.hasPrefix(prefijo) else { return nil }
        let partes = metaRef.dropFirst(prefijo.count).split(separator: ":")
        guard partes.count == 2, let ms = Int64(partes[0]), let k = Int(partes[1]), k >= 1 else { return nil }
        return Ref(compraMs: ms, cuota: k)
    }

    static func esInteres(_ metaRef: String?) -> Bool { leer(metaRef) != nil }

    /// Si la marca es de la compra creada en `creada`. CloudKit y el Modo Nube guardan la fecha en milisegundos, y un
    /// teléfono puede tener el instante con más precisión que otro: se admite 1 ms de diferencia.
    static func esDeLaCompra(_ ref: Ref, creada: Date) -> Bool {
        abs(ref.compraMs - milisegundos(creada)) <= 1
    }

    // MARK: - Qué intereses tocan

    /// Un interés que ya tocó apuntar: el de la cuota `cuota`, el día `fecha`, por `monto` (positivo).
    struct Apunte: Equatable, Sendable {
        let cuota: Int
        let fecha: Date
        let monto: Double
    }

    /// El día en que se apunta el interés de la cuota que se paga en `pagoDeLaCuota`: el corte cuyo pago la cobra. Sin día
    /// de corte (o sin día de pago), el día de pago de la cuota.
    static func fechaDelInteres(pagoDeLaCuota: Date, statementDay: Int?, paymentDay: Int?, calendar: Calendar) -> Date {
        let pago = calendar.startOfDay(for: pagoDeLaCuota)
        guard let corte = CreditCardStatementLogic.validDay(statementDay),
              let diaPago = CreditCardStatementLogic.validDay(paymentDay),
              var ciclo = CreditCardStatementLogic.cycle(statementDay: corte, paymentDay: diaPago, now: pago,
                                                         calendar: calendar)
        else { return pago }
        // La cuota entra en el pago del MISMO MES que su fecha (`CompraEnCuotasLogic.numeroDeCuota`): se busca ese ciclo.
        for _ in 0..<3 {
            let meses = CuotasCalculo.meses(desde: ciclo.paymentDate, hasta: pago, calendar: calendar)
            if meses == 0 { return ciclo.statementDate }
            let siguiente = meses > 0
                ? CreditCardStatementLogic.nextCycle(after: ciclo, statementDay: corte, paymentDay: diaPago,
                                                     calendar: calendar)
                : CreditCardStatementLogic.previousCycle(before: ciclo, statementDay: corte, paymentDay: diaPago,
                                                         calendar: calendar)
            guard let siguiente else { break }
            ciclo = siguiente
        }
        return pago
    }

    /// Todos los intereses del plan de una compra, uno por cuota con interés, con el día de su corte (también los de cortes
    /// que aún no llegan). Sin intereses (TEA 0) no hay ninguno. Las cuotas adelantadas no llevan interés: se pagaron en
    /// capital y su interés se ahorra (card YAL-598).
    static func todosLosApuntes(_ t: CompraEnCuotasLogic.Terminos, statementDay: Int?, paymentDay: Int?,
                                calendar: Calendar) -> [Apunte] {
        guard t.tea > 0, let plan = t.plan else { return [] }
        return plan.filas.compactMap { fila in
            guard !t.esAdelantada(fila.numero), CuotasCalculo.cents(fila.interes) > 0 else { return nil }
            let pago = CuotasCalculo.fecha(cuota: fila.numero, primera: t.primerPago, calendar: calendar)
            let fecha = fechaDelInteres(pagoDeLaCuota: pago, statementDay: statementDay, paymentDay: paymentDay,
                                        calendar: calendar)
            return Apunte(cuota: fila.numero, fecha: fecha, monto: fila.interes)
        }
    }

    /// Los intereses de una compra que ya tocó apuntar a `hoy`: los de cortes de hoy o antes.
    static func apuntes(_ t: CompraEnCuotasLogic.Terminos, statementDay: Int?, paymentDay: Int?, hoy: Date,
                        calendar: Calendar) -> [Apunte] {
        let today = calendar.startOfDay(for: hoy)
        return todosLosApuntes(t, statementDay: statementDay, paymentDay: paymentDay, calendar: calendar)
            .filter { $0.fecha <= today }
    }

    // MARK: - Reconciliar lo que hay con lo que toca

    /// Un gasto de interés ya guardado de UNA compra.
    struct Existente: Equatable, Sendable {
        /// Posición en la lista del llamador.
        let indice: Int
        let cuota: Int
        let fecha: Date
        /// Positivo.
        let monto: Double
        let creado: Date
    }

    enum Accion: Equatable, Sendable {
        case crear(Apunte)
        /// El gasto `indice` pasa a decir lo de `Apunte` (monto o fecha cambiaron: otra TEA, otro corte, otra gracia).
        case actualizar(indice: Int, Apunte)
        case borrar(indice: Int)
    }

    /// Qué hacer para que los intereses guardados de una compra sean los que tocan. `plan` son todos los intereses de la
    /// compra (`todosLosApuntes`): se crean los de cortes de `hoy` o antes que faltan; uno ya guardado se corrige a lo del
    /// plan aunque su corte aún no llegue aquí (otro teléfono, en otra zona horaria, pudo apuntarlo ya), y solo se borra lo
    /// que el plan ya no tiene (TEA 0, menos cuotas, cuotas quitadas). De dos copias de la misma cuota (dos teléfonos que la
    /// apuntaron a la vez) se queda la creada antes, la misma en los dos teléfonos; si se crearon en el mismo instante no
    /// borra ninguna (borrarían una cada uno y no quedaría ninguna).
    static func reconciliar(plan: [Apunte], hoy: Date, existentes: [Existente], calendar: Calendar) -> [Accion] {
        var acciones: [Accion] = []
        let today = calendar.startOfDay(for: hoy)
        let porCuota = Dictionary(grouping: existentes, by: \.cuota)
        let cuotasDelPlan = Set(plan.map(\.cuota))
        for apunte in plan {
            let copias = (porCuota[apunte.cuota] ?? []).sorted { a, b in
                a.creado != b.creado ? a.creado < b.creado : a.indice < b.indice
            }
            guard let primera = copias.first else {
                if apunte.fecha <= today { acciones.append(.crear(apunte)) }
                continue
            }
            if CuotasCalculo.cents(primera.monto) != CuotasCalculo.cents(apunte.monto)
                || calendar.startOfDay(for: primera.fecha) != calendar.startOfDay(for: apunte.fecha) {
                acciones.append(.actualizar(indice: primera.indice, apunte))
            }
            for copia in copias.dropFirst() where copia.creado != primera.creado {
                acciones.append(.borrar(indice: copia.indice))
            }
        }
        for existente in existentes where !cuotasDelPlan.contains(existente.cuota) {
            acciones.append(.borrar(indice: existente.indice))
        }
        return acciones
    }

    // MARK: - La TEA a partir de la cuota que cobra el banco

    enum DesdeCuota: Equatable, Sendable {
        /// La TEA (fracción) que da esa cuota.
        case tea(Double)
        /// La cuota es la compra repartida en partes iguales: no hay intereses.
        case sinIntereses
        /// La cuota no alcanza para pagar la compra en esas cuotas.
        case noAlcanza
        /// La cuota es tan alta que ninguna tasa razonable la explica.
        case muyAlta
        /// Falta el monto de la compra o la cuota.
        case faltanDatos
    }

    /// Lo que pide «Cuota del banco»: la cuota de cada mes del estado de cuenta, con el interés incluido. La TEA que sale
    /// es la que hace que el método francés de Yala dé esa cuota (`CuotasCalculo.tcea`).
    static func teaDesdeCuota(monto: Double, cuota: Double, cuotas: Int) -> DesdeCuota {
        guard monto.isFinite, cuota.isFinite, monto > 0, cuota > 0, CuotasCalculo.cuotasRange.contains(cuotas)
        else { return .faltanDatos }
        let totalCentimos = CuotasCalculo.cents(cuota) * Int64(cuotas)
        let montoCentimos = CuotasCalculo.cents(monto)
        // Partes iguales: la cuota de Yala sin intereses (la última absorbe el residuo), con un céntimo de redondeo.
        if let sinInteres = CuotasCalculo.cuotaCalculada(monto: monto, tea: 0, cuotas: cuotas),
           abs(CuotasCalculo.cents(cuota) - CuotasCalculo.cents(sinInteres)) <= 1 {
            return .sinIntereses
        }
        guard totalCentimos > montoCentimos else { return .noAlcanza }
        guard let tea = CuotasCalculo.tcea(monto: monto, cuota: cuota, cuotas: cuotas), tea > 0, tea.isFinite
        else { return .muyAlta }
        return .tea(tea)
    }
}
