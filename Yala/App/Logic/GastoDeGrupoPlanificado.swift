//
//  GastoDeGrupoPlanificado.swift
//  Yala
//
//  YAL-705: un cargo del banco frente a un gasto de grupo planificado. El borrador de la Bandeja lleva tu cuota
//  (S/ 44.50) y el banco cobra el total (S/ 89.90): se compara contra el total y, al unir, la cuota se recalcula. Puro.
//  El total real no se guarda aparte: es el importe que manda entre lo que el borrador absorbió (`InboxJoinRecord`).
//

import Foundation

nonisolated struct GastoDeGrupoPlanificado: Codable, Equatable, Sendable {
    /// El total planificado del gasto, sin signo.
    let total: Double
    let currencyCode: String
    /// Reparto en montos exactos: la cuota no se recalcula sola, la ajusta la persona en el formulario.
    let isExact: Bool

    /// El total real en la moneda del gasto, sin signo, o `nil` si el cargo vino en otra (entonces mandan los planificados).
    /// Una moneda que la fuente no dijo se toma por la del gasto: la persona ya confirmó la pareja.
    func realTotal(from money: InboxMatchLogic.Money) -> Double? {
        guard money.amount != 0 else { return nil }
        if let currency = money.currencyCode, !currency.isEmpty, currency.uppercased() != currencyCode.uppercased() {
            return nil
        }
        return abs(money.amount)
    }

    /// Tu cuota, sin signo, cuando el total pasa a ser `realTotal`: la misma proporción, al céntimo.
    func share(planned: Double, realTotal: Double?) -> Double {
        let planned = abs(planned)
        guard let realTotal, !isExact, total > 0 else { return planned }
        return (realTotal * planned / total * 100).rounded() / 100
    }
}

extension InboxJoinRecord {
    /// El total real de un gasto de grupo planificado que ya absorbió un cargo, sin signo.
    nonisolated var groupRealTotal: Double? {
        guard let holderGroup,
              let money = InboxJoinLogic.consumption(holderID: UUID(), record: self, fallbackDate: .distantPast)?.resolved.money
        else { return nil }
        return holderGroup.realTotal(from: money)
    }

    /// Los importes, sin signo, de los cargos que ya se unieron a este gasto de grupo en su moneda.
    nonisolated var groupConfirmedAmounts: [Double] {
        guard let holderGroup else { return [] }
        return members.compactMap { member in
            member.fields.amount.flatMap {
                holderGroup.realTotal(from: InboxMatchLogic.Money(amount: $0, currencyCode: member.facts.currencyCode))
            }
        }
    }
}
