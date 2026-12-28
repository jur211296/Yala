//
//  TuGastoDelMesWidget.swift
//  Yala
//
//  El widget «Tu gasto del mes» del Panel (cuentas 2.4, punto 3; maqueta B1, «conmutador»): dos vistas en una tarjeta,
//  «Dónde gastas» (los comercios donde más gastas este mes: compras, monto y % del gasto) y «Con qué cuenta» (de qué
//  cuenta o tarjeta salió ese gasto). Las cifras salen de `GastoDelMesCalculo`, con la regla del gasto del mes del
//  hero: las dos vistas suman lo mismo que el Panel. Se ordena y se oculta como los demás widgets de Distribución.
//
//  El cálculo recorre el historial: se hace en un `.task` con firma (no en el `body`) y solo cuando cambia algo que lo
//  mueve —lo cargado, la cifra del hero, el filtro de cuentas, la divisa o el día—.
//

import SwiftData
import SwiftUI

struct TuGastoDelMesWidget: View {
    let viewModel: PanelViewModel
    let sessionState: SessionState
    let currencyCode: String

    enum Vista: Hashable { case comercios, cuentas }

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(\.amountsHidden) private var amountsHidden

    @State private var vista: Vista = .comercios
    @State private var resultado: GastoDelMesCalculo.Resultado?

    private struct Firma: Equatable {
        let movimientos: Int
        let gastoDelHero: Double?
        let incluidas: Set<PersistentIdentifier>
        let excluidas: Set<PersistentIdentifier>
        let divisa: String
        let dia: Date
        let version: Int
    }

    private var firma: Firma {
        Firma(
            movimientos: viewModel.transactions.count,
            gastoDelHero: viewModel.heroWidget.data?.expense,
            incluidas: sessionState.selectedAccountIDs,
            excluidas: sessionState.excludedAccountIDs,
            divisa: currencyCode,
            dia: Calendar.current.startOfDay(for: .now),
            version: sessionState.dataVersion
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            cabecera
            GenericSegmentedPill(
                options: [Vista.comercios, .cuentas],
                selection: $vista,
                labelProvider: { $0 == .comercios ? L10n.Cuentas24.dondeGastas : L10n.Cuentas24.conQueCuenta },
                selectedFillColorProvider: { _ in theme.accent }
            )
            .accessibilityIdentifier("gasto_mes_selector")
            contenido
        }
        .panelCard()
        // `.contain`: el id del contenedor no pisa los de dentro (`testing.md`).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gasto_mes_widget")
        .task(id: firma) { calcular() }
    }

    private var cabecera: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            Text(L10n.Cuentas24.gastoTitulo)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.thPrimaryText)
            Spacer(minLength: 0)
            Text(L10n.Cuentas24.esteMes)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var contenido: some View {
        if let resultado {
            if resultado.estaVacio || resultado.total <= 0 {
                YalaEmptyState(
                    icon: vista == .comercios ? "storefront" : "creditcard",
                    title: L10n.Cuentas24.vacioTitulo,
                    message: vista == .comercios ? L10n.Cuentas24.vacioComercios : L10n.Cuentas24.vacioCuentas,
                    style: .widget
                )
                .accessibilityIdentifier("gasto_mes_vacio")
            } else if vista == .comercios {
                comercios(resultado)
            } else {
                cuentas(resultado)
            }
        } else {
            Color.clear.frame(height: 120)
        }
    }

    // MARK: - Dónde gastas

    private func comercios(_ r: GastoDelMesCalculo.Resultado) -> some View {
        let mayor = r.comerciosArriba.first?.monto ?? 0
        return VStack(alignment: .leading, spacing: DS.Spacing.md) {
            ForEach(Array(r.comerciosArriba.enumerated()), id: \.element.id) { indice, comercio in
                filaComercio(posicion: indice + 1, comercio, mayor: mayor, resultado: r)
            }
            let otros = r.otrosComercios
            if otros.cantidad > 0 {
                Text(L10n.Cuentas24.otrosComercios(otros.cantidad, monto: dinero(otros.monto)))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("gasto_mes_otros")
            }
            if r.comprasSinComercio > 0 || abs(r.sinComercio) >= 0.005 {
                Text(L10n.Cuentas24.sinComercio(dinero(r.sinComercio)))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("gasto_mes_sin_comercio")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gasto_mes_comercios")
    }

    private func filaComercio(
        posicion: Int, _ comercio: GastoDelMesCalculo.Comercio, mayor: Double, resultado: GastoDelMesCalculo.Resultado
    ) -> some View {
        let porcentaje = CuentasAjustes24Logica.porcentaje(
            resultado.fraccion(comercio.monto), locale: LanguageManager.resolved.locale)
        return HStack(alignment: .top, spacing: DS.Spacing.md) {
            Text(posicion.formatted())
                .font(DS.Typography.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(minWidth: 16, alignment: .leading)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                AdaptiveRowStack(spacing: DS.Spacing.sm) {
                    Text(comercio.nombre)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                } trailing: {
                    Text(dinero(comercio.monto))
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                barra(fraccion: mayor > 0 ? max(comercio.monto, 0) / mayor : 0, color: theme.accent)
                Text(L10n.Cuentas24.compras(comercio.compras, porcentaje: porcentaje))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("gasto_mes_comercio_\(posicion)")
    }

    // MARK: - Con qué cuenta

    private struct Parte: Identifiable {
        let id: String
        let nombre: String
        let color: Color
        let monto: Double
    }

    private func partes(_ r: GastoDelMesCalculo.Resultado) -> [Parte] {
        var lista = r.cuentasArriba.map {
            Parte(id: "\($0.id.hashValue)", nombre: $0.nombre, color: colorForHex($0.colorHex), monto: $0.monto)
        }
        let otras = r.otrasCuentas
        if otras.cantidad > 0 {
            lista.append(Parte(id: "otras", nombre: L10n.Cuentas24.otrasCuentas(otras.cantidad), color: .gray,
                               monto: otras.monto))
        }
        return lista
    }

    private func cuentas(_ r: GastoDelMesCalculo.Resultado) -> some View {
        let lista = partes(r)
        let positivas = lista.map { max($0.monto, 0) }.reduce(0, +)
        return VStack(alignment: .leading, spacing: DS.Spacing.md) {
            // La barra repartida: cada cuenta, su parte del gasto.
            Color.clear
                .frame(height: 12)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        HStack(spacing: 2) {
                            ForEach(lista) { parte in
                                Rectangle()
                                    .fill(parte.color)
                                    .frame(width: positivas > 0
                                           ? max(0, proxy.size.width * max(parte.monto, 0) / positivas - 2) : 0)
                            }
                        }
                    }
                }
                .clipShape(Capsule())
                .accessibilityHidden(true)
            ForEach(lista) { parte in
                HStack(spacing: DS.Spacing.sm) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(parte.color)
                        .frame(width: 10, height: 10)
                        .accessibilityHidden(true)
                    Text(parte.nombre)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: DS.Spacing.sm)
                    Text(dinero(parte.monto) + " · " + CuentasAjustes24Logica.porcentaje(
                        r.fraccion(parte.monto), locale: LanguageManager.resolved.locale))
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gasto_mes_cuentas")
    }

    // MARK: - Piezas

    private func barra(fraccion: Double, color: Color) -> some View {
        Capsule()
            .fill(Color.primary.opacity(0.08))
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(color).frame(width: proxy.size.width * min(max(fraccion, 0), 1))
                        .barraViva(fraccion)
                }
            }
            .accessibilityHidden(true)
    }

    private func dinero(_ valor: Double) -> String {
        amountsHidden ? L10n.Panel.amountHidden : appPreferences.currency(valor, currencyCode: currencyCode)
    }

    private func calcular() {
        guard let mes = GastoDelMesCalculo.mes(de: .now) else { return }
        let elegibles = GastoDelMesCalculo.cuentasElegibles(
            viewModel.accounts,
            incluidas: sessionState.selectedAccountIDs,
            excluidas: sessionState.excludedAccountIDs
        )
        let incluyeGrupos = (UserDefaults.standard.object(
            forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true
        resultado = GastoDelMesCalculo.calcular(
            movimientos: viewModel.transactions,
            mes: mes,
            cuentasElegibles: elegibles,
            divisa: currencyCode,
            ajuste: viewModel.statsAdjustment,
            incluyeGrupos: incluyeGrupos,
            converter: currencyConverter
        )
    }
}
