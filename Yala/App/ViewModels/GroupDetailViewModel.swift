//
//  GroupDetailViewModel.swift
//  Yala
//
//  ViewModel for a single group's detail — expenses, balances, debts, members.
//

import Foundation
import SwiftData
import UIKit

@MainActor
@Observable
final class GroupDetailViewModel {

    // MARK: - Dependencies

    private var modelContext: ModelContext?
    let group: SplitGroup

    // MARK: - Recalculation State (debounce — espejo de PanelViewModel)

    /// El freno compartido de Grupos: coalesce ráfagas de `onChange(dataVersion)` del sync remoto en
    /// un solo recálculo. Inyectable para que el coalescing se pruebe sin `applicationState`.
    @ObservationIgnored private let debouncer: RecalculationDebouncer

    // MARK: - Data

    private(set) var members: [SplitMember] = []
    private(set) var expenses: [SplitExpense] = []
    private(set) var shares: [SplitShare] = []
    private(set) var settlements: [SplitSettlement] = []
    private(set) var balances: [MemberBalance] = []
    private(set) var debts: [Debt] = []
    /// Decisión 36 de 2.3 (A1): las deudas de cada par, SIN juntar, para «Ver las deudas de cada par» de Saldos. Solo se
    /// calculan con «Menos pagos» encendido (sin él, `debts` ya son las de cada par); misma «una sola moneda» que `debts`.
    private(set) var pairDebts: [Debt] = []
    /// Las de cada par llevan «≈» por su cuenta: juntar puede anular la deuda en otra divisa (un ciclo en USD) y dejar
    /// `debtsWereConverted` en `false` mientras las de cada par sí se convirtieron.
    private(set) var pairDebtsWereConverted = false

    /// Progreso del presupuesto del grupo (G14), o `nil` si el grupo no tiene uno. Se recalcula en
    /// `recalculate()` como todo lo derivado, y no en la vista: `GroupBudgetLogic` deduplica y convierte
    /// divisas, y hacerlo en cada `body` lo repetiría en cada scroll.
    private(set) var budgetProgress: GroupBudgetProgress?

    /// `true` tras el primer `fetchData()` con éxito. Mientras es `false` el detalle muestra un
    /// skeleton en vez de contenido a medio poblar (espejo de `GroupsViewModel.hasLoadedOnce`).
    private(set) var isReady: Bool = false

    /// `true` desde el primer `setContext`. El detalle no monta sus pestañas hasta entonces: la carga es síncrona y va en
    /// su `onAppear`, así que montarlas antes ponía un esqueleto que se fundía encima de los gastos ya leídos (YAL-913).
    /// Si tras el intento aún no hay nada que enseñar (`isReady` sigue en `false`), el esqueleto sale como siempre.
    private(set) var entradaIntentada = false

    /// Card th4n: el grupo se abrió desde su aviso y el esqueleto se queda hasta que baje el cambio que avisa (o venza
    /// `notificationEntryHoldCeiling`). Mientras, un `fetchData()` carga pero no marca `isReady`.
    private var holdsForNotificationSync = false

    /// Lo que como mucho espera el grupo abierto desde su aviso antes de enseñar lo que ya hay. Lo que baje después entra
    /// igual en cuanto llega (la recarga del final de `refreshForNotificationEntry`).
    static let notificationEntryHoldCeiling: Duration = .seconds(4)

    /// Sube una vez por cada recálculo CON FRENO que llega a publicar (sync remoto, vuelta a primer
    /// plano); no sube con el `loadData()` directo de los gestos locales. Los Ajustes del grupo cuelgan
    /// de aquí y no de `dataVersion`: una ráfaga de N cambios remotos les cuesta un recálculo, no N, y
    /// leen los datos del VM cuando ya están recargados. Un recálculo cancelado no la sube.
    private(set) var coalescedReloadRevision: Int = 0

    /// Drives `isEstimate` del `AmountText` para prefijar "≈" solo cuando hubo conversión
    /// real (al menos un balance/debt original tenía currency ≠ `group.currencyCode`).
    private(set) var balancesWereConverted: Bool = false
    private(set) var debtsWereConverted: Bool = false

    // MARK: - Computed

    /// El nombre del grupo en la última carga. El detalle lo pinta como título mientras se cierra con el grupo ya borrado
    /// (salir de él, o un borrado por sync): leer `group.name` ahí abortaría en iOS 27.x.
    private(set) var groupName: String = ""

    /// El grupo se borró y el detalle lo soltó (`releaseDeletedGroup`): nada vuelve a leerlo.
    private(set) var isGroupReleased: Bool = false

    /// El grupo ya no se puede leer. `isDeleted` se lee sin riesgo en un modelo borrado. La otra mitad
    /// (`modelContext == nil`) la mira la VISTA: también es verdad en un grupo que nunca se insertó, como los de los tests.
    private var isGroupGone: Bool { isGroupReleased || group.isDeleted }

    /// memberID.uuidString → displayName (rebuilt in loadData)
    private(set) var memberNameLookup: [String: String] = [:]

    /// expense.id.uuidString → bridged personal TX1 (subcat manual o nil; nunca TX2 sistema).
    /// Permite renderizar icono+color de la subcat per-user en el feed.
    private(set) var txBridgeMap: [String: TransactionItem] = [:]

    /// `[nombre normalizado de subcategoría: (icono, colorHex)]` de las subcategorías locales.
    /// Fallback self-contained para el icono del feed cuando NO hay bridge personal (device fresco
    /// / re-onboardeado, no-participante, sesión solo-grupos): casa `SplitExpense.subcategoryName` —
    /// el nombre localizado del creador que viaja en el record — contra las subcategorías locales.
    /// SSOT compartida vía `GroupExpenseIconResolver.buildNameLookup`.
    private(set) var subcategoryNameLookup: [String: (iconName: String, colorHex: String)] = [:]

    /// expense.id → mi share. Filtrado por currentMemberID en loadData (no soy miembro → vacío).
    private(set) var mySharesByExpense: [UUID: SplitShare] = [:]

    /// uuidString del current member (para resolver perspectiva personal en el feed).
    var currentMemberID: String? { currentUserMember?.id.uuidString }

    /// Neto del usuario actual por moneda, para la banda de balance del header del detalle.
    /// `debts` ya respeta `showDebtsInSingleCurrency` (se consolida en `loadData`).
    var headerBalance: GroupHeaderBalance? {
        guard let currentMemberID else { return nil }
        return GroupBalanceService.computeGroupHeaderBalance(debts: debts, currentMemberID: currentMemberID)
    }

    /// Identidad RESUELTA (flag → `sub` del canal backend → identidad iCloud), no el flag pelado.
    ///
    /// `GroupsSyncClient.applyMember` NUNCA enciende `isCurrentUser`, y el único call-site de
    /// producción de `refreshCurrentUserFlags` está en el ARRANQUE (`AppBootstrapper:526`). Quien se
    /// une por el canal backend en sesión viva no tenía identidad local hasta reiniciar la app: de
    /// aquí cuelgan los dos banners de estado de `GroupDetailView` (:136 y :138), así que el
    /// rechazado se quedaba sin cartel y —porque `discardRejectedGroup` solo se llama desde ese
    /// banner— sin salida.
    var currentUserMember: SplitMember? { identidad.miembro }

    /// Quién soy en este grupo y qué puedo hacer, resuelto una vez y guardado mientras no cambie nada de lo que lo decide.
    ///
    /// Cada resolución lee la sesión en el Llavero (`CloudAuthService.currentUserID`), y el detalle lo pregunta en más de
    /// veinte sitios de su `body`: ~33 ms al abrir un grupo en un iPhone 14 (YAL-913). La clave se rehace en cada lectura
    /// con lo que NO cuesta —las filas, el grupo, los avisos de sesión, la identidad de iCloud—, así que un cambio de rol
    /// o de sesión se ve en el acto y la vista sigue observando a los miembros. Lo único que la clave no ve es la sesión
    /// que el SDK borra por su cuenta, que no avisa: esa la recoge la siguiente carga, que olvida lo guardado.
    private struct Identidad {
        struct Fila: Equatable {
            let id: PersistentIdentifier
            let userID: String?
            let memberKey: String?
            let cloudKitUserRecordID: String?
            let isCurrentUser: Bool
            let estado: String
            let role: String
            let esDueño: Bool
            let joinedAt: Date
        }

        struct Clave: Equatable {
            let filas: [Fila]
            let grupoEsMio: Bool
            let grupoDelBackend: Bool
            let sesion: Int
            let backend: Bool
            let iCloud: String?
        }

        let clave: Clave
        let miembro: SplitMember?
        let esAdmin: Bool
        let gestionaSaldosIniciales: Bool
    }

    @ObservationIgnored private var identidadGuardada: Identidad?

    /// Solo con el grupo legible, o ya soltado (sin miembros): lee `group` y `members`.
    private var identidad: Identidad {
        let legible = !isGroupGone
        let clave = Identidad.Clave(
            filas: members.map {
                Identidad.Fila(
                    id: $0.persistentModelID, userID: $0.userID, memberKey: $0.memberKey,
                    cloudKitUserRecordID: $0.cloudKitUserRecordID, isCurrentUser: $0.isCurrentUser,
                    estado: $0.status, role: $0.role, esDueño: $0.isGroupOwner, joinedAt: $0.joinedAt)
            },
            grupoEsMio: legible && group.isOwner,
            grupoDelBackend: legible && group.isBackendGroup,
            // No `sessionEpoch`: el cierre lo sube antes de soltar la sesión, y esto avisa también al terminar.
            sesion: CloudSessionRevision.shared.value,
            backend: CloudSyncFlags.groupsBackendEnabled,
            iCloud: GroupUserIdentityService.shared.cachedRecordName
        )
        if let identidadGuardada, identidadGuardada.clave == clave { return identidadGuardada }
        let nueva = CloudAuthService.shared.leyendoLaSesionUnaVez {
            Identidad(
                clave: clave,
                miembro: GroupExpenseService.resolveCurrentUserMember(from: members),
                esAdmin: legible && GroupAdminPermissionLogic.isAdmin(group: group, members: members),
                gestionaSaldosIniciales: legible
                    && OpeningBalancePermissionLogic.canManage(group: group, members: members)
            )
        }
        identidadGuardada = nueva
        return nueva
    }

    var activeMembers: [SplitMember] {
        members.filter(\.isActive)
    }

    var canCurrentUserParticipate: Bool {
        // G6-3 (C4): grupo migrado y CONGELADO → sin escrituras (oculta FAB/editar/borrar/liquidar/confirmar
        // de un golpe — la UX primaria del freeze; el guard service-level es la RED).
        if isGroupGone { return false }
        if group.isMigratedFrozen { return false }
        return currentUserMember?.isActive == true
    }

    /// Apuntar algo NUEVO desde dentro: el «+» de Gastos y «Saldar» de Saldos. Además de poder escribir, que el grupo no
    /// esté archivado: la lista de Grupos ya no ofrece un archivado en «Nuevo gasto»
    /// (`GroupsViewModel.eligibleGroupsForExpense`), y dentro se seguía pudiendo (ticket
    /// `archived-group-still-allows-expenses-and-payments-from-inside`). Confirmar o rechazar lo que ya existe, editar y el
    /// «Saldar primero» de salir del grupo siguen con `canCurrentUserParticipate`: son cierres, no apuntes nuevos.
    var canRecordNewEntries: Bool {
        GroupArchivedEntryLogic.allowsNewEntries(
            canParticipate: canCurrentUserParticipate,
            isArchived: !isGroupGone && group.isArchived
        )
    }

    /// Card 0vbn: en un grupo del backend, como `is_group_admin` (cualquier fila mía activa y admin), no la fila canónica.
    /// La misma decisión que `GroupService.requireCurrentUserAdmin` aplica al guardar.
    var isCurrentUserAdmin: Bool {
        guard !isGroupGone else { return false }
        return identidad.esAdmin
    }

    /// Card yd2w: gestiona los saldos iniciales el dueño o cualquier admin activo. La misma decisión que
    /// `GroupExpenseService` aplica al guardar (`OpeningBalancePermissionLogic`).
    var isOpeningBalanceManager: Bool {
        guard !isGroupGone else { return false }
        // Card hfhs: en un grupo del backend, como `is_group_admin` (cualquier fila mía admin), no la fila canónica.
        return identidad.gestionaSaldosIniciales
    }

    /// Card jqgy: cómo se pinta la sección «Saldos iniciales» de Miembros. En un grupo congelado se ve sin dejar cambiar.
    var openingBalanceSectionMode: OpeningBalanceSectionLogic.Mode {
        OpeningBalanceSectionLogic.mode(isManager: isOpeningBalanceManager, isFrozen: group.isMigratedFrozen)
    }

    /// Lo que se puede tocar ahora mismo: además de gestionarlos, poder escribir en el grupo (no congelado, activo).
    var canManageOpeningBalances: Bool {
        canCurrentUserParticipate && isOpeningBalanceManager
    }

    /// members awaiting admin approval — visible solo en sección "Solicitudes pendientes" para admins.
    var pendingApprovalMembers: [SplitMember] {
        members.filter { $0.isPendingApproval }
    }

    /// Members visibles en GroupSettingsView (activos + pending approval).
    /// Estados terminales (left/removed/rejected) se ocultan vía `isVisible`.
    var visibleMembers: [SplitMember] {
        members.filter(\.isVisible)
    }

    // MARK: - UI State

    var activeSheet: GroupSheet? {
        // Una hoja nueva retira lo que pidió la anterior al cerrarse: si ese cierre no llegó a pasar, la petición no
        // puede quedarse pegada y dispararse al cerrar otra hoja (review adversarial del 21-oct, L19-4/L19-11).
        didSet { if activeSheet != nil { pendingAfterSheetDismiss = nil } }
    }

    /// Gasto pendiente de editar tras cerrar el detalle (reemplazo de sheet: el
    /// detalle baja en medium, el editor sube en large). Espejo de RecordsViewModel.
    private var pendingEditExpense: SplitExpense?

    // MARK: - Init

    init(group: SplitGroup, debouncer: RecalculationDebouncer? = nil) {
        self.group = group
        self.debouncer = debouncer ?? RecalculationDebouncer(label: "GroupDetailViewModel")
    }

    // MARK: - Context

    func setContext(_ context: ModelContext) {
        self.modelContext = context
        loadData()
        entradaIntentada = true
    }

    /// Suelta el grupo borrado (salir de él, «Transferir y salir», o un borrado que llega por sync): cancela la recarga
    /// con freno pendiente y vacía lo cargado, cuyos miembros, gastos y repartos se borraron con él. Así lo que se lea del
    /// ViewModel mientras el detalle y sus Ajustes se cierran no toca nada borrado (ticket
    /// `group-detail-reads-the-group-after-leaving-it`). Molde de `releaseDeletedAccount`.
    func releaseDeletedGroup() {
        isGroupReleased = true
        debouncer.cancel()
        members = []
        expenses = []
        shares = []
        settlements = []
        txBridgeMap = [:]
        mySharesByExpense = [:]
    }

    /// Fuerza un fetch remoto y recarga (refresh acotado, no bump global de dataVersion).
    /// Usado por pull-to-refresh (`force: true`) y entrada al detalle (`force: false`) — así los
    /// gastos de otros miembros aún no sincronizados aparecen al abrir el grupo.
    /// Fase 3: queda un solo canal. `syncNowFromUI` está self-gateado (no-op sin sesión de nube o con el
    /// kill remoto puesto) y descarta su `Bool` — residuo declarado en la re-medición de A1 (§S5.1), fuera
    /// del alcance de este commit.
    func refreshFromCloud(force: Bool) async {
        _ = force
        await GroupsSyncClient.shared.syncNowFromUI()
        loadData()
    }

    // MARK: - Abrir el grupo desde su aviso (card th4n)

    /// Antes del primer `setContext`: el grupo que se abre desde su aviso no enseña lo de antes mientras baja el cambio.
    /// Solo con una vuelta del canal en vuelo: sin ella, lo que avisa ya bajó (el push despertó a la app) o bajará con el
    /// ciclo que pide `refreshForNotificationEntry`, y esperar a la red cada vez escondería un grupo que ya está al día.
    /// Con el detalle ya en pantalla no hace nada: no se esconde lo que la persona está viendo.
    func beginNotificationEntry() {
        guard !isReady, GroupsSyncClient.shared.hasRunInFlight else { return }
        holdsForNotificationSync = true
    }

    /// La tarea de la apertura desde el aviso: se cancela al salir del detalle (`cancelRecalculation`), para que una
    /// recarga tardía no lea un grupo que el ciclo borró mientras tanto.
    private var notificationEntryTask: Task<Void, Never>?

    func startNotificationEntry() {
        notificationEntryTask?.cancel()
        notificationEntryTask = Task { [weak self] in await self?.refreshForNotificationEntry() }
    }

    /// Abrir (o volver a) un grupo desde su aviso. Recarga primero lo que ya está en el teléfono —si el aviso despertó a
    /// la app, el cambio bajó con ella fuera y nadie recargó: con la app en segundo plano las recargas con freno se
    /// descartan—, luego espera al ciclo del canal (el que ya está en vuelo, con el que se le encola, o uno nuevo) y
    /// recarga otra vez. Las dos recargas son directas, sin el freno de 150 ms: no dependen de que la app esté activa
    /// cuando el ciclo acaba ni de que su `dataVersion` llegue a esta pantalla. Antes, abrir el grupo con un ciclo en
    /// vuelo recargaba lo viejo en el acto y el cambio solo entraba tirando para refrescar.
    func refreshForNotificationEntry() async {
        let release = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: Self.notificationEntryHoldCeiling) } catch { return }
            self?.releaseNotificationHold()
        }
        loadData()
        await GroupsSyncClient.shared.syncNowFromUI()
        release.cancel()
        guard !Task.isCancelled else { return }
        releaseNotificationHold()
    }

    /// Suelta el esqueleto y recarga: al vencer el tope (lo que haya) y al acabar el ciclo (lo que bajó).
    private func releaseNotificationHold() {
        holdsForNotificationSync = false
        loadData()
    }

    // MARK: - Debounced Recalculation (sync remoto)

    /// Recálculo debounced (150ms) — usado por el sync remoto (`onChange(dataVersion)` / vuelta a
    /// foreground). Coalesce ráfagas de cambios de CloudKit. Las acciones LOCALES del usuario
    /// (delete/confirm/reject/removeOpeningBalance) siguen usando `loadData()` directo (instantáneo).
    func reloadAndRecalculate() {
        scheduleRecalculation(reload: true)
    }

    /// Cancela cualquier recálculo pendiente (llamado desde `.onDisappear`).
    func cancelRecalculation() {
        debouncer.cancel()
        notificationEntryTask?.cancel()
    }

    /// Estado de background — suprime el recálculo mientras la app no está activa.
    func setBackground(_ value: Bool) {
        debouncer.setBackground(value)
    }

    /// Un recálculo pedido que no llegó a correr (en su espera, cortado o descartado por el freno): la vuelta a primer
    /// plano recarga aunque la firma no haya cambiado (lote 1 de eficiencia, `FrescuraAlVolver`).
    var hasUnfinishedRecalculation: Bool { debouncer.hasUnfinishedWork }

    /// Debounce compartido (150ms, `RecalculationDebouncer`): un reload pedido dentro de la ventana no
    /// se pierde, y la espera la suprimen el segundo plano y la app inactiva.
    ///
    /// Al publicar sube `coalescedReloadRevision`: es la señal de la que cuelgan los Ajustes del grupo,
    /// que así recalculan una vez por ráfaga y sobre los datos ya recargados.
    private func scheduleRecalculation(reload: Bool) {
        debouncer.schedule(reload: reload) { [weak self] shouldReload in
            guard let self else { return }
            if shouldReload {
                fetchData()
            }
            recalculate()
            coalescedReloadRevision &+= 1
        }
    }

    // MARK: - Data Loading

    /// Path síncrono instantáneo: fetch + recálculo en una pasada. Usado por los callers locales
    /// (setContext, delete/confirm/reject/removeOpeningBalance) que esperan feedback inmediato.
    /// El sync remoto (onChange dataVersion) usa `reloadAndRecalculate`.
    func loadData() {
        fetchData()
        recalculate()
    }

    /// Fase de FETCH pura (SwiftData): members/nameLookup/expenses/shares/settlements + bridge maps.
    /// NO calcula balances/debts.
    private func fetchData() {
        guard let context = modelContext else { return }
        // Una recarga que llega con el grupo ya borrado (la del freno, la de cerrar una hoja) lo leería.
        guard !isGroupGone else { return }
        // Una carga vuelve a preguntar quién soy: la sesión pudo caducar sin avisar (`identidad`).
        identidadGuardada = nil
        // Con contexto presente, tras el INTENTO marcamos listo (mostrar contenido/estado, no un
        // skeleton eterno si un fetch falla) — espeja el diseño temprano de `hasLoadedOnce` en
        // GroupsViewModel. Sin contexto (carrera de bootstrap) NO se marca → sigue el skeleton.
        defer { if !holdsForNotificationSync { isReady = true } }

        do {
            // Fetch atómico: a locales primero, asignar solo si TODOS tuvieron éxito. Un fallo a
            // medias no deja `members` nuevo con `expenses` viejo (estado mixto que `recalculate`
            // computaría como balances inconsistentes); las propiedades conservan su valor previo.
            let fetchedMembers = try GroupService.shared.fetchMembers(for: group)
            let fetchedExpenses = try GroupExpenseService.shared.fetchExpenses(for: group)
            let fetchedShares = try GroupExpenseService.shared.fetchAllShares(for: group)
            let fetchedSettlements = try GroupExpenseService.shared.fetchSettlements(for: group)

            members = fetchedMembers
            groupName = group.name
            memberNameLookup = Dictionary(
                fetchedMembers.map { ($0.id.uuidString, $0.resolvedDisplayName) },
                uniquingKeysWith: { first, _ in first }
            )
            expenses = fetchedExpenses
            shares = fetchedShares
            settlements = fetchedSettlements

            rebuildBridgeMaps(context: context)
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error fetching data: \(error)")
            #endif
        }
    }

    /// Fase de CÁLCULO pura: balances + debts + consolidación single-currency sobre los arrays ya
    /// cacheados por `fetchData()` (sin fetch nuevo). Equality guards para no churnear `@Observable`.
    private func recalculate() {
        guard modelContext != nil else { return }
        guard !isGroupGone else { return }

        let rawBalances = GroupBalanceService.calculateBalances(
            expenses: expenses,
            shares: shares,
            members: members,
            settlements: settlements
        )

        let rawDebts = GroupBalanceService.calculateDebts(
            expenses: expenses,
            shares: shares,
            settlements: settlements,
            simplifyDebts: group.simplifyDebts
        )

        let newBalances: [MemberBalance]
        let newDebts: [Debt]
        if group.showDebtsInSingleCurrency {
            let target = group.currencyCode
            balancesWereConverted = rawBalances.contains { $0.currencyCode != target }
            debtsWereConverted = rawDebts.contains { $0.currencyCode != target }
            newBalances = balancesWereConverted
                ? GroupBalanceService.consolidatedBalances(from: rawBalances, targetCurrency: target)
                : rawBalances
            newDebts = debtsWereConverted
                ? GroupBalanceService.consolidatedDebts(from: rawDebts, targetCurrency: target)
                : rawDebts
        } else {
            newBalances = rawBalances
            newDebts = rawDebts
            if balancesWereConverted { balancesWereConverted = false }
            if debtsWereConverted { debtsWereConverted = false }
        }

        if newBalances != balances { balances = newBalances }
        if newDebts != debts { debts = newDebts }

        let rawPairDebts = group.simplifyDebts
            ? GroupBalanceService.calculateDebts(
                expenses: expenses, shares: shares, settlements: settlements, simplifyDebts: false)
            : []
        let newPairsConverted = group.showDebtsInSingleCurrency
            && rawPairDebts.contains { $0.currencyCode != group.currencyCode }
        let newPairDebts = newPairsConverted
            ? GroupBalanceService.consolidatedDebts(from: rawPairDebts, targetCurrency: group.currencyCode)
            : rawPairDebts
        if newPairDebts != pairDebts { pairDebts = newPairDebts }
        if newPairsConverted != pairDebtsWereConverted { pairDebtsWereConverted = newPairsConverted }

        // Presupuesto del grupo (G14). Va aquí y no en la vista porque `progress` deduplica y convierte
        // divisas; recalcularlo en cada `body` lo repetiría en cada scroll. Guard de igualdad como el
        // resto: sin él, un recálculo que no cambia nada seguiría invalidando la vista.
        let newBudget = GroupBudgetLogic.progress(group: group, expenses: expenses)
        if newBudget != budgetProgress { budgetProgress = newBudget }
    }

    /// Prefetch TX bridge personal por `splitExpenseID` filtrado a la zona del grupo +
    /// build `mySharesByExpense` con el share del current user. Evita N+1 query en el feed.
    private func rebuildBridgeMaps(context: ModelContext) {
        let zoneID = group.cloudKitZoneID
        do {
            let bridgedTXs = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitGroupZoneID == zoneID }
            ))

            // TX1 preferida: subcat manual O nil (no TX2 sistema "Préstamo a grupos").
            txBridgeMap = Dictionary(grouping: bridgedTXs, by: { $0.splitExpenseID ?? "" })
                .compactMapValues { txs in
                    txs.first(where: { tx in
                        guard let sub = tx.subcategory else { return true }
                        return !sub.isAnySystem
                    })
                }
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: fetch de TX bridgeadas falló: \(error)")
            #endif
            txBridgeMap = [:]
        }

        // Lookup nombre→icono/color: fallback self-contained del feed cuando no hay bridge.
        do {
            let subs = try context.fetch(FetchDescriptor<Subcategory>())
            subcategoryNameLookup = GroupExpenseIconResolver.buildNameLookup(from: subs)
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: fetch de subcategorías falló: \(error)")
            #endif
            subcategoryNameLookup = [:]
        }

        // mySharesByExpense: filter shares to current user only.
        if let currentID = currentMemberID {
            mySharesByExpense = Dictionary(
                shares.filter { $0.memberID == currentID }.map { ($0.expenseID, $0) },
                uniquingKeysWith: { first, _ in first }
            )
        } else {
            mySharesByExpense = [:]
        }
    }

    // MARK: - Actions

    /// Botón Editar del detalle: marca el gasto pendiente y cierra el sheet de
    /// detalle. El padre, en `onDismiss`, presenta `.editExpense`.
    func requestEditFromDetail(_ expense: SplitExpense) {
        pendingEditExpense = expense
        activeSheet = nil
    }

    /// Qué hace el detalle al cerrarse la hoja de Ajustes o de Miembros (auditoría UX 2.2 · L19-4, L19-10 y L19-11):
    /// «Saldar primero» abre «Saldar» con esa deuda y «Ver los saldos» lleva a la pestaña Saldos. Mismo molde que
    /// `requestEditFromDetail`: cambiar `activeSheet` de una hoja a otra mientras la primera se va puede perder la
    /// segunda, así que la hoja se cierra y el padre decide en su `onDismiss`.
    enum AfterSheetDismiss: Equatable {
        case settle(Debt)
        case showBalances
    }

    private var pendingAfterSheetDismiss: AfterSheetDismiss?

    func requestAfterSheetDismiss(_ next: AfterSheetDismiss) {
        pendingAfterSheetDismiss = next
        activeSheet = nil
    }

    /// One-shot, como `consumePendingEditFromDetail`.
    func consumeAfterSheetDismiss() -> AfterSheetDismiss? {
        defer { pendingAfterSheetDismiss = nil }
        return pendingAfterSheetDismiss
    }

    /// Consume (one-shot) el gasto pendiente de edición. Lo invoca el padre en el
    /// `onDismiss` del sheet para decidir entre presentar el editor o recargar.
    func consumePendingEditFromDetail() -> SplitExpense? {
        defer { pendingEditExpense = nil }
        return pendingEditExpense
    }

    func deleteExpense(_ expense: SplitExpense) {
        do {
            try GroupExpenseService.shared.deleteExpense(expense, in: group)
            // El borrado, al confirmarlo y solo si salió bien (mapa de `DS.Haptic`, card C3).
            DS.Haptic.warning()
            loadData()
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error deleting expense: \(error)")
            #endif
            // Solo los errores con copy localizado de usuario se propagan; el resto
            // (mensajes técnicos del servicio) caen al genérico.
            let message: String
            switch error {
            case GroupExpenseServiceError.expenseHasAssociatedSettlements:
                message = L10n.Groups.Bridge.deleteExpenseBlocked
            case GroupExpenseServiceError.pendingApproval:
                message = L10n.Groups.Errors.pendingApproval
            default:
                message = L10n.Groups.Errors.actionFailed
            }
            surfaceActionError(message)
        }
    }

    /// Elimina un saldo inicial (owner-only; guard targeted en el servicio).
    func removeOpeningBalance(_ expense: SplitExpense) {
        do {
            try GroupExpenseService.shared.removeOpeningBalance(expense, in: group)
            DS.Haptic.warning()
            loadData()
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error removing opening balance: \(error)")
            #endif
            let message: String
            switch error {
            case GroupExpenseServiceError.expenseHasAssociatedSettlements:
                // Lote 2.3 de Grupos: el de siempre hablaba de borrar un gasto.
                message = L10n.Groups.OpeningBalance.errorLockedBySettlements
            default:
                message = L10n.Groups.Errors.actionFailed
            }
            surfaceActionError(message)
        }
    }

    /// Name for a member ID, with fallback.
    func memberName(for memberID: String) -> String {
        memberNameLookup[memberID] ?? memberID
    }

    func confirmSettlement(_ settlement: SplitSettlement) {
        do {
            try GroupExpenseService.shared.confirmSettlement(settlement, in: group)
            DS.Haptic.success()
            loadData()
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error confirming settlement: \(error)")
            #endif
            surfaceActionError(L10n.Groups.Errors.actionFailed)
        }
    }

    func rejectSettlement(_ settlement: SplitSettlement) {
        do {
            try GroupExpenseService.shared.deleteSettlement(settlement, in: group)
            DS.Haptic.warning()
            loadData()
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error rejecting settlement: \(error)")
            #endif
            surfaceActionError(L10n.Groups.Errors.actionFailed)
        }
    }

    /// Elimina una liquidación YA CONFIRMADA. Hermano deliberado de `rejectSettlement`: hoy comparten
    /// mecánica (`deleteSettlement` no tiene guard sobre `isConfirmed`), pero «rechazar» niega una
    /// pendiente y «eliminar» deshace un hecho consumado. Si mañana una notifica y la otra no, la
    /// separación ya está hecha — por eso no delega.
    ///
    /// El servicio ya limpia lo que cuelga de la liquidación: `unbridgeSettlement` borra el movimiento
    /// personal bridgeado y `enqueueDeletion` propaga la baja a los otros devices.
    func deleteConfirmedSettlement(_ settlement: SplitSettlement) {
        do {
            try GroupExpenseService.shared.deleteSettlement(settlement, in: group)
            DS.Haptic.warning()
            loadData()
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error deleting confirmed settlement: \(error)")
            #endif
            surfaceActionError(L10n.Groups.Settlement.deleteFailed)
        }
    }

    /// «Deshacer» del aviso que sale al saldar (decisión 37 de 2.3, C3). Borra el pago por el camino de siempre, que
    /// limpia lo que el puente apuntó en tus cuentas y propaga el borrado a los demás. Si ya no existe (otro teléfono lo
    /// quitó mientras duraba el aviso), no hay nada que deshacer.
    func undoSettlement(_ settlement: SplitSettlement) {
        guard !settlement.isDeleted, settlement.modelContext != nil,
              !group.isDeleted, group.modelContext != nil else { return }
        do {
            try GroupExpenseService.shared.deleteSettlement(settlement, in: group)
            DS.Haptic.success()
            loadData()
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error undoing settlement: \(error)")
            #endif
            surfaceActionError(L10n.Groups.Settlement.deleteFailed)
        }
    }

    func sharesForExpense(_ expense: SplitExpense) -> [SplitShare] {
        shares.filter { $0.expenseID == expense.id }
    }

    // MARK: - Share Link

    private(set) var shareURL: URL?
    var isCreatingShare = false

    /// Se revocó un enlace desde Miembros (YAL-892): el guardado puede ser ese, así que el siguiente «Compartir» pide otro.
    func forgetShareURL() { shareURL = nil }

    // MARK: - Error feedback

    /// Mensaje de error de una acción del usuario (eliminar gasto, liquidar, invitar). La vista lo
    /// muestra en un alert — antes estos fallos solo se logueaban en DEBUG y en Release el botón
    /// "no hacía nada".
    var actionErrorMessage: String?
    /// Título del aviso; `nil` = «Error» de siempre. Solo lo pone el rechazo del servidor (card 6n1o).
    var actionErrorTitle: String?
    var showActionError = false

    /// `internal` para el test del título (card 6n1o): un error de después no puede heredar el del rechazo.
    func surfaceActionError(_ message: String) {
        actionErrorTitle = nil
        actionErrorMessage = message
        showActionError = true
        DS.Haptic.warning()
    }

    /// Card 6n1o: si el servidor rechazó un saldo inicial de ESTE grupo, lo cuenta con el aviso de errores. Solo con la
    /// ventana libre: una hoja del ViewModel, otro aviso o cualquier presentación de UIKit en esta ventana
    /// (`windowIsPresenting`, la sonda `ModalPresentationProbe`: cubre la hoja de compartir y, en el iPad, las de la columna
    /// de la lista). Un `.alert` pedido con algo delante no sale y `showActionError` se queda en `true`, que bloquea los
    /// avisos siguientes; por eso con algo delante el motivo NO se consume y espera al siguiente disparo
    /// (`OpeningBalanceServerRejectionObserver`).
    func presentOpeningBalanceServerRejectionIfAny(
        notices: OpeningBalanceServerRejectionNotices? = nil,
        windowIsPresenting: Bool,
        now: Date = .now
    ) {
        let notices = notices ?? .shared
        guard activeSheet == nil, !showActionError, !windowIsPresenting else { return }
        guard !isGroupGone else { return }
        guard let reason = notices.consume(groupID: group.cloudKitZoneID, now: now) else { return }
        actionErrorTitle = OpeningBalanceServerRejectionNotices.title()
        actionErrorMessage = OpeningBalanceServerRejectionNotices.message(for: reason)
        showActionError = true
        DS.Haptic.warning()
    }

    func createShareLink() async {
        guard !isCreatingShare else { return }
        guard !isGroupGone else { return }
        // Cualquier administrador (GRU-22): el servidor pide lo mismo (`create_group_invite`, `is_group_admin`).
        guard isCurrentUserAdmin else { return }
        if shareURL != nil { return }
        isCreatingShare = true
        do {
            // Fase 3: el `else` era el CKShare y ya no existe canal que lo sirva. El guard se conserva
            // ENTERO —flag + zona backend— y su rama negativa informa: un grupo legacy no se puede invitar
            // por ninguna vía, y dejar el botón mudo sería el apagón silencioso que la re-medición marca
            // como peor modo de fallo (§S5.2).
            if CloudSyncFlags.groupsBackendEnabled && group.isBackendGroup {
                // C4: grupo backend → invite por TOKEN RPC. El link vuelve YA branded (buildBackendInviteURL) →
                // se asigna directo. El cache in-VM
                // (`shareURL != nil`, arriba) SE CONSERVA para backend: evita mintear un token nuevo por re-tap
                // en la misma sesión de la vista (tokens múltiples son válidos igual). Nota A1: no emitir links
                // backend hasta que la base instalada tenga el parser — el flag lo cubre por construcción.
                shareURL = try await GroupBackendInviteService(
                    membership: GroupBackendMembershipService(
                        client: GroupsMembershipClient(attestProvider: AttestSessionProvider.live))
                ).createInviteLink(for: group, inviterName: currentInviterName, members: activeMembers)
            } else {
                // Copy POR CAUSA (`GroupInviteLinkCreationLogic`): este `else` cubre dos bloqueos de
                // naturaleza opuesta y hasta hoy los dos decían «revisa tu conexión». Idéntico en
                // `GroupMembersView.createShareLink`, la otra superficie que acuña enlace.
                let message = switch GroupInviteLinkCreationLogic.blocker(
                    backendEnabled: CloudSyncFlags.groupsBackendEnabled,
                    isBackendGroup: group.isBackendGroup
                ) {
                case .legacyGroup: L10n.Groups.Errors.inviteLegacyGroup
                case .channelOff: L10n.Groups.Errors.inviteChannelOff
                // No alcanzable: este `else` es la negación exacta del guard que la logic evalúa.
                // El copy de red es el fallback correcto si algún día dejan de ser el mismo predicado.
                case nil: L10n.Groups.Errors.inviteFailed
                }
                surfaceActionError(message)
                isCreatingShare = false
                return
            }
        } catch {
            #if DEBUG
            print("GroupDetailViewModel: Error creating share: \(error)")
            #endif
            surfaceActionError(GroupActionErrorLogic.inviteMessage(for: error))
        }
        isCreatingShare = false
    }

    /// Nombre del invitador para el link (perfil o `defaultName`). Compartido por el CKShare y el token backend.
    private var currentInviterName: String {
        let name = UserDefaults.standard.string(forKey: "userName") ?? ""
        return name.isEmpty ? L10n.Profile.defaultName : name
    }

}

// MARK: - Sheet Enum

enum GroupSheet: Identifiable {
    case settings
    case members
    case addExpense
    /// Nuevo gasto relleno con el reparto de un recibo (Voz o Foto bajo el saldo, 2026-11-14).
    case addExpenseFromReceipt(GroupExpensePrefillTemplate)
    case expenseDetail(SplitExpense)
    case editExpense(SplitExpense)
    case openingBalanceDetail(SplitExpense)
    case editOpeningBalance(SplitExpense)
    /// UX 2.2 · L13-10: «Añadir saldo inicial» desde Saldos.
    case newOpeningBalance
    case settlement(Debt)

    /// La identidad de la hoja. La de un gasto va por su `persistentModelID`, no por `id`: SwiftUI la vuelve a leer
    /// mientras la hoja se cierra, con el gasto ya borrado, y en iOS 27.x leer una propiedad de un modelo borrado aborta
    /// (card 1w89). Que `id` lleve `.preserveValueOnDeletion` no está medido que haga seguro su getter.
    struct ID: Hashable {
        let kind: String
        var expense: PersistentIdentifier?
        var debt: String?
    }

    var id: ID {
        switch self {
        case .settings: ID(kind: "settings")
        case .members: ID(kind: "members")
        case .addExpense: ID(kind: "addExpense")
        case .addExpenseFromReceipt: ID(kind: "addExpenseFromReceipt")
        case .expenseDetail(let e): ID(kind: "expenseDetail", expense: e.persistentModelID)
        case .editExpense(let e): ID(kind: "editExpense", expense: e.persistentModelID)
        case .openingBalanceDetail(let e): ID(kind: "openingBalanceDetail", expense: e.persistentModelID)
        case .editOpeningBalance(let e): ID(kind: "editOpeningBalance", expense: e.persistentModelID)
        case .newOpeningBalance: ID(kind: "newOpeningBalance")
        case .settlement(let d): ID(kind: "settlement", debt: d.id)
        }
    }
}
