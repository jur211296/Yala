//
//  FlujoParaMetasSeccion.swift
//  Yala
//
//  «Para metas» en el detalle del mes del Flujo de caja (Metas 2.4, `metas_flujo: A`): la línea con lo que apartan tus
//  metas, lo que te queda después y «Llegas a <meta>.» en el mes en que llega. Tocar la línea abre Metas. Resta solo
//  aquí: el hero y el saldo proyectado siguen contando el dinero apartado, que no sale de la cuenta.
//

import SwiftData
import SwiftUI

struct FlujoParaMetasSeccion: View {
    let month: CashFlowMonth
    let currencyCode: String

    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    @State private var resumen: MetasEnFlujo.Mes?
    /// Solo para saber si hay metas: sin ninguna, la sección no ocupa nada y el mes se pinta como antes de 2.4.
    @Query(filter: #Predicate<SavingsGoal> { !$0.isArchived }) private var metas: [SavingsGoal]

    var body: some View {
        if !metas.isEmpty {
            // El `onAppear` no puede colgar de un contenido que empieza vacío: nunca correría (regla de `swiftui-ds.md`).
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                if let resumen {
                    if resumen.paraMetas > 0.004 {
                        NavigationLink {
                            MetasListView()
                                .navigationTitle(Metas24Text.chipMetas)
                        } label: {
                            fila(resumen)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("cashflow_goals_line")
                    }
                    ForEach(resumen.llegan, id: \.self) { nombre in
                        Label(Metas24Text.cashFlowArrives(nombre), systemImage: "checkmark.circle.fill")
                            .font(DS.Typography.caption)
                            .foregroundStyle(theme.accentText)
                            .accessibilityIdentifier("cashflow_goals_arrives")
                    }
                } else {
                    // Marcador de 1 pt mientras no hay respuesta: es lo que aparece y dispara la carga (molde de
                    // `GroupNotificationsOptInCard`).
                    Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
                }
            }
            .onAppear(perform: cargar)
            .onChange(of: month.monthKey) { _, _ in cargar() }
            .onChange(of: month.netFlow) { _, _ in cargar() }
            .onChange(of: sessionState.dataVersion) { _, _ in cargar() }
        }
    }

    private func fila(_ resumen: MetasEnFlujo.Mes) -> some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            Image(systemName: "target")
                .font(DS.Typography.label)
                .foregroundStyle(theme.onAccent)
                .frame(width: 40, height: 40)
                .background(Circle().fill(theme.accent))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                AdaptiveRowStack {
                    Text(Metas24Text.cashFlowLine)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(theme.primaryText)
                } trailing: {
                    AmountText(value: -resumen.paraMetas, currencyCode: currencyCode,
                               font: DS.Typography.headline.monospacedDigit(), isEstimate: resumen.aproximado)
                }
                Text(Metas24Text.cashFlowAfter(
                    appPreferences.currency(resumen.despues, currencyCode: currencyCode, forceFullPrecision: true,
                                            isEstimate: resumen.despuesAproximado)))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Image(systemName: "chevron.right")
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(DS.Spacing.lg)
        .contentShape(Rectangle())
        .solidCard()
        .accessibilityElement(children: .combine)
    }

    private func cargar() {
        let foto = MetasServicio.leer(context: modelContext).foto
        let converter = CurrencyConverter.shared
        let divisa = currencyCode
        resumen = MetasEnFlujo.mes(
            month.date, neto: month.netFlow, foto: foto, divisa: divisa,
            convertir: { valor, desde in
                let convertido = converter.convertCheckedWithLatestRate(Decimal(valor), from: desde, to: divisa)
                return MetasEnFlujo.Conversion(valor: NSDecimalNumber(decimal: convertido.amount).doubleValue,
                                               exacta: convertido.quality.isExact)
            })
    }
}
