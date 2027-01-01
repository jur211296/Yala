//
//  BankEmailDraftService.swift
//  Yala
//
//  Trae a la Bandeja los movimientos que el gateway leyó de los avisos del banco reenviados (2.3). El gateway no escribe
//  en los datos de la nube de nadie: guarda lo leído en una cola de la cuenta, y la app lo convierte aquí en borradores
//  locales —que sincronizan como cualquier otro— y le confirma al gateway cuáles ya tiene (`ack`), que los borra.
//
//  Orden: crear → guardar → apuntar los ids → `ack`. Si el `ack` no llega, la próxima vuelta los vuelve a traer y los ids
//  apuntados impiden duplicarlos (y se vuelven a confirmar).
//
//  Corre al volver a primer plano, solo si: la persona preparó su dirección (`BankEmailSetupStore`), tiene sesiones de
//  Yala web abiertas (la web apunta por esta misma cola, lote 1) o han pasado 2 minutos desde la última pregunta (la IA
//  de la persona también apunta aquí, con `source: "ai"`, y la app no sabe si hay una conectada: `AIConnectorDraftLogic`);
//  los datos viven en la nube con sesión, no hay un borrado de cierre armado y el import está asentado (el gate de
//  `ApplePayDraftService`). Si lo único que faltaba era el import, se reintenta cuando se asienta
//  (`syncIfDeferredByImport`, desde el borde final del cambio remoto de `AppBootstrapper`).
//

import Foundation
import SwiftData

@MainActor
enum BankEmailDraftService {

    static func makeClient() -> BankEmailClient {
        BankEmailClient(attestProvider: AttestSessionProvider.live)
    }

    /// ¿Toca preguntar al gateway? Pura, para los tests. `webConnected`: hay sesiones de Yala web (`ConnectedBrowsersPresence`).
    /// `aiPollDue`: pasaron 2 minutos desde la última pregunta, por si la IA de la persona dejó algo (`AIConnectorDraftLogic`).
    nonisolated static func shouldSync(isSetUp: Bool, webConnected: Bool = false, aiPollDue: Bool = false, storageIsCloud: Bool, hasSession: Bool, wipeArmed: Bool, importQuiescent: Bool) -> Bool {
        (isSetUp || webConnected || aiPollDue) && storageIsCloud && hasSession && !wipeArmed && importQuiescent
    }

    private static var inFlight = false
    /// La última vez que se preguntó a la cola (cualquier pregunta trae también lo de la IA). En memoria: un arranque en
    /// frío pregunta una vez.
    private static var lastQueuePoll: Date?
    /// La última vuelta no preguntó solo porque el import seguía activo: al asentarse se reintenta.
    private static var deferredByImport = false

    /// Trae, crea y confirma. Devuelve cuántos borradores creó (0 si no tocaba o falló: se reintenta en la próxima vuelta).
    @discardableResult
    static func syncIfNeeded(context: ModelContext, webConnected: Bool = ConnectedBrowsersPresence.cachedHasSessions(), now: Date = .now) async -> Int {
        let isSetUp = BankEmailSetupStore.isSetUp()
        let aiPollDue = AIConnectorDraftLogic.isPollDue(lastPoll: lastQueuePoll, now: now)
        let storageIsCloud = CloudSyncFlags.storageMode == .cloud
        let hasSession = CloudAuthService.shared.hasSession
        let wipeArmed = StorageModePersistence.isSignOutWipeArmed()
        let importQuiescent = iCloudSyncService.shared.isImportQuiescent
        guard shouldSync(
            isSetUp: isSetUp,
            webConnected: webConnected,
            aiPollDue: aiPollDue,
            storageIsCloud: storageIsCloud,
            hasSession: hasSession,
            wipeArmed: wipeArmed,
            importQuiescent: importQuiescent
        ), !inFlight else {
            if !importQuiescent {
                deferredByImport = shouldSync(
                    isSetUp: isSetUp, webConnected: webConnected, aiPollDue: aiPollDue, storageIsCloud: storageIsCloud,
                    hasSession: hasSession, wipeArmed: wipeArmed, importQuiescent: true)
            }
            return 0
        }
        deferredByImport = false
        lastQueuePoll = now
        inFlight = true
        defer { inFlight = false }

        let client = makeClient()
        // La lista de nombres para que la lectura del correo proponga categoría y cuenta (2.3): solo con el reenvío
        // preparado, y solo si cambió o pasaron 7 días.
        if isSetUp { await AvisoBancoContextoSubida.subirSiToca(context: context, client: client) }
        let drafts: [BankEmailDraftDTO]
        do {
            drafts = try await client.drafts()
        } catch {
            #if DEBUG
            print("BankEmailDraftService: Error: \(error)")
            #endif
            return 0
        }
        guard !drafts.isEmpty else { return 0 }

        let fresh = drafts.filter { !BankEmailCreatedIDsStore.contains($0.id) }
        let created = materialize(fresh, context: context)
        guard created != nil else { return 0 }
        BankEmailCreatedIDsStore.add(fresh.map(\.id))

        do {
            try await client.ack(ids: drafts.map(\.id))
        } catch {
            #if DEBUG
            print("BankEmailDraftService: Error: \(error)")
            #endif
        }
        return created ?? 0
    }

    /// El push del aviso del banco (2.3) despertó a la app: trae ya lo de la cola, sin esperar a los 2 minutos del sondeo
    /// de la IA. Las demás puertas de `shouldSync` siguen mandando (datos en la nube, sesión, sin borrado armado, import
    /// asentado). Devuelve cuántos creó.
    @discardableResult
    static func syncFromPush(context: ModelContext) async -> Int {
        lastQueuePoll = nil
        return await syncIfNeeded(context: context)
    }

    /// Lo que no entró al volver a primer plano porque el import seguía activo, ahora que se asentó. No hace nada si la
    /// última vuelta no se saltó por eso.
    @discardableResult
    static func syncIfDeferredByImport(context: ModelContext) async -> Int {
        guard deferredByImport else { return 0 }
        return await syncIfNeeded(context: context)
    }

    /// Crea los borradores y guarda. `nil` si el guardado falló (se deshacen solo los de aquí y no se confirma nada).
    /// `defaults`: dónde se apuntan el localizador del aviso y la marca «Sugerido» (los tests pasan uno aislado).
    static func materialize(_ dtos: [BankEmailDraftDTO], context: ModelContext, defaults: UserDefaults = .standard) -> Int? {
        guard !dtos.isEmpty else { return 0 }
        let accounts = DraftBuilder.fetchActiveAccounts(context: context)
        var inserted: [InboxDraft] = []
        var arrivals: [InboxArrivalJoin.Arrival] = []
        // Capa de IA liviana (2.3.1): los del correo, para juntarlos con un planificado cercano tras guardar.
        var bandeja: [BandejaIAServicio.Pendiente] = []
        // Devoluciones que pidió la persona a su IA (YAL-932): el gasto se apunta tras guardar.
        var refunds: [(draft: InboxDraft, expense: TransactionItem)] = []

        // Lo que apuntó la IA tiene su propio paso (cuenta y subcategoría por id o por nombre, y el freno contra el
        // duplicado de otro aparato). Si sus lecturas fallan, no se crea nada de la vuelta y no se confirma nada.
        let aiDTOs = dtos.filter { AIConnectorDraftLogic.isAI(source: $0.source) }
        if !aiDTOs.isEmpty {
            guard let aiDrafts = aiConnectorDrafts(aiDTOs, accounts: accounts, context: context) else { return nil }
            aiDrafts.forEach { context.insert($0.draft) }
            inserted.append(contentsOf: aiDrafts.map(\.draft))
            arrivals.append(contentsOf: aiDrafts.map { InboxArrivalJoin.Arrival(draft: $0.draft, currencyCode: $0.draft.cachedCurrencyCode) })
            refunds = aiDrafts.compactMap { item in item.refundedExpense.map { (item.draft, $0) } }
        }

        for dto in dtos where !AIConnectorDraftLogic.isAI(source: dto.source) {
            let fields = BankEmailDraftLogic.fields(from: dto)
            // Lo apuntado en Yala web trae la cuenta y la subcategoría elegidas (lote 1, `WebDraftLogic`).
            let fromWeb = WebDraftLogic.isWeb(source: dto.source)
            let chosenAccount = fromWeb ? WebDraftLogic.account(ref: dto.accountRef, in: accounts, id: \.shortcutID) : nil
            // El correo del banco (2.3): la escalera, la clase del aviso y lo que propuso la IA de la lectura (para todos desde el 29-nov-2026).
            let emailChoice = fromWeb ? nil : emailAccount(for: dto, fields: fields, accounts: accounts)
            let account = chosenAccount
                ?? emailChoice?.account
                ?? (emailChoice?.blocksFallback == true ? nil : DraftBuilder.findAccount(
                    paymentMention: fields.accountMention, last4: dto.accountLast4, dictatedCurrency: fields.currencyCode,
                    in: accounts))
                ?? (emailChoice?.blocksFallback == true ? nil : fields.currencyCode.flatMap { DraftBuilder.findAccount(byCurrency: $0, in: accounts) })

            var subcategory: Subcategory?
            var subcategoryConfidence: Double?
            if fromWeb, let wanted = WebDraftLogic.uuid(dto.subcategoryRef) {
                do {
                    subcategory = try EntityApplyMap.findSubcategory(byShortcutID: wanted, context: context)
                } catch {
                    #if DEBUG
                    print("BankEmailDraftService: Error: \(error)")
                    #endif
                }
                if let chosen = subcategory,
                   !WebDraftLogic.acceptsSubcategory(isVisible: chosen.isVisible, isIncomeCategory: chosen.category?.isIncome, amount: fields.amount) {
                    subcategory = nil
                }
                if subcategory != nil { subcategoryConfidence = 1.0 }
            }
            if subcategory == nil, !fields.note.isEmpty {
                let memory = MerchantMemoryService(modelContext: context)
                var suggestion = memory.suggest(for: fields.note, isExpense: fields.amount < 0)
                // Con el nombre limpio (2.3.1), lo aprendido antes con el comercio tal como venía sigue valiendo.
                if case .none = suggestion, !fields.rawMerchant.isEmpty, fields.rawMerchant != fields.note {
                    suggestion = memory.suggest(for: fields.rawMerchant, isExpense: fields.amount < 0)
                }
                switch suggestion {
                case .autoAssign(let sub):
                    subcategory = sub
                    subcategoryConfidence = 0.95
                case .suggest(let sub):
                    subcategory = sub
                    subcategoryConfidence = 0.8
                case .none:
                    break
                }
            }
            // La IA de la lectura solo si el historial del comercio no dio nada (2.3; llega para todos, sin cupo, desde el 29-nov-2026).
            var subcategoryFromAI = false
            if !fromWeb, AvisoBancoIALogica.usaCategoriaDeIA(
                historialDio: subcategory != nil, iaCategoria: dto.suggestedSubcategory,
                iaConfianza: dto.suggestedSubcategoryConfidence ?? 0),
               let hint = dto.suggestedSubcategory,
               let match = DraftBuilder.matchSubcategoryByHint(hint: hint, isExpense: fields.amount < 0, context: context) {
                subcategory = match
                subcategoryConfidence = dto.suggestedSubcategoryConfidence
                subcategoryFromAI = true
            }

            let draft = InboxDraft(
                note: fields.note,
                amount: fields.amount,
                date: fields.date,
                account: account,
                subcategory: subcategory,
                sourceType: fromWeb ? .yalaWeb : .emailAlert,
                rawText: fromWeb ? WebDraftLogic.evidence : fields.evidence,
                evidence: fromWeb ? WebDraftLogic.evidence : fields.evidence,
                confidenceAmount: 0.9,
                confidenceDate: 0.9,
                confidenceMerchant: fields.note.isEmpty ? nil : (fromWeb ? 1.0 : 0.9),
                confidenceSubcategory: subcategoryConfidence,
                needsUserInput: DraftBuilder.computeNeedsUserInput(
                    hasAmount: true, hasAccount: account != nil, hasSubcategory: subcategory != nil)
            )
            // Sin cuenta, la Bandeja enseña el importe en la divisa del aviso (un aviso en dólares no sale en soles).
            draft.cachedCurrencyCode = account?.currencyCode ?? fields.currencyCode
            context.insert(draft)
            inserted.append(draft)
            arrivals.append(InboxArrivalJoin.Arrival(draft: draft, currencyCode: fields.currencyCode, last4: dto.accountLast4))
            if !fromWeb, !fields.rawMerchant.isEmpty {
                bandeja.append(BandejaIAServicio.Pendiente(
                    draft: draft, via: .correoBanco, comercio: fields.rawMerchant, divisa: fields.currencyCode,
                    medioDePago: fields.accountMention))
            }
            if !fromWeb {
                // El id del correo es la identidad del borrador en la nube: el otro teléfono de la cuenta lo reconoce por
                // él y limpia su aviso al resolverlo allí (`CorreoCompartido`, robustez de avisos y correo, 29-nov-2026).
                if let identidad = CorreoCompartido.identidad(mailDraftID: dto.id) { draft.syncID = identidad }
                // La notificación de este aviso abre ESTE borrador (`AvisoBancoPush.Localizador`), y lo que propuso la
                // IA lleva su marca en la Bandeja mientras siga puesto (`AvisoBancoSugeridos`).
                AvisoBancoPush.Localizador.apuntar(mailDraftID: dto.id, createdAt: draft.createdAt, defaults: defaults)
                AvisoBancoSugeridos.apuntar(
                    AvisoBancoSugeridos.Marca(
                        cuenta: emailChoice?.viaIA == true ? account?.shortcutID.uuidString : nil,
                        categoria: subcategoryFromAI ? subcategory?.shortcutID.uuidString : nil),
                    createdAt: draft.createdAt, defaults: defaults)
            }
        }

        // Bandeja sin duplicados (lote 2): el mismo consumo que ya llegó por otra fuente (Apple Pay, el aviso del banco, o
        // el correo y la IA de esta misma tanda) se une al pendiente que lo tiene, en este mismo guardado.
        let joined = InboxArrivalJoin.joinBeforeSave(arrivals, context: context)
        // El yape que ya esperaba en la Bandeja se queda con el gasto, salvo que la persona ya le hubiera elegido otro.
        refunds = refunds.map { (joined.survivor(of: $0.draft), $0.expense) }
            .filter { ($0.0.amount ?? 0) > 0 && !$0.0.tieneGastoApuntado }
        for refund in refunds {
            refund.draft.subcategory = nil
            if !refund.draft.needsUserInput.contains(DraftInputRequirement.subcategory) {
                refund.draft.needsUserInput.append(DraftInputRequirement.subcategory)
            }
        }

        do {
            SaveBreadcrumb.willSave("BankEmailDraftService.materialize")
            try context.save()
            SaveBreadcrumb.didSave("BankEmailDraftService.materialize")
        } catch {
            #if DEBUG
            print("BankEmailDraftService: Error saving drafts: \(error)")
            #endif
            inserted.filter { !joined.isAbsorbed($0) }.forEach { context.delete($0) }
            InboxArrivalJoin.revert(joined)
            return nil
        }
        refunds.forEach { DraftService.apuntarGasto($0.expense, en: $0.draft) }
        BandejaIAServicio.lanzar(bandeja.filter { !joined.isAbsorbed($0.draft) }, context: context)
        return inserted.count
    }

    /// La cuenta de un borrador del correo (2.3, aviso-banco-push): la escalera común con lo leído, la clase del aviso
    /// para separar entre varias que casan, la divisa y, si nada de eso decide, lo que propuso la IA de la lectura.
    /// `blocksFallback`: dos reglas del usuario chocan, y entonces tampoco vale la regla de la única cuenta en la divisa.
    static func emailAccount(
        for dto: BankEmailDraftDTO, fields: BankEmailDraftLogic.DraftFields, accounts: [Account]
    ) -> (account: Account?, viaIA: Bool, blocksFallback: Bool) {
        let live = accounts.filter { !$0.isArchived && !$0.isSystemAccount }
        let candidates = DraftBuilder.cuentaSolaCandidates(in: live)
        let lectura = CuentaSolaAlLeer.leerConRegla(
            mention: fields.accountMention, last4: dto.accountLast4, merchant: fields.note.isEmpty ? nil : fields.note,
            among: candidates).lectura
        let origen = AvisoBancoIALogica.elegirCuenta(
            lectura: lectura,
            clase: dto.accountKind.flatMap(AvisoBancoIALogica.ClaseAviso.init(rawValue:)),
            divisa: fields.currencyCode,
            iaCuenta: dto.suggestedAccount,
            iaConfianza: dto.suggestedAccountConfidence ?? 0,
            candidatas: candidates)
        switch origen {
        case .telefono(let id):
            return (DraftBuilder.routedAccount(id, currency: fields.currencyCode, in: live), false, false)
        case .ia(let id):
            let routed = DraftBuilder.routedAccount(id, currency: fields.currencyCode, in: live)
            return (routed, routed != nil, false)
        case .choqueReglas:
            return (nil, false, true)
        case .ninguna:
            return (nil, false, false)
        }
    }

    /// Tu IA registra en Yala (2.3): los borradores de lo que Claude, ChatGPT o Grok apuntó por el conector, sin insertar.
    /// `nil` si no se pudieron leer las subcategorías o los borradores `.aiConnector` que ya hay.
    ///
    /// Los ids creados (`BankEmailCreatedIDsStore`) son de cada aparato: si el que trae la cola es OTRO (iPad tras iPhone),
    /// lo que lo frena es el borrador que ya le llegó por el sync, reconocido por el instante en que la IA lo apuntó
    /// (`createdAt`), el importe y la nota. Residual aceptado: dos aparatos que traen la cola a la vez, antes de que el sync
    /// lleve el borrador del uno al otro, crean dos; la persona descarta uno.
    private static func aiConnectorDrafts(_ dtos: [BankEmailDraftDTO], accounts: [Account], context: ModelContext) -> [(draft: InboxDraft, refundedExpense: TransactionItem?)]? {
        let subcategories: [Subcategory]
        let existing: [InboxDraft]
        do {
            subcategories = try context.fetch(FetchDescriptor<Subcategory>(predicate: #Predicate<Subcategory> { $0.isVisible == true }))
            // También los que tienen algo unido: un borrador de la IA puede vivir dentro de otro (`InboxArrivalJoin`).
            let raw = DraftSourceType.aiConnector.rawValue
            existing = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.sourceTypeRaw == raw || $0.joinRecordRaw != nil
            }))
        } catch {
            #if DEBUG
            print("BankEmailDraftService: Error reading for AI drafts: \(error)")
            #endif
            return nil
        }
        let known = InboxArrivalJoin.aiMaterializations(in: existing)

        var drafts: [(draft: InboxDraft, refundedExpense: TransactionItem?)] = []
        for dto in dtos {
            let fields = AIConnectorDraftLogic.fields(from: dto)
            let receivedAt = Date(timeIntervalSince1970: dto.receivedAtMs / 1000)
            if AIConnectorDraftLogic.alreadyMaterialized(receivedAt: receivedAt, fields: fields, among: known) { continue }
            let account = AIConnectorDraftLogic.account(for: fields, in: accounts)
            // La categoría de una devolución es la de su gasto: el borrador no lleva la suya.
            let subcategory = fields.refundOf == nil ? AIConnectorDraftLogic.subcategory(for: fields, in: subcategories) : nil

            let draft = InboxDraft(
                note: fields.note,
                amount: fields.amount,
                date: fields.date,
                account: account,
                subcategory: subcategory,
                sourceType: .aiConnector,
                rawText: fields.evidence,
                evidence: fields.evidence,
                confidenceAmount: 0.95,
                confidenceDate: 0.95,
                confidenceMerchant: fields.note.isEmpty ? nil : 0.95,
                confidenceSubcategory: subcategory == nil ? nil : 0.95,
                needsUserInput: DraftBuilder.computeNeedsUserInput(
                    hasAmount: true, hasAccount: account != nil, hasSubcategory: subcategory != nil)
            )
            // Sin cuenta, la Bandeja enseña el importe en la divisa que dijo la IA (un gasto en dólares no sale en soles).
            draft.cachedCurrencyCode = account?.currencyCode ?? fields.currencyCode
            // El instante en que la IA lo apuntó, que es el mismo en todos los aparatos: con él, otro aparato reconoce este
            // borrador cuando le llega por el sync (`alreadyMaterialized`).
            draft.createdAt = receivedAt
            drafts.append((draft, AIConnectorDraftLogic.refundedExpense(for: fields, context: context)))
        }
        return drafts
    }

    #if DEBUG
    /// Solo tests: olvida la última pregunta, la que se saltó por el import y la petición en vuelo.
    static func _testReset() {
        inFlight = false
        lastQueuePoll = nil
        deferredByImport = false
    }
    #endif
}
