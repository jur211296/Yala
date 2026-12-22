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

    // MARK: - Lo apuntado en Yala web (2.4, YAL-31)

    /// Lo que la persona apuntó en Yala web. **Se lee, no se guarda**: en el almacén sigue siendo `automation` con la
    /// evidencia «Yala web», como desde el lote 1 de la web. Un valor nuevo en disco lo pintaría «Voz» un iPhone con una
    /// versión anterior, y Yala web y el conector dejarían de reconocer lo suyo. Así, además, los borradores que ya
    /// estaban toman la etiqueta sin migrar nada.
    /// Va aquí abajo, separado de los que sí se guardan: `webapp/test/bandeja.test.ts` compara con su lista los `case`
    /// de arriba de `isFromGroup`, que son los valores que la web puede leer.
    case yalaWeb

    /// La evidencia que distingue lo de la web de cualquier otro `automation`. Nombre de producto: igual en todos los
    /// idiomas, y es un dato guardado, no el texto que se enseña (`L10n.Inbox.sourceYalaWeb`).
    nonisolated static let yalaWebEvidence = "Yala web"

    /// El origen de un borrador (o de lo que un borrador unido absorbió) a partir de lo guardado. `nil` si este build no
    /// conoce el valor.
    static func resolve(raw: String, evidence: String?) -> DraftSourceType? {
        let type = DraftSourceType(rawValue: raw)
        return type == .automation && evidence == yalaWebEvidence ? .yalaWeb : type
    }

    /// El valor que va al almacén, a iCloud y a la nube. Nunca `rawValue` a secas.
    var storedRaw: String {
        self == .yalaWeb ? DraftSourceType.automation.rawValue : rawValue
    }
}
