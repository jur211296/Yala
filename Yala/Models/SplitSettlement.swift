//
//  SplitSettlement.swift
//  Yala
//
//  Liquidación entre dos miembros de un grupo.
//  Vinculado a SplitGroup via groupZoneID (no @Relationship).
//

import Foundation
import SwiftData

@Model
final class SplitSettlement {
    // `.preserveValueOnDeletion`: G2 usa `id` como sync_id y `groupZoneID` como `group_id` del wire → el
    // history tombstone debe conservarlos para emitir el borrado (metadata local; groups store `.none`).
    @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()
    @Attribute(.preserveValueOnDeletion) var groupZoneID: String = ""
    var fromMemberID: String = ""
    var toMemberID: String = ""
    var amount: Double = 0
    var currencyCode: String = "USD"
    var note: String?
    var date: Date = Date.now
    var isConfirmed: Bool = false
    // Miembro que REGISTRÓ la liquidación = SplitMember.id.uuidString. Lo escribe el path LOCAL
    // (GroupExpenseService.createSettlement); los applies remotos lo copian del record. Usado por
    // GroupNotificationService para autoexcluir el eco Caso D ("registro que X me pagó" → no me llega
    // "X te pagó" por algo que registré yo). La atribución "X te pagó" sigue siendo fromMemberID (correcta).
    // nil = liquidación pre-campo o registrada por app vieja ⇒ fallback al comportamiento legado.
    // TODO(wire backend): CloudKit-only, igual que SplitExpense.lastEditedByMemberID.
    var recordedByMemberID: String?
    // Cuándo se REGISTRÓ (hora del sistema). `date` la teclea la persona y puede ser de hace semanas: un pago en efectivo
    // del 1 de agosto apuntado el 15 de septiembre. Lo pone el init, así que todo alta local lo lleva; el apply del pull
    // lo copia de `split_settlements.recorded_at` (manifest de Grupos v5) o lo deja en nil si el servidor no lo manda.
    // nil = liquidación de antes del campo: la actividad del recordatorio de deuda cae entonces a `date`.
    var recordedAt: Date?
    var ckSystemFieldsData: Data?            // CKRecord system fields for conflict-free uploads

    // Préstamos con personas (2.4). Un préstamo es un pago marcado: «Le presté» es un pago tuyo a la persona y «Me
    // prestó», uno de la persona a ti. El puente lo trata como movimiento de dinero (por cobrar o por pagar), no como
    // gasto. Los tres campos son SOLO DE ESTE DISPOSITIVO, como `SplitExpense.bridgePending`: no están en el mapa de
    // emisión, así que el servidor recibe un pago normal y una versión anterior lo lee igual. Viajarán cuando se
    // despliegue la columna de `qa/cloud/prestamos_2_4_*.sql` (ticket hijo bloqueado).
    var isLoan: Bool = false
    // La fecha acordada para devolverlo, opcional. Solo la usa quien prestó, para su recordatorio.
    var loanDueDate: Date?
    // «Recordármelo ese día»: un aviso a las 9:00 de la fecha acordada, solo a quien prestó.
    var loanRemindMe: Bool = false

    init(
        groupZoneID: String = "",
        fromMemberID: String = "",
        toMemberID: String = "",
        amount: Double = 0,
        currencyCode: String = "USD",
        note: String? = nil,
        date: Date = Date.now
    ) {
        self.id = UUID()
        self.groupZoneID = groupZoneID
        self.fromMemberID = fromMemberID
        self.toMemberID = toMemberID
        self.amount = amount
        self.currencyCode = currencyCode
        self.note = note
        self.date = date
        self.recordedAt = Date.now
    }
}
