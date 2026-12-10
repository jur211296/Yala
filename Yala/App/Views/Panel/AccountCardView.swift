//
//  AccountCardView.swift
//  Yala
//
//  Tarjeta de cuenta del carrusel del Panel. Rediseño del 2026-10-03 (`panel-accounts-redesign`, propuesta «A»
//  elegida por Jürgen): tarjeta grande, nombre y «tipo · moneda» arriba, saldo grande abajo. El color de la cuenta
//  vive en el icono; la tarjeta entera se tiñe de ese color solo cuando la cuenta está dentro del filtro, así que el
//  tinte dice qué está filtrado. Sin botón de editar: el toque abre la ficha, y editar se hace desde ahí.
//

import SwiftData
import SwiftUI

// MARK: - Tarjeta de cuenta

struct AccountCardView: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    /// «Ocultar montos» del Panel (`AmountPrivacy`).
    @Environment(\.amountsHidden) private var amountsHidden
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var modelContext

    let account: Account
    /// Saldo actual de la cuenta en su moneda nativa, ya calculado externamente.
    let currentBalance: Double

    /// Cómo está la cuenta en el filtro de cuentas del Panel: incluida (rellena), oculta (atenuada con el signo menos)
    /// o fuera del filtro.
    var filterMembership: EntityFilterMembership

    /// En modo «solo gastos» el importe es lo gastado en el período, no el saldo, y la etiqueta lo dice.
    var isExpensesOnlyMode: Bool = false

    /// Nombre del período del Panel («Este mes»), para la etiqueta de lo gastado.
    var periodName: String = ""

    /// Tarjeta con varias divisas: lo de cada línea en su divisa, la principal primero. Con dos o más, la tarjeta pinta
    /// una fila por línea y el total en la divisa preferida; con una o ninguna, la tarjeta de siempre.
    var lines: [AccountCardLogic.LineAmount] = []

    /// Card extra (2026-11-03): la tarjeta «Grupos» junta las cuentas de sistema y enseña una fila por grupo con lo que
    /// aporta, en vez de una por moneda. El total sale de `lines` (los saldos de las cuentas), así que no cambia.
    struct GroupRow: Equatable {
        let name: String
        /// `nil` en la fila de «y N más», que no suma importes de monedas distintas.
        let amount: AccountCardLogic.LineAmount?
    }
    var groupRows: [GroupRow] = []

    /// El nombre que se pinta, si no es el de la cuenta («Grupos» en vez de «Grupos PEN»).
    var title: String?

    /// El diseño que se pinta en vez del guardado: la vista previa del editor (`CardDesignEditorView`).
    var designOverride: CardDesign?

    /// Si deja libre la esquina de arriba a la derecha para el botón de paleta del carrusel.
    var reservesDesignButton: Bool = false

    /// Lo que mide el botón de paleta del carrusel (área de toque).
    static let designButtonSize: CGFloat = 44

    /// Alto mínimo de la tarjeta: la proporción de una tarjeta bancaria con el ancho habitual del carrusel. Crece con el
    /// texto grande: la tarjeta no recorta.
    static let minHeight: CGFloat = 188

    init(
        account: Account,
        currentBalance: Double,
        filterMembership: EntityFilterMembership = .none,
        isExpensesOnlyMode: Bool = false,
        periodName: String = "",
        lines: [AccountCardLogic.LineAmount] = [],
        groupRows: [GroupRow] = [],
        title: String? = nil,
        designOverride: CardDesign? = nil,
        reservesDesignButton: Bool = false
    ) {
        self.account = account
        self.currentBalance = currentBalance
        self.filterMembership = filterMembership
        self.isExpensesOnlyMode = isExpensesOnlyMode
        self.periodName = periodName
        self.lines = lines
        self.groupRows = groupRows
        self.title = title
        self.designOverride = designOverride
        self.reservesDesignButton = reservesDesignButton
    }

    private var hasLines: Bool { lines.count > 1 }
    private var hasGroupRows: Bool { !groupRows.isEmpty && !lines.isEmpty }
    private var displayName: String { title ?? account.name }

    private var isCreditCard: Bool { AccountType(rawValue: account.type) == .creditCard }

    private func lineKind(_ line: AccountCardLogic.LineAmount) -> PanelAccountCardLogic.AmountKind? {
        PanelAccountCardLogic.lineKind(
            isExpensesOnlyMode: isExpensesOnlyMode, isCreditCard: isCreditCard, value: line.value)
    }

    /// El rótulo de la tarjeta: el de cada línea si coinciden; si no, «Saldo» (`PanelAccountCardLogic.cardAmountKind`).
    private var cardKind: PanelAccountCardLogic.AmountKind {
        PanelAccountCardLogic.cardAmountKind(lineKinds: lines.map(lineKind))
    }

    private var currencyCode: String { normalizeCurrencyCode(account.currencyCode) }

    private var amountKind: PanelAccountCardLogic.AmountKind {
        PanelAccountCardLogic.amountKind(
            isExpensesOnlyMode: isExpensesOnlyMode,
            isCreditCard: AccountType(rawValue: account.type) == .creditCard,
            value: currentBalance
        )
    }

    private var amountLabel: String {
        label(for: hasLines || hasGroupRows ? cardKind : amountKind)
    }

    private func label(for kind: PanelAccountCardLogic.AmountKind) -> String {
        switch kind {
        case .balance: return L10n.PanelAccountCard.balance
        case .toPay: return L10n.PanelAccountCard.toPay
        case .spent: return L10n.PanelAccountCard.spentInPeriod(periodName)
        }
    }

    /// Lo que se pinta de la tarjeta: el diseño que eligió la persona (o el de por defecto de su cuenta) ya resuelto, con
    /// el contraste del texto garantizado (`CardLookLogic`). Las cuentas de sistema (`Grupos [moneda]`) van en grafito
    /// neutro: no son cuentas del usuario y no se diseñan.
    private var look: CardLook {
        Self.look(for: account, storedDesigns: appPreferences.accountCardDesigns, override: designOverride)
    }

    /// Lo que se pinta para una cuenta. Lo comparten la tarjeta y el botón de paleta del carrusel (que se tiñe con ella).
    static func look(for account: Account, storedDesigns: String, override: CardDesign? = nil) -> CardLook {
        if account.isSystemAccount { return CardLookLogic.systemLook(iconName: account.iconName) }
        let type = PanelMoneyScopeLogic.accountType(account)
        let design = override ?? CardDesignLogic.design(for: account.shortcutID, type: type, in: storedDesigns)
        return CardLookLogic.look(
            for: design, type: type, accountColorHex: account.colorHex, accountIconName: account.iconName)
    }

    var body: some View {
        let style = PanelAccountCardLogic.style(membership: filterMembership)
        let look = self.look
        // La tarjeta va siempre rellena con su diseño, así que la que filtra el Panel se marca con su cápsula «Filtrando»
        // y un borde en el color del texto (antes, rellenarla era la marca: UX 2.2 · L3-16).
        let isFilled = style == .tinted
        let primaryText = Color(card: look.foreground)
        let secondaryText = primaryText.opacity(CardLook.secondaryOpacity)

        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: .center, spacing: DS.Spacing.md) {
                CardIconBadge(iconName: look.iconName, foreground: primaryText)

                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(displayName)
                        .font(DS.Typography.headline)
                        .foregroundStyle(primaryText)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Text(subtitle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                if isFilled {
                    Text(L10n.PanelAccountCard.filtering)
                        .font(DS.Typography.captionSmall)
                        .fontWeight(.semibold)
                        .foregroundStyle(primaryText)
                        .padding(.horizontal, DS.Spacing.sm)
                        .padding(.vertical, DS.Spacing.xxs)
                        .background(Capsule().fill(look.hasLightText ? Color.black.opacity(0.28) : Color.white.opacity(0.6)))
                        .lineLimit(1)
                        .fixedSize()
                        .accessibilityIdentifier("panel_account_card_filtering")
                }

                if style == .excluded {
                    Image(systemName: "minus.circle.fill")
                        .font(DS.Typography.body)
                        .foregroundStyle(DS.Semantic.errorForeground)
                        .accessibilityHidden(true)
                }

                // Hueco para el botón de paleta que el carrusel pone encima, en la esquina (`AccountsCarouselView`).
                if reservesDesignButton {
                    Color.clear.frame(width: Self.designButtonSize - DS.Spacing.sm, height: 1)
                }
            }

            if look.showsChip {
                CardChipView(silver: look.silverChip)
            }

            Spacer(minLength: 0)

            amountsAndDigits(look: look, primaryText: primaryText, secondaryText: secondaryText)
        }
        .padding(DS.Spacing.lg)
        // `maxHeight: .infinity`: en el carrusel iguala el alto de la tarjeta más alta (`AccountsCarouselView`).
        .frame(maxWidth: .infinity, minHeight: Self.minHeight, maxHeight: .infinity, alignment: .leading)
        .background { CardBackgroundView(look: look) }
        .overlay {
            if isFilled {
                RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                    .strokeBorder(primaryText.opacity(0.9), lineWidth: 2.5)
            }
        }
        .opacity(style == .excluded ? 0.5 : 1.0)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityAddTraits(style == .tinted ? .isSelected : [])
        #if DEBUG
        // Solo XCUITest (`-uitest-conciliador`): la cuenta «PRUEBA Sueldo» del conciliador, una vez por proceso.
        .task { ConciliadorSemillaUITest.sembrarSiHaceFalta(context: modelContext) }
        #endif
    }

    /// El saldo abajo a la izquierda y «•••• 1256» abajo a la derecha, como en una tarjeta de verdad. Con texto de
    /// accesibilidad, los dígitos bajan a su propia línea: no le quitan sitio al importe.
    @ViewBuilder
    private func amountsAndDigits(look: CardLook, primaryText: Color, secondaryText: Color) -> some View {
        let amounts = Group {
            if hasGroupRows {
                groupAmounts(primaryText: primaryText, secondaryText: secondaryText)
            } else if hasLines {
                linesAmounts(primaryText: primaryText, secondaryText: secondaryText)
            } else {
                singleAmount(primaryText: primaryText, secondaryText: secondaryText)
            }
        }
        if let digits = look.lastFour {
            let digitsText = Text(verbatim: CardFaceText.maskedDigits(digits, hidden: amountsHidden))
                .font(DS.Typography.subheadline.monospacedDigit())
                .foregroundStyle(secondaryText)
                .lineLimit(1)
                .fixedSize()
                .accessibilityIdentifier("panel_account_card_last_four")
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    amounts
                    digitsText
                }
            } else {
                HStack(alignment: .lastTextBaseline, spacing: DS.Spacing.sm) {
                    amounts.layoutPriority(1)
                    Spacer(minLength: 0)
                    digitsText
                }
            }
        } else {
            amounts
        }
    }

    // MARK: - Importes

    /// La cuenta de una divisa: el importe grande y, si es otra moneda, su equivalente en la principal.
    private func singleAmount(primaryText: Color, secondaryText: Color) -> some View {
        let kind = amountKind
        let shownValue = PanelAccountCardLogic.displayedValue(currentBalance, kind: kind)
        return VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(amountLabel)
                .font(DS.Typography.caption)
                .foregroundStyle(secondaryText)
                .lineLimit(1)

            AmountText(
                value: shownValue,
                currencyCode: currencyCode,
                font: DS.Typography.largeTitle.bold(),
                secondaryFont: DS.Typography.title3,
                tint: .color(primaryText)
            )

            if let converted = convertedToDefault(shownValue, kind: kind) {
                AmountText(
                    value: converted,
                    currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                    font: DS.Typography.subheadline,
                    secondaryFont: DS.Typography.caption,
                    tint: .color(secondaryText),
                    isEstimate: true
                )
            }

            // Cuentas 2.4 · 2: una tarjeta de crédito con límite dice qué parte del límite debe («41 % del límite»).
            if let delLimite = creditLimitUsage {
                Text(delLimite)
                    .font(DS.Typography.caption)
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                    .accessibilityIdentifier("account_card_limit_usage")
            }
        }
    }

    /// «41 % del límite» bajo lo que se debe. Solo una tarjeta de crédito de una divisa, con límite y fuera de «Solo
    /// gastos» (`CuentasAjustes24Logica.muestraLimite`).
    private var creditLimitUsage: String? {
        guard CuentasAjustes24Logica.muestraLimite(
            esTarjetaDeCredito: isCreditCard, tieneLineas: hasLines, soloGastos: isExpensesOnlyMode),
            let uso = CuentasAjustes24Logica.usoDelLimite(saldo: currentBalance, limite: account.creditLimit)
        else { return nil }
        return L10n.Cuentas24.delLimite(
            CuentasAjustes24Logica.porcentaje(uso.fraccionUsada, locale: LanguageManager.resolved.locale))
    }

    /// La tarjeta con varias divisas: una fila por línea, cada una en su divisa, y el total en la preferida con «≈»
    /// cuando hubo que convertir (decisión A de Jürgen, `multi-currency-accounts-2-card-view`).
    private func linesAmounts(primaryText: Color, secondaryText: Color) -> some View {
        let card = cardKind
        let total = cardTotal
        return VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(amountLabel)
                .font(DS.Typography.caption)
                .foregroundStyle(secondaryText)
                .lineLimit(1)

            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                let kind = lineKind(line)
                let code = normalizeCurrencyCode(line.currencyCode)
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                    AmountText(
                        value: PanelAccountCardLogic.displayedValue(line.value, kind: kind ?? card),
                        currencyCode: code,
                        font: DS.Typography.title2.bold(),
                        secondaryFont: DS.Typography.subheadline,
                        tint: .color(primaryText)
                    )
                    if let kind, PanelAccountCardLogic.showsLineLabel(lineKind: kind, cardKind: card) {
                        Text(label(for: kind))
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
                    }
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                Text(L10n.PanelAccountCard.total)
                    .font(DS.Typography.caption)
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                AmountText(
                    value: PanelAccountCardLogic.displayedValue(total.value, kind: card),
                    currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                    font: DS.Typography.subheadlineEmphasized,
                    secondaryFont: DS.Typography.caption,
                    tint: .color(secondaryText),
                    isEstimate: total.isConverted
                )
            }
        }
    }

    /// La tarjeta «Grupos»: una fila por grupo (nombre y lo que aporta, en su moneda) y el total de las cuentas en la
    /// preferida, el mismo de la tarjeta con varias divisas.
    private func groupAmounts(primaryText: Color, secondaryText: Color) -> some View {
        let card = cardKind
        let total = cardTotal
        return VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(amountLabel)
                .font(DS.Typography.caption)
                .foregroundStyle(secondaryText)
                .lineLimit(1)

            ForEach(Array(groupRows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                    Text(row.name)
                        .font(row.amount == nil ? DS.Typography.caption : DS.Typography.subheadline)
                        .foregroundStyle(row.amount == nil ? secondaryText : primaryText)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: DS.Spacing.sm)
                    if let amount = row.amount {
                        AmountText(
                            value: amount.value,
                            currencyCode: normalizeCurrencyCode(amount.currencyCode),
                            font: DS.Typography.subheadlineEmphasized,
                            secondaryFont: DS.Typography.caption,
                            tint: .color(primaryText)
                        )
                    }
                }
                .accessibilityIdentifier("panel_groups_card_row_\(index)")
            }

            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                Text(L10n.PanelAccountCard.total)
                    .font(DS.Typography.caption)
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                AmountText(
                    value: PanelAccountCardLogic.displayedValue(total.value, kind: card),
                    currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                    font: DS.Typography.title2.bold(),
                    secondaryFont: DS.Typography.subheadline,
                    tint: .color(primaryText),
                    isEstimate: total.isConverted
                )
            }
        }
    }

    /// Total de las líneas en la divisa preferida, con la tasa más reciente: el mismo camino que el saldo total del
    /// Panel (`LiveBalanceCalculator`) y que el equivalente de una cuenta de una divisa.
    private var cardTotal: (value: Double, isConverted: Bool) {
        let target = appPreferences.defaultCurrencyCode.rawValue
        let normalized = lines.map {
            AccountCardLogic.LineAmount(value: $0.value, currencyCode: normalizeCurrencyCode($0.currencyCode))
        }
        return AccountCardLogic.total(normalized, in: target) { value, code in
            let outcome = currencyConverter.convertCheckedWithLatestRate(Decimal(value), from: code, to: target)
            return (outcome.amount as NSDecimalNumber).doubleValue
        }
    }

    private var subtitle: String {
        let typeName: String? = account.isSystemAccount
            ? L10n.Account.System.badge
            : AccountType(rawValue: account.type)?.localizedName
        if hasLines || hasGroupRows {
            return PanelAccountCardLogic.subtitle(
                typeName: typeName, currencyCodes: lines.map { normalizeCurrencyCode($0.currencyCode) })
        }
        return PanelAccountCardLogic.subtitle(
            typeName: typeName,
            currencyCode: normalizeCurrencyCode(account.currencyCode)
        )
    }

    /// Equivalente en la moneda principal, con la tasa más reciente: el mismo camino que el saldo total del Panel
    /// (`LiveBalanceCalculator`). `nil` cuando no aplica (misma moneda, o lo gastado en el período).
    private func convertedToDefault(_ value: Double, kind: PanelAccountCardLogic.AmountKind) -> Double? {
        let target = appPreferences.defaultCurrencyCode.rawValue
        guard PanelAccountCardLogic.showsConversion(kind: kind, accountCurrency: currencyCode, defaultCurrency: target)
        else { return nil }
        let outcome = currencyConverter.convertCheckedWithLatestRate(Decimal(value), from: currencyCode, to: target)
        return (outcome.amount as NSDecimalNumber).doubleValue
    }

    /// «Sueldo. Saldo: S/ 4,820.50» — nombre, qué es el número y el número. Solo puntuación entre piezas ya
    /// traducidas.
    private var accessibilitySummary: String {
        CardFaceText.spokenSummary(amountsAccessibilitySummary, lastFour: look.lastFour, hidden: amountsHidden)
    }

    private var amountsAccessibilitySummary: String {
        if hasGroupRows { return groupsAccessibilitySummary }
        if hasLines { return linesAccessibilitySummary }
        let kind = amountKind
        let shown = PanelAccountCardLogic.displayedValue(currentBalance, kind: kind)
        var parts = "\(displayName). \(amountLabel): \(AmountPrivacy.spoken(appPreferences.currency(shown, currencyCode: currencyCode), hidden: amountsHidden))"
        if let converted = convertedToDefault(shown, kind: kind) {
            parts += " (≈ \(AmountPrivacy.spoken(appPreferences.currency(converted, currencyCode: appPreferences.defaultCurrencyCode.rawValue), hidden: amountsHidden)))"
        }
        if let delLimite = creditLimitUsage { parts += ". \(delLimite)" }
        return parts
    }

    /// «Grupos. Saldo: Viaje a Cusco, S/ 120.00; Japón, US$ 80.00. Total: ≈ S/ 371.00». Solo puntuación entre piezas.
    private var groupsAccessibilitySummary: String {
        let card = cardKind
        let rows = groupRows.map { row -> String in
            guard let amount = row.amount else { return row.name }
            return "\(row.name), \(AmountPrivacy.spoken(appPreferences.currency(amount.value, currencyCode: normalizeCurrencyCode(amount.currencyCode)), hidden: amountsHidden))"
        }
        let total = cardTotal
        let totalText = AmountPrivacy.spoken(appPreferences.currency(
            PanelAccountCardLogic.displayedValue(total.value, kind: card),
            currencyCode: appPreferences.defaultCurrencyCode.rawValue), hidden: amountsHidden)
        return "\(displayName). \(amountLabel): \(rows.joined(separator: "; ")). "
            + "\(L10n.PanelAccountCard.total): \(total.isConverted ? "≈ " : "")\(totalText)"
    }

    /// «Visa BCP. Por pagar: S/ 1,250.00; US$ 80.00. Total: ≈ S/ 1,546.00». Solo puntuación entre piezas traducidas.
    private var linesAccessibilitySummary: String {
        let card = cardKind
        let amounts = lines.map { line -> String in
            let kind = lineKind(line)
            let code = normalizeCurrencyCode(line.currencyCode)
            var text = AmountPrivacy.spoken(appPreferences.currency(
                PanelAccountCardLogic.displayedValue(line.value, kind: kind ?? card), currencyCode: code), hidden: amountsHidden)
            if let kind, PanelAccountCardLogic.showsLineLabel(lineKind: kind, cardKind: card) {
                text += " (\(label(for: kind)))"
            }
            return text
        }
        let total = cardTotal
        let totalText = AmountPrivacy.spoken(appPreferences.currency(
            PanelAccountCardLogic.displayedValue(total.value, kind: card),
            currencyCode: appPreferences.defaultCurrencyCode.rawValue), hidden: amountsHidden)
        return "\(displayName). \(amountLabel): \(amounts.joined(separator: "; ")). "
            + "\(L10n.PanelAccountCard.total): \(total.isConverted ? "≈ " : "")\(totalText)"
    }

}

// MARK: - Tarjeta para agregar cuenta

struct AddAccountCardView: View {

    let onTap: () -> Void

    var body: some View {
        Button {
            onTap()
        } label: {
            VStack(spacing: DS.Spacing.md) {
                Image(systemName: "plus")
                    .font(DS.Typography.title)
                    .foregroundStyle(.thPrimaryText)

                Text(L10n.Account.addAccount)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, minHeight: AccountCardView.minHeight, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                    .fill(.thCard.opacity(0.95))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                    .stroke(DS.Colors.borderDark, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("panel_add_account_card")
    }
}
