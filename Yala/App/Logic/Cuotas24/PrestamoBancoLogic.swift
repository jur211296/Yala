//
//  PrestamoBancoLogic.swift
//  Yala
//
//  Un préstamo del banco en Planificados (Cuotas 2.4, lote P04, `prestamos_lugar: A`). Es un pago planificado mensual
//  que además guarda el monto financiado, la TEA, el número de cuotas y el primer vencimiento (`ScheduledPayment.loan*`).
//  Cada cuota pagada se registra como un solo gasto, como cualquier pago planificado: marcarla avanza `nextDueDate` y de
//  ahí sale el número de la cuota que toca, sin escribir nada más. `endDate` es la última cuota: al pagarla, el pago se
//  apaga solo (`ScheduledPaymentDraftService`).
//
//  `amount` es la cuota que se paga. Si no es la calculada, es la «cuota del banco» (con desgravamen, seguros o
//  comisiones dentro): el calendario la usa y la diferencia sale como «otros cargos»; la TCEA se calcula con ella.
//
//  Pura.
//

import Foundation

nonisolated enum PrestamoBancoLogic {

    /// Lo que se guarda de un préstamo.
    struct Datos: Equatable, Sendable {
        let monto: Double
        let tea: Double
        let cuotas: Int
        let primerVencimiento: Date
        /// La cuota que se paga (`ScheduledPayment.amount`).
        let cuotaPagada: Double

        var plan: CuotasCalculo.Plan? { CuotasCalculo.plan(monto: monto, tea: tea, cuotas: cuotas) }
    }

    static func datos(principal: Double?, annualRate: Double?, count: Int?, firstDue: Date?, amount: Double) -> Datos? {
        guard let principal, principal.isFinite, principal > 0, let count, CuotasCalculo.cuotasRange.contains(count),
              let firstDue
        else { return nil }
        let tea = (annualRate ?? 0).isFinite ? max(0, annualRate ?? 0) : 0
        return Datos(monto: principal, tea: tea, cuotas: count, primerVencimiento: firstDue, cuotaPagada: abs(amount))
    }

    /// ¿La cuota que se paga es otra que la calculada? (medio céntimo de tolerancia).
    static func esCuotaDelBanco(_ d: Datos) -> Bool {
        guard let calc = d.plan?.cuota else { return false }
        return abs(calc - d.cuotaPagada) >= 0.005
    }

    /// Lo que la cuota del banco cobra de más (o de menos) sobre la calculada, cada mes.
    static func otrosCargos(_ d: Datos) -> Double {
        guard let calc = d.plan?.cuota else { return 0 }
        return Double(CuotasCalculo.cents(d.cuotaPagada) - CuotasCalculo.cents(calc)) / 100
    }

    /// La TCEA: con la cuota del banco si es otra; si no, la de la cuota calculada (igual a la TEA salvo redondeo).
    static func tcea(_ d: Datos) -> Double? {
        CuotasCalculo.tcea(monto: d.monto, cuota: d.cuotaPagada, cuotas: d.cuotas)
    }

    /// La fecha de la última cuota (lo que va en `endDate`).
    static func ultimoVencimiento(_ d: Datos, calendar: Calendar) -> Date {
        CuotasCalculo.fecha(cuota: d.cuotas, primera: d.primerVencimiento, calendar: calendar)
    }

    /// El primer vencimiento PENDIENTE de un préstamo que ya lleva `pagadas` cuotas: el `nextDueDate` al crearlo.
    static func proximoVencimiento(_ d: Datos, pagadas: Int, calendar: Calendar) -> Date {
        CuotasCalculo.fecha(cuota: min(max(pagadas, 0), d.cuotas - 1) + 1, primera: d.primerVencimiento,
                            calendar: calendar)
    }

    /// El número de la cuota que vence en el mes de `vencimiento` (1…n), o `nil` fuera del préstamo.
    static func numeroDeCuota(_ d: Datos, vencimiento: Date, calendar: Calendar) -> Int? {
        let k = CuotasCalculo.meses(desde: d.primerVencimiento, hasta: vencimiento, calendar: calendar) + 1
        return (1...d.cuotas).contains(k) ? k : nil
    }

    /// Cuántas cuotas van pagadas: las que vencen antes de `nextDueDate`. Solo la fecha: un préstamo terminado ya la
    /// tiene después de la última cuota (es lo que lo da por terminado, `ScheduledPaymentListLogic.isFinished`) y uno
    /// pausado sigue en la suya. Mirar «apagado» confundía los dos: el pausado salía con todo pagado.
    static func pagadas(_ d: Datos, nextDueDate: Date, calendar: Calendar) -> Int {
        let k = CuotasCalculo.meses(desde: d.primerVencimiento, hasta: nextDueDate, calendar: calendar)
        return min(max(k, 0), d.cuotas)
    }

    /// Avance de un préstamo a hoy.
    struct Avance: Equatable, Sendable {
        let pagadas: Int
        let cuotas: Int
        /// La cuota que toca (1…n), o `nil` si ya está terminado.
        let actual: Int?
        /// Capital que aún se debe.
        let debes: Double
        let interesTotal: Double
        /// El interés de las cuotas que faltan.
        let interesQueFalta: Double
        var terminado: Bool { actual == nil }
        var fraccion: Double { cuotas > 0 ? Double(pagadas) / Double(cuotas) : 0 }
    }

    static func avance(_ d: Datos, nextDueDate: Date, calendar: Calendar) -> Avance? {
        guard let plan = d.plan else { return nil }
        let pagadas = pagadas(d, nextDueDate: nextDueDate, calendar: calendar)
        let debes = pagadas == 0 ? d.monto : plan.filas[pagadas - 1].saldo
        let falta = plan.filas.dropFirst(pagadas).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.interes) }
        return Avance(pagadas: pagadas, cuotas: d.cuotas, actual: pagadas < d.cuotas ? pagadas + 1 : nil,
                      debes: debes, interesTotal: plan.interesTotal, interesQueFalta: Double(falta) / 100)
    }

    /// Una fila del calendario con su fecha y lo que se paga ese mes (con la cuota del banco, si es otra).
    struct FilaCalendario: Equatable, Sendable {
        let fila: CuotasCalculo.Fila
        let fecha: Date
        /// Lo que se paga: la cuota calculada más los otros cargos (la última absorbe su residuo igual).
        let pago: Double
        let otros: Double
    }

    static func calendario(_ d: Datos, calendar: Calendar) -> [FilaCalendario] {
        guard let plan = d.plan else { return [] }
        let otros = esCuotaDelBanco(d) ? otrosCargos(d) : 0
        return plan.filas.map { fila in
            FilaCalendario(fila: fila,
                           fecha: CuotasCalculo.fecha(cuota: fila.numero, primera: d.primerVencimiento, calendar: calendar),
                           pago: Double(CuotasCalculo.cents(fila.cuota) + CuotasCalculo.cents(otros)) / 100,
                           otros: otros)
        }
    }
}

// MARK: - Guardar al editar

extension PrestamoBancoLogic {
    /// Lo que decide la próxima fecha de un préstamo: pagadas, número de cuotas y primer vencimiento.
    struct Calendario: Equatable, Sendable {
        let pagadas: Int
        let cuotas: Int
        let primerVencimiento: Date
    }

    /// Cómo está guardado el pago que se edita.
    struct Guardado: Equatable, Sendable {
        let proximo: Date
        let activo: Bool
        let pausado: Bool
    }

    /// La próxima fecha y si queda activo al guardar. Si el calendario no cambió desde que se abrió, el pago se queda
    /// como estaba: un préstamo terminado no se reactiva (con su última cuota otra vez en la Bandeja) por cambiarle el
    /// nombre, y uno pausado sigue pausado. Si cambió, la fecha es la calculada y solo un pausado sigue en pausa.
    static func alGuardar(abierto: Calendario?, actual: Calendario, guardado: Guardado?,
                          calculado: Date) -> (proximo: Date, activo: Bool) {
        if let guardado, abierto == actual { return (guardado.proximo, guardado.activo) }
        return (calculado, !(guardado?.pausado ?? false))
    }
}


// MARK: - Lo que se pregunta (asistente y formulario, YAL-393)

extension PrestamoBancoLogic {
    /// La TEA más alta que se acepta (1000 %): una cifra mayor es un error al escribir, no un préstamo.
    static let teaMaxima = 10.0

    /// La TEA como fracción a partir del porcentaje escrito (18.5 → 0.185), o `nil` si no vale. «Sin intereses» es 0.
    static func tea(porcentaje: Double?, sinIntereses: Bool) -> Double? {
        if sinIntereses { return 0 }
        guard let porcentaje, porcentaje.isFinite, porcentaje > 0 else { return nil }
        let fraccion = porcentaje / 100
        return fraccion <= teaMaxima ? fraccion : nil
    }

    /// El día `dia` en el mes de `fecha` (un 31 en un mes de 30 cae el 30). Lo que cambia la primera cuota al elegir el
    /// día de pago: el mes se queda.
    static func conDiaDePago(_ dia: Int, enElMesDe fecha: Date, calendar: Calendar) -> Date {
        guard let inicio = calendar.dateInterval(of: .month, for: fecha)?.start else {
            return calendar.startOfDay(for: fecha)
        }
        let dias = calendar.range(of: .day, in: .month, for: inicio)?.count ?? 28
        let elegido = min(max(dia, 1), dias)
        return calendar.date(byAdding: .day, value: elegido - 1, to: inicio) ?? inicio
    }

    /// La primera cuota que se propone a un préstamo nuevo: dentro de un mes, el mismo día (la cuenta habitual tras el
    /// desembolso).
    static func primeraCuotaPropuesta(hoy: Date, calendar: Calendar) -> Date {
        let inicio = calendar.startOfDay(for: hoy)
        return calendar.date(byAdding: .month, value: 1, to: inicio) ?? inicio
    }

    /// La primera cuota ya pasó: solo entonces se pregunta cuántas van pagadas.
    static func primeraEsPasada(_ primera: Date, hoy: Date, calendar: Calendar) -> Bool {
        calendar.startOfDay(for: primera) < calendar.startOfDay(for: hoy)
    }

    /// Las cuotas que vencieron antes de hoy: lo que se propone en «¿Cuántas llevas pagadas?». Como mucho n − 1, como el
    /// formulario: con todas pagadas no queda nada que planificar.
    static func pagadasPorFecha(primera: Date, cuotas: Int, hoy: Date, calendar: Calendar) -> Int {
        guard cuotas > 1 else { return 0 }
        let inicioDeHoy = calendar.startOfDay(for: hoy)
        var vencidas = 0
        while vencidas < cuotas - 1,
              CuotasCalculo.fecha(cuota: vencidas + 1, primera: primera, calendar: calendar) < inicioDeHoy {
            vencidas += 1
        }
        return vencidas
    }

    /// Las pagadas que se guardan: ninguna si la primera cuota aún no llega (la pregunta ni se hace); si no, entre 0 y
    /// n − 1.
    static func pagadasAGuardar(_ pagadas: Int, primera: Date, cuotas: Int, hoy: Date, calendar: Calendar) -> Int {
        guard primeraEsPasada(primera, hoy: hoy, calendar: calendar) else { return 0 }
        return min(max(pagadas, 0), max(cuotas - 1, 0))
    }
}
