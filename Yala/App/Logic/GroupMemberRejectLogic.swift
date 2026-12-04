//
//  GroupMemberRejectLogic.swift
//  Yala
//
//  Rechazar una solicitud de unión en un grupo de la nube (card 840m del QA guiado del TF19, 2026-10-20).
//
//  El servidor rechaza con `reject_member` (g23, lote «Cuenta y gateway 2.3»; antes `remove_member`, que dejaba
//  `removed` a un activo): solo deja `rejected` a quien sigue `pendingApproval`, y a cualquier otro lo devuelve con su
//  estado sin tocarlo. `GroupService.rejectMember` sigue exigiendo la solicitud pendiente en local antes de llamar, y
//  aquí solo se marca `.rejected` en local cuando el servidor contesta eso mismo: si contesta otra cosa (un `active`
//  porque otro admin la aprobó), el estado local era viejo y el pull trae el de verdad.
//

import Foundation

enum GroupMemberRejectLogic {
    /// ¿El servidor confirmó el rechazo? Solo entonces se escribe `.rejected` en local.
    static func marksRejectedLocally(serverStatus: String) -> Bool {
        serverStatus == SplitMemberStatus.rejected.rawValue
    }
}
