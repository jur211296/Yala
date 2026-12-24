//
//  BandejaPlanificadoMatchLogic.swift
//  Yala
//
//  Bandeja sin duplicados, lote 4 (opción B de `docs/propuestas/bandeja-sin-duplicados/README.md`, decidida por Jürgen el
//  24-nov): el cargo que llega por Apple Pay, el aviso o el correo del banco, la web o tu IA y que ES un pago planificado
//  no crea otro pendiente: completa el borrador del planificado. Aquí se decide cuándo lo es. Pura: sin `ModelContext`;
//  el cableado está en `InboxArrivalJoin` (al llegar) y en la Bandeja (la pregunta).
//
//  La regla, campo a campo (Paso 0 del encargo, D2):
//
//  | Campo      | Fuerte (se une solo)                              | Dudosa (se pregunta)                              |
//  |------------|---------------------------------------------------|---------------------------------------------------|
//  | Quién      | un alias aprendido del comercio                   | solo el nombre del planificado («la primera vez») |
//  | Tipo       | mismo signo                                       | —                                                 |
//  | Tiempo     | ±5 días de calendario de la ocurrencia            | —                                                 |
//  | Importe    | estimado: de la mitad al doble; fijo: ±0,01       | fijo: hasta ±25 %; otra moneda convertida, o una  |
//  |            |                                                   | moneda que la fuente no dijo                      |
//  | Cuenta     | la misma, o una de las dos sin cuenta             | distinta                                          |
//  | Fuentes    | la fuente no está ya en el borrador del planificado| —                                                |
//
//  El alias se aprende sin campo nuevo (D5): son los comercios de lo que ya se unió a los borradores de ese planificado.
//
//  Un gasto de grupo planificado (YAL-705) entra con el total del grupo, no con tu cuota. Y un importe que la persona ya
//  confirmó para ese gasto (`confirmedAmounts`) vale como fuerte: así el mes siguiente se une solo.
//
//  Lote L09 (3-dic): un cobro de Apple («APPLE.COM/BILL») casa como dudoso con cualquier planificado de Apple
//  (`billerFamilies`), y entre parejas del mismo nivel elige el importe, no el día (`isBetter`, `improvedBySwaps`).
//

import Foundation

nonisolated enum BandejaPlanificadoMatchLogic {

    // MARK: - Tolerancias

    static let dayWindow = 5
    static let strongAmountTolerance = InboxMatchLogic.strongAmountTolerance
    /// Un fijo cuyo cargo difiere hasta este tanto se pregunta: una subida de precio, una comisión.
    static let fixedAskFraction = 0.25
    /// Un estimado toma el cargo real entre la mitad y el doble.
    static let estimateMinRatio = 0.5
    static let estimateMaxRatio = 2.0

    // MARK: - Lo que se compara

    /// Un pago planificado visto por el emparejador, con la ocurrencia que el cargo cubriría.
    nonisolated struct Planned: Equatable, Sendable {
        let paymentID: UUID
        let name: String
        /// Los comercios aprendidos: lo que ya se unió a sus borradores.
        let aliases: [String]
        /// Con signo: gasto negativo, ingreso positivo. Si su borrador ya absorbió un cargo, el de ese cargo.
        let amount: Double
        let currencyCode: String?
        /// El importe es un estimado (`isVariableAmount`) y nada real lo sustituyó todavía.
        let isEstimate: Bool
        let accountID: UUID?
        /// El día de la ocurrencia: la fecha de su borrador pendiente, o su próximo vencimiento.
        let occurrence: Date
        /// Las fuentes que su borrador ya absorbió: una que ya está no entra otra vez (uno a uno).
        let occupiedSources: Set<InboxMatchLogic.Source>
        /// Solo en gastos de grupo: los totales, sin signo, de los cargos que ya se unieron a él.
        let confirmedAmounts: [Double]

        init(paymentID: UUID, name: String, aliases: [String] = [], amount: Double, currencyCode: String?,
             isEstimate: Bool, accountID: UUID? = nil, occurrence: Date,
             occupiedSources: Set<InboxMatchLogic.Source> = [], confirmedAmounts: [Double] = []) {
            self.paymentID = paymentID
            self.name = name
            self.aliases = aliases
            self.amount = amount
            self.currencyCode = currencyCode?.uppercased()
            self.isEstimate = isEstimate
            self.accountID = accountID
            self.occurrence = occurrence
            self.occupiedSources = occupiedSources
            self.confirmedAmounts = confirmedAmounts
        }
    }

    /// Un cargo que llega, o un pendiente con lo que ya absorbió.
    nonisolated struct Arrival: Equatable, Sendable {
        let amount: Double
        let currencyCode: String?
        let date: Date
        let accountID: UUID?
        /// El comercio de cada fuente del consumo (uno si llegó solo).
        let merchants: [String]
        let sources: Set<InboxMatchLogic.Source>

        init(amount: Double, currencyCode: String?, date: Date, accountID: UUID? = nil, merchants: [String],
             sources: Set<InboxMatchLogic.Source>) {
            self.amount = amount
            self.currencyCode = currencyCode?.uppercased()
            self.date = date
            self.accountID = accountID
            self.merchants = merchants
            self.sources = sources
        }

        /// Lo que manda en un consumo del emparejador: importe y moneda del banco, su fecha, su cuenta, y el comercio de
        /// cada fuente.
        init(_ consumption: InboxMatchLogic.Consumption) {
            let resolved = consumption.resolved
            self.init(
                amount: resolved.money.amount, currencyCode: resolved.money.currencyCode, date: resolved.date,
                accountID: resolved.accountID,
                merchants: consumption.members.compactMap(\.merchant),
                sources: consumption.sources)
        }
    }

    typealias Level = InboxMatchLogic.Level

    nonisolated struct Comparison: Equatable, Sendable {
        var identity: Level
        var kind: Level
        var time: Level
        var amount: Level
        var account: Level
        var sources: Level
        /// Para elegir entre varios: días hasta la ocurrencia y diferencia de importe (fracción del planificado).
        var dayGap: Int
        var amountGap: Double
        /// La capa de IA liviana de la Bandeja dijo que este cargo es este planificado (2.3.1). Solo se usa en las
        /// preguntas: desempata a favor de la pareja de la IA entre opciones del mismo nivel.
        var pairedByAI = false

        var level: Level { min(identity, kind, time, amount, account, sources) }
        /// Si casó por un alias aprendido y no solo por el nombre.
        var byAlias: Bool { identity == .strong }
    }

    // MARK: - Comparar

    static func compare(
        _ arrival: Arrival, _ planned: Planned, converter: InboxMatchLogic.Converter? = nil,
        rates: InboxMatchLogic.RateConverter? = nil, calendar: Calendar = .current
    ) -> Comparison {
        let days = InboxMatchLogic.dayDifference(from: planned.occurrence, to: arrival.date, calendar: calendar)
        let amount = amountLevel(arrival, planned, converter: converter, rates: rates)
        return Comparison(
            identity: identityLevel(merchants: arrival.merchants, name: planned.name, aliases: planned.aliases),
            kind: InboxMatchLogic.kindLevel(arrival.amount, planned.amount == 0 ? arrival.amount : planned.amount),
            time: days != Int.max && abs(days) <= dayWindow ? .strong : .none,
            amount: amount.level,
            account: accountLevel(arrival.accountID, planned.accountID),
            sources: arrival.sources.isDisjoint(with: planned.occupiedSources) ? .strong : .none,
            dayGap: days == Int.max ? Int.max : abs(days),
            amountGap: amount.gap
        )
    }

    /// Quién: un alias aprendido es fuerte; solo el nombre del planificado, dudoso (se pregunta la primera vez). Un
    /// comercio vacío no dice nada: sin palabras de un lado o del otro no casa (a diferencia del emparejador entre fuentes,
    /// donde lo vacío no resta: ahí ya casan importe y hora; aquí el nombre ES la prueba). Un comercio que cobra varios
    /// servicios con el mismo nombre (`billerFamilies`) casa como dudoso con cualquiera de ellos.
    static func identityLevel(merchants: [String], name: String, aliases: [String]) -> Level {
        let arriving = merchants.filter { !InboxMatchLogic.merchantTokens($0).isEmpty }
        guard !arriving.isEmpty else { return .none }
        let learned = aliases.filter { !InboxMatchLogic.merchantTokens($0).isEmpty }
        if arriving.contains(where: { merchant in learned.contains { InboxMatchLogic.merchantsLookAlike(merchant, $0) } }) {
            return .strong
        }
        guard !InboxMatchLogic.merchantTokens(name).isEmpty else { return .none }
        if arriving.contains(where: { InboxMatchLogic.merchantsLookAlike($0, name) }) { return .doubtful }
        return arriving.contains { sameBillerFamily(merchant: $0, plannedName: name) } ? .doubtful : .none
    }

    /// Un comercio que cobra varios servicios con el mismo nombre en el estado de cuenta: Apple cobra iCloud, Apple One o
    /// Apple Music como «APPLE.COM/BILL», y «iCloud+» no comparte ninguna palabra con eso (pedido de Jürgen, 2-dic). Lo
    /// que llega con una palabra de `merchant` casa con un planificado cuyo nombre tenga una de `planned`, siempre como
    /// dudoso: se pregunta, y el importe elige entre los de la familia.
    static let billerFamilies: [(merchant: Set<String>, planned: Set<String>)] = [
        (merchant: ["apple", "itunes"], planned: ["apple", "icloud", "itunes"]),
    ]

    static func sameBillerFamily(merchant: String, plannedName: String) -> Bool {
        let arriving = Set(InboxMatchLogic.merchantTokens(merchant))
        let planned = Set(InboxMatchLogic.merchantTokens(plannedName))
        return billerFamilies.contains { family in
            !arriving.isDisjoint(with: family.merchant) && !planned.isDisjoint(with: family.planned)
        }
    }

    static func accountLevel(_ arriving: UUID?, _ planned: UUID?) -> Level {
        guard let arriving, let planned else { return .strong }
        return arriving == planned ? .strong : .doubtful
    }

    /// Otra moneda: se convierte con la tasa del día del cargo (`rates`) y, como mucho, se pregunta.
    static func amountLevel(
        _ arrival: Arrival, _ planned: Planned, converter: InboxMatchLogic.Converter?,
        rates: InboxMatchLogic.RateConverter? = nil
    ) -> (level: Level, gap: Double) {
        var real = abs(arrival.amount)
        var cap: Level = .strong
        if let from = arrival.currencyCode, let to = planned.currencyCode, from != to {
            guard let conversion = InboxMatchLogic.convert(
                real, from: from, to: to, on: arrival.date, converter: converter, rates: rates) else { return (.none, 1) }
            real = abs(conversion.amount)
            cap = .doubtful
        } else if arrival.currencyCode == nil || planned.currencyCode == nil {
            // Un `$` suelto puede ser otra moneda con el mismo número: no une solo.
            cap = .doubtful
        }
        let expected = abs(planned.amount)
        guard real > 0 else { return (.none, 1) }
        guard expected > 0 else {
            // Un estimado sin importe toma el que llegue; un fijo sin importe no tiene con qué casar.
            return (planned.isEstimate ? min(.strong, cap) : .none, 1)
        }
        let gap = abs(real - expected) / expected
        let level: Level
        if planned.isEstimate {
            let ratio = real / expected
            level = ratio >= estimateMinRatio - 1e-9 && ratio <= estimateMaxRatio + 1e-9 ? .strong : .none
        } else if abs(real - expected) <= strongAmountTolerance + 1e-9
                    || planned.confirmedAmounts.contains(where: { abs(real - $0) <= strongAmountTolerance + 1e-9 }) {
            level = .strong
        } else {
            level = gap <= fixedAskFraction + 1e-9 ? .doubtful : .none
        }
        return (min(level, cap), gap)
    }

    // MARK: - Elegir

    nonisolated struct Match: Equatable, Sendable {
        let planned: Planned
        let comparison: Comparison

        var level: Level { comparison.level }
    }

    /// El planificado que mejor casa con lo que llega, o `nil` si ninguno. Lo fuerte gana a lo dudoso; entre iguales, el
    /// importe más parecido y, si casi empatan, la ocurrencia más cercana (`isBetter`).
    static func best(
        for arrival: Arrival, among planned: [Planned], converter: InboxMatchLogic.Converter? = nil,
        rates: InboxMatchLogic.RateConverter? = nil, calendar: Calendar = .current
    ) -> Match? {
        var winner: Match?
        for candidate in planned {
            let comparison = compare(arrival, candidate, converter: converter, rates: rates, calendar: calendar)
            guard comparison.level > .none else { continue }
            guard let incumbent = winner else {
                winner = Match(planned: candidate, comparison: comparison)
                continue
            }
            if isBetter(comparison, than: incumbent.comparison) {
                winner = Match(planned: candidate, comparison: comparison)
            }
        }
        return winner
    }

    /// Diferencias de importe más cercanas que esto (fracción del planificado) cuentan como empate y deciden los días.
    static let amountTieFraction = 0.005

    /// Lo fuerte gana a lo dudoso; entre iguales gana la pareja que dijo la IA y después el importe más parecido, y los días solo desempatan cuando los
    /// importes casi empatan. Hasta el 3-dic mandaban los días: con Apple One (-14,58) e iCloud (-12,76) planificados y
    /// dos cobros de Apple en días seguidos, el de -12,72 se preguntaba por Apple One porque llegó más cerca de su fecha
    /// (pedido de Jürgen, 2-dic). Dentro de la ventana de ±5 días, el importe dice más que el día.
    static func isBetter(_ lhs: Comparison, than rhs: Comparison) -> Bool {
        if lhs.level != rhs.level { return lhs.level > rhs.level }
        if lhs.pairedByAI != rhs.pairedByAI { return lhs.pairedByAI }
        if abs(lhs.amountGap - rhs.amountGap) > amountTieFraction { return lhs.amountGap < rhs.amountGap }
        if lhs.dayGap != rhs.dayGap { return lhs.dayGap < rhs.dayGap }
        return lhs.amountGap < rhs.amountGap
    }

    // MARK: - Las preguntas de la Bandeja

    nonisolated struct Question: Equatable, Sendable {
        /// Índice en las llegadas.
        let arrival: Int
        let paymentID: UUID
        let level: Level
    }

    /// «¿Es tu pago X?» para los pendientes que casan con un planificado y no se unieron solos: uno a uno (un planificado
    /// recibe una sola pregunta, y cada pendiente también), la mejor pareja primero y después la asignación que menos
    /// diferencia de importe suma (`improvedBySwaps`). `excluded` dice qué parejas ya se contestaron con «No» (índice de
    /// llegada, pago).
    ///
    /// `aiPairs` (capa de IA liviana, 2.3.1): por índice de llegada, el planificado que la IA dijo que es ese cargo. Es el
    /// punto de enganche del lote de emparejar (L09): la IA nunca une sola, así que su pareja vale como mucho una pregunta,
    /// y un intercambio por importe no la deshace (`swapIsBetter`).
    static func questions(
        arrivals: [Arrival], planned: [Planned], excluded: (Int, UUID) -> Bool = { _, _ in false },
        aiPairs: [Int: UUID] = [:],
        converter: InboxMatchLogic.Converter? = nil, rates: InboxMatchLogic.RateConverter? = nil,
        calendar: Calendar = .current
    ) -> [Question] {
        var options: [(question: Question, comparison: Comparison)] = []
        var table: [Int: [UUID: Comparison]] = [:]
        for (index, arrival) in arrivals.enumerated() {
            for candidate in planned where !excluded(index, candidate.paymentID) {
                var comparison = compare(arrival, candidate, converter: converter, rates: rates, calendar: calendar)
                if let paired = aiPairs[index] {
                    comparison = applyingAIPair(comparison, chosenByAI: paired == candidate.paymentID)
                }
                guard comparison.level > .none else { continue }
                options.append((Question(arrival: index, paymentID: candidate.paymentID, level: comparison.level),
                                comparison))
                table[index, default: [:]][candidate.paymentID] = comparison
            }
        }
        options.sort { lhs, rhs in
            if isBetter(lhs.comparison, than: rhs.comparison) { return true }
            if isBetter(rhs.comparison, than: lhs.comparison) { return false }
            return lhs.question.arrival < rhs.question.arrival
        }
        var usedArrivals: Set<Int> = []
        var usedPayments: Set<UUID> = []
        var chosen: [Pairing] = []
        for option in options
        where !usedArrivals.contains(option.question.arrival) && !usedPayments.contains(option.question.paymentID) {
            usedArrivals.insert(option.question.arrival)
            usedPayments.insert(option.question.paymentID)
            chosen.append(Pairing(arrival: option.question.arrival, paymentID: option.question.paymentID,
                                  comparison: option.comparison))
        }
        return improvedBySwaps(chosen, table: table)
            .map { Question(arrival: $0.arrival, paymentID: $0.paymentID, level: $0.comparison.level) }
            .sorted { $0.arrival < $1.arrival }
    }

    /// Una pareja elegida para preguntar.
    struct Pairing: Equatable, Sendable {
        let arrival: Int
        let paymentID: UUID
        let comparison: Comparison
    }

    /// Repasa las parejas elegidas de dos en dos e intercambia sus planificados si así hay más parejas fuertes o, con las
    /// mismas, menos diferencia de importe en total. Ir primero por la mejor pareja puede dejar a la otra llegada con un
    /// planificado muy lejano cuando cruzadas las dos quedan cerca. Cada intercambio mejora estrictamente, así que termina.
    static func improvedBySwaps(_ pairings: [Pairing], table: [Int: [UUID: Comparison]]) -> [Pairing] {
        var chosen = pairings
        var improved = true
        while improved {
            improved = false
            search: for first in chosen.indices {
                for second in chosen.indices where second > first {
                    let a = chosen[first]
                    let b = chosen[second]
                    guard let crossedA = table[a.arrival]?[b.paymentID],
                          let crossedB = table[b.arrival]?[a.paymentID],
                          swapIsBetter(old: (a.comparison, b.comparison), new: (crossedA, crossedB)) else { continue }
                    chosen[first] = Pairing(arrival: a.arrival, paymentID: b.paymentID, comparison: crossedA)
                    chosen[second] = Pairing(arrival: b.arrival, paymentID: a.paymentID, comparison: crossedB)
                    improved = true
                    break search
                }
            }
        }
        return chosen
    }

    static func swapIsBetter(old: (Comparison, Comparison), new: (Comparison, Comparison)) -> Bool {
        func strong(_ pair: (Comparison, Comparison)) -> Int {
            (pair.0.level == .strong ? 1 : 0) + (pair.1.level == .strong ? 1 : 0)
        }
        if strong(new) != strong(old) { return strong(new) > strong(old) }
        // La pareja que dijo la IA gana desempates (`isBetter`): un intercambio por importe no la deshace.
        func byAI(_ pair: (Comparison, Comparison)) -> Int { (pair.0.pairedByAI ? 1 : 0) + (pair.1.pairedByAI ? 1 : 0) }
        if byAI(new) != byAI(old) { return byAI(new) > byAI(old) }
        return new.0.amountGap + new.1.amountGap < old.0.amountGap + old.1.amountGap - 1e-9
    }

    /// Lo que la pareja de la IA cambia en una comparación de un cargo con un planificado:
    /// - el planificado que eligió: el nombre que no casaba pasa a dudoso (se pregunta) y gana desempates;
    /// - los demás: lo que solo casaba por el nombre deja de casar (la IA dijo que es otro). Un alias aprendido no se toca.
    /// Nunca sube nada a fuerte: con la IA, como mucho, se pregunta.
    static func applyingAIPair(_ comparison: Comparison, chosenByAI: Bool) -> Comparison {
        var out = comparison
        if chosenByAI {
            out.identity = max(out.identity, .doubtful)
            out.pairedByAI = true
        } else if out.identity == .doubtful {
            out.identity = .none
        }
        return out
    }
}
