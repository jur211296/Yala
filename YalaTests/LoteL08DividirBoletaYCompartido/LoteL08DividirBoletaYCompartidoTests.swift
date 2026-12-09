//
//  LoteL08DividirBoletaYCompartidoTests.swift
//  YalaTests
//
//  Lote L08 de 2.3.1 (3-dic-2026): «Dividir una boleta» y Grupos «Desde un recibo». Cinco cards, un caso cada una:
//
//  1. El chip de una línea sin asignar en Grupos decía «Entre todos» aunque solo pagaran los que participan. Ahora dice
//     «Entre los que participan», y «Entre todos» solo cuando la frase o la revisión lo dijeron.
//  2. «Nero pagó el ceviche y la chicha entre todos», sin coma, dejaba el ceviche «Entre todos»: «todos» ganaba al
//     nombre de la misma línea. Ahora el nombre gana, y el prompt le enseña a la IA esa frase.
//  3. El céntimo que sobra al repartir una línea iba siempre a la primera persona: con la boleta del barrido, Yo pagaba
//     3 céntimos más que Ana. Ahora va a quien menos céntimos de más lleva, así que difieren como mucho en 1.
//  4. Ante un empate de saldos, «quién paga a quién» salía distinto en cada apertura: el orden del `Dictionary` cambia en
//     cada proceso. Ahora el desempate es por importe en céntimos y luego por id.
//  5. Al unirte por enlace tu nombre salía sin «(tú)» hasta reabrir la app: cinco sitios leían el flag pelado.
//

import Foundation
import Testing

@testable import Yala

// MARK: - 3 · Redondeo

@Suite("L08 · El céntimo que sobra se reparte, no va siempre al primero")
struct L08RedondeoTests {
    let yo = "yo", nero = "nero", ana = "ana"

    /// La boleta del barrido (S/ 175): 11, 10, 39, el ceviche de Nero (59) y 56; todo lo demás entre los tres.
    private var boleta: [ReceiptSplitLine] {
        [
            .init(description: "Agua", amount: 11, kind: .item),
            .init(description: "Chicha", amount: 10, kind: .item),
            .init(description: "Pisco sour", amount: 39, kind: .item),
            .init(description: "Ceviche", amount: 59, kind: .item, assignees: [nero]),
            .init(description: "Arroz", amount: 56, kind: .item),
        ]
    }

    private var people: [DividirBoletaPerson] {
        [.init(id: yo, name: "Yo", isMe: true), .init(id: nero, name: "Nero"), .init(id: ana, name: "Ana")]
    }

    @Test("Con la boleta del barrido, Yo y Ana difieren como mucho en 1 céntimo y la suma es 175")
    func boletaDelBarrido() {
        let shares = DividirBoletaLogic.shareCents(boleta, people: people, mode: .byLines)
        #expect(shares == [yo: 3867, nero: 9767, ana: 3866])
        #expect(abs((shares[yo] ?? 0) - (shares[ana] ?? 0)) <= 1)
        #expect(shares.values.reduce(0, +) == 17500)
    }

    @Test("Grupos reparte igual: la misma regla en `ReceiptSplitLogic.shares`")
    func gruposReparteIgual() {
        let shares = Dictionary(uniqueKeysWithValues: ReceiptSplitLogic.shares(
            boleta, memberIDs: [yo, nero, ana], everyone: .allPeople
        ).map { ($0.memberID, ReceiptSplitLogic.cents($0.amount)) })
        #expect(shares == [yo: 3867, nero: 9767, ana: 3866])
    }

    @Test("«Con detalle» suma por persona lo mismo que «A cada uno»")
    func detalleCuadra() {
        let shares = DividirBoletaLogic.shareCents(boleta, people: people, mode: .byLines)
        let parts = DividirBoletaLogic.breakdown(boleta, people: people, mode: .byLines)
        for person in people {
            #expect(parts[person.id]?.map(\.cents).reduce(0, +) == shares[person.id], "\(person.name)")
        }
    }

    @Test("El reparto es estable: el sobrante va a quien menos lleva y, empatados, al primero")
    func evenSplitEstable() {
        var leftovers: [String: Int] = [:]
        #expect(ReceiptSplitLogic.evenSplit(100, among: [yo, nero, ana], leftovers: &leftovers) == [34, 33, 33])
        #expect(ReceiptSplitLogic.evenSplit(100, among: [yo, nero, ana], leftovers: &leftovers) == [33, 34, 33])
        #expect(ReceiptSplitLogic.evenSplit(100, among: [yo, nero, ana], leftovers: &leftovers) == [33, 33, 34])
        #expect(ReceiptSplitLogic.evenSplit(200, among: [yo, nero, ana], leftovers: &leftovers) == [67, 67, 66])
    }
}

// MARK: - 2 · Un nombre gana a «todos»

@Suite("L08 · «Nero pagó el ceviche y la chicha entre todos» sin coma")
@MainActor
struct L08NombreGanaATodosTests {
    private let members: [ReceiptPeopleMatcher.Member] = [
        .init(id: "me", name: "Yo", isCurrentUser: true),
        .init(id: "nero", name: "Nero", isCurrentUser: false),
        .init(id: "ana", name: "Ana", isCurrentUser: false),
    ]

    @Test("Si la IA junta el nombre y «todos» en una línea, gana el nombre y la línea no queda «Entre todos»")
    func nombreGana() {
        let resolution = ReceiptPeopleMatcher.resolve(["Nero", "@all"], members: members)
        #expect(resolution.memberIDs == ["nero"])
        #expect(!resolution.saysEveryone)
        let soloTodos = ReceiptPeopleMatcher.resolve(["@all"], members: members)
        #expect(soloTodos.memberIDs.isEmpty)
        #expect(soloTodos.saysEveryone)
    }

    @Test("El prompt enseña la frase sin coma y prohíbe un nombre con «@all» en la misma línea")
    func promptEnsenaLaFrase() {
        let prompt = ReceiptSplitService.shared.systemPrompt(
            currency: VisionCurrencyContext(mainCurrency: "PEN", accountCurrencies: []))
        #expect(prompt.contains(
            #""Nero pagó el ceviche y la chicha entre todos" is ceviche ["Nero"] and chicha ["@all"]"#))
        #expect(prompt.contains(#"Never put a name and "@all" on the same line."#))
    }
}

// MARK: - 1 · El rótulo del chip

@Suite("L08 · El chip sin asignar dice «Entre los que participan»")
@MainActor
struct L08RotuloTests {

    @Test("Sin asignar y sin marca: los que participan; con marca: todos; con asignados o extra: sin rótulo")
    func rotulo() {
        #expect(ReceiptSplitLine(description: "Agua", amount: 10, kind: .item).groupUnassignedLabel == .participants)
        #expect(ReceiptSplitLine(description: "Agua", amount: 10, kind: .item, saysEveryone: true)
            .groupUnassignedLabel == .everyone)
        #expect(ReceiptSplitLine(description: "Agua", amount: 10, kind: .item, assignees: ["ana"])
            .groupUnassignedLabel == nil)
        #expect(ReceiptSplitLine(description: "Propina", amount: 3, kind: .tip).groupUnassignedLabel == nil)
    }

    @Test("Los dos rótulos son textos distintos y el nuevo existe en las 16 localizaciones")
    func textos() throws {
        #expect(L10n.ReceiptSplit.unassigned(.everyone) == L10n.ReceiptSplit.everyone)
        #expect(L10n.ReceiptSplit.unassigned(.participants) == L10n.ReceiptSplit.participants)
        #expect(L10n.ReceiptSplit.participants != L10n.ReceiptSplit.everyone)
        let resources = L08Source.repoRoot.appendingPathComponent("Yala/Resources")
        let locales = try FileManager.default.contentsOfDirectory(atPath: resources.path).filter { $0.hasSuffix(".lproj") }
        #expect(locales.count >= 16)
        for locale in locales {
            let strings = try String(
                contentsOf: resources.appendingPathComponent("\(locale)/Localizable.strings"), encoding: .utf8)
            #expect(strings.contains("\"receiptSplit.review.participants\" = \""), "\(locale)")
        }
        let es = try String(
            contentsOf: resources.appendingPathComponent("es-419.lproj/Localizable.strings"), encoding: .utf8)
        #expect(es.contains("\"receiptSplit.review.participants\" = \"Entre los que participan\";"))
    }

    @Test("Cableado: el chip de Grupos lee el rótulo y el menú marca «Entre todos» solo con la marca")
    func cableado() throws {
        let src = try L08Source.code("Yala/App/Views/Groups/GroupReceiptSplitView.swift")
        #expect(src.contains("line.groupUnassignedLabel.map { L10n.ReceiptSplit.unassigned($0) }"))
        #expect(src.contains("line.isForEveryone"))
    }
}

// MARK: - 4 · Empates en «quién paga a quién»

@Suite("L08 · Un empate de saldos se desempata siempre igual")
struct L08EmpatesTests {

    /// Ana +150, Beto +50, Carla −100, Dani −100. Carla y Dani empatan como deudoras.
    private func deudas(_ orden: [Int]) -> [Debt] {
        let base = [
            Debt(fromMemberID: "carla", toMemberID: "ana", amount: 100, currencyCode: "PEN"),
            Debt(fromMemberID: "dani", toMemberID: "ana", amount: 50, currencyCode: "PEN"),
            Debt(fromMemberID: "dani", toMemberID: "beto", amount: 50, currencyCode: "PEN"),
        ]
        return orden.map { base[$0] }
    }

    private let esperado = [
        Debt(fromMemberID: "carla", toMemberID: "ana", amount: 100, currencyCode: "PEN"),
        Debt(fromMemberID: "dani", toMemberID: "ana", amount: 50, currencyCode: "PEN"),
        Debt(fromMemberID: "dani", toMemberID: "beto", amount: 50, currencyCode: "PEN"),
    ]

    @Test("Cuatro miembros con empate: siempre las mismas tres transferencias, en cualquier orden de entrada")
    func cuatroMiembros() {
        for orden in [[0, 1, 2], [2, 1, 0], [1, 0, 2], [2, 0, 1], [0, 2, 1], [1, 2, 0]] {
            #expect(DebtSimplificationService.simplify(debts: deudas(orden)) == esperado, "\(orden)")
        }
    }

    @Test("Dos saldos iguales sumados en otro orden también empatan: se comparan en céntimos")
    func centimos() {
        // 0.1 + 0.2 no es 0.3 en Double: Dani debe 0.30000000000000004 y, sin redondear a céntimos,
        // pasaba delante de Carla por el último bit.
        let debts = [
            Debt(fromMemberID: "carla", toMemberID: "ana", amount: 0.3, currencyCode: "PEN"),
            Debt(fromMemberID: "dani", toMemberID: "ana", amount: 0.1, currencyCode: "PEN"),
            Debt(fromMemberID: "dani", toMemberID: "ana", amount: 0.2, currencyCode: "PEN"),
        ]
        #expect(DebtSimplificationService.simplify(debts: debts).first?.fromMemberID == "carla")
    }

    @Test("Varias divisas salen en orden de código, no en el del `Dictionary`")
    func divisas() {
        let debts = ["USD", "EUR", "PEN"].map {
            Debt(fromMemberID: "carla", toMemberID: "ana", amount: 10, currencyCode: $0)
        }
        #expect(DebtSimplificationService.simplify(debts: debts).map(\.currencyCode) == ["EUR", "PEN", "USD"])
    }
}

// MARK: - 5 · «(tú)» tras unirse por enlace

@Suite("L08 · «(tú)» con la identidad resuelta, no con el flag")
struct L08MarcaTuTests {

    @Test("Los cinco sitios de la marca y la red de «no te puedes quitar» leen la identidad resuelta")
    func cincoSitios() throws {
        let row = try L08Source.code("Yala/App/Views/Groups/GroupMemberRow.swift")
        #expect(row.contains("if isSelf {\n                        Text(L10n.Groups.Member.you)"))
        #expect(!row.contains("if member.isCurrentUser {"))

        let editor = try L08Source.code("Yala/App/Views/Groups/GroupSplitEditorCard.swift")
        #expect(editor.contains("member.isCurrentUser || id == viewModel.currentUserMemberID"))

        let picker = try L08Source.code("Yala/App/Views/Groups/MemberPickerView.swift")
        #expect(picker.contains("GroupExpenseService.resolveAllCurrentUserMembers(from: members)"))
        #expect(picker.contains("if selfMemberIDs.contains(member.id.uuidString) {"))
        #expect(!picker.contains("if member.isCurrentUser {"))

        let invite = try L08Source.code("Yala/Services/Groups/InviteLinkService.swift")
        #expect(invite.components(
            separatedBy: "GroupExpenseService.resolveAllCurrentUserMembers(from: members)").count == 3)
        #expect(!invite.contains("if member.isCurrentUser {"))

        let service = try L08Source.code("Yala/Services/Groups/GroupService.swift")
        #expect(service.contains(
            "guard GroupExpenseService.resolveAllCurrentUserMembers(from: [member]).isEmpty else {"))
        #expect(!service.contains("guard !member.isCurrentUser else { throw GroupServiceError.cannotRemoveSelf }"))
    }

    @Test("La lista de miembros ya pasaba la unión: sigue así")
    func listaDeMiembros() throws {
        let src = try L08Source.code("Yala/App/Views/Groups/GroupMembersView.swift")
        #expect(src.contains("isSelf: member.isCurrentUser"))
        #expect(src.contains("|| myMemberIDs.contains(member.id)"))
    }
}

// MARK: - Fuente

enum L08Source {
    static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    static func code(_ path: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
    }
}
