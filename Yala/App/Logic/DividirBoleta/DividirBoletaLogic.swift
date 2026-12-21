//
//  DividirBoletaLogic.swift
//  Yala
//
//  Dividir una boleta sin crear grupo (maqueta 1A, decisión de Jürgen del 26-nov-2026). Las personas se escriben al vuelo
//  y no se guardan: son valores (`DividirBoletaPerson`), no `SplitMember`. El cálculo es el de Grupos
//  (`ReceiptSplitLogic`, céntimos enteros, el céntimo que sobra rota entre las personas) y aquí solo se suma lo que A añade:
//
//  - «Por igual» reparte todas las líneas de consumo entre todos, se lea lo que se lea de la frase.
//  - Quién pagó: lo que cada uno le debe a esa persona. Si pagó otra, mi parte es lo que yo le debo.
//  - El desglose por persona (qué le tocó de cada línea), que es lo que enseña la imagen «Con detalle».
//  - «Entre todos» son TODAS las personas de «¿Entre quiénes?», no solo las nombradas en alguna línea como en Grupos
//    (`ReceiptEveryone.allPeople`, barrido de la 2.3 del 1-dic-2026). Lo mismo para un extra a partes iguales.
//
//  Sin IA ni vistas: lo fijan los tests de `YalaTests/DividirBoletaSinGrupo/`.
//

import Foundation

/// Una persona de la boleta. `isMe` es quien usa la app: siempre está y no se puede quitar.
nonisolated struct DividirBoletaPerson: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    var name: String
    let isMe: Bool

    init(id: String = UUID().uuidString, name: String, isMe: Bool = false) {
        self.id = id
        self.name = name
        self.isMe = isMe
    }
}

/// Cómo se reparte la boleta.
nonisolated enum DividirBoletaMode: String, CaseIterable, Sendable {
    /// Todo entre todos, a partes iguales (el céntimo que sobra rota entre las personas).
    case equal
    /// Cada línea a quien la comió; sin nadie, entre todas las personas de la boleta.
    case byLines
}

nonisolated enum DividirBoletaLogic {

    /// Hasta cuántas personas: una boleta de restaurante rara vez pasa de 20 y la imagen tiene que caber.
    static let maxPeople = 20
    /// Hasta cuántas letras por nombre (lo que cabe en una fila de la imagen).
    static let maxNameLength = 24
    /// «Entre todos» es toda la boleta: las personas de «¿Entre quiénes?», también las que ninguna línea nombra.
    static let everyone = ReceiptEveryone.allPeople

    // MARK: - Nombres al vuelo

    /// El nombre tal como se guarda en la boleta: sin espacios de más y cortado. `nil` si queda vacío o si ya hay
    /// alguien con ese nombre (sin mayúsculas ni tildes): dos «Ana» no se distinguirían en la imagen.
    static func cleanedName(_ raw: String, existing: [DividirBoletaPerson]) -> String? {
        let collapsed = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !collapsed.isEmpty else { return nil }
        let name = String(collapsed.prefix(maxNameLength))
        let folded = ReceiptPeopleMatcher.fold(name)
        guard !existing.contains(where: { ReceiptPeopleMatcher.fold($0.name) == folded }) else { return nil }
        return name
    }

    /// Para casar los nombres de la frase con las personas de la boleta (el mismo `ReceiptPeopleMatcher` de Grupos).
    static func matcherMembers(_ people: [DividirBoletaPerson]) -> [ReceiptPeopleMatcher.Member] {
        people.map { ReceiptPeopleMatcher.Member(id: $0.id, name: $0.name, isCurrentUser: $0.isMe) }
    }

    /// Quitar a alguien de la boleta lo quita de las líneas donde estaba. Una línea de consumo que se queda sin nadie
    /// vuelve a «entre todos» (sin reparto flexible); un extra «solo para» que se queda sin nadie vuelve a «sin incluir».
    /// En una línea con % o monto, lo suyo se reparte entre los que quedan en proporción a lo que tenían, así que la
    /// línea sigue cuadrando: 60-30-10 sin el del 10 pasa a 66,67-33,33. `order` es el orden de la boleta (desempata el
    /// céntimo); sin él, el de los ids.
    static func removing(_ personID: String, from lines: [ReceiptSplitLine], order: [String]? = nil) -> [ReceiptSplitLine] {
        lines.map { line in
            guard line.assignees.contains(personID) else { return line }
            var copy = line
            copy.assignees.remove(personID)
            if copy.kind.isExtra, copy.extraShare == .people, copy.assignees.isEmpty { copy.extraShare = .excluded }
            copy.split = resolved(copy.split, remaining: copy.assignees, lineCents: ReceiptSplitLogic.cents(copy.amount),
                                  order: order)
            return copy
        }
    }

    /// El reparto flexible de una línea con los que quedan: sin nadie, ninguno; en porciones, los suyos; en % y monto,
    /// reescalado para que vuelva a sumar el 100 % o el monto de la línea.
    private static func resolved(
        _ split: ReceiptLineSplit?, remaining: Set<String>, lineCents: Int, order: [String]?
    ) -> ReceiptLineSplit? {
        guard let split, !remaining.isEmpty else { return nil }
        let ids = (order ?? []).filter { remaining.contains($0) }
            + remaining.subtracting(order ?? []).sorted()
        let target: Int
        switch split.mode {
        case .portions:
            return ReceiptLineSplit(mode: .portions, values: split.values.filter { remaining.contains($0.key) })
        case .percent: target = ReceiptLineSplit.percentScale
        case .amount: target = lineCents
        }
        var leftovers: [String: Int] = [:]
        let parts = ReceiptSplitLogic.weightedSplit(target, among: ids, weights: ids.map(split.weight(of:)),
                                                    leftovers: &leftovers)
        return ReceiptLineSplit(mode: split.mode, values: Dictionary(uniqueKeysWithValues: zip(ids, parts)))
    }

    // MARK: - Reparto

    /// Las líneas con las que se calcula: «por igual» quita los asignados del consumo (todo entre todos). Los extras se
    /// quedan como la persona los eligió.
    static func effectiveLines(_ lines: [ReceiptSplitLine], mode: DividirBoletaMode) -> [ReceiptSplitLine] {
        guard mode == .equal else { return lines }
        return lines.map { line in
            guard !line.kind.isExtra else { return line }
            var copy = line
            copy.assignees = []
            copy.needsReview = false
            copy.split = nil
            return copy
        }
    }

    /// Cuánto le toca a cada uno, en céntimos y en el orden de la boleta. Con «por igual», todos comen.
    static func shareCents(
        _ lines: [ReceiptSplitLine],
        people: [DividirBoletaPerson],
        mode: DividirBoletaMode
    ) -> [String: Int] {
        let ids = people.map(\.id)
        var result: [String: Int] = [:]
        for part in ReceiptSplitLogic.shares(effectiveLines(lines, mode: mode), memberIDs: ids, everyone: everyone) {
            result[part.memberID] = Int((part.amount * 100).rounded())
        }
        return result
    }

    /// Lo que debe cada uno a quien pagó.
    struct Debt: Equatable, Sendable {
        let personID: String
        let cents: Int
    }

    /// El reparto visto desde quien pagó.
    struct Summary: Equatable, Sendable {
        let totalCents: Int
        let payerID: String
        /// Lo que le tocó a quien pagó: no se lo debe nadie.
        let payerShareCents: Int
        /// Lo que le deben a quien pagó, entre todos (el total menos su parte).
        let owedToPayerCents: Int
        /// Mi parte, pagara quien pagara: es lo que se registra como mi gasto.
        let myShareCents: Int
        /// Quién le debe a quien pagó, en el orden de la boleta, sin los que quedan a cero.
        let debts: [Debt]
        /// Pagó quien usa la app: «Te deben». Si no, «Le debes».
        let payerIsMe: Bool
    }

    /// `nil` si no hay nada que repartir o si alguien queda en negativo (un descuento mayor que lo suyo).
    static func summary(
        _ lines: [ReceiptSplitLine],
        people: [DividirBoletaPerson],
        mode: DividirBoletaMode,
        payerID: String
    ) -> Summary? {
        let shares = shareCents(lines, people: people, mode: mode)
        guard !shares.isEmpty, !shares.values.contains(where: { $0 < 0 }) else { return nil }
        let payer = people.first { $0.id == payerID } ?? people.first { $0.isMe }
        guard let payer else { return nil }
        let total = shares.values.reduce(0, +)
        let payerShare = shares[payer.id] ?? 0
        let me = people.first { $0.isMe }
        let debts = people.compactMap { person -> Debt? in
            guard person.id != payer.id, let cents = shares[person.id], cents > 0 else { return nil }
            return Debt(personID: person.id, cents: cents)
        }
        return Summary(
            totalCents: total,
            payerID: payer.id,
            payerShareCents: payerShare,
            owedToPayerCents: total - payerShare,
            myShareCents: me.flatMap { shares[$0.id] } ?? 0,
            debts: debts,
            payerIsMe: payer.isMe
        )
    }

    /// Si la revisión deja seguir: hay algo que repartir y nadie queda en negativo.
    static func canSplit(_ lines: [ReceiptSplitLine], people: [DividirBoletaPerson], mode: DividirBoletaMode) -> Bool {
        let shares = shareCents(lines, people: people, mode: mode)
        return !shares.isEmpty && !shares.values.contains { $0 < 0 }
    }

    // MARK: - Desglose por persona

    /// Lo que le tocó a una persona de una línea. `sharedBy` es entre cuántos se partió (1 = entera).
    struct Part: Equatable, Sendable {
        let lineID: UUID
        let description: String
        let kind: ReceiptLineKind
        let cents: Int
        let sharedBy: Int
    }

    /// Qué le tocó a cada uno, línea por línea. Repite las reglas de `ReceiptSplitLogic.shares` y su suma por persona es
    /// exactamente su parte (lo fija un test): la imagen «Con detalle» no puede decir una cosa y el total otra.
    static func breakdown(
        _ lines: [ReceiptSplitLine],
        people: [DividirBoletaPerson],
        mode: DividirBoletaMode
    ) -> [String: [Part]] {
        let ids = people.map(\.id)
        let lines = effectiveLines(lines, mode: mode)
        guard !ids.isEmpty, ReceiptSplitLogic.totalCents(lines) > 0 else { return [:] }
        let diners = ReceiptSplitLogic.diners(lines, memberIDs: ids, everyone: everyone)
        var result: [String: [Part]] = [:]
        var consumed: [String: Int] = [:]
        // El céntimo que sobra rota igual que en `ReceiptSplitLogic.shares`: mismo orden de líneas, mismo contador.
        var leftovers: [String: Int] = [:]
        for line in lines where !line.kind.isExtra {
            let payers = ReceiptSplitLogic.payers(of: line, diners: diners, memberIDs: ids)
            // La misma partición de la línea que `shares` (iguales o el reparto flexible de la hoja de la línea).
            for (id, part) in zip(payers, ReceiptSplitLogic.lineParts(line, payers: payers, leftovers: &leftovers)) {
                consumed[id, default: 0] += part
                // Con reparto flexible, quien quedó en 0 % o 0 porciones no paga nada de esa línea: no sale en su detalle.
                if line.split != nil && part == 0 { continue }
                result[id, default: []].append(Part(
                    lineID: line.id, description: line.description, kind: line.kind, cents: part, sharedBy: payers.count))
            }
        }
        for line in lines where line.kind.isExtra && line.isIncluded {
            let value = ReceiptSplitLogic.signedCents(line)
            let targets: [String]
            let parts: [Int]
            switch line.extraShare {
            case .excluded:
                continue
            case .proportional:
                targets = diners
                parts = ReceiptSplitLogic.proportionalSplit(value, weights: diners.map { consumed[$0] ?? 0 })
            case .equal:
                targets = diners
                parts = ReceiptSplitLogic.evenSplit(value, among: diners, leftovers: &leftovers)
            case .people:
                targets = ids.filter { line.assignees.contains($0) }
                parts = ReceiptSplitLogic.evenSplit(value, among: targets, leftovers: &leftovers)
            }
            for (id, part) in zip(targets, parts) where part != 0 {
                result[id, default: []].append(Part(
                    lineID: line.id, description: line.description, kind: line.kind, cents: part, sharedBy: targets.count))
            }
        }
        return result
    }

    // MARK: - La parte que se registra

    /// Mi parte como importe de un borrador de la Bandeja: un gasto, en negativo.
    static func draftAmount(myShareCents: Int) -> Double? {
        guard myShareCents > 0 else { return nil }
        return -Double(myShareCents) / 100
    }

    /// El borrador de la Bandeja con mi parte, sin insertar: el comercio como nota, la moneda de la boleta y sin cuenta
    /// ni categoría (se eligen al aprobarlo). `nil` si mi parte es cero.
    @MainActor
    static func myShareDraft(
        myShareCents: Int,
        merchant: String?,
        fallbackNote: String,
        currencyCode: String,
        date: Date
    ) -> InboxDraft? {
        guard let amount = draftAmount(myShareCents: myShareCents) else { return nil }
        let draft = InboxDraft(
            note: merchant ?? fallbackNote,
            amount: amount,
            date: date,
            sourceType: .receiptPhoto,
            evidence: merchant
        )
        draft.cachedCurrencyCode = currencyCode
        return draft
    }
}

// MARK: - Hoja de la línea

/// Cómo se parte una línea en su hoja: «Iguales» (sin reparto flexible, como siempre) o uno de los tres flexibles.
nonisolated enum DividirBoletaLineMode: String, CaseIterable, Sendable {
    case equal, portions, percent, amount

    init(_ split: ReceiptLineSplit?) {
        switch split?.mode {
        case nil: self = .equal
        case .portions: self = .portions
        case .percent: self = .percent
        case .amount: self = .amount
        }
    }

    var splitMode: ReceiptLineSplitMode? {
        switch self {
        case .equal: nil
        case .portions: .portions
        case .percent: .percent
        case .amount: .amount
        }
    }
}

/// Lo que dice la cápsula de una línea: «Entre todos» sin nadie marcado (la regla de siempre), o cuántos van de cuántos y
/// cómo se parte («12 de 13 · Iguales»).
nonisolated enum DividirBoletaLineChip: Equatable, Sendable {
    case everyone
    case people(count: Int, of: Int, mode: DividirBoletaLineMode)
}

/// La franja de % y Monto. En %, las unidades son centésimas de punto; en Monto, céntimos.
nonisolated enum DividirBoletaLineBalance: Equatable, Sendable {
    case fits
    case missing(Int)
    case over(Int)
}

/// Lo que la persona va marcando y escribiendo en la hoja de una línea. Vive en el modelo, no en la hoja: si iOS rehace
/// la hoja sin cerrarla, no se pierde. Los textos de % y monto se guardan tal como se escriben y cada modo guarda los
/// suyos, así que cambiar de Porciones a % y volver no borra nada.
nonisolated struct DividirBoletaLineDraft: Equatable, Sendable {
    var lineID: UUID
    var marked: Set<String>
    var mode: DividirBoletaLineMode
    /// Porciones por persona; quien no tiene, ×1.
    var portions: [String: Int]
    var percentTexts: [String: String]
    var amountTexts: [String: String]

    static let empty = DividirBoletaLineDraft(
        lineID: UUID(), marked: [], mode: .equal, portions: [:], percentTexts: [:], amountTexts: [:])

    /// El texto del % de una persona, vacío si no escribió nada: el campo se ata a esto (`$draft[percentText: id]`).
    subscript(percentText id: String) -> String {
        get { percentTexts[id] ?? "" }
        set { percentTexts[id] = newValue }
    }

    /// El texto del monto de una persona, vacío si no escribió nada.
    subscript(amountText id: String) -> String {
        get { amountTexts[id] ?? "" }
        set { amountTexts[id] = newValue }
    }
}

nonisolated extension DividirBoletaLogic {

    /// Hasta cuántas porciones por persona (lo de la maqueta: ×9 ya es una mesa entera).
    static let maxPortions = 9

    /// La cápsula de una línea. Los ids que ya no son de la boleta no cuentan.
    static func chip(for line: ReceiptSplitLine, people: [DividirBoletaPerson]) -> DividirBoletaLineChip {
        let count = people.filter { line.assignees.contains($0.id) }.count
        guard count > 0 else { return .everyone }
        return .people(count: count, of: people.count, mode: DividirBoletaLineMode(line.split))
    }

    /// La hoja de una línea como está: sus marcados (de la boleta) y su reparto, en texto para los campos.
    static func lineDraft(for line: ReceiptSplitLine, people: [DividirBoletaPerson]) -> DividirBoletaLineDraft {
        let marked = Set(people.map(\.id).filter { line.assignees.contains($0) })
        var draft = DividirBoletaLineDraft(
            lineID: line.id, marked: marked, mode: DividirBoletaLineMode(line.split),
            portions: [:], percentTexts: [:], amountTexts: [:])
        guard let split = line.split, !marked.isEmpty else {
            draft.mode = .equal
            return draft
        }
        for id in marked {
            let value = split.weight(of: id)
            switch split.mode {
            case .portions: draft.portions[id] = value
            case .percent: draft.percentTexts[id] = percentUnitsText(value)
            case .amount: draft.amountTexts[id] = amountText(cents: value)
            }
        }
        return draft
    }

    // MARK: Lo escrito

    /// «60», «33,33» o «12.5» → centésimas de punto (6000, 3333, 1250). Vacío o no válido → `nil`.
    static func percentUnits(_ text: String) -> Int? {
        hundredths(text)
    }

    /// «98», «98,50» → céntimos (9800, 9850). Vacío o no válido → `nil`.
    static func amountCents(_ text: String) -> Int? {
        hundredths(text)
    }

    private static func hundredths(_ text: String) -> Int? {
        let normalized = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard !normalized.isEmpty, let value = Double(normalized), value.isFinite, value >= 0, value < 1e9 else {
            return nil
        }
        return Int((value * 100).rounded())
    }

    /// 6000 → «60», 3333 → «33.33», 1250 → «12.5».
    static func percentUnitsText(_ units: Int) -> String {
        let whole = units / 100
        let fraction = units % 100
        guard fraction != 0 else { return String(whole) }
        let decimals = fraction % 10 == 0 ? String(fraction / 10) : String(format: "%02d", fraction)
        return "\(whole).\(decimals)"
    }

    /// 6000 → «60.00».
    static func amountText(cents: Int) -> String {
        String(format: "%d.%02d", cents / 100, cents % 100)
    }

    /// Lo que valen `units` centésimas de punto de la línea, en céntimos.
    static func cents(ofPercentUnits units: Int, lineCents: Int) -> Int {
        Int((Double(lineCents) * Double(units) / Double(ReceiptLineSplit.percentScale)).rounded())
    }

    /// El valor de cada marcado en el modo de la hoja (porciones, centésimas de % o céntimos); en Iguales, vacío.
    private static func values(_ draft: DividirBoletaLineDraft) -> [String: Int] {
        var result: [String: Int] = [:]
        for id in draft.marked {
            switch draft.mode {
            case .equal: break
            case .portions: result[id] = draft.portions[id] ?? 1
            case .percent: result[id] = draft.percentTexts[id].flatMap(percentUnits) ?? 0
            case .amount: result[id] = draft.amountTexts[id].flatMap(amountCents) ?? 0
            }
        }
        return result
    }

    static func totalPortions(_ draft: DividirBoletaLineDraft) -> Int {
        draft.marked.reduce(0) { $0 + max(0, draft.portions[$1] ?? 1) }
    }

    /// La franja de % y Monto; `nil` en Iguales y Porciones, que siempre reparten la línea entera.
    static func balance(_ draft: DividirBoletaLineDraft, lineCents: Int) -> DividirBoletaLineBalance? {
        let target: Int
        switch draft.mode {
        case .equal, .portions: return nil
        case .percent: target = ReceiptLineSplit.percentScale
        case .amount: target = lineCents
        }
        let sum = values(draft).values.reduce(0, +)
        if sum == target { return .fits }
        return sum < target ? .missing(target - sum) : .over(sum - target)
    }

    /// Si Listo se puede tocar. Sin nadie marcado es «entre todos» y siempre vale; con porciones, si hay alguna; con % y
    /// Monto, solo cuando cuadra.
    static func canConfirm(_ draft: DividirBoletaLineDraft, lineCents: Int) -> Bool {
        guard !draft.marked.isEmpty else { return true }
        switch draft.mode {
        case .equal: return true
        case .portions: return totalPortions(draft) > 0
        case .percent, .amount: return balance(draft, lineCents: lineCents) == .fits
        }
    }

    /// Los marcados sin valor (vacío o cero), en el orden de la boleta.
    private static func emptyOnes(_ draft: DividirBoletaLineDraft, order: [String]) -> [String] {
        let values = values(draft)
        return order.filter { draft.marked.contains($0) && (values[$0] ?? 0) == 0 }
    }

    static func canFillEmpty(_ draft: DividirBoletaLineDraft, lineCents: Int, order: [String]) -> Bool {
        guard case .missing = balance(draft, lineCents: lineCents) else { return false }
        return !emptyOnes(draft, order: order).isEmpty
    }

    /// «Repartir lo que falta entre los vacíos»: lo que falta, a partes iguales entre los marcados que no tienen valor; el
    /// céntimo (o la centésima) que sobra, a los primeros.
    static func fillingEmpty(_ draft: DividirBoletaLineDraft, lineCents: Int, order: [String]) -> DividirBoletaLineDraft {
        guard case .missing(let missing) = balance(draft, lineCents: lineCents) else { return draft }
        let empty = emptyOnes(draft, order: order)
        guard !empty.isEmpty else { return draft }
        var result = draft
        for (id, part) in zip(empty, ReceiptSplitLogic.evenSplit(missing, parts: empty.count)) {
            switch draft.mode {
            case .percent: result.percentTexts[id] = percentUnitsText(part)
            case .amount: result.amountTexts[id] = amountText(cents: part)
            case .equal, .portions: break
            }
        }
        return result
    }

    /// El reparto que guarda Listo: `nil` en Iguales o sin nadie marcado (la línea de siempre).
    static func split(from draft: DividirBoletaLineDraft) -> ReceiptLineSplit? {
        guard !draft.marked.isEmpty, let mode = draft.mode.splitMode else { return nil }
        return ReceiptLineSplit(mode: mode, values: values(draft))
    }

    /// Listo: la línea pasa a tener los marcados y el reparto de la hoja. Sin nadie, «entre todos».
    static func applying(_ draft: DividirBoletaLineDraft, to lines: [ReceiptSplitLine], order: [String])
        -> [ReceiptSplitLine] {
        lines.map { line in
            guard line.id == draft.lineID else { return line }
            var copy = line
            copy.assignees = Set(order.filter { draft.marked.contains($0) })
            copy.needsReview = false
            copy.split = split(from: draft)
            return copy
        }
    }

    /// Lo que le toca a cada marcado de esta línea mientras marca. Si lo escrito cuadra, es exactamente lo que le tocará
    /// al confirmar (el mismo cálculo de la boleta entera, con el céntimo que rota); si no, lo que escribió.
    static func linePreview(
        _ draft: DividirBoletaLineDraft,
        lines: [ReceiptSplitLine],
        people: [DividirBoletaPerson]
    ) -> [String: Int] {
        guard let line = lines.first(where: { $0.id == draft.lineID }) else { return [:] }
        let lineCents = ReceiptSplitLogic.cents(line.amount)
        if !canConfirm(draft, lineCents: lineCents) {
            switch draft.mode {
            case .percent:
                return values(draft).mapValues { cents(ofPercentUnits: $0, lineCents: lineCents) }
            default:
                return values(draft)
            }
        }
        let applied = applying(draft, to: lines, order: people.map(\.id))
        var result: [String: Int] = [:]
        for (id, parts) in breakdown(applied, people: people, mode: .byLines) {
            for part in parts where part.lineID == draft.lineID { result[id, default: 0] += part.cents }
        }
        if result.isEmpty, let edited = applied.first(where: { $0.id == draft.lineID }) {
            // Una boleta que no se puede repartir (descuento mayor que el consumo): la línea sola.
            let ids = people.map(\.id)
            let payers = ReceiptSplitLogic.payers(of: edited, diners: ids, memberIDs: ids)
            var leftovers: [String: Int] = [:]
            for (id, part) in zip(payers, ReceiptSplitLogic.lineParts(edited, payers: payers, leftovers: &leftovers)) {
                result[id] = part
            }
        }
        return result
    }
}

// MARK: - Propinas y servicios

/// Lo que guarda la hoja de una propina, servicio o impuesto (encargo del 29-nov-2026): nueva (`lineID == nil`) o una que
/// ya está, venga de la IA o de la persona. `value` es el % de lo consumido si `isPercent`, o el monto.
nonisolated struct DividirBoletaExtraDraft: Equatable, Sendable {
    var lineID: UUID?
    var kind: ReceiptLineKind
    var name: String
    var isPercent: Bool
    var value: Double
    var share: ReceiptExtraShare
    var assignees: Set<String> = []
}

nonisolated extension DividirBoletaLogic {

    /// Una propina nueva: 10 % de lo consumido, en proporción (lo más justo cuando nadie dijo otra cosa).
    static func newExtraDraft(name: String) -> DividirBoletaExtraDraft {
        DividirBoletaExtraDraft(lineID: nil, kind: .tip, name: name, isPercent: true, value: 10, share: .proportional)
    }

    /// La hoja de una línea que ya está. Una sin incluir se abre en proporción: si la persona la edita, es para que cuente;
    /// «Sin incluir» sigue en la hoja.
    static func extraDraft(for line: ReceiptSplitLine) -> DividirBoletaExtraDraft {
        DividirBoletaExtraDraft(
            lineID: line.id,
            kind: line.kind,
            name: line.description,
            isPercent: line.percent != nil,
            value: line.percent ?? line.amount,
            share: line.extraShare,
            assignees: line.assignees
        )
    }

    /// Guarda lo de la hoja: sustituye la línea que editaba o añade una nueva al final, y rehace los %.
    static func applying(_ draft: DividirBoletaExtraDraft, to lines: [ReceiptSplitLine]) -> [ReceiptSplitLine] {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let consumption = ReceiptSplitLogic.consumptionCents(lines)
        let amount = draft.isPercent
            ? Double(ReceiptSplitLogic.percentCents(draft.value, ofConsumption: consumption)) / 100
            : (draft.value * 100).rounded() / 100
        let line = ReceiptSplitLine(
            id: draft.lineID ?? UUID(),
            description: name,
            amount: amount,
            kind: draft.kind,
            assignees: draft.share == .people ? draft.assignees : [],
            extraShare: draft.share == .people && draft.assignees.isEmpty ? .excluded : draft.share,
            percent: draft.isPercent ? draft.value : nil
        )
        var result = lines
        if let index = result.firstIndex(where: { $0.id == line.id }) {
            result[index] = line
        } else {
            result.append(line)
        }
        return ReceiptSplitLogic.refreshingPercents(result)
    }

    /// Lo escrito en el campo del valor: número positivo; un % no pasa de 100. Admite coma decimal.
    static func parseValue(_ text: String, isPercent: Bool) -> Double? {
        let normalized = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(normalized), value.isFinite, value >= 0.01 else { return nil }
        if isPercent && value > 100 { return nil }
        return value
    }

    /// El valor en el campo: «10» o «12.5» para un %, «23.70» para un monto.
    static func valueText(_ value: Double, isPercent: Bool) -> String {
        guard isPercent else { return String(format: "%.2f", value) }
        let rounded = (value * 100).rounded() / 100
        return rounded == rounded.rounded() ? String(Int(rounded)) : String(format: "%g", rounded)
    }

    /// Cambiar de % a monto (o al revés) conserva lo que vale: 10 % de 237,00 son 23,70 y 23,70 son el 10 %.
    static func converted(_ value: Double, toPercent: Bool, consumptionCents: Int) -> Double {
        if toPercent {
            guard consumptionCents > 0 else { return value }
            return ((value * 100 / Double(consumptionCents)) * 100 * 100).rounded() / 100
        }
        return Double(ReceiptSplitLogic.percentCents(value, ofConsumption: consumptionCents)) / 100
    }

    /// «10 %» o «12,5 %» junto al tipo de la línea en la revisión.
    static func percentText(_ percent: Double) -> String {
        "\(percent.formatted(.number.precision(.fractionLength(0...2)))) %"
    }
}

// MARK: - Imagen para compartir

/// Qué cuenta la imagen.
nonisolated enum DividirBoletaImageKind: String, CaseIterable, Sendable {
    /// Quién le debe cuánto a quien pagó.
    case summary
    /// Además, qué le tocó a cada uno línea por línea, con los extras.
    case detailed
}

/// Los tres diseños de la tarjeta. Todos con los colores y el logo de Yala, en colores fijos.
nonisolated enum DividirBoletaImageStyle: String, CaseIterable, Sendable {
    /// Blanca con la franja índigo de Yala arriba.
    case light
    /// Índigo de Yala entero, con las personas en tarjetas.
    case brand
    /// Papel de boleta, con el logo en índigo y el subrayado rosa.
    case receipt
}

/// Los colores fijos de las tarjetas (nada de tema ni de modo oscuro: la imagen sale de la app y se ve igual en
/// cualquier teléfono). Cada pareja texto/fondo pasa AA (4,5:1): lo mide `DividirBoletaImagenTests`.
nonisolated enum DividirBoletaPalette {
    // Marca
    static let indigoDeep = "312E81"
    static let indigo = "4338CA"
    static let indigoBright = "6063F1"
    static let turquoise = "00C2CB"
    static let pink = "FF0080"

    // Clara
    static let lightBackground = "FFFFFF"
    static let lightInk = "111827"
    static let lightInkSecondary = "4B5563"
    static let lightHairline = "E5E7EB"
    static let lightAccentText = "4338CA"
    /// Lo que se lee sobre la franja índigo de arriba.
    static let onIndigo = "FFFFFF"
    static let onIndigoSecondary = "E0E7FF"

    // Yala (índigo entero)
    static let brandCard = "3B35A8"
    static let brandInkSecondary = "E0E7FF"

    // Boleta
    static let paper = "FBFAF6"
    static let paperInk = "1F2937"
    static let paperInkSecondary = "4B5563"
    static let paperAccent = "3D36B3"
    static let paperPinkText = "B0005A"
    static let paperRule = "C9C5B8"

    /// Los rellenos de las iniciales, con texto blanco encima (AA). Se asignan por orden en la boleta.
    static let avatars = ["4338CA", "B0005A", "0B6F75", "8A5200", "1D6B42", "6D28D9", "9F1239", "155E75"]

    static func avatar(at index: Int) -> String { avatars[index % avatars.count] }
}

/// Lo que pinta la tarjeta, ya en texto: la tarjeta se rasteriza fuera del árbol de la app y no puede leer
/// preferencias ni idioma (la regla 1 de `GroupShareableSummaryCard`).
nonisolated struct DividirBoletaImageContent: Equatable, Sendable {
    struct PersonRow: Equatable, Sendable, Identifiable {
        let id: String
        let name: String
        let initials: String
        let colorHex: String
        let amount: String
        /// Solo «Con detalle»: qué le tocó, una entrada por línea.
        let items: [String]
    }

    struct LineRow: Equatable, Sendable, Identifiable {
        let id: UUID
        let description: String
        let amount: String
        /// Quién la pagó, o «Entre todos».
        let who: String
    }

    let kind: DividirBoletaImageKind
    let merchant: String
    let dateText: String
    /// «A Jürgen le deben», «Ana le debe a Jürgen».
    let headline: String
    let headlineAmount: String
    /// «Pagó Carla · total S/ 260.70».
    let subtitle: String
    /// Quién le debe a quien pagó.
    let rows: [PersonRow]
    /// Solo «Con detalle»: la parte de quien pagó, que nadie le debe («La parte de Jürgen»).
    let payerLine: String?
    /// Solo «Con detalle»: las líneas de la boleta con quién las pagó.
    let lines: [LineRow]
    let footerTitle: String
    let footerSubtitle: String
}

/// Arma el contenido de la imagen. Los textos llegan de fuera (`L10n.DividirBoleta`) para que esto se pueda probar sin
/// idioma ni preferencias.
nonisolated enum DividirBoletaImageBuilder {

    /// La imagen se manda a otras personas, así que habla de quien la manda en tercera persona y con su nombre
    /// (Jürgen, 26-nov-2026: «que lo nuestro no diga "Yo", diga mi nombre»): nada de «Me deben» ni «Mi parte».
    struct Texts: Sendable {
        /// «A %@ le deben».
        let owedToOther: String
        /// «%1$@ le debe a %2$@».
        let oneOwesOther: String
        /// «Pagó %1$@ · total %2$@».
        let paidByTotal: String
        /// El nombre de quien usa la app, tal como sale en la imagen.
        let meName: String
        /// «La parte de %1$@: %2$@».
        let payerPart: String
        /// «Entre todos».
        let everyone: String
        /// «entre %d» para una línea partida.
        let sharedBy: String
        let footerTitle: String
        let footerSubtitle: String
        /// «Carla y Martín», con el idioma de la app.
        let joinNames: @Sendable ([String]) -> String
    }

    static func initials(_ name: String) -> String {
        let words = name.split(whereSeparator: \.isWhitespace)
        let letters = words.prefix(2).compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    static func make(
        kind: DividirBoletaImageKind,
        merchant: String,
        dateText: String,
        lines: [ReceiptSplitLine],
        people: [DividirBoletaPerson],
        mode: DividirBoletaMode,
        payerID: String,
        texts: Texts,
        money: (Int) -> String
    ) -> DividirBoletaImageContent? {
        guard let summary = DividirBoletaLogic.summary(lines, people: people, mode: mode, payerID: payerID),
              let payer = people.first(where: { $0.id == summary.payerID }) else { return nil }
        let name: (DividirBoletaPerson) -> String = { $0.isMe ? texts.meName : $0.name }
        let breakdown = kind == .detailed ? DividirBoletaLogic.breakdown(lines, people: people, mode: mode) : [:]
        let colorIndex = Dictionary(uniqueKeysWithValues: people.enumerated().map { ($1.id, $0) })

        func itemTexts(_ personID: String) -> [String] {
            (breakdown[personID] ?? []).map { part in
                let shared = part.sharedBy > 1 && !part.kind.isExtra
                    ? " (" + String(format: texts.sharedBy, part.sharedBy) + ")" : ""
                // Espacio duro dentro del importe: «S/» y «42.00» no se separan al partir la línea.
                return "\(part.description)\(shared) \(money(part.cents).replacingOccurrences(of: " ", with: "\u{00A0}"))"
            }
        }

        let rows = summary.debts.compactMap { debt -> DividirBoletaImageContent.PersonRow? in
            guard let person = people.first(where: { $0.id == debt.personID }) else { return nil }
            return DividirBoletaImageContent.PersonRow(
                id: person.id,
                name: name(person),
                initials: initials(name(person)),
                colorHex: DividirBoletaPalette.avatar(at: colorIndex[person.id] ?? 0),
                amount: money(debt.cents),
                items: itemTexts(person.id)
            )
        }

        let payerName = name(payer)
        let headline = rows.count == 1
            ? String(format: texts.oneOwesOther, rows[0].name, payerName)
            : String(format: texts.owedToOther, payerName)

        let payerLine: String? = kind == .detailed && summary.payerShareCents > 0
            ? String(format: texts.payerPart, payerName, money(summary.payerShareCents))
            : nil

        let effective = DividirBoletaLogic.effectiveLines(lines, mode: mode)
        let ids = people.map(\.id)
        let diners = ReceiptSplitLogic.diners(effective, memberIDs: ids, everyone: DividirBoletaLogic.everyone)
        let lineRows: [DividirBoletaImageContent.LineRow] = kind == .detailed
            ? effective.filter(\.isIncluded).map { line in
                let payers = line.kind.isExtra
                    ? (line.extraShare == .people ? ids.filter { line.assignees.contains($0) } : diners)
                    : ReceiptSplitLogic.payers(of: line, diners: diners, memberIDs: ids)
                let who = payers.count == people.count || payers.isEmpty
                    ? texts.everyone
                    : texts.joinNames(payers.compactMap { id in people.first { $0.id == id }.map(name) })
                let sign = line.kind == .discount ? "−" : ""
                return DividirBoletaImageContent.LineRow(
                    id: line.id,
                    description: line.description,
                    amount: sign + money(ReceiptSplitLogic.cents(line.amount)),
                    who: who
                )
            }
            : []

        return DividirBoletaImageContent(
            kind: kind,
            merchant: merchant,
            dateText: dateText,
            headline: headline,
            headlineAmount: money(summary.owedToPayerCents),
            subtitle: String(format: texts.paidByTotal, name(payer), money(summary.totalCents)),
            rows: rows,
            payerLine: payerLine,
            lines: lineRows,
            footerTitle: texts.footerTitle,
            footerSubtitle: texts.footerSubtitle
        )
    }
}
