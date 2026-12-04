//
//  CorreoCompartido.swift
//  Yala
//
//  Robustez de avisos y correo (29-nov-2026): el aviso de un correo del banco se limpia también en el teléfono que NO
//  creó su borrador.
//
//  El push del correo llega a todos los teléfonos de la cuenta con el id del borrador del SERVIDOR (`mailDraftId`). Solo
//  el teléfono que trae la cola crea el borrador, y apuntaba la pareja `mailDraftId → instante de creación` en su propio
//  `UserDefaults` (`AvisoBancoPush.Localizador`). El otro teléfono recibía el borrador por la nube sin esa pareja: al
//  aprobarlo, rechazarlo o borrarlo allí, su aviso no sabía de qué borrador era y se quedaba en el Centro de
//  Notificaciones.
//
//  La identidad que comparten los dos teléfonos es el propio `mailDraftId`: el borrador nace con él como `syncID`, la
//  identidad de la fila en la nube (el correo solo funciona con los datos en la nube). Sin campos nuevos de CloudKit ni
//  del canal. Cada teléfono, al ver el borrador pendiente, apunta su pareja local, y la limpieza de siempre hace el resto.
//

import Foundation

nonisolated enum CorreoCompartido {

    /// La identidad con que nace el borrador de un correo: el id del borrador del servidor, si es un UUID (lo es:
    /// `crypto.randomUUID`). `nil` deja que la nube le dé una como a cualquier otro borrador.
    static func identidad(mailDraftID: String) -> UUID? {
        AvisoBancoPush.isDraftID(mailDraftID) ? UUID(uuidString: mailDraftID) : nil
    }

    /// Lo que se lee de un borrador pendiente para aprender su pareja.
    struct Pendiente: Equatable, Sendable {
        let esCorreo: Bool
        let syncID: UUID?
        let creadoEn: Date
    }

    /// Las parejas `mailDraftId → instante de creación` que este teléfono aún no tiene apuntadas (o tiene con otro
    /// instante: el de la fila manda). Solo borradores de correo con identidad. `apuntadas` va con las claves en
    /// minúsculas y el instante como `timeIntervalSinceReferenceDate`, como las guarda el Localizador.
    static func parejasPorApuntar(_ pendientes: [Pendiente], apuntadas: [String: Double]) -> [(mailDraftID: String, creadoEn: Date)] {
        var vistas = Set<String>()
        return pendientes.compactMap { pendiente in
            guard pendiente.esCorreo, let syncID = pendiente.syncID else { return nil }
            let id = syncID.uuidString.lowercased()
            guard vistas.insert(id).inserted else { return nil }
            if apuntadas[id] == pendiente.creadoEn.timeIntervalSinceReferenceDate { return nil }
            return (id, pendiente.creadoEn)
        }
    }
}
