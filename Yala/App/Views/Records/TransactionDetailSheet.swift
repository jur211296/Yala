//
//  TransactionDetailSheet.swift
//  Yala
//
//  Sheet de detalle read-only de una transacción (Records). Detent fijo:
//  medium en iPhone (quick look estilo Wallet), large en iPad. Sin dragger ni
//  drag-to-edit; la edición se alcanza con el botón Editar, que cierra este
//  sheet y deja que el padre presente NewTransactionView en su `onDismiss`
//  (reemplazo de sheet nativo: este baja, el editor sube desde abajo). El padre
//  difiere la limpieza de `editingTransaction` vía pendingEditAfterDetail (VM).
//  Clasificación visual de la TX en TransactionDetailSheetLogic.
//
//  Diseño neutro: sobre el fondo transparent del detent medium los tintes
//  finos (pink/indigo) se pierden — monto, íconos y valores van en primary/
//  secondary; el color solo vive en fills sólidos (badge de categoría, dot de
//  cuenta, chips de tags). Hero compacto en línea para que la card de filas
//  quepa sin corte en medium.
//

import SwiftData
import SwiftUI

struct TransactionDetailSheet: View {
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = AppLocale.current
        f.setLocalizedDateFormatFromTemplate("dMMMy")
        return f
    }()

    /// La hora como la escribe el iPhone de la persona (12 o 24 horas).
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = AppLocale.current
        f.setLocalizedDateFormatFromTemplate("jmm")
        return f
    }()

    private static let rowIconWidth: CGFloat = 20

    let transaction: TransactionItem

    /// Dónde vive el detalle: hoja (iPhone, ventana estrecha), columna de detalle de Registros en una ventana
    /// ancha, o panel de Estadísticas › Registros en una ventana ancha. En columna no hay X —la columna no se
    /// cierra— ni detents, y Editar abre el editor directo.
    ///
    /// `pane`: como la columna, pero sin pila propia ni barra que tomar prestada. El chip Registros vive dentro de la
    /// pila de Estadísticas: meter ahí `.toolbar` o el título inline cambiaría la barra de Estadísticas (su título
    /// grande pasaría a inline y Editar se sumaría a sus botones). Así que lleva su propia cabecera, con X —cuando no
    /// caben lista y detalle, el panel tapa la lista y la X es la vuelta— y Editar.
    enum Presentation { case sheet, column, pane }
    var presentation: Presentation = .sheet

    /// Botón Editar. El padre marca pendingEditAfterDetail y cierra este sheet;
    /// al cerrarse presenta NewTransactionView (reemplazo de sheet nativo).
    let onEdit: () -> Void

    /// Cerrar el panel (`pane`): el padre vacía lo abierto. En hoja cierra `dismiss()` y en columna no hay X.
    var onClose: (() -> Void)? = nil

    /// «Duplicar» al pie (L8-4). `nil`: la pantalla que lo abre no lo ofrece. Solo sale si el registro se puede
    /// duplicar (`RecordContextActionLogic`, lo mismo que el menú de la fila).
    var onDuplicate: (() -> Void)? = nil

    /// «Eliminar» al pie (L8-4), ya confirmado: el detalle pregunta antes con la misma alerta que el menú y el editor
    /// (L8-7). Recibe qué hacer con las devoluciones del gasto. `nil`: no se ofrece.
    var onDelete: ((DevolucionesService.AlcanceDelBorrado) -> Void)? = nil

    /// El host borra con unos segundos para deshacer (`RecordPendingDeletion`, UX 2.2 · L15-13): Registros y Estadísticas
    /// › Registros. Los demás (Buscar, el Panel) borran en el acto, y la pregunta no puede prometer lo contrario.
    var deleteIsUndoable = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.tagCatalog) private var tagCatalog
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.usesLargeSheets) private var usesLargeSheets

    @State private var transferPartnerAccount: Account?
    @State private var scheduledPaymentName: String?
    @State private var goalNames: [String] = []
    @State private var isConfirmingDelete = false
    /// Las devoluciones que se quedarían sin este gasto, medidas al tocar «Eliminar».
    @State private var refundsOnDelete: DevolucionesAlEliminar?
    /// «Recurrente» del pie (encargo del 15-nov): el editor de recurrentes prellenado con este registro.
    @State private var showsRecurringFlow = false
    /// Cuotas 2.4: «Pasar a cuotas» / «Editar cuotas» de un gasto con tarjeta de crédito.
    @State private var showsInstallmentsEditor = false
    /// «Pasar a cuotas una parte» del saldo inicial de una tarjeta, o la parte ya pasada (card YAL-399).
    @State private var showsSaldoInicialEnCuotas = false
    /// Gasto de grupo (L8-5): su nombre y de dónde sale cada número. Se leen una vez al abrir.
    @State private var groupName: String?
    @State private var groupBreakdown: GroupExpenseBreakdownLogic.Breakdown?
    /// Grupos B (card 6): «Partir tu parte» de un registro puenteado, con la misma puerta que el puente.
    @State private var offersSplitLines = false
    @State private var showsSplitLines = false
    /// «Te devolvieron»: la lista de devoluciones de este gasto.
    @State private var showsDevoluciones = false
    /// El gasto de esta devolución, abierto desde su tarjeta.
    @State private var gastoAbierto: TransactionItem?

    /// Detent fijo: medium en ventana compacta / large en ventana ancha. Sin `selection` — ya no hay
    /// drag-to-edit que dispare cambios de modo.
    private var detent: PresentationDetent {
        TransactionDetailSheetLogic.initialDetent(usesLargeSheets: usesLargeSheets)
            .presentationDetent
    }

    var body: some View {
        // El registro puede irse con la ficha abierta (otro dispositivo, o el saldo inicial que se reemplaza al editarlo): en
        // iOS 27 leer un `@Model` borrado aborta.
        if transaction.isDeleted || transaction.modelContext == nil {
            Color.clear
        } else {
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch presentation {
        case .sheet:
            detailContent
                .presentationDetents([detent])
                .presentationDragIndicator(.hidden)
        case .column:
            columnContent
        case .pane:
            paneContent
        }
    }

    // MARK: - Detail content

    private var scrollContent: some View {
        ScrollView {
            if let bolsa = transaction.refundBagID {
                ConUnionDelGasto(bolsa: bolsa) { detailStack(papel: $0?.papel(de: transaction)) }
            } else {
                detailStack(papel: nil)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        // Duplicar y Eliminar a la vista, al pie y fuera del scroll: se ven sin descubrir la pulsación larga ni entrar
        // al editor, y Eliminar queda lejos de Editar (auditoría UX 2.2, L8-4, variante 1).
        .safeAreaInset(edge: .bottom, spacing: DS.Spacing.none) {
            if Self.pinsFooter(dynamicTypeSize) { pinnedFooter }
        }
        .alert(deleteTitle, isPresented: $isConfirmingDelete) {
            RecordDeleteButtons.buttons(refunds: refundsOnDelete) { alcance in
                // Al confirmar el borrado, no al abrir la pregunta (card C4; mapa de `DS.Haptic`).
                DS.Haptic.warning()
                onDelete?(alcance)
            }
        } message: {
            Text(deleteMessage)
        }
        .task(id: transaction.persistentModelID) { resolveGroup() }
        .sheet(isPresented: $showsRecurringFlow) {
            RecurringFromRecordSheet(record: transaction)
        }
        .sheet(isPresented: $showsInstallmentsEditor) {
            CompraEnCuotasEditorView(modo: transaction.installmentCount == nil
                                     ? .convertir(transaction) : .editar(transaction))
        }
        .sheet(isPresented: $showsSaldoInicialEnCuotas) {
            SaldoInicialEnCuotasView(modo: SaldoInicialEnCuotasService.esParte(transaction)
                                     ? .editar(transaction) : .nueva(transaction),
                                     permiteDevolver: false)
        }
        // Las dos cuelgan del scroll y no de la tarjeta: al quitar la devolución la tarjeta se va con la hoja abierta.
        .sheet(isPresented: $showsDevoluciones) {
            DevolucionesDelGastoSheet(gasto: transaction)
        }
        .abreRegistroDeLaUnion($gastoAbierto, desdeSuGasto: false)
        .sheet(isPresented: $showsSplitLines) {
            if let expenseID = transaction.splitExpenseID {
                GroupSplitLinesSheet(splitExpenseID: expenseID) { resolveGroup() }
            }
        }
    }

    /// `papel`: qué es este registro en la unión de un gasto con sus devoluciones; `nil` fuera de una.
    private func detailStack(papel: UnionDelGasto.Papel?) -> some View {
        VStack(spacing: DS.Spacing.lg) {
            compactHero(papel)
            switch papel {
            case .gasto(let cifras):
                MiParteGastoView(gasto: transaction, cifras: cifras) { showsDevoluciones = true }
            case .devolucion(let gasto):
                DevolucionDelGastoView(devolucion: transaction, gasto: gasto) { gastoAbierto = gasto }
            case nil:
                EmptyView()
            }
            detailsCard(papel)
            groupDeleteHint
            if !Self.pinsFooter(dynamicTypeSize) { footerActions }
        }
        .padding(.horizontal, DS.Spacing.xl)
        .padding(.top, DS.Spacing.md)
        .padding(.bottom, DS.Spacing.xl)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Cuotas 2.4

    /// Un gasto con tarjeta de crédito se puede pasar a cuotas (o editar sus cuotas). Ni transferencias, ni ajustes,
    /// ni gastos de grupo: lo que se factura en cuotas es una compra propia de la tarjeta.
    private var offersInstallments: Bool {
        transaction.amount < 0
            && CompraEnCuotasService.esTarjeta(transaction.account)
            && transaction.balanceAdjustmentType == nil
            && !isGroupRecord
    }

    /// «Cuotas · Pasar a cuotas ›» al contado; «Cuotas · 6 cuotas · Cuota 2 de 6 ›» con cuotas. Abre el mismo formulario
    /// (`.convertir` / `.editar`). Es una fila más de la tarjeta de detalles (`AdaptiveRowStack`), con el toque en la fila
    /// entera.
    private var installmentsRow: some View {
        Button {
            if offersInstallments { showsInstallmentsEditor = true } else { showsSaldoInicialEnCuotas = true }
        } label: {
            AdaptiveRowStack(spacing: DS.Spacing.md) {
                Image(systemName: "creditcard.and.123")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(width: Self.rowIconWidth)
                    .accessibilityHidden(true)

                Text(Cuotas24Text.recordLabel)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
            } trailing: {
                HStack(spacing: DS.Spacing.xs) {
                    Text(installmentsValue)
                        .font(DS.Typography.label)
                        .foregroundStyle(transaction.installmentCount == nil ? AnyShapeStyle(ThemeColor.thAccentText)
                                         : AnyShapeStyle(HierarchicalShapeStyle.primary))
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.FormRow.paddingV)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Cuotas24Text.recordLabel)
        .accessibilityValue(installmentsValue)
        .accessibilityIdentifier(!offersInstallments ? "transaction_detail_initial_balance_installments"
                                 : transaction.installmentCount == nil
                                 ? "transaction_detail_convert_installments" : "transaction_detail_installments")
    }

    /// El saldo inicial de una tarjeta que debe algo, o una parte suya ya pasada a cuotas (card YAL-399): la misma fila
    /// abre «Pasar a cuotas una parte» (o la parte).
    private var offersSaldoInicialEnCuotas: Bool {
        SaldoInicialEnCuotasService.ofrecePasar(transaction) || SaldoInicialEnCuotasService.esParte(transaction)
    }

    /// Lo que dice la fila: «Pasar a cuotas» al contado; con cuotas, cuántas y en cuál va.
    private var installmentsValue: String {
        guard let count = transaction.installmentCount else {
            return offersInstallments ? Cuotas24Text.recordConvert : SaldoInicialCuotasText.filaPasar
        }
        guard count >= 2 else { return installmentsDetail ?? Cuotas24Text.recordLabel }
        let total = Cuotas24Text.recordCount(count)
        guard let detalle = installmentsDetail else { return total }
        return total + " · " + detalle
    }

    private var installmentsDetail: String? {
        guard let terms = CreditCardReminderScheduler.installmentTerms(of: transaction) else { return nil }
        switch CompraEnCuotasLogic.estado(terms, hoy: .now, calendar: .current) {
        case .enCurso(let k, _, _, _): return Cuotas24Text.rowProgress(k, terms.cuotas)
        case .porEmpezar(let primerPago): return Cuotas24Text.rowStartsOn(Cuotas24Text.month(primerPago))
        case .terminada: return Cuotas24Text.rowFinished
        }
    }

    // MARK: - Pie: Duplicar y Eliminar (L8-4)

    private var rowActions: RecordContextActionLogic.Actions {
        RecordContextActionLogic.actions(.init(record: transaction))
    }

    private var isGroupRecord: Bool {
        // Grupos B: también la entrada de una recarga de tu parte, que no lleva puntero (D4).
        RecordContextActionLogic.Shape(record: transaction).isGroupRecord
    }

    /// «Hacer recurrente» sale donde sale Duplicar (lo ofrece el mismo host) y solo en lo que se puede hacer recurrente:
    /// ni de grupo, ni transferencias o ajustes, ni lo que ya es de un recurrente (`RecurringFromRecordLogic`).
    private var offersRecurring: Bool {
        // Una devolución no se repite: es de un gasto concreto.
        onDuplicate != nil && !(transaction.refundBagID != nil && transaction.amount > 0)
            && RecurringFromRecordService.offersMakeRecurring(transaction)
    }

    private var offersDuplicate: Bool { onDuplicate != nil && rowActions.canDuplicate }

    private var offersDelete: Bool { onDelete != nil && rowActions.canDelete }

    private var offersFooter: Bool { offersDuplicate || offersDelete || offersRecurring }

    /// Con texto de accesibilidad los botones ocupan casi toda la media altura y, fijos, tapaban hasta el importe
    /// (YAL-412): van al final del contenido.
    static func pinsFooter(_ size: DynamicTypeSize) -> Bool { !size.isAccessibilitySize }

    @ViewBuilder
    private var footerActions: some View {
        if offersFooter {
            // Los tres en una fila si caben; si no (un iPhone pequeño, texto grande), «Recurrente» arriba a todo lo ancho
            // y Duplicar y Eliminar debajo, como estaban.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.md) {
                    if offersDuplicate { duplicateButton }
                    if offersRecurring { recurringButton }
                    if offersDelete { deleteButton }
                }
                VStack(spacing: DS.Spacing.sm) {
                    if offersRecurring { recurringButton }
                    if offersDuplicate || offersDelete {
                        HStack(spacing: DS.Spacing.md) {
                            if offersDuplicate { duplicateButton }
                            if offersDelete { deleteButton }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var pinnedFooter: some View {
        if offersFooter {
            footerActions
                .padding(.horizontal, DS.Spacing.xl)
                .padding(.vertical, DS.Spacing.sm)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity)
                // Fijo al pie y con su cristal: sin él, las filas que suben por detrás se leían entre los dos botones.
                .background(.ultraThinMaterial)
        }
    }

    private var duplicateButton: some View {
        Button {
            onDuplicate?()
        } label: {
            Label(L10n.Action.duplicate, systemImage: "doc.on.doc")
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.md)
                .background(Color.secondary.opacity(0.18), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("transaction_detail_duplicate")
    }

    private var recurringButton: some View {
        Button {
            showsRecurringFlow = true
        } label: {
            Label(L10n.Action.recurring, systemImage: "repeat")
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.md)
                .background(Color.secondary.opacity(0.18), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        // VoiceOver dice qué hace, no solo «Recurrente».
        .accessibilityLabel(L10n.RecurringFromRecord.makeRecurring)
        .accessibilityIdentifier("transaction_detail_make_recurring")
    }

    private var deleteButton: some View {
        Button {
            refundsOnDelete = DevolucionesAlEliminar.medir([transaction], context: modelContext)
            isConfirmingDelete = true
        } label: {
            Label(L10n.Action.delete, systemImage: "trash")
                .font(DS.Typography.label)
                .foregroundStyle(DS.Semantic.errorForeground)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.md)
                .background(DS.Semantic.errorBackgroundSubtle, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("transaction_detail_delete")
    }

    /// Lo que viene de un grupo se borra desde el grupo: se dice dónde en vez de no ofrecer nada (L8-6). Va en el
    /// contenido, bajo la tarjeta: fijo al pie se montaba sobre la última fila (medido en el simulador el 17-oct).
    @ViewBuilder
    private var groupDeleteHint: some View {
        if isGroupRecord, onDelete != nil, !rowActions.canDelete {
            Text(L10n.UXL8.deleteFromGroupHint)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("transaction_detail_group_delete_hint")
        }
    }

    /// «¿Eliminar «Uber · S/ 26»?»: dice qué se borra (L8-7).
    private var deleteTitle: String {
        RecordDeleteConfirmationText.title(for: transaction, preferences: appPreferences)
    }

    private var deleteMessage: String {
        // Desde Registros se puede deshacer unos segundos (UX 2.2 · L15-13); desde Buscar o el Panel, no.
        RecordDeleteConfirmationText.message(for: transaction, undoable: deleteIsUndoable, refunds: refundsOnDelete)
    }

    // MARK: - Gasto de grupo (L8-5)

    /// El nombre del grupo y las patas del mismo gasto. Una vez por registro abierto; si algo no hidrató todavía (una
    /// pata sin cuenta), no se inventa nada y queda la fila «Grupos» de siempre.
    private func resolveGroup() {
        guard isGroupRecord else { return }
        if let zone = transaction.splitGroupZoneID {
            do {
                groupName = try modelContext.fetch(
                    FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.cloudKitZoneID == zone })
                ).first.map(\.name).flatMap { $0.isEmpty ? nil : $0 }
            } catch {
                #if DEBUG
                print("TransactionDetailSheet: Error fetching group name: \(error)")
                #endif
            }
        }
        guard let expenseID = transaction.splitExpenseID else { return }
        do {
            // Un saldo inicial de grupo (deuda de apertura importada) no es la parte de ningún gasto: sin desglose, como
            // en Estadísticas, que tampoco lo cuenta como gasto (revisión adversarial del lote 8).
            if let expenseUUID = UUID(uuidString: expenseID),
               try modelContext.fetch(
                   FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == expenseUUID && $0.isOpeningBalance })
               ).first != nil {
                return
            }
            let legs = try modelContext.fetch(
                FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitExpenseID == expenseID })
            )
            offersSplitLines = try GroupSplitLinesService.target(splitExpenseID: expenseID, context: modelContext)?
                .offersSplit ?? false
            guard !legs.contains(where: { $0.account == nil }) else { return }
            groupBreakdown = GroupExpenseBreakdownLogic.breakdown(legs: legs.map {
                .init(amount: $0.amount, isSystemAccount: $0.account?.isSystemAccount ?? false,
                      isSplitLineLeg: GroupSplitLinesBridgeLogic.isDerivedMarker($0.splitLinesRaw))
            })
        } catch {
            #if DEBUG
            print("TransactionDetailSheet: Error fetching group legs: \(error)")
            #endif
        }
    }

    private var editButton: some View {
        Button(L10n.Action.edit) {
            onEdit()
        }
        .fontWeight(.semibold)
        .foregroundStyle(Color.primary)
        .accessibilityIdentifier("transaction_detail_edit")
    }

    /// Columna de detalle de Registros: ya está dentro de la pila de su columna, así que no abre otra.
    private var columnContent: some View {
        scrollContent
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    editButton
                }
            }
            .yalaScreenBackground(.panel)
            .accessibilityIdentifier("transaction_detail_column")
            .task(id: transaction.persistentModelID) { resolveLinkedNames() }
    }

    /// Panel de Estadísticas › Registros: cabecera propia en vez de la barra de la pantalla (ver `Presentation`).
    private var paneContent: some View {
        VStack(spacing: DS.Spacing.none) {
            HStack {
                Button {
                    onClose?()
                } label: {
                    Image(systemName: "xmark")
                        .fontWeight(.medium)
                        .foregroundStyle(Color.primary)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel(L10n.Action.close)
                .accessibilityIdentifier("transaction_detail_close")

                Spacer()

                editButton
                    .buttonStyle(.glass)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)

            scrollContent
        }
        .yalaScreenBackground(.panel)
        // `.contain` ANTES del id: un id suelto en el contenedor pisa los de sus botones (X y Editar).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transaction_detail_pane")
        .task(id: transaction.persistentModelID) { resolveLinkedNames() }
    }

    private var detailContent: some View {
        NavigationStack {
            scrollContent
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                    .accessibilityIdentifier("transaction_detail_close")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    editButton
                }
            }
            .yalaScreenBackground(.partialSheet)
        }
        .accessibilityIdentifier("transaction_detail_sheet")
        .task { resolveLinkedNames() }
    }

    // MARK: - Classification

    private var isTransfer: Bool {
        transaction.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer
    }

    private var transactionType: TransactionType {
        switch TransactionDetailSheetLogic.kind(
            isTransfer: isTransfer,
            categoryIsIncome: transaction.category?.isIncome,
            amount: transaction.amount
        ) {
        case .expense: return .expense
        case .income: return .income
        case .transfer: return .transfer
        }
    }

    private var resolvedTags: [Tag] {
        TagDisplayResolver.tags(for: transaction, catalog: tagCatalog, order: appPreferences.tagsSortOrderNames)
    }

    /// Lo que el registro solo guarda como referencia: la otra cuenta, el pago planificado y sus metas.
    private func resolveLinkedNames() {
        resolveTransferPartner()
        resolveScheduledPayment()
        resolveGoals()
    }

    private func resolveScheduledPayment() {
        scheduledPaymentName = nil
        guard let id = transaction.scheduledPaymentID.flatMap(UUID.init(uuidString:)) else { return }
        do {
            let name = try modelContext.fetch(
                FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == id })
            ).first?.name.trimmingCharacters(in: .whitespacesAndNewlines)
            scheduledPaymentName = name?.isEmpty == false ? name : nil
        } catch {
            #if DEBUG
            print("TransactionDetailSheet: Error fetching scheduled payment: \(error)")
            #endif
        }
    }

    private func resolveGoals() {
        do {
            goalNames = TransactionDetailSheetLogic.goalNames(
                metaRef: transaction.metaRef,
                accountID: transaction.account?.shortcutID,
                goals: try modelContext.fetch(FetchDescriptor<SavingsGoal>(sortBy: [SortDescriptor(\.sortOrder)]))
            )
        } catch {
            #if DEBUG
            print("TransactionDetailSheet: Error fetching goals: \(error)")
            #endif
        }
    }

    private func resolveTransferPartner() {
        guard isTransfer else { return }
        let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: transaction, in: modelContext)
        transferPartnerAccount = partner?.account
    }

    // MARK: - Hero compacto (badge + monto en línea, nota · fecha debajo)

    private func compactHero(_ papel: UnionDelGasto.Papel?) -> some View {
        VStack(spacing: DS.Spacing.xs) {
            HStack(spacing: DS.Spacing.sm) {
                if papel?.gastoDevuelto != nil {
                    IconoDevolucion(lado: DS.Icon.badgeLarge)
                } else {
                    heroBadge
                }

                AmountText(
                    // Con «Solo gastos», un gasto sin «-» (lote E de la auditoría 2.4).
                    value: SoloGastosPulidoLogic.shownAmount(transaction),
                    currencyCode: transaction.currencyCode,
                    font: DS.Typography.largeTitle,
                    secondaryFont: DS.Typography.body,
                    tint: .primary,
                    forceFullPrecision: true
                )
            }

            noteAndDateLine
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// «Nota · fecha · hora» en una sola línea; sin nota, desde la fecha. Un registro de solo fecha no lleva hora (REG-46).
    private var noteAndDateLine: some View {
        let day = Self.dateFormatter.string(from: transaction.date)
        let dateText = TransactionDetailSheetLogic.showsTime(of: transaction.date)
            ? "\(day) · \(Self.timeFormatter.string(from: transaction.date))" : day
        let note = transaction.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        let notePart = Text(note).foregroundStyle(.primary)
        let separatorPart = Text(" · ").foregroundStyle(.secondary)
        let datePart = Text(dateText).foregroundStyle(.secondary)

        return Group {
            if note.isEmpty {
                datePart
            } else {
                Text("\(notePart)\(separatorPart)\(datePart)")
            }
        }
        .font(DS.Typography.subheadline)
        // La nota entera: cortada a una línea no se leía lo que la persona escribió (L8-4).
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var heroBadge: some View {
        // Réplica del subcategoryIcon de RecordRowView (fill sólido: legible
        // sobre el fondo transparent, a diferencia de un ícono tintado).
        let colorHex = transaction.category?.colorHex ?? AppConstants.defaultColorHex
        let iconName =
            transaction.subcategory?.iconName
            ?? transaction.category?.iconName
            ?? "tag.fill"

        return ZStack {
            Circle()
                .fill(isTransfer ? Color(.secondaryLabel) : Color(hex: colorHex))
                .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)

            Image(systemName: isTransfer ? "arrow.left.arrow.right" : iconName)
                .font(DS.Typography.label)
                .foregroundStyle(.white)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Details card (filas neutras, patrón TransactionSuccessView)

    private func detailsCard(_ papel: UnionDelGasto.Papel?) -> some View {
        VStack(spacing: DS.Spacing.none) {
            typeRow(esDevolucion: papel?.gastoDevuelto != nil)

            if isTransfer {
                transferAccountsRows
            } else if let account = transaction.account {
                accountRow(
                    icon: "creditcard",
                    label: L10n.Transaction.account,
                    account: account
                )
                // Cuotas, justo bajo la cuenta que las permite: se ve al abrir, sin desplazar (decisión 1A, 11-dic-2026).
                if offersInstallments || offersSaldoInicialEnCuotas {
                    installmentsRow
                }
            }

            if papel?.gastoDevuelto != nil {
                detailRow(icon: "tag", label: L10n.Transaction.category, value: DevolucionesEIngresoText.nombre)
            } else if !isTransfer {
                categoryRow
            }

            // La necesidad, en los gastos (en la fila va en la píldora; aquí faltaba). L8-4.
            if papel?.gastoDevuelto == nil, transaction.subcategory != nil, showsNeed {
                detailRow(
                    icon: "circle.lefthalf.filled",
                    label: L10n.Category.need,
                    value: transaction.effectiveNeed.displayName
                )
            }

            if !resolvedTags.isEmpty {
                tagsRow
            }

            if transaction.currencyCode != transaction.preferredCurrencyCode {
                conversionRow
            }

            if let breakdown = groupBreakdown {
                groupBreakdownRows(breakdown)
            } else if let splitTotal = transaction.splitTotalAmount {
                detailRow(
                    icon: "percent",
                    label: L10n.Split.totalAmount,
                    value: appPreferences.currency(
                        splitTotal,
                        currencyCode: transaction.currencyCode,
                        forceFullPrecision: true
                    )
                )
            }

            if let scheduledPaymentName {
                detailRow(
                    icon: "arrow.trianglehead.2.clockwise.rotate.90",
                    label: L10n.CashFlowPlan.scheduled,
                    value: scheduledPaymentName
                )
                .accessibilityIdentifier("transaction_detail_scheduled_payment")
            } else if transaction.scheduledPaymentID != nil {
                infoRow(
                    icon: "arrow.trianglehead.2.clockwise.rotate.90",
                    text: L10n.Planning.scheduledPayments
                )
            }

            if isGroupRecord {
                // El grupo por su nombre; sin él (aún no llegó), la fila «Grupos» de siempre.
                if let groupName {
                    detailRow(icon: "person.2.fill", label: L10n.UXL8.group, value: groupName)
                        .accessibilityIdentifier("transaction_detail_group")
                } else {
                    infoRow(icon: "person.2.fill", text: L10n.Groups.title)
                }
            }

            if !goalNames.isEmpty {
                detailRow(icon: "target", label: L10n.Planning.goals, value: goalNames.formatted(.list(type: .and, width: .narrow).locale(AppLocale.current)))
                    .accessibilityIdentifier("transaction_detail_goals")
            }

            if offersSplitLines {
                splitLinesRow
            }
        }
        .padding(.vertical, DS.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                .fill(.thCard)
        )
    }

    /// Grupos B (card 6): abre la hoja «Tu parte» de este gasto de grupo.
    private var splitLinesRow: some View {
        Button {
            showsSplitLines = true
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "scissors")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thAccentText)
                    .frame(width: Self.rowIconWidth)
                    .accessibilityHidden(true)
                Text(L10n.Groups.SplitLines.splitYourShare)
                    .font(DS.Typography.label)
                    .foregroundStyle(.thAccentText)
                Spacer(minLength: DS.Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.FormRow.paddingV)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("transaction_detail_split")
    }

    private var showsNeed: Bool {
        RecordRowPresentationLogic.showsNeedPill(
            isBalanceAdjustment: transaction.balanceAdjustmentType != nil,
            isIncome: TransactionClassificationLogic.isIncome(transaction),
            subcategoryIsSystem: transaction.subcategory?.isAnySystem ?? false
        )
    }

    /// «Pagaste», «Tu parte» y «Te deben»: de dónde sale el importe de un gasto de grupo (L8-5).
    @ViewBuilder
    private func groupBreakdownRows(_ breakdown: GroupExpenseBreakdownLogic.Breakdown) -> some View {
        if let paid = breakdown.youPaid {
            detailRow(icon: "creditcard", label: L10n.UXL8.youPaid, value: money(paid))
                .accessibilityIdentifier("transaction_detail_you_paid")
        }
        detailRow(icon: "person.fill", label: L10n.UXL8.yourShare, value: money(breakdown.yourShare))
            .accessibilityIdentifier("transaction_detail_your_share")
        if let owed = breakdown.owedToYou {
            detailRow(icon: "arrow.down.left", label: L10n.UXL8.owedToYou, value: money(owed))
                .accessibilityIdentifier("transaction_detail_owed_to_you")
        }
    }

    private func money(_ value: Double) -> String {
        appPreferences.currency(value, currencyCode: transaction.currencyCode, forceFullPrecision: true)
    }

    // MARK: - Rows (neutras: íconos/labels secondary, values primary)

    private func typeRow(esDevolucion: Bool) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            Image(systemName: esDevolucion ? "arrow.uturn.backward" : transactionType.iconName)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: Self.rowIconWidth)
                .accessibilityHidden(true)

            Text(L10n.Transaction.type)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            // La pata de una venta de grupo dice «Ingreso • Por cobrar» (o «Cobrado»), como su fila (card 00xj).
            Text(esDevolucion ? DevolucionesEMiParteText.tipo : RecordRowPresentationLogic.categoryCaption(
                transactionType.displayName, adjustmentType: transaction.balanceAdjustmentType,
                splitLinesRaw: transaction.splitLinesRaw))
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("transaction_detail_type")
    }

    private func detailRow(icon: String, label: String, value: String) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            Image(systemName: icon)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: Self.rowIconWidth)
                .accessibilityHidden(true)

            Text(label)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            Text(value)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
    }

    /// Fila informativa sin value (badge de origen: pago programado, grupo).
    private func infoRow(icon: String, text: String) -> some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: icon)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: Self.rowIconWidth)
                .accessibilityHidden(true)

            Text(text)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
    }

    private func accountRow(icon: String, label: String, account: Account) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            Image(systemName: icon)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: Self.rowIconWidth)
                .accessibilityHidden(true)

            Text(label)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            HStack(spacing: DS.Spacing.xs) {
                Circle()
                    .fill(Color(hex: account.colorHex))
                    .frame(width: DS.Chip.dotSize, height: DS.Chip.dotSize)
                Text(account.name)
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
    }

    /// Origen → destino del par de transferencia. Si el partner es ambiguo o
    /// huérfano (lookup nil) solo se muestra el lado propio — nunca se inventa.
    private var transferAccountsRows: some View {
        let ownIsOrigin = TransactionDetailSheetLogic.transferOwnAccountIsOrigin(
            amount: transaction.amount)
        let origin = ownIsOrigin ? transaction.account : transferPartnerAccount
        let destination = ownIsOrigin ? transferPartnerAccount : transaction.account

        return VStack(spacing: DS.Spacing.none) {
            if let origin {
                accountRow(
                    icon: "arrow.up.circle",
                    label: L10n.Transaction.origin,
                    account: origin
                )
            }
            if let destination {
                accountRow(
                    icon: "arrow.down.circle",
                    label: L10n.Transaction.destination,
                    account: destination
                )
            }
        }
    }

    private var categoryRow: some View {
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            Image(systemName: "tag")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: Self.rowIconWidth)
                .accessibilityHidden(true)

            Text(L10n.Transaction.category)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            VStack(alignment: .trailingUnlessStacked(dynamicTypeSize), spacing: DS.Spacing.xxs) {
                if let subcatName = transaction.subcategory?.name {
                    Text(subcatName)
                        .font(DS.Typography.label)
                        .foregroundStyle(.primary)
                }
                if let catName = transaction.category?.name {
                    Text(catName)
                        .font(
                            transaction.subcategory == nil
                                ? DS.Typography.label : DS.Typography.caption
                        )
                        .foregroundStyle(
                            transaction.subcategory == nil ? .primary : .secondary)
                }
                if transaction.subcategory == nil, transaction.category == nil {
                    Text(L10n.Report.uncategorized)
                        .font(DS.Typography.label)
                        .foregroundStyle(.primary)
                }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
    }

    private var tagsRow: some View {
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            Image(systemName: "number")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: Self.rowIconWidth)
                .accessibilityHidden(true)

            Text(L10n.Transaction.tags)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            // Chips réplica de RecordRowView.tagsRow (límite 3 + "+N") — fill
            // de color propio del tag (contenido del usuario, sólido y legible).
            HStack(spacing: DS.Spacing.xs) {
                ForEach(Array(resolvedTags.prefix(3)), id: \.persistentModelID) { tag in
                    Text(tag.name)
                        .font(DS.Typography.labelTiny)
                        .foregroundStyle(Color.contrastingText(for: Color(hex: tag.colorHex)))
                        .padding(.horizontal, DS.Chip.paddingV)
                        .padding(.vertical, DS.Spacing.xxs)
                        .background(
                            Capsule()
                                .fill(Color(hex: tag.colorHex))
                        )
                }

                if resolvedTags.count > 3 {
                    Text("+\(resolvedTags.count - 3)")
                        .font(DS.Typography.labelTiny)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
    }

    /// Monto convertido a la moneda preferida con la tasa snapshot persistida
    /// (sin recalcular — formato del exchangeRateChip del form). Si la conversión no se escribió
    /// (0 con nativo ≠ 0), se reconvierte con la tasa de ese día o, sin ella, la fila lo dice con
    /// texto: nunca pinta 0 como importe (`TransactionDetailSheetLogic.conversionDisplay`).
    private var conversionRow: some View {
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: Self.rowIconWidth)
                .accessibilityHidden(true)

            Text(L10n.Transaction.exchangeRate)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            VStack(alignment: .trailingUnlessStacked(dynamicTypeSize), spacing: DS.Spacing.xxs) {
                switch TransactionDetailSheetLogic.conversionDisplay(for: transaction, converter: currencyConverter) {
                case .amount(let value, let rate):
                    Text(
                        "≈ \(appPreferences.currency(value, currencyCode: transaction.preferredCurrencyCode, forceFullPrecision: true))"
                    )
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)

                    Text(L10n.Transaction.exchangeRateShort(ExchangeRateDisplayFormatter.string(rate)))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                case .missingRateForDay:
                    Text(L10n.Transaction.exchangeRateMissingForDay)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
    }
}

// MARK: - Detent mapping

extension TransactionDetailSheetLogic.Detent {
    fileprivate var presentationDetent: PresentationDetent {
        switch self {
        case .medium: return .medium
        case .large: return .large
        }
    }
}
