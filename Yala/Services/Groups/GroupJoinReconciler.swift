//
//  GroupJoinReconciler.swift
//  Yala
//
//  Consume los join intents de `PendingJoinStore`: cuando el SplitGroup de la
//  zona aceptada por fin existe localmente, asegura el SplitMember del current
//  user (pendingApproval para invitados) y lo encola al engine correcto.
//
//  Reemplaza el one-shot silencioso de `acceptShare` (`if let group { ensure }`
//  — bug 2026-07-11: si la zona no había bajado, el member jamás nacía y el
//  owner nunca recibía la solicitud). Triggers: acceptShare (user-tap), boot
//  (AppBootstrapper, gated por quiescencia), foreground (ContentView .active) y,
//  desde L24b · YAL-73, networkRestored (la red vuelve con la app abierta).
//
//  Decisiones en `GroupJoinReconcileLogic` (pure, testeable). Logs fuera de
//  #if DEBUG (excepción SplitSync consciente, sin PII — el displayName del
//  intent JAMÁS se loguea).
//

import Foundation
import OSLog
import SwiftData

@MainActor
enum GroupJoinReconciler {

    enum Trigger: String {
        case acceptShare, boot, foreground
        /// L24b · YAL-73: la red volvió con la app abierta. Solo reintenta lo que la persona ya confirmó
        /// (`retriesOnNetworkRestored`): `groups.invite.slow.body` le promete que el grupo aparecerá «apenas esté listo».
        case networkRestored
    }

    private static let logger = Logger(subsystem: "com.yala", category: "SplitSync")

    // MARK: - Uniones en vuelo (L24b · YAL-74, la guarda de reentrada)

    /// Grupos con un `join_group` en vuelo. Lo abre y lo cierra `GroupBackendInviteEntryHandler.attemptJoin`, el único
    /// sitio que llama al RPC. Memoria del PROCESO: una unión no sobrevive a un relanzamiento.
    ///
    /// **Por qué una guarda POR GRUPO y no un candado de pasada entera.** La carrera del ticket es una pasada de primer
    /// plano que decide sobre un grupo mientras su unión vuela: con el tap ya gastado y un miembro `rejected`, decidía
    /// `.correctAndClear` y borraba la invitación justo antes de que la unión fallara por algo pasajero. Un candado de
    /// pasada perdería, además, la zona que un `.acceptShare` concurrente trae confirmada (`userConfirmedZone`).
    private static var joinsInFlight: Set<String> = []

    static func beginJoin(groupID: String) { joinsInFlight.insert(groupID) }
    static func endJoin(groupID: String) { joinsInFlight.remove(groupID) }
    static func isJoinInFlight(groupID: String) -> Bool { joinsInFlight.contains(groupID) }

    // MARK: - Reintento al volver la red (L24b · YAL-73)

    /// Qué se reintenta al volver la red: solo una invitación backend que la persona ya confirmó. Una sin confirmar
    /// abriría su hoja de golpe con la persona en otra parte de la app; ésa la sigue retomando el paso a primer plano.
    static func retriesOnNetworkRestored(_ entry: PendingJoinEntry) -> Bool {
        entry.isBackendJoin && entry.isInviteConfirmed
    }

    /// Último estado de conexión visto. `nil` hasta la primera observación, que solo fija la base.
    private static var lastKnownConnected: Bool?
    private static var watchingConnectivity = false

    /// Un cambio de conexión. Lanza la pasada `.networkRestored` solo al pasar de sin red a con red: el monitor repite
    /// «con red» sin que cambie nada, y eso no es una vuelta.
    static func connectivityChanged(isConnected: Bool, now: Date = .now) async {
        let previous = lastKnownConnected
        lastKnownConnected = isConnected
        guard previous == false, isConnected else { return }
        logger.notice("JoinReconcile[networkRestored]: la red volvió → reintento de las uniones confirmadas")
        await reconcile(trigger: .networkRestored, now: now)
    }

    /// Pone al reconciler a escuchar `NetworkMonitor`. Idempotente; lo llama el arranque junto al reconcile de boot.
    static func startWatchingConnectivity() {
        guard !watchingConnectivity else { return }
        watchingConnectivity = true
        observeConnectivity()
    }

    /// `withObservationTracking` avisa UNA vez y ANTES de que el valor cambie: se rearma en cada aviso y lee el valor
    /// nuevo una vuelta del main actor después, cuando el setter ya terminó.
    private static func observeConnectivity() {
        let connected = withObservationTracking {
            NetworkMonitor.shared.isConnected
        } onChange: {
            Task { @MainActor in observeConnectivity() }
        }
        Task { @MainActor in await connectivityChanged(isConnected: connected) }
    }

    #if DEBUG
    static func _testResetConnectivity() { lastKnownConnected = nil }
    #endif

    /// S1 (G4): `sub` de la sesión Nube para el match de members backend. Inyectable para tests.
    static var backendUserIDProvider: @MainActor () -> String? = { CloudAuthService.shared.currentUserID }

    /// Recorre los intents vigentes y reconcilia los que ya tienen zona local.
    /// - Parameters:
    ///   - userConfirmedZone: **la zona sobre la que la PERSONA acaba de actuar**, y solo esa. Este barrido
    ///     recorre TODAS las entries vigentes (hasta 8, 7 días de TTL), así que sin este dato un
    ///     `.acceptShare` convertía a `.userAction` a invitaciones que nadie había mirado: tapear «Unirme»
    ///     en la hoja del grupo A sellaba B como confirmada —y su hoja no volvía a presentarse JAMÁS—,
    ///     que es literalmente el defecto que `PendingJoinEntry.inviteConfirmedAt` existe para cerrar.
    ///     `nil` conserva el comportamiento anterior (todas), y solo debería usarse donde no haya zona que
    ///     nombrar.
    ///   - context/groupLookup/engineReady: inyectables para tests; defaults de
    ///     producción (mainContext del sync).
    static func reconcile(
        trigger: Trigger,
        userConfirmedZone: String? = nil,
        context providedContext: ModelContext? = nil,
        groupLookup: ((String) -> SplitGroup?)? = nil,
        engineReady: ((SplitGroup) -> Bool)? = nil,
        now: Date = .now
    ) async {
        let entries = PendingJoinStore.all(now: now)
        guard !entries.isEmpty else { return }

        // Los triggers no-user esperan la quiescencia del import personal (el
        // save del ensure comitea el mainContext COMPARTIDO — regla CLAUDE.md).
        // acceptShare es user-tap: residual documentado, no se gatea.
        if trigger != .acceptShare, !iCloudSyncService.shared.isImportQuiescent {
            logger.notice("JoinReconcile[\(trigger.rawValue, privacy: .public)]: deferred — import not quiescent (\(entries.count) intents)")
            MetricsService.canary(.groupJoinIntentDeferred, detail: "importNotQuiescent")
            return
        }

        for entry in entries {
            // L24b · YAL-73: al volver la red solo se reintenta lo que la persona ya confirmó.
            if trigger == .networkRestored, !retriesOnNetworkRestored(entry) { continue }
            // L24b · YAL-74: con la unión en vuelo no se decide nada sobre ese grupo. El intento que vuela gastará o
            // re-armará el tap al volver, y la pasada siguiente decidirá con ese dato.
            if let groupID = entry.backendGroupID, isJoinInFlight(groupID: groupID) {
                logger.notice("JoinReconcile[\(trigger.rawValue, privacy: .public)]: \(entry.zoneName, privacy: .public) skip — join in flight")
                continue
            }
            // R5: discriminador backend↔CloudKit por `isBackendJoin` (token presente) con PRIORIDAD
            // sobre el flag — una entry backend JAMÁS se procesa por el camino CloudKit (mis-enqueue de
            // un grupo sin zona). El flag se re-chequea DENTRO (skipFlagOff conserva el intent).
            if entry.isBackendJoin {
                await reconcileBackendEntry(entry, trigger: trigger,
                                            userConfirmedZone: userConfirmedZone,
                                            context: providedContext)
                continue
            }

            let group = groupLookup?(entry.zoneName) ?? GroupService.shared.group(for: entry.zoneName)
            // Fase 3: el transporte que respondía «¿hay engine para esta zona?» ya no existe, así que en
            // producción esta rama es siempre `.waitForEngines` — un intent CloudKit no puede completarse
            // por ningún canal. NO se convierte en `.skip`: eso limpiaría el intent y perdería el registro
            // de que el usuario quiso unirse; el TTL de 7 días de `PendingJoinStore` lo cierra solo, y su
            // canario `groupJoinIntentDeferred` queda acotado a esa ventana en vez de para siempre. El seam
            // `engineReady` se conserva porque es lo único que ejercita esta rama desde los tests.
            let engineIsReady: Bool = {
                guard let group else { return false }
                return engineReady?(group) ?? false
            }()

            switch GroupJoinReconcileLogic.decide(
                hasIntent: true,
                groupExistsLocally: group != nil,
                engineReady: engineIsReady
            ) {
            case .skip:
                continue

            case .waitForGroup:
                logger.notice("JoinReconcile[\(trigger.rawValue, privacy: .public)]: zone \(entry.zoneName, privacy: .public) not local yet — waiting")
                MetricsService.canary(.groupJoinIntentDeferred, detail: "waitForGroup")
                GroupJoinIntentTracker.shared.rehydrate(zoneName: entry.zoneName)

            case .waitForEngines:
                logger.notice("JoinReconcile[\(trigger.rawValue, privacy: .public)]: engines not ready for \(entry.zoneName, privacy: .public)")
                MetricsService.canary(.groupJoinIntentDeferred, detail: "enginesNotReady")

            case .reconcile:
                guard let group else { continue }
                GroupJoinIntentTracker.shared.noteGroupInserted(zoneName: entry.zoneName)
                await reconcileEntry(entry, group: group, trigger: trigger, context: providedContext)
            }
        }
    }

    // MARK: - Reconcile de una entry BACKEND (G4-invites, DARK)

    /// Camino backend (R5): NUNCA `ensureCurrentUserMemberExists` (crearía un SplitMember + enqueueSave
    /// al CKSyncEngine de un grupo sin zona CloudKit). El server crea la membresía síncronamente vía el
    /// `join_group` RPC; el intent solo cubre (i) reintento de join transitorio, (ii) presentación
    /// encadenada sign-in/consent y (iii) aplicar displayName/currency al materializar por pull.
    private static func reconcileBackendEntry(
        _ entry: PendingJoinEntry,
        trigger: Trigger,
        userConfirmedZone: String?,
        context providedContext: ModelContext?
    ) async {
        guard let groupID = entry.backendGroupID, let token = entry.inviteToken else {
            logger.error("JoinReconcile[\(trigger.rawValue, privacy: .public)]: backend intent \(entry.zoneName, privacy: .public) sin groupID/token — conservado")
            return
        }
        // S1: la presencia del member backend se detecta por match directo userID/memberKey == sub —
        // JAMÁS por `isCurrentUser` (`GroupsSyncClient.applyMember` nunca lo setea → con el check de
        // CloudKit `memberLocallyPresent` sería false para siempre: intent nunca limpiado, corrección R1
        // nunca corrida, y falso `groupJoinIntentExpired` a los 7 días).
        let backendMember = backendCurrentUserMember(zoneName: entry.zoneName, context: providedContext)
        // Re-solicitud en silencio: un member local en estado TERMINAL (hoy solo `rejected` baja del pull)
        // es un residuo, no una membresía viva, y sin esto ganaba a la cadena sesión/consent/join — el
        // intent se limpiaba sin llamar nunca al RPC y el enlace nuevo no hacía nada en frío.
        let memberInTerminalState = backendMember.map {
            GroupJoinReconcileLogic.isTerminal($0.memberStatus)
        } ?? false
        // PEEK, no consumo: aquí se DECIDE. El tap se gasta donde ocurre el efecto (`attemptJoin`), o
        // boot y foreground del mismo arranque se lo comerían antes de que el join llegue a salir.
        let userTappedInviteThisLaunch = GroupBackendInviteEntryHandler.isInviteTapArmed(groupID: groupID)

        switch GroupJoinReconcileLogic.decideBackend(
            flagEnabled: CloudSyncFlags.groupsBackendEnabled,
            hasSession: CloudAuthService.shared.hasSession,
            isConsented: GroupsConsentState.isAccepted,
            memberLocallyPresent: backendMember != nil,
            memberInTerminalState: memberInTerminalState,
            userTappedInviteThisLaunch: userTappedInviteThisLaunch
        ) {
        case .skipFlagOff:
            // R5: flag rolled back — conservar hasta TTL, jamás procesar por CloudKit.
            logger.notice("JoinReconcile[\(trigger.rawValue, privacy: .public)]: backend intent \(entry.zoneName, privacy: .public) skip — flag OFF (conservado)")
            // Nada que enseñar por esta invitación: «Abriendo tu invitación…» no espera a su techo (card z81w).
            InviteOpeningState.shared.finish(.nothingToOpen)

        case .correctAndClear:
            // Ya es miembro: no hay cadena que releve a la bienvenida, así que la apertura termina aquí (card z81w).
            InviteOpeningState.shared.finish(.nothingToOpen)
            await GroupBackendInviteEntryHandler.correctDisplayNameIfNeeded(
                groupID: groupID, intentName: entry.displayName,
                currentMemberDisplayName: backendMember?.displayName ?? "")
            if let group = GroupService.shared.group(for: entry.zoneName) {
                applyGroupCurrencyIfNeeded(entry: entry, group: group)
            }
            if GroupJoinReconcileLogic.shouldClearBackendIntent(memberLocallyPresent: true) {
                PendingJoinStore.clear(zoneName: entry.zoneName)
            }
            if let status = backendMember?.memberStatus {
                GroupJoinIntentTracker.shared.rehydrate(zoneName: entry.zoneName)
                GroupJoinIntentTracker.shared.noteMemberResolved(zoneName: entry.zoneName, status: status)
            }
            // El detail distingue el member VIVO del residuo TERMINAL. Con un member `rejected` (o
            // `left`/`removed`) no se reconcilió ningún join —no lo hubo—, y emitir el mismo evento que
            // un join real metía en la serie entradas que jamás ocurrieron: el canario mentía.
            MetricsService.canary(
                .groupJoinIntentReconciled,
                detail: "\(trigger.rawValue)|\(memberInTerminalState ? "backendMemberTerminal" : "backendMemberPresent")"
            )
            logger.notice("JoinReconcile[\(trigger.rawValue, privacy: .public)]: backend member present for \(entry.zoneName, privacy: .public) → intent cleared")

        case .presentSignIn, .presentConsent, .join:
            // El driver del handler re-evalúa las mismas condiciones vivas y presenta o (re)intenta join.
            await GroupBackendInviteEntryHandler.drive(
                groupID: groupID, token: token,
                source: mapTrigger(trigger, entryZone: entry.zoneName, userConfirmedZone: userConfirmedZone))
        }
    }

    /// S1: el SplitMember del current user materializado por el PULL backend, o nil. Match por
    /// `userID`/`memberKey == sub` (pure logic `backendMemberMatchesCurrentUser`) — SIN depender de
    /// `isCurrentUser`, que `applyMember` no setea. Contexto: el inyectado (tests) o el del propio
    /// `SplitGroup` local (mismo mainContext donde el pull materializa; sin grupo local tampoco hay
    /// member local — el pull trae ambos). Internal para test directo.
    static func backendCurrentUserMember(
        zoneName: String,
        context providedContext: ModelContext?
    ) -> SplitMember? {
        guard let context = providedContext
            ?? GroupService.shared.group(for: zoneName)?.modelContext
        else { return nil }
        let descriptor = FetchDescriptor<SplitMember>(
            predicate: #Predicate { $0.groupZoneID == zoneName }
        )
        do {
            let members = try context.fetch(descriptor)
            let currentID = backendUserIDProvider()
            return members.first {
                GroupJoinReconcileLogic.backendMemberMatchesCurrentUser(
                    memberUserID: $0.userID, memberKey: $0.memberKey, currentUserID: currentID)
            }
        } catch {
            logger.error("JoinReconcile: backend member fetch failed for \(zoneName, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// **`.userAction` es de UNA zona, no del barrido entero — 2026-09-05.** Este método recibe la entry
    /// que se está procesando y la zona sobre la que la persona actuó, porque `reconcile` itera todas las
    /// vigentes: mapear `.acceptShare` a `.userAction` sin mirar la zona le atribuía a CADA invitación viva
    /// un tap que solo se dio en una. Con el sello persistente (`inviteConfirmedAt`) eso dejaba de ser un
    /// join de más y pasaba a ser permanente: la hoja de la otra invitación no se presentaba nunca.
    ///
    /// Una entry que NO es la confirmada se procesa como `.foreground`, que es exactamente lo que es —un
    /// barrido de fondo aprovechando el momento—: conserva su reintento de join y su presentación, sin
    /// heredar el discriminador que suprime la hoja.
    private static func mapTrigger(
        _ trigger: Trigger,
        entryZone: String,
        userConfirmedZone: String?
    ) -> GroupBackendInviteEntryHandler.Source {
        switch trigger {
        // .acceptShare = user-tap (CTA del invite onboarding / retry del banner) → el drive NO debe
        // re-presentar el onboarding para ESA zona (discriminador canPresentOnboarding de A2).
        case .acceptShare:
            guard let userConfirmedZone else { return .userAction }
            return entryZone == userConfirmedZone ? .userAction : .foreground
        case .foreground: return .foreground
        // La red que vuelve es la app moviéndose sola, como el primer plano: jamás confirma nada por la persona.
        case .networkRestored: return .foreground
        case .boot: return .boot
        }
    }

    // MARK: - Reconcile de una entry

    private static func reconcileEntry(
        _ entry: PendingJoinEntry,
        group: SplitGroup,
        trigger: Trigger,
        context providedContext: ModelContext?
    ) async {
        // Pre-check de existencia para el guard anti-pisado del displayName
        // (el ensure no distingue crear de encontrar).
        let memberExisted = currentUserMemberExists(zoneName: entry.zoneName, context: providedContext)

        do {
            let member = try await GroupService.shared.ensureCurrentUserMemberExists(
                in: group,
                reactivateInactive: true,
                context: providedContext
            )

            applyIntentDisplayNameIfNeeded(
                entry: entry, member: member, group: group,
                memberWasCreated: !memberExisted, context: providedContext
            )
            applyGroupCurrencyIfNeeded(entry: entry, group: group)

            if GroupJoinReconcileLogic.shouldClearIntent(memberEnsured: true, enqueueReachedEngine: true) {
                PendingJoinStore.clear(zoneName: entry.zoneName)
            }
            GroupJoinIntentTracker.shared.noteMemberResolved(
                zoneName: entry.zoneName, status: member.memberStatus
            )
            MetricsService.canary(.groupJoinIntentReconciled, detail: "\(trigger.rawValue)|\(member.memberStatus.rawValue)")
            logger.notice("JoinReconcile[\(trigger.rawValue, privacy: .public)]: member ensured for zone \(entry.zoneName, privacy: .public) status=\(member.memberStatus.rawValue, privacy: .public)")
        } catch {
            // Intent NO se limpia → reintento en el próximo trigger.
            logger.error("JoinReconcile[\(trigger.rawValue, privacy: .public)]: ensure failed for \(entry.zoneName, privacy: .public): \(error.localizedDescription, privacy: .public)")
            GroupJoinIntentTracker.shared.noteMemberSaveFailed(zoneName: entry.zoneName)
        }
    }

    /// Aplica el displayName tecleado en el onboarding al member de ESTA zona
    /// (per-zone, no el barrido global de `updateCurrentUserDisplayName`) — solo
    /// si no pisa un rename manual posterior.
    private static func applyIntentDisplayNameIfNeeded(
        entry: PendingJoinEntry,
        member: SplitMember,
        group: SplitGroup,
        memberWasCreated: Bool,
        context providedContext: ModelContext?
    ) {
        guard let name = entry.displayName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty,
              member.displayName != name,
              GroupJoinReconcileLogic.shouldApplyIntentDisplayName(
                  memberWasCreated: memberWasCreated,
                  currentDisplayName: member.displayName,
                  defaultName: L10n.Profile.defaultName
              )
        else { return }
        member.displayName = name
        guard let context = providedContext ?? member.modelContext else { return }
        do {
            try context.save()
        } catch {
            logger.error("JoinReconcile: displayName save failed for \(entry.zoneName, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Re-aplica la moneda del grupo si la pref sigue en el fallback regional
    /// que `performSilentSetup` detectó cuando el grupo aún no había llegado.
    private static func applyGroupCurrencyIfNeeded(entry: PendingJoinEntry, group: SplitGroup) {
        let current = UserDefaults.standard.string(forKey: "defaultCurrencyCode")
        guard GroupJoinReconcileLogic.shouldApplyGroupCurrency(
            currentPreferenceCode: current,
            regionFallbackCode: entry.regionFallbackCurrency,
            groupCode: group.currencyCode
        ) else { return }
        PreferenceSyncService.shared.set(string: group.currencyCode, forKey: "defaultCurrencyCode")
        logger.notice("JoinReconcile: currency re-applied from group for zone \(entry.zoneName, privacy: .public)")
    }

    /// `true` si ya existe un SplitMember del current user para la zona: por el flag `isCurrentUser`, por
    /// `cachedRecordName` (identidad iCloud) o por identidad del canal BACKEND (`userID`/`memberKey == sub`).
    /// Identidad no resuelta → false (el ensure la resuelve y matchea; el guard del displayName queda laxo,
    /// aceptable: member "recién creado" solo relaja el anti-pisado).
    ///
    /// 2.6 — el tercer criterio y la unificación del contexto van juntos, y por el mismo motivo. Este
    /// pre-check alimenta `memberWasCreated`, y un falso `false` hace que `applyIntentDisplayNameIfNeeded`
    /// PISE el displayName de un member que ya existía. En una zona MIGRADA al backend (entry CloudKit,
    /// grupo ya del canal nuevo) el member del usuario tiene `userID` seteado, `cloudKitUserRecordID` vacío
    /// y `isCurrentUser` apagado —`applyMember` NUNCA lo setea— así que los dos criterios viejos fallaban
    /// los dos. El contexto se resuelve como en `backendCurrentUserMember` (inyectado o el del `SplitGroup`
    /// local) porque la rama sin contexto delegaba en `GroupService.currentUserMember(zoneID:)`, que mira
    /// SOLO `isCurrentUser`: dos de los tres triggers de producción (`.foreground` y el `.acceptShare` de
    /// la UI) entran por ahí, y sin unificar el re-cableo no los alcanzaría.
    private static func currentUserMemberExists(zoneName: String, context providedContext: ModelContext?) -> Bool {
        guard let context = providedContext
            ?? GroupService.shared.group(for: zoneName)?.modelContext
        else { return false }
        let recordName = GroupUserIdentityService.shared.cachedRecordName ?? ""
        // Flag OFF ⇒ nil ⇒ el criterio backend no matchea nada y el predicado es el de siempre.
        let currentUserID = CloudSyncFlags.groupsBackendEnabled ? backendUserIDProvider() : nil
        let descriptor = FetchDescriptor<SplitMember>(
            predicate: #Predicate { $0.groupZoneID == zoneName }
        )
        do {
            let members = try context.fetch(descriptor)
            return members.contains {
                $0.isCurrentUser
                    || (!recordName.isEmpty && $0.cloudKitUserRecordID == recordName)
                    || GroupJoinReconcileLogic.backendMemberMatchesCurrentUser(
                        memberUserID: $0.userID, memberKey: $0.memberKey, currentUserID: currentUserID)
            }
        } catch {
            #if DEBUG
            logger.error("JoinReconcile: member existence fetch failed: \(error.localizedDescription, privacy: .public)")
            #endif
            return false
        }
    }
}
