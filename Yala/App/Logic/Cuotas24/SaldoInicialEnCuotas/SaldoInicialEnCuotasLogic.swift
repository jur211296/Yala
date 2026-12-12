//
//  SaldoInicialEnCuotasLogic.swift
//  Yala
//
//  Pasar a cuotas una parte del saldo inicial de una tarjeta de crédito (card YAL-399, punto 4 del ticket
//  `2026-12-11-cuotas-en-la-tarjeta`). Si al crear la tarjeta en Yala la deuda del banco ya traía compras en cuotas, el
//  saldo inicial se facturaba entero. Ahora una parte se guarda como un ajuste de saldo en cuotas (la «parte») y el saldo
//  inicial baja en ese monto: lo que se debe no cambia, solo cómo lo factura la tarjeta.
//
//  La parte es un `TransactionItem` con `balanceAdjustmentType == "adjustment"` y cuotas
//  (`installmentCount`/`installmentFirstDueDate`): un ajuste no cuenta como gasto en ningún total, y la tarjeta factura
//  sus cuotas igual que las de una compra (`CreditCardStatementLogic` lee las cuotas de cualquier movimiento negativo).
//  Ningún ajuste normal lleva cuotas (el detalle y el chip de cuotas los excluyen), así que la marca no necesita campo
//  nuevo. Comparte la fecha del saldo inicial.
//
//  Pura: recibe los datos, no lee SwiftData ni la hora.
//

import Foundation

nonisolated enum SaldoInicialEnCuotasLogic {

    /// El `balanceAdjustmentType` del saldo inicial y de la parte (`InitialBalanceService.typeInitialBalance` y
    /// `.typeAdjustment`; aquí copiados porque el servicio vive en el actor principal: un test fija la paridad).
    static let tipoSaldoInicial = "initial_balance"
    static let tipoParte = "adjustment"

    /// Las cuotas que quedan que se pueden elegir.
    static let cuotasRange = 1...60

    /// ¿Es una parte del saldo inicial pasada a cuotas?
    static func esParte(balanceAdjustmentType: String?, installmentCount: Int?) -> Bool {
        balanceAdjustmentType == tipoParte && installmentCount != nil
    }

    /// El detalle del saldo inicial ofrece «Pasar a cuotas una parte» solo en una tarjeta de crédito que debe algo.
    static func ofrecePasar(balanceAdjustmentType: String?, esTarjeta: Bool, amount: Double) -> Bool {
        balanceAdjustmentType == tipoSaldoInicial && esTarjeta && centavos(amount) < 0
    }

    // MARK: - Cuánto se puede pasar

    /// Lo que se puede pasar a cuotas: lo que debe el saldo inicial, más lo que ya tiene la parte que se edita. Los dos
    /// importes con su signo (una deuda es negativa).
    static func disponible(saldoInicial: Double, parteActual: Double = 0) -> Double {
        max(0, -dinero(centavos(saldoInicial) + centavos(parteActual)))
    }

    enum Problema: Equatable, Sendable {
        case sinMonto
        /// Más de lo que debe el saldo inicial: lo que debes cambiaría.
        case pasaDelSaldo(disponible: Double)
        case cuotasFueraDeRango
    }

    static func problema(monto: Double, cuotas: Int, disponible: Double) -> Problema? {
        guard monto.isFinite, centavos(monto) > 0 else { return .sinMonto }
        guard centavos(monto) <= centavos(disponible) else { return .pasaDelSaldo(disponible: disponible) }
        guard cuotasRange.contains(cuotas) else { return .cuotasFueraDeRango }
        return nil
    }

    // MARK: - Cómo queda

    struct Reparto: Equatable, Sendable {
        /// El nuevo importe del saldo inicial (con signo).
        let saldoInicial: Double
        /// El importe de la parte (negativo).
        let parte: Double
    }

    /// Lo que queda al guardar `monto` en cuotas: la suma del saldo inicial y la parte no cambia, al céntimo.
    /// `parteActual` es 0 al pasar una parte nueva.
    static func reparto(saldoInicial: Double, parteActual: Double = 0, monto: Double) -> Reparto {
        let total = centavos(saldoInicial) + centavos(parteActual)
        let parte = -abs(centavos(monto))
        return Reparto(saldoInicial: dinero(total - parte), parte: dinero(parte))
    }

    /// Lo que queda al devolver la parte entera al saldo inicial.
    static func alDevolver(saldoInicial: Double, parte: Double) -> Double {
        dinero(centavos(saldoInicial) + centavos(parte))
    }

    // MARK: - El monto y la cuota

    /// La cuota de cada mes, sin intereses (la última absorbe el residuo, como en cualquier compra en cuotas).
    static func cuota(monto: Double, cuotas: Int) -> Double {
        CuotasCalculo.plan(monto: monto, tea: 0, cuotas: cuotas)?.cuota ?? 0
    }

    /// Al cambiar la cuota a mano, el monto pasa a ser la cuota por las cuotas que quedan.
    static func monto(cuota: Double, cuotas: Int) -> Double {
        guard cuota.isFinite, cuota > 0, cuotas > 0 else { return 0 }
        return dinero(CuotasCalculo.cents(cuota) * Int64(cuotas))
    }

    // MARK: - La próxima cuota

    /// Las fechas que se ofrecen para la próxima cuota: el pago abierto de la tarjeta (el primero que aún no pasa, hoy
    /// incluido) y los siguientes, uno por mes. Vacío si la tarjeta no tiene día de pago: entonces se elige la fecha a
    /// mano. Con día de corte, el pago abierto es el del último corte si aún no llegó: en el banco esa cuota ya está
    /// facturada. En Yala va en lo que se paga en ese corte si el saldo inicial (y con él la parte) es de antes del
    /// corte; si es posterior (una tarjeta creada después de su último corte), todo el saldo inicial, cuota incluida, se
    /// lee como gastado desde el corte, igual que sin cuotas. Lo que debes cuadra en los dos casos.
    static func proximasCuotas(statementDay: Int?, paymentDay: Int?, hoy: Date, calendar: Calendar,
                               cuantas: Int = 12) -> [Date] {
        guard let primera = proximaCuota(statementDay: statementDay, paymentDay: paymentDay, hoy: hoy,
                                         calendar: calendar)
        else { return [] }
        return (1...max(1, cuantas)).map { CuotasCalculo.fecha(cuota: $0, primera: primera, calendar: calendar) }
    }

    /// La próxima cuota por defecto (ver `proximasCuotas`), o `nil` sin día de pago.
    static func proximaCuota(statementDay: Int?, paymentDay: Int?, hoy: Date, calendar: Calendar) -> Date? {
        guard let paymentDay = CreditCardStatementLogic.validDay(paymentDay) else { return nil }
        let today = calendar.startOfDay(for: hoy)
        if let statementDay = CreditCardStatementLogic.validDay(statementDay),
           let cycle = CreditCardStatementLogic.cycle(statementDay: statementDay, paymentDay: paymentDay, now: hoy,
                                                      calendar: calendar) {
            // Con el día de pago igual al de corte, el pago del ciclo anterior cae HOY (el día del corte nuevo).
            let candidatos = [
                CreditCardStatementLogic.previousCycle(before: cycle, statementDay: statementDay, paymentDay: paymentDay,
                                                       calendar: calendar)?.paymentDate,
                cycle.paymentDate,
                CreditCardStatementLogic.nextCycle(after: cycle, statementDay: statementDay, paymentDay: paymentDay,
                                                   calendar: calendar)?.paymentDate,
            ].compactMap { $0 }
            if let primera = candidatos.filter({ $0 >= today }).min() { return primera }
        }
        let day = calendar.component(.day, from: today)
        let parts = calendar.dateComponents([.year, .month], from: today)
        guard let monthStart = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: 1)),
              let month = calendar.date(byAdding: .month, value: paymentDay >= day ? 0 : 1, to: monthStart),
              let date = calendar.date(bySetting: .day, value: paymentDay, of: month)
        else { return nil }
        return calendar.startOfDay(for: date)
    }

    /// La fecha de la última cuota.
    static func ultimaCuota(proxima: Date, cuotas: Int, calendar: Calendar) -> Date {
        CuotasCalculo.fecha(cuota: max(1, cuotas), primera: proxima, calendar: calendar)
    }

    // MARK: - Céntimos

    private static func centavos(_ value: Double) -> Int64 {
        guard value.isFinite else { return 0 }
        return CuotasCalculo.cents(value)
    }

    private static func dinero(_ cents: Int64) -> Double { Double(cents) / 100 }
}
