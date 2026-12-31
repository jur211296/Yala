//
//  MetaMovimientosSection.swift
//  Yala
//
//  «Movimientos» del detalle de una meta (PRE-45, YAL-889): qué la subió y qué la bajó. Las filas no se tocan, como en web.
//

import SwiftUI

struct MetaMovimientosSection: View {
    let movimientos: [MovimientoDeMeta]
    let divisa: String
    let cuentas: [UUID: MovimientosDeMeta.Cuenta]

    @Environment(\.yalaTheme) private var theme
    @State private var muestraTodos = false

    private var visibles: [MovimientoDeMeta] {
        muestraTodos ? movimientos : Array(movimientos.prefix(MovimientosDeMeta.aLaVista))
    }

    var body: some View {
        SectionBox(title: Metas24Text.detailMovements) {
            let filas = visibles
            ForEach(filas) { movimiento in
                fila(movimiento)
                if movimiento.id != filas.last?.id { Divider().padding(.leading, DS.Spacing.lg) }
            }
            if movimientos.count > MovimientosDeMeta.aLaVista {
                Divider().padding(.leading, DS.Spacing.lg)
                botonVerTodos
            }
        }
    }

    private func fila(_ movimiento: MovimientoDeMeta) -> some View {
        let deCuenta = movimiento.cuenta.flatMap { cuentas[$0] }
        return AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.xs) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(nombre(movimiento.tipo)).font(DS.Typography.label)
                Text([fecha(movimiento), deCuenta?.nombre].compactMap(\.self).joined(separator: " · "))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        } trailing: {
            AmountText(value: movimiento.importe, currencyCode: deCuenta?.divisa ?? divisa, font: DS.Typography.label,
                       tint: movimiento.importe > 0 ? .color(.incomeAmount) : .primary, forceSign: true)
        }
        .padding(DS.Spacing.lg)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("metas_detail_movement")
    }

    private var botonVerTodos: some View {
        Button {
            muestraTodos.toggle()
        } label: {
            Text(muestraTodos ? L10n.Action.viewLess : "\(L10n.Action.viewAll) · \(movimientos.count)")
                .font(DS.Typography.label)
                .foregroundStyle(theme.accentText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("metas_detail_movements_toggle")
    }

    private func fecha(_ movimiento: MovimientoDeMeta) -> String {
        if case .entro(let mes) = movimiento.tipo { return Metas24Text.month(mes) }
        return Metas24Text.day(movimiento.fecha)
    }

    private func nombre(_ tipo: MovimientoDeMeta.Tipo) -> String {
        switch tipo {
        case .ajuste(.agregar): Metas24Text.actionAdd
        case .ajuste(.retirar): Metas24Text.actionWithdraw
        case .ajuste(.usar): Metas24Text.actionUse
        case .ajuste(.interes): Metas24Text.interestNote
        case .ajuste(.baja): Metas24Text.movementLeft
        case .entro: Metas24Text.movementCameIn
        }
    }
}
