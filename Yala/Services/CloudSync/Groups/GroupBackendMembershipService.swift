//
//  GroupBackendMembershipService.swift
//  Yala
//
//  Materializador de membresía del canal Grupos → backend (incremento G3). @MainActor final class que
//  compone `GroupsMembershipClient` (RPCs) + `ModelContext` (store de Grupos).
//
//  **Este header decía «NADIE lo llama en producción … el cableado a la UI real llega en G4+» y llevaba
//  meses siendo FALSO** — `GroupFormView.swift:293` lo invoca por `GroupCreateRoutingLogic.route(.backend)`,
//  con `groupsBackendCompiledDefault = true` (`CloudSyncFlags.swift:285`) y `GROUPS_BACKEND_ROLLOUT_PERCENT`
//  al 100 % en producción (`gateway/wrangler.toml:133`). La frase costó tiempo de diagnóstico al medir la
//  ventana del `await` de abajo, porque invitaba a archivar el defecto como inalcanzable. Es la misma
//  familia que el docblock de `SplitGroupDeduplicationService` («other devices observe the delete and
//  converge»): cierto cuando se escribió, destructivo después. ⇒ al encender un canal, releer los headers
//  de los servicios que el flip pone en producción, no solo los que se tocan.
//
//  Gate en cada método público: `groupsBackendEnabled && hasSession` — sin canal o sin sesión, el método
//  lanza `sessionExpired` ANTES de tocar la red o el contexto (no-op verificable en tests).
//
//  **UNA EXCEPCIÓN, deliberada y asimétrica (D-R1 paso 2): `forgetUser()`.** Todos los demás métodos son
//  ENTRADAS —crear, unirse, invitar, revocar, aprobar, expulsar, salir, renombrarse, cambiar un rol— y el kill remoto
//  existe justo para cerrarlas. `forgetUser` es un TEARDOWN: lo invoca el borrado de cuenta para
//  anonimizar y transferir lo que el usuario YA subió, y eso sigue existiendo con el canal apagado. Si
//  compartiera el gate compuesto, un kill remoto no retendría datos «hasta que se levante»: haría fallar
//  el paso 1 del borrado y dejaría al usuario sin poder ejercer su derecho de supresión mientras durase.
//  Por eso lleva `ensureEligibleForTeardown()`. NO uniformar los dos gates sin leer esto: «restaurar» el
//  gate único aquí reintroduce la retención de PII en silencio.
//
//  DECISIÓN DE DISEÑO — `createGroup` es SERVER-FIRST: el RPC `create_group` crea el grupo Y su fila owner
//  server-side; SOLO a éxito se materializa el `SplitGroup` + `SplitMember` locales. Garantiza que el grupo
//  existe server-side ANTES de cualquier delta de meta del drain (cierra por diseño el residual de b86dbf1c:
//  la purga del noop `group_not_found` en `applyResults` SE MANTIENE — protege del retry-storm de meta de
//  grupos CloudKit legacy no migrados cuando el flag encienda). El save local va bajo
//  `GroupsSyncClient.outboxSaveAuthor` (echo-suppression: el server YA tiene meta+member vía el RPC → el
//  drain NO re-emite la meta inicial; el próximo pull reconcilia PATCH idempotente).
//
//  ── Y el corolario de ser server-first: la materialización va DESPUÉS del `await`, así que es del PULL ──
//  Server-first significa que entre «el servidor ya tiene el grupo» y «este device lo inserta» hay un punto
//  de suspensión. `createGroup` es `@MainActor` y el ciclo de sync de Grupos corre en el MISMO actor, así que
//  un pull puede aterrizar ahí y ver un grupo que server-side ya existe: `GroupsSyncClient.applyGroupMeta`
//  resuelve por ZONA, la encuentra VACÍA (la fila local todavía no se ha insertado) e inserta una born-remote
//  del mismo `group_id`. Insertar a ciegas al reanudar dejaba una SEGUNDA fila de la misma zona — duplicado
//  de canal HOMOGÉNEO (las dos con `isBackendGroup = true`), que los gates ANY-row toleran pero que el
//  usuario VE (`fetchAllGroups` no lleva predicado) hasta el dedup del siguiente arranque.
//
//  ⇒ **toda materialización local de este service resuelve por la identidad de su entidad DESPUÉS del
//  `await`, nunca antes**: la ZONA para el `SplitGroup`, `(zona, member_key)` para el `SplitMember`. Es el
//  mismo molde que `GroupService.ensureCurrentUserMemberExists`, cuyo fetch de members va detrás de su
//  propio `await` y por eso nunca tuvo este defecto.
//
//  **NO se reserva la fila ANTES del RPC**, que es la otra forma de cerrar la ventana: rompería el
//  invariante «RPC falla ⇒ cero inserts» (pinneado por `createGroup_rpcError_leavesContextUntouched`) y
//  dejaría un grupo FANTASMA —local, `isBackendGroup = true`, inexistente server-side, cuyos gastos el push
//  rechazaría— si el RPC es rechazado o el proceso muere entre el insert y la respuesta. Un fantasma no se
//  recupera solo; un duplicado sí lo colapsa el dedup. Se elige el fallo reversible.
//

import Foundation
import OSLog
import SwiftData

@MainActor
final class GroupBackendMembershipService {

    private let client: GroupsMembershipClient
    private let sessionCheck: @MainActor () -> Bool
    /// El `sub` de la sesión viva, para apuntar el intento de creación (card 5d22). Inyectable en tests.
    private let currentUserID: @MainActor () -> String?
    private let logger = Logger(subsystem: "com.yala.app", category: "GroupsMembership")

    init(
        client: GroupsMembershipClient,
        sessionCheck: @escaping @MainActor () -> Bool = { CloudAuthService.shared.hasSession },
        currentUserID: @escaping @MainActor () -> String? = { CloudAuthService.shared.currentUserID }
    ) {
        self.client = client
        self.sessionCheck = sessionCheck
        self.currentUserID = currentUserID
    }

    /// Gate compartido de las ENTRADAS: sin canal O sin sesión → `sessionExpired` sin request ni
    /// mutación. Lee el getter COMPUESTO a propósito — es lo que el kill-switch remoto debe cortar.
    private func ensureEligible() throws {
        guard CloudSyncFlags.groupsBackendEnabled, sessionCheck() else {
            throw GroupsRPCError.sessionExpired
        }
    }

    /// Gate del TEARDOWN (`forgetUser`, ver la excepción del header): capacidad COMPILADA + sesión.
    /// El `sessionCheck()` NO es opcional aquí — sin él se perdería el invariante «ni red ni contexto
    /// antes del gate» y la llamada entraría a la red para morir en el guard del `tokenProvider`.
    private func ensureEligibleForTeardown() throws {
        guard CloudSyncFlags.groupsBackendCompiledCapability, sessionCheck() else {
            throw GroupsRPCError.sessionExpired
        }
    }

    // MARK: - create_group (SERVER-FIRST)

    /// Crea el grupo server-side vía RPC y, SOLO a éxito, materializa el `SplitGroup` (isOwner) + su
    /// `SplitMember` owner localmente. RPC falla → throw SIN tocar el contexto (cero inserts). El save va bajo
    /// `outboxSaveAuthor` (el server ya tiene el grupo+owner; el drain no debe re-emitir la meta inicial).
    ///
    /// La materialización es IDEMPOTENTE por identidad y se resuelve tras el `await` del RPC: si un pull
    /// aterrizó en esa ventana y ya materializó la zona (y/o el member owner), se ADOPTAN esas filas en vez
    /// de insertar gemelas. Ver el bloque del header sobre la ventana del `await`.
    func createGroup(
        name: String,
        iconName: String = "person.2.fill",
        colorHex: String = "#8B5CF6",
        currencyCode: String,
        displayName: String,
        defaultSplitType: String = "equal",
        simplifyDebts: Bool = false,
        showDebtsInSingleCurrency: Bool = false,
        membersCanInvite: Bool = false,
        context: ModelContext
    ) async throws -> SplitGroup {
        try ensureEligible()

        // Grupo local CONSTRUIDO pero NO insertado: su `init` genera `cloudKitZoneID` ("SplitGroup-{uuid}")
        // = la identidad server-side (`p_group_id`).
        let group = SplitGroup(
            name: name,
            iconName: iconName,
            colorHex: colorHex,
            currencyCode: currencyCode,
            simplifyDebts: simplifyDebts,
            isOwner: true,
            showDebtsInSingleCurrency: showDebtsInSingleCurrency,
            defaultSplitType: defaultSplitType,
            membersCanInvite: membersCanInvite
        )
        // C1 write-site (1): grupo del canal BACKEND → particiona enqueue/drain/routing (C2-C5).
        group.isBackendGroup = true

        // Card y1ru · un reintento tras una respuesta perdida reusa la zona del intento pendiente con el mismo nombre
        // (`PendingGroupCreationStore.reusableZone`): acuñar otra creaba un SEGUNDO grupo si el primer toque ya se había
        // guardado. La identidad local (`id`) no cambia: en un grupo del backend la zona no se deriva de ella.
        let creatorID = currentUserID()
        let reusedZone = creatorID.flatMap { PendingGroupCreationStore.reusableZone(userID: $0, name: name) }
        if let reusedZone { group.cloudKitZoneID = reusedZone }
        let zoneID = group.cloudKitZoneID

        // Card 5d22 · el intento se apunta ANTES del RPC: si el servidor lo guarda y la respuesta se pierde, la zona que
        // baje después la adopta el pull como dueño (`adoptPendingCreations`). Sin `sub` no se apunta: no habría con qué
        // atarlo a esta persona.
        if let creatorID { PendingGroupCreationStore.record(zoneID: zoneID, userID: creatorID, name: name) }

        // RPC PRIMERO. Un throw aquí NO ha tocado el contexto todavía.
        let result: CreateGroupResult
        do {
            result = try await client.createGroup(
                groupID: zoneID,
                name: name,
                currencyCode: currencyCode,
                iconName: iconName,
                colorHex: colorHex,
                displayName: displayName,
                defaultSplitType: defaultSplitType,
                simplifyDebts: simplifyDebts,
                showDebtsInSingleCurrency: showDebtsInSingleCurrency,
                membersCanInvite: membersCanInvite
            )
        } catch GroupsRPCError.groupExists where reusedZone != nil {
            // Card y1ru · la zona reusada ya existe en el servidor: es el grupo del toque anterior, que se guardó y perdió
            // la respuesta. Es el éxito: el `member_key` del dueño es el `sub` (el servidor lo fuerza), y la zona solo
            // se reusa con la misma sesión que la apuntó. Una zona acuñada ahora no puede existir: ahí sigue siendo error.
            result = CreateGroupResult(groupID: zoneID, memberKey: creatorID ?? "")
        } catch {
            if Self.createMayHaveCommitted(error) {
                // Ambiguo: el servidor pudo guardarlo. El intento se queda, y si un pull ya trajo la zona durante el
                // `await`, se adopta ahora mismo (el pull no la volverá a traer).
                Self.adoptPendingCreations(context: context, currentUserID: creatorID)
            } else if reusedZone == nil {
                PendingGroupCreationStore.remove(zoneID: zoneID)
            }
            // Card y1ru: con una zona REUSADA, un rechazo claro de ESTE toque (sesión caducada, canal apagado…) no dice
            // nada del toque anterior, que pudo guardarse: el apunte se queda para que el pull lo adopte (review
            // adversarial del 2026-10-28). Sin él, el grupo guardado bajaba sin dueño y el siguiente «Crear» hacía otro.
            throw error
        }
        // A partir de aquí el pull PUDO correr (ver el header). Todo lo que sigue resuelve por identidad
        // antes de insertar, y va entero dentro del mismo `saveUnderOutboxAuthor`.
        let created = try saveUnderOutboxAuthor(context) {
            // GRUPO — identidad = la ZONA. Con filas ya presentes (born-remote del pull) se adoptan TODAS,
            // criterio ANY-row de la familia; la que se devuelve es la CANÓNICA (más antigua por `createdAt`,
            // el mismo criterio de `GroupService.group(for:)` y de `GroupsSyncClient.fetchSplitGroupRows`, o
            // el deep-link aterrizaría en una fila distinta de la que muestra la UI).
            // Card «Crear grupo inserta antes de leer» (lote 4 de 2.3): las DOS lecturas van ANTES del primer insert, como en
            // `createPersonGroup`. Con el insert del grupo delante de la lectura del dueño, una lectura que lanza dejaba el grupo
            // insertado y sin guardar en el contexto COMPARTIDO, y el siguiente `save()` de cualquier pantalla lo subía con el
            // autor normal: el drain lo capturaba como una edición local (medio alta sucia).
            let zoneRows = try Self.groupRows(zoneID: zoneID, context: context)
            let memberRows = try Self.memberRows(
                zoneID: zoneID, memberKey: result.memberKey, context: context)
            if zoneRows.isEmpty {
                context.insert(group)
            }
            let groupRows = zoneRows.isEmpty ? [group] : zoneRows
            for row in groupRows {
                // Lo que el pull NO escribe y por eso hay que escribir aquí: `applyGroupMeta` deja `isOwner`
                // intacto A PROPÓSITO (es por fila, default `false`) ⇒ adoptar sin ponerlo dejaba al creador
                // sin poder invitar, renombrar ni transferir su propio grupo. `isBackendGroup` ya viene `true`
                // del born-remote; se reafirma porque la rama de inserción también pasa por aquí.
                row.isOwner = true
                row.isBackendGroup = true
                // La rama born-remote de `applyGroupMeta` arma la ventana de supresión de notificaciones de
                // membresía («los miembros preexistentes de esta zona vienen detrás»). Para el creador eso es
                // FALSO —es el único miembro— y el camino sin carrera deja el campo `nil`. Limpiarlo es lo
                // que hace que el resultado no dependa de quién ganó la carrera; de paso desbloquea el
                // `zoneIsSettled` de `OrphanedBridgedTxSweeper`, que exige `nil` como evidencia de zona
                // asentada. La meta del wire (nombre, icono, divisa…) NO se pisa: su autoridad es el
                // servidor y el pull acaba de escribir exactamente lo que este RPC le mandó.
                row.initialMemberImportStartedAt = nil
            }

            // OWNER MEMBER — identidad = (zona, `member_key`), la misma que usa el apply del pull
            // (`GroupsSyncClient.fetchSplitMember`). El born-remote deriva su `id` del MISMO
            // `deterministicMemberID`, así que adoptarlo conserva la identidad local; reescribir el `id` de
            // una fila existente rompería las referencias que ya cuelguen de ella. (Leído arriba, antes del primer insert.)
            if memberRows.isEmpty {
                // Identidad del namespace BACKEND; `memberKey`/`userID` = el `member_key` del server (= sub);
                // `cloudKitUserRecordID` se queda "" (separación de canales — el sub jamás contamina CloudKit).
                let owner = SplitMember(
                    groupZoneID: zoneID,
                    displayName: displayName,
                    cloudKitUserRecordID: "",
                    role: "admin",
                    status: .active,
                    isGroupOwner: true,
                    isCurrentUser: true
                )
                owner.id = GroupBackendIdentityLogic.deterministicMemberID(
                    groupID: zoneID, memberKey: result.memberKey)
                owner.memberKey = result.memberKey
                owner.userID = result.memberKey
                context.insert(owner)
            } else {
                // `isCurrentUser`/`isGroupOwner` son DEVICE-LOCAL: `applyMember` no los escribe nunca (el
                // wire no los lleva), así que una fila born-remote adoptada sin esto deja al creador sin su
                // propio balance y fuera de `eligibleGroupsForExpense`. `displayName`, `role`, `status` y
                // `userID` sí los manda el servidor y son suyos: no se pisan.
                for row in memberRows {
                    row.isCurrentUser = true
                    row.isGroupOwner = true
                }
            }
            // La CANÓNICA de la zona, o la recién insertada si la zona no existía.
            return zoneRows.first ?? group
        }
        // Card 5d22: el intento se retira solo con la materialización ya EN DISCO. Si el guardado lanza, el servidor tiene
        // el grupo y lo local no: el intento se queda para que el pull lo adopte (review adversarial del lote 12.1).
        PendingGroupCreationStore.remove(zoneID: zoneID)
        return created
    }

    // MARK: - create_person_group (Compartido lote 3, SERVER-FIRST)

    /// Crea una PERSONA: un grupo de dos (`isPerson`) con su sitio reservado, el miembro sin cuenta con el nombre que le
    /// pone quien la crea (g38_01). Mismo molde que `createGroup`: el RPC primero, y SOLO a éxito se materializan el
    /// grupo, el miembro propio y el sitio, resolviendo por identidad DESPUÉS del `await` (un pull pudo traerlos ya).
    /// El sitio no se puede añadir de otra forma: `group_members` es solo de bajada para la app (manifest `pull_only`).
    ///
    /// - Returns: la persona y el `id` local del sitio reservado (el miembro con quien se reparte el gasto).
    func createPersonGroup(
        personName: String,
        currencyCode: String,
        displayName: String,
        colorHex: String,
        context: ModelContext
    ) async throws -> (group: SplitGroup, personMemberID: UUID) {
        try ensureEligible()

        let group = SplitGroup(
            name: personName,
            iconName: "person.fill",
            colorHex: colorHex,
            currencyCode: currencyCode,
            simplifyDebts: false,
            isOwner: true,
            showDebtsInSingleCurrency: false,
            defaultSplitType: "equal",
            membersCanInvite: false
        )
        group.isBackendGroup = true
        group.isPerson = true
        let zoneID = group.cloudKitZoneID
        let personKey = UUID().uuidString.lowercased()

        // Card 5d22 · el intento se apunta antes del RPC: si el servidor la guarda y la respuesta se pierde, el pull la
        // adopta como dueño. Sin reusar zona (a diferencia de `createGroup`): el sitio reservado lleva una clave nueva
        // en cada intento, y reusar la zona dejaría al teléfono sin saber cuál es.
        let creatorID = currentUserID()
        if let creatorID { PendingGroupCreationStore.record(zoneID: zoneID, userID: creatorID, name: personName) }

        let result: CreateGroupResult
        do {
            result = try await client.createPersonGroup(
                groupID: zoneID,
                name: personName,
                currencyCode: currencyCode,
                iconName: group.iconName,
                colorHex: colorHex,
                displayName: displayName,
                personMemberKey: personKey
            )
        } catch {
            if Self.createMayHaveCommitted(error) {
                Self.adoptPendingCreations(context: context, currentUserID: creatorID)
            } else {
                PendingGroupCreationStore.remove(zoneID: zoneID)
            }
            throw error
        }

        let personMemberID = GroupBackendIdentityLogic.deterministicMemberID(groupID: zoneID, memberKey: personKey)
        let created = try saveUnderOutboxAuthor(context) {
            // Las tres lecturas ANTES del primer insert (regla «leer antes de escribir» del drain): si una lanza, el
            // contexto compartido no se queda con medio alta sucia que otro `save()` subiría con otro autor.
            let zoneRows = try Self.groupRows(zoneID: zoneID, context: context)
            let ownerRows = try Self.memberRows(zoneID: zoneID, memberKey: result.memberKey, context: context)
            let seatRows = try Self.memberRows(zoneID: zoneID, memberKey: personKey, context: context)

            if zoneRows.isEmpty { context.insert(group) }
            let groupRows = zoneRows.isEmpty ? [group] : zoneRows
            for row in groupRows {
                row.isOwner = true
                row.isBackendGroup = true
                row.isPerson = true
                row.initialMemberImportStartedAt = nil
            }

            if ownerRows.isEmpty {
                let owner = SplitMember(
                    groupZoneID: zoneID,
                    displayName: displayName,
                    cloudKitUserRecordID: "",
                    role: "admin",
                    status: .active,
                    isGroupOwner: true,
                    isCurrentUser: true
                )
                owner.id = GroupBackendIdentityLogic.deterministicMemberID(groupID: zoneID, memberKey: result.memberKey)
                owner.memberKey = result.memberKey
                owner.userID = result.memberKey
                context.insert(owner)
            } else {
                for row in ownerRows {
                    row.isCurrentUser = true
                    row.isGroupOwner = true
                }
            }

            // El sitio reservado: sin cuenta (`userID` nil) hasta que la persona abra el enlace y lo ocupe.
            if seatRows.isEmpty {
                let seat = SplitMember(
                    groupZoneID: zoneID,
                    displayName: personName,
                    cloudKitUserRecordID: "",
                    role: "member",
                    status: .active,
                    isGroupOwner: false,
                    isCurrentUser: false
                )
                seat.id = personMemberID
                seat.memberKey = personKey
                context.insert(seat)
            }
            return zoneRows.first ?? group
        }
        PendingGroupCreationStore.remove(zoneID: zoneID)
        return (created, personMemberID)
    }

    // MARK: - Card 5d22 · la creación que se guardó sin respuesta

    /// ¿Puede el servidor haber guardado el grupo aunque el RPC haya fallado? Solo con los errores que no dicen nada de
    /// lo que pasó allí: el pasajero (sin red, 5xx, el token que no se renueva) y la respuesta que no se lee (un 200
    /// cuyo cuerpo no decodifica: guardado seguro). Un rechazo con código (`yala_*`), la sesión caducada o el canal
    /// apagado dicen que no se guardó.
    nonisolated static func createMayHaveCommitted(_ error: Error) -> Bool {
        guard let rpc = error as? GroupsRPCError else { return false }
        switch rpc {
        case .transient, .decoding: return true
        default: return false
        }
    }

    /// Adopta como dueño los grupos que esta persona creó y cuya respuesta se perdió: si ya hay filas de la zona
    /// apuntada, con la MISMA sesión, escribe lo que el éxito de `createGroup` escribe y el pull no trae (`isOwner`,
    /// el miembro propio como `isCurrentUser`/`isGroupOwner`) y retira el intento cuando ya está todo. La llaman el
    /// final de cada página del pull (`GroupsSyncClient.applyPulledPage`) y el `catch` ambiguo de `createGroup`.
    ///
    /// Sin filas de la zona no hace nada: el servidor pudo no guardarlo, y el intento caduca solo. Con el grupo y sin
    /// el miembro propio (llega en otra página) marca el grupo y espera al miembro. Con otra sesión no toca nada: el
    /// grupo es de quien lo creó, no de quien esté ahora en el teléfono.
    static func adoptPendingCreations(context: ModelContext, currentUserID: String?) {
        guard let currentUserID else { return }
        let mine = PendingGroupCreationStore.pending().filter { $0.userID == currentUserID }
        guard !mine.isEmpty else { return }
        var settled: [String] = []
        var changed = false
        let previous = context.author
        context.author = GroupsSyncClient.outboxSaveAuthor
        defer { context.author = previous }
        do {
            for entry in mine {
                let groupRows = try groupRows(zoneID: entry.zoneID, context: context)
                guard !groupRows.isEmpty else { continue }
                // Solo lo que cambia: esto corre al final de CADA página del pull, y un save por página sin nada que
                // guardar sería una transacción de History para nada.
                for row in groupRows
                where !row.isOwner || !row.isBackendGroup || row.initialMemberImportStartedAt != nil {
                    row.isOwner = true
                    row.isBackendGroup = true
                    row.initialMemberImportStartedAt = nil
                    changed = true
                }
                let memberRows = try memberRows(zoneID: entry.zoneID, memberKey: entry.userID, context: context)
                for row in memberRows where !row.isCurrentUser || !row.isGroupOwner {
                    row.isCurrentUser = true
                    row.isGroupOwner = true
                    changed = true
                }
                if !memberRows.isEmpty { settled.append(entry.zoneID) }
            }
            if changed { try context.save() }
        } catch {
            // El intento se queda y la página siguiente lo vuelve a intentar. Sin `rollback()`: el contexto es el
            // compartido, y deshacer se llevaría ediciones de la persona que no son de aquí.
            #if DEBUG
            print("GroupBackendMembershipService: adoptPendingCreations falló: \(error)")
            #endif
            return
        }
        settled.forEach { PendingGroupCreationStore.remove(zoneID: $0) }
    }

    // MARK: - Resolución por identidad (post-`await`)

    /// Seam SOLO de tests: la lectura del miembro por (zona, `member_key`) lanza, como un store que no se deja leer. Lanza un
    /// `CocoaError` y no un error propio, para que el test pase solo si el `catch` real lo recorre. ESTÁTICO: resetéalo en
    /// `defer` (las suites de este service van `.serialized`). Molde `GroupMerkleProjection._testThrowOnLeafFetchOf`.
    static var _testThrowOnMemberFetch = false

    /// TODAS las filas de la zona, `createdAt` ASC. SIN truncar a una: existen `SplitGroup` distintos con el
    /// mismo `cloudKitZoneID` (`SplitGroupDeduplicationService`) y elegir una arbitraria es justo el molde
    /// que esta familia de fixes retiró. Gemelo de `GroupsSyncClient.fetchSplitGroupRows`.
    private static func groupRows(zoneID: String, context: ModelContext) throws -> [SplitGroup] {
        try context.fetch(FetchDescriptor<SplitGroup>(
            predicate: #Predicate { $0.cloudKitZoneID == zoneID },
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]))
    }

    /// Filas del member por (zona, `member_key`). Igualdad exacta sobre el opcional — patrón seguro de la
    /// regla `#Predicate` (nada de coalesce ni `localizedStandardContains` sobre opcionales). SIN el
    /// fallback legacy por `cloudKitUserRecordID` que hace el apply del pull: el creador de un grupo NUEVO
    /// no puede tener filas CloudKit preexistentes en una zona que acaba de nacer.
    private static func memberRows(
        zoneID: String, memberKey: String, context: ModelContext
    ) throws -> [SplitMember] {
        if _testThrowOnMemberFetch { throw CocoaError(.fileReadCorruptFile) }
        return try context.fetch(FetchDescriptor<SplitMember>(
            predicate: #Predicate { $0.groupZoneID == zoneID && $0.memberKey == memberKey }))
    }

    // MARK: - RPC passthrough (no materializan localmente — el pull reconcilia)

    /// RPC only: el pull trae grupo + members (join síncrono server-side); NO materializa nada local.
    func join(token: String, displayName: String, legacyMemberKey: String?) async throws -> JoinGroupResult {
        try ensureEligible()
        return try await client.joinGroup(
            token: token, displayName: displayName, legacyMemberKey: legacyMemberKey)
    }

    func approve(groupID: String, memberKey: String) async throws -> MemberActionResult {
        try ensureEligible()
        return try await client.approveMember(groupID: groupID, memberKey: memberKey)
    }

    func remove(groupID: String, memberKey: String) async throws -> MemberActionResult {
        try ensureEligible()
        return try await client.removeMember(groupID: groupID, memberKey: memberKey)
    }

    /// `reject_member` (g23): rechazar una solicitud sin poder expulsar a quien otro admin ya aprobó. ENTRADA: gate
    /// compuesto, la corta el kill, como `remove`. Quien escribe `.rejected` en local es `GroupService.rejectMember`.
    func reject(groupID: String, memberKey: String) async throws -> MemberActionResult {
        try ensureEligible()
        return try await client.rejectMember(groupID: groupID, memberKey: memberKey)
    }

    /// L19-3: RPC only (`set_member_role`, g22_01). Es una ENTRADA más: gate compuesto, la corta el kill. Quien
    /// escribe el rol en local tras el éxito es `GroupService.changeRole`, no este service.
    func setRole(groupID: String, memberKey: String, role: String) async throws -> SetMemberRoleResult {
        try ensureEligible()
        return try await client.setMemberRole(groupID: groupID, memberKey: memberKey, role: role)
    }

    func leave(groupID: String) async throws -> MemberActionResult {
        try ensureEligible()
        return try await client.leaveGroup(groupID: groupID)
    }

    func createInvite(groupID: String, ttlSeconds: Int, maxUses: Int?) async throws -> String {
        try ensureEligible()
        return try await client.createInvite(groupID: groupID, ttlSeconds: ttlSeconds, maxUses: maxUses)
    }

    func revokeInvite(token: String) async throws {
        try ensureEligible()
        try await client.revokeInvite(token: token)
    }

    func listInvites(groupID: String) async throws -> [EnlaceDeGrupo] {
        try ensureEligible()
        return try await client.listInvites(groupID: groupID)
    }

    func updateDisplayName(groupID: String, displayName: String) async throws -> UpdateDisplayNameResult {
        try ensureEligible()
        return try await client.updateMemberDisplayName(groupID: groupID, displayName: displayName)
    }

    /// TEARDOWN del borrado de cuenta (GDPR): anonimiza al caller en los grupos donde es miembro y
    /// transfiere o tombstonea los que posee. Gate por capacidad COMPILADA — es el único método de este
    /// service que NO se apaga con el kill remoto, y el header explica por qué.
    func forgetUser() async throws -> ForgetResult {
        try ensureEligibleForTeardown()
        return try await client.forgetUser()
    }

    /// D10: RPC only (transfiere el ownership al co-member elegible más antiguo). El pull reconcilia el nuevo
    /// owner/role local; el caller (orquestador batch) sale del grupo justo después.
    func transferOwnership(groupID: String) async throws -> TransferOwnershipResult {
        try ensureEligible()
        return try await client.transferOwnership(groupID: groupID)
    }

    // MARK: - Save helper

    /// Ejecuta `body` y hace `context.save()` bajo `GroupsSyncClient.outboxSaveAuthor`, restaurando el autor
    /// previo (echo-suppression: el drain descarta las transacciones con este autor).
    private func saveUnderOutboxAuthor<T>(_ context: ModelContext, _ body: () throws -> T) throws -> T {
        let previous = context.author
        context.author = GroupsSyncClient.outboxSaveAuthor
        defer { context.author = previous }
        let value = try body()
        try context.save()
        return value
    }
}
