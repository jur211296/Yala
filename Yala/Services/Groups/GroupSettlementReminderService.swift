//
//  GroupSettlementReminderService.swift
//  Yala
//
//  El recordatorio amable de liquidación pendiente: un nudge al DEUDOR cuando una deuda de grupo
//  lleva semanas sin moverse. Corre en boot y foreground, junto al resto de chequeos por tiempo
//  transcurrido (`AppBootstrapper.ensureNotificationsScheduled`).
//
//  **Es el primer aviso de Grupos que NO reacciona a un hecho.** `GroupNotificationService` solo
//  habla cuando `SplitSyncManager` le entrega un cambio remoto; este habla porque NO ha pasado nada,
//  y por eso necesita disparo propio, reloj propio y dedup propio (`SettlementReminderTracker`).
//
//  ## Los cuatro gates, en orden de coste
//
//  1. **El toggle propio** (`groupSettlementRemindersEnabled`, default `false`). Cumple el AC «apagar
//     este nudge sin apagar el resto de Grupos».
//  2. **El maestro de Grupos** (`NotificationItem` con `typeRaw == "groups"`, `isActive`). Se respeta
//     a propósito, y no es redundante con el anterior: quien apaga Grupos entero espera no recibir
//     avisos de grupo, y este lo es. La independencia que pide el AC es en el otro sentido.
//  3. **Frescura del canal, POR ZONA** (`GroupChannelFreshness`). El más importante de los cuatro y
//     el que justifica este bloque de prosa: sin él, un arranque con los gastos ya bajados y las
//     liquidaciones todavía en vuelo calcularía una deuda que la otra persona YA PAGÓ y le diría al
//     usuario que la debe. Se decide por zona —no global— porque un grupo rezagado no debe retener
//     los avisos de los demás; el molde es `AppBootstrapper.awaitGroupsChannelEvidence`.
//  4. **La antigüedad y el rate-limit**, ya en `SettlementReminderLogic`.
//
//  ## Sobre el AC de quiescencia del store de Grupos
//
//  Este servicio **no escribe NADA en SwiftData**: lee, y su único efecto persistente es un
//  timestamp en `UserDefaults` vía el tracker. El AC «el chequeo no dispara ningún `save()` sobre el
//  store de Grupos antes de que el import personal asiente» se cumple porque no hay `save()` que
//  disparar, no porque se haya gateado. Si alguien añade aquí una escritura al store, ese AC pasa a
//  necesitar el gate de quiescencia de verdad (`awaitPersonalStoreReady`) — es la clase de bug que
//  costó semanas en la saga de crashes de restore.
//
//  ## Una notificación por GRUPO, no por deuda
//
//  Deberle a tres personas del mismo grupo son tres `Debt`, y tres pushes seguidos serían justo el
//  tono cobrador que la decisión del owner prohíbe. Se manda una, la de la deuda más quieta, y se
//  marcan TODAS las incluidas como avisadas — así el rate-limit sigue siendo por deuda (lo que pide
//  el AC) sin que el usuario reciba una ráfaga.
//

import Foundation
import SwiftData
import UserNotifications

@MainActor
final class GroupSettlementReminderService {

    static let shared = GroupSettlementReminderService()

    private var modelContext: ModelContext?
    private var isChecking = false
    private let tracker: SettlementReminderTracker

    /// Sustituye el envío real en tests. Mismo contrato que `NotificationService.sendNotification`:
    /// `true` = iOS aceptó el request.
    var sendOverride: ((_ title: String, _ body: String, _ deepLink: String) async -> Bool)?

    /// Sustituye la programación real de los avisos de préstamo en tests: lo que se programa y lo que se retira.
    var prestamosOverride: ((_ programar: [ProgramacionPrestamo], _ retirar: [String]) -> Void)?

    /// Lo mismo para los avisos de las ventas en cuotas (2.4).
    var ventasOverride: ((_ programar: [ProgramacionPrestamo], _ retirar: [String]) -> Void)?

    private init() {
        self.tracker = .shared
    }

    /// Init de test — tracker aislado. No usar en producción.
    init(tracker: SettlementReminderTracker) {
        self.tracker = tracker
    }

    func setContext(_ context: ModelContext?) {
        self.modelContext = context
    }

    // MARK: - Chequeo principal

    func checkPendingSettlementsAndNotify(now: Date = .now) async {
        // Préstamos (2.4): su aviso no depende del interruptor de este nudge ni del maestro de Grupos; lo gobiernan
        // los ajustes de avisos 2.4 al programarlo. Aquí solo se apunta en la Bandeja lo que ya tocó.
        revisarPrestamosVencidos(now: now)
        // Y lo programado se pone al día: los de la versión anterior no llevaban tipo propio ni abrían la ficha.
        sincronizarTodosLosPrestamos(context: modelContext, now: now)
        // Ventas en cuotas (2.4): el mismo camino que los préstamos.
        revisarVentasVencidas(now: now)
        // Gate 1 — el toggle propio (default false: nadie recibe esto sin encenderlo).
        guard UserDefaults.standard.bool(forKey: AppPreferences.Keys.groupSettlementRemindersEnabled) else { return }

        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }

        guard let context = modelContext else { return }

        // Gate 2 — el maestro de Grupos.
        guard isGroupsNotificationActive(context: context) else { return }

        let groups: [SplitGroup]
        do {
            groups = try context.fetch(FetchDescriptor<SplitGroup>())
        } catch {
            #if DEBUG
            print("GroupSettlementReminderService: Error fetching groups: \(error)")
            #endif
            return
        }

        // Un grupo archivado, oculto o CONGELADO ya cerró su puerta: no genera avisos. El freeze entra
        // por la misma razón que el filtro por `isActive` de más abajo — en un grupo migrado-congelado
        // las escrituras están bloqueadas (`GroupService` lanza `movedToBackend`), así que un push que
        // pide liquidar manda a una pantalla donde no se puede.
        let candidates = groups.filter {
            !$0.isArchived && !$0.isHiddenForAll && !$0.isMigratedFrozen && !$0.cloudKitZoneID.isEmpty
        }
        guard !candidates.isEmpty else { return }

        // Gate 3 — frescura, esperando a que el canal dé evidencia. Ver `awaitFreshVerdicts`.
        let watched = Set(candidates.map(\.cloudKitZoneID))
        guard let freshness = await awaitFreshVerdicts(context: context, zones: watched) else { return }

        for group in candidates {
            guard let status = freshness[group.cloudKitZoneID] else { continue }
            // `belongsToBackendChannel` ADEMÁS de `isFresh`, y no es redundante: el gate concede
            // `.fresh` INCONDICIONAL a una zona sin canal (`GroupChannelFreshnessGate`: «nadie puede
            // entregarle nada ya, así que "no está" es "no existe"»). Para el editor eso es correcto;
            // aquí significaría lo contrario de lo que necesitamos — los datos de una zona legacy son
            // un snapshot congelado, y sobre ellos «lleva tres semanas sin moverse» es cierto POR
            // CONSTRUCCIÓN, porque nada puede moverlos. Es la misma exclusión que hace
            // `OrphanedBridgedTxSweeper` antes de mirar el veredicto.
            guard status.belongsToBackendChannel, status.isFresh else { continue }
            await checkGroup(group, context: context, now: now)
        }
    }

    /// Espera acotada a que alguna de las zonas VIGILADAS sea fresca, y devuelve el mapa de veredictos.
    /// `nil` si se agota el tope: sin evidencia no se avisa, y se reintenta en el próximo foreground.
    ///
    /// **Preguntar sin esperar es la forma de romper esto sin que ningún test se ponga rojo**, y está
    /// escrito en el repo: `AppBootstrapper.awaitGroupsChannelEvidence` avisa de que en el arranque el
    /// primer `syncCycleOnce` incluye un viaje de red, así que un veredicto pedido en frío da «no
    /// fresco» en TODOS los arranques.
    ///
    /// **Pero la condición de salida mira SOLO las zonas de `zones`, y esa acotación es la mitad que
    /// falta.** El molde de `awaitGroupsChannelEvidence` pregunta «¿alguna zona del store?», y ahí es
    /// inocuo porque su barrido ya excluyó las no-backend de sus candidatas. Copiado tal cual aquí, un
    /// solo grupo legacy en el store —que el gate declara `.fresh` incondicional y para siempre, y que
    /// `LegacyGroupsRetirement` deja en disco oculto -- bastaría para salir del bucle en el primer poll
    /// y congelar el mapa ANTES de que ninguna zona del backend haya completado su pull. El feature
    /// quedaría silenciosamente muerto en el arranque para toda la cohorte que tuvo grupos antiguos.
    ///
    /// Sale **en cuanto una** zona vigilada es fresca, no cuando lo son todas: una zona rezagada no
    /// debe retener los avisos de las demás, se queda para la próxima. El tope es más corto que el de
    /// su molde (60 s) porque esto corre en CADA foreground.
    private func awaitFreshVerdicts(
        context: ModelContext,
        zones: Set<String>
    ) async -> [String: GroupChannelFreshness.ZoneStatus]? {
        let pollInterval: TimeInterval = 2
        let hardCap: TimeInterval = 30
        var waited: TimeInterval = 0

        while true {
            let verdicts = GroupChannelFreshness.verdictsByZone(context: context)
            let watched = zones.compactMap { verdicts[$0] }
            // Sin ninguna zona vigilada EN EL CANAL no hay nada que esperar: esperar el tope entero
            // sería quemar 30 s de polling en cada foreground para acabar sin avisar igual.
            guard watched.contains(where: \.belongsToBackendChannel) else { return nil }
            if watched.contains(where: { $0.belongsToBackendChannel && $0.isFresh }) { return verdicts }
            guard waited < hardCap else { return nil }
            do {
                try await Task.sleep(for: .seconds(pollInterval))
            } catch {
                // Task cancelado ⇒ conservador, no se avisa (regla «nunca `try?` que silencia»).
                return nil
            }
            waited += pollInterval
        }
    }

    /// El maestro de Grupos (`NotificationItem` `.groups`). Fail-CERRADO: si el fetch lanza, no se
    /// avisa — el mismo criterio que `GroupNotificationService`.
    private func isGroupsNotificationActive(context: ModelContext) -> Bool {
        let descriptor = FetchDescriptor<NotificationItem>(predicate: #Predicate { $0.typeRaw == "groups" })
        do {
            guard let item = try context.fetch(descriptor).first else { return false }
            return item.isActive
        } catch {
            #if DEBUG
            print("GroupSettlementReminderService: Error fetching groups notification setting: \(error)")
            #endif
            return false
        }
    }

    // MARK: - Un grupo

    private func checkGroup(_ group: SplitGroup, context: ModelContext, now: Date) async {
        let zoneID = group.cloudKitZoneID
        let members: [SplitMember]
        let expenses: [SplitExpense]
        let shares: [SplitShare]
        let settlements: [SplitSettlement]
        do {
            members = try context.fetch(FetchDescriptor<SplitMember>(
                predicate: #Predicate { $0.groupZoneID == zoneID }))
            expenses = try context.fetch(FetchDescriptor<SplitExpense>(
                predicate: #Predicate { $0.groupZoneID == zoneID }))
            shares = try context.fetch(FetchDescriptor<SplitShare>(
                predicate: #Predicate { $0.groupZoneID == zoneID }))
            settlements = try context.fetch(FetchDescriptor<SplitSettlement>(
                predicate: #Predicate { $0.groupZoneID == zoneID }))
        } catch {
            #if DEBUG
            print("GroupSettlementReminderService: Error fetching zone \(zoneID): \(error)")
            #endif
            return
        }

        // Identidad RESUELTA —no el flag `isCurrentUser`, que en el canal backend nace apagado para
        // casi todo el mundo—, pero **filtrando ANTES por `isActive`**, que es la forma que la regla
        // de `.claude/rules/swiftdata-cloudkit.md` (caso 4) prescribe: `resolver-y-filtrar` devuelve
        // la fila canónica y luego la descarta, dando «no hay nadie» cuando sí lo hay; hay que
        // buscar la que cumple LAS DOS cosas.
        //
        // El estado importa aquí porque `resolveCurrentUserMember` **no lo mira**: puede devolver un
        // member `pendingApproval`, `left` o `removed`. A un pendiente de aprobación no le
        // corresponde ninguna deuda todavía, y a quien salió o fue expulsado del grupo un push que
        // le pide liquidar lo manda a un grupo en el que ya no puede hacerlo.
        //
        // Diverge a propósito de `GroupsViewModel.computeCurrentUserDebts`, que resuelve sin filtrar:
        // la pantalla RESPONDE a quien ya la abrió, y este servicio decide a quién INTERRUMPIR.
        guard let me = GroupExpenseService.resolveCurrentUserMember(
            from: members.filter(\.isActive))?.id.uuidString else { return }

        // **Deudas DIRECTAS siempre (`simplifyDebts: false`), aunque el grupo tenga la simplificación
        // encendida.** Es la decisión menos obvia de este fichero y la primera versión la tuvo al revés,
        // «para que el aviso diga lo mismo que la pantalla». La medición la tumbó: con simplificación,
        // la arista `yo → X` no la produjo ningún gasto entre X y yo — es un enrutado de mínimo flujo
        // de caja calculado sobre los saldos de TERCEROS. Y este feature no muestra un saldo: **afirma
        // una antigüedad**, y ese reloj solo existe por par directo. Los dos daños concretos:
        //
        // 1. **Afirma quietud sobre dinero de ayer.** Si Carlos me prestó 30 hace dos meses y ayer cené
        //    con Ana por 300, el greedy puede emitir «yo → Carlos 230». Mi reloj con Carlos marca dos
        //    meses ⇒ push «lleva semanas sin moverse: le debes 230 a Carlos», cuando 200 de esos nacieron
        //    anoche. Es el AC «un gasto nuevo resetea el contador» roto por la puerta de atrás.
        // 2. **Rompe el rate-limit.** La clave de dedup es `Debt.id` (`from-to-divisa`), y bajo
        //    simplificación el acreedor lo deciden pagos entre terceros: basta con que dos personas que
        //    no soy yo se paguen algo para que la arista se re-enrute, nazca un `Debt.id` virgen y salga
        //    un segundo push en 24 h nombrando a otra persona.
        //
        // El precio, dicho en voz alta: en un grupo con simplificación el importe del aviso puede no
        // coincidir con la fila que enseña la pantalla. Es el lado correcto del trade-off — el importe
        // directo es un hecho verificable con actividad atribuible, y el deep link lleva al grupo, donde
        // la persona ve el reparto real.
        //
        // `showDebtsInSingleCurrency` tampoco se aplica, por lo mismo en su versión suave: no cambia
        // ningún hecho, solo presenta el importe convertido con la última tasa conocida y marcado «≈».
        // Un push no puede llevar ese matiz, y una tasa vieja en un aviso de dinero es peor que el
        // importe real en su moneda real.
        let debts = GroupBalanceService.calculateDebts(
            expenses: expenses,
            shares: shares,
            settlements: settlements,
            simplifyDebts: false
        )

        let activities = Self.activities(me: me, expenses: expenses, shares: shares, settlements: settlements)
        let myDebtIDs = debts.filter { $0.fromMemberID == me }.map(\.id)
        guard !myDebtIDs.isEmpty else { return }

        let lastActivityByPair = SettlementReminderLogic.lastActivityByPair(activities, now: now)
        let due = SettlementReminderLogic.dueReminders(
            debts: debts,
            currentMemberID: me,
            lastActivityByPair: lastActivityByPair,
            lastNotifiedByDebt: tracker.lastNotified(forDebtIDs: myDebtIDs),
            now: now
        )
        guard let oldest = due.first else { return }

        let nameLookup = Dictionary(
            members.map { ($0.id.uuidString, $0.resolvedDisplayName) },
            uniquingKeysWith: { first, _ in first }
        )
        // El copy se elige por número de ACREEDORES, no de deudas — ver `namesASingleCreditor`, que es
        // donde vive el criterio y donde está pinneado.
        var body: String
        if SettlementReminderLogic.namesASingleCreditor(due) {
            let creditor = nameLookup[oldest.toMemberID] ?? L10n.Notifications.Group.fallbackMember
            let amount = YalaFormatterStatic.currency(value: oldest.amount, currencyCode: oldest.currencyCode)
            body = L10n.Notifications.Group.settlementReminder(amount, creditor)
        } else {
            body = L10n.Notifications.Group.settlementReminderMultiple
        }
        // «Última actividad: 2 de noviembre.» (2.4, parte 3): la fecha concreta del último gasto o pago entre los dos,
        // que es lo que hace verificable el «lleva semanas sin moverse». Ver `lastActivityShown`.
        if let lastActivity = SettlementReminderLogic.lastActivityShown(due: due, lastActivityByPair: lastActivityByPair) {
            let dateText = SettlementReminderLogic.activityDateText(
                lastActivity, now: now, locale: LanguageManager.resolved.locale)
            body += "\n" + Avisos24DeudaText.ultimaActividad(dateText)
        }

        let delivered = await send(
            title: group.name.isEmpty ? L10n.Notifications.Group.fallbackGroup : group.name,
            body: body,
            deepLink: "groups/\(group.id.uuidString)"
        )

        // Solo con entrega confirmada. Marcar tras un `false` quemaría la semana de supresión sin
        // que el usuario haya visto nada (ver docblock de `NotificationService.sendNotification`).
        guard delivered else { return }
        for debt in due {
            tracker.markNotified(debtID: debt.id, at: now)
        }
    }

    private func send(title: String, body: String, deepLink: String) async -> Bool {
        if let override = sendOverride {
            return await override(title, body, deepLink)
        }
        // `tipo: .deuda` explícito: desde 2.4 parte 3 el cuerpo lleva la línea de la última actividad y ya no casa con el
        // formato con el que `ClasificadorAvisos24` reconocía la deuda por su texto. Sin esto, salía como `.grupoActividad`.
        return await NotificationService.shared.sendNotification(
            title: title, body: body, deepLink: deepLink, tipo: .deuda)
    }

    // MARK: - Actividad

    /// Los hechos que han movido las cuentas del usuario con cada otro miembro.
    ///
    /// **Qué fecha lleva cada hecho, y por qué:**
    /// - Gasto ⇒ `createdAt`, no `date`. `date` es cuándo se gastó y puede ser retroactiva; un gasto
    ///   registrado hoy con fecha del mes pasado ES actividad de hoy, y con `date` no resetearía el
    ///   contador — el usuario acabaría recibiendo un aviso justo después de tocar la deuda. Y desde 2.4 la mayor
    ///   entre `createdAt` y `editedAt`: editar hoy un gasto de hace dos meses cambia la deuda hoy.
    /// - Liquidación ⇒ la mayor entre `date` (la tecleada) y `recordedAt` (cuándo se registró, desde 2.4): un pago
    ///   retro-fechado registrado hoy es actividad de hoy.
    /// Los dos campos nuevos son `nil` en filas de antes, y entonces cuenta lo de siempre
    /// (`SettlementReminderLogic.activityDate`).
    ///
    /// **Las liquidaciones SIN confirmar también cuentan**, aunque no muevan el saldo: registrar un
    /// pago es movimiento, y recordarle la deuda a quien acaba de decir que la pagó y espera
    /// confirmación es exactamente el tono que este feature evita.
    /// `nonisolated` porque es PURA: solo lee propiedades de los modelos que recibe y no toca ningún
    /// estado de la clase. Es lo que la hace verificable desde `YalaTests`, cuyo target no lleva
    /// `SWIFT_DEFAULT_ACTOR_ISOLATION` y por tanto corre sus tests fuera del MainActor.
    nonisolated static func activities(
        me: String,
        expenses: [SplitExpense],
        shares: [SplitShare],
        settlements: [SplitSettlement]
    ) -> [DebtActivity] {
        var result: [DebtActivity] = []
        let sharesByExpense = Dictionary(grouping: shares, by: \.expenseID)

        for expense in expenses {
            let participants = Set(sharesByExpense[expense.id]?.map(\.memberID) ?? []).union([expense.paidByMemberID])
            guard participants.contains(me) else { continue }
            for other in participants where other != me {
                result.append(DebtActivity(
                    memberA: me, memberB: other,
                    at: SettlementReminderLogic.activityDate(user: expense.createdAt, system: expense.editedAt)))
            }
        }

        for settlement in settlements {
            let pair = [settlement.fromMemberID, settlement.toMemberID]
            guard pair.contains(me), let other = pair.first(where: { $0 != me }) else { continue }
            result.append(DebtActivity(
                memberA: me, memberB: other,
                at: SettlementReminderLogic.activityDate(user: settlement.date, system: settlement.recordedAt)))
        }

        return result
    }
}

// MARK: - Textos (2.4, parte 3)

/// Tabla propia (`Avisos24Deuda.strings`), leída con el idioma de la app como `AvisosAprobar24Text`. Va aparte de
/// `Localizable.strings` y de `Avisos24.strings` para que el lote no choque con los otros que tocan esas tablas.
enum Avisos24DeudaText {
    static let table = "Avisos24Deuda"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "avisos24Deuda.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Última actividad: 2 de noviembre.»
    static func ultimaActividad(_ fecha: String) -> String {
        String(format: string("ultimaActividad"), locale: LanguageManager.resolved.locale, fecha)
    }
}

// MARK: - Préstamos con personas (2.4)

/// El recordatorio suave de un préstamo: a las 9:00 del día acordado, solo a quien prestó, con el nivel «Te conviene
/// saber» de los avisos 2.4 (no suena; va a Bandeja › Avisos). Tiene su tipo, `.prestamoPersona`, y su interruptor,
/// «Préstamos con personas» (YAL-127). Tocarlo abre la ficha de la persona.
///
/// Dos caminos que se cubren: la notificación de calendario que iOS entrega a su hora (y que `recogerEntregados` pasa
/// a la Bandeja al volver), y `revisarPrestamosVencidos`, que al volver a primer plano apunta en la Bandeja los que ya
/// tocaron aunque las notificaciones estén apagadas. Los dos con el mismo id, así que no se duplican.
extension GroupSettlementReminderService {
    nonisolated static func idPrestamo(_ id: UUID) -> String { "prestamo-\(id.uuidString)" }

    /// Sustituible en tests: lo que se programaría (id, fecha) y lo que se retira.
    nonisolated struct ProgramacionPrestamo: Equatable, Sendable {
        let id: String
        let fecha: Date
        let titulo: String
        let cuerpo: String
    }

    /// Qué hay que programar y qué retirar para los préstamos de una persona. Puro.
    nonisolated static func planPrestamos(_ prestamos: [PrestamosLogic.Prestamo], persona: String, ahora: Date,
                                          calendar: Calendar = .current,
                                          texto: (PrestamosLogic.Prestamo) -> (titulo: String, cuerpo: String))
        -> (programar: [ProgramacionPrestamo], retirar: [String])
    {
        var programar: [ProgramacionPrestamo] = []
        var retirar: [String] = []
        for prestamo in prestamos {
            let id = idPrestamo(prestamo.id)
            guard let momento = PrestamosLogic.momentoDelAviso(prestamo, calendar: calendar), momento > ahora else {
                retirar.append(id)
                continue
            }
            let (titulo, cuerpo) = texto(prestamo)
            programar.append(ProgramacionPrestamo(id: id, fecha: momento, titulo: titulo, cuerpo: cuerpo))
        }
        return (programar, retirar)
    }

    /// El texto del aviso: «Diego: hoy era la fecha acordada» / «Te debe S/ 350.00 de los S/ 500.00 del 14 nov.».
    static func textoPrestamo(_ prestamo: PrestamosLogic.Prestamo, persona: String) -> (titulo: String, cuerpo: String) {
        (PrestamosTexto.avisoTitulo(persona),
         PrestamosTexto.avisoCuerpo(
            pendiente: PrestamosFichaDatos.dinero(prestamo.pendienteCentimos, prestamo.divisa, paraMandar: true),
            total: PrestamosFichaDatos.dinero(prestamo.montoCentimos, prestamo.divisa, paraMandar: true),
            fecha: PrestamosFichaDatos.fechaCorta(prestamo.fecha)))
    }

    /// El enlace del aviso: la ficha de la persona (`grupoID` es el id de su `SplitGroup`).
    nonisolated static func enlacePrestamo(grupoID: UUID) -> String { AlertDeepLink.person.deepLink(for: grupoID) }

    /// Lo que lleva la notificación programada: textos, tipo propio y el enlace a la ficha de la persona.
    static func contenidoPrestamo(_ item: ProgramacionPrestamo, grupoID: UUID,
                                  interrupcion: Interrupcion24) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = item.titulo
        content.body = item.cuerpo
        content.userInfo = ["deepLink": enlacePrestamo(grupoID: grupoID)]
        Avisos24Envio.aplicar(interrupcion, tipo: .prestamoPersona, a: content)
        return content
    }

    /// Reprograma los avisos de los préstamos de una persona tras crear, abonar o mover la fecha. Con «Préstamos con
    /// personas» apagado (o el general), los retira y no pone ninguno.
    func sincronizarPrestamos(_ prestamos: [PrestamosLogic.Prestamo], persona: String, grupoID: UUID,
                              ahora: Date = .now, ajustes: Ajustes24 = Ajustes24Almacen.leer()) {
        let plan = Self.planPrestamos(prestamos, persona: persona, ahora: ahora) {
            Self.textoPrestamo($0, persona: persona)
        }
        let programados = plan.programar.compactMap { item in
            DecidirAviso24.programado(.prestamoPersona, para: item.fecha, ajustes: ajustes).map { (item, $0) }
        }
        if let override = prestamosOverride {
            let puestos = programados.map(\.0)
            override(puestos, plan.retirar + plan.programar.filter { !puestos.contains($0) }.map(\.id))
            return
        }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: plan.retirar + plan.programar.map(\.id))
        for (item, efectivo) in programados {
            let content = Self.contenidoPrestamo(item, grupoID: grupoID, interrupcion: efectivo.interrupcion)
            let partes = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: efectivo.fecha)
            let request = UNNotificationRequest(
                identifier: item.id, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: partes, repeats: false))
            center.add(request) { error in
                #if DEBUG
                if let error { print("GroupSettlementReminderService: Error scheduling loan reminder: \(error)") }
                #endif
            }
        }
    }

    /// Al cambiar «Préstamos con personas» o el interruptor general, y al volver a primer plano: deja lo programado de
    /// todos los préstamos de acuerdo con los ajustes.
    func sincronizarTodosLosPrestamos(context: ModelContext?, now: Date = .now) {
        guard let context else { return }
        for ficha in fichasConPrestamos(context: context) {
            sincronizarPrestamos(ficha.prestamos, persona: ficha.persona, grupoID: ficha.grupoID, ahora: now)
        }
    }

    /// Al volver a primer plano: los préstamos cuyo aviso ya tocó se apuntan en la Bandeja (una vez, por id). Con
    /// «Préstamos con personas» apagado no se apuntan: es un aviso que no suena, y apagarlo tiene que notarse ahí.
    func revisarPrestamosVencidos(now: Date = .now) {
        guard let context = modelContext, Ajustes24Almacen.leer().estaEncendido(.prestamos) else { return }
        let yaEnBandeja = Set(AvisosGuardados24Almacen.leer().map(\.id))
        for ficha in fichasConPrestamos(context: context) {
            for prestamo in ficha.prestamos where PrestamosLogic.avisoVencido(prestamo, ahora: now)
                && !yaEnBandeja.contains(Self.idPrestamo(prestamo.id)) {
                let texto = PrestamosTexto.bandejaTitulo(
                    persona: ficha.persona,
                    pendiente: PrestamosFichaDatos.dinero(prestamo.pendienteCentimos, prestamo.divisa, paraMandar: true))
                Avisos24Envio.guardar(
                    tipo: .prestamoPersona, id: Self.idPrestamo(prestamo.id), titulo: texto,
                    cuerpo: PrestamosTexto.bandejaCuerpo, destino: Self.enlacePrestamo(grupoID: ficha.grupoID),
                    ahora: PrestamosLogic.momentoDelAviso(prestamo) ?? now)
            }
        }
    }

    /// Los préstamos de cada persona, leídos del almacén.
    private struct FichaConPrestamos {
        let grupoID: UUID
        let persona: String
        let prestamos: [PrestamosLogic.Prestamo]
    }

    private func fichasConPrestamos(context: ModelContext) -> [FichaConPrestamos] {
        let pagos: [SplitSettlement]
        let grupos: [SplitGroup]
        do {
            pagos = try context.fetch(FetchDescriptor<SplitSettlement>(predicate: #Predicate<SplitSettlement> { $0.isLoan }))
            guard !pagos.isEmpty else { return [] }
            grupos = try context.fetch(FetchDescriptor<SplitGroup>())
        } catch {
            #if DEBUG
            print("GroupSettlementReminderService: Error fetching loans: \(error)")
            #endif
            return []
        }
        let conPrestamos = Set(pagos.map(\.groupZoneID))
        var fichas: [FichaConPrestamos] = []
        for grupo in grupos where grupo.isPerson && !grupo.isDeleted && conPrestamos.contains(grupo.cloudKitZoneID) {
            let miembros: [SplitMember]
            let todos: [SplitSettlement]
            do {
                miembros = try GroupService.shared.fetchMembers(for: grupo)
                todos = try GroupExpenseService.shared.fetchSettlements(for: grupo)
            } catch {
                #if DEBUG
                print("GroupSettlementReminderService: Error fetching a person's loans: \(error)")
                #endif
                continue
            }
            // Identidad RESUELTA, no el flag `isCurrentUser`: en el canal backend nace apagado.
            guard let yoMiembro = GroupExpenseService.resolveCurrentUserMember(from: miembros) else { continue }
            let otros = miembros.filter { $0.id != yoMiembro.id }
            let prestamos = PrestamosLogic.prestamos(PrestamosFichaDatos.pagos(
                settlements: todos, myMemberID: yoMiembro.id.uuidString,
                personMemberIDs: Set(otros.map { $0.id.uuidString })))
            fichas.append(FichaConPrestamos(
                grupoID: grupo.id, persona: otros.first?.displayName ?? grupo.name, prestamos: prestamos))
        }
        return fichas
    }
}

// MARK: - Ventas en cuotas (2.4)

/// El aviso de cada cuota por cobrar de una venta (decisión `recordatorio: A`, 10-dic-2026): igual que los préstamos,
/// a las 9:00 del día de la cuota, solo a quien vende, nivel «Te conviene saber». Se programa la próxima cuota sin
/// cobrar de cada venta; al volver a primer plano, la que ya tocó y sigue sin cobrarse se apunta en la Bandeja.
extension GroupSettlementReminderService {
    nonisolated static func idVenta(_ id: UUID, cuota: Int) -> String { "venta-\(id.uuidString)-\(cuota)" }

    /// Qué programar y qué retirar. Puro. `avisa` dice si la persona quiere el aviso de esa venta.
    nonisolated static func planVentas(_ ventas: [VentaCuotasLogic.Venta], avisa: (UUID) -> Bool, ahora: Date,
                                       calendar: Calendar = .current,
                                       texto: (VentaCuotasLogic.Venta, VentaCuotasLogic.Cuota)
                                           -> (titulo: String, cuerpo: String))
        -> (programar: [ProgramacionPrestamo], retirar: [String])
    {
        var programar: [ProgramacionPrestamo] = []
        var retirar: [String] = []
        for venta in ventas {
            let cuotas = VentaCuotasLogic.calendario(venta, hoy: ahora, calendar: calendar)
            let proxima = avisa(venta.id)
                ? cuotas.first { VentaCuotasLogic.momentoDelAviso($0, ahora: ahora, calendar: calendar) != nil }
                : nil
            for cuota in cuotas {
                let id = idVenta(venta.id, cuota: cuota.numero)
                if let proxima, proxima.numero == cuota.numero,
                   let momento = VentaCuotasLogic.momentoDelAviso(cuota, ahora: ahora, calendar: calendar) {
                    let (titulo, cuerpo) = texto(venta, cuota)
                    programar.append(ProgramacionPrestamo(id: id, fecha: momento, titulo: titulo, cuerpo: cuerpo))
                } else {
                    retirar.append(id)
                }
            }
        }
        return (programar, retirar)
    }

    /// «Hoy te toca cobrar: iPhone 13» / «Cuota 3 de 6 · S/ 300.00 · Diego».
    static func textoVenta(_ venta: VentaCuotasLogic.Venta, _ cuota: VentaCuotasLogic.Cuota,
                           persona: String?) -> (titulo: String, cuerpo: String) {
        (VentasEnCuotas24Text.avisoTitulo(venta.titulo),
         VentasEnCuotas24Text.avisoCuerpo(
            numero: cuota.numero, de: venta.cuotas,
            monto: PrestamosFichaDatos.dinero(Int(VentaCuotasLogic.centimos(cuota.falta)), venta.moneda, paraMandar: true),
            persona: persona))
    }

    /// Reprograma los avisos de todas las ventas (tras crear, cobrar, editar o borrar una).
    func sincronizarVentas(context: ModelContext? = nil, ahora: Date = .now) {
        guard let context = context ?? modelContext else { return }
        let leidas = VentaCuotasService.ventas(context: context)
        let nombres = Dictionary(VentaCuotasService.personas(context: context).map { ($0.cloudKitZoneID, $0.name) },
                                 uniquingKeysWith: { a, _ in a })
        let plan = Self.planVentas(leidas.map(\.venta), avisa: { VentaAvisoPreferencia.avisa($0) }, ahora: ahora) {
            Self.textoVenta($0, $1, persona: $0.personaZoneID.flatMap { nombres[$0] })
        }
        if let override = ventasOverride {
            override(plan.programar, plan.retirar)
            return
        }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: plan.retirar + plan.programar.map(\.id))
        let ajustes = Ajustes24Almacen.leer()
        for item in plan.programar {
            guard let efectivo = DecidirAviso24.programado(.grupoTePagaron, para: item.fecha, ajustes: ajustes) else {
                continue
            }
            let content = UNMutableNotificationContent()
            content.title = item.titulo
            content.body = item.cuerpo
            content.userInfo = ["deepLink": "planning"]
            Avisos24Envio.aplicar(efectivo.interrupcion, tipo: .grupoTePagaron, a: content)
            let partes = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: efectivo.fecha)
            let request = UNNotificationRequest(
                identifier: item.id, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: partes, repeats: false))
            center.add(request) { error in
                #if DEBUG
                if let error { print("GroupSettlementReminderService: Error scheduling sale reminder: \(error)") }
                #endif
            }
        }
    }

    /// Al volver a primer plano: la cuota cuyo aviso ya tocó y sigue sin cobrarse se apunta en la Bandeja (una vez, por
    /// id), y se reprograma la siguiente.
    func revisarVentasVencidas(now: Date = .now, calendar: Calendar = .current) {
        guard let context = modelContext else { return }
        let leidas = VentaCuotasService.ventas(context: context)
        guard !leidas.isEmpty else { return }
        let nombres = Dictionary(VentaCuotasService.personas(context: context).map { ($0.cloudKitZoneID, $0.name) },
                                 uniquingKeysWith: { a, _ in a })
        let yaEnBandeja = Set(AvisosGuardados24Almacen.leer().map(\.id))
        for venta in leidas.map(\.venta) where VentaAvisoPreferencia.avisa(venta.id) {
            for cuota in VentaCuotasLogic.calendario(venta, hoy: now, calendar: calendar) where cuota.estado != .cobrada {
                guard let momento = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: cuota.fecha),
                      momento <= now else { continue }
                let id = Self.idVenta(venta.id, cuota: cuota.numero)
                guard !yaEnBandeja.contains(id) else { continue }
                let texto = Self.textoVenta(venta, cuota, persona: venta.personaZoneID.flatMap { nombres[$0] })
                Avisos24Envio.guardar(tipo: .grupoTePagaron, id: id, titulo: texto.titulo, cuerpo: texto.cuerpo,
                                      destino: "planning", ahora: momento)
            }
        }
        sincronizarVentas(context: context, ahora: now)
    }
}
