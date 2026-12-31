//
//  CompraEnCuotasLogic.swift
//  Yala
//
//  Una compra en cuotas con tarjeta de crédito (Cuotas 2.4, lote P04). Es un gasto normal de la tarjeta que además dice en
//  cuántas cuotas se paga (`TransactionItem.installmentCount`): la compra cuenta ENTERA el día de la compra, en el gasto
//  y en el presupuesto (decisión `gasto_cuotas: A` de Jürgen, 10-dic-2026), y en la tarjeta es UNA compra que ocupa la
//  línea. Lo único que reparten las cuotas es lo que la tarjeta FACTURA cada mes: la cuota k se paga en el pago de la
//  tarjeta del mes `primer pago + k − 1`. No crean pagos planificados.
//
//  Adelantar cuotas (card YAL-598, 18-dic-2026): adelantar N cuotas paga las ÚLTIMAS N cuotas que faltan, como un
//  prepago con reducción del plazo. Las que quedan conservan su fecha y su monto y el plan termina N meses antes. Lo
//  adelantado se paga en capital (su interés se ahorra) y la tarjeta lo cuenta como facturado desde que se adelanta:
//  deja de estar «por facturar». `TransactionItem.installmentPrepaidCount` guarda cuántas se adelantaron, acumulado.
//
//  Pura: recibe los datos, no lee SwiftData ni la hora.
//

import Foundation

nonisolated enum CompraEnCuotasLogic {

    // MARK: - Topes del formulario, los mismos que en la web (PAGO-75; `webapp/src/worker/escrituraCuotas.ts` y `topes.ts`)

    static let descripcionMaxima = 500
    /// 1000 %: una cifra mayor es un error al escribir. La misma que en un préstamo del banco.
    static let teaMaxima = 10.0
    private static let diasHaciaAtras = 3650

    /// De hace diez años hasta ahora. Una fecha ya guardada más antigua no se mueve: el rango la incluye.
    static func fechasDeCompra(hasta ahora: Date, elegida: Date, calendar: Calendar) -> ClosedRange<Date> {
        let hoy = calendar.startOfDay(for: ahora)
        let primera = calendar.date(byAdding: .day, value: -diasHaciaAtras, to: hoy) ?? hoy
        return min(primera, elegida, ahora)...ahora
    }

    /// Las condiciones de una compra en cuotas.
    struct Terminos: Equatable, Sendable {
        /// Lo que costó la compra (positivo), en la moneda de la línea de la tarjeta.
        let monto: Double
        let cuotas: Int
        /// TEA como fracción. 0 = sin intereses.
        let tea: Double
        /// Fecha de pago de la tarjeta en que se paga la primera cuota.
        let primerPago: Date
        /// Cuántas de las ÚLTIMAS cuotas se adelantaron (0…cuotas). Editar el plazo puede dejar guardado un número mayor
        /// que las cuotas: aquí se acota.
        let cuotasAdelantadas: Int

        init(monto: Double, cuotas: Int, tea: Double, primerPago: Date, cuotasAdelantadas: Int = 0) {
            self.monto = abs(monto)
            self.cuotas = cuotas
            self.tea = max(0, tea.isFinite ? tea : 0)
            self.primerPago = primerPago
            self.cuotasAdelantadas = min(max(0, cuotasAdelantadas), max(0, cuotas))
        }

        var plan: CuotasCalculo.Plan? { CuotasCalculo.plan(monto: monto, tea: tea, cuotas: cuotas) }

        /// Las cuotas que se pagan en su mes (las que no se adelantaron): la última es `ultimaCuota`.
        var ultimaCuota: Int { cuotas - cuotasAdelantadas }

        /// Si la cuota `numero` se adelantó.
        func esAdelantada(_ numero: Int) -> Bool { numero > ultimaCuota && numero <= cuotas }
    }

    /// Las condiciones guardadas en un gasto, o `nil` si no es una compra en cuotas válida.
    static func terminos(amount: Double, installmentCount: Int?, annualRate: Double?, firstDueDate: Date?,
                         prepaidCount: Int? = nil) -> Terminos? {
        guard let count = installmentCount, CuotasCalculo.cuotasRange.contains(count), let first = firstDueDate,
              amount < 0, amount.isFinite
        else { return nil }
        return Terminos(monto: amount, cuotas: count, tea: annualRate ?? 0, primerPago: first,
                        cuotasAdelantadas: prepaidCount ?? 0)
    }

    // MARK: - Cuándo se paga la primera cuota

    /// La fecha de pago de la tarjeta en que cae la primera cuota de una compra hecha en `fechaCompra`: el pago del corte
    /// que cierra después de la compra (una compra del mismo día de corte entra en ese corte). Sin día de corte, el
    /// primer día de pago a partir del día siguiente a la compra; sin días, el mismo día del mes siguiente.
    static func primerPagoPorDefecto(fechaCompra: Date, statementDay: Int?, paymentDay: Int?, calendar: Calendar) -> Date {
        let compra = calendar.startOfDay(for: fechaCompra)
        if let cycle = cicloDeLaCompra(compra, statementDay: statementDay, paymentDay: paymentDay, calendar: calendar) {
            return cycle.paymentDate
        }
        if let paymentDay = CreditCardStatementLogic.validDay(paymentDay) {
            let day = calendar.component(.day, from: compra)
            let monthOffset = paymentDay > day ? 0 : 1
            let parts = calendar.dateComponents([.year, .month], from: compra)
            if let monthStart = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: 1)),
               let month = calendar.date(byAdding: .month, value: monthOffset, to: monthStart),
               let date = calendar.date(bySetting: .day, value: paymentDay, of: month) {
                return calendar.startOfDay(for: date)
            }
        }
        return calendar.date(byAdding: .month, value: 1, to: compra) ?? compra
    }

    /// La primera cuota de una compra que se pasa a cuotas HOY (el gasto ya estaba guardado): si el corte de la compra ya
    /// cerró, el banco factura las cuotas desde el corte siguiente («Desde el corte siguiente factura cuotas»).
    static func primerPagoAlPasarACuotas(fechaCompra: Date, hoy: Date, statementDay: Int?, paymentDay: Int?,
                                         calendar: Calendar) -> Date {
        let desdeCompra = primerPagoPorDefecto(fechaCompra: fechaCompra, statementDay: statementDay,
                                               paymentDay: paymentDay, calendar: calendar)
        let desdeHoy = primerPagoPorDefecto(fechaCompra: hoy, statementDay: statementDay,
                                            paymentDay: paymentDay, calendar: calendar)
        return max(desdeCompra, desdeHoy)
    }

    /// El corte en que entra una compra hecha en `compra` (el que cierra después de ella; una compra del mismo día de
    /// corte entra en ese corte), o `nil` si la tarjeta no tiene día de corte y de pago válidos.
    private static func cicloDeLaCompra(_ compra: Date, statementDay: Int?, paymentDay: Int?,
                                        calendar: Calendar) -> CreditCardStatementLogic.Cycle? {
        guard let statementDay = CreditCardStatementLogic.validDay(statementDay),
              let paymentDay = CreditCardStatementLogic.validDay(paymentDay),
              let cycle = CreditCardStatementLogic.cycle(statementDay: statementDay, paymentDay: paymentDay,
                                                         now: compra, calendar: calendar)
        else { return nil }
        if compra < cycle.statementClosesAt { return cycle }
        return CreditCardStatementLogic.nextCycle(after: cycle, statementDay: statementDay, paymentDay: paymentDay,
                                                  calendar: calendar)
    }

    // MARK: - Qué dice la primera cuota (decisión 4A de Jürgen, 11-dic-2026)

    /// La primera cuota y la frase que la explica debajo del selector: en qué corte entra la compra y qué día se paga.
    struct PrimeraCuota: Equatable, Sendable {
        /// Fecha de pago de la primera cuota, con los meses de gracia ya sumados.
        let pago: Date
        let frase: Frase
    }

    enum Frase: Equatable, Sendable {
        /// «Entra en tu corte del 10 ene · la pagas el 5 feb.» Con gracia: «… · con 1 mes de gracia, la pagas el 5 mar.»
        case corte(corte: Date, pago: Date, mesesDeGracia: Int)
        /// Se pasó a cuotas después de que cerrara el corte de la compra: el banco factura desde el corte siguiente.
        /// «La compra del 5 dic entró en tu corte del 10 dic, que ya cerró. Las cuotas empiezan en tu corte del 10 ene ·
        /// la pagas el 5 feb.»
        case corteYaCerrado(compra: Date, corteDeLaCompra: Date, corte: Date, pago: Date)
        /// «Ya iba en cuotas en el banco» y la primera cuota ya se pagó: «Entró en tu corte del 20 oct · la primera
        /// cuota se pagó el 5 nov.» Sin día de corte, `corte` es `nil`: «La primera cuota se pagó el 5 nov.» `pago`
        /// lleva la gracia sumada.
        case yaCorre(corte: Date?, pago: Date)
        /// Solo día de pago: el primer día de pago a partir del día siguiente a la compra (o a hoy, si se pasó a cuotas
        /// después de un día de pago). `pago` lleva la gracia sumada.
        case soloPago(pago: Date, desdeHoy: Bool, mesesDeGracia: Int)
        /// Sin días: un mes desde la compra (o desde hoy). `cuenta` es esa fecha; `pago`, con la gracia sumada.
        case sinFechas(cuenta: Date, desdeHoy: Bool, pago: Date, mesesDeGracia: Int)

        /// La tarjeta no tiene fechas: se ofrece ponerlas.
        var ofrecePonerFechas: Bool {
            if case .sinFechas = self { return true }
            return false
        }
    }

    /// La primera cuota de una compra y su frase. `hoy` es `nil` en una compra nueva (la primera cuota sale de la fecha
    /// de la compra, `primerPagoPorDefecto`); con un gasto ya guardado que se pasa a cuotas o se edita, es el día de hoy
    /// (`primerPagoAlPasarACuotas`). Es el cálculo de siempre: la frase solo lo nombra.
    static func primeraCuota(fechaCompra: Date, hoy: Date?, statementDay: Int?, paymentDay: Int?, mesesDeGracia: Int,
                             calendar: Calendar) -> PrimeraCuota {
        let compra = calendar.startOfDay(for: fechaCompra)
        let gracia = max(0, mesesDeGracia)
        let desdeCompra = primerPagoPorDefecto(fechaCompra: compra, statementDay: statementDay,
                                               paymentDay: paymentDay, calendar: calendar)
        var base = desdeCompra
        var desdeHoy = false
        if let hoy {
            base = primerPagoAlPasarACuotas(fechaCompra: compra, hoy: hoy, statementDay: statementDay,
                                            paymentDay: paymentDay, calendar: calendar)
            desdeHoy = base > desdeCompra
        }
        let pago = calendar.date(byAdding: .month, value: gracia, to: base) ?? base

        if let cicloCompra = cicloDeLaCompra(compra, statementDay: statementDay, paymentDay: paymentDay,
                                             calendar: calendar) {
            var corte = cicloCompra.statementDate
            if desdeHoy, let hoy,
               let cicloHoy = cicloDeLaCompra(calendar.startOfDay(for: hoy), statementDay: statementDay,
                                              paymentDay: paymentDay, calendar: calendar) {
                corte = cicloHoy.statementDate
            }
            if desdeHoy && gracia == 0 {
                return PrimeraCuota(pago: pago, frase: .corteYaCerrado(
                    compra: compra, corteDeLaCompra: cicloCompra.statementDate, corte: corte, pago: pago))
            }
            return PrimeraCuota(pago: pago, frase: .corte(corte: corte, pago: pago, mesesDeGracia: gracia))
        }
        if CreditCardStatementLogic.validDay(paymentDay) != nil {
            return PrimeraCuota(pago: pago, frase: .soloPago(pago: pago, desdeHoy: desdeHoy, mesesDeGracia: gracia))
        }
        return PrimeraCuota(pago: pago, frase: .sinFechas(cuenta: base, desdeHoy: desdeHoy, pago: pago,
                                                          mesesDeGracia: gracia))
    }

    // MARK: - Una compra de un corte que ya cerró (pregunta C, opción B de Jürgen, 11-dic-2026)

    /// Desde cuándo cuenta la primera cuota de un gasto ya guardado que se pasa a cuotas cuando el corte de la compra ya
    /// cerró: «Ya iba en cuotas en el banco» (desde la compra, `primerPagoPorDefecto`) o «La paso ahora» (desde hoy,
    /// `primerPagoAlPasarACuotas`). Lo registrado antes de Cuotas 2.4 suele ser lo primero: el banco ya cobra las cuotas
    /// desde el corte de la compra, y contarlas desde hoy deja fuera las que ya corrieron.
    enum BaseDeLaPrimeraCuota: Equatable, Sendable {
        case yaIbaEnCuotas
        case laPasoAhora
    }

    /// Si pasar a cuotas hoy cambia la primera cuota respecto a la de la compra: el corte de la compra ya cerró (o, sin
    /// corte, su día de pago ya pasó). Solo entonces hay algo que preguntar. Sin día de pago no hay banco que copiar
    /// («un mes desde la compra» es una cuenta de Yala, no del banco): no se pregunta.
    static func corteDeLaCompraYaCerro(fechaCompra: Date, hoy: Date, statementDay: Int?, paymentDay: Int?,
                                       calendar: Calendar) -> Bool {
        guard CreditCardStatementLogic.validDay(paymentDay) != nil else { return false }
        let desdeCompra = primerPagoPorDefecto(fechaCompra: fechaCompra, statementDay: statementDay,
                                               paymentDay: paymentDay, calendar: calendar)
        let desdeHoy = primerPagoAlPasarACuotas(fechaCompra: fechaCompra, hoy: hoy, statementDay: statementDay,
                                                paymentDay: paymentDay, calendar: calendar)
        return desdeHoy > desdeCompra
    }

    /// La primera cuota sobre la base elegida, con los meses de gracia sumados. «Ya iba en cuotas» es el cálculo de una
    /// compra nueva (desde la compra); «La paso ahora», el de siempre al pasar a cuotas (también desde hoy). Si la
    /// primera cuota ya se pagó, la frase lo dice en pasado.
    static func primeraCuota(fechaCompra: Date, hoy: Date, base: BaseDeLaPrimeraCuota, statementDay: Int?,
                             paymentDay: Int?, mesesDeGracia: Int, calendar: Calendar) -> PrimeraCuota {
        switch base {
        case .laPasoAhora:
            return primeraCuota(fechaCompra: fechaCompra, hoy: hoy, statementDay: statementDay, paymentDay: paymentDay,
                                mesesDeGracia: mesesDeGracia, calendar: calendar)
        case .yaIbaEnCuotas:
            let p = primeraCuota(fechaCompra: fechaCompra, hoy: nil, statementDay: statementDay,
                                 paymentDay: paymentDay, mesesDeGracia: mesesDeGracia, calendar: calendar)
            guard p.pago < calendar.startOfDay(for: hoy) else { return p }
            switch p.frase {
            case .corte(let corte, let pago, _):
                return PrimeraCuota(pago: p.pago, frase: .yaCorre(corte: corte, pago: pago))
            case .soloPago(let pago, _, _):
                return PrimeraCuota(pago: p.pago, frase: .yaCorre(corte: nil, pago: pago))
            default:
                return p
            }
        }
    }

    /// Cuántas cuotas ya corrieron a `hoy`: las que tienen su día de pago hoy o antes (0…n). La laptop del 25 de
    /// septiembre (primera cuota el 5 de noviembre) va el 11 de diciembre por la 2 de 12.
    static func cuotasQueYaCorrieron(primerPago: Date, cuotas: Int, hoy: Date, calendar: Calendar) -> Int {
        guard cuotas > 0 else { return 0 }
        let today = calendar.startOfDay(for: hoy)
        var n = 0
        for k in 1...cuotas where CuotasCalculo.fecha(cuota: k, primera: primerPago, calendar: calendar) <= today {
            n = k
        }
        return n
    }

    /// La base y los meses de gracia de unas cuotas YA GUARDADAS, para que «Editar cuotas» y el chip del registro las
    /// carguen tal cual y guardar sin tocar la primera cuota no la mueva. Si la primera cuota guardada es anterior a la
    /// que tocaría pasándola hoy, iba en cuotas desde la compra; si no, se lee sobre la de hoy. Vale también sin días de
    /// corte ni de pago (card YAL-389): ahí el corte nunca «cierra» y antes la gracia salía con 0 y movía la primera
    /// cuota a un mes desde hoy. Los meses de gracia pueden pasar de 3 (una compra de hace un año): el selector los ofrece.
    static func baseGuardada(primerPago: Date, fechaCompra: Date, hoy: Date, statementDay: Int?, paymentDay: Int?,
                             calendar: Calendar) -> (base: BaseDeLaPrimeraCuota, mesesDeGracia: Int) {
        let desdeHoy = primerPagoAlPasarACuotas(fechaCompra: fechaCompra, hoy: hoy, statementDay: statementDay,
                                                paymentDay: paymentDay, calendar: calendar)
        let mesesDesdeHoy = CuotasCalculo.meses(desde: desdeHoy, hasta: primerPago, calendar: calendar)
        let desdeCompra = primerPagoPorDefecto(fechaCompra: fechaCompra, statementDay: statementDay,
                                               paymentDay: paymentDay, calendar: calendar)
        if mesesDesdeHoy < 0 {
            return (.yaIbaEnCuotas, max(0, CuotasCalculo.meses(desde: desdeCompra, hasta: primerPago,
                                                                calendar: calendar)))
        }
        // Sin día de pago, la base de hoy cae en el día de hoy y no en el de la compra: una primera cuota guardada desde
        // la compra en el mes de hoy + 1 (o después) solo se reproduce al día desde la compra.
        func graciaExacta(desde base: Date) -> Int? {
            let gracia = CuotasCalculo.meses(desde: base, hasta: primerPago, calendar: calendar)
            guard gracia >= 0, let fecha = calendar.date(byAdding: .month, value: gracia, to: base),
                  calendar.isDate(fecha, inSameDayAs: primerPago) else { return nil }
            return gracia
        }
        if graciaExacta(desde: desdeHoy) == nil, let gracia = graciaExacta(desde: desdeCompra) {
            return (.yaIbaEnCuotas, gracia)
        }
        return (.laPasoAhora, max(0, mesesDesdeHoy))
    }

    // MARK: - Qué cuota toca

    /// El número de la cuota que se paga en el pago de la tarjeta del mes de `fechaPago` (1…n), o `nil` si ese mes no
    /// lleva cuota de esta compra. Una cuota adelantada ya no cae en su mes.
    static func numeroDeCuota(_ t: Terminos, enPagoDe fechaPago: Date, calendar: Calendar) -> Int? {
        let k = CuotasCalculo.meses(desde: t.primerPago, hasta: fechaPago, calendar: calendar) + 1
        return t.ultimaCuota > 0 && (1...t.ultimaCuota).contains(k) ? k : nil
    }

    /// Cuántas cuotas que se pagan en su mes se facturan hasta el pago del mes de `fechaPago`, incluido.
    private static func normalesFacturadas(_ t: Terminos, hastaPagoDe fechaPago: Date, calendar: Calendar) -> Int {
        let k = CuotasCalculo.meses(desde: t.primerPago, hasta: fechaPago, calendar: calendar) + 1
        return min(max(k, 0), t.ultimaCuota)
    }

    /// Cuántas cuotas se facturan hasta el pago del mes de `fechaPago`, incluido (0…n). Las adelantadas cuentan siempre.
    static func cuotasFacturadas(_ t: Terminos, hastaPagoDe fechaPago: Date, calendar: Calendar) -> Int {
        normalesFacturadas(t, hastaPagoDe: fechaPago, calendar: calendar) + t.cuotasAdelantadas
    }

    /// El capital de las cuotas facturadas hasta ese pago: lo que la tarjeta ya cobra de esta compra. Lleva el capital de
    /// las cuotas adelantadas, que se facturan al adelantarlas.
    static func capitalFacturado(_ t: Terminos, hastaPagoDe fechaPago: Date, calendar: Calendar) -> Double {
        let n = normalesFacturadas(t, hastaPagoDe: fechaPago, calendar: calendar)
        guard n + t.cuotasAdelantadas > 0, let plan = t.plan else { return 0 }
        if n + t.cuotasAdelantadas == t.cuotas { return t.monto }
        let normales = plan.filas.prefix(n).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.capital) }
        return (normales + centavosAdelantados(t, plan: plan)).asMoney
    }

    /// Lo que aún no factura la tarjeta de esta compra después del pago del mes de `fechaPago`.
    static func capitalPorFacturar(_ t: Terminos, despuesDelPagoDe fechaPago: Date, calendar: Calendar) -> Double {
        max(0, (CuotasCalculo.cents(t.monto)
                - CuotasCalculo.cents(capitalFacturado(t, hastaPagoDe: fechaPago, calendar: calendar))).asMoney)
    }

    // MARK: - Adelantar cuotas

    /// Cuántas cuotas quedan por adelantar a `referencia`: las que se pagan en su mes y vienen después del pago del mes
    /// de `referencia` (la del pago abierto ya está facturada o por facturarse y no se adelanta). 0…n.
    static func pendientes(_ t: Terminos, referencia: Date, calendar: Calendar) -> Int {
        max(0, t.ultimaCuota - normalesFacturadas(t, hastaPagoDe: referencia, calendar: calendar))
    }

    /// Lo que deja de repartirse al quitar las cuotas (PAGO-74): las que el calendario del detalle marca «Este mes» o
    /// «Por venir», con lo que suman (interés incluido). Ni las pagadas ni las adelantadas. `nil` si no queda ninguna.
    static func quedanAlQuitar(_ t: Terminos, hoy: Date, calendar: Calendar) -> (cuotas: Int, monto: Double)? {
        guard let plan = t.plan else { return nil }
        let esteMes = numeroDeCuota(t, enPagoDe: hoy, calendar: calendar)
        let inicioDeHoy = calendar.startOfDay(for: hoy)
        let quedan = plan.filas.filter { fila in
            guard !t.esAdelantada(fila.numero) else { return false }
            return fila.numero == esteMes
                || CuotasCalculo.fecha(cuota: fila.numero, primera: t.primerPago, calendar: calendar) >= inicioDeHoy
        }
        guard !quedan.isEmpty else { return nil }
        return (quedan.count, quedan.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.cuota) }.asMoney)
    }

    /// El capital de las cuotas ya adelantadas: lo que se pagó por adelantado.
    static func montoAdelantado(_ t: Terminos) -> Double {
        guard t.cuotasAdelantadas > 0, let plan = t.plan else { return 0 }
        if t.cuotasAdelantadas == t.cuotas { return t.monto }
        return centavosAdelantados(t, plan: plan).asMoney
    }

    private static func centavosAdelantados(_ t: Terminos, plan: CuotasCalculo.Plan) -> Int64 {
        plan.filas.suffix(t.cuotasAdelantadas).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.capital) }
    }

    /// Lo que pasaría al adelantar `n` cuotas más: lo que se paga ahora (capital), el interés que se ahorra, las cuotas
    /// que quedarían en su mes y la fecha de la nueva última cuota (`nil` si no quedaría ninguna por pagar).
    struct Adelanto: Equatable, Sendable {
        let cuotas: Int
        let pagasAhora: Double
        let interesAhorrado: Double
        let quedan: Int
        let nuevaUltima: Date?
        let terminosDespues: Terminos
    }

    /// La simulación de adelantar `n` cuotas a `referencia`, o `nil` si `n` no está en `1…pendientes`.
    static func adelanto(_ t: Terminos, cuotas n: Int, referencia: Date, calendar: Calendar) -> Adelanto? {
        let quedanAntes = pendientes(t, referencia: referencia, calendar: calendar)
        guard n >= 1, n <= quedanAntes, let plan = t.plan else { return nil }
        let filas = plan.filas.dropFirst(t.ultimaCuota - n).prefix(n)
        let capital = filas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.capital) }
        let interes = filas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.interes) }
        let despues = Terminos(monto: t.monto, cuotas: t.cuotas, tea: t.tea, primerPago: t.primerPago,
                               cuotasAdelantadas: t.cuotasAdelantadas + n)
        let nuevaUltima: Date? = despues.ultimaCuota > 0
            ? CuotasCalculo.fecha(cuota: despues.ultimaCuota, primera: t.primerPago, calendar: calendar) : nil
        return Adelanto(cuotas: n, pagasAhora: capital.asMoney, interesAhorrado: interes.asMoney,
                        quedan: quedanAntes - n, nuevaUltima: nuevaUltima, terminosDespues: despues)
    }

    // MARK: - Lo que se ve en Cuotas

    enum Estado: Equatable, Sendable {
        /// La primera cuota aún no llega («Empieza en mar»).
        case porEmpezar(primerPago: Date)
        /// La cuota `numero` es la de este mes (o la próxima, si la de este mes ya pasó).
        case enCurso(numero: Int, fechaPago: Date, cuota: Double, quedan: Double)
        /// Todas las cuotas ya se pagaron (o se adelantaron).
        case terminada
    }

    /// Dónde va una compra a `hoy`: la cuota del pago de este mes; si el pago de este mes ya pasó, la del siguiente. Las
    /// cuotas adelantadas no cuentan: el plan termina en `ultimaCuota`.
    static func estado(_ t: Terminos, hoy: Date, calendar: Calendar) -> Estado {
        guard let plan = t.plan else { return .terminada }
        let today = calendar.startOfDay(for: hoy)
        let normales = plan.filas.prefix(t.ultimaCuota)
        for fila in normales {
            let fecha = CuotasCalculo.fecha(cuota: fila.numero, primera: t.primerPago, calendar: calendar)
            let mismoMes = calendar.isDate(fecha, equalTo: today, toGranularity: .month)
            if fecha >= today || mismoMes {
                if fila.numero == 1 && fecha > today && !mismoMes { return .porEmpezar(primerPago: fecha) }
                let quedan = normales.dropFirst(fila.numero).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.cuota) }
                return .enCurso(numero: fila.numero, fechaPago: fecha, cuota: fila.cuota, quedan: quedan.asMoney)
            }
        }
        return .terminada
    }

    /// La cuota (capital + interés) que la compra suma al pago de la tarjeta del mes de `fechaPago`, o 0.
    static func cuotaEnPago(_ t: Terminos, deFecha fechaPago: Date, calendar: Calendar) -> Double {
        guard let k = numeroDeCuota(t, enPagoDe: fechaPago, calendar: calendar), let plan = t.plan else { return 0 }
        return plan.filas[k - 1].cuota
    }

    /// Lo que falta pagar de la compra, sin contar la cuota del mes de `fechaPago` ni las anteriores ni las adelantadas.
    static func faltaDespues(_ t: Terminos, delPagoDe fechaPago: Date, calendar: Calendar) -> Double {
        guard let plan = t.plan else { return 0 }
        let n = normalesFacturadas(t, hastaPagoDe: fechaPago, calendar: calendar)
        return plan.filas.prefix(t.ultimaCuota).dropFirst(n)
            .reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.cuota) }.asMoney
    }
}

private extension Int64 {
    nonisolated var asMoney: Double { Double(self) / 100 }
}
