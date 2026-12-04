//
//  AccountsSettingsListView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI

// MARK: - Lista de cuentas desde Ajustes

struct AccountsSettingsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.settingsListIsAlongside) private var settingsListIsAlongside
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionState.self) private var sessionState
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    @State private var viewModel = AccountsSettingsListViewModel()
    @State private var showUpgradeSheet = false
    /// Lo respondido en el asistente de «Nueva cuenta»: vive aquí, en quien presenta la hoja (`swiftui-ds.md`).
    @State private var newAccountWizard = AsistenteCuentaEstado()
    /// Alto de cada fila de la lista (el `List` no se desplaza: su alto lo calcula la pantalla). Escala con el tamaño del
    /// texto: fijo, la línea anidada de una tarjeta quedaba fuera con texto grande. A tamaño normal, los 80 y 48 de
    /// siempre.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .headline) private var rowHeight: CGFloat = 80 // A11Y-DT: @ScaledMetric
    @ScaledMetric(relativeTo: .subheadline) private var lineRowHeight: CGFloat = 48 // A11Y-DT: @ScaledMetric

    private var activeAccountsCount: Int {
        viewModel.orderedActiveAccounts.count
    }

    private var isAtLimit: Bool {
        FeatureGateService.shared.isAtLimit(.accounts, currentCount: activeAccountsCount)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.xxl) {
                    // Contextual guide for new users
                    ContextualGuideBanner.accounts()

                    // Limit reached banner
                    if isAtLimit {
                        LimitReachedBanner(
                            feature: .accounts,
                            currentCount: activeAccountsCount
                        ) {
                            showUpgradeSheet = true
                        }
                    }

                    if viewModel.isEmpty {
                        emptyState
                    } else {
                        if !viewModel.orderedActiveAccounts.isEmpty {
                            listBasedSection
                        }

                        if !viewModel.systemAccounts.isEmpty {
                            accountsSection(
                                title: L10n.Account.System.badge,
                                accounts: viewModel.systemAccounts,
                                readOnly: true
                            )
                        }

                        if !viewModel.archivedAccounts.isEmpty {
                            accountsSection(title: L10n.Common.archived, accounts: viewModel.archivedAccounts)
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xxxl)
            }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.Settings.accounts)
        .navigationBarTitleDisplayMode(.inline)
        .swipeBack()
        .toolbar {
            // Con la lista de Ajustes al lado, la lista es la vuelta (UX 2.2 · L16-20).
            if !settingsListIsAlongside {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                        dismiss()
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: DS.Spacing.md) {
                    YalaToolbarButton(systemName: viewModel.isEditMode ? "checkmark" : "arrow.up.arrow.down", label: viewModel.isEditMode ? L10n.Action.done : L10n.Action.reorder)
                    {
                        dsWithAnimation(reduceMotion) {
                            viewModel.isEditMode.toggle()
                        }
                    }

                    YalaToolbarButton(systemName: "plus", label: L10n.Action.add) {
                        if FeatureGateService.shared.canCreate(.accounts, currentCount: activeAccountsCount) {
                            presentNewAccount()
                        } else {
                            showUpgradeSheet = true
                        }
                    }
                    .accessibilityIdentifier("accounts_add_button")
                }
            }
        }
        // Crear abre el asistente por pasos, que lleva dentro «Usar formulario» (encargo del 18-nov); editar, el formulario.
        .sheet(isPresented: $viewModel.isPresentingCreateAccount, onDismiss: {
            newAccountWizard.terminar()
            viewModel.loadData()
        }) {
            NuevaCuentaHoja(estado: newAccountWizard, nombresExistentes: viewModel.existingNames) {
                viewModel.isPresentingCreateAccount = false
            }
        }
        .sheet(item: $viewModel.accountToEdit, onDismiss: {
            viewModel.loadData()
        }) { account in
            AccountFormView(
                existingNames: viewModel.existingNamesExcluding(account),
                accountToEdit: account
            )
        }
        // Si compra Pro ahí, al cerrarse se abre la cuenta nueva que se quería crear (UX 2.2 · L17-9).
        .proUpgradeSheet(isPresented: $showUpgradeSheet, feature: .accounts, context: .limitReached) {
            presentNewAccount()
        }
        .onAppear {
            LoadTimeMarks.begin(.settingsAccounts)
            MetricsService.used(.cuentas)
            viewModel.setContext(modelContext)
            viewModel.accountsSortOrderNames = appPreferences.accountsSortOrderNames
            LoadTimeMarks.ready(.settingsAccounts)
        }
        .onChange(of: appPreferences.accountsSortOrderNames) { _, newValue in
            viewModel.accountsSortOrderNames = newValue
        }
    }

    private var emptyState: some View {
        VStack(spacing: DS.Spacing.lg) {
            Image(systemName: "creditcard")
                .font(DS.Typography.amountLarge)
                .foregroundStyle(.tertiary)

            Text(L10n.Empty.noAccounts)
                .font(DS.Typography.headline)
                .foregroundStyle(.secondary)

            Text(L10n.Empty.accountsDescription)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Spacing.xxxl)
        }
        .padding(.top, DS.Spacing.sheetTop)
    }

    // Caja blanca de sección reutilizable para cuentas archivadas y sistema.
    // `readOnly: true` renderiza el row sin Button wrapper (no tap, sin chevron).
    @ViewBuilder
    private func accountsSection(title: String, accounts: [Account], readOnly: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(title)
                .font(DS.Typography.headline)
                .foregroundStyle(Color.primary.opacity(0.6))
                .padding(.leading, DS.Chip.paddingV)

            VStack(spacing: DS.Spacing.none) {
                ForEach(Array(accounts.enumerated()), id: \.element.id) { index, account in
                    if readOnly {
                        accountRow(account, showsChevron: false)
                    } else {
                        Button {
                            viewModel.accountToEdit = account
                        } label: {
                            accountRow(account)
                        }
                        .buttonStyle(.plain)
                    }

                    if index < accounts.count - 1 {
                        SubsectionDivider()
                    }
                }
            }
            .solidCard()
        }
    }

    // MARK: - Active Accounts Section (List with Drag and Drop)

    private var listBasedSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(L10n.Common.active)
                .font(DS.Typography.headline)
                .foregroundStyle(Color.primary.opacity(0.6))
                .padding(.leading, DS.Chip.paddingV)

            // Una fila por tarjeta: sus líneas en otra divisa van anidadas DENTRO de la fila, así que reordenar mueve la
            // tarjeta entera (tarjeta con varias divisas, entrega 2).
            let cards = viewModel.orderedCards
            List {
                ForEach(Array(cards.enumerated()), id: \.element.head.id) {
                    index, card in
                    VStack(spacing: DS.Spacing.none) {
                        Button {
                            if !viewModel.isEditMode {
                                viewModel.accountToEdit = card.head
                            }
                        } label: {
                            listAccountRow(card.head)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("accounts_row_\(card.head.name)")

                        ForEach(card.lines, id: \.id) { line in
                            Button {
                                if !viewModel.isEditMode {
                                    viewModel.accountToEdit = line
                                }
                            } label: {
                                listLineRow(line)
                                    .frame(height: lineRowHeight)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("accounts_line_row_\(line.name)")
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(
                        index == 0 || index == cards.count - 1 ? .hidden : .visible,
                        edges: index == 0 ? .top : .bottom)
                }
                // Una vibración de selección al soltar en su sitio (card C4; mapa de `DS.Haptic`).
                .onMove { source, destination in
                    DS.Haptic.selection()
                    moveAccountList(from: source, to: destination)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)
            .contentSizedListHeight(estimated: cards.reduce(0) { $0 + rowHeight + CGFloat($1.lines.count) * lineRowHeight })
            .solidCard()
            .environment(\.editMode, .constant(viewModel.isEditMode ? .active : .inactive))
        }
    }

    /// Una línea en otra divisa, debajo de su tarjeta: su divisa y su saldo. El nombre de la tarjeta ya está encima.
    private func listLineRow(_ line: Account) -> some View {
        let code = normalizeCurrencyCode(line.currencyCode)
        return HStack(spacing: DS.Spacing.md) {
            Image(systemName: "arrow.turn.down.right")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: DS.Icon.badgeMedium)
                .accessibilityHidden(true)

            Text(L10n.Account.Lines.lineLabel(code))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer()

            HStack(spacing: DS.Spacing.xs) {
                if !sessionState.isExpensesOnlyMode {
                    Text(viewModel.formattedBalance(for: line, displayFormat: appPreferences.currencyDisplayFormat))
                        .font(DS.Typography.subheadlineEmphasized)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(.primary)
                }

                if !viewModel.isEditMode {
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .contentShape(Rectangle())
    }

    private func listAccountRow(_ account: Account) -> some View {
        let normalizedCode = normalizeCurrencyCode(account.currencyCode)
        let currency = CurrencyCode(rawValue: normalizedCode) ?? .pen
        let currencyInfoData = currencyInfo(for: currency)
        let primaryText: String = {
            if let number = account.accountNumber, !number.isEmpty { return number }
            return account.name
        }()

        // Con el texto en los tamaños de accesibilidad, el importe (de ancho fijo) se comía la fila entera: el nombre
        // desaparecía y la cifra se cortaba contra el borde (barrido final 2.2, 2026-11-05). Apilada, como las demás
        // filas de concepto e importe; a tamaño normal es el mismo `HStack` de siempre.
        let isAccessibilityText = dynamicTypeSize.isAccessibilitySize
        return AdaptiveRowStack(spacing: DS.Spacing.md) {
            Circle()
                .fill(colorForHex(account.colorHex))
                .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                .overlay(
                    Image(systemName: displayIconName(for: account))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.white)
                )

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                // Con texto de accesibilidad, hasta dos líneas: a AX5 en el SE «Cuenta Principal» se quedaba en
                // «Cuenta P…» y «Cuenta corriente» en «Cuenta cor…» (arreglos del 29-nov-2026). A esos tamaños la
                // fila ya va apilada y crece con su contenido.
                Text(primaryText)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(isAccessibilityText ? 2 : 1)

                // Una línea a tamaño normal, como el nombre y la moneda: la lista tiene alto fijo por fila (80) y,
                // al reordenar, el asa estrecha la fila y «Cuenta corriente» partía en dos, empujando la moneda
                // fuera de la celda (auditoría UX 2.2, lote 7, B8).
                Text(accountTypeText(for: account))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(isAccessibilityText ? 2 : 1)

                Text(currencyInfoData.name.capitalized)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        } trailing: {
            HStack(spacing: DS.Spacing.xs) {
                if !sessionState.isExpensesOnlyMode {
                    Text(viewModel.formattedBalance(for: account, displayFormat: appPreferences.currencyDisplayFormat))
                        .font(DS.Typography.headline)
                        .lineLimit(1)
                        .fixedSize(horizontal: !isAccessibilityText, vertical: false)
                        .minimumScaleFactor(isAccessibilityText ? 0.6 : 1)
                        .foregroundStyle(.primary)
                }

                if !viewModel.isEditMode {
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .contentShape(Rectangle())
    }

    private func moveAccountList(from source: IndexSet, to destination: Int) {
        let newOrder = viewModel.moveAccount(from: source, to: destination)
        appPreferences.accountsSortOrderNames = newOrder
    }

    // MARK: - Presentación de filas

    private func accountTypeText(for account: Account) -> String {
        if account.isSystemAccount { return L10n.Account.System.badge }
        if let accountType = AccountType(rawValue: account.type) {
            return accountType.localizedName
        }
        return account.type.replacing("_", with: " ").capitalized
    }

    @ViewBuilder
    private func accountRow(_ account: Account, showsChevron: Bool = true) -> some View {
        let normalizedCode = normalizeCurrencyCode(account.currencyCode)
        let currency = CurrencyCode(rawValue: normalizedCode) ?? .pen
        let currencyInfoTuple = currencyInfo(for: currency)

        let primaryText: String = {
            if let number = account.accountNumber, !number.isEmpty { return number }
            return account.name
        }()

        let baseRow = HStack(spacing: DS.Spacing.md) {
            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                .fill(colorForHex(account.colorHex))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: displayIconName(for: account))
                        .foregroundStyle(.white)
                )

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(primaryText)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)

                // Cuentas sistema viven bajo el header de sección "Sistema" — repetir el
                // tipo aquí sería redundante. Mostramos solo nombre + moneda.
                if !account.isSystemAccount {
                    Text(accountTypeText(for: account))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(currencyInfoTuple.name.capitalized)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: DS.Spacing.xs) {
                if !sessionState.isExpensesOnlyMode {
                    Text(viewModel.formattedBalance(for: account, displayFormat: appPreferences.currencyDisplayFormat))
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                }

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .contentShape(Rectangle())

        // Rows con Button externo (showsChevron=true) heredan accessibility unified del
        // Button por default — NO añadir modifier propio (lo rompería al sobreescribir
        // con `.contain` que hace VoiceOver navegar Text por Text). Rows read-only
        // (sin Button wrapper) necesitan `.combine` explícito para unificar los Text.
        if showsChevron {
            baseRow
        } else {
            baseRow.accessibilityElement(children: .combine)
        }
    }

    /// «Nueva cuenta»: el asistente empieza de cero, con la moneda principal y los nombres que ya existen.
    private func presentNewAccount() {
        newAccountWizard.empezar(
            monedaPrincipal: appPreferences.defaultCurrencyCode.rawValue,
            nombresExistentes: viewModel.existingNames
        )
        viewModel.isPresentingCreateAccount = true
    }
}
