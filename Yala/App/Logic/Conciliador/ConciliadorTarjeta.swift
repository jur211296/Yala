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
                calendar: calendar)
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
        let crudo = marcaDeCuota(fila.crudo)
        if let crudo, crudo.numero != nil { return crudo }
        return marcaDeCuota(fila.nombre) ?? crudo
    }
}
