//
//  GroupNotificationService.swift
//  Yala
//
//  Notificaciones locales para eventos de grupo (GC-06).
//  Disparado por SplitSyncManager cuando llegan cambios remotos.
//
//  Filtro por participación: un gasto/liquidación solo notifica a quien le
//  concierne (ver GroupNotificationRecipientLogic). El autor NUNCA se notifica
//  de lo que él mismo registró (cubre también el caso de un 2º device con el
//  mismo iCloud, que sí hace fetch de su propio cambio).
//

import Foundation
import SwiftData
import UserNotifications

// MARK: - RemoteChangeSet

/// Tracks remote changes classified by type for notification dispatch.
struct RemoteChangeSet {
    var newExpenses: [(id: UUID, groupID: UUID)] = []
    var modifiedExpenses: [(id: UUID, groupID: UUID)] = []
    var newSettlements: [(id: UUID, groupID: UUID)] = []
    var newMembers: [(id: UUID, groupID: UUID)] = []
    /// members nuevos con status `pendingApproval`. Solo se appendea cuando current user es admin del grupo.
    var newPendingMembers: [(id: UUID, groupID: UUID)] = []
    /// L12-20 · grupos donde el admin acaba de aprobar a ESTA persona (su miembro pasó de pendiente a activo).
    var selfApprovedGroups: [UUID] = []

    var isEmpty: Bool {
        newExpenses.isEmpty && modifiedExpenses.isEmpty
            && newSettlements.isEmpty && newMembers.isEmpty
            && newPendingMembers.isEmpty && selfApprovedGroups.isEmpty
    }
}

// MARK: - GroupNotificationService

@MainActor
final class GroupNotificationService {

    static let shared = GroupNotificationService()

    private var modelContext: ModelContext?

    /// Rate limiting: max 1 notification per group every 5 minutes.
    /// In-memory cache + UserDefaults persistence to survive app restarts.
    private var lastNotifiedDates: [UUID: Date] = [:]
    private let rateLimitInterval: TimeInterval = 300
    private static let rateKeyPrefix = "GroupNotifications.lastNotified."

    private func persistTimestamp(for groupID: UUID) {
        UserDefaults.standard.set(Date.now.timeIntervalSince1970,
                                  forKey: Self.rateKeyPrefix + groupID.uuidString)
    }

    private func loadTimestamp(for groupID: UUID) -> Date? {
        let ts = UserDefaults.standard.double(forKey: Self.rateKeyPrefix + groupID.uuidString)
        guard ts > 0 else { return nil }
        return Date(timeIntervalSince1970: ts)
    }

    func setContext(_ ctx: ModelContext?) {
        modelContext = ctx
    }

    // MARK: - Public

    /// Called by SplitSyncManager after processing remote changes.
    func processRemoteChanges(_ changes: RemoteChangeSet) {
        guard !changes.isEmpty, let modelContext else { return }

        // Check if .groups notification is active (typeRaw matches NotificationType.groups)
        let descriptor = FetchDescriptor<NotificationItem>(
            predicate: #Predicate { $0.typeRaw == "groups" }
        )
        let item: NotificationItem?
        do {
            item = try modelContext.fetch(descriptor).first
        } catch {
            #if DEBUG
            print("GroupNotificationService: Error fetching notification setting: \(error)")
            #endif
            return
        }
        #if DEBUG
        let summarySig = "newExp=\(changes.newExpenses.count) modExp=\(changes.modifiedExpenses.count) newSet=\(changes.newSettlements.count) newMem=\(changes.newMembers.count) newPend=\(changes.newPendingMembers.count)"
        print("GroupNotif[#16-debug]: typeRaw=groups itemFound=\(item != nil) isActive=\(item?.isActive ?? false) changes={\(summarySig)}")
        #endif
        guard let item, item.isActive else { return }

        // L12-20 · «Ya estás en «X»». Va antes que el resto y sin el límite de 5 min: es un aviso por persona y grupo
        // que llega una sola vez, y lo que la aprobación trae detrás (el re-pull entero del grupo) sí queda dentro del
        // límite, porque este aviso estampa la hora del grupo — si no, la persona recibiría también «N gastos nuevos».
        for groupID in Set(changes.selfApprovedGroups) {
            notifySelfApproved(groupID: groupID)
        }

        // Group RAW ids by group first (cheap, no fetch). We only pay for the
        // per-record fetches (participation filter) on groups that pass the
        // rate-limit — an initial history import would otherwise trigger N×2
        // fetches just to have the 5-min rate-limit collapse them to 1 notif.
        var rawByGroup: [UUID: RawGroupChanges] = [:]
        for entry in changes.newExpenses { rawByGroup[entry.groupID, default: RawGroupChanges()].newExpenseIDs.append(entry.id) }
        for entry in changes.modifiedExpenses { rawByGroup[entry.groupID, default: RawGroupChanges()].modifiedExpenseIDs.append(entry.id) }
        for entry in changes.newSettlements { rawByGroup[entry.groupID, default: RawGroupChanges()].newSettlementIDs.append(entry.id) }
        for entry in changes.newMembers { rawByGroup[entry.groupID, default: RawGroupChanges()].newMemberIDs.append(entry.id) }
        for entry in changes.newPendingMembers { rawByGroup[entry.groupID, default: RawGroupChanges()].newPendingMemberIDs.append(entry.id) }

        var memberIDCache: [String: String?] = [:]

        for (groupID, raw) in rawByGroup {
            let rateLimited = isRateLimited(groupID: groupID)
            #if DEBUG
            print("GroupNotif[#16-debug]: groupID=\(groupID) rateLimited=\(rateLimited) rawExp=\(raw.newExpenseIDs.count + raw.modifiedExpenseIDs.count) rawSet=\(raw.newSettlementIDs.count) pending=\(raw.newPendingMemberIDs.count)")
            #endif
            guard !rateLimited else { continue }

            // Participation filter (fetches SplitExpense/SplitShare/SplitSettlement).
            let summary = buildFilteredSummary(raw: raw, memberIDCache: &memberIDCache)
            #if DEBUG
            print("GroupNotif[#16-debug]: groupID=\(groupID) filtered total=\(summary.totalCount)")
            #endif
            guard summary.totalCount > 0 else { continue }

            if let (title, body, tipo) = buildNotification(groupID: groupID, summary: summary) {
                let deepLink = "groups/\(groupID.uuidString)"
                lastNotifiedDates[groupID] = Date.now
                persistTimestamp(for: groupID)
                #if DEBUG
                print("GroupNotif[#16-debug]: scheduling title=\"\(title)\" body=\"\(body)\" deepLink=\(deepLink)")
                #endif
                // El genérico del servidor que trajo ESTA tanda ya sonó; el rico lo sustituye, no se suma (ticket
                // `notices-come-out-one-after-another-by-priority`). Se retira DESPUÉS de que el rico salga: si iOS no lo
                // acepta (o un borrado lo calla), el genérico es lo único que queda. Y solo el reciente del mismo grupo
                // (`GroupServerNoticeReplacementLogic.freshWindow`).
                let groupLinks = GroupServerNoticeReplacementLogic.groupLinks(
                    groupID: groupID, zoneID: zoneID(ofGroup: groupID))
                Task {
                    let sent = await NotificationService.shared.sendNotification(
                        title: title, body: body, deepLink: deepLink, tipo: tipo
                    )
                    guard sent else { return }
                    let center = UNUserNotificationCenter.current()
                    let now = Date.now
                    let generic = await center.deliveredNotifications()
                        .filter {
                            GroupServerNoticeReplacementLogic.isReplacedServerNotice(
                                $0.request.content.userInfo, deliveredAt: $0.date, now: now, groupLinks: groupLinks)
                        }
                        .map(\.request.identifier)
                    if !generic.isEmpty { center.removeDeliveredNotifications(withIdentifiers: generic) }
                }
            }
        }
    }

    /// El `group_id` del servidor de un grupo local (`SplitGroup.cloudKitZoneID`), o `nil` si no se deja leer: entonces solo
    /// se retira el genérico que nombre el `id` local, y el otro se queda (avisar de más, no de menos).
    private func zoneID(ofGroup groupID: UUID) -> String? {
        guard let modelContext else { return nil }
        do {
            var descriptor = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.id == groupID })
            descriptor.fetchLimit = 1
            return try modelContext.fetch(descriptor).first?.cloudKitZoneID
        } catch {
            #if DEBUG
            print("GroupNotificationService: Error fetching group zone: \(error)")
            #endif
            return nil
        }
    }

    /// L12-20 · el aviso al ser aprobado. Sin nombre de grupo legible (la fila aún no bajó), el título genérico.
    private func notifySelfApproved(groupID: UUID) {
        guard let modelContext else { return }
        let name: String?
        do {
            var descriptor = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.id == groupID })
            descriptor.fetchLimit = 1
            name = try modelContext.fetch(descriptor).first?.name
        } catch {
            #if DEBUG
            print("GroupNotificationService: Error fetching approved group: \(error)")
            #endif
            name = nil
        }
        let title = name.map { L10n.UXD14.readyTitle($0) } ?? L10n.UXD14.readyTitleNoName
        let deepLink = "groups/\(groupID.uuidString)"
        lastNotifiedDates[groupID] = Date.now
        persistTimestamp(for: groupID)
        Task {
            // El servidor ya avisó con su texto genérico; este es el rico que lo sustituye, no un segundo aviso.
            let center = UNUserNotificationCenter.current()
            let generic = await center.deliveredNotifications()
                .filter { GroupApprovalNoticeLogic.isServerMembershipNotice($0.request.content.userInfo) }
                .map(\.request.identifier)
            if !generic.isEmpty { center.removeDeliveredNotifications(withIdentifiers: generic) }
            await NotificationService.shared.sendNotification(
                title: title, body: L10n.UXD14.approvedBody, deepLink: deepLink,
                tipo: GroupNoticeTypeLogic.tipo(.selfApproved)
            )
        }
    }

    // MARK: - Participation Filter

    /// Filters raw ids to only what concerns the current user, resolving each
    /// record and my share. Builds the summary consumed by `buildNotification`.
    ///
    /// Por qué el filtro de participación vive aquí (consumidor) y NO en la clasificación
    /// de `SplitSyncManager` (donde sí vive el filtro pending-member→admin): el mismo
    /// `RemoteChangeSet` alimenta al bridge (`GroupTransactionBridge`), que necesita TODOS
    /// los expenses del grupo, no solo los míos. Filtrar en la clasificación rompería el bridge.
    private func buildFilteredSummary(raw: RawGroupChanges, memberIDCache: inout [String: String?]) -> GroupChangeSummary {
        var summary = GroupChangeSummary()

        for id in raw.newExpenseIDs {
            if let (expense, share) = participatingExpense(expenseID: id, memberIDCache: &memberIDCache) {
                summary.newExpenses.append((expense: expense, myShare: share))
            }
        }
        for id in raw.modifiedExpenseIDs {
            if let (expense, share) = participatingExpense(expenseID: id, memberIDCache: &memberIDCache) {
                summary.modifiedExpenses.append((expense: expense, myShare: share))
            }
        }
        for id in raw.newSettlementIDs {
            if let settlement = participatingSettlement(settlementID: id, memberIDCache: &memberIDCache) {
                summary.newSettlements.append(settlement)
            }
        }
        // Membership events concern the whole group — no participation filter.
        // (pending members already pre-filtered to admins in SplitSyncManager.)
        summary.newMemberIDs = raw.newMemberIDs
        summary.newPendingMemberIDs = raw.newPendingMemberIDs
        return summary
    }

    /// Returns `(expense, myShare)` if this expense should notify the current user, else nil.
    private func participatingExpense(expenseID: UUID, memberIDCache: inout [String: String?]) -> (SplitExpense, Double)? {
        guard let modelContext else { return nil }
        do {
            let descriptor = FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == expenseID })
            guard let expense = try modelContext.fetch(descriptor).first else { return nil }
            // Opening balances are Splitwise-migration seed rows, not an expense
            // "someone added" — never notify.
            if expense.isOpeningBalance { return nil }

            let cmid = currentMemberID(inZone: expense.groupZoneID, cache: &memberIDCache)
            // Only pay for the share fetch when it could possibly notify (not me, known identity).
            // The canonical decision still lives in the pure-logic helper below.
            var myShare: Double?
            if let cmid, cmid != expense.paidByMemberID {
                let shareDesc = FetchDescriptor<SplitShare>(
                    predicate: #Predicate { $0.expenseID == expenseID && $0.memberID == cmid }
                )
                myShare = try modelContext.fetch(shareDesc).first?.amount
            }

            switch GroupNotificationRecipientLogic.expenseDecision(
                currentMemberID: cmid,
                paidByMemberID: expense.paidByMemberID,
                lastEditedByMemberID: expense.lastEditedByMemberID,
                myOtherMemberIDs: myMemberIDs(inZone: expense.groupZoneID),
                myShareAmount: myShare
            ) {
            case .notify(let share): return (expense, share)
            case .skip: return nil
            }
        } catch {
            #if DEBUG
            print("GroupNotificationService: Error resolving expense participation \(expenseID): \(error)")
            #endif
            return nil
        }
    }

    /// Returns the settlement if it should notify the current user (its receiver), else nil.
    private func participatingSettlement(settlementID: UUID, memberIDCache: inout [String: String?]) -> SplitSettlement? {
        guard let modelContext else { return nil }
        do {
            let descriptor = FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.id == settlementID })
            guard let settlement = try modelContext.fetch(descriptor).first else { return nil }
            let cmid = currentMemberID(inZone: settlement.groupZoneID, cache: &memberIDCache)
            return GroupNotificationRecipientLogic.shouldNotifySettlement(
                currentMemberID: cmid,
                toMemberID: settlement.toMemberID,
                recordedByMemberID: settlement.recordedByMemberID,
                myOtherMemberIDs: myMemberIDs(inZone: settlement.groupZoneID)
            ) ? settlement : nil
        } catch {
            #if DEBUG
            print("GroupNotificationService: Error resolving settlement participation \(settlementID): \(error)")
            #endif
            return nil
        }
    }

    /// Resolves the current user's SplitMember id (uuidString) for a zone, cached per zone.
    /// Canonical resolution (`GroupExpenseService.resolveCurrentUserMember`, oldest `joinedAt`), the same
    /// one `GroupService.currentUserMember` uses.
    ///
    /// La premisa que este docblock afirmaba —«`isCurrentUser` lo refresca `refreshCurrentUserFlags`
    /// justo antes de esto»— era FALSA en el caso que más importa: `AppBootstrapper` salta el refresh
    /// entero cuando el import no está quiescente, y el pull backend nunca enciende el flag. Con el
    /// `#Predicate` sobre `isCurrentUser == true` que había aquí, el fetch no encontraba a nadie,
    /// `GroupNotificationRecipientLogic` devolvía `.skip` y **los avisos de grupo del recién llegado se
    /// descartaban enteros** — en silencio, que es el modo de fallo más difícil de notar. Es la segunda
    /// ruta, independiente de la caption de la pantalla, por la que un mismo usuario veía a la vez «No
    /// participaste» y ningún aviso.
    ///
    /// El criterio canónico NO es traducible a `#Predicate` (lee estado de sesión y de iCloud), así que
    /// se traen los members de la zona y se resuelve en memoria.
    private func currentMemberID(inZone zoneName: String, cache: inout [String: String?]) -> String? {
        if let cached = cache[zoneName] { return cached }
        guard let modelContext else { return nil }
        do {
            let result = try GroupExpenseService.resolveCurrentUserMember(
                inZone: zoneName, context: modelContext)?.id.uuidString
            cache[zoneName] = result   // cachea solo un resultado exitoso (incl. nil legítimo)
            return result
        } catch {
            // No cacheamos ante un error transitorio de fetch: cachear el nil envenenaría
            // toda la zona en este batch. Dejamos que el próximo record reintente.
            #if DEBUG
            print("GroupNotificationService: Error resolving current member for zone \(zoneName): \(error)")
            #endif
            return nil
        }
    }

    /// Card xi74: TODAS mis filas de la zona (`GroupExpenseService.resolveAllCurrentUserMembers`), para reconocer como mío
    /// un cambio firmado con mi otra fila. Un fallo de lectura devuelve el conjunto vacío: la decisión cae a la canónica,
    /// que es lo de antes.
    private func myMemberIDs(inZone zoneID: String) -> Set<String> {
        guard let modelContext else { return [] }
        do {
            let members = try modelContext.fetch(FetchDescriptor<SplitMember>(predicate: #Predicate { $0.groupZoneID == zoneID }))
            return Set(GroupExpenseService.resolveAllCurrentUserMembers(from: members).map(\.id.uuidString))
        } catch {
            #if DEBUG
            print("GroupNotificationService: Error resolving my members for zone \(zoneID): \(error)")
            #endif
            return []
        }
    }

    // MARK: - Notification Content

    private func isRateLimited(groupID: UUID) -> Bool {
        let last = lastNotifiedDates[groupID] ?? loadTimestamp(for: groupID)
        guard let last else { return false }
        return Date.now.timeIntervalSince(last) < rateLimitInterval
    }

    /// El tipo de la Bandeja va con el texto (YAL-432): sin él, `ClasificadorAvisos24` guardaba los tres que piden algo como
    /// `grupoActividad` (gris, «Para tu registro», sin sonar).
    private func buildNotification(groupID: UUID, summary: GroupChangeSummary)
        -> (title: String, body: String, tipo: TipoAviso24)?
    {
        guard let modelContext else { return nil }

        // Resolve group name
        let groupName: String
        do {
            let gDescriptor = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.id == groupID })
            groupName = try modelContext.fetch(gDescriptor).first?.name ?? L10n.Notifications.Group.fallbackGroup
        } catch {
            groupName = L10n.Notifications.Group.fallbackGroup
        }

        let totalChanges = summary.totalCount

        func con(_ aviso: (String, String)?, _ kind: GroupNoticeTypeLogic.Kind) -> (String, String, TipoAviso24)? {
            aviso.map { ($0.0, $0.1, GroupNoticeTypeLogic.tipo(kind)) }
        }

        if totalChanges > 1 {
            return con((groupName, L10n.Notifications.Group.multipleChanges(totalChanges)), .severalChanges)
        }

        if let first = summary.newExpenses.first {
            return con(buildExpenseNotification(expense: first.expense, groupName: groupName, isNew: true, myShare: first.myShare),
                       .expense(myShare: first.myShare))
        }
        if let first = summary.modifiedExpenses.first {
            return con(buildExpenseNotification(expense: first.expense, groupName: groupName, isNew: false, myShare: first.myShare),
                       .expense(myShare: first.myShare))
        }
        if let settlement = summary.newSettlements.first {
            return con(buildSettlementNotification(settlement: settlement, groupName: groupName), .settlement)
        }
        // prioridad sobre newMember para asegurar que admin vea solicitudes antes que joins normales.
        if let memberID = summary.newPendingMemberIDs.first {
            return con(buildPendingMemberNotification(memberID: memberID, groupName: groupName), .pendingMember)
        }
        if let memberID = summary.newMemberIDs.first {
            return con(buildMemberNotification(memberID: memberID, groupName: groupName), .newMember)
        }

        return nil
    }

    /// Builds the expense notification from the already-fetched expense (no re-fetch).
    /// `myShare` is the current user's portion — shown instead of the total.
    private func buildExpenseNotification(expense: SplitExpense, groupName: String, isNew: Bool, myShare: Double) -> (String, String)? {
        // Atribuir al EDITOR real (crear/editar), no al pagador. Proxy legado (pagador) si el campo es nil.
        let memberName = resolveMemberName(memberID: GroupNotificationRecipientLogic.expenseAttributionMemberID(
            lastEditedByMemberID: expense.lastEditedByMemberID,
            paidByMemberID: expense.paidByMemberID))
        // Formato canónico off-MainActor: respeta decimalPlaces / formato de moneda del usuario
        // (evita drift visual entre la notificación y el resto de la app).
        let formattedShare = YalaFormatterStatic.currency(value: myShare, currencyCode: expense.currencyCode)
        return (groupName, Self.expenseBody(
            isNew: isNew, memberName: memberName,
            description: expense.expenseDescription, formattedShare: formattedShare))
    }

    /// El cuerpo del aviso de un gasto nuevo o editado. Sin descripción, «agregó un gasto» / «actualizó un gasto»:
    /// hasta el lote 19 de la auditoría UX, el editado sin descripción decía «actualizó 'Grupo'», con el nombre de
    /// reserva del GRUPO en el sitio del gasto.
    static func expenseBody(isNew: Bool, memberName: String, description: String, formattedShare: String) -> String {
        switch (isNew, description.isEmpty) {
        case (true, true): return L10n.Notifications.Group.newExpenseNoDesc(memberName, formattedShare)
        case (true, false): return L10n.Notifications.Group.newExpense(memberName, description, formattedShare)
        case (false, true): return L10n.Notifications.Group.modifiedExpenseNoDesc(memberName, formattedShare)
        case (false, false): return L10n.Notifications.Group.modifiedExpense(memberName, description, formattedShare)
        }
    }

    /// Builds the settlement notification from the already-fetched settlement (no re-fetch).
    /// The full `settlement.amount` is correct — it's the payment the receiver got.
    private func buildSettlementNotification(settlement: SplitSettlement, groupName: String) -> (String, String)? {
        let memberName = resolveMemberName(memberID: settlement.fromMemberID)
        let formattedAmount = YalaFormatterStatic.currency(value: settlement.amount, currencyCode: settlement.currencyCode)
        return (groupName, L10n.Notifications.Group.settlement(memberName, formattedAmount))
    }

    private func buildMemberNotification(memberID: UUID, groupName: String) -> (String, String)? {
        guard let modelContext else { return nil }

        do {
            let descriptor = FetchDescriptor<SplitMember>(predicate: #Predicate { $0.id == memberID })
            guard let member = try modelContext.fetch(descriptor).first else { return nil }
            return (groupName, L10n.Notifications.Group.newMember(member.displayName))
        } catch {
            return nil
        }
    }

    /// notificación local "👋 X quiere unirse a [grupo]" — solo recibida por admins (filtrado en SplitSyncManager).
    private func buildPendingMemberNotification(memberID: UUID, groupName: String) -> (String, String)? {
        guard let modelContext else { return nil }

        do {
            let descriptor = FetchDescriptor<SplitMember>(predicate: #Predicate { $0.id == memberID })
            guard let member = try modelContext.fetch(descriptor).first else { return nil }
            let title = L10n.Groups.Notifications.newPendingRequest(member.displayName, groupName)
            return (title, L10n.Groups.Notifications.newPendingRequestBody)
        } catch {
            return nil
        }
    }

    /// Resolves member display name from a member ID string (UUID format).
    private func resolveMemberName(memberID: String) -> String {
        guard let modelContext,
              let uuid = UUID(uuidString: memberID) else {
            return L10n.Notifications.Group.fallbackMember
        }

        do {
            let descriptor = FetchDescriptor<SplitMember>(predicate: #Predicate { $0.id == uuid })
            return try modelContext.fetch(descriptor).first?.displayName ?? L10n.Notifications.Group.fallbackMember
        } catch {
            return L10n.Notifications.Group.fallbackMember
        }
    }
}

// MARK: - GroupNoticeTypeLogic

/// YAL-432 · El tipo con el que cada aviso de grupo entra en Bandeja › Avisos. Lo dice el emisor, como el resto del lote:
/// por el texto, `ClasificadorAvisos24` solo distingue la deuda y el presupuesto de grupo y todo lo demás cae a
/// `grupoActividad`.
///
/// - «Te toca» solo con una parte tuya mayor que 0. Hoy un gasto que no te toca ni se avisa (`expenseDecision`), pero si
///   esa regla cambia, el gasto sin deuda sigue siendo actividad.
/// - «N cambios en el grupo» es actividad aunque dentro haya un gasto que te toca o una solicitud: el texto no lo dice, y
///   el aviso de color prometería algo que no enseña.
/// - «X te pagó» sale como `grupoTePagaron` (YAL-434), el mismo tipo que el recordatorio de deuda saldada
///   (`GroupSettlementReminderService`): es un pago que te llega, no actividad del grupo.
nonisolated enum GroupNoticeTypeLogic {
    enum Kind: Equatable {
        case severalChanges
        case expense(myShare: Double)
        case settlement
        case pendingMember
        case newMember
        case selfApproved
    }

    static func tipo(_ kind: Kind) -> TipoAviso24 {
        switch kind {
        case .expense(let myShare): return myShare > 0 ? .grupoTeToca : .grupoActividad
        case .pendingMember: return .grupoSolicitud
        case .selfApproved: return .grupoAprobado
        case .settlement: return .grupoTePagaron
        case .severalChanges, .newMember: return .grupoActividad
        }
    }
}

// MARK: - RawGroupChanges

/// Raw ids grouped by group, before the participation filter (cheap; no fetch).
private struct RawGroupChanges {
    var newExpenseIDs: [UUID] = []
    var modifiedExpenseIDs: [UUID] = []
    var newSettlementIDs: [UUID] = []
    var newMemberIDs: [UUID] = []
    var newPendingMemberIDs: [UUID] = []
}

// MARK: - GroupChangeSummary

/// Filtered changes for one group — only what concerns the current user.
/// Expenses carry the already-fetched object + my share (avoids re-fetch in build).
private struct GroupChangeSummary {
    var newExpenses: [(expense: SplitExpense, myShare: Double)] = []
    var modifiedExpenses: [(expense: SplitExpense, myShare: Double)] = []
    var newSettlements: [SplitSettlement] = []
    var newMemberIDs: [UUID] = []
    var newPendingMemberIDs: [UUID] = []

    var totalCount: Int {
        newExpenses.count + modifiedExpenses.count
            + newSettlements.count + newMemberIDs.count
            + newPendingMemberIDs.count
    }
}
