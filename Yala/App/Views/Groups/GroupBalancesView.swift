//
//  GroupBalancesView.swift
//  Yala
//
//  Saldos de un grupo. Auditoría UX 2.2 (decisiones de Jürgen del 15-oct):
//  - L13-2 (variante 2): un pago que te toca confirmar sube a una tarjeta arriba de todo, «Ana dice que te pagó S/ 50 ·
//    ¿Lo recibiste?», con «Sí, lo recibí» y «No me llegó», que pregunta antes de quitarlo.
//  - L13-1 (variante 3 combinada): arriba lo tuyo (cuánto te deben o debes) y debajo «Para quedar a mano» con cada deuda
//    en una tarjeta con avatares; las tuyas, resaltadas y con «Saldar». Sin la lista de saldo por miembro: el cuadro de
//    arriba y las deudas ya dicen quién debe a quién con palabras, no solo con color.
//  - Decisión 37 de la revisión 2.3 (C1, reabre L13-1): las deudas de los demás también llevan «Saldar». Lo que apunta
//    alguien que no paga ni recibe queda «Falta que <quien recibe> lo confirme», y la lista dice quién lo apuntó.
//  - Decisión 36 de la revisión 2.3 (A1): con «Menos pagos» juntando deudas en un grupo de 3 o más, una línea al pie lo
//    dice y deja ver las de cada par (solo mirar: sin «Saldar», y la opción del grupo no se toca).
//  - Pago por confirmar, opción B (Jürgen, 2026-11-13): una deuda con un pago esperando lo dice en su tarjeta, «Saldar»
//    ofrece solo lo que queda fuera de ese pago, y «Sí, lo recibí» avisa si el pago ya no cabe en la deuda
//    (`GroupPendingSettlementLogic`).
//  - YAL-892 (GRU-30), como en Yala web: «Recordar» en lo que te deben y, si no debes nada, «Marcar todo como pagado»
//    (`RecordarYMarcarTodoLogic`).
//

import SwiftUI

struct GroupBalancesView: View {

    let balances: [MemberBalance]
    let debts: [Debt]
    /// Las de cada par, sin juntar (`GroupDetailViewModel.pairDebts`). Vacías sin «Menos pagos».
    var pairDebts: [Debt] = []
    var pairDebtsWereConverted = false
    /// «Menos pagos entre ustedes» del grupo.
    var simplifyDebts = false
    let settlements: [SplitSettlement]
    let memberNameLookup: [String: String]
    /// Quién eres en este grupo. `nil` (sin resolver): no hay «lo tuyo» y ninguna deuda lleva botón.
    var currentUserMemberID: String?
    /// Miembros activos: en una deuda entre otros, «Saldar» solo si quien recibe puede confirmarlo (decisión 37, C1).
    var activeMemberIDs: Set<String> = []
    var groupColorHex: String = "#8B5CF6"

    /// True si los balances/debts vienen de consolidar multiples monedas a una sola.
    /// Drives `isEstimate` (prefijo "≈") cuando hubo conversión real.
    var balancesWereConverted: Bool = false
    var debtsWereConverted: Bool = false

    // Callbacks (optional for backwards compatibility)
    var onSettleDebt: ((Debt) -> Void)?
    var onConfirmSettlement: ((SplitSettlement) -> Void)?
    var onRejectSettlement: ((SplitSettlement) -> Void)?
    /// Eliminar una liquidación YA CONFIRMADA. Las pendientes se rechazan (`onRejectSettlement`),
    /// no se eliminan: son dos gestos distintos sobre estados distintos.
    var onDeleteSettlement: ((SplitSettlement) -> Void)?
    /// UX 2.2 · L13-10: «Añadir saldo inicial» también aquí, junto a las deudas. Solo quien creó el grupo puede (`nil`
    /// para los demás: no se pinta).
    var onAddOpeningBalance: (() -> Void)?
    /// Lote 06 de mejoras 2.3: el grupo tiene algún gasto o pago apuntado. Sin nada, Saldos dice «Sin gastos» y no
    /// «¡Están al día!», que en un grupo recién creado era falso.
    var hasExpenses = true
    var hasSettlements = true
    /// Compartido · detalle de persona (lote 2): la cifra con el filtro de grupo en el sitio de la del grupo, y siempre a
    /// la vista (sin ella no se podría cambiar de filtro con todo a mano). `nil` en el detalle de grupo.
    var header: AnyView?
    /// Mascota Yala IA, punto 22: el grupo cuyos saldos se ven, para decir «Cuentas claras» una vez por saldo. `nil`
    /// (detalle de persona de Compartido): no se dice.
    var cuentasClarasGrupo: CuentasClarasGrupo?
    /// YAL-892: el nombre del grupo que dice el mensaje de «Recordar». `nil` (detalle de persona de Compartido): sin botón.
    var groupName: String?
    /// YAL-892: «Marcar todo como pagado». `nil`: no se ofrece.
    var onMarkAllPaid: (([Debt]) -> Void)?

    struct CuentasClarasGrupo: Equatable {
        let id: String
        let nombre: String
    }

    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = 32 // A11Y-DT: @ScaledMetric
    @ScaledMetric(relativeTo: .body) private var largeAvatarSize: CGFloat = 40 // A11Y-DT: @ScaledMetric

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    /// Liquidación elegida en el menú de la fila, a la espera del diálogo de confirmación.
    @State private var settlementToDelete: SplitSettlement?
    @State private var showDeleteSettlementConfirm = false
    /// L13-2: «No me llegó» pregunta antes de quitar el pago (antes la ✗ lo borraba al primer toque).
    @State private var settlementToReject: SplitSettlement?
    @State private var showRejectConfirm = false
    /// A1: qué deudas se ven en «Para quedar a mano». Local a esta pantalla: mirar las de cada par no cambia el grupo.
    @State private var shownDebts: GroupMenosPagosNoteLogic.Shown = .simplified
    /// Opción B: un «Sí, lo recibí» cuyo pago ya no cabe en la deuda espera aquí la respuesta del aviso.
    @State private var settlementToConfirmOver: SplitSettlement?
    @State private var showConfirmOver = false
    /// YAL-892: el mensaje de «Recordar» que se está compartiendo.
    @State private var reminder: Reminder?
    /// YAL-892: los pagos que apuntaría «Marcar todo como pagado», a la espera de la confirmación.
    @State private var debtsToMark: [Debt]?
    @State private var showMarkAllConfirm = false

    private struct Reminder: Identifiable {
        let id = UUID()
        let text: String
    }

    /// La huella del saldo para la que se dijo «Cuentas claras» en esta visita: sigue a la vista mientras se está aquí,
    /// aunque ya conste como dicha.
    @State private var cuentasClarasDichaEnEstaVisita: String?

    private var showsMenosPagosNote: Bool {
        GroupMenosPagosNoteLogic.showsNote(
            simplifyDebts: simplifyDebts, activeMemberCount: activeMemberIDs.count, simplified: debts, pairs: pairDebts)
    }

    /// Las de cada par solo con la línea a la vista: si deja de salir (alguien saldó), vuelven las juntadas.
    private var showsPairs: Bool { showsMenosPagosNote && shownDebts == .pairs }

    /// «≈» de lo que se ve en «Para quedar a mano»: el de las juntadas o el de las de cada par.
    private var listedDebtsWereConverted: Bool { showsPairs ? pairDebtsWereConverted : debtsWereConverted }

    private var pendingForMe: [SplitSettlement] {
        guard onConfirmSettlement != nil else { return [] }
        return settlements.filter {
            GroupBalancesPresentationLogic.needsMyConfirmation(
                isConfirmed: $0.isConfirmed, toMemberID: $0.toMemberID, currentUserMemberID: currentUserMemberID)
        }
    }

    /// Los pagos tal como los lee `GroupPendingSettlementLogic`.
    private var payments: [GroupPendingSettlementLogic.Payment] {
        settlements.map { Self.payment($0) }
    }

    private static func payment(_ settlement: SplitSettlement) -> GroupPendingSettlementLogic.Payment {
        GroupPendingSettlementLogic.Payment(
            fromMemberID: settlement.fromMemberID, toMemberID: settlement.toMemberID, amount: settlement.amount,
            currencyCode: settlement.currencyCode, isConfirmed: settlement.isConfirmed)
    }

    private var listedSettlements: [SplitSettlement] {
        let shownAbove = Set(pendingForMe.map(\.id))
        return settlements.filter { !shownAbove.contains($0.id) }
    }

    var body: some View {
        let pending = pendingForMe
        if header == nil && balances.isEmpty && debts.isEmpty && pending.isEmpty {
            let isNew = GroupBalancesPresentationLogic.emptyState(
                hasExpenses: hasExpenses, hasSettlements: hasSettlements) == .noEntries
            VStack(spacing: DS.Spacing.lg) {
                YalaEmptyState(
                    icon: isNew ? "receipt" : "checkmark.circle",
                    title: isNew ? L10n.Groups.Expense.noExpenses : L10n.Groups.Balance.noDebts,
                    actionTitle: onAddOpeningBalance == nil ? nil : L10n.Groups.OpeningBalance.addButton,
                    action: onAddOpeningBalance,
                    actionAccessibilityIdentifier: "balances_opening_balance_add",
                    // Con el grupo en cero la Gota es la de «Cuentas claras» (debajo): el vacío no pone otra.
                    mascota: isNew ? .segunIcono : .ninguna
                )
                // Mascota Yala IA, punto 22: con movimientos y nadie debiendo, el grupo quedó en cero.
                if !isNew {
                    cuentasClarasLine
                        .padding(.horizontal, DS.Spacing.lg)
                }
            }
        } else {
            ScrollView {
                VStack(spacing: DS.Spacing.xxl) {
                    if let header {
                        header
                    }
                    if !pending.isEmpty {
                        VStack(spacing: DS.Spacing.md) {
                            ForEach(pending, id: \.id) { pendingCard($0) }
                        }
                    }

                    if header == nil, !balances.isEmpty || !debts.isEmpty,
                       let summary = GroupBalancesPresentationLogic.summary(
                        debts: debts, currentUserMemberID: currentUserMemberID) {
                        summaryCard(summary)
                    }

                    // Mascota Yala IA, punto 22: bajo «En este grupo nadie debe nada».
                    if header == nil, debts.isEmpty, pending.isEmpty, hasExpenses || hasSettlements {
                        cuentasClarasLine
                    }

                    if !debts.isEmpty {
                        if cuentasClarasGrupo != nil {
                            MascotaDentroDeGrupoView(dice: .pagosPendientes(shownDebtCards.count))
                        }
                        debtsSection
                    }

                    if let onAddOpeningBalance {
                        addOpeningBalanceButton(onAddOpeningBalance)
                    }

                    let listed = listedSettlements
                    if !listed.isEmpty {
                        settlementsSection(listed)
                    }
                }
                .padding(.top, DS.Spacing.sm)
                .padding(.bottom, DS.Spacing.safeBottom)
                // Card C3: una liquidación que se confirma (pasa de «por confirmar» a la lista), se rechaza o se borra
                // entra y se va fundiéndose. Cada lista con su prefijo: confirmarla es salir de una y entrar en otra.
                .animatesRowEdits(ids: pending.map { "pending-\($0.id)" } + listedSettlements.map { "listed-\($0.id)" })
                // Ventana ancha: los saldos a 700 pt, centrados (decisión 7 de la revisión 2.3).
                .readableColumn()
            }
            .scrollViewGlassEdges()
            .confirmationDialog(
                L10n.Groups.Settlement.deleteTitle,
                isPresented: $showDeleteSettlementConfirm,
                titleVisibility: .visible
            ) {
                Button(L10n.Action.delete, role: .destructive) {
                    if let settlement = settlementToDelete {
                        onDeleteSettlement?(settlement)
                    }
                    settlementToDelete = nil
                }
                // Lote 13: con `role: .cancel` este diálogo (sale como popover) no pintaba la salida.
                Button(L10n.Common.cancel) { settlementToDelete = nil }
            } message: {
                Text(L10n.Groups.Settlement.deleteMessage)
            }
            // Una `.alert` y no un diálogo: pinta siempre las dos salidas (regla de `swiftui-ds.md`).
            // `presenting:` y no el `@State` leído dentro: el cierre se quedaría con el valor de antes (regla de
            // `swiftui-ds.md`, lote 8).
            .alert(L10n.Groups.Settlement.rejectQuestion, isPresented: $showRejectConfirm,
                   presenting: settlementToReject) { settlement in
                Button(L10n.UXL13.pendingRejectConfirm, role: .destructive) {
                    onRejectSettlement?(settlement)
                    settlementToReject = nil
                }
                .accessibilityIdentifier("group_pending_reject_confirm")
                Button(L10n.Common.cancel) { settlementToReject = nil }
                    .accessibilityIdentifier("group_pending_reject_cancel")
            } message: { settlement in
                Text(settlement.toMemberID == currentUserMemberID
                     ? L10n.UXL13.pendingRejectMessage(name(settlement.fromMemberID))
                     : L10n.UXL13.pendingRejectMessageOther)
            }
            // Opción B: «Sí, lo recibí» con un pago que ya no cabe en la deuda. Confirmarlo dejaría pagado de más; si es el
            // mismo pago apuntado dos veces, se quita aquí mismo.
            .alert(L10n.GruposSaldar23.confirmOverTitle, isPresented: $showConfirmOver,
                   presenting: settlementToConfirmOver) { settlement in
                Button(L10n.UXL13.pendingRejectConfirm, role: .destructive) {
                    onRejectSettlement?(settlement)
                    settlementToConfirmOver = nil
                }
                .accessibilityIdentifier("group_pending_over_remove")
                Button(L10n.GruposSaldar23.confirmAnyway) {
                    onConfirmSettlement?(settlement)
                    settlementToConfirmOver = nil
                }
                .accessibilityIdentifier("group_pending_over_confirm")
                // Con `.cancel`: con tres botones y ninguno de cancelar, el sistema añade otro «Cancelar» (salían dos).
                Button(L10n.Common.cancel, role: .cancel) { settlementToConfirmOver = nil }
                    .accessibilityIdentifier("group_pending_over_cancel")
            } message: { settlement in
                Text(confirmOverMessage(settlement))
            }
            .alert(L10n.SaldosDeGrupo.marcarTodoPregunta, isPresented: $showMarkAllConfirm,
                   presenting: debtsToMark) { debts in
                Button(L10n.SaldosDeGrupo.marcarTodo) {
                    onMarkAllPaid?(debts)
                    debtsToMark = nil
                }
                .accessibilityIdentifier("group_mark_all_confirm")
                Button(L10n.Common.cancel, role: .cancel) { debtsToMark = nil }
                    .accessibilityIdentifier("group_mark_all_cancel")
            } message: { debts in
                Text(L10n.SaldosDeGrupo.marcarTodoDetalle(
                    debts.count, joined(RecordarYMarcarTodoLogic.totales(debts), isEstimate: false)))
            }
            .sheet(item: $reminder) { reminder in
                ActivityView(activityItems: [reminder.text])
            }
        }
    }

    // MARK: - L13-2 · Un pago que te toca confirmar

    private func pendingCard(_ settlement: SplitSettlement) -> some View {
        let fromName = name(settlement.fromMemberID)
        let amount = appPreferences.currency(settlement.amount, currencyCode: settlement.currencyCode)
        return VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                avatar(fromName, size: largeAvatarSize)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(pendingTitle(settlement, fromName: fromName, amount: amount))
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L10n.UXL13.pendingQuestion)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.sm) { pendingButtons(settlement) }
                VStack(spacing: DS.Spacing.sm) { pendingButtons(settlement) }
            }
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.hotPink.opacity(0.16), in: RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
    }

    /// «Ana dice que te pagó S/ 50» o, si lo apuntó un tercero (C1), «Lucía apuntó que Ana te pagó S/ 50».
    private func pendingTitle(_ settlement: SplitSettlement, fromName: String, amount: String) -> String {
        if SettlementSaldar23Logic.recordedByThirdParty(
            fromMemberID: settlement.fromMemberID, toMemberID: settlement.toMemberID,
            recordedByMemberID: settlement.recordedByMemberID),
           let recorder = settlement.recordedByMemberID {
            return L10n.GruposSaldar23.pendingTitleOther(recorder: name(recorder), from: fromName, amount: amount)
        }
        return L10n.UXL13.pendingTitle(name: fromName, amount: amount)
    }

    @ViewBuilder
    private func pendingButtons(_ settlement: SplitSettlement) -> some View {
        Button {
            // El éxito lo vibra `GroupDetailViewModel.confirmSettlement` cuando el servicio confirma: aquí vibraba dos
            // veces, y también si fallaba (card pjum).
            // Opción B: si el pago ya no cabe en la deuda (otro pago la saldó), antes de confirmar se pregunta.
            if confirmCheck(settlement) == .fits {
                onConfirmSettlement?(settlement)
            } else {
                settlementToConfirmOver = settlement
                showConfirmOver = true
            }
        } label: {
            Text(L10n.UXL13.pendingYes)
                .font(DS.Typography.label)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Color.hotPink, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("group_pending_confirm_yes")

        Button {
            settlementToReject = settlement
            showRejectConfirm = true
        } label: {
            Text(L10n.UXL13.pendingNo)
                .font(DS.Typography.label)
                .foregroundStyle(.thAccentText)
                .padding(.horizontal, DS.Spacing.lg)
                .frame(minHeight: 44)
                .background(Capsule().fill(.thAccent.opacity(0.14)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("group_pending_confirm_no")
    }

    /// Contra las deudas de cada par: «Menos pagos» junta deudas y la de esta pareja puede no salir como tarjeta.
    private func confirmCheck(_ settlement: SplitSettlement) -> GroupPendingSettlementLogic.ConfirmCheck {
        GroupPendingSettlementLogic.confirmCheck(
            Self.payment(settlement),
            pairDebts: simplifyDebts ? pairDebts : debts,
            debtsWereConverted: simplifyDebts ? pairDebtsWereConverted : debtsWereConverted)
    }

    private func confirmOverMessage(_ settlement: SplitSettlement) -> String {
        let from = name(settlement.fromMemberID)
        let amount = appPreferences.currency(settlement.amount, currencyCode: settlement.currencyCode)
        switch confirmCheck(settlement) {
        case .exceeds(let owed):
            return L10n.GruposSaldar23.confirmOverExceeds(
                from: from, owed: appPreferences.currency(owed, currencyCode: settlement.currencyCode), amount: amount)
        case .alreadySettled, .fits:
            return L10n.GruposSaldar23.confirmOverSettled(from: from, amount: amount)
        }
    }

    // MARK: - L13-1 · Lo tuyo, arriba

    /// La misma cifra grande que en Gastos (lienzo «Una sola Yala», 3A): antes, una tarjeta en cristal teñido.
    private func summaryCard(_ summary: GroupBalancesPresentationLogic.Summary) -> some View {
        GroupBalanceHero(
            owedToMe: summary.owedToMe,
            iOwe: summary.iOwe,
            scope: .group,
            isEstimate: debtsWereConverted,
            crossDebts: GroupBalancesPresentationLogic.crossDebts(debts: debts, currentUserMemberID: currentUserMemberID)
        )
    }

    // MARK: - Mascota Yala IA · punto 22, cuentas claras

    /// La huella del saldo en cero: los pagos del grupo (`MascotaGruposFrase.huella`).
    private var cuentasClarasHuella: String {
        MascotaGruposFrase.huella(pagos: settlements.map(\.id))
    }

    /// «Nadie debe nada en Viaje a Cusco. Si alguien suma un gasto, te aviso.», con la Gota en «cuentas claras», una sola
    /// vez por saldo. Se apunta como dicha al aparecer; mientras dura la visita sigue a la vista. Apagada en Grupos, ni
    /// sale ni se apunta. Dicha ya, la Gota sigue ahí con otra frase (build 7 · lote 3): nunca las dos a la vez.
    @ViewBuilder
    private var cuentasClarasLine: some View {
        let huella = cuentasClarasHuella
        if let grupo = cuentasClarasGrupo, appPreferences.muestraMascota(en: .grupos),
           cuentasClarasDichaEnEstaVisita == huella
            || MascotaGruposFrase.tocaDecir(grupoID: grupo.id, huella: huella) {
            HStack(alignment: .center, spacing: DS.Spacing.sm) {
                MascotaGota(estado: .cuentasClaras, lado: MascotaLado.chico, paleta: MascotaPaleta(tema: theme))
                Text(MascotaGruposText.cuentasClaras(grupo: grupo.nombre))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("group_balances_cuentas_claras")
            }
            .onAppear {
                cuentasClarasDichaEnEstaVisita = huella
                MascotaGruposFrase.marcarDicha(grupoID: grupo.id, huella: huella)
            }
        } else if cuentasClarasGrupo != nil {
            MascotaDentroDeGrupoView(dice: .saldosAlDia)
        }
    }

    // MARK: - L13-1 · Para quedar a mano

    /// Las tarjetas a la vista: las juntadas o las de cada par.
    private var shownDebtCards: [GroupBalancesPresentationLogic.DebtCard] {
        GroupBalancesPresentationLogic.debtCards(
            debts: showsPairs ? pairDebts : debts, currentUserMemberID: currentUserMemberID)
    }

    private var debtsSection: some View {
        let cards = shownDebtCards
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            YalaSectionHeader(L10n.UXL13.settleUpTitle)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: DS.Spacing.md) {
                ForEach(cards) { debtCard($0) }
            }

            let markable = debtsMarkable
            if !markable.isEmpty {
                markAllButton(markable)
            }

            if showsMenosPagosNote {
                menosPagosNote
            }
        }
        // Si la línea se va (alguien saldó, o se apagó «Menos pagos»), la próxima vez que vuelva enseña las juntadas,
        // que son las que se saldan: no se queda pegada en las de cada par.
        .onChange(of: showsMenosPagosNote) { _, shows in
            if !shows { shownDebts = .simplified }
        }
    }

    /// A1 · «Yala juntó las deudas…» con «Ver las deudas de cada par», o al revés cuando ya se ven las de cada par.
    private var menosPagosNote: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(showsPairs ? L10n.Lote23Chico.pairsNote : L10n.Lote23Chico.simplifiedNote)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("group_balances_menos_pagos_note")
            Button {
                DS.Haptic.selection()
                shownDebts = showsPairs ? .simplified : .pairs
            } label: {
                Text(showsPairs ? L10n.Lote23Chico.showSimplified : L10n.Lote23Chico.showPairs)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.thAccentText)
                    .frame(minHeight: DS.Button.actionSize, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("group_balances_menos_pagos_toggle")
        }
        .padding(.horizontal, DS.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func debtCard(_ card: GroupBalancesPresentationLogic.DebtCard) -> some View {
        let fromName = name(card.fromMemberID)
        let toName = name(card.toMemberID)
        let amounts = card.debts.map { GroupBalancesPresentationLogic.CurrencyAmount(currencyCode: $0.currencyCode, amount: $0.amount) }
        let amountsText = joined(amounts, isEstimate: listedDebtsWereConverted)
        return VStack(alignment: .leading, spacing: DS.Spacing.md) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.sm) { pairLabel(card, from: fromName, to: toName) }
                VStack(alignment: .leading, spacing: DS.Spacing.xs) { pairLabel(card, from: fromName, to: toName) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(debtA11yLabel(card, from: fromName, to: toName, amounts: amountsText))

            // Las de cada par son para mirar: se salda sobre las del grupo (A1).
            // Opción B: lo que ya cubre un pago por confirmar no se ofrece saldar otra vez.
            let settleable = card.debts.compactMap { GroupPendingSettlementLogic.debtToSettle($0, payments: payments) }
            let offersSettle = !showsPairs && onSettleDebt != nil && !settleable.isEmpty
                && SettlementSaldar23Logic.offersSettle(
                    involvesMe: card.involvesMe, currentUserMemberID: currentUserMemberID,
                    receiverCanConfirm: activeMemberIDs.contains(card.toMemberID))
            let settle = offersSettle ? settleButton(card, debts: settleable) : nil
            if let groupName, !showsPairs, card.isOwedToMe, !settleable.isEmpty {
                // Con «Recordar» al lado, un importe en dos monedas puede no caber: baja a su línea.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                        debtAmount(amountsText, card)
                        Spacer(minLength: DS.Spacing.sm)
                        remindButton(settleable, name: fromName, groupName: groupName)
                        settle
                    }
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        debtAmount(amountsText, card)
                        HStack(spacing: DS.Spacing.sm) {
                            remindButton(settleable, name: fromName, groupName: groupName)
                            settle
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        debtAmount(amountsText, card)
                        remindButton(settleable, name: fromName, groupName: groupName)
                        settle
                    }
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    debtAmount(amountsText, card)
                    Spacer(minLength: DS.Spacing.sm)
                    settle
                }
            }

            ForEach(card.debts) { debt in
                if let pending = GroupPendingSettlementLogic.pending(on: debt, payments: payments) {
                    pendingNote(pending, currencyCode: debt.currencyCode)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Tarjeta de la app, como un presupuesto (lienzo «Una sola Yala»): antes, cristal teñido de índigo.
        .panelCard()
        // Sin identificador en la tarjeta: en un contenedor pisa el de su botón «Saldar» (regla de `testing.md`).
    }

    private func debtAmount(_ text: String, _ card: GroupBalancesPresentationLogic.DebtCard) -> some View {
        Text(text)
            .font(DS.Typography.headline)
            .foregroundStyle(amountColor(card))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
    }

    // MARK: - YAL-892 · Recordar y Marcar todo como pagado

    /// El segundo botón de la tarjeta, en el tono suave de «No me llegó»: el principal sigue siendo «Saldar».
    /// `debts`: lo que falta, sin lo que ya cubre un pago por confirmar.
    private func remindButton(_ debts: [Debt], name: String, groupName: String) -> some View {
        Button {
            DS.Haptic.light()
            reminder = Reminder(text: reminderText(debts, name: name, groupName: groupName))
        } label: {
            Text(L10n.SaldosDeGrupo.recordar)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.thAccentText)
                .padding(.horizontal, DS.Spacing.lg)
                .frame(minHeight: 44)
                .background(Capsule().fill(.thAccent.opacity(0.14)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.SaldosDeGrupo.recordar + ", " + name)
        .accessibilityIdentifier("group_debt_remind")
    }

    /// Lo lee otra persona: el importe va siempre a la vista, aunque el ojo tape los tuyos.
    private func reminderText(_ debts: [Debt], name: String, groupName: String) -> String {
        let amount = debts
            .map { appPreferences.currencySinTapar($0.amount, currencyCode: $0.currencyCode, isEstimate: debtsWereConverted) }
            .joined(separator: " + ")
        return L10n.SaldosDeGrupo.mensaje(nombre: name, importe: amount, grupo: groupName)
    }

    private var debtsMarkable: [Debt] {
        guard onMarkAllPaid != nil, !showsPairs else { return [] }
        return RecordarYMarcarTodoLogic.pagosPorMarcar(
            debts: debts, currentUserMemberID: currentUserMemberID, activeMemberIDs: activeMemberIDs,
            payments: payments, debtsWereConverted: debtsWereConverted)
    }

    private func markAllButton(_ debts: [Debt]) -> some View {
        Button {
            debtsToMark = debts
            showMarkAllConfirm = true
        } label: {
            Label(L10n.SaldosDeGrupo.marcarTodo, systemImage: "checkmark.circle.fill")
                .font(DS.Typography.label)
                .foregroundStyle(theme.accentText)
                .frame(maxWidth: .infinity, minHeight: DS.Button.actionSize, alignment: .leading)
                .padding(.horizontal, DS.Spacing.sm)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("group_mark_all_paid")
    }

    /// «Tú pagas a Ana» / «Beto te paga» / «Beto paga a Ana»: lo tuyo va en segunda persona (con «Tú» + «paga a» salía
    /// «Tú paga a Ana», «You pays to», y del otro lado «Beto paga a Tú»; lote 06 de mejoras 2.3).
    @ViewBuilder
    private func pairLabel(_ card: GroupBalancesPresentationLogic.DebtCard, from: String, to: String) -> some View {
        let role = GroupBalancesPresentationLogic.pairRole(
            fromMemberID: card.fromMemberID, toMemberID: card.toMemberID, currentUserMemberID: currentUserMemberID)
        HStack(spacing: DS.Spacing.sm) {
            avatar(from, size: avatarSize)
            Text(role == .youPay ? L10n.UXL13.youPayTo : from)
                .font(DS.Typography.subheadlineEmphasized)
                .lineLimit(1)
        }
        HStack(spacing: DS.Spacing.sm) {
            switch role {
            case .paysYou:
                Text(L10n.GroupsNecesarias06.paysYou)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            case .youPay, .others:
                if role == .others {
                    Text(L10n.Groups.Settlement.payTo)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                avatar(to, size: avatarSize)
                Text(to)
                    .font(DS.Typography.subheadlineEmphasized)
                    .lineLimit(1)
            }
        }
    }

    /// «Hay un pago de S/ 50 por confirmar»: la deuda sigue (los saldos solo cuentan lo confirmado), pero ya hay un pago
    /// esperando.
    private func pendingNote(_ pending: GroupPendingSettlementLogic.PendingOnDebt, currencyCode: String) -> some View {
        let amount = appPreferences.currency(pending.pendingAmount, currencyCode: currencyCode)
        return Label {
            Text(pending.count == 1
                 ? L10n.GruposSaldar23.pendingOnDebtOne(amount)
                 : L10n.GruposSaldar23.pendingOnDebtMany(amount))
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "clock")
        }
        .font(DS.Typography.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("group_debt_pending_note")
    }

    private func debtA11yLabel(
        _ card: GroupBalancesPresentationLogic.DebtCard, from: String, to: String, amounts: String
    ) -> String {
        switch GroupBalancesPresentationLogic.pairRole(
            fromMemberID: card.fromMemberID, toMemberID: card.toMemberID, currentUserMemberID: currentUserMemberID) {
        case .youPay: L10n.UXL13.debtA11yMe(to: to, amounts: amounts)
        case .paysYou: L10n.GroupsNecesarias06.debtA11yToMe(from: from, amounts: amounts)
        case .others: L10n.UXL13.debtA11y(from: from, to: to, amounts: amounts)
        }
    }

    /// Una moneda: un botón. Varias: un menú con un «Saldar» por moneda — cada pago se apunta en su moneda y nunca se
    /// mezclan. Las deudas entre otros llevan su propio id (`group_debt_settle_others`, C1).
    @ViewBuilder
    /// `debts`: las de la tarjeta menos lo que ya cubren los pagos por confirmar (opción B).
    private func settleButton(_ card: GroupBalancesPresentationLogic.DebtCard, debts: [Debt]) -> some View {
        let id = card.involvesMe ? "group_debt_settle" : "group_debt_settle_others"
        if debts.count == 1, let debt = debts.first {
            Button { onSettleDebt?(debt) } label: { settleLabel }
                .buttonStyle(.plain)
                .accessibilityHint(L10n.Groups.Settlement.settleHint)
                .accessibilityIdentifier(id)
        } else {
            Menu {
                ForEach(debts) { debt in
                    Button(appPreferences.currency(debt.amount, currencyCode: debt.currencyCode,
                                                   isEstimate: debtsWereConverted)) {
                        onSettleDebt?(debt)
                    }
                }
            } label: { settleLabel }
                .buttonStyle(.plain)
                .accessibilityHint(L10n.Groups.Settlement.settleHint)
                .accessibilityIdentifier(id)
        }
    }

    /// El botón de acento de la app («Nuevo registro», «Crear mi plan»), no la cápsula rosa de antes.
    private var settleLabel: some View {
        Text(L10n.UXL13.settle)
            .font(DS.Typography.subheadlineEmphasized)
            .foregroundStyle(theme.onAccent)
            .padding(.horizontal, DS.Spacing.lg)
            .frame(minHeight: 44)
            .background(theme.accent, in: Capsule())
            .contentShape(Capsule())
    }

    /// Lo tuyo en el color del texto, te deban o debas (Jürgen, 2026-10-30: en Grupos los montos no llevan color); lo
    /// que es entre otros, en gris.
    private func amountColor(_ card: GroupBalancesPresentationLogic.DebtCard) -> Color {
        guard card.involvesMe else { return .secondary }
        return Color.primary
    }

    // MARK: - L13-10 · Saldos iniciales

    /// La misma entrada que en Miembros («Añadir saldo inicial»), aquí, donde se buscan las deudas.
    private func addOpeningBalanceButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(L10n.Groups.OpeningBalance.addButton, systemImage: "plus.circle.fill")
                .font(DS.Typography.label)
                .foregroundStyle(theme.accentText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DS.Spacing.sm)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("balances_opening_balance_add")
    }

    // MARK: - Settlements Section

    private func settlementsSection(_ listed: [SplitSettlement]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            YalaSectionHeader(L10n.Groups.Balance.settlements)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: DS.Spacing.none) {
                ForEach(listed, id: \.id) { settlement in
                    settlementRow(settlement)

                    if settlement.id != listed.last?.id {
                        Divider()
                            .padding(.leading, DS.FormRow.paddingH)
                    }
                }
            }
            .solidCard(radius: DS.Radius.xl)
        }
    }

    /// Press SIMPLE sobre una liquidación CONFIRMADA abre su menú de acciones (la sección no es una
    /// `List`, así que swipe-to-delete no existe aquí).
    @ViewBuilder
    private func settlementRow(_ settlement: SplitSettlement) -> some View {
        if !settlement.isConfirmed, onRejectSettlement != nil {
            // Un pendiente que no te toca confirmar a ti (lo apuntaste tú, o es entre otros): antes la ✓/✗ salía en todos;
            // quitarlo se conserva aquí, con la misma pregunta que «No me llegó».
            Menu {
                Button(role: .destructive) {
                    settlementToReject = settlement
                    showRejectConfirm = true
                } label: {
                    Label(L10n.UXL13.pendingRejectConfirm, systemImage: "xmark.circle")
                }
            } label: {
                settlementRowContent(settlement)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("group_settlement_pending_menu_\(settlement.id.uuidString)")
        } else if settlement.isConfirmed, onDeleteSettlement != nil {
            Menu {
                Button(role: .destructive) {
                    settlementToDelete = settlement
                    showDeleteSettlementConfirm = true
                } label: {
                    Label(L10n.Groups.Settlement.deleteAction, systemImage: "trash")
                }
            } label: {
                settlementRowContent(settlement)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("group_settlement_menu_\(settlement.id.uuidString)")
        } else {
            settlementRowContent(settlement)
        }
    }

    private func settlementRowContent(_ settlement: SplitSettlement) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                HStack(spacing: DS.Spacing.xs) {
                    Text(name(settlement.fromMemberID))
                        .font(DS.Typography.body)

                    Image(systemName: "arrow.right")
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)

                    Text(name(settlement.toMemberID))
                        .font(DS.Typography.body)
                }

                HStack(spacing: DS.Spacing.xxs) {
                    Text(statusText(settlement))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(settlement.isConfirmed ? DS.Semantic.successForeground : .secondary)

                    Text("·")
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)

                    Text(Self.dateFormatter.string(from: settlement.date))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            AmountText(
                value: settlement.amount,
                currencyCode: settlement.currencyCode,
                font: DS.Typography.headline
            )
        }
        .padding(.horizontal, DS.FormRow.paddingH)
        .padding(.vertical, DS.FormRow.paddingV)
        // Lote 06 de mejoras 2.3: VoiceOver leía la fila a trozos («Tú», «flecha», «·»); ahora, una frase.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(settlementA11yLabel(settlement))
    }

    private func settlementA11yLabel(_ settlement: SplitSettlement) -> String {
        let amount = appPreferences.currency(settlement.amount, currencyCode: settlement.currencyCode)
        let date = Self.dateFormatter.string(from: settlement.date)
        let status = statusText(settlement)
        switch GroupBalancesPresentationLogic.pairRole(
            fromMemberID: settlement.fromMemberID, toMemberID: settlement.toMemberID,
            currentUserMemberID: currentUserMemberID) {
        case .youPay:
            return L10n.GroupsNecesarias06.settlementFromMe(
                to: name(settlement.toMemberID), amount: amount, date: date, status: status)
        case .paysYou:
            return L10n.GroupsNecesarias06.settlementToMe(
                from: name(settlement.fromMemberID), amount: amount, date: date, status: status)
        case .others:
            return L10n.GroupsNecesarias06.settlementOthers(
                from: name(settlement.fromMemberID), to: name(settlement.toMemberID), amount: amount, date: date,
                status: status)
        }
    }

    /// L13-2: un pendiente que queda en la lista espera a otra persona, y lo dice: «Falta que Beto lo confirme».
    /// C1 (decisión 37 de 2.3): si lo apuntó alguien que no paga ni recibe, delante va quién: «Lo apuntó Lucía · Falta
    /// que Ana lo confirme».
    private func statusText(_ settlement: SplitSettlement) -> String {
        if settlement.isConfirmed { return L10n.Groups.Balance.confirmed }
        if settlement.toMemberID == currentUserMemberID { return L10n.Groups.Balance.pending }
        let waiting = L10n.UXL13.pendingWaitingFor(name(settlement.toMemberID))
        guard SettlementSaldar23Logic.recordedByThirdParty(
            fromMemberID: settlement.fromMemberID, toMemberID: settlement.toMemberID,
            recordedByMemberID: settlement.recordedByMemberID),
              let recorder = settlement.recordedByMemberID else { return waiting }
        let who = recorder == currentUserMemberID
            ? L10n.GruposSaldar23.recordedByYou
            : L10n.GruposSaldar23.recordedBy(name(recorder))
        return who + " · " + waiting
    }

    // MARK: - Helpers

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    /// «Tú» para ti; el nombre del miembro para los demás.
    private func name(_ memberID: String) -> String {
        if let me = currentUserMemberID, memberID == me { return L10n.UXL13.you }
        return memberNameLookup[memberID] ?? "?"
    }

    private func joined(_ amounts: [GroupBalancesPresentationLogic.CurrencyAmount], isEstimate: Bool) -> String {
        amounts
            .map { appPreferences.currency($0.amount, currencyCode: $0.currencyCode, isEstimate: isEstimate) }
            .joined(separator: " + ")
    }

    private func avatar(_ name: String, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Color(hex: groupColorHex).opacity(0.22))
                .frame(width: size, height: size)
            Text(String(name.prefix(1)).uppercased())
                .font(DS.Typography.label)
                .foregroundStyle(Color(hex: groupColorHex))
        }
        .accessibilityHidden(true)
    }
}
