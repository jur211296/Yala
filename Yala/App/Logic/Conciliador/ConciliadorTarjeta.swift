//
//  ConciliadorTarjeta.swift
//  Yala
//
//  El conciliador en tarjetas de crédito (card YAL-565, pedido de Jürgen del 17-dic-2026). Lógica pura, sin SwiftData:
//  lo prueba `YalaTests/ConciliadorTarjeta/`. Tres piezas alrededor del motor de siempre (`ConciliadorMotor`), que sigue
//  trabajando con un `DateInterval` y una moneda sin saber de tarjetas:
//
//  1. El período: en una tarjeta con día de corte se concilia el CICLO (del día siguiente al corte anterior hasta el día
//     de corte, a las 23:59:59), no el mes. El ciclo lo da `CreditCardStatementLogic`: aquí no se recalcula. Sin día de
//     corte, el mes calendario de `ConciliadorLogica`.
//  2. Las dos monedas: una tarjeta bimoneda es una principal y sus líneas (`AccountLineLogic`). El estado de cuenta se
//     sube una vez y sus filas se reparten por moneda: cada línea se compara aparte, con sus registros y su saldo.
//  3. Las cuotas: el banco lista cada mes «CUOTA 02/06» de una compra que Yala guardó UNA vez, entera, el día de la
//     compra (`CompraEnCuotasLogic`). Aquí se reconoce ese texto; el emparejamiento lo hace el motor.
//  4. La tabla aparte de compras en cuotas de algunos bancos (YAL-715): cada fila llega con sus campos (`CuotaDelBanco`), sin
//     repetir la que el banco ya listó entre los movimientos, y de una cuota sin compra en Yala sale la compra completa que se
//     propone (`CompraPropuesta`).
//

import Foundation

enum ConciliadorTarjeta {

    // MARK: - El período

    /// El ciclo que cierra en el corte de `ciclo`: desde el inicio del día siguiente al corte anterior hasta un segundo
    /// antes de `statementClosesAt`. Cierra un segundo antes porque `DateInterval` es cerrado en los dos extremos: un
    /// movimiento del día siguiente al corte a medianoche contaría en los dos ciclos (regla de fechas de `CLAUDE.md`).
    static func intervalo(de ciclo: CreditCardStatementLogic.Cycle, statementDay: Int,
                          calendar: Calendar) -> DateInterval? {
        guard let anterior = CreditCardStatementLogic.previousCycle(
            before: ciclo, statementDay: statementDay, paymentDay: statementDay, calendar: calendar),
              let fin = calendar.date(byAdding: .second, value: -1, to: ciclo.statementClosesAt)
        else { return nil }
        return DateInterval(start: anterior.statementClosesAt, end: fin)
    }

    /// El ciclo que contiene `fecha`: el del primer corte que cae ese día o después.
    static func ciclo(que fecha: Date, statementDay: Int, paymentDay: Int,
                      calendar: Calendar) -> CreditCardStatementLogic.Cycle? {
        let pago = diaDePago(paymentDay)
        guard let vigente = CreditCardStatementLogic.cycle(statementDay: statementDay, paymentDay: pago, now: fecha,
                                                           calendar: calendar)
        else { return nil }
        // `cycle(now:)` da el del ÚLTIMO corte (el de hoy incluido): si hoy no es el día de corte, la fecha ya está en
        // el ciclo siguiente.
        if calendar.isDate(vigente.statementDate, inSameDayAs: fecha) { return vigente }
        return CreditCardStatementLogic.nextCycle(after: vigente, statementDay: statementDay, paymentDay: pago,
                                                  calendar: calendar)
    }

    /// El intervalo del período que contiene `fecha`: el ciclo si hay día de corte, el mes si no.
    static func periodo(que fecha: Date, statementDay: Int?, paymentDay: Int = 1,
                        calendar: Calendar = .current) -> DateInterval {
        guard let dia = CreditCardStatementLogic.validDay(statementDay),
              let ciclo = ciclo(que: fecha, statementDay: dia, paymentDay: paymentDay, calendar: calendar),
              let intervalo = intervalo(de: ciclo, statementDay: dia, calendar: calendar)
        else { return ConciliadorLogica.mes(de: fecha, calendar: calendar) }
        return intervalo
    }

    /// El período que se ofrece: el último cerrado. Con día de corte, el ciclo cuyo corte ya terminó (si hoy es día de
    /// corte, el ciclo de hoy aún no cerró y se ofrece el anterior); sin él, el mes pasado.
    static func periodoPorDefecto(statementDay: Int?, paymentDay: Int = 1, ahora: Date = .now,
                                  calendar: Calendar = .current) -> DateInterval {
        guard let dia = CreditCardStatementLogic.validDay(statementDay) else {
            return ConciliadorLogica.mesPorDefecto(ahora: ahora, calendar: calendar)
        }
        let enCurso = periodo(que: ahora, statementDay: dia, paymentDay: paymentDay, calendar: calendar)
        return periodo(que: enCurso.start.addingTimeInterval(-1), statementDay: dia, paymentDay: paymentDay,
                       calendar: calendar)
    }

    /// Los períodos que se pueden elegir: el que va en curso y los doce últimos cerrados, del más reciente al más viejo.
    /// Sin día de corte, los meses de `ConciliadorLogica.mesesElegibles`.
    static func periodosElegibles(statementDay: Int?, paymentDay: Int = 1, ahora: Date = .now,
                                  calendar: Calendar = .current) -> [DateInterval] {
        guard let dia = CreditCardStatementLogic.validDay(statementDay) else {
            return ConciliadorLogica.mesesElegibles(ahora: ahora, calendar: calendar)
        }
        var periodos = [periodo(que: ahora, statementDay: dia, paymentDay: paymentDay, calendar: calendar)]
        while periodos.count < 13, let ultimo = periodos.last {
            periodos.append(periodo(que: ultimo.start.addingTimeInterval(-1), statementDay: dia,
                                    paymentDay: paymentDay, calendar: calendar))
        }
        return periodos
    }

    /// La fecha del ajuste de saldo: el último día del período a mediodía, que en un ciclo es el día de corte.
    static func fechaDelAjuste(_ periodo: DateInterval, calendar: Calendar = .current) -> Date {
        ConciliadorLogica.fechaDelAjuste(periodo, calendar: calendar)
    }

    /// La fecha de pago del ciclo que cierra al final de `periodo`, o `nil` sin día de corte. Dice qué cuota de cada
    /// compra trae ese estado de cuenta (`CompraEnCuotasLogic.numeroDeCuota`).
    static func pagoDelPeriodo(_ periodo: DateInterval, statementDay: Int?, paymentDay: Int,
                               calendar: Calendar = .current) -> Date? {
        guard let dia = CreditCardStatementLogic.validDay(statementDay) else { return nil }
        return CreditCardStatementLogic.cycle(statementDay: dia, paymentDay: diaDePago(paymentDay), now: periodo.end,
                                              calendar: calendar)?.paymentDate
    }

    /// Un día de pago fuera de 1…28 (dato viejo) se lee como el día 1: el intervalo del ciclo no depende de él.
    private static func diaDePago(_ dia: Int) -> Int {
        CreditCardStatementLogic.validDay(dia) ?? 1
    }

    // MARK: - Las dos monedas

    /// Una línea de la tarjeta: la principal o una línea en otra divisa (`AccountLineLogic`).
    struct Linea: Equatable, Hashable {
        let id: UUID
        let moneda: String
    }

    struct Reparto: Equatable {
        /// Las filas de cada línea, por su id.
        var porLinea: [UUID: [ConciliadorMotor.FilaBanco]] = [:]
        /// Las filas en una moneda que la tarjeta no tiene.
        var otraMoneda: [ConciliadorMotor.FilaBanco] = []
    }

    /// Reparte las filas leídas por moneda. `lineas` empieza por la principal: una fila sin moneda va a ella (es la del
    /// documento cuando no la dice). Una fila en una moneda que ninguna línea tiene queda en «otra moneda».
    static func repartir(_ filas: [ConciliadorMotor.FilaBanco], entre lineas: [Linea]) -> Reparto {
        var reparto = Reparto()
        guard let principal = lineas.first else {
            reparto.otraMoneda = filas
            return reparto
        }
        for linea in lineas { reparto.porLinea[linea.id] = [] }
        for fila in filas {
            let moneda = fila.moneda?.trimmingCharacters(in: .whitespaces).uppercased() ?? ""
            if moneda.isEmpty {
                reparto.porLinea[principal.id, default: []].append(fila)
            } else if let linea = lineas.first(where: { $0.moneda.uppercased() == moneda }) {
                reparto.porLinea[linea.id, default: []].append(fila)
            } else {
                reparto.otraMoneda.append(fila)
            }
        }
        return reparto
    }

    /// Lo que cada línea pone en el motor.
    struct EntradaLinea: Equatable {
        let linea: Linea
        let yala: [ConciliadorMotor.RegistroYala]
        let saldoInicial: Double
        /// Las compras en cuotas de esta línea anteriores al período (sus cuotas llegan en este estado de cuenta).
        var cuotasAnteriores: [ConciliadorMotor.RegistroYala] = []
        /// Los registros de los últimos días de antes del período, que el banco pudo asentar ya dentro.
        var previos: [ConciliadorMotor.RegistroYala] = []
        /// Lo de antes del período y si se proponen compras en cuotas (solo en tarjetas).
        var cuotas = ConciliadorMotor.ContextoDeCuotas()
    }

    struct ResultadoLinea: Equatable {
        let linea: Linea
        let resultado: ConciliadorMotor.Resultado
    }

    /// Concilia una subida contra todas las líneas: un resultado por línea, en el orden de `entradas` (la principal
    /// primero). Lo que está en una moneda que la tarjeta no tiene va al «otra moneda» de la principal.
    static func conciliar(
        banco: [ConciliadorMotor.FilaBanco],
        entradas: [EntradaLinea],
        periodo: DateInterval,
        pagoDelPeriodo: Date? = nil,
        calendar: Calendar = .current
    ) -> [ResultadoLinea] {
        let reparto = repartir(banco, entre: entradas.map(\.linea))
        return entradas.enumerated().map { indice, entrada in
            var resultado = ConciliadorMotor.conciliar(
                banco: reparto.porLinea[entrada.linea.id] ?? [], yala: entrada.yala, mes: periodo,
                monedaCuenta: entrada.linea.moneda, saldoInicial: entrada.saldoInicial,
                cuotasAnteriores: entrada.cuotasAnteriores, pagoDelPeriodo: pagoDelPeriodo, previos: entrada.previos,
                contexto: entrada.cuotas, calendar: calendar)
            if indice == 0 { resultado.otraMoneda += reparto.otraMoneda }
            return ResultadoLinea(linea: entrada.linea, resultado: resultado)
        }
    }

    // MARK: - El texto de una cuota

    /// Lo que dice el banco de una cuota: «CUOTA 02/06» es la 2 de 6. Sin números, solo que es una cuota.
    struct MarcaDeCuota: Equatable {
        let numero: Int?
        let de: Int?
    }

    /// Reconoce «CUOTA 02/06», «CUOTA 2 DE 6», «CUOTAS 2-6», «CTA 02/06», «CUO 2 OF 6» o «CUOTA» suelta. Exige la palabra:
    /// un «12/05» suelto puede ser una fecha.
    static func marcaDeCuota(_ texto: String) -> MarcaDeCuota? {
        let plano = texto.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es"))
            .uppercased()
        let palabra = #"\b(?:CUOTAS?|CUO|CTAS?)\.?"#
        let conNumeros = palabra + #"\s*(?:N[O°º]\.?)?\s*(\d{1,3})\s*(?:/|-|DE|OF)\s*(\d{1,3})\b"#
        if let encontrado = plano.range(of: conNumeros, options: .regularExpression) {
            let tramo = plano[encontrado].drop { !$0.isNumber }
            let numeros = tramo.split { !$0.isNumber }.compactMap { Int($0) }
            if numeros.count == 2, let k = numeros.first, let n = numeros.last,
               k >= 1, k <= n, CuotasCalculo.cuotasRange.contains(n) {
                return MarcaDeCuota(numero: k, de: n)
            }
        }
        // Sin números, solo «CUOTA» o «CUOTAS»: un «CTA» suelto es también «cuenta» («PAGO CTA CTE»).
        guard plano.range(of: #"\bCUOTAS?\b"#, options: .regularExpression) != nil else { return nil }
        return MarcaDeCuota(numero: nil, de: nil)
    }

    /// La marca de una fila: en el texto crudo del banco o en el nombre sugerido (la que trae números gana).
    static func marcaDeCuota(_ fila: ConciliadorMotor.FilaBanco) -> MarcaDeCuota? {
        if let cuota = fila.cuota { return MarcaDeCuota(numero: cuota.numero, de: cuota.de) }
        let crudo = marcaDeCuota(fila.crudo)
        if let crudo, crudo.numero != nil { return crudo }
        return marcaDeCuota(fila.nombre) ?? crudo
    }

    // MARK: - La tabla de compras en cuotas (YAL-715)

    /// Lo que el banco dice de una cuota en su tabla aparte. Lo que la tabla no trae es `nil`.
    struct CuotaDelBanco: Equatable {
        /// La cuota `numero` de `de`, o los dos `nil` si la tabla no lo dice o no tiene sentido.
        let numero: Int?
        let de: Int?
        var fechaCompra: Date?
        /// La compra entera.
        var montoOriginal: Double?
        var capital: Double?
        var interes: Double?
        /// Lo que se cobra este mes: capital más interés.
        let delMes: Double
    }

    /// Una fila de la tabla lista para comparar: con cuánto entra y si su interés va en otra fila del banco.
    struct CuotaLeida: Equatable {
        let origen: VisionInstallment
        let importe: Double
        /// Si el banco la lista también entre los movimientos.
        var enMovimientos = false
    }

    struct Union: Equatable {
        /// Las posiciones de los movimientos que son una fila de la tabla: no se comparan dos veces.
        var repetidos = Set<Int>()
        var cuotas: [CuotaLeida] = []
    }

    /// Junta la tabla de cuotas con los movimientos. El banco suele listar la misma cuota en los dos sitios: manda la tabla,
    /// que dice más. Si entre los movimientos va solo el capital, la cuota entra por el capital: el interés es otra fila.
    static func unir(_ cuotas: [VisionInstallment], con movimientos: [VisionTransaction]) -> Union {
        var union = Union()
        for cuota in cuotas {
            guard let delMes = cuota.importeDelMes else { continue }
            let libres = movimientos.indices.filter { !union.repetidos.contains($0) }
            let indice = libres.first { cuota.esLaMisma(que: movimientos[$0]) }
                ?? libres.first { cuota.esLaMismaConCargo(que: movimientos[$0]) }
            var importe = delMes
            if let indice {
                union.repetidos.insert(indice)
                importe = abs(movimientos[indice].amount ?? delMes)
            }
            union.cuotas.append(CuotaLeida(origen: cuota, importe: importe, enMovimientos: indice != nil))
        }
        return union
    }

    /// Los campos de la tabla con su fecha y sus números comprobados.
    static func cuotaDelBanco(_ cuota: VisionInstallment, fechaCompra: Date?) -> CuotaDelBanco? {
        guard let delMes = cuota.importeDelMes else { return nil }
        var numeros: (Int, Int)?
        if let k = cuota.current, let n = cuota.total, k >= 1, k <= n, CuotasCalculo.cuotasRange.contains(n) { numeros = (k, n) }
        func positivo(_ valor: Double?) -> Double? { valor.map(abs).flatMap { $0 > 0 && $0.isFinite ? $0 : nil } }
        return CuotaDelBanco(numero: numeros?.0, de: numeros?.1, fechaCompra: fechaCompra,
                             montoOriginal: positivo(cuota.originalAmount), capital: positivo(cuota.principal),
                             interes: positivo(cuota.interest), delMes: delMes)
    }

    /// El día con el que entran las filas de la tabla, que no traen el del cobro: el último del período, o el último del
    /// documento si ninguno de sus movimientos es de este período (es el estado de cuenta de otro mes).
    static func diaDeLasCuotas(_ periodo: DateInterval, movimientos: [Date], calendar: Calendar) -> Date {
        if let ultimo = movimientos.max(), !movimientos.contains(where: periodo.contains) { return ultimo }
        return calendar.startOfDay(for: periodo.end)
    }

    /// Algunos bancos fechan «CUOTA 03/12» el día de la COMPRA, meses antes: por su fecha quedaría fuera del período. Es una
    /// cuota de este período si los meses desde esa fecha dan ese número; `dia` es el del período (`diaDeLasCuotas`: si el
    /// documento es de otro mes, cae fuera y no se toca nada).
    static func cuotaConFechaDeCompra(_ movimiento: VisionTransaction, fecha: Date?, periodo: DateInterval, dia: Date,
                                      calendar: Calendar) -> CuotaDelBanco? {
        guard let monto = movimiento.amount, monto < 0, let fecha, fecha < periodo.start, periodo.contains(dia),
              let marca = [movimiento.note, movimiento.merchant].compactMap({ $0 }).compactMap({ marcaDeCuota($0) })
                  .first(where: { $0.numero != nil }),
              let k = marca.numero, k >= 2,
              (k - 1...k + 1).contains(CuotasCalculo.meses(desde: fecha, hasta: periodo.end, calendar: calendar))
        else { return nil }
        return CuotaDelBanco(numero: k, de: marca.de, fechaCompra: fecha, delMes: -monto)
    }

    // MARK: - La compra que se propone

    /// La compra en cuotas completa detrás de una cuota que Yala no tiene.
    struct CompraPropuesta: Equatable {
        /// Por qué conviene registrar solo la cuota: la compra completa contaría algo dos veces.
        enum Aviso: Equatable {
            /// Yala ya tiene esas cuotas anteriores como gastos sueltos.
            case cuotasComoGastos(Int)
            /// La compra es de antes del saldo inicial de la tarjeta o de su último ajuste, que ya puede incluirla.
            case antesDelSaldo
            /// Yala tiene una compra en cuotas parecida, o un gasto de grupo que es esa compra.
            case registroParecido
        }

        /// El total de la compra, positivo.
        var monto: Double
        /// El banco no dice el total: sale de la cuota.
        var montoAproximado: Bool
        var fecha: Date
        var fechaAproximada: Bool
        let numero: Int
        let cuotas: Int
        /// Fracción; 0 sin intereses.
        var tea: Double
        let primerPago: Date
        let cuotaDelMes: Double
        let interesDelMes: Double?
        var aviso: Aviso?

        var terminos: CompraEnCuotasLogic.Terminos {
            CompraEnCuotasLogic.Terminos(monto: monto, cuotas: cuotas, tea: tea, primerPago: primerPago)
        }

        /// Con el total y la fecha que escribe la persona; la tasa, la que da la cuota del banco con ese total.
        func corregida(monto: Double, fecha: Date) -> CompraPropuesta {
            var nueva = self
            nueva.fecha = fecha
            nueva.fechaAproximada = false
            guard monto != self.monto else { return nueva }
            nueva.monto = monto
            nueva.montoAproximado = false
            nueva.tea = 0
            if case .tea(let tasa) = InteresCuotasLogic.teaDesdeCuota(monto: monto, cuota: cuotaDelMes, cuotas: cuotas) {
                nueva.tea = tasa
            }
            return nueva
        }

        /// Lo que Yala tendrá al final del período si se registra: la compra entera y el interés de las cuotas ya cobradas
        /// (`InteresCuotasService` los apunta al guardarla). Negativo.
        var montoEnYala: Double {
            let intereses = (terminos.plan?.filas.prefix(numero) ?? []).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.interes) }
            return -(monto + Double(intereses) / 100)
        }
    }

    /// Reconstruye la compra de una fila «cuota k de n». Con el total del banco, la TEA sale de su cuota. Sin él: del capital y
    /// el interés si los dice (la cuota francesa los fija), o de multiplicar la cuota por `n`. `nil` si no se sabe k o n, o si
    /// es una sola cuota.
    static func propuesta(_ fila: ConciliadorMotor.FilaBanco, pago: Date?, hasta fin: Date,
                          calendar: Calendar) -> CompraPropuesta? {
        // «INTERES CUOTA 03/12» es el interés de otra fila, no una compra.
        guard fila.monto < 0, fila.cuota != nil || !ConciliadorMotor.esFilaDeIntereses(fila), let marca = marcaDeCuota(fila),
              let k = marca.numero, let n = marca.de, n >= 2 else { return nil }
        let banco = fila.cuota
        let cuota = banco?.delMes ?? abs(fila.monto)
        var monto = cuota * Double(n), tea = 0.0
        if let original = banco?.montoOriginal {
            monto = original
            if case .tea(let tasa) = InteresCuotasLogic.teaDesdeCuota(monto: original, cuota: cuota, cuotas: n) { tea = tasa }
        } else if let capital = banco?.capital, let interes = banco?.interes, capital > 0, interes > 0 {
            // En la cuota francesa, capital(k) = cuota / (1 + i)^(n − k + 1).
            let i = pow((capital + interes) / capital, 1 / Double(n - k + 1)) - 1
            monto = (capital + interes) * (1 - pow(1 + i, -Double(n))) / i
            tea = pow(1 + i, 12) - 1
        }
        guard monto.isFinite, tea.isFinite, monto > 0 else { return nil }
        func antes(_ fecha: Date) -> Date { calendar.date(byAdding: .month, value: 1 - k, to: fecha) ?? fecha }
        return CompraPropuesta(
            monto: Double(CuotasCalculo.cents(monto)) / 100, montoAproximado: banco?.montoOriginal == nil,
            fecha: min(banco?.fechaCompra ?? antes(fila.fecha), fin), fechaAproximada: banco?.fechaCompra == nil,
            numero: k, cuotas: n, tea: tea, primerPago: calendar.startOfDay(for: antes(pago ?? fila.fecha)),
            cuotaDelMes: cuota, interesDelMes: banco?.interes)
    }
}

extension VisionInstallment {
    /// Lo que se cobra este mes, positivo. Si la columna «cuota» es solo el capital y el interés va al lado, se suman.
    var importeDelMes: Double? {
        let capital = principal.map(abs), interes = abs(interest ?? 0)
        let suma = capital.map { $0 + interes }
        guard let mes = monthlyAmount.map(abs) ?? suma, mes.isFinite, mes > 0 else { return nil }
        if let capital, let suma, interes > 0, ConciliadorMotor.mismoMonto(mes, capital) { return suma }
        return mes
    }

    /// Si un movimiento del estado de cuenta es esta misma cuota: un cargo por la cuota o por su capital, con el mismo «k/n» o,
    /// si el movimiento no lo dice, un nombre parecido.
    func esLaMisma(que movimiento: VisionTransaction) -> Bool {
        guard let monto = movimiento.amount, monto < 0, let mes = importeDelMes,
              ConciliadorMotor.mismoMonto(-monto, mes) || principal.map({ ConciliadorMotor.mismoMonto(-monto, abs($0)) }) == true
        else { return false }
        let textos = [movimiento.note, movimiento.merchant].compactMap { $0 }
        let parecido = textos.contains { ConciliadorMotor.nombresCasan(merchant ?? "", $0) }
        if let marca = textos.compactMap({ ConciliadorTarjeta.marcaDeCuota($0) }).first(where: { $0.numero != nil }),
           let current, let total {
            return marca.numero == current && marca.de == total
        }
        return parecido
    }

    /// La misma cuota con un monto algo distinto en los movimientos (un seguro, un redondeo): el mismo «k/n», un nombre parecido
    /// y como mucho un 5 % de diferencia.
    func esLaMismaConCargo(que movimiento: VisionTransaction) -> Bool {
        guard let monto = movimiento.amount, monto < 0, let mes = importeDelMes, abs(-monto - mes) <= mes * 0.05,
              let current, let total else { return false }
        let textos = [movimiento.note, movimiento.merchant].compactMap { $0 }
        return textos.compactMap { ConciliadorTarjeta.marcaDeCuota($0) }.contains { $0.numero == current && $0.de == total }
            && textos.contains { ConciliadorMotor.nombresCasan(merchant ?? "", $0) }
    }
}
