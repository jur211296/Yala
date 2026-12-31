//
//  ReceiptSplitLogic.swift
//  Yala
//
//  Repartir un recibo por líneas en un gasto de grupo (card «Grupos: repartir un recibo con IA», 2.3).
//
//  La IA lee las líneas del recibo y una frase de quién comió qué; esto decide, sin IA, cuánto le toca a cada uno.
//  El resultado es un gasto de grupo normal con importes exactos por persona: las líneas no se guardan.
//
//  Tres reglas que fijan los tests (`ReceiptSplitLogicTests`):
//  - Se calcula en céntimos enteros y la suma de las partes es SIEMPRE el total de lo incluido: el céntimo que sobra de
//    partir 10,00 entre tres va al primero en el orden de los miembros.
//  - Una línea de consumo sin nadie asignado es «entre todos»: en Grupos, los que aparecen en alguna línea, o todo el
//    grupo si nadie aparece; en «Dividir una boleta», todas las personas de «¿Entre quiénes?» (`ReceiptEveryone`).
//  - Propina, servicio, impuestos y descuentos NO se reparten solos (Jürgen, 2026-11-05): llegan sin incluir y la
//    persona elige cómo (`ReceiptExtraShare`).
//

import Foundation

/// Qué es una línea del recibo. Lo que no es consumo se reparte aparte (`ReceiptSplitLogic.shares`).
nonisolated enum ReceiptLineKind: String, Codable, CaseIterable, Sendable {
    case item, tip, tax, service, discount

    /// Propina, servicio, impuestos o descuento: no es de nadie en concreto y se incluye a mano.
    var isExtra: Bool { self != .item }
}

/// Cómo entra en el gasto una línea de propina, servicio, impuestos o descuento. Nace `.excluded`: Jürgen decidió que
/// no se repartan solas (2026-11-05). Para una línea de consumo no se usa.
nonisolated enum ReceiptExtraShare: String, CaseIterable, Sendable {
    /// Fuera del gasto.
    case excluded
    /// En proporción a lo que consumió cada uno de los que comen.
    case proportional
    /// A partes iguales entre los que comen.
    case equal
    /// A partes iguales entre los asignados de la línea (sin ninguno, fuera del gasto).
    case people
}

/// Entre quiénes va lo que nadie tiene asignado: una línea de consumo «entre todos» y un extra a partes iguales o en
/// proporción.
nonisolated enum ReceiptEveryone: Sendable {
    /// Los que aparecen en alguna línea de consumo; si nadie aparece, todos. Es la regla de Grupos: el grupo puede tener
    /// miembros que no estuvieron en la mesa, y un recibo no se les carga.
    case diners
    /// Todas las personas, aparezcan o no en alguna línea. Es la de «Dividir una boleta»: las personas de «¿Entre
    /// quiénes?» son las de la mesa (barrido de la 2.3, 1-dic-2026: con una sola persona nombrada, «entre todos» era
    /// esa persona y las demás quedaban en cero).
    case allPeople
}

/// El rótulo de una línea de consumo sin asignados en Grupos (`ReceiptSplitLine.groupUnassignedLabel`).
nonisolated enum ReceiptUnassignedLabel: Sendable {
    /// «Entre todos»: la persona lo dijo o lo eligió, y es todo el grupo.
    case everyone
    /// «Entre los que participan»: los que aparecen en alguna línea (o el grupo entero si no aparece nadie).
    case participants
}

/// Cómo se parte una línea de consumo entre sus asignados cuando no es a partes iguales (reparto B de «Dividir una
/// boleta», Jürgen, 21-dic-2026, tras la cena de 13).
nonisolated enum ReceiptLineSplitMode: String, CaseIterable, Sendable {
    /// Cada persona, N porciones (×1, ×2…): `values` son porciones.
    case portions
    /// Cada persona, un % de la línea: `values` en centésimas de punto (60 % = 6000) que suman `percentScale`.
    case percent
    /// Cada persona, un monto: `values` en céntimos que suman el monto de la línea.
    case amount
}

/// El reparto flexible de una línea de consumo. Es un dato opcional (`ReceiptSplitLine.split`): sin él, la línea se
/// parte a partes iguales como siempre, y así «Dividir con IA» de Grupos, que nunca lo pone, da lo mismo que antes.
/// El cálculo reparte la línea ENTERA en proporción a los valores de los asignados que siguen en la cuenta
/// (`ReceiptSplitLogic.lineParts`): si alguien sale a mitad, su parte se reparte entre los demás y el total no descuadra.
nonisolated struct ReceiptLineSplit: Equatable, Sendable {
    var mode: ReceiptLineSplitMode
    /// Por persona (id de miembro): porciones, centésimas de % o céntimos, según `mode`.
    var values: [String: Int]

    /// 100 % en centésimas de punto.
    static let percentScale = 10_000

    /// El peso de una persona. Quien no tiene valor cuenta ×1 en porciones y 0 en % o monto; un negativo, 0.
    func weight(of id: String) -> Int { max(0, values[id] ?? (mode == .portions ? 1 : 0)) }
}

/// Una línea del recibo en la revisión. `amount` siempre en positivo; un descuento resta por su `kind`.
nonisolated struct ReceiptSplitLine: Identifiable, Equatable, Sendable {
    let id: UUID
    var description: String
    var amount: Double
    var kind: ReceiptLineKind
    /// Ids de miembro (`SplitMember.id.uuidString`). En consumo, vacío = entre todos; en un extra, solo con `.people`.
    var assignees: Set<String>
    /// Solo para extras: cómo entra en el gasto.
    var extraShare: ReceiptExtraShare
    /// La frase nombró en esta línea a alguien que no es del grupo: queda «entre todos» y la revisión la marca hasta
    /// que la persona elija quién la paga.
    var needsReview: Bool
    /// Solo para extras: la línea es este % de lo consumido y su `amount` se rehace cuando cambia el consumo
    /// (`ReceiptSplitLogic.refreshingPercents`). `nil` = monto fijo, como todo lo que lee la IA.
    var percent: Double?
    /// Solo para consumo: la persona DIJO «entre todos» (la frase) o lo ELIGIÓ en la revisión. Sin asignados, la línea es
    /// de todo el grupo y no solo de los que comen (opción C de Jürgen, 1-dic-2026: en un grupo de 3, «el lomo para Ana y
    /// el agua entre todos» reparte el agua entre las tres). Sin la marca, una línea sin asignar sigue la regla de los
    /// comensales (`ReceiptEveryone.diners`). Con asignados no cuenta.
    var saysEveryone: Bool
    /// Solo para consumo con asignados: cómo se parte entre ellos si no es a partes iguales (porciones, % o monto). `nil`
    /// = partes iguales, lo de siempre. Solo lo pone la hoja de la línea de «Dividir una boleta»; Grupos no lo usa.
    var split: ReceiptLineSplit?

    init(
        id: UUID = UUID(),
        description: String,
        amount: Double,
        kind: ReceiptLineKind,
        assignees: Set<String> = [],
        extraShare: ReceiptExtraShare = .excluded,
        needsReview: Bool = false,
        percent: Double? = nil,
        saysEveryone: Bool = false,
        split: ReceiptLineSplit? = nil
    ) {
        self.id = id
        self.description = description
        self.amount = amount
        self.kind = kind
        self.assignees = assignees
        self.extraShare = extraShare
        self.needsReview = needsReview
        self.percent = percent
        self.saysEveryone = saysEveryone
        self.split = split
    }

    /// Una línea de consumo sin asignados que la persona dijo o eligió «entre todos».
    var isForEveryone: Bool { !kind.isExtra && assignees.isEmpty && saysEveryone }

    /// Qué dice el chip de una línea de consumo sin asignados en Grupos «Desde un recibo». Dicha o elegida «entre todos»
    /// es de todo el grupo y dice «Entre todos»; sin la marca va a los que participan (`ReceiptEveryone.diners`), y
    /// «Entre todos» mentía (decisión de Jürgen, 2-dic-2026: rótulo neutro, no ligado a comida). `nil` con asignados: el
    /// chip dice sus nombres.
    var groupUnassignedLabel: ReceiptUnassignedLabel? {
        guard !kind.isExtra, assignees.isEmpty else { return nil }
        return saysEveryone ? .everyone : .participants
    }

    /// Si la línea cuenta en el gasto: el consumo siempre; un extra, si la persona lo incluyó.
    var isIncluded: Bool {
        guard kind.isExtra else { return true }
        switch extraShare {
        case .excluded: return false
        case .people: return !assignees.isEmpty
        case .proportional, .equal: return true
        }
    }
}

nonisolated enum ReceiptSplitLogic {

    static func cents(_ amount: Double) -> Int { Int((abs(amount) * 100).rounded()) }

    /// Hasta dónde llega la descripción que se arma con las líneas.
    static let descriptionLimit = 60

    /// La descripción del gasto que se lleva el formulario (card 120i, barrido final de 2.3). El comercio si la IA lo leyó;
    /// si no —un gasto ESCRITO no trae comercio—, las líneas de consumo, sin repetir y cortadas con «…». Antes quedaba
    /// vacía y guardar fallaba con «Falta la descripción». Sin líneas de consumo, la primera línea que haya.
    static func expenseDescription(merchant: String?, lines: [ReceiptSplitLine]) -> String {
        let trimmedMerchant = merchant?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard trimmedMerchant.isEmpty else { return trimmedMerchant }
        var seen = Set<String>()
        let names = lines.map { ($0.kind, $0.description.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.1.isEmpty }
        let items = names.filter { $0.0 == .item }.map(\.1).filter { seen.insert($0.lowercased()).inserted }
        let text = items.isEmpty ? (names.first?.1 ?? "") : items.joined(separator: ", ")
        guard text.count > descriptionLimit else { return text }
        return String(text.prefix(descriptionLimit - 1)).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) + "…"
    }

    /// Lo que suma una línea con su signo, en céntimos: un descuento resta.
    static func signedCents(_ line: ReceiptSplitLine) -> Int {
        line.kind == .discount ? -cents(line.amount) : cents(line.amount)
    }

    /// Lo que suma el gasto: el consumo y los extras incluidos (un descuento resta). En céntimos.
    static func totalCents(_ lines: [ReceiptSplitLine]) -> Int {
        lines.filter(\.isIncluded).reduce(0) { $0 + signedCents($1) }
    }

    static func total(_ lines: [ReceiptSplitLine]) -> Double { Double(totalCents(lines)) / 100 }

    /// Lo que suman TODAS las líneas leídas, incluidas o no.
    static func readTotal(_ lines: [ReceiptSplitLine]) -> Double {
        Double(lines.reduce(0) { $0 + signedCents($1) }) / 100
    }

    /// Lo que suman las líneas leídas para compararlo con el total impreso. Si quitar alguna propina, servicio o descuento
    /// deja la suma igual al total impreso, esa suma: lo pidió la persona («suma 10 por ciento de propina», «con 20 % de
    /// descuento», el atajo de Grupos) y no venía en el recibo, así que no es un error de lectura. Si no, la suma de todas, como antes.
    ///
    /// Barrido de la 2.3 en el iPhone 14 (1-dic-2026): boleta de S/ 175 sin propina impresa y la frase pidiendo un 10 %;
    /// la revisión avisaba «el recibo dice S/ 175 y las líneas suman S/ 192.50». La IA no dice si una propina estaba
    /// impresa o la añadió por la frase, así que se prueba sin cada combinación de ellos (hasta 4 líneas:
    /// 16 sumas). Un consumo mal leído sigue avisando, porque ninguna combinación lo compensa.
    static func readTotal(_ lines: [ReceiptSplitLine], against printed: Double?) -> Double {
        let all = lines.reduce(0) { $0 + signedCents($1) }
        guard let printed else { return Double(all) / 100 }
        let target = Int((printed * 100).rounded())
        let charges = lines.filter { [.tip, .service, .discount].contains($0.kind) }.map(signedCents)
        guard all != target, !charges.isEmpty, charges.count <= maxChargesTriedAgainstPrinted else {
            return Double(all) / 100
        }
        for mask in 1..<(1 << charges.count) {
            let removed = charges.indices.filter { mask & (1 << $0) != 0 }.reduce(0) { $0 + charges[$1] }
            if all - removed == target { return Double(target) / 100 }
        }
        return Double(all) / 100
    }

    /// Hasta cuántas propinas, servicios y descuentos se prueban quitar al comparar con el total impreso.
    static let maxChargesTriedAgainstPrinted = 4

    /// Una propina o un servicio que no venía en el recibo: `percent` % del consumo, con el reparto que la persona
    /// eligió en el atajo (nunca uno por defecto: Jürgen, 2026-11-05).
    static func surcharge(
        kind: ReceiptLineKind,
        percent: Int,
        description: String,
        share: ReceiptExtraShare,
        lines: [ReceiptSplitLine]
    ) -> ReceiptSplitLine {
        let consumption = lines.filter { !$0.kind.isExtra }.reduce(0) { $0 + cents($1.amount) }
        let value = (Double(consumption) * Double(percent) / 100).rounded() / 100
        return ReceiptSplitLine(description: description, amount: value, kind: kind, extraShare: share)
    }

    /// Lo consumido (las líneas que no son extras), en céntimos: la base de una propina o un servicio en %.
    static func consumptionCents(_ lines: [ReceiptSplitLine]) -> Int {
        lines.filter { !$0.kind.isExtra }.reduce(0) { $0 + cents($1.amount) }
    }

    /// `percent` % de lo consumido, redondeado al céntimo.
    static func percentCents(_ percent: Double, ofConsumption consumption: Int) -> Int {
        Int((Double(consumption) * percent / 100).rounded())
    }

    /// Rehace el monto de los extras en % con lo consumido de ahora: si se borra o cambia un gasto, la propina del 10 %
    /// sigue siendo el 10 %.
    static func refreshingPercents(_ lines: [ReceiptSplitLine]) -> [ReceiptSplitLine] {
        guard lines.contains(where: { $0.percent != nil }) else { return lines }
        let consumption = consumptionCents(lines)
        return lines.map { line in
            guard line.kind.isExtra, let percent = line.percent else { return line }
            var copy = line
            copy.amount = Double(percentCents(percent, ofConsumption: consumption)) / 100
            return copy
        }
    }

    /// Quiénes comen: los asignados a alguna línea de consumo, en el orden de `memberIDs`. Si nadie, el grupo entero.
    /// Con `.allPeople`, o con una línea que la persona dijo «entre todos» (`isForEveryone`), todos los de `memberIDs`:
    /// esa línea la comparte todo el grupo, así que todos comen.
    static func diners(
        _ lines: [ReceiptSplitLine],
        memberIDs: [String],
        everyone: ReceiptEveryone = .diners
    ) -> [String] {
        guard everyone == .diners, !lines.contains(where: \.isForEveryone) else { return memberIDs }
        let named = Set(lines.filter { !$0.kind.isExtra }.flatMap(\.assignees))
        let ordered = memberIDs.filter { named.contains($0) }
        return ordered.isEmpty ? memberIDs : ordered
    }

    /// Quién paga una línea de consumo: sus asignados (en el orden del grupo) o, sin nadie, los que comen.
    static func payers(of line: ReceiptSplitLine, diners: [String], memberIDs: [String]) -> [String] {
        let assigned = memberIDs.filter { line.assignees.contains($0) }
        return assigned.isEmpty ? diners : assigned
    }

    /// Cuánto le toca a cada uno, en el orden de `memberIDs`, sin los que quedan a cero. La suma es el total exacto.
    /// Un total que no es positivo (descuentos mayores que el consumo) no se reparte: devuelve vacío. `everyone` dice
    /// entre quiénes va lo que nadie tiene asignado.
    static func shares(
        _ lines: [ReceiptSplitLine],
        memberIDs: [String],
        everyone: ReceiptEveryone = .diners
    ) -> [(memberID: String, amount: Double)] {
        guard !memberIDs.isEmpty, totalCents(lines) > 0 else { return [] }
        let diners = diners(lines, memberIDs: memberIDs, everyone: everyone)
        var consumed: [String: Int] = [:]
        var leftovers: [String: Int] = [:]
        for line in lines where !line.kind.isExtra {
            let payers = payers(of: line, diners: diners, memberIDs: memberIDs)
            for (id, part) in zip(payers, lineParts(line, payers: payers, leftovers: &leftovers)) {
                consumed[id, default: 0] += part
            }
        }
        var result = consumed
        for line in lines where line.kind.isExtra && line.isIncluded {
            let value = signedCents(line)
            let targets: [String]
            let parts: [Int]
            switch line.extraShare {
            case .excluded:
                continue
            case .proportional:
                targets = diners
                parts = proportionalSplit(value, weights: diners.map { consumed[$0] ?? 0 })
            case .equal:
                targets = diners
                parts = evenSplit(value, among: diners, leftovers: &leftovers)
            case .people:
                targets = memberIDs.filter { line.assignees.contains($0) }
                parts = evenSplit(value, among: targets, leftovers: &leftovers)
            }
            for (id, part) in zip(targets, parts) { result[id, default: 0] += part }
        }
        return memberIDs.compactMap { id in
            guard let value = result[id], value != 0 else { return nil }
            return (id, Double(value) / 100)
        }
    }

    /// Parte `total` céntimos en `parts` trozos que se diferencian como mucho en uno; los de más, a los primeros.
    static func evenSplit(_ total: Int, parts: Int) -> [Int] {
        guard parts > 0 else { return [] }
        let magnitude = abs(total)
        let base = magnitude / parts
        let remainder = magnitude - base * parts
        let split = (0..<parts).map { base + ($0 < remainder ? 1 : 0) }
        return total < 0 ? split.map { -$0 } : split
    }

    /// Como `evenSplit(_:parts:)`, pero el céntimo que sobra ROTA a lo largo de la boleta: va a quien menos céntimos de
    /// más lleva hasta ahora (`leftovers`, que se actualiza) y, en empate, al primero de `ids`. Con el reparto línea a línea
    /// de antes, el sobrante iba siempre a los primeros y en cuatro líneas «Entre todos» la última persona pagaba 3 céntimos
    /// menos que la primera por lo mismo (barrido de la 2.3, 1-dic-2026). Así la diferencia entre dos personas que comparten
    /// las mismas líneas no pasa de un céntimo. Es estable: depende solo del orden de las líneas y de las personas. Un total
    /// negativo (un descuento) no rota: un céntimo de descuento de más no es un céntimo que se paga.
    static func evenSplit(_ total: Int, among ids: [String], leftovers: inout [String: Int]) -> [Int] {
        guard total > 0, !ids.isEmpty else { return evenSplit(total, parts: ids.count) }
        let base = total / ids.count
        let remainder = total - base * ids.count
        var split = Array(repeating: base, count: ids.count)
        let receivers = ids.indices
            .sorted { lhs, rhs in
                let left = leftovers[ids[lhs], default: 0]
                let right = leftovers[ids[rhs], default: 0]
                return left == right ? lhs < rhs : left < right
            }
            .prefix(remainder)
        for index in receivers {
            split[index] += 1
            leftovers[ids[index], default: 0] += 1
        }
        return split
    }

    /// Lo que le toca a cada pagador de una línea de consumo, en el orden de `payers`. Sin reparto flexible (o sin
    /// asignados: va «entre todos»), partes iguales con el céntimo que rota; con él, en proporción a las porciones, el %
    /// o los montos de los pagadores que siguen en la cuenta. Lo usan `shares` y el detalle de la imagen
    /// (`DividirBoletaLogic.breakdown`): los dos parten igual cada línea.
    static func lineParts(_ line: ReceiptSplitLine, payers: [String], leftovers: inout [String: Int]) -> [Int] {
        let amount = cents(line.amount)
        guard let split = line.split, !line.kind.isExtra, !line.assignees.isEmpty else {
            return evenSplit(amount, among: payers, leftovers: &leftovers)
        }
        return weightedSplit(amount, among: payers, weights: payers.map(split.weight(of:)), leftovers: &leftovers)
    }

    /// Parte `total` céntimos en proporción a `weights`, todo en enteros. Cada uno recibe la parte entera de lo suyo; los
    /// céntimos que faltan van de a uno a quien más fracción perdió y, en empate, a quien menos céntimos de más lleva en
    /// la boleta (`leftovers`, que se actualiza) y luego al primero. Con pesos iguales da lo mismo que
    /// `evenSplit(_:among:leftovers:)`. Un peso 0 no recibe nada; si todos son 0, partes iguales.
    static func weightedSplit(_ total: Int, among ids: [String], weights: [Int], leftovers: inout [String: Int]) -> [Int] {
        let sum = weights.reduce(0, +)
        guard total > 0, !ids.isEmpty, weights.count == ids.count, sum > 0 else {
            return evenSplit(total, among: ids, leftovers: &leftovers)
        }
        var parts = weights.map { total * $0 / sum }
        let remainders = weights.map { (total * $0) % sum }
        let missing = total - parts.reduce(0, +)
        let receivers = ids.indices
            .filter { weights[$0] > 0 }
            .sorted { lhs, rhs in
                if remainders[lhs] != remainders[rhs] { return remainders[lhs] > remainders[rhs] }
                let left = leftovers[ids[lhs], default: 0]
                let right = leftovers[ids[rhs], default: 0]
                return left == right ? lhs < rhs : left < right
            }
            .prefix(missing)
        for index in receivers {
            parts[index] += 1
            leftovers[ids[index], default: 0] += 1
        }
        return parts
    }

    /// Reparte `total` céntimos en proporción a `weights` por el mayor resto: la suma es exactamente `total`.
    /// Sin pesos (nadie consumió nada), a partes iguales.
    static func proportionalSplit(_ total: Int, weights: [Int]) -> [Int] {
        let sum = weights.reduce(0, +)
        guard sum > 0 else { return evenSplit(total, parts: weights.count) }
        let magnitude = abs(total)
        let exact = weights.map { Double(magnitude) * Double($0) / Double(sum) }
        var parts = exact.map { Int($0.rounded(.down)) }
        let missing = magnitude - parts.reduce(0, +)
        let order = exact.indices.sorted { lhs, rhs in
            let left = exact[lhs] - exact[lhs].rounded(.down)
            let right = exact[rhs] - exact[rhs].rounded(.down)
            return left == right ? lhs < rhs : left > right
        }
        for index in order.prefix(missing) { parts[index] += 1 }
        return total < 0 ? parts.map { -$0 } : parts
    }

    /// Un descuento incluido puede dejar a alguien por debajo de cero (Ana consumió 10 y el descuento a partes
    /// iguales le resta 15). El formulario no admite partes negativas, así que la revisión no deja usar ese reparto.
    static func hasNegativeShare(_ lines: [ReceiptSplitLine], memberIDs: [String]) -> Bool {
        shares(lines, memberIDs: memberIDs).contains { $0.amount < 0 }
    }

    /// La plantilla del formulario de gasto de grupo: reparto exacto por persona y el total del recibo.
    /// `nil` si no hay nada que repartir o si alguien queda en negativo.
    static func template(
        lines: [ReceiptSplitLine],
        memberIDs: [String],
        currencyCode: String,
        description: String,
        date: Date
    ) -> GroupExpensePrefillTemplate? {
        let parts = shares(lines, memberIDs: memberIDs)
        guard !parts.isEmpty, !parts.contains(where: { $0.amount < 0 }) else { return nil }
        var values: [UUID: Double] = [:]
        var participants: [UUID] = []
        for part in parts {
            guard let uuid = UUID(uuidString: part.memberID) else { continue }
            participants.append(uuid)
            values[uuid] = part.amount
        }
        guard !participants.isEmpty else { return nil }
        return GroupExpensePrefillTemplate(
            totalAmount: total(lines),
            currencyCode: currencyCode,
            splitType: .exact,
            participantIDs: participants,
            values: values,
            description: description,
            accountPrefill: nil,
            date: date,
            subcategory: nil
        )
    }
}

// MARK: - Nombres de la frase → miembros

/// De los nombres de la frase a las personas de la boleta, por dos vías:
/// 1. **La IA eligió** (`assigned`, YAL-908, Jürgen, 30-dic-2026): los nombres de la boleta viajaron con la frase y ella
///    reconoce por sonido, apodo o contexto. Aquí solo se comprueba que cada nombre esté en la lista; uno inventado no casa
///    con nadie y la línea queda para elegir.
/// 2. **El respaldo**: sin red, sin permiso para mandar los nombres o con un gateway anterior, la IA solo copia los nombres
///    tal como están en la frase («Ana», «yo», «todos») y la persona la elige `match` con sus reglas fijas. Ahí los nombres
///    de la boleta no salen del teléfono.
///
/// No se recuerda ninguna elección entre boletas (Jürgen: «Nada de recordar»).
nonisolated enum ReceiptPeopleMatcher {
    /// Quien habla («yo», «me», «I»): la IA lo devuelve así.
    static let meToken = "@me"
    /// «Todos», «entre todos»: la línea es de todos los que comen.
    static let allToken = "@all"
    /// «?Pedro»: la IA oyó a alguien que no está en la lista, o que puede ser dos personas.
    static let unsureMark = "?"

    struct Member: Equatable, Sendable {
        let id: String
        let name: String
        let isCurrentUser: Bool
    }

    struct Resolution: Equatable, Sendable {
        var memberIDs: Set<String>
        /// Nombres de la frase que no casan con nadie del grupo (o con más de uno): la revisión los enseña.
        var unmatched: [String]
        /// La frase dijo «todos» (`@all`) para esta línea (`ReceiptSplitLine.saysEveryone`).
        var saysEveryone = false
    }

    /// Lo que eligió la IA si vino; si no, el respaldo sobre `people`. Una lista vacía con nombres en `people` es una
    /// respuesta a medias y también va al respaldo.
    static func resolve(assigned: [String]?, people: [String], members: [Member]) -> Resolution {
        let chosen = (assigned ?? []).map(cleaned).filter { !$0.isEmpty }
        guard !chosen.isEmpty else { return resolve(people, members: members) }
        var resolution = Resolution(memberIDs: [], unmatched: [])
        var everyone = false
        for entry in chosen {
            if entry == allToken {
                everyone = true
            } else if entry == meToken {
                if let me = members.first(where: \.isCurrentUser) { resolution.memberIDs.insert(me.id) }
            } else if entry.hasPrefix(unsureMark) {
                let said = cleaned(String(entry.dropFirst(unsureMark.count)))
                resolution.unmatched.append(said.isEmpty ? entry : said)
            } else {
                // Igualdad, no parecido: la IA ya reconoció el sonido, y un nombre que no es de la lista se lo inventó. Dos
                // personas con el mismo nombre tampoco se distinguen.
                let same = members.filter { fold(cleaned($0.name)) == fold(entry) }
                if same.count == 1 {
                    resolution.memberIDs.insert(same[0].id)
                } else {
                    resolution.unmatched.append(entry)
                }
            }
        }
        resolution.saysEveryone = everyone && resolution.memberIDs.isEmpty
        return resolution
    }

    /// El nombre en una línea y sin espacios de más: así viaja y así se compara al volver.
    static func cleaned(_ name: String) -> String {
        name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func resolve(_ names: [String], members: [Member]) -> Resolution {
        var resolution = Resolution(memberIDs: [], unmatched: [])
        var everyone = false
        for raw in names {
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            if name == allToken {
                everyone = true
            } else if name == meToken {
                if let me = members.first(where: \.isCurrentUser) { resolution.memberIDs.insert(me.id) }
            } else if let id = match(name, in: members) {
                resolution.memberIDs.insert(id)
            } else {
                resolution.unmatched.append(name)
            }
        }
        // Un nombre de la línea gana a «todos» (card del barrido de la 2.3, 1-dic-2026): en «Nero pagó el ceviche y la chicha
        // entre todos», sin coma, la IA puede devolver [Nero, @all] para el ceviche, y con «todos» ganando el ceviche quedaba
        // «Entre todos». «Todos» solo manda cuando la línea no nombra a nadie del grupo.
        resolution.saysEveryone = everyone && resolution.memberIDs.isEmpty
        return resolution
    }

    /// Un solo miembro o ninguno. Por orden: el nombre completo igual, la primera palabra igual a la primera del miembro y,
    /// si nada de eso casa, un parecido tolerante (`ReceiptNameTolerance`) que solo vale con una sola candidata.
    static func match(_ name: String, in members: [Member]) -> String? {
        if let id = matchWithoutArticle(name, in: members) { return id }
        // «el negro», «la Carla»: la IA copia lo dicho con su artículo (medido contra staging el 30-nov-2026, QA guiado
        // de la 2.3 build 13) y la primera palabra era el artículo. Si con él no casa, se prueba sin él.
        let words = fold(name).split(separator: " ")
        guard words.count > 1, articles.contains(String(words[0])) else { return nil }
        return matchWithoutArticle(words.dropFirst().joined(separator: " "), in: members)
    }

    /// Artículos que pueden ir delante de un nombre en los idiomas de la app (ya plegados).
    static let articles: Set<String> = ["el", "la", "los", "las", "o", "a", "os", "as", "il", "lo", "le", "les", "der",
                                        "die", "das", "the", "de", "het"]

    private static func matchWithoutArticle(_ name: String, in members: [Member]) -> String? {
        let wanted = fold(name)
        let exact = members.filter { fold($0.name) == wanted }
        if exact.count == 1 { return exact[0].id }
        guard exact.isEmpty, let firstWanted = wanted.split(separator: " ").first else { return nil }
        let byFirst = members.filter { fold($0.name).split(separator: " ").first == firstWanted }
        if byFirst.count == 1 { return byFirst[0].id }
        guard byFirst.isEmpty else { return nil }
        let similar = members.filter { member in
            guard let firstMember = fold(member.name).split(separator: " ").first else { return false }
            return ReceiptNameTolerance.isSamePerson(said: String(firstWanted), member: String(firstMember))
        }
        return similar.count == 1 ? similar[0].id : nil
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Nombres parecidos

/// Cuándo un nombre de la frase es la misma persona que uno de la lista aunque no se escriba igual (encargo del
/// 29-nov-2026: «Nero» en la lista y «Negro» en lo dictado no se asociaban). La IA copia el nombre tal como lo oyó o lo
/// leyó; en el respaldo, cuando la IA no eligió a la persona (`ReceiptPeopleMatcher`), se acepta:
/// - un apodo o diminutivo común del mismo nombre («Pepe» y «José», «Nacho» e «Ignacio»);
/// - el diminutivo con -ito/-ita («Anita» y «Ana», «Carlitos» y «Carlos»), sin cruzar el género («Danielito» no es Daniela);
/// - una letra de diferencia (dos desde ocho letras) tras igualar lo que suena igual (h muda, b/v, s/z/c, ll/y, k/c/qu),
///   con la misma inicial y al menos cuatro letras.
/// Y se rechazan las parejas que solo cambian el género («Mario» y «María», «Luis» y «Luisa», «Juan» y «Juana»): son
/// personas distintas. Recibe palabras ya plegadas (`ReceiptPeopleMatcher.fold`), una por lado.
nonisolated enum ReceiptNameTolerance {

    static func isSamePerson(said: String, member: String) -> Bool {
        guard !said.isEmpty, !member.isEmpty, said != member else { return said == member && !said.isEmpty }
        if isGenderPair(said, member) { return false }
        if shareNickname(said, member) { return true }
        if isDiminutive(said, of: member) || isDiminutive(member, of: said) { return true }
        return isTypo(said, member)
    }

    // MARK: Apodos

    /// Nombre → apodos y diminutivos comunes (todo plegado: sin tildes ni mayúsculas).
    static let nicknames: [String: [String]] = [
        "jose": ["pepe", "pepito", "chepe"],
        "francisco": ["paco", "pancho", "curro", "fran"],
        "francisca": ["paca", "pancha", "fran"],
        "ignacio": ["nacho"],
        "luis": ["lucho", "luchito"],
        "antonio": ["tono", "tonio", "toni", "tony"],
        "guillermo": ["memo", "guille"],
        "eduardo": ["lalo", "edu"],
        "rosario": ["charo", "chayo"],
        "guadalupe": ["lupe", "lupita"],
        "concepcion": ["concha", "conchi", "conchita"],
        "alejandro": ["alex", "ale"],
        "alejandra": ["alex", "ale"],
        "sofia": ["sofi"],
        "carolina": ["caro"],
        "daniel": ["dani"],
        "daniela": ["dani"],
        "gabriel": ["gabi"],
        "gabriela": ["gabi"],
        "valeria": ["vale"],
        "valentina": ["vale", "valen"],
        "matias": ["mati"],
        "nicolas": ["nico"],
        "rafael": ["rafa"],
        "santiago": ["santi"],
        "sebastian": ["seba", "sebas"],
        "tomas": ["tomi"],
        "manuel": ["manolo", "manu"],
        "enrique": ["quique", "kike"],
        "jesus": ["chucho", "chuy"],
        "federico": ["fede"],
        "javier": ["javi"],
        "gonzalo": ["gonza"],
        "micaela": ["mica"],
        "florencia": ["flor"],
        "agustin": ["agus"],
        "agustina": ["agus"],
        "rodrigo": ["rodri"],
        "miguel": ["migue"],
        "fernando": ["fer", "nando"],
        "fernanda": ["fer"],
        "roberto": ["beto", "rober"],
        "alberto": ["beto"],
        "humberto": ["beto"],
        "patricia": ["paty", "pati"],
        "mercedes": ["meche"],
        "isabel": ["isa", "chabela"],
        "margarita": ["marga"],
        "victoria": ["vicky", "vicki"],
        "cristina": ["cris"],
        "cristian": ["cris"],
        "christopher": ["chris"],
        "michael": ["mike"],
        "william": ["will", "bill"],
        "robert": ["rob", "bob"],
        "james": ["jim", "jimmy"],
        "elizabeth": ["liz", "beth"],
        "katherine": ["kate", "katie"],
        "jennifer": ["jen", "jenny"],
    ]

    /// Palabra → nombres a los que pertenece (el nombre mismo incluido).
    private static let nicknameIndex: [String: Set<String>] = {
        var index: [String: Set<String>] = [:]
        for (name, list) in nicknames {
            index[name, default: []].insert(name)
            for nick in list { index[nick, default: []].insert(name) }
        }
        return index
    }()

    static func shareNickname(_ lhs: String, _ rhs: String) -> Bool {
        guard let left = nicknameIndex[lhs], let right = nicknameIndex[rhs] else { return false }
        return !left.isDisjoint(with: right)
    }

    // MARK: Diminutivos

    private static let maleSuffixes = ["citos", "cito", "itos", "ito"]
    private static let femaleSuffixes = ["citas", "cita", "itas", "ita"]

    /// «Anita» de «Ana», «Carlitos» de «Carlos», «Carmencita» de «Carmen»: la raíz del diminutivo es la del nombre sin su
    /// última vocal (o su -os/-as). Un diminutivo masculino no es de un nombre que acaba en «a», ni uno femenino de uno
    /// que acaba en «o».
    static func isDiminutive(_ word: String, of name: String) -> Bool {
        for (suffixes, forbidden) in [(maleSuffixes, ["a"]), (femaleSuffixes, ["o", "os"])] {
            guard let suffix = suffixes.first(where: { word.hasSuffix($0) }) else { continue }
            let stem = String(word.dropLast(suffix.count))
            guard stem.count >= 2, !forbidden.contains(where: { name.hasSuffix($0) }) else { return false }
            return stem == root(of: name)
        }
        return false
    }

    private static func root(of name: String) -> String {
        for ending in ["os", "as"] where name.hasSuffix(ending) && name.count > 3 { return String(name.dropLast(2)) }
        if let last = name.last, "aeiou".contains(last), name.count > 2 { return String(name.dropLast()) }
        return name
    }

    // MARK: Erratas y lo que suena igual

    /// «Mario»/«María», «Luis»/«Luisa»: solo cambia la vocal del final entre a y o, o uno es el otro con una «a» de más.
    static func isGenderPair(_ lhs: String, _ rhs: String) -> Bool {
        if lhs + "a" == rhs || rhs + "a" == lhs { return true }
        guard lhs.count == rhs.count, lhs.count > 1, lhs.dropLast() == rhs.dropLast(),
              let left = lhs.last, let right = rhs.last else { return false }
        return Set([left, right]) == Set(["a", "o"])
    }

    static func isTypo(_ lhs: String, _ rhs: String) -> Bool {
        let left = sound(lhs)
        let right = sound(rhs)
        if left == right { return true }
        let longest = max(left.count, right.count)
        guard min(lhs.count, rhs.count) >= 4, left.first == right.first else { return false }
        let allowed = longest >= 8 ? 2 : 1
        return editDistance(left, right, limit: allowed) <= allowed
    }

    /// Iguala lo que en español suena igual y quita letras dobles: «Jéssica» y «Yesica» quedan a una letra.
    static func sound(_ word: String) -> String {
        var text = word
        for (from, to) in [("ch", "x"), ("ll", "y"), ("j", "y"), ("qu", "k"), ("ce", "se"), ("ci", "si"), ("h", ""), ("v", "b"), ("z", "s"),
                           ("c", "k"), ("w", "gu")] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        var result = ""
        for character in text where character != result.last { result.append(character) }
        return result
    }

    /// Distancia de edición (inserción, borrado, cambio), cortada en `limit + 1`.
    static func editDistance(_ lhs: String, _ rhs: String, limit: Int) -> Int {
        let a = Array(lhs)
        let b = Array(rhs)
        guard abs(a.count - b.count) <= limit else { return limit + 1 }
        var previous = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in stride(from: 1, through: b.count, by: 1) {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            previous = current
        }
        return previous[b.count]
    }
}
