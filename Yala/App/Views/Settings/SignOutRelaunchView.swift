//
//  SignOutRelaunchView.swift
//  Yala
//
//  Cover TERMINAL del cierre de sesión en `.cloud` (H4) y de la ventana de entrada
//  secundaria (M1): el push-all ya subió todo, la sesión está cerrada y el cleanup de
//  boot está ARMADO. Decisión owner 2026-07-14: basta IR AL INICIO — al pasar a
//  background el proceso termina solo (exit-on-background en ContentView) y el próximo
//  launch aterriza fresco. Desde L20-18 el texto es el mismo gesto en tres pasos que la tarjeta de
//  migración/reversa (que NO auto-exita): cerrarla desde el selector vale en los dos casos.
//  Sin botones a propósito: no hay nada más que hacer en esta sesión del proceso.
//

import SwiftUI

struct SignOutRelaunchView: View {

    /// H-2026-07-18-6: el cierre solo-grupos deja los datos personales EN el device (el device
    /// sigue en `.icloud`); tras el relaunch la app reabre con la vida personal intacta. El copy
    /// lo dice para no desorientar. La variante la decide el marker PERSISTIDO que arma ESE path
    /// (`groupsOnlyWipeArmed`) — solo se enciende ahí; `.cloud`/secundaria conservan el copy actual.
    private var isGroupsOnly: Bool { StorageModePersistence.isGroupsOnlyWipeArmed() }

    /// Card p9q0 (13-nov-2026) · tras eliminar la cuenta, lo hecho es eso, no «Sesión cerrada» (E05 del recorrido).
    private var doneLine: String {
        if AccountDeletionService.shared.phase == .awaitingRelaunch { return L10n.UXCS.relaunchAccountDeleted }
        // Lote L07 · tras la puerta de Grupos del Welcome (una instalación nueva, a menudo) no se cerró ninguna sesión de
        // la persona: lo hecho es dejar el teléfono listo para su grupo. El destino lo escribe esa puerta al armar.
        switch SignOutRelaunchDoneLine.kind(after: WelcomePendingDestinationStore.peek()) {
        case .groupsReady: return L10n.UXL20N.relaunchDoneGroupsReady
        case .accountReady: return L10n.UXL20N.relaunchDoneAccountReady
        case .signedOut: return L10n.UXL20N.relaunchDoneSignedOut
        }
    }

    /// Card p9q0 · reabrir solo es imprescindible con iCloud montado (un almacén con espejo no se cambia en caliente), y
    /// entonces se dice por qué. Los demás casos conservan su frase.
    private var afterNote: String {
        if isGroupsOnly { return L10n.UXL20N.relaunchAfterGroupsOnly }
        return CloudSessionSignOut.personalMountAttachesMirror
            ? L10n.UXCS.relaunchAfterSignOutICloud : L10n.UXL20N.relaunchAfterSignOut
    }

    /// UX 2.2 · L20-18 (variante 3): lo hecho con check y el gesto en tres pasos (`RelaunchChecklist`). El único check
    /// que es verdad en TODOS los caminos que llegan aquí —cierre de sesión en cada celda, borrado de la cuenta, swap del
    /// contenedor— es que la sesión está cerrada; lo demás pasa al reabrir, y por eso va como frase bajo el pendiente.
    var body: some View {
        ScrollView {
            RelaunchChecklist(
                title: L10n.UXL20N.relaunchAlmostTitle,
                done: [doneLine],
                afterNote: afterNote)
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xxl)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center)
        .yalaScreenBackground(.panel)
        .interactiveDismissDisabled()
        // `.contain`: el id de la pantalla no pisa los de sus pasos (`relaunch_step_<n>`).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("signout_relaunch_screen")
    }
}

/// Qué dice la línea hecha de «Ya casi está» según lo que deja armado la vuelta al neutro. Los cuatro destinos de la puerta
/// de Grupos solo los escribe esa puerta al armar el borrado (`WelcomeGroupsGateView.Purpose.destinationAfterNeutralReturn`).
nonisolated enum SignOutRelaunchDoneLine: Equatable {
    case signedOut
    /// Crear el primer grupo o aceptar una invitación.
    case groupsReady
    /// «Solo crear mi cuenta» (o entrar con ella) dejando aparte el iCloud del teléfono.
    case accountReady

    static func kind(after destination: WelcomeMirrorRelaunchLogic.Destination?) -> Self {
        switch destination {
        case .groupsOrganizer, .groupsInvite: .groupsReady
        case .cloudSignInAppleKeepingICloudAside, .cloudSignInGoogleKeepingICloudAside: .accountReady
        default: .signedOut
        }
    }
}
