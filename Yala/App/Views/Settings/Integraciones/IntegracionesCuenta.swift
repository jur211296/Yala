//
//  IntegracionesCuenta.swift
//  Yala
//
//  Si Correos y las IA tienen la cuenta de Yala que necesitan. Lo leen la página y el detalle desde su `body`, y cada
//  lectura llama antes a `CloudSessionRevision.shared.track()`: así se repintan cuando entra o se va la sesión, como la
//  fila vieja de «Correo del banco» en Ajustes (card n533).
//

import Foundation

enum IntegracionesCuenta {
    /// «Correo del banco» exige los datos en la nube con sesión, fuera de solo-grupos (la página entera ya está fuera).
    static func correos() -> Bool {
        CloudSessionRevision.shared.track()
        return UITestHooks.bankEmailFake || BankEmailEntryLogic.showsRow(
            storageIsCloud: CloudSyncFlags.storageMode == .cloud,
            hasSession: CloudAuthService.shared.hasSession,
            isGroupsFocusedShell: false)
    }

    /// «Conecta tu IA»: el conector solo lee la cuenta de Yala.
    static func ia() -> Bool {
        CloudSessionRevision.shared.track()
        return ConectaTuIALogic.availability(
            storageIsCloud: CloudSyncFlags.storageMode == .cloud,
            hasSession: CloudAuthService.shared.hasSession,
            forcesReady: demoIA) == .ready
    }

    /// La cuenta a la que se atan las IA vistas (`IntegracionesIAVistas`).
    static func id() -> String? {
        CloudSessionRevision.shared.track()
        if let id = CloudAuthService.shared.currentUserID { return id }
        return demoIA ? "demo" : nil
    }

    private static var demoIA: Bool {
        #if DEBUG
        return ConectaTuIADemo.isActive
        #else
        return false
        #endif
    }
}
