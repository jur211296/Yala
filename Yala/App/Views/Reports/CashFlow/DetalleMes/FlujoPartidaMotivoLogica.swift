//
//  FlujoPartidaMotivoLogica.swift
//  Yala
//
//  Cómo se nombra la fila de la partida en el detalle del mes del flujo de caja (opción A, decisión de Jürgen del
//  6-dic-2026, card «Flujo de caja: elegir cómo se enseña la partida del mes»). La fila ya no dice «Ajustes de saldo» a
//  secas: con un solo motivo lleva su nombre («Tipo de cambio»); con varios dice «Otros movimientos del saldo» y al
//  tocarla se abre el reparto, un renglón por motivo. La cifra de la fila es siempre el total de la partida, así que la
//  suma del mes no cambia.
//
//  Lógica pura sobre la partida que ya calculó el motor (`CashFlowMonth.balanceAdjustment`): la vista solo pinta.
//

import Foundation

enum FlujoPartidaMotivoLogica {

    /// El nombre de la fila.
    enum Rotulo: Equatable {
        /// Un solo motivo se ve: la fila lleva su nombre.
        case motivo(FlujoPartidaDeSaldo.Motivo)
        /// Dos o más: «Otros movimientos del saldo», con el reparto a un toque.
        case varios
        /// Sin desglose (no hay partida, o ningún motivo llega a verse): el nombre de siempre, «Ajustes de saldo».
        case generico
    }

    /// Un renglón del reparto.
    struct Parte: Equatable {
        let motivo: FlujoPartidaDeSaldo.Motivo
        let importe: Double
    }

    static func rotulo(_ partida: FlujoPartidaDeSaldo.Partida?) -> Rotulo {
        guard let motivos = partida?.motivos, let primero = motivos.first else { return .generico }
        return motivos.count == 1 ? .motivo(primero) : .varios
    }

    /// El reparto, de mayor a menor peso (por valor absoluto); a igual peso, en el orden fijo de `Motivo`. Solo los
    /// motivos que se ven: lo que se pintaría como cero no ocupa renglón.
    static func reparto(_ partida: FlujoPartidaDeSaldo.Partida?) -> [Parte] {
        guard let partida else { return [] }
        let orden = FlujoPartidaDeSaldo.Motivo.allCases
        return partida.motivos
            .map { Parte(motivo: $0, importe: partida.importe(de: $0)) }
            .sorted { a, b in
                let pa = abs(a.importe), pb = abs(b.importe)
                if pa != pb { return pa > pb }
                return (orden.firstIndex(of: a.motivo) ?? 0) < (orden.firstIndex(of: b.motivo) ?? 0)
            }
    }

    /// El texto de la fila.
    static func texto(_ rotulo: Rotulo) -> String {
        switch rotulo {
        case .motivo(let motivo): L10n.FlujoPartidaMotivo.motivo(motivo)
        case .varios: L10n.FlujoPartidaMotivo.varios
        case .generico: L10n.FlujoDetalleMes.ajustes
        }
    }

    /// Identificador estable de un motivo: la clave de su texto y el sufijo de su identificador de accesibilidad.
    static func clave(_ motivo: FlujoPartidaDeSaldo.Motivo) -> String {
        switch motivo {
        case .ajustes: "adjustments"
        case .transferencias: "transfers"
        case .grupos: "groups"
        case .ventas: "sales"
        case .devoluciones: "refunds"
        case .prestamos: "loans"
        case .tipoDeCambio: "exchangeRate"
        }
    }
}
