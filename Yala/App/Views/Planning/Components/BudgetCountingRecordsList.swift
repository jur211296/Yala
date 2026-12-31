//
//  BudgetCountingRecordsList.swift
//  Yala
//
//  «Registros que cuentan» de las gráficas de un presupuesto (PRE-20, YAL-889): qué movimientos forman lo gastado. Los
//  filtra la categoría elegida en «Por categoría», justo encima. Sus filas no se tocan, como en Yala web.
//

import SwiftUI

struct BudgetCountingRecordsList: View {
    let budget: Budget
    let viewModel: BudgetsViewModel
    let interval: DateInterval
    /// Lo elegido en «Por categoría».
    let categoria: String?
    let subcategoria: String?

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var muestraTodos = false

    private var currencyCode: String { budget.currencyCode }

    var body: some View {
        let todos = viewModel.registrosQueCuentan(budget: budget, in: interval)
        let filtrados = RegistrosQueCuentan.filtrar(todos, categoria: categoria, subcategoria: subcategoria)
        // Un filtro sin registros en este período no filtra, como en «Por categoría».
        let hayFiltro = categoria != nil && !filtrados.isEmpty
        lista(hayFiltro ? filtrados : todos, hayFiltro: hayFiltro)
            // Cada período empieza plegado.
            .onChange(of: interval.start) { muestraTodos = false }
    }

    @ViewBuilder
    private func lista(_ registros: [RegistroQueCuenta], hayFiltro: Bool) -> some View {
        if registros.isEmpty {
            Text(L10n.Planning.BudgetCharts.recordsEmpty)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 60)
                .accessibilityIdentifier("budget_records_empty")
        } else {
            let filas = RegistrosQueCuentan.visibles(registros, hayFiltro: hayFiltro, todos: muestraTodos)
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                ForEach(filas) { registro in
                    fila(registro)
                    if registro.id != filas.last?.id { Divider() }
                }
                if !hayFiltro, registros.count > RegistrosQueCuentan.aLaVista { botonVerTodos(registros.count) }
                if registros.count > RegistrosQueCuentan.tope, hayFiltro || muestraTodos {
                    Text(L10n.Planning.BudgetCharts.recordsMore(registros.count - filas.count))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func fila(_ registro: RegistroQueCuenta) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.xs) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(registro.titulo)
                    .font(DS.Typography.body)
                    .foregroundStyle(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                Text(detalle(registro))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
            }
        } trailing: {
            VStack(alignment: .trailing, spacing: DS.Spacing.xxs) {
                AmountText(value: -registro.importe, currencyCode: currencyCode, font: DS.Typography.label,
                           isEstimate: registro.esAproximado)
                if let original = registro.original {
                    AmountText(value: original.importe, currencyCode: original.divisa,
                               font: DS.Typography.captionSmall, secondaryFont: DS.Typography.captionSmall,
                               tint: .secondary)
                }
            }
            .layoutPriority(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("budget_record_row")
    }

    private func detalle(_ registro: RegistroQueCuenta) -> String {
        let fecha = registro.fecha.formatted(.dateTime.day().month(.abbreviated).locale(AppLocale.current))
        return [fecha, registro.subcategoria, registro.cuenta].compactMap(\.self).joined(separator: " · ")
    }

    private func botonVerTodos(_ total: Int) -> some View {
        Button {
            muestraTodos.toggle()
        } label: {
            Text(muestraTodos ? L10n.Action.viewLess : "\(L10n.Action.viewAll) · \(total)")
                .font(DS.Typography.label)
                .foregroundStyle(theme.accentText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("budget_records_toggle_all")
    }
}
