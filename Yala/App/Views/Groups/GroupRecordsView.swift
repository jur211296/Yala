//
//  GroupRecordsView.swift
//  Yala
//
//  Lista de gastos compartidos de un grupo, agrupados por fecha.
//

import SwiftUI

struct GroupRecordsView: View {

    let expenses: [SplitExpense]
    let shares: [SplitShare]
    let memberNameLookup: [String: String]
    let currencyCode: String
    /// Per-user bridge: expense.id.uuidString → TX1 con subcat manual asignada por current user.
    /// Si la entrada no existe (auto-match falló o es una sesión solo-grupos), fallback al nombre y luego al splitTypeBadge.
    let txBridgeMap: [String: TransactionItem]
    /// `[nombre normalizado de subcategoría: (icono, colorHex)]` de las subcategorías locales.
    /// Fallback self-contained cuando no hay bridge: casa `SplitExpense.subcategoryName` del creador.
    let subcategoryNameLookup: [String: (iconName: String, colorHex: String)]
    /// Mi share por expense (nil si no participo → render "No participaste").
    let mySharesByExpense: [UUID: SplitShare]
    /// uuidString del current member (para detectar si yo soy el payer).
    let currentMemberID: String?
    /// Liquidaciones del grupo; el feed muestra SOLO las confirmadas (filtro en `GroupFeedItem.feedItems`).
    /// Default vacío → firma retro-compatible.
    var settlements: [SplitSettlement] = []

    // Callbacks (optional for backwards compatibility)
    var onTapExpense: ((SplitExpense) -> Void)?
    /// Edición directa (menú contextual "Editar"); salta la fase de detalle.
    var onEditExpense: ((SplitExpense) -> Void)?
    var onDeleteExpense: ((SplitExpense) -> Void)?
    var onInvite: (() -> Void)?
    /// La fila de personal bajo el saldo (Jürgen, 2026-11-14): «Nuevo gasto», Voz, Foto y Yala IA. nil → no sale (quien
    /// no puede apuntar gastos aquí, o un grupo congelado).
    var onNewExpense: (() -> Void)?
    var onReceipt: ((GroupReceiptEntryKind) -> Void)?
    /// Banda de balance del header (scrollea junto a los registros). nil → no se muestra.
    var headerBalance: GroupHeaderBalance?
    var debtsWereConverted: Bool = false
    /// Las deudas de Saldos, para que la frase de la cifra diga lo mismo aquí (lote 06 de mejoras 2.3).
    var headerDebts: [Debt] = []
    var onTapBalance: (() -> Void)?
    /// Pull-to-refresh: fuerza un fetch de CloudKit. Aplicado aquí (no en GroupDetailView) para
    /// acotar el `.refreshable` a este ScrollView y NO heredarlo por environment a los sheets del
    /// detalle (el pull espurio en el form de gasto que arregló el commit `0643525e`).
    var onRefresh: (() async -> Void)?
    /// Presupuesto del grupo (G14). `nil` = el grupo no tiene → no se pinta la tarjeta.
    /// Lo calcula `GroupDetailViewModel.recalculate()`, no esta vista.
    var budgetProgress: GroupBudgetProgress?
    /// Color del grupo, para la barra. Va como hex suelto porque esta vista no recibe el `SplitGroup`.
    var budgetColorHex: String = "#8B5CF6"
    /// El «+» flotante del detalle: `true` cuando el scroll se lleva la fila de «Nuevo gasto» (la pieza de Panel,
    /// Registros, Presupuestos y Pagos). Sin gastos no hay scroll y se queda apagado. nil → nadie lo enseña.
    var showsFloatingNew: Binding<Bool>?
    /// Compartido · detalle de persona (lote 2): la cabecera propia (la cifra con el filtro de grupo) en el sitio de la
    /// del grupo. `nil` en el detalle de grupo.
    var header: AnyView?
    /// Compartido · detalle de persona (préstamos 2.4): lo que va justo debajo de la fila de «Nuevo gasto» («Le presté
    /// / Me prestó», la fecha para devolver). La maqueta lo pone ahí, y encima empujaría la fila hacia abajo.
    var belowActions: AnyView? = nil
    /// Compartido · detalle de persona: los gastos vienen de varios grupos y tu fila de miembro cambia en cada uno.
    /// `nil` → `currentMemberID` (un grupo).
    var currentMemberIDForExpense: ((SplitExpense) -> String?)?
    /// Compartido · detalle de persona: el grupo de cada fila («Viaje a Cusco», «Sin grupo»), por id de gasto o de pago.
    var rowTag: ((UUID) -> GroupRecordRowTag?)?
    /// Buscar dentro del grupo (lote P09, card YAL-13): el campo que asoma al tirar de la lista. Lo enciende el detalle
    /// de grupo; Compartido › persona no lo enseña.
    var offersSearch: Bool = false
    /// La Gota dice cuántos gastos hay (build 7 · lote 3). La enciende el detalle de grupo; Compartido › persona, no.
    var hablaMascota: Bool = false

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expenseToDelete: SplitExpense?
    @State private var searchText = ""
    @State private var isSearchRevealed = false

    var body: some View {
        let items = feedItems
        // Card 1jvv: borrar el último gasto o llegar el primero releva la lista y el vacío, en el sitio: el vacío se funde
        // y el scroll entra y sale en el acto, porque lleva el título grande del grupo y fundido se fundiría con él.
        ZStack {
            if items.isEmpty {
                // Un grupo recién creado es justo donde se apunta el primero: la fila también aquí. Con texto de
                // accesibilidad o poco alto (girado) puede no caber, y entonces se desplaza en vez de cortarse por abajo
                // (encargo del 27-nov-2026; `ViewThatFits` no lo eligió: medido girado a AX5, «Sin gastos» quedaba
                // fuera). A tamaño normal en vertical, sin scroll: el título grande vive en el scroll de la rama con gastos.
                Group {
                    if dynamicTypeSize.isAccessibilitySize || verticalSizeClass == .compact {
                        GeometryReader { proxy in
                            ScrollView {
                                emptyColumn
                                    .frame(minHeight: proxy.size.height, alignment: .top)
                            }
                            .scrollBounceBehavior(.basedOnSize)
                        }
                    } else {
                        emptyColumn
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                }
                .transition(.stateSwap)
                // Sin gastos la fila está siempre a la vista: si el último se borró con el flotante fuera, se apaga.
                .onAppear { showsFloatingNew?.wrappedValue = false }
            } else {
                recordsScroll
                    .transition(.identity)
            }
        }
        .animatesEmptyStateSwap(ids: items.prefix(4).map(\.id))
    }

    /// Sin gastos: la cabecera (persona), la fila de registro arriba, bajo los chips, y «Sin gastos», que se centra en el
    /// alto que sobra (Jürgen, 27-nov-2026: centrada junto a «Sin gastos», la fila dejaba un hueco arriba).
    private var emptyColumn: some View {
        VStack(spacing: DS.Spacing.none) {
            if let header {
                header
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.sm)
            }
            quickActions
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.sm)
            if let belowActions {
                belowActions
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.md)
            }
            YalaEmptyState(
                icon: "receipt",
                title: L10n.Groups.Expense.noExpenses,
                actionTitle: onInvite != nil ? L10n.Groups.Settings.invite : nil,
                action: onInvite
            )
            .frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var quickActions: some View {
        if let onNewExpense, let onReceipt {
            GroupQuickActionsRow(identifierPrefix: "group_detail", onNewExpense: onNewExpense, onReceipt: onReceipt)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var showsSearchField: Bool {
        offersSearch && BuscarEnGrupoLogic.seVe(
            asomado: isSearchRevealed, hayTexto: !searchText.isEmpty, voiceOver: voiceOver)
    }

    @ViewBuilder
    private var recordsScroll: some View {
        let days = groupedByDate
        ScrollView {
            // Separación de filas y cabecera de día de Registros (lienzo «Una sola Yala»): antes, el doble de aire.
            LazyVStack(spacing: DS.Spacing.sm, pinnedViews: .sectionHeaders) {
                // Buscar en el grupo (P09): asoma al tirar, arriba de todo, como el de Registros.
                if showsSearchField {
                    BuscarEnGrupoCampo(texto: $searchText) {
                        searchText = ""
                        isSearchRevealed = false
                    }
                    .padding(.bottom, DS.Spacing.sm)
                    .transition(.opacity)
                }
                // La cifra grande del grupo (3A), la misma que en Saldos: primer elemento del scroll, se va con
                // los registros (no fija). Tocarla lleva a Saldos.
                if let header {
                    header
                        .padding(.bottom, DS.Spacing.sm)
                        .transaction { $0.animation = nil }
                } else if let headerBalance, let onTapBalance {
                    GroupBalanceHero(
                        balance: headerBalance,
                        scope: .group,
                        isEstimate: debtsWereConverted,
                        onTap: onTapBalance,
                        crossDebts: GroupBalancesPresentationLogic.crossDebts(
                            debts: headerDebts, currentUserMemberID: currentMemberID)
                    )
                    .padding(.bottom, DS.Spacing.sm)
                    // Va arriba y no se mueve cuando una fila se va: sin animación, su frase no se funde con la
                    // anterior (dos cifras una encima de otra; regla de `swiftui-ds.md`).
                    .transaction { $0.animation = nil }
                }
                quickActions
                    .padding(.bottom, DS.Spacing.sm)
                    .transaction { $0.animation = nil }
                    .modifier(FloatingNewReveal(showsFloating: showsFloatingNew))
                if let belowActions {
                    belowActions
                        .padding(.bottom, DS.Spacing.sm)
                        .transaction { $0.animation = nil }
                }
                // Presupuesto del grupo (G14). Deliberadamente COMPACTA: la primera fila de gastos
                // tiene que seguir siendo alcanzable sin scroll (`GroupsSmokeUITests` la tapea así).
                if let budgetProgress {
                    budgetCard(budgetProgress)
                        .padding(.bottom, DS.Spacing.sm)
                        .transaction { $0.animation = nil }
                }
                // Quieta: en esta pila perezosa saludaría cada vez que vuelve a la vista. Buscando, se aparta.
                if hablaMascota && searchText.isEmpty {
                    MascotaDentroDeGrupoView(dice: .gastos(expenses.filter { !$0.isOpeningBalance }.count))
                        .mascotaSinAnimar()
                        .padding(.bottom, DS.Spacing.sm)
                        .transaction { $0.animation = nil }
                }
                if days.isEmpty && !searchText.isEmpty {
                    BuscarEnGrupoSinResultados(texto: searchText.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                ForEach(days, id: \.key) { day, dayItems in
                    Section {
                        ForEach(dayItems, id: \.id) { item in
                            switch item {
                            case .expense(let expense):
                                if onTapExpense == nil {
                                    expenseRow(expense)
                                } else if expense.isOpeningBalance {
                                    // Saldo inicial: tap → detalle (owner edita desde ahí).
                                    // Sin context menu (edit/delete owner-only vive en el detalle).
                                    Button {
                                        onTapExpense?(expense)
                                    } label: {
                                        expenseRow(expense)
                                    }
                                    .buttonStyle(.plain)
                                    .contentShape(Rectangle())
                                    .accessibilityIdentifier("group_opening_balance_row_\(expense.id)")
                                } else {
                                    Button {
                                        onTapExpense?(expense)
                                    } label: {
                                        expenseRow(expense)
                                    }
                                    .buttonStyle(.plain)
                                    .contentShape(Rectangle())
                                    .accessibilityIdentifier("group_expense_row_\(expense.expenseDescription)")
                                    .contextMenu {
                                        Button {
                                            onEditExpense?(expense)
                                        } label: {
                                            Label(L10n.Action.edit, systemImage: "pencil")
                                        }

                                        Button(role: .destructive) {
                                            expenseToDelete = expense
                                        } label: {
                                            Label(L10n.Action.delete, systemImage: "trash")
                                        }
                                    }
                                }
                            case .settlement(let settlement):
                                settlementRow(settlement)
                            }
                        }
                    } header: {
                        RecordDateSectionView(
                            date: day,
                            includesYear: !Calendar.current.isDate(day, equalTo: .now, toGranularity: .year)
                        )
                    }
                }
            }
            .padding(.bottom, DS.Spacing.safeBottom)
            // Card C3: borrar un gasto, quitar un saldo inicial o llegar uno nuevo se anima; la primera carga no.
            .animatesRowEdits(ids: days.flatMap { $0.value.map(\.id) })
            // Ventana ancha (la lista plegada, el iPad en horizontal): los gastos a 700 pt, centrados (decisión 7).
            .readableColumn()
        }
        .scrollViewGlassEdges()
        .asomaBuscarEnGrupoAlTirar(activo: offersSearch, asomado: $isSearchRevealed)
        .dsAnimation(DS.Animation.appear, value: showsSearchField, reduceMotion: reduceMotion)
        .refreshable { await onRefresh?() }
        .confirmationDialog(
            L10n.Groups.Expense.deleteTitle(expenseToDelete?.expenseDescription ?? ""),
            isPresented: Binding(
                get: { expenseToDelete != nil },
                set: { if !$0 { expenseToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.Action.delete, role: .destructive) {
                if let expense = expenseToDelete {
                    onDeleteExpense?(expense)
                    expenseToDelete = nil
                }
            }
            // Lote 13: sin esta salida el diálogo solo se cerraba tocando fuera. Sin `role: .cancel`: con él,
            // el diálogo (sale como popover en iOS 26) no la pinta (.claude/rules/swiftui-ds.md).
            Button(L10n.Common.cancel) { expenseToDelete = nil }
        } message: {
            // UX 2.2 · L13-4: el mismo aviso que desde el formulario.
            Text(L10n.Groups.Expense.deleteMessage)
        }
    }

    // MARK: - Budget Card (G14)

    /// Tarjeta del presupuesto del grupo: gastado / tope, barra y lo que queda.
    ///
    /// El `≈` va SOLO en el gastado, que es el único número que puede llevar conversión — el tope lo
    /// fijó un admin en la moneda del grupo y es exacto por definición. Marcar los dos diría que el tope
    /// también es aproximado, y eso sería falso.
    ///
    /// El aviso de excedido va en `DS.Semantic.errorForeground` y NO en `Color.hotPink`, que es lo que
    /// usa la barra: un color de la paleta de marca sobre tarjeta no llega al mínimo AA de 4,5 para
    /// TEXTO (`hotPink` mide 3,77, y aquí además es `caption`), mientras que en una superficie RELLENA
    /// —la barra— sigue siendo el correcto. El requisito es del texto, no del color.
    private func budgetCard(_ progress: GroupBudgetProgress) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            HStack {
                Text(L10n.Groups.Budget.title)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(
                    progress.isExceeded
                        ? L10n.Groups.Budget.exceededBy(appPreferences.currency(
                            progress.exceededAmount, currencyCode: progress.currencyCode))
                        : L10n.Groups.Budget.remaining(appPreferences.currency(
                            progress.remainingAmount, currencyCode: progress.currencyCode))
                )
                .font(DS.Typography.caption)
                .foregroundStyle(progress.isExceeded ? DS.Semantic.errorForeground : Color.secondary)
            }

            Text(L10n.Groups.Budget.spentOfLimit(
                appPreferences.currency(
                    progress.spentAmount,
                    currencyCode: progress.currencyCode,
                    isEstimate: progress.isEstimate
                ),
                appPreferences.currency(progress.limitAmount, currencyCode: progress.currencyCode)
            ))
            .font(DS.Typography.headline)
            .foregroundStyle(.primary)

            BudgetProgressBar(
                percentage: progress.percentage,
                color: budgetColorHex,
                isExceeded: progress.isExceeded
            )

            if progress.isEstimate {
                Text(L10n.Groups.Budget.convertedNote)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelCard()
        .accessibilityIdentifier("group_budget_card")
    }

    // MARK: - Expense Row

    @ViewBuilder
    private func expenseRow(_ expense: SplitExpense) -> some View {
        if expense.isOpeningBalance {
            openingBalanceRow(expense)
        } else {
            normalExpenseRow(expense)
        }
    }

    /// Fila descriptiva de saldo inicial ("Saldo inicial · X le debe a Y" + monto neutro).
    /// NO usa el resolver de perspectiva de TX bridgeada — es un arrastre, no un gasto.
    private func openingBalanceRow(_ expense: SplitExpense) -> some View {
        let debtorID = shares.first { $0.expenseID == expense.id }?.memberID
        let debtorName = debtorID.flatMap { memberNameLookup[$0] } ?? "?"
        let creditorName = memberNameLookup[expense.paidByMemberID] ?? "?"
        let amountStr = appPreferences.currency(expense.amount, currencyCode: expense.currencyCode)

        return AdaptiveRowStack(spacing: DS.ListRow.spacing, stackedSpacing: DS.Spacing.sm) {
            Image(systemName: "arrow.left.arrow.right")
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
                .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)
                .background(Circle().fill(Color(.secondarySystemFill)))

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.Groups.OpeningBalance.entryDescription)
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(L10n.Groups.OpeningBalance.feedRow(debtorName, creditorName))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } trailing: {
            Text(amountStr)
                .font(DS.Typography.headline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .listRowCard()
    }

    /// Fila descriptiva de una liquidación confirmada ("Liquidación · X le pagó a Y" + monto neutro).
    /// Estática (sin tap ni context menu — no existe pantalla de detalle de settlement).
    /// Espejo del layout de `openingBalanceRow`; icono `checkmark.circle` para no confundir familias.
    private func settlementRow(_ settlement: SplitSettlement) -> some View {
        let fromName = memberNameLookup[settlement.fromMemberID] ?? "?"
        let toName = memberNameLookup[settlement.toMemberID] ?? "?"
        let amountStr = appPreferences.currency(settlement.amount, currencyCode: settlement.currencyCode)

        return AdaptiveRowStack(spacing: DS.ListRow.spacing, stackedSpacing: DS.Spacing.sm) {
            Image(systemName: "checkmark.circle")
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
                .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)
                .background(Circle().fill(Color(.secondarySystemFill)))

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                // Préstamos con personas (2.4): el préstamo se nombra como tal; sus abonos siguen como pagos.
                Text(settlement.isLoan ? PrestamosTexto.chip : L10n.Groups.Settlement.entryDescription)
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(settlement.isLoan
                     ? PrestamosTexto.filaPrestamo(fromName, toName)
                     : L10n.Groups.Settlement.feedRow(fromName, toName))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                rowTagView(settlement.id)
            }
        } trailing: {
            Text(amountStr)
                .font(DS.Typography.headline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .listRowCard()
        .accessibilityIdentifier("group_settlement_row_\(settlement.id)")
    }

    private func normalExpenseRow(_ expense: SplitExpense) -> some View {
        let amountStr = appPreferences.currency(expense.amount, currencyCode: expense.currencyCode)
        let me = currentMemberIDForExpense?(expense) ?? currentMemberID
        let isPayer = expense.paidByMemberID == me
        let payerLabel: String = {
            if isPayer { return L10n.Groups.Expense.youPaid(amountStr) }
            let name = memberNameLookup[expense.paidByMemberID] ?? "?"
            return L10n.Groups.Expense.memberPaid(name, amountStr)
        }()
        let status = GroupExpenseAmountResolver.resolve(
            expense: expense,
            share: mySharesByExpense[expense.id],
            currentMemberID: me
        )

        return AdaptiveRowStack(spacing: DS.ListRow.spacing, stackedSpacing: DS.Spacing.sm) {
            subcategoryBadge(for: expense)

            // Description + payer
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(expense.expenseDescription.isEmpty ? "—" : expense.expenseDescription)
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)

                Text(payerLabel)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                rowTagView(expense.id)
            }
        } trailing: {
            GroupExpenseAmountView(status: status, currencyCode: expense.currencyCode)
        }
        .listRowCard()
    }

    /// Subcat icon+color: bridge personal (gana) → nombre del creador → splitTypeBadge (genérico).
    /// El bridge se resuelve visualmente IDÉNTICO a antes; el nombre es el fallback nuevo que sana
    /// el feed en device fresco / no-participante (H-2026-07-18-9).
    @ViewBuilder
    private func subcategoryBadge(for expense: SplitExpense) -> some View {
        let resolved = GroupExpenseIconResolver.resolve(
            bridgeIcon: bridgeIcon(for: expense),
            subcategoryName: expense.subcategoryName,
            nameLookup: subcategoryNameLookup,
            fallbackIconName: "tag.fill"
        )
        // Preguntar por `isGeneric` como los demás call-sites (review H-9 M1): hoy `colorHex != nil`
        // ⟺ `!isGeneric` por construcción, pero la señal contractual del resolver es `isGeneric` —
        // no depender del invariante estructural del tuple.
        // Círculo LLENO de 40 con el icono en blanco, como `RecordRowView` (lienzo «Una sola Yala»): antes, el
        // dibujo de color sobre un círculo al 12 %.
        if !resolved.isGeneric, let colorHex = resolved.colorHex {
            filledIcon(resolved.iconName, fill: Color(hex: colorHex))
        } else {
            splitTypeBadge(expense.splitType)
        }
    }

    private func filledIcon(_ name: String, fill: Color, foreground: Color = .white) -> some View {
        ZStack {
            Circle()
                .fill(fill)
                .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)
            Image(systemName: name)
                .font(DS.Typography.label)
                .foregroundStyle(foreground)
        }
        .accessibilityHidden(true)
    }

    /// Icono+color del bridge personal (TX1 con subcat manual no-sistema), o `nil` si no hay bridge.
    /// El fallback de icono `?? "tag.fill"` reproduce el render previo del feed byte a byte.
    private func bridgeIcon(for expense: SplitExpense) -> (iconName: String, colorHex: String)? {
        guard let tx = txBridgeMap[expense.id.uuidString],
              let sub = tx.subcategory,
              !sub.isAnySystem else { return nil }
        return (sub.iconName ?? "tag.fill", sub.safeCategory.colorHex)
    }

    // MARK: - Split Type Badge

    private func splitTypeBadge(_ type: String) -> some View {
        let icon: String = switch type {
        case "equal": "equal.circle.fill"
        case "percentage": "percent"
        case "exact": "number"
        case "shares": "chart.pie.fill"
        default: "equal.circle.fill"
        }

        return filledIcon(icon, fill: theme.accent, foreground: theme.onAccent)
    }

    // MARK: - Etiqueta de grupo (Compartido · detalle de persona)

    /// El grupo de la fila, en una cápsula pequeña bajo quién pagó. Sin `rowTag` (detalle de grupo), nada.
    @ViewBuilder
    private func rowTagView(_ id: UUID) -> some View {
        if let tag = rowTag?(id) {
            HStack(spacing: DS.Spacing.xxs) {
                if let colorHex = tag.colorHex {
                    Circle()
                        .fill(Color(hex: colorHex))
                        .frame(width: DS.Spacing.xs, height: DS.Spacing.xs)
                        .accessibilityHidden(true)
                }
                Text(tag.name)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xxs)
            .background(Capsule().fill(Color(.tertiarySystemFill)))
            .accessibilityIdentifier("compartido_row_group_tag")
        }
    }

    // MARK: - Grouping

    /// Feed mixto: gastos + liquidaciones confirmadas (filtro en `GroupFeedItem.feedItems`).
    private var feedItems: [GroupFeedItem] {
        GroupFeedItem.feedItems(expenses: expenses, settlements: settlements)
    }

    /// Lo que la búsqueda deja ver: sin texto, todo el feed. Sin red: busca en lo que ya está cargado.
    private var searchedFeedItems: [GroupFeedItem] {
        guard offersSearch else { return feedItems }
        return BuscarEnGrupoLogic.filtrar(feedItems, texto: searchText) { searchFields(for: $0) }
    }

    /// Los textos de una fila que entran en la búsqueda: los que enseña, su nota y su categoría.
    private func searchFields(for item: GroupFeedItem) -> BuscarEnGrupoLogic.Campos {
        switch item {
        case .expense(let expense):
            if expense.isOpeningBalance {
                let debtorID = shares.first { $0.expenseID == expense.id }?.memberID
                return BuscarEnGrupoLogic.Campos(
                    descripcion: L10n.Groups.OpeningBalance.entryDescription,
                    nombres: [memberNameLookup[expense.paidByMemberID], debtorID.flatMap { memberNameLookup[$0] }]
                        .compactMap { $0 },
                    importe: expense.amount)
            }
            return BuscarEnGrupoLogic.Campos(
                descripcion: expense.expenseDescription,
                nombres: [memberNameLookup[expense.paidByMemberID]].compactMap { $0 },
                importe: expense.amount,
                otros: [expense.note, expense.subcategoryName].compactMap { $0 })
        case .settlement(let settlement):
            return BuscarEnGrupoLogic.Campos(
                descripcion: settlement.isLoan ? PrestamosTexto.chip : L10n.Groups.Settlement.entryDescription,
                nombres: [memberNameLookup[settlement.fromMemberID], memberNameLookup[settlement.toMemberID]]
                    .compactMap { $0 },
                importe: settlement.amount,
                otros: [settlement.note].compactMap { $0 })
        }
    }

    private var groupedByDate: [(key: Date, value: [GroupFeedItem])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: searchedFeedItems) { item in
            calendar.startOfDay(for: item.date)
        }

        // Días en orden descendente; dentro de cada día el más reciente arriba y
        // el más antiguo abajo (sortTimestamp desc), igual que Records
        // (FilterService.groupByDate).
        return grouped
            .map { (key: $0.key, value: $0.value.sorted { $0.sortTimestamp > $1.sortTimestamp }) }
            .sorted { $0.key > $1.key }
    }
}

/// Engancha la fila de «Nuevo gasto» al «+» flotante del detalle, si alguien lo enseña.
private struct FloatingNewReveal: ViewModifier {
    let showsFloating: Binding<Bool>?

    func body(content: Content) -> some View {
        if let showsFloating {
            content.revealsFloatingActionWhenScrolledAway(showsFloating)
        } else {
            content
        }
    }
}

/// El grupo de una fila de gastos cuando la lista junta varios (Compartido · detalle de persona, lote 2).
struct GroupRecordRowTag: Equatable {
    let name: String
    /// El color del grupo; `nil` para lo sin grupo.
    let colorHex: String?
}
