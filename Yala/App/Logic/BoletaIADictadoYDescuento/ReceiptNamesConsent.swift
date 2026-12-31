//
//  ReceiptNamesConsent.swift
//  Yala
//
//  Cuándo viajan a la IA los nombres de las personas de una boleta (YAL-908, 2.4), y a quién se le pide el permiso otra
//  vez. La misma regla que los nombres de las cuentas en la foto (`CuentaSolaReglasConsentLogic`): con los datos en la
//  cuenta de Yala viajan; con los datos en iCloud, solo si la persona aceptó el texto que lo dice
//  (`AIConsentRevision.receiptNames`).
//
//  Decidido por Frank por delegación de Jürgen (31-dic-2026): `AIConsentRevision.processing` NO sube, porque de ella
//  cuelgan la voz, la foto y la Bandeja con IA, que se apagarían hasta volver a aceptar.
//

import Foundation

enum ReceiptNamesConsent {

    static func travels(isCloud: Bool, acceptedVersion: Int) -> Bool {
        isCloud || acceptedVersion >= AIConsentRevision.receiptNames
    }

    /// A quien ya tiene el permiso con el texto anterior, fuera de la nube y una sola vez. «Cancelar» cuenta como
    /// respuesta: la boleta se lee sin mandar los nombres.
    static func asksAgain(hasProcessingConsent: Bool, acceptedVersion: Int, askedVersion: Int, isCloud: Bool) -> Bool {
        hasProcessingConsent
            && !travels(isCloud: isCloud, acceptedVersion: acceptedVersion)
            && askedVersion < AIConsentRevision.receiptNames
    }

    /// Las personas que se mandan con la frase: todas o ninguna. Lee el almacén y no `AppPreferences`: el aviso escribe ahí
    /// justo antes de seguir con la lectura.
    @MainActor
    static func travelling(
        _ people: [ReceiptPeopleMatcher.Member],
        defaults: UserDefaults = .standard
    ) -> [ReceiptPeopleMatcher.Member] {
        travels(
            isCloud: CloudSyncFlags.storageMode == .cloud,
            acceptedVersion: defaults.integer(forKey: AppPreferences.Keys.aiDataConsentVersion)
        ) ? people : []
    }
}

extension AppPreferences {
    /// El permiso se vuelve a pedir antes de leer una boleta cuya frase puede nombrar a alguien.
    var asksForReceiptNames: Bool {
        ReceiptNamesConsent.asksAgain(
            hasProcessingConsent: hasCurrentAIDataConsent,
            acceptedVersion: aiDataConsentVersion,
            askedVersion: aiDataConsentAskedVersion,
            isCloud: CloudSyncFlags.storageMode == .cloud
        )
    }

    /// Dijo que no: no se le vuelve a pedir y las boletas se leen sin nombres.
    func declineReceiptNames() {
        aiDataConsentAskedVersion = AIConsentRevision.receiptNames
    }
}
