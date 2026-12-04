//
//  InboxLiveSuggestionObservers.swift
//  Yala
//
//  Lote L09: las piezas de la hoja de edición de la Bandeja que no caben en su cadena de modificadores (regla del CI con
//  Xcode 26.6: pocos modificadores por `ViewModifier` y cierres de una línea).
//
//  - `InboxLiveSuggestionObservers`: lee la memoria de cuentas al abrir y, 350 ms después de la última tecla de la
//    descripción, pide la sugerencia. Cada tecla cancela la espera anterior (`task(id:)`), así que mientras se escribe
//    no corre nada.
//  - `InboxLinkExistingSheet`: «Ya lo apunté» del pago planificado, sin «Apuntarlo ahora».
//

import SwiftData
import SwiftUI

struct InboxLiveSuggestionObservers: ViewModifier {
    let note: String
    let draftID: PersistentIdentifier
    let onLoad: () -> Void
    let onSettled: () -> Void

    func body(content: Content) -> some View {
        content
            .task(id: draftID) { onLoad() }
            .task(id: note) { await settle() }
    }

    private func settle() async {
        do {
            try await Task.sleep(for: InboxLiveSuggestionLogic.debounce)
        } catch {
            return
        }
        onSettled()
    }
}

/// El pago planificado y la fecha que se asocian.
struct InboxLinkExistingTarget: Identifiable {
    let payment: ScheduledPayment
    let occurrence: Date

    var id: PersistentIdentifier { payment.persistentModelID }
}

struct InboxLinkExistingSheet: ViewModifier {
    @Binding var target: InboxLinkExistingTarget?
    let viewModel: ScheduledPaymentsViewModel
    let onAssociated: () -> Void
    let onDismiss: () -> Void

    func body(content: Content) -> some View {
        content.sheet(item: $target, onDismiss: onDismiss) { target in
            ScheduledPaymentPaidSheet(
                payment: target.payment, occurrence: target.occurrence, viewModel: viewModel,
                onRecordInForm: {}, offersRecordNow: false, onAssociated: onAssociated)
        }
    }
}
