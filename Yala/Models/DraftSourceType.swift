//
//  DraftSourceType.swift
//  Yala
//
//  De dónde llegó un borrador de la Bandeja. Vive en su propio fichero (antes, dentro de `InboxDraft.swift`) porque la
//  extensión de notificaciones (`YalaNotificacionSinDuplicar`) compila el emparejador `InboxMatchLogic`, que lo nombra, y
//  no puede compilar el modelo de SwiftData. Solo Foundation.
//

import Foundation

enum DraftSourceType: String, Codable {
    case voice
    case receiptPhoto
    case screenshotList
    case screenshotSingle
    case emailAlert
    case scheduledPayment
    case subscription
    case applePay
    case automation     // External automation (email parsed by AI, etc.)
    case siri           // Siri natural language entry
    case groupExpense   // A0-Bridge: caso A/B sin match — apunta a TX existente via splitExpenseID
    case groupSettlement // A0-Bridge: caso C/D — TX cuenta real diferida hasta asignar cuenta
    case manual         // FU-02 cleanup: draft convertido tras soft-delete/leave/remove. Editable como personal.
    case groupScheduledExpense // Pago planificado de grupo: al aprobar abre el form de grupo y crea el SplitExpense.
    /// La IA de la persona (Claude, ChatGPT, Grok) lo apuntó por el conector de Yala (`mcp/`, `apuntar_movimiento`) y la
    /// app lo recogió de la cola común del gateway (`BankEmailDraftService`, `source: "ai"`). La IA concreta va en `evidence`. Una app anterior
    /// a 2.3 no conoce el valor y lo pinta como `.voice` (el fallback de `sourceType`); el raw se conserva.
    case aiConnector
    /// Lo leyó el conciliador de 2.4 en un estado de cuenta y la persona lo mandó a la Bandeja («A la Bandeja»). Lo que
    /// escribe el banco va en `evidence`. Una app anterior a 2.4 lo pinta como `.voice` (el fallback de `sourceType`).
    case bankStatement

    /// True para los sources que crea el bridge de grupos. Decide el ruteo del aprobar en lote
    /// (`BulkApproveRoutingLogic`). Si se pueden rechazar o borrar lo decide `blocksInboxDismissal`.
    /// `.groupScheduledExpense` NO se incluye: aún no existe un SplitExpense, así que debe poder
    /// saltarse/rechazarse como un pago planificado (el descarte hace skip de la ocurrencia).
    var isFromGroup: Bool {
        self == .groupExpense || self == .groupSettlement
    }

    /// True si el Inbox NO deja rechazar ni borrar un borrador de este source. Solo `.groupExpense`: apunta a una
    /// transacción que ya existe y solo pide clasificarla. `.groupSettlement` SÍ se deja descartar (ticket
    /// `settlement-approval-leaves-no-trace-so-a-rebridge-asks-again`): un borrador de liquidación que vuelve a
    /// preguntar por un pago ya registrado no puede dejar a la persona atrapada.
    var blocksInboxDismissal: Bool {
        self == .groupExpense
    }
}
