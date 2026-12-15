//
//  GroupBridgeLeftoverLogic.swift
//  Yala
//
//  Qué le SOBRA al puente de Grupos en tus registros cuando una pasada suya no vio lo que ya había (bug del 2026-11-09,
//  Jürgen: gastos de grupo pagados con cuenta que dejaron un borrador «Falta: Cuenta» en la Bandeja y el «Préstamo a
//  grupos» repetido).
//
//  Cómo se llega ahí. La pasada REMOTA del puente (la que corre cuando un gasto baja por el canal de Grupos, o el
//  reintento del arranque) busca tu registro real por `splitExpenseID` y cuenta no de sistema. Si en ese instante no lo
//  ve —su fila aún no está aquí, o está sin cuenta mientras el canal personal la re-aplica—, crea el borrador «Elige
//  cuenta» (`createDraftCaseA(.remoteCreate)`) y una pata de préstamo nueva al lado de la que ya existía. Cuando el
//  registro real vuelve a verse, nadie lo arreglaba: la única limpieza (`GroupBridgeRaceCleaner`) solo corría tras un
//  import de iCloud y solo retiraba el borrador. En la nube no corría nunca, y el préstamo doble no lo quitaba nadie.
//
//  Lo que SOBRA, y nada más:
//   - Un borrador PENDIENTE de gasto de grupo que pide cuenta, creado por el puente (no el «Sí, registrar» del puente
//     apagado: `optInPersonalOnly`), de un gasto cuyo registro real con cuenta ya está aquí.
//   - Las patas de «Préstamo a grupos» del MISMO gasto, en la misma cuenta de sistema, divisa e importe, más allá de
//     una. El puente nunca crea más de una por gasto (Caso A: una `+lent`; solo grupos: una `+total`; con líneas, el
//     préstamo engorda en la misma). Se queda la MÁS NUEVA; empate, el menor `syncID`: dos dispositivos que vean las
//     mismas filas eligen la MISMA (regla de `swiftdata-cloudkit.md`, «fundir duplicados que llegan de dos dispositivos»;
//     `createdAt` viaja en los dos almacenes). La más nueva y no la más antigua porque cada pasada del puente BORRA el
//     préstamo que ve y crea otro: quedarse con el viejo podía borrar justo el que la última pasada conserva y, al llegar
//     después el borrado del viejo desde el otro dispositivo, dejar el gasto sin ninguno (review adversarial del
//     2026-11-09). Si los importes NO coinciden no se toca nada: uno sería el viejo y no se adivina cuál.
//
//  Una pata sin cuenta no cuenta para nada (ni como real ni como préstamo): es justo el estado en que la pasada remota
//  se equivoca, y aquí no se decide sobre él.
//
//  `onlyCreatedSince`: la limpieza AUTOMÁTICA solo quita lo que nació desde que se instaló el arreglo (decisión de
//  Jürgen del 2026-11-09: «solo lo nuevo»; lo de antes lo limpia la persona desde el aviso de la Bandeja, viendo qué se
//  quita). Con `nil`, todo (el aviso).
//
import Foundation

nonisolated enum GroupBridgeLeftoverLogic {

    struct Leg: Equatable {
        let expenseID: String
        /// `nil` = la pata no tiene cuenta (o no se pudo leer): no participa.
        let accountKey: String?
        let accountIsSystem: Bool
        let isLoanToGroups: Bool
        /// Patas que el puente gestiona aparte: derivadas de una línea (Grupos B) o cobradas de una venta.
        let isManagedApart: Bool
        let amount: Double
        let currencyCode: String
        let createdAt: Date
        let tiebreak: String
    }

    struct Draft: Equatable {
        let expenseID: String?
        let isPending: Bool
        let isGroupExpense: Bool
        let isOptIn: Bool
        let needsAccount: Bool
        let createdAt: Date
    }

    struct Plan: Equatable {
        var draftIndices: [Int] = []
        var legIndices: [Int] = []
        /// Gastos afectados, para contarlos en el aviso.
        var expenseIDs: Set<String> = []
        var isEmpty: Bool { draftIndices.isEmpty && legIndices.isEmpty }
    }

    static func plan(legs: [Leg], drafts: [Draft], onlyCreatedSince since: Date?) -> Plan {
        var plan = Plan()
        func isNew(_ date: Date) -> Bool { since.map { date >= $0 } ?? true }

        // Gastos con su registro real a la vista: cuenta de verdad, no de sistema, y no una pata gestionada aparte.
        let withRealRecord = Set(legs.compactMap { leg -> String? in
            guard leg.accountKey != nil, !leg.accountIsSystem, !leg.isManagedApart else { return nil }
            return leg.expenseID
        })

        for (index, draft) in drafts.enumerated() {
            guard draft.isPending, draft.isGroupExpense, !draft.isOptIn, draft.needsAccount,
                  let id = draft.expenseID, withRealRecord.contains(id), isNew(draft.createdAt) else { continue }
            plan.draftIndices.append(index)
            plan.expenseIDs.insert(id)
        }

        // Préstamos repetidos: mismo gasto, misma cuenta de sistema, misma divisa y mismo importe (al céntimo).
        struct LoanKey: Hashable { let expense: String; let account: String; let currency: String; let cents: Int64 }
        var groups: [LoanKey: [Int]] = [:]
        for (index, leg) in legs.enumerated() {
            guard let account = leg.accountKey, leg.accountIsSystem, leg.isLoanToGroups, !leg.isManagedApart,
                  leg.amount.isFinite else { continue }
            let key = LoanKey(expense: leg.expenseID, account: account, currency: leg.currencyCode,
                              cents: Int64((leg.amount * 100).rounded()))
            groups[key, default: []].append(index)
        }
        // Un gasto cuyos préstamos tienen importes distintos no se toca: no se adivina cuál es el viejo.
        let loansPerExpense = Dictionary(grouping: groups.keys, by: \.expense).mapValues(\.count)
        for (key, indices) in groups where indices.count > 1 && loansPerExpense[key.expense] == 1 {
            // El superviviente va primero: el más nuevo; empate, el menor desempate.
            let ordered = indices.sorted { a, b in
                if legs[a].createdAt != legs[b].createdAt { return legs[a].createdAt > legs[b].createdAt }
                return legs[a].tiebreak < legs[b].tiebreak
            }
            for index in ordered.dropFirst() where isNew(legs[index].createdAt) {
                plan.legIndices.append(index)
                plan.expenseIDs.insert(key.expense)
            }
        }
        plan.draftIndices.sort()
        plan.legIndices.sort()
        return plan
    }

    // MARK: - Liquidaciones (2026-12-14, tickets `wipe-division-takeover-can-cross-a-late-origin-before-the-mirror` y
    // `dormant-convergence-request-from-a-groups-only-wipe`)
    //
    // Dos dispositivos que puentean la MISMA liquidación antes de cruzarse por el espejo dejan dos patas virtuales en la
    // cuenta de sistema y, a veces, dos borradores pendientes de «¿a qué cuenta llegó?». Pasa cuando el receptor de un
    // «Vaciar datos» repone lo prometido a las 72 h y el origen repone a la vez (`GroupsRemoteWipeDivision`), y cuando la
    // convergencia de un restaurar re-puentea antes de que baje la pata restaurada. Una liquidación casi nunca se edita,
    // así que nadie la vuelve a puentear: la cuenta «Grupos» contaba el pago dos veces (opción A de Jürgen, 2026-12-08).
    //
    // Lo que SOBRA, y nada más:
    //  - Las patas de cuenta de SISTEMA de la misma liquidación, misma cuenta, divisa e importe con signo, más allá de una.
    //    El puente nunca crea más de una por liquidación (Caso C: `+importe`; Caso D: `-importe`). Se queda la más nueva;
    //    empate, el menor desempate (la misma regla que los préstamos: cada re-puente borra las patas que ve y crea otra).
    //    Si los importes no coinciden no se toca nada. Las patas de cuenta real no se tocan NUNCA: son el dinero de la
    //    persona.
    //  - Un borrador PENDIENTE de la liquidación (ni el opt-in del formulario ni un aviso de importe cambiado) si ya está
    //    resuelta —su marca de aprobación o de rechazo— o si ya tiene una pata en cuenta real: el pago ya está registrado,
    //    y aprobarlo lo contaría dos veces. Y entre dos pendientes de la misma, sobra el que no es el más nuevo.
    //
    // «Solo lo nuevo» se mide por el superviviente: la repetición nació desde `since` si el que se queda nació después.
    // Así un restaurar que trae la pata vieja de iCloud junto a la que el re-puente acaba de crear se concilia, y un par
    // que ya estaba repetido antes del arreglo se queda para quien lo mire.

    struct SettlementLeg: Equatable {
        let settlementID: String
        /// `nil` = sin cuenta (o sin hidratar): no participa.
        let accountKey: String?
        let accountIsSystem: Bool
        let amount: Double
        let currencyCode: String
        let createdAt: Date
        let tiebreak: String
    }

    struct SettlementDraft: Equatable {
        let settlementID: String?
        let status: DraftStatus
        let isOptIn: Bool
        let isAmountChangeNotice: Bool
        let createdAt: Date
        let tiebreak: String
    }

    struct SettlementPlan: Equatable {
        var legIndices: [Int] = []
        var draftIndices: [Int] = []
        var settlementIDs: Set<String> = []
        var isEmpty: Bool { legIndices.isEmpty && draftIndices.isEmpty }
    }

    static func settlementPlan(legs: [SettlementLeg], drafts: [SettlementDraft],
                               onlyCreatedSince since: Date?) -> SettlementPlan {
        var plan = SettlementPlan()
        func isNew(_ date: Date) -> Bool { since.map { date >= $0 } ?? true }
        func newestFirst(_ a: (Date, String), _ b: (Date, String)) -> Bool {
            a.0 != b.0 ? a.0 > b.0 : a.1 < b.1
        }

        // Patas virtuales repetidas.
        struct LegKey: Hashable { let settlement: String; let account: String; let currency: String; let cents: Int64 }
        var groups: [LegKey: [Int]] = [:]
        var withRealLeg = Set<String>()
        for (index, leg) in legs.enumerated() {
            guard let account = leg.accountKey else { continue }
            guard leg.accountIsSystem else { withRealLeg.insert(leg.settlementID); continue }
            guard leg.amount.isFinite else { continue }
            let key = LegKey(settlement: leg.settlementID, account: account, currency: leg.currencyCode,
                             cents: Int64((leg.amount * 100).rounded()))
            groups[key, default: []].append(index)
        }
        let keysPerSettlement = Dictionary(grouping: groups.keys, by: \.settlement).mapValues(\.count)
        for (key, indices) in groups where indices.count > 1 && keysPerSettlement[key.settlement] == 1 {
            let ordered = indices.sorted { newestFirst((legs[$0].createdAt, legs[$0].tiebreak),
                                                       (legs[$1].createdAt, legs[$1].tiebreak)) }
            guard let survivor = ordered.first, isNew(legs[survivor].createdAt) else { continue }
            plan.legIndices.append(contentsOf: ordered.dropFirst())
            plan.settlementIDs.insert(key.settlement)
        }

        // Borradores pendientes de una liquidación ya registrada, o repetidos.
        let resolved = Set(drafts.compactMap { draft -> String? in
            guard !draft.isAmountChangeNotice, draft.status != .pending else { return nil }
            return draft.settlementID
        })
        var pendingBySettlement: [String: [Int]] = [:]
        for (index, draft) in drafts.enumerated() {
            guard let id = draft.settlementID, !draft.isAmountChangeNotice, !draft.isOptIn,
                  draft.status == .pending else { continue }
            pendingBySettlement[id, default: []].append(index)
        }
        for (id, indices) in pendingBySettlement {
            if resolved.contains(id) || withRealLeg.contains(id) {
                let removable = indices.filter { isNew(drafts[$0].createdAt) }
                plan.draftIndices.append(contentsOf: removable)
                if !removable.isEmpty { plan.settlementIDs.insert(id) }
                continue
            }
            guard indices.count > 1 else { continue }
            let ordered = indices.sorted { newestFirst((drafts[$0].createdAt, drafts[$0].tiebreak),
                                                       (drafts[$1].createdAt, drafts[$1].tiebreak)) }
            guard let survivor = ordered.first, isNew(drafts[survivor].createdAt) else { continue }
            plan.draftIndices.append(contentsOf: ordered.dropFirst())
            plan.settlementIDs.insert(id)
        }
        plan.legIndices.sort()
        plan.draftIndices.sort()
        return plan
    }
}
