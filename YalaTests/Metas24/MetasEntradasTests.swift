//
//  MetasEntradasTests.swift
//  YalaTests
//
//  Qué cuenta como «lo que entra» a una cuenta de metas (Metas 2.4, `reparto_cuando: A`) y qué gastos son «Usar». Lógica
//  pura, sin SwiftData. Cada caso dice qué regla del reparto fija.
//

import Foundation
import Testing

@testable import Yala

@Suite("Metas 2.4 · lo que entra y los usos")
@MainActor
struct MetasEntradasTests {

    private let ahorros = UUID(uuidString: "00000000-0000-0000-0000-00000000C001")!
    private let otra = UUID(uuidString: "00000000-0000-0000-0000-00000000C002")!
    private let viajes = UUID(uuidString: "00000000-0000-0000-0000-00000000C003")!
    private let metaID = UUID(uuidString: "00000000-0000-0000-0000-00000000D001")!
    private let dia = Date(timeIntervalSince1970: 1_790_000_000)

    private func fila(
        _ cuenta: UUID?, _ monto: Double, ingreso: Bool = true, ajuste: String? = nil, par: String? = nil,
        ref: String? = nil, fecha: Date? = nil
    ) -> MetasEntradas.Fila {
        MetasEntradas.Fila(
            cuenta: cuenta, monto: monto, fecha: fecha ?? dia, creado: dia, esIngreso: ingreso, tipoAjuste: ajuste,
            parTransferencia: par, metaRef: ref
        )
    }

    private func entradas(_ filas: [MetasEntradas.Fila], metas: Set<UUID>? = nil) -> [MetasCalculo.Entrada] {
        MetasEntradas.entradas(filas, cuentasDeMetas: metas ?? [ahorros, viajes], hasta: dia)
    }

    @Test func unIngresoEnUnaCuentaDeMetas_entra_enCentimos() {
        let resultado = entradas([fila(ahorros, 2_000.55)])
        #expect(resultado.map(\.monto) == [200_055])
        #expect(resultado.first?.cuenta == ahorros)
    }

    @Test func unIngresoEnOtraCuenta_unGasto_yLoFuturo_noEntran() {
        let resultado = entradas([
            fila(otra, 500),
            fila(ahorros, -80, ingreso: false),
            fila(ahorros, 300, fecha: dia.addingTimeInterval(1)),
        ])
        #expect(resultado.isEmpty)
    }

    @Test func elSaldoInicial_elAjuste_yElInteresRegistrado_noSeReparten() {
        let resultado = entradas([
            fila(ahorros, 9_000, ajuste: InitialBalanceService.typeInitialBalance),
            fila(ahorros, 50, ajuste: InitialBalanceService.typeAdjustment),
            fila(ahorros, 25, ref: MetaRef.interes),
        ])
        #expect(resultado.isEmpty)
    }

    @Test func mudarTuSueldoALaCuentaDeAhorros_entra() {
        let transferencia = TransactionItem.adjustmentTypeTransfer
        let resultado = entradas([
            fila(otra, -1_000, ingreso: false, ajuste: transferencia, par: "p1"),
            fila(ahorros, 1_000, ajuste: transferencia, par: "p1"),
        ])
        #expect(resultado.map(\.monto) == [100_000])
    }

    @Test func dineroEntreDosCuentasDeMetas_noEsDineroNuevo() {
        let transferencia = TransactionItem.adjustmentTypeTransfer
        let resultado = entradas([
            fila(viajes, -400, ingreso: false, ajuste: transferencia, par: "p2"),
            fila(ahorros, 400, ajuste: transferencia, par: "p2"),
        ])
        #expect(resultado.isEmpty)
    }

    @Test func unaTransferenciaSinPar_noSeReparte() {
        let resultado = entradas([fila(ahorros, 400, ajuste: TransactionItem.adjustmentTypeTransfer)])
        #expect(resultado.isEmpty)
    }

    // MARK: - Usar

    private func meta(cuentas: [UUID]) -> MetasCalculo.Meta {
        MetasCalculo.Meta(id: metaID, objetivo: 300_000, montoMensual: 30_000, cuentas: cuentas, creada: dia)
    }

    @Test func unUsoDe380_esUnAjusteNegativoEnSuCuenta() {
        let usos = MetasEntradas.usos(
            [fila(ahorros, -380, ingreso: false, ref: MetaRef.uso(metaID))], metas: [meta(cuentas: [ahorros])], hasta: dia
        )
        let ajuste = usos[metaID]?.first
        #expect(ajuste?.tipo == .usar)
        #expect(ajuste?.monto == -38_000)
        #expect(ajuste?.cuenta == ahorros)
    }

    @Test func unUsoEnUnaCuentaQueNoEsDeLaMeta_oFuturo_noLaBaja() {
        let usos = MetasEntradas.usos(
            [
                fila(otra, -380, ingreso: false, ref: MetaRef.uso(metaID)),
                fila(ahorros, -100, ingreso: false, ref: MetaRef.uso(metaID), fecha: dia.addingTimeInterval(60)),
            ],
            metas: [meta(cuentas: [ahorros])], hasta: dia
        )
        #expect(usos[metaID] == nil)
    }

    @Test func metaRef_distingueUsoEInteres() {
        #expect(MetaRef.metaDeUso(MetaRef.uso(metaID)) == metaID)
        #expect(MetaRef.esUso(MetaRef.uso(metaID)))
        #expect(!MetaRef.esUso(MetaRef.interes))
        #expect(!MetaRef.esUso(nil))
        #expect(MetaRef.metaDeUso("uso:no-es-un-uuid") == nil)
    }
}
