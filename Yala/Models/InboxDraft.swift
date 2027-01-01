//
//  InboxDraft.swift
//  Yala
//
//  Modelo para borradores de transacciones en la bandeja de entrada.
//  Fase 8: Registro Inteligente
//

import Foundation
import SwiftData

// MARK: - Enums

enum DraftStatus: String, Codable {
    case pending
    case approved
    case rejected
}

/// M6: Razón por la que el bridge creó un InboxDraft pendiente Caso A. Mapea a una
/// L10n key estable que se interpola en `GroupExpenseAccountFinalizationSheet`.
enum DraftOriginReason: String {
    /// Sync remoto trajo el SplitExpense pero la TX cuenta real local aún no llegó.
    case remoteCreate = "groups.bridge.draftReasonRemoteCreate"
    /// Cambio de moneda en el grupo invalidó la cuenta personal previa.
    case currencyChanged = "groups.bridge.draftReasonCurrencyChanged"
    /// El importe de una liquidación ya aprobada a una cuenta real cambió en remoto: el borrador es el AVISO que ofrece
    /// ajustar esa transacción (ticket `settlement-amount-edited-after-approval-leaves-the-bank-stale`). No es un borrador
    /// de «¿a qué cuenta llegó?»: ver `InboxDraft.isSettlementAmountChangeNotice`.
    case settlementAmountChanged = "groups.bridge.draftReasonSettlementAmountChanged"
    /// Grupos B: el gasto cambió y las líneas de tu parte ya no suman: tu parte volvió a una línea y el borrador pide
    /// su categoría (`InboxDraft.isSplitLinesMismatchNotice`).
    case splitLinesMismatch = "groups.bridge.draftReasonSplitLinesMismatch"
}

/// M6: Campos que un draft espera del user para finalizar. Centraliza los strings
/// dispersos en `needsUserInput: [String]` para evitar typos cross-file.
/// `nonisolated`: son constantes String puras (sin relación con el main actor); permite
/// referenciarlas desde contextos nonisolated como `GroupTransactionBridge.computeFreezePlan`.
nonisolated enum DraftInputRequirement {
    static let account = "account"
    static let subcategory = "subcategory"
    static let amount = "amount"
}

// MARK: - InboxDraft

@Model
final class InboxDraft: Identifiable {
    var id: PersistentIdentifier { persistentModelID }
    // MARK: - Campos del draft

    /// Descripción/nota del gasto (CloudKit: default required)
    var note: String = ""

    /// Monto con signo (negativo = gasto, positivo = ingreso). Nil si no detectado.
    var amount: Double?

    /// Fecha de la transacción. Nil si no detectada (usa createdAt como fallback).
    var date: Date?

    /// Cuenta asociada. Requerido para aprobar.
    @Relationship(deleteRule: .nullify, inverse: \Account.inboxDrafts)
    var account: Account?

    /// Subcategoría asociada. Requerido para aprobar.
    @Relationship(deleteRule: .nullify, inverse: \Subcategory.inboxDrafts)
    var subcategory: Subcategory?

    /// Etiquetas asociadas (relación N:N) - CloudKit: must be optional.
    /// LEGACY: kept only for cascade .nullify. Read via resolvedTagIDs() helper.
    /// Writers MUST use setTags(from:) to keep both sides (M2M + CSV) in sync.
    @Relationship(deleteRule: .nullify, inverse: \Tag.inboxDrafts)
    var tags: [Tag]?

    /// CSV mirror of `tags` M2M — SSOT for read (eager, travels in the draft record).
    /// Sobrevive el race CloudKit lazy hydration: M2M puede aparecer nil mientras
    /// llegan los Tag records. Approve lee desde CSV para no perder tags.
    var tagIDs: String?

    /// Transacción creada al aprobar (para sincronización)
    /// Se establece deleteRule: .nullify para que si se elimina la transacción,
    /// el draft conserve su referencia nula y pueda detectar que fue eliminada.
    @Relationship(deleteRule: .nullify, inverse: \TransactionItem.approvedDraft)
    var approvedTransaction: TransactionItem?

    // MARK: - Metadatos de origen

    /// Tipo de fuente (voz, foto, screenshot, etc.) - CloudKit: default required
    var sourceTypeRaw: String = "voice"

    /// Texto crudo OCR/STT para referencia
    var rawText: String?

    /// Extracto breve que justifica la extracción
    var evidence: String?

    // MARK: - Confianza por campo (0.0 - 1.0)

    var confidenceAmount: Double?
    var confidenceDate: Double?
    var confidenceMerchant: Double?
    var confidenceSubcategory: Double?

    // MARK: - Estado y validación

    /// Campos que requieren input del usuario (["account", "amount", etc.]) - CloudKit: default required
    var needsUserInput: [String] = []

    /// Nombres de tags creados automáticamente (para mostrar badge "nuevo")
    var newlyCreatedTagNames: [String] = []

    /// Estado del draft - CloudKit: default required
    var statusRaw: String = "pending"

    // MARK: - Cached Display Values (para cuando los objetos relacionados son eliminados)

    /// Nombre de cuenta cacheado al aprobar
    var cachedAccountName: String?

    /// Nombre de subcategoría cacheado al aprobar
    var cachedSubcategoryName: String?

    /// Color hex de categoría cacheado al aprobar
    var cachedCategoryColorHex: String?

    /// Icono de subcategoría cacheado al aprobar
    var cachedSubcategoryIcon: String?

    /// Código de moneda cacheado al aprobar
    var cachedCurrencyCode: String?

    // MARK: - Scheduled Payment Link

    /// ID del pago planificado que originó este draft (si aplica)
    var sourceScheduledPaymentID: String?

    // MARK: - Shared Expense Link
    /// ID del SplitExpense que originó este draft
    var splitExpenseID: String?
    /// Zone ID del grupo para queries rápidos
    var splitGroupZoneID: String?
    /// ID del SplitSettlement que originó este draft (drafts source=.groupSettlement)
    var splitSettlementID: String?

    // MARK: - Group Bridge Draft Link (A0-Bridge)
    /// Sin uso por el bridge actual: todas las creaciones de drafts en `GroupTransactionBridge`
    /// lo dejan nil. El puntero de un draft `.groupExpense` a su TransactionItem (subcat=nil) se
    /// resuelve por `splitExpenseID` (ver la rama `.groupExpense` de `DraftService.approveDraft`),
    /// NO por este campo. Se conserva por compat de schema CloudKit; un valor no-nil no debe
    /// asumirse como discriminador del puntero.
    var targetTransactionID: String?

    /// Opt-out flag: cuando `true`, este draft fue creado por el alert opt-in del form
    /// con bridge effective OFF. La TX virtual YA EXISTE (creada por el bridge en el save
    /// original). Al aprobar, el flow debe SOLO crear la TX real con `splitExpenseID`/
    /// `splitSettlementID` ligado — NO invocar el bridge (recrearía el par duplicando).
    var optInPersonalOnly: Bool = false

    // MARK: - Origin Hint (M6: drafts creados por bridge ante modificaciones remotas)

    /// Key L10n del hint contextual cuando draft viene de modificación remota.
    /// Ej: "groups.bridge.draftReasonRemoteCreate", "groups.bridge.draftReasonCurrencyChanged".
    /// Renderizado en `GroupExpenseAccountFinalizationSheet` con interpolación de actor/group.
    var originReasonKey: String?

    /// Nombre snapshot del actor visible en el contexto del draft (ej. payer del expense).
    /// Snapshot al crear — no se actualiza si el actor renombra después.
    var originActorName: String?

    /// Nombre snapshot del grupo en el contexto del draft.
    /// Snapshot al crear para evitar fetch en hot path del UI render.
    var originGroupName: String?

    // MARK: - Timestamps (CloudKit: defaults required)

    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now

    // MARK: - Sync Identity (Modo Nube, I2)
    /// Identidad estable de sync. Opcional sin default (gotcha de UUID colapsado — ver
    /// `TransactionItem.syncID`). Poblado por `SyncIdentityService`.
    @Attribute(.preserveValueOnDeletion) var syncID: UUID?

    // MARK: - Unir al llegar (Bandeja sin duplicados, lote 2)

    /// Lo que la Bandeja unió en este borrador porque era el mismo consumo llegado por otra fuente (Apple Pay, aviso o
    /// correo del banco, Yala web, tu IA), en JSON de `InboxJoinRecord`. `nil` si no se unió nada. Guarda lo que trajo
    /// cada fuente y los valores del borrador antes de unir: con eso «Separar» devuelve cada uno a su sitio. Una versión
    /// anterior a 2.3 no lo conoce y ve el borrador unido, sin más.
    var joinRecordRaw: String?

    // MARK: - Grupo elegido (Bandeja, decisión A de Jürgen del 4-dic-2026)

    /// El grupo (o la persona) elegido en el botón «Compartido» del editor, guardado al «Dejar para después» para que el
    /// borrador vuelva con él. UUID del `SplitGroup` en minúsculas (como `splitGroupZoneID`): un `String` y no un `UUID`
    /// porque es un puntero a otro store (Grupos), no una identidad de este, y así viaja tal cual a CloudKit y a la nube.
    /// `nil` en todo borrador de antes y en los personales. Si el grupo ya no es elegible al volver, el editor lo ignora
    /// (`BandejaGrupoGuardadoLogic`). Una versión anterior a 2.3.1 no lo conoce y ve el borrador personal.
    var chosenGroupID: String?

    // MARK: - Lo que propuso Yala IA (YAL-937)

    /// La cuenta y la subcategoría que propuso Yala IA: «cuenta:subcategoría», con sus `shortcutID`; un lado vacío es «no la
    /// propuso». Lo lee y lo escribe solo `AvisoBancoSugeridos` (`Marca.guardada`). Con él viaja la marca «Sugerido por
    /// Yala IA» a iCloud, a la nube y a la web. No se borra si la persona cambia la propuesta: la marca se enseña solo
    /// mientras lo propuesto siga puesto. `nil` si la IA no propuso nada o lo apuntó una versión anterior a la 2.4.
    var aiSuggestionRaw: String?

    // MARK: - Computed Properties

    var sourceType: DraftSourceType {
        get { DraftSourceType.resolve(raw: sourceTypeRaw, evidence: evidence) ?? .voice }
        set {
            sourceTypeRaw = newValue.storedRaw
            // Lo de la web se reconoce por su evidencia (`DraftSourceType.yalaWeb`): sin ella se leería «Automatización».
            if newValue == .yalaWeb { evidence = DraftSourceType.yalaWebEvidence }
        }
    }

    var status: DraftStatus {
        get { DraftStatus(rawValue: statusRaw) ?? .pending }
        set { statusRaw = newValue.rawValue }
    }

    /// Fecha efectiva (date o createdAt como fallback)
    var effectiveDate: Date {
        date ?? createdAt
    }

    /// Indica si el draft tiene todos los campos requeridos para aprobar
    var isReadyToApprove: Bool {
        account != nil && amount != nil && subcategory != nil
    }

    /// Indica si la transacción aprobada fue eliminada (permite re-aprobar)
    var wasTransactionDeleted: Bool {
        status == .approved && approvedTransaction == nil
    }

    /// **La marca de una liquidación ya registrada, con su transacción viva** (ticket
    /// `settlement-approval-leaves-no-trace-so-a-rebridge-asks-again`). Mientras la transacción exista, la marca no se
    /// borra ni se devuelve a pendientes desde el Inbox: sin ella, el siguiente re-puente volvería a preguntar por el
    /// pago, y devuelta a pendientes se aprobaría otra vez. Sin transacción (la persona la borró) vuelve a ser un
    /// borrador más: tocarla la re-aprueba, como cualquier aprobado cuya transacción desapareció.
    var isLiveSettlementApprovalMark: Bool {
        sourceType == .groupSettlement && status == .approved && approvedTransaction != nil
            && !isSettlementAmountChangeNotice
    }

    /// **El aviso de que cambió el importe de una liquidación ya aprobada** (ticket
    /// `settlement-amount-edited-after-approval-leaves-the-bank-stale`). Es un borrador `.groupSettlement` con
    /// `originReasonKey` propio, y su `amount` es el importe nuevo con signo. Pendiente, pregunta; rechazado, es la
    /// decisión «dejarla como está» y evita volver a preguntar por la misma corrección; ajustar lo borra.
    ///
    /// **No lleva `approvedTransaction`**: la relación es uno a uno con `TransactionItem.approvedDraft`, así que enlazar
    /// el aviso a la transacción le quitaría el enlace a la marca (y con él, la protección contra aprobar el pago otra
    /// vez). La transacción a ajustar se resuelve siempre a través de la marca viva (`SettlementAmountChangeTarget`).
    ///
    /// **No es la marca ni un borrador de «¿a qué cuenta llegó?»**: todo lo que lee la marca o sustituye pendientes
    /// (`GroupSettlementDraftResolutionLogic`, el re-puente, la poda en frío, `computeFreezePlan`) lo deja fuera.
    /// `sourceType` se queda en `.groupSettlement` a propósito: un build desde el 2026-09-28 lo trata como un borrador de
    /// liquidación y aprobarlo choca con la marca en vez de crear otra transacción. Uno anterior sí podría (residual con
    /// ticket `settlement-amount-change-notice-on-a-build-before-the-approval-mark`).
    var isSettlementAmountChangeNotice: Bool {
        sourceType == .groupSettlement && originReasonKey == DraftOriginReason.settlementAmountChanged.rawValue
    }

    /// **Lo que ajusta este aviso, resuelto por la marca** (`GroupTransactionBridge.amountChangeTarget`): la marca viva y su
    /// transacción. `nil` si no es un aviso, si no hay marca viva o si hay dos. El aviso no lleva cuenta ni subcategoría
    /// propias desde el 8-dic-2026, así que la fila y la hoja leen de aquí la cuenta, la categoría y el icono.
    @MainActor
    func settlementAmountChangeTarget(in context: ModelContext) -> (mark: InboxDraft, transaction: TransactionItem)? {
        guard isSettlementAmountChangeNotice else { return nil }
        do {
            return try GroupTransactionBridge.amountChangeTarget(settlementID: splitSettlementID, in: context)
        } catch {
            #if DEBUG
            print("InboxDraft: settlementAmountChangeTarget: Error: \(error)")
            #endif
            return nil
        }
    }

    /// La categoría que enseña el aviso de importe cambiado: la de la transacción que ajusta o, si no tiene, la de la marca.
    @MainActor
    func settlementAmountChangeSubcategory(in context: ModelContext) -> Subcategory? {
        guard let target = settlementAmountChangeTarget(in: context) else { return nil }
        return target.transaction.subcategory ?? target.mark.subcategory
    }

    /// **El aviso de que las líneas de tu parte ya no cuadran** (Grupos B, D6 del ticket `grupos-tu-parte-en-lineas`).
    /// El gasto cambió de importe o de reparto y la receta ya no suma tu parte: el puente dejó tu parte en una sola línea,
    /// conservó la receta y pide aquí la categoría de esa línea. Aprobarlo retira la receta (`DraftService`); «Partir»
    /// desde la hoja, que la reescribe, es la card 5. No se aprueba deslizando ni en «Aprobar todo».
    var isSplitLinesMismatchNotice: Bool {
        sourceType == .groupExpense && originReasonKey == DraftOriginReason.splitLinesMismatch.rawValue
    }

    /// Si sale en la pestaña Archivados. Los archivados sin cuenta cacheada no salen (sus relaciones pueden estar
    /// invalidadas), salvo el de una liquidación: se rechaza sin haber elegido cuenta, y si no saliera, el rechazo no se
    /// podría deshacer nunca —el re-puente lo respeta—. Su fila solo lee valores guardados (`needsUserInput`, importe).
    var isShownInArchive: Bool {
        (status == .approved || status == .rejected)
            && (cachedAccountName != nil || sourceType == .groupSettlement)
    }

    /// Indica si todos los campos están completos (para mostrar vista completa vs incompleta)
    /// Para drafts archivados usa SOLO valores cacheados (las relaciones pueden estar invalidadas)
    /// Para drafts pendientes usa las relaciones vivas
    var hasAllRequiredFields: Bool {
        guard amount != nil else { return false }
        // El aviso de importe cambiado nace sin cuenta ni subcategoría (Jürgen, 8-dic-2026): la fila las lee de la
        // transacción a través de la marca (`settlementAmountChangeTarget(in:)`). No le falta nada que la persona elija.
        if isSettlementAmountChangeNotice { return true }

        switch status {
        case .approved, .rejected:
            // Archived: use ONLY cached values (relationships may be invalidated)
            return cachedAccountName != nil && cachedSubcategoryName != nil
        case .pending:
            // Pending: use live relationships
            return account != nil && subcategory != nil
        }
    }

    /// Nombre de cuenta para mostrar
    /// Para archivados: SOLO cache. Para pendientes: relación viva.
    var displayAccountName: String? {
        switch status {
        case .approved, .rejected:
            return cachedAccountName
        case .pending:
            return account?.name
        }
    }

    /// Nombre de subcategoría para mostrar
    var displaySubcategoryName: String? {
        switch status {
        case .approved, .rejected:
            return cachedSubcategoryName
        case .pending:
            return subcategory?.name
        }
    }

    /// Color de categoría para mostrar
    var displayCategoryColorHex: String {
        switch status {
        case .approved, .rejected:
            return cachedCategoryColorHex ?? "#6366F1"
        case .pending:
            return subcategory?.category?.colorHex ?? "#6366F1"
        }
    }

    /// Icono de subcategoría para mostrar
    var displaySubcategoryIcon: String {
        switch status {
        case .approved, .rejected:
            return cachedSubcategoryIcon ?? "tag.fill"
        case .pending:
            return subcategory?.iconName ?? subcategory?.category?.iconName ?? "tag.fill"
        }
    }

    /// Código de moneda para mostrar
    var displayCurrencyCode: String? {
        switch status {
        case .approved, .rejected:
            return cachedCurrencyCode
        case .pending:
            // Sin cuenta, la divisa que el borrador ya traía (el aviso del banco en dólares, 2.3). Ningún otro origen la
            // rellena sin cuenta: para ellos sigue siendo la divisa por defecto de quien pinta.
            return account?.currencyCode ?? cachedCurrencyCode
        }
    }

    /// Icono SF Symbol según el tipo de fuente
    var sourceIcon: String { Self.sourceIcon(for: sourceType) }

    /// Icono SF Symbol de un tipo de fuente (también el de lo que un borrador unido absorbió).
    static func sourceIcon(for sourceType: DraftSourceType) -> String {
        switch sourceType {
        case .voice: return "mic.fill"
        case .receiptPhoto: return "camera.fill"
        case .screenshotList: return "photo.stack.fill"
        case .screenshotSingle: return "photo.fill"
        case .emailAlert: return "envelope.fill"
        case .scheduledPayment: return "arrow.trianglehead.2.clockwise.rotate.90"
        case .subscription: return "creditcard.and.123"
        case .applePay: return "apple.logo"
        case .automation: return "gearshape.fill"
        case .siri: return "mic.badge.plus"
        case .groupExpense: return "person.2.fill"
        case .groupSettlement: return "arrow.left.arrow.right.circle.fill"
        case .manual: return "square.and.pencil"
        case .groupScheduledExpense: return "arrow.trianglehead.2.clockwise.rotate.90"
        case .aiConnector: return "sparkles"
        case .bankStatement: return "doc.text.magnifyingglass"
        case .yalaWeb: return "globe"
        }
    }

    /// True si este draft NO permite eliminar/rechazar (solo asignar+finalizar).
    /// Drafts de grupos solo se eliminan al borrar el expense/settlement origen.
    var isFromGroup: Bool { sourceType.isFromGroup }

    /// True si el draft NO puede aprobarse con quick-approve (swipe / bulk): requiere abrir el
    /// form dedicado que crea la entidad correcta. `.groupScheduledExpense` crea un `SplitExpense`
    /// de grupo vía `GroupExpenseFormView`, NO una `TransactionItem` personal — aprobarlo por el
    /// path genérico lo registraría como gasto personal y nunca lo compartiría con el grupo.
    ///
    /// El aviso de importe cambiado tampoco: aprobarlo es AJUSTAR una transacción que ya existe, y eso se decide en su hoja,
    /// viendo las dos cifras, no deslizando ni en «Aprobar todo».
    ///
    /// Un borrador con un grupo guardado tampoco (decisión A de Jürgen del 4-dic-2026): deslizar lo registraría como gasto
    /// personal; su editor lo convierte en gasto del grupo (`BandejaGrupoGuardadoLogic.blocksQuickApproval`).
    ///
    /// Y un ingreso con el gasto elegido, tampoco: deslizar y el lote no unen nada (`tieneGastoApuntado`).
    var requiresApprovalForm: Bool {
        sourceType == .groupScheduledExpense || isSettlementAmountChangeNotice || isSplitLinesMismatchNotice
            || BandejaGrupoGuardadoLogic.blocksQuickApproval(storedGroupID: chosenGroupID) || tieneGastoApuntado
    }

    // MARK: - Init

    init(
        note: String = "",
        amount: Double? = nil,
        date: Date? = nil,
        account: Account? = nil,
        subcategory: Subcategory? = nil,
        tags: [Tag] = [],
        sourceType: DraftSourceType = .voice,
        rawText: String? = nil,
        evidence: String? = nil,
        confidenceAmount: Double? = nil,
        confidenceDate: Double? = nil,
        confidenceMerchant: Double? = nil,
        confidenceSubcategory: Double? = nil,
        needsUserInput: [String] = ["account", "subcategory"],
        status: DraftStatus = .pending,
        newlyCreatedTagNames: [String] = [],
        splitExpenseID: String? = nil,
        splitGroupZoneID: String? = nil,
        splitSettlementID: String? = nil,
        targetTransactionID: String? = nil,
        originReasonKey: String? = nil,
        originActorName: String? = nil,
        originGroupName: String? = nil,
        optInPersonalOnly: Bool = false,
        tagIDs: String? = nil
    ) {
        self.note = note
        self.amount = amount
        self.date = date
        self.account = account
        self.subcategory = subcategory
        self.tags = tags
        // Auto-mirror: si caller no pasó tagIDs explícito, derivar desde `tags`.
        self.tagIDs = tagIDs ?? CSVMirrorCodec.encode(tags.map(\.id))
        self.sourceTypeRaw = sourceType.storedRaw
        self.rawText = rawText
        self.evidence = sourceType == .yalaWeb ? DraftSourceType.yalaWebEvidence : evidence
        self.confidenceAmount = confidenceAmount
        self.confidenceDate = confidenceDate
        self.confidenceMerchant = confidenceMerchant
        self.confidenceSubcategory = confidenceSubcategory
        self.needsUserInput = needsUserInput
        self.newlyCreatedTagNames = newlyCreatedTagNames
        self.statusRaw = status.rawValue
        self.splitExpenseID = splitExpenseID
        self.splitGroupZoneID = splitGroupZoneID
        self.splitSettlementID = splitSettlementID
        self.targetTransactionID = targetTransactionID
        self.originReasonKey = originReasonKey
        self.originActorName = originActorName
        self.originGroupName = originGroupName
        self.optInPersonalOnly = optInPersonalOnly
        self.createdAt = Date.now
        self.updatedAt = Date.now
    }
}
