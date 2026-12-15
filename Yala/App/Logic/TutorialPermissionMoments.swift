//
//  TutorialPermissionMoments.swift
//  Yala
//
//  Y23-17 (bienvenida 2.3, docs/onboarding-2-3/SPEC.md): dentro de Primeros pasos, un permiso se pide SOLO cuando la
//  persona elige usar esa función, y nunca antes. Los momentos viven en los flujos de los pasos 1 a 4 (sus lotes); aquí
//  está la regla de cada uno y el lado con efectos, para que esos flujos solo pregunten qué toca y lo hagan:
//
//   · Voz o foto (paso 2): primero el aviso de IA de Yala («Yala lo apunta por ti», `AIConsentAlertModifier`), una sola
//     vez; después, en voz, el aviso de iOS del micrófono. En foto, el de la cámara lo saca iOS al elegir «Cámara».
//     Fotos/carrete NO se pide nunca: el selector del sistema no lo necesita.
//   · «Sí, recuérdame» (la tarjeta de crédito del paso 1, el aviso del presupuesto del paso 3, los asistentes y el chat):
//     si iOS nunca preguntó, su aviso; si se negó, la misma alerta que los pagos, con «Ir a Configuración» (QA guiado de
//     la 2.3, build 13: con «denegado» no salía nada y el aviso elegido no iba a llegar); si ya permitió, nada.
//   · Pagos planificados (paso 4), al elegir un aviso: si iOS nunca preguntó, la hoja de la app «¿Te avisamos antes de
//     cada pago?» y luego el de iOS; si se negó, la alerta «Activa las notificaciones» con «Ir a Configuración».
//     «No me lo recuerdes» no gasta nada; «No permitir» de iOS sí.
//
//  Los textos de iOS son los de `InfoPlist.strings`; la hoja y la alerta son las de siempre (`NotificationPrimerSheet`,
//  `tutorialNotificationRetry`).
//

import AVFoundation
import SwiftUI
import UserNotifications

/// La regla de cada momento, sin efectos.
nonisolated enum TutorialPermissionLogic {

    /// La manera de anotar que la persona eligió probar.
    enum AIEntry: Equatable {
        case voice
        case photo
    }

    /// Lo que se pide antes de abrir la manera elegida, en orden.
    enum Ask: Equatable {
        /// El aviso de IA de Yala.
        case aiNotice
        /// El aviso de iOS del micrófono.
        case microphone
    }

    /// Qué hace falta pedir al elegir voz o foto. El de la cámara no va aquí: lo saca iOS al elegir «Cámara» dentro de
    /// la foto, que es cuando la persona elige usarla (elegir «Fotos» o «Archivo» no lo necesita).
    static func asks(
        for entry: AIEntry,
        aiConsentAccepted: Bool,
        microphoneUndetermined: Bool
    ) -> [Ask] {
        var asks: [Ask] = []
        if !aiConsentAccepted { asks.append(.aiNotice) }
        if entry == .voice, microphoneUndetermined { asks.append(.microphone) }
        return asks
    }

    /// Qué sale para las notificaciones.
    enum NotificationAsk: Equatable {
        /// Nada: no eligió aviso, o iOS ya respondió que sí.
        case nothing
        /// El aviso de iOS.
        case systemPrompt
        /// La hoja de la app «¿Te avisamos antes de cada pago?» y, si dice que sí, el aviso de iOS.
        case appSheetThenSystem
        /// La alerta «Activa las notificaciones» con «Ir a Configuración».
        case settingsAlert
    }

    /// «Sí, recuérdame» (pasos 1 y 3, asistentes y chat). Nunca preguntó → el aviso de iOS; se negó → la alerta que lleva
    /// a Configuración (el aviso de iOS no se puede repetir); ya permitió → nada.
    static func afterYesRemindMe(status: UNAuthorizationStatus) -> NotificationAsk {
        switch status {
        case .notDetermined: return .systemPrompt
        case .denied: return .settingsAlert
        default: return .nothing
        }
    }

    /// Paso 4, al elegir el aviso del pago. Sin aviso elegido no se pide nada.
    static func scheduledPaymentReminder(wantsReminder: Bool, status: UNAuthorizationStatus) -> NotificationAsk {
        guard wantsReminder else { return .nothing }
        switch status {
        case .notDetermined: return .appSheetThenSystem
        case .denied: return .settingsAlert
        default: return .nothing
        }
    }

    /// El respaldo de las notificaciones al tercer registro (`NotificationPrimerContext.records`) pide sin que la persona
    /// haya elegido un aviso. Mientras aprende a registrar (paso 2) se apuntan hasta cuatro de prueba, así que ahí se
    /// calla; resuelto ese paso, vuelve (el one-shot no se gasta).
    static func recordsFallbackAllowed(learningToRecord: Bool) -> Bool {
        !learningToRecord
    }
}

/// El lado con efectos. Lo llaman los flujos de los pasos 1 a 4.
@MainActor
enum TutorialPermissionMoments {

    /// Lo que hace falta pedir al elegir voz o foto (`TutorialPermissionLogic.asks`).
    static func asks(for entry: TutorialPermissionLogic.AIEntry, aiConsentAccepted: Bool) -> [TutorialPermissionLogic.Ask] {
        TutorialPermissionLogic.asks(
            for: entry,
            aiConsentAccepted: aiConsentAccepted,
            microphoneUndetermined: AVAudioApplication.shared.recordPermission == .undetermined)
    }

    /// El aviso de iOS del micrófono. Devuelve si quedó concedido.
    static func requestMicrophone() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    /// Lo que deja «Sí, recuérdame»: si las notificaciones quedan permitidas y si hay que enseñar la alerta que lleva a
    /// Configuración (estaban negadas).
    struct RemindMeOutcome: Equatable {
        let allowed: Bool
        let needsSettingsAlert: Bool
    }

    /// «Sí, recuérdame»: si iOS nunca preguntó, primero la hoja de Yala IA («¿Te aviso cuando importe?», pieza 4 de la
    /// mascota) y, solo con «Activar avisos», el permiso de iOS; si se negó, lo dice para que el llamador enseñe la
    /// alerta (`tutorialRemindMeDeniedAlert`). Bajo XCUITest no pregunta a iOS: permitido, salvo
    /// `-uitest-notifications-denied`, que lo da por negado, y `-uitest-mascota-permiso`, que saca la hoja.
    static func remindMeChosen() async -> RemindMeOutcome {
        #if DEBUG
        if UITestHooks.isActive, MascotaPermisoAvisosPedido.seamDePrueba {
            return RemindMeOutcome(allowed: await MascotaPermisoAvisosPedido.shared.pedir(), needsSettingsAlert: false)
        }
        if UITestHooks.isActive {
            let denied = UITestHooks.notificationsDenied
            return RemindMeOutcome(allowed: !denied, needsSettingsAlert: denied)
        }
        #endif
        let status = await NotificationService.shared.checkPermissionStatus()
        switch TutorialPermissionLogic.afterYesRemindMe(status: status) {
        case .systemPrompt:
            return RemindMeOutcome(allowed: await MascotaPermisoAvisosPedido.shared.pedir(), needsSettingsAlert: false)
        case .settingsAlert:
            return RemindMeOutcome(allowed: false, needsSettingsAlert: true)
        case .nothing, .appSheetThenSystem:
            return RemindMeOutcome(
                allowed: status == .authorized || status == .provisional || status == .ephemeral,
                needsSettingsAlert: false)
        }
    }

    /// Paso 4: qué enseñar al elegir el aviso del pago. Si en esta sesión ya dijo «Ahora no» a la hoja de Yala IA, no
    /// insiste.
    static func scheduledPaymentReminderAsk(wantsReminder: Bool) async -> TutorialPermissionLogic.NotificationAsk {
        guard wantsReminder else { return .nothing }
        let status = await NotificationService.shared.checkPermissionStatus()
        return MascotaPermisoAvisosLogica.pasoDePagos(
            TutorialPermissionLogic.scheduledPaymentReminder(wantsReminder: wantsReminder, status: status),
            dijoAhoraNo: MascotaPermisoAvisosPedido.shared.dijoAhoraNo)
    }

    /// Si el respaldo del tercer registro puede salir ahora.
    static var recordsFallbackAllowed: Bool {
        TutorialPermissionLogic.recordsFallbackAllowed(learningToRecord: SetupChecklistManager.shared.isLearningToRecord)
    }
}

extension View {
    /// Paso 4: presenta lo que toque para el aviso de un pago (`TutorialPermissionMoments.scheduledPaymentReminderAsk`).
    /// La hoja es `NotificationPrimerSheet` en su versión de pagos, que ya termina en el aviso de iOS; la alerta lleva a
    /// Configuración. Un solo modificador, para no alargar la cadena del `body` de quien la use.
    func tutorialNotificationRetry(ask: Binding<TutorialPermissionLogic.NotificationAsk>) -> some View {
        modifier(TutorialNotificationRetryModifier(ask: ask))
    }

    /// «Sí, recuérdame» con las notificaciones negadas: la misma alerta que los pagos, «Activa las notificaciones» con
    /// «Ir a Configuración». Con un valor en `pending` sale; al cerrarse (por cualquiera de sus botones) corre lo que el
    /// flujo hacía después y lo vacía. Así el paso siguiente no se presenta encima de la alerta.
    func tutorialRemindMeDeniedAlert(_ pending: Binding<TutorialRemindMeDenied?>) -> some View {
        // El ancla de la hoja de Yala IA va aquí: los seis llamadores de «Sí, recuérdame» ya llevan este modificador.
        modifier(TutorialRemindMeDeniedModifier(pending: pending))
            .mascotaPermisoAvisosAncla()
    }
}

/// Lo que espera a que se cierre la alerta de «Sí, recuérdame» con las notificaciones negadas.
struct TutorialRemindMeDenied: Equatable {
    let id = UUID()
    let then: @MainActor () -> Void

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

private struct TutorialRemindMeDeniedModifier: ViewModifier {
    @Binding var pending: TutorialRemindMeDenied?
    @State private var ask: TutorialPermissionLogic.NotificationAsk = .nothing

    func body(content: Content) -> some View {
        content
            .tutorialNotificationRetry(ask: $ask)
            .onChange(of: pending) { _, new in ask = new == nil ? .nothing : .settingsAlert }
            .onChange(of: ask) { old, new in closed(old: old, new: new) }
    }

    private func closed(old: TutorialPermissionLogic.NotificationAsk, new: TutorialPermissionLogic.NotificationAsk) {
        guard old == .settingsAlert, new == .nothing, let waiting = pending else { return }
        pending = nil
        waiting.then()
    }
}

private struct TutorialNotificationRetryModifier: ViewModifier {
    @Binding var ask: TutorialPermissionLogic.NotificationAsk
    @Environment(\.openURL) private var openURL
    @State private var showsSheet = false
    @State private var showsAlert = false

    func body(content: Content) -> some View {
        content
            .notificationPrimerSheet(isPresented: $showsSheet, context: .scheduledPayment, onDismiss: { ask = .nothing })
            .alert(L10n.Notifications.permissionRequired, isPresented: $showsAlert) {
                Button(L10n.Notifications.openSettings) { openSettings() }
                Button(L10n.Common.cancel, role: .cancel) { ask = .nothing }
            }
            .onChange(of: ask) { _, newAsk in present(newAsk) }
    }

    private func present(_ newAsk: TutorialPermissionLogic.NotificationAsk) {
        showsSheet = newAsk == .appSheetThenSystem
        showsAlert = newAsk == .settingsAlert
    }

    private func openSettings() {
        ask = .nothing
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }
}
