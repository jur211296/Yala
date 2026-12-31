//
//  ExchangeRatesSheet.swift
//  Yala
//
//  Sheet for viewing all exchange rates relative to the preferred currency.
//

import SwiftData
import SwiftUI

/// Cómo se reparte la tabla de tasas (PANEL-51): «Tus monedas» arriba y las demás por continente, sin repetir ninguna, como en la web.
nonisolated enum ExchangeRatesGroupsLogic {
    typealias Group = (continent: Continent, currencies: [CurrencyCode])

    /// Las secundarias y las de las cuentas que suman en el saldo, sin la principal.
    static func yours(secondary: [String], accountCurrencies: [String], preferred: CurrencyCode) -> Set<CurrencyCode> {
        Set((secondary + accountCurrencies).compactMap { CurrencyCode(rawValue: $0.uppercased()) }).subtracting([preferred])
    }

    /// `yours` conserva el orden por nombre. Un continente que se queda sin ninguna no sale.
    static func split(
        _ groups: [Group], yours: Set<CurrencyCode>, preferred: CurrencyCode, name: (CurrencyCode) -> String, matches: (CurrencyCode) -> Bool
    ) -> (yours: [CurrencyCode], rest: [Group]) {
        let mine = groups.flatMap(\.currencies).filter { yours.contains($0) && $0 != preferred && matches($0) }
            .sorted { name($0).localizedCaseInsensitiveCompare(name($1)) == .orderedAscending }
        let rest = groups.compactMap { group -> Group? in
            let currencies = group.currencies.filter { $0 != preferred && !yours.contains($0) && matches($0) }
            return currencies.isEmpty ? nil : (continent: group.continent, currencies: currencies)
        }
        return (mine, rest)
    }
}

struct ExchangeRatesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(ExchangeRateService.self) private var exchangeRateService
    @Environment(AppPreferences.self) private var appPreferences
    @Query private var accounts: [Account]

    let preferredCurrency: CurrencyCode

    /// UX 2.2 · L16-4: buscador arriba. Son 54 divisas y la persona viene a mirar una.
    @State private var searchText = ""

    /// All currencies except the preferred one: las tuyas y, detrás, las demás por continente (filtradas por el buscador).
    private var availableCurrencies: (yours: [CurrencyCode], rest: [ExchangeRatesGroupsLogic.Group]) {
        ExchangeRatesGroupsLogic.split(
            CurrencyCode.groupedByContinent,
            yours: ExchangeRatesGroupsLogic.yours(
                secondary: appPreferences.secondaryCurrencies,
                accountCurrencies: accounts.filter(\.sumsInBalance).map(\.currencyCode),
                preferred: preferredCurrency
            ),
            preferred: preferredCurrency,
            name: { currencyInfo(for: $0).name },
            matches: { currency in
                let info = currencyInfo(for: currency)
                return ExchangeRateRowLogic.matches(query: searchText, code: info.code, name: info.name)
            }
        )
    }

    var body: some View {
        let available = availableCurrencies
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: DS.Spacing.lg) {
                        if !available.yours.isEmpty {
                            currencyGroup(title: L10n.Settings.exchangeRateYours, currencies: available.yours)
                                .accessibilityIdentifier("exchange_rates_yours")
                        }
                        ForEach(available.rest, id: \.continent) { group in
                            currencyGroup(title: group.continent.localizedName, currencies: group.currencies)
                        }

                        if available.yours.isEmpty, available.rest.isEmpty {
                            ContentUnavailableView.search(text: searchText)
                        }

                        // Last updated footer
                        if let latestRate = exchangeRateService.getLatestRate(context: modelContext) {
                            let rateDate: Date? =
                                latestRate.timestamp
                                ?? Self.dateKeyFormatter.date(from: latestRate.dateKey)

                            if let date = rateDate {
                                Text("\(L10n.Common.lastUpdate) \(formatLastUpdated(date))")
                                    .font(DS.Typography.caption)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.top, DS.Spacing.sm)
                            }
                        }
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.lg)
            }
            .navigationTitle(L10n.Settings.exchangeRate)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: L10n.UXL15.searchCurrency)
            .yalaScreenBackground(.subtle)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func currencyGroup(title: String, currencies: [CurrencyCode]) -> some View {
        SectionBox(title: title) {
            VStack(spacing: DS.Spacing.none) {
                ForEach(Array(currencies.enumerated()), id: \.element) { index, currency in
                    if index > 0 {
                        SubsectionDivider()
                    }
                    exchangeRateRow(currency: currency)
                }
            }
        }
    }

    // MARK: - Exchange Rate Row

    @ViewBuilder
    private func exchangeRateRow(currency: CurrencyCode) -> some View {
        let info = currencyInfo(for: currency)
        let display = ExchangeRateRowLogic.display(rate: getDisplayRate(from: currency, to: preferredCurrency))
        let preferredInfo = currencyInfo(for: preferredCurrency)
        let isInverted: Bool = {
            if case .inverted = display { return true }
            return false
        }()

        HStack(spacing: DS.Spacing.md) {
            Text(info.flag)
                .font(DS.Typography.title)

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                // Con la tasa invertida la fila ya no empieza por «1 PYG»: el «1» pasa a la principal, a la derecha.
                Text(isInverted ? info.code : "1 \(info.code)")
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.primary)
                Text(info.name.capitalized)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // UX 2.2 · L16-4: por debajo de 0,01 la tasa se lee al revés, «1 PEN = 2,183 PYG», y no con cuatro ceros.
            switch display {
            case .direct(let rate):
                Text("\(ExchangeRateDisplayFormatter.string(rate)) \(preferredInfo.code)")
                    .font(DS.Typography.body.monospacedDigit())
                    .foregroundStyle(.primary)
            case .inverted(let units):
                Text("1 \(preferredInfo.code) = \(ExchangeRateRowLogic.invertedString(units)) \(info.code)")
                    .font(DS.Typography.body.monospacedDigit())
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("exchange_rate_inverted_\(info.code)")
            case nil:
                Text("--")
                    .font(DS.Typography.body)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
        .contentShape(Rectangle())
    }

    // MARK: - Static Formatters

    private static let dateKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    private static let lastUpdatedFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale.current
        f.dateStyle = .long
        f.timeStyle = .short
        // «hoy a las 10:42» en vez de la fecha larga de hoy.
        f.doesRelativeDateFormatting = true
        return f
    }()

    // MARK: - Helpers

    private func getDisplayRate(from: CurrencyCode, to: CurrencyCode) -> Double? {
        currencyConverter.getDisplayRate(from: from.rawValue, to: to.rawValue, context: modelContext)
    }

    private func formatLastUpdated(_ date: Date) -> String {
        Self.lastUpdatedFormatter.string(from: date)
    }
}

#Preview {
    ExchangeRatesSheet(preferredCurrency: .pen)
        .modelContainer(for: [ExchangeRate.self, Account.self])
}
