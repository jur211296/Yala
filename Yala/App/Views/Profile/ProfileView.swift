//
//  ProfileView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import AVFoundation
import Photos
import StoreKit
import SwiftData
import SwiftUI

//  Created by Yala Refactoring.
//

/// Main profile screen acting as the Configuration Control Center
struct ProfileView: View {
    /// Optional destination to navigate to on appear (used by setup checklist).
    var initialDestination: ProfileDestination?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize


    @State private var viewModel = ProfileViewModel()

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState
    @Environment(SceneNavigation.self) private var navigation
    private var effectiveColorfulIcons: Bool {
        theme.forcesMonochromeIcons ? false : appPreferences.colorfulIcons
    }
    private var profileStorage: ProfileImageStorage { .shared }

    // Navigation & Sheets
    @State private var navigationPath = NavigationPath()
    /// Ventana ancha: la pila de la columna de detalle. El ajuste abierto se empuja sobre «Elige un ajuste», así que
    /// su «Atrás» vuelve ahí y lo que el ajuste empuje dentro (el «+» de Categorías) tiene una pila de verdad.
    @State private var detailPath: [ProfileDestination] = []
    /// Size class de la hoja: decide si Ajustes es la pila de siempre (compacta) o lista y ajuste a la vez.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var activeSheet: ProfileSheet?

    // Import result - shown as alert after ImportIntroSheet dismisses
    @State private var importResult: ImportResult?
    @State private var showImportResult: Bool = false
    /// Hay un resultado de importar esperando a que la hoja termine de cerrarse para enseñarse.
    @State private var importResultAwaitingDismiss: Bool = false
    /// «Deshacer importación» del aviso (H12): la hoja de Importar se abre preguntando si deshacer.
    @State private var importOpensUndo: Bool = false

    // Permission denied alert

    // Subscription state
    @State private var showUpgradeForVoice = false
    @State private var showUpgradeForImage = false
    @State private var showUpgradeForInsights = false
    @State private var showUpgradeForChat = false
    @State private var showSupportSheet = false
    /// Ajustes › Ayuda › Novedades (UX 2.2 · L5-15).
    @State private var showWhatsNewSheet = false
    /// Privacidad o términos, en la hoja de Safari dentro de Yala (UX 2.2 · L16-19).
    @State private var legalPage: InAppWebPage?
    private static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    #if DEBUG
    @State private var seedService = DevSeedService()
    @State private var showSeedConfirmation = false
    @State private var showSeedProgress = false
    #endif

    // H4: cierre de sesión universal (privada y nube). El coordinador es @Observable;
    // los alerts se materializan en @State propio vía onChange (regla toolbar-muerta:
    // jamás un binding de presentación con setter no-op). El cover terminal de relaunch
    // tiene DUEÑO ÚNICO en el root (SignOutRelaunchNetModifier, ContentView) — presentar
    // también desde este sheet creaba una carrera de anchors ante la misma fase y UIKit
    // tumbaba AMBAS cadenas (bug device 2026-07-14). Ante `.awaitingRelaunch` este sheet
    // solo se CIERRA; el root verifica presentación efectiva y reintenta.
    private var signOutCoordinator: CloudSessionSignOut { CloudSessionSignOut.shared }
    /// Paso 9 · la hoja de «Cerrar sesión» viaja COMO ITEM, con la operación ya resuelta AL TOCAR: la variante
    /// sin copia en iCloud se decide ahí y la confirmación la hereda, de modo que la hoja que se leyó y el
    /// cierre que se ejecuta hablan de lo mismo (molde `DeleteAccountScope`, abajo).
    private struct SignOutScope: Identifiable {
        let id = UUID()
        let path: CloudSignOutFlowLogic.Path
        let operation: DestructiveScopeLogic.Operation
        let cloudLabel: DestructiveScopeLogic.CloudLabel
    }
    @State private var signOutScope: SignOutScope?
    @State private var showSignOutBlockedAlert = false
    // H-2026-07-18-6: el bloqueo TRANSITORIO del sign-out solo-grupos usa un alert distinto
    // ("un momento más") — el permanente conserva el alert de conexión de siempre.
    @State private var showSignOutPendingAlert = false
    // Decisión del owner 2026-09-03: en la sesión de VISITA los dos alerts de bloqueo suman «salir
    // igualmente». Se fija junto al alert (no se recalcula al pintar) para que la salida forzada y el
    // aviso que la anuncia decidan por el MISMO `pendingCount`, el del bloqueo que se está mostrando.
    // D4: flags del patrón anti-carrera de las hojas de alcance — la acción corre en el `onDismiss` del
    // sheet (con la hoja YA fuera), no en el tap del botón (evita el race dismiss-hoja / transición-shell).
    @State private var pendingSignOutScope: SignOutScope?
    /// Paso 9 · segundo gesto del cierre privado SIN copia en iCloud (confirmación reforzada). Es un alert
    /// que encadena el `onDismiss` de la hoja: contenedores distintos, sin carrera en el mismo anchor.
    @State private var showSignOutNoCopyConfirm = false
    /// El mismo segundo gesto en la celda sin cuenta de Yala, con el verbo de su fila: «Quitar y borrar» (decisión A de
    /// Jürgen, 2026-10-19). Alerta APARTE y no un texto según el estado: el `actions` de un `.alert` no lo admite.
    @State private var showRemoveDataNoCopyConfirm = false
    /// El camino que confirmó la hoja sin copia, para que el segundo gesto ejecute ESE y no otro.
    @State private var pendingNoCopyPath: CloudSignOutFlowLogic.Path?
    /// Paso 9 · el aviso de la espera del export agotada, con su salida de emergencia. Alert DEDICADO con
    /// botones literales: el `actions` de un `.alert` no admite labels que dependan del estado.
    @State private var showSignOutExportAlert = false
    /// El aviso de los 45 s en la celda sin cuenta: «Quitar mis datos igualmente» (decisión A, 2026-10-19).
    @State private var showRemoveDataExportAlert = false
    /// Si la salida EN CURSO es la de «Quitar mis datos», fijado al confirmarla con su camino. No se recalcula al enseñar
    /// el aviso: a mitad de un cierre de la celda D se sueltan las credenciales y el camino del momento ya sería el de la
    /// celda C, y el re-aviso le hablaría de quitar datos a quien pidió cerrar sesión (review del lote decidido 15).
    @State private var exitInProgressRemovesDeviceData: Bool?
    /// Cuántos cambios no llegaron a iCloud en el bloqueo que se está mostrando (0 = no se pudo contar).
    @State private var signOutExportPending = 0
    /// El aviso del teléfono sin App Attest que ofrece cerrar sesión perdiendo los cambios de grupos (2026-09-15). Alert
    /// DEDICADO, como el del export y por lo mismo: sus botones son literales.
    @State private var showSignOutAttestLossAlert = false
    /// Cuántos cambios de grupos se perderían en el bloqueo que se está mostrando (`Int.max` = no se pudo contar).
    @State private var signOutAttestLossPending = 0
    /// El motivo del bloqueo que ofrece perder los cambios de grupos (desde el 2026-09-28 no es solo el attest: también la
    /// sesión caducada y los cambios de otra cuenta). Elige título y mensaje del mismo aviso; el botón es el mismo.
    @State private var signOutGroupsLossReason: CloudSignOutFlowLogic.BlockReason = .attestUnavailable
    /// Si la cifra de ese aviso cuenta también cambios que el drain no capturó (2026-10-05): con otra cuenta, el mensaje
    /// nombra entonces las dos causas. Se anota con el motivo, de la misma oferta (`groupsLossReadsUncaptured`).
    @State private var signOutGroupsLossReadsUncaptured = false
    /// El aviso de cerrar sesión en la nube con cambios PERSONALES sin subir y un teléfono sin App Attest (2026-09-15,
    /// decisión de Jürgen): exportar los movimientos, cerrar sesión perdiéndolos o dejarlo. Alert DEDICADO, por lo mismo
    /// que los dos de arriba: sus botones son literales.
    @State private var showSignOutPersonalAttestAlert = false
    /// Cuántos cambios personales se perderían en el bloqueo que se está mostrando (`Int.max` = no se pudo contar).
    @State private var signOutPersonalAttestPending = 0
    /// Por qué no suben esos cambios —el attest o, desde el 2026-09-28, la sesión que no hay—: elige título y mensaje del aviso
    /// y la serie del canario de la exportación (ticket `cloud-sign-out-with-an-expired-session-and-personal-changes-has-no-exit`).
    @State private var signOutPersonalLossCause: CloudSignOutFlowLogic.LossCause?
    /// El archivo con todos los movimientos que ofrece ese aviso, mientras la hoja de compartir está en pantalla.
    @State private var signOutRescueExportFile: ExportedFile?
    /// La exportación de ese aviso falló: el texto que lo explica (no había movimientos, o no se pudo escribir el archivo).
    @State private var signOutRescueExportErrorMessage = ""
    @State private var showSignOutRescueExportError = false
    /// Mientras se genera ese archivo, un indicador: la exportación corre en el hilo principal y con un historial largo tarda.
    @State private var isExportingBeforeLosingChanges = false
    /// L20-8 (decisión de Jürgen, 2026-10-18): «Exportar antes» en las hojas de cerrar sesión sin copia y de eliminar la
    /// cuenta de la nube. Qué hoja lo pidió, para volver a ella al cerrar la de compartir (o el aviso de error).
    /// `.signOutExportNotice` (L20-7): «Exportar mis registros» desde el aviso de los 45 s; al cerrar la hoja de compartir
    /// vuelve ESE aviso, porque el cierre sigue parado esperando una decisión.
    private enum LossExportReturn { case signOut, deleteAccount, signOutExportNotice }
    @State private var pendingLossExport: LossExportReturn?
    @State private var lossExportReturn: LossExportReturn?
    @State private var lossExportFile: ExportedFile?
    @State private var lossExportErrorMessage = ""
    @State private var showLossExportError = false
    /// Qué bloqueó el cierre, para elegir el mensaje del aviso. **Es el motivo entero y no un `Bool`**
    /// desde el 2026-09-13: eran dos mensajes y son tres —sesión caducada, canal de Grupos en pausa, y el
    /// resto—, así que un `Bool` ya no los separa. Solo lo leen los mensajes; qué alert se presenta lo
    /// sigue decidiendo `presentSignOutBlock`.
    @State private var signOutBlockedReason: CloudSignOutFlowLogic.BlockReason?

    private func syncSignOutUI(from phase: CloudSessionSignOut.Phase) {
        switch phase {
        case .blocked(let pending, let reason):
            signOutBlockedReason = reason
            if reason == .exportUnconfirmed { signOutExportPending = pending }
            if CloudSignOutFlowLogic.lossCause(reason) != nil {
                signOutAttestLossPending = pending
                signOutGroupsLossReason = reason
                // La oferta se anota ANTES de la fase (`pushGroupsForSignOut`), así que aquí ya es la de este bloqueo.
                signOutGroupsLossReadsUncaptured = signOutCoordinator.groupsLossReadsUncaptured
            }
            // Solo con la oferta de tus datos viva: `.cloudSessionExpired` lo pone también el paso 2 con la cifra de GRUPOS, y
            // anotarla aquí dejaría esa cifra en el estado del aviso de tus movimientos (review adversarial, 2026-09-28).
            if let cause = CloudSignOutFlowLogic.personalLossCause(reason), signOutCoordinator.offersPersonalLossExit {
                signOutPersonalAttestPending = pending
                signOutPersonalLossCause = cause
            }
            presentSignOutBlock(reason)
        case .awaitingRelaunch: dismiss()
        case .idle, .working: break
        }
    }

    /// Presenta el aviso del bloqueo UN TURNO DESPUÉS, con todos los flags a cero antes.
    ///
    /// Paso 9 (review adversarial): el productor es asíncrono —una espera de hasta 45 s— y el anchor puede
    /// estar ocupado (otra hoja de Ajustes abierta) o desmontando el aviso anterior (el re-aviso de «Cerrar
    /// sesión igualmente» cuando entraron más cambios). Encender el flag en ese momento lo deja en `true` sin
    /// presentación, y volver a encenderlo ya no hace nada (`swiftui-ds.md`, dos avisos en el mismo anchor).
    /// El reset y el turno de espera son una red; la otra es `requestSignOut`, que con la fase bloqueada lo
    /// vuelve a pedir.
    private func presentSignOutBlock(_ reason: CloudSignOutFlowLogic.BlockReason) {
        showSignOutPendingAlert = false
        showSignOutBlockedAlert = false
        showSignOutExportAlert = false
        showRemoveDataExportAlert = false
        showSignOutAttestLossAlert = false
        showSignOutPersonalAttestAlert = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            guard case .blocked(_, let live) = signOutCoordinator.phase, live == reason else { return }
            switch reason {
            case .transient: showSignOutPendingAlert = true
            // **El teléfono sin App Attest** (2026-09-15). Con la salida de un CIERRE, su propio aviso: cuenta lo que se
            // pierde y ofrece «Cerrar sesión y perderlos». Sin ella no enciende nada, igual que los dos motivos del
            // desasociar de más abajo: ese mismo motivo lo pone el desasociar, que no ofrece salida, y su aviso lo pinta
            // `GroupsAssociationSection`. Encender aquí el genérico repetiría el agujero de
            // `signout-alert-fires-on-detach-blocks-it-did-not-cause` con un motivo nuevo.
            case .attestUnavailable:
                if signOutCoordinator.offersGroupsLossExit { showSignOutAttestLossAlert = true }
            // **Los cambios de grupos que solo suben con una sesión que no está** (2026-09-28, ticket
            // `groups-outbox-rows-without-a-live-session-have-no-exit`): la de su cuenta caducó, o la abierta es de otra.
            // Con la salida de un CIERRE, el mismo aviso que el attest con su texto: cuenta lo que se pierde, dice cómo
            // subirlos y ofrece «Cerrar sesión y perderlos»; «Ahora no» no pierde nada. Sin ella —el desasociar, que no la
            // ofrece, o un gesto que la retiró— el aviso de bloqueo de siempre.
            //
            // **Con cambios PERSONALES en la nube, primero el aviso de tus datos** (2026-09-28, ticket
            // `cloud-sign-out-with-an-expired-session-and-personal-changes-has-no-exit`): el paso 1 del cierre anota su oferta
            // con la causa de la sesión que no hay, y ése cuenta los movimientos, ofrece exportarlos y perderlos. Los dos no
            // viven a la vez —el paso 1 vuelve antes del paso 2—, pero `.cloudSessionExpired` es de los dos, así que se
            // pregunta primero por el que llega antes.
            case .sessionExpired, .cloudSessionExpired:
                if signOutCoordinator.offersPersonalLossExit {
                    showSignOutPersonalAttestAlert = true
                } else if signOutCoordinator.offersGroupsLossExit {
                    showSignOutAttestLossAlert = true
                } else {
                    showSignOutBlockedAlert = true
                }
            // **Los cambios de otra cuenta, sin salida, no encienden nada aquí**, como el attest de arriba (review adversarial
            // del 2026-09-28): todo cierre de sesión que produce este motivo ofrece la salida, así que sin ella lo puso el
            // desasociar, cuyo aviso pinta `GroupsAssociationSection`. Encender el genérico hablaría de cerrar sesión a quien
            // solo pidió soltar la cuenta de grupos.
            case .groupsChangesFromAnotherAccount:
                if signOutCoordinator.offersGroupsLossExit { showSignOutAttestLossAlert = true }
            // **Tus datos en la nube, con el teléfono sin App Attest** (2026-09-15, decisión de Jürgen). Con la salida que
            // anotó el cierre en la nube, su propio aviso: cuenta lo que se pierde y ofrece exportar los movimientos, cerrar
            // sesión perdiéndolos o dejarlo. Sin ella —otro gesto la retiró— el aviso de bloqueo con el texto que no ofrece
            // nada: este motivo solo lo pone el cierre en la nube, así que ninguna otra pantalla lo pinta por él.
            case .personalAttestUnavailable:
                if signOutCoordinator.offersPersonalLossExit {
                    showSignOutPersonalAttestAlert = true
                } else {
                    showSignOutBlockedAlert = true
                }
            // El canal de Grupos en pausa entra por el MISMO alert que los otros dos permanentes, con el
            // mensaje que le toca (`signOutBlockedMessage`).
            //
            // **El desasociar ya no llega aquí con estos motivos** (2026-10-02, ticket
            // `detach-blocked-phase-is-stranded-when-the-storage-sheet-closes-mid-wait`): devuelve su bloqueo por el
            // retorno (`.blockedBeforeWriting(reason:)`) y vuelve la fase a `.idle` en el mismo turno del main actor
            // (`CloudSessionSignOut.releaseDetachBlock`), así que el `guard` de arriba —que re-mira la fase 0,35 s
            // después— no ve un `.blocked` suyo. Visto en el simulador en el barrido del 2026-10-15. Hasta ese día
            // escribía esta misma fase con los motivos compartidos, y «No pudimos cerrar tu sesión» salía encima del
            // aviso propio de la sección (ticket `signout-alert-fires-on-detach-blocks-it-did-not-cause`).
            //
            // **El fallo pasajero de la subida de grupos entra por el MISMO alert, y no por el de
            // «un momento más»** (2026-09-14). Su título —«No pudimos cerrar tu sesión»— es exacto: el
            // cierre no se completó y aquí nadie ha reintentado nada. El de `.transient` promete lo
            // contrario («un momento más», tras 45 s de reintentos del cierre solo-grupos) y ante un
            // servidor caído sería falso. Lo que cambia es el mensaje (`signOutBlockedMessage`).
            //
            // **Los tres del motor parado, también** (2026-09-25): mismo título, su propio mensaje. Solo los pone el cierre en
            // la nube, así que no los comparte ningún otro gesto. **Y la subida personal que no llegó**, por lo mismo que la de
            // grupos: el título es exacto y aquí nadie ha reintentado nada. **Y el drain personal que no termina**
            // (2026-10-05): hasta ese día salía por el alert de «un momento más», que prometía segundos a algo que esperar no
            // cura. Solo lo pone el cierre en la nube. **Y el drain de grupos que no termina** (2026-10-05): entra por donde
            // entraba como `.uploadRetryLater`, con su propio mensaje.
            case .permanent, .channelPaused, .uploadRetryLater, .groupsCaptureUnfinished,
                 .syncStoppedNeedsUpdate, .syncStoppedMidMigration, .syncStoppedNeedsRelaunch, .personalUploadRetryLater,
                 .signOutSessionSurvived, .migrationInFlight, .migrationUnreadable, .personalCaptureUnfinished:
                showSignOutBlockedAlert = true
            // **Los motivos EXCLUSIVOS del desasociar no encienden nada aquí.** Llegaban cuando el desasociar
            // dejaba su bloqueo en `phase`; desde el 2026-10-02 lo devuelve por el retorno y suelta la fase en el
            // mismo turno, y este corte queda de cinturón: `phase` es un singleton observable y la pantalla de
            // almacenamiento se abre DESDE aquí, así que esta sigue montada. Sin él, un bloqueo del desasociar
            // apilaría «No pudimos cerrar tu sesión» encima del aviso propio de la sección y le hablaría a la
            // persona de cerrar la sesión entera cuando solo pidió soltar una cuenta de grupos. Es justo lo que el aviso
            // propio de `GroupsAssociationSection` existe para evitar. Quien los enseña es esa sección,
            // por el veredicto de retorno, no por la fase. `.sessionNotClosed` (2026-09-26) es el tercero, y por lo mismo.
            case .bridgeUnreadable, .detachBusy, .sessionNotClosed: break
            case .exportUnconfirmed:
                // Sin cuenta de Yala la fila dice «Quitar mis datos»: su aviso habla de quitar, no de cerrar sesión. Decide
                // el camino que se confirmó, no el de ahora.
                if exitInProgressRemovesDeviceData ?? signOutRowRemovesDeviceData {
                    showRemoveDataExportAlert = true
                } else {
                    showSignOutExportAlert = true
                }
            }
        }
    }

    /// El toque de «Cerrar sesión», desde Ajustes o desde «Tu cuenta de Yala». Con un cierre parado en un aviso
    /// vuelve a enseñar ese aviso —la fila no puede quedarse muda con la fase bloqueada—; si no, abre la hoja de
    /// la celda, una sola vez aunque el toque se repita (un item nuevo por toque cambiaría la identidad del
    /// `.sheet(item:)` en plena presentación).
    private func requestSignOut() {
        if case .blocked = signOutCoordinator.phase {
            syncSignOutUI(from: signOutCoordinator.phase)
            return
        }
        guard signOutCoordinator.phase == .idle, signOutScope == nil else { return }
        signOutScope = makeSignOutScope()
    }

    /// «Exportar mis movimientos», desde el aviso de tus datos sin App Attest (decisión de Jürgen del 2026-09-15): el CSV de
    /// TODOS los movimientos (`ExportFilters.allTransactions`), sin asistente ni límite de plan, y la hoja de compartir.
    ///
    /// Va un turno después del tap, por lo mismo que `presentSignOutBlock`: el aviso se está desmontando y presentar en ese
    /// momento lo pierde (`swiftui-ds.md`, dos presentaciones en el mismo anchor). **No toca el cierre**, que sigue parado en
    /// su bloqueo: al cerrar la hoja —o el aviso de error— `returnToPersonalAttestNotice` lo vuelve a enseñar.
    ///
    /// Tres detalles de la review adversarial (2026-09-15). Corre en el hilo principal, como la del asistente, y con un
    /// historial largo tarda: `isExportingBeforeLosingChanges` pinta un indicador mientras dura. Pasa
    /// `scheduleTagBackfill: false`, porque ese relleno se guarda y crearía cambios por subir que harían volver el aviso con
    /// una cifra que la persona no escribió. Y el error sale con texto propio
    /// (`SignOutBlockedCopy.personalExportFailureMessage`): el del servicio está en español y habla de filtros.
    private func exportAllTransactionsBeforeLosingThem() {
        isExportingBeforeLosingChanges = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            defer { isExportingBeforeLosingChanges = false }
            do {
                let result = try TransactionsExportService.export(
                    format: .csv, using: .allTransactions, columns: .default, in: modelContext,
                    scheduleTagBackfill: false)
                CloudSessionSignOut.notePersonalLossExport(rows: result.exportedCount, cause: signOutPersonalLossCause)
                signOutRescueExportFile = ExportedFile(urls: [result.fileURL])
            } catch {
                #if DEBUG
                print("ProfileView: Error exportando los movimientos antes de cerrar sesión: \(error)")
                #endif
                signOutRescueExportErrorMessage = SignOutBlockedCopy.personalExportFailureMessage(for: error)
                showSignOutRescueExportError = true
            }
        }
    }

    /// L20-8 · **El punto único de «exportar todo, sin asistente»** antes de perderlo (cerrar sesión sin copia en iCloud y
    /// eliminar la cuenta de la nube). Todos los registros (`ExportFilters.allTransactions`), en Excel, como pide «Para
    /// Excel o Google Sheets» (L20-4), y la hoja de compartir. Un turno después del toque: la hoja de alcance se está
    /// desmontando. Al cerrar la de compartir —o el aviso de error— vuelve la hoja de alcance de la que salió
    /// (`returnFromLossExport`): exportar no decide nada por la persona. `scheduleTagBackfill: false`, como el rescate: el
    /// relleno de etiquetas guardaría cambios por subir justo antes de borrar.
    private func exportEverythingBeforeLosingIt(returningTo destination: LossExportReturn) {
        lossExportReturn = destination
        isExportingBeforeLosingChanges = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            defer { isExportingBeforeLosingChanges = false }
            do {
                let result = try TransactionsExportService.export(
                    format: .xlsx, using: .allTransactions, columns: .default, in: modelContext,
                    scheduleTagBackfill: false)
                lossExportFile = ExportedFile(urls: [result.fileURL])
            } catch {
                #if DEBUG
                print("ProfileView: Error exportando antes de perder los datos: \(error)")
                #endif
                lossExportErrorMessage = SignOutBlockedCopy.personalExportFailureMessage(for: error)
                showLossExportError = true
            }
        }
    }

    /// Vuelve a la hoja de alcance que pidió la exportación, recalculada (la celda pudo cambiar entretanto). Un turno
    /// después: la hoja de compartir o el aviso se están desmontando en el mismo anchor.
    private func returnFromLossExport() {
        guard let destination = lossExportReturn else { return }
        lossExportReturn = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            switch destination {
            case .signOut:
                guard signOutCoordinator.phase == .idle, signOutScope == nil else { return }
                signOutScope = makeSignOutScope()
            case .deleteAccount:
                guard deletionService.phase != .working, deleteAccountScope == nil else { return }
                deleteAccountScope = DeleteAccountScope(summary: GroupService.shared.accountDeletionGroupsSummary())
            case .signOutExportNotice:
                guard case .blocked(_, .exportUnconfirmed) = signOutCoordinator.phase else { return }
                syncSignOutUI(from: signOutCoordinator.phase)
            }
        }
    }

    /// Tras la hoja de compartir o el aviso de error de la exportación: el cierre sigue parado en el aviso de tus datos, y se
    /// vuelve a enseñar, que es lo que la persona dejó a medias. Si ya no está ahí —otro gesto lo reconoció—, no enciende nada.
    /// Desde el 2026-09-28 ese aviso lo abre también la sesión caducada (`personalLossCause`).
    private func returnToPersonalAttestNotice() {
        guard case .blocked(_, let reason) = signOutCoordinator.phase,
              CloudSignOutFlowLogic.personalLossCause(reason) != nil else { return }
        syncSignOutUI(from: signOutCoordinator.phase)
    }

    /// El mensaje del aviso de cierre bloqueado, por motivo. **La tabla vive en `SignOutBlockedCopy`**, que
    /// la comparte con la hoja del cambio de Apple ID desde el 2026-09-15: dos copias del mismo `switch`
    /// divergen. Allí está también por qué cada motivo dice lo que dice.
    ///
    /// `nil` no ocurre con el alert presentado (`syncSignOutUI` escribe el motivo antes de encenderlo); cae
    /// al genérico por si acaso. El `switch` de `presentSignOutBlock` decide qué alert sale, no qué dice.
    private var signOutBlockedMessage: String {
        SignOutBlockedCopy.message(for: signOutBlockedReason)
    }

    /// Botones de los DOS alerts de cierre bloqueado. Se comparten a propósito: la diferencia entre el
    /// bloqueo transitorio y el permanente ya la lleva el título y el mensaje (H-2026-07-18-6), y las
    /// salidas disponibles son las mismas en los dos casos.
    ///
    /// **La salida forzada («salir igualmente, perdiendo lo que no subió») se retiró con la sesión de
    /// visita, 2026-09-13**, y su motivo era suyo: la persona estaba en un móvil prestado que tenía que
    /// devolver, así que un cierre imposible de completar la dejaba atrapada. En el móvil propio nadie
    /// espera a que devuelvas nada, y perder un gasto por no esperar no tiene justificación.
    ///
    /// El identificador va por aviso (`signout_blocked_ok` / `signout_pending_ok`): los dos comparten botón, y un
    /// XCUITest tiene que poder pulsarlo sin casar por el texto localizado y sabiendo cuál de los dos salió.
    @ViewBuilder
    private func signOutBlockedButtons(identifier: String) -> some View {
        Button(L10n.Common.ok, role: .cancel) {
            CloudSessionSignOut.shared.acknowledgeBlocked()
        }
        .accessibilityIdentifier(identifier)
    }

    /// Paso 9 · la hoja de «Cerrar sesión» para el camino que el coordinador va a recorrer. En las dos celdas
    /// privadas pregunta AHORA si hay copia en iCloud (`CloudSessionSignOut.privateCopyChannel`): sin ella la
    /// hoja dice que no existe copia en ninguna parte y la confirmación pide un segundo gesto (decisión de
    /// Jürgen del 2026-09-09). La respuesta viaja en el item y no se recalcula al ejecutar.
    private func makeSignOutScope() -> SignOutScope {
        let path = signOutRowPath
        let hasICloudCopy: Bool
        switch path {
        case .privateSignOut, .privateWithGroupsSignOut:
            // QA/XCUITest: la celda sin copia (L20-8); el seam es inerte en release.
            hasICloudCopy = !UITestHooks.privateSignOutNoCopy && CloudSessionSignOut.privateCopyChannel() == .iCloud
        case .cloudSecureSignOut, .groupsOnlySignOut:
            hasICloudCopy = true
        }
        // La privada sin sesión que guarda grupos del canal backend los olvida al cerrar, y su hoja tiene que
        // decirlo (misma pregunta que se hace el coordinador justo antes de armar).
        let forgetsBackendGroups = path == .privateSignOut
            && CloudSessionSignOut.hasBackendGroupRows(context: modelContext)
        let operation = DestructiveScopeLogic.signOutOperation(
            path: path, hasICloudCopy: hasICloudCopy, forgetsBackendGroups: forgetsBackendGroups)
        return SignOutScope(
            path: path,
            operation: operation,
            cloudLabel: DestructiveScopeLogic.cloudLabel(for: operation, storageMode: CloudSyncFlags.storageMode))
    }

    /// Camino de sign-out resuelto por la precedencia CONGELADA (secundaria → nube → equipo/solo-grupos →
    /// privado). SSOT de `makeSignOutScope`.
    ///
    /// **Lee la capacidad COMPILADA, igual que `CloudSessionSignOut.signOut` (D-R1 paso 2), y las dos
    /// lecturas tienen que moverse juntas.** Si esta se quedara compuesta y la del coordinador no, bajo
    /// un kill remoto la hoja de alcance resolvería `.signOutPrivate` —que pinta los grupos como
    /// preservados— mientras el dispatch resuelve `.groupsOnlySignOut` y arma el borrado del store de
    /// grupos: la hoja mentiría, y encima desaparecería la fila «Salir de Yala en este dispositivo».
    private var signOutRowPath: CloudSignOutFlowLogic.Path {
        // Card n533 · ata el body a los cambios de sesión: `CloudAuthService` no es observable.
        CloudSessionRevision.shared.track()
        return CloudSignOutFlowLogic.path(
            for: CloudSyncFlags.storageMode,
            hasLiveSession: CloudAuthService.shared.hasSession,
            groupsBackendEnabled: CloudSyncFlags.groupsBackendCompiledCapability,
            hasPrivateSession: PrivateSessionMark.hasPrivateSession())
    }

    /// H-2026-07-18-6: caption honesto mientras el sign-out solo-grupos ESPERA a que se asienten writes
    /// internos (retry interno) — el bloqueo típico es transitorio y antes obligaba a tocar la fila varias
    /// veces. Compartido por las filas "Cerrar sesión" y "Cerrar sesión de grupos" (D2).
    ///
    /// **UX 2.2 · L20-7 (decisión de Jürgen, 2026-10-18): la espera de iCloud se ve.** Cuando lo que se espera es que lo
    /// último llegue a iCloud (`iCloudExportWait`), en vez del pie gris de una línea sale una tarjeta con progreso: qué
    /// está pasando y cuántos cambios faltan. Las demás esperas del cierre no suben a iCloud y conservan su pie.
    @ViewBuilder
    private var signOutWorkingCaption: some View {
        if signOutCoordinator.phase == .working, let wait = signOutCoordinator.iCloudExportWait {
            HStack(alignment: .center, spacing: DS.Spacing.md) {
                ProgressView()
                    .controlSize(.regular)
                    .tint(theme.accent)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.UXCS.signOutUploadTitle)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let pending = wait.pending, pending > 0 {
                        Text(L10n.UXCS.signOutUploadPending(pending))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.bottom, DS.FormRow.paddingV)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("profile_signout_upload_card")
        } else if signOutCoordinator.phase == .working && signOutCoordinator.waitingForPending {
            Text(L10n.Settings.signOutWorking)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.bottom, DS.FormRow.paddingV)
                .accessibilityIdentifier("profile_signout_working_caption")
        }
    }

    /// D6: gate de la fila "Exportar datos" — grupos en solo-grupos, transacciones en el resto.
    private var isExportEnabled: Bool {
        isGroupsOnlyShell ? viewModel.hasExportableGroups : viewModel.hasTransactions
    }

    /// Por qué "Exportar datos" está deshabilitada (D6): va en el subtítulo de la fila, a la vista (D4 de la zona 40).
    private var exportDisabledHint: String {
        isGroupsOnlyShell
            ? L10n.Accessibility.noGroupsToExport
            : L10n.Accessibility.noTransactionsToExport
    }

    // G5-D1b: eliminar cuenta (DARK — fila visible solo con sesión backend viva). Doble confirmación:
    // el primer diálogo explica la matriz por modo, el segundo es el irreversible. Misma disciplina de
    // presentación que el cierre de sesión (bindings reales + onChange; el cover terminal lo dueña el root
    // vía CloudSessionSignOut.phase — el cierre local del borrado entra en esa misma fase viva).
    private var deletionService: AccountDeletionService { AccountDeletionService.shared }
    @State private var showDeleteAccountFinal = false
    @State private var showDeleteAccountError = false
    // D4: patrón anti-carrera — el paso final / desvío a Grupos corre en el `onDismiss` de la hoja.
    @State private var pendingDeleteAccountFinal = false
    @State private var pendingViewGroups = false

    /// D5 (§3.3.4): resumen READ-ONLY de grupos (nº con deuda del usuario + huella CloudKit legacy),
    /// recomputado al tocar "Eliminar mi cuenta". Alimenta el aviso condicional de saldos y el botón
    /// "Ver mis grupos" del primer diálogo. Cero saves (invariante de quiescencia intacto).
    ///
    /// Viaja COMO ITEM de la presentación, no como `@State` leído dentro del closure del `.sheet`:
    /// medido 2026-08-03, calcular el resumen y encender `isPresented` en el MISMO tap hace que SwiftUI
    /// arme el contenido con el valor ANTERIOR (`.empty`) y NO lo re-evalúe después ⇒ la rama D5 de
    /// deudas no se presentaba NUNCA (ni el aviso ni «Ver mis grupos»), con la deuda bien calculada.
    /// Con `.sheet(item:)` el dato es la identidad de la presentación y no puede llegar tarde.
    private struct DeleteAccountScope: Identifiable {
        let id = UUID()
        let summary: AccountDeletionGroupsSummary
    }
    @State private var deleteAccountScope: DeleteAccountScope?

    /// Input `hasSession` de «Tu cuenta de Yala», que desde el paso 9 es también la puerta de «Eliminar mi cuenta». En release es
    /// exactamente `CloudAuthService.shared.hasSession` (byte-idéntico); `UITestHooks.fakeBackendSession`
    /// es inerte fuera de DEBUG (`hasArg` → false) y solo lo fuerza a `true` para QA/XCUITest del diálogo
    /// D5 en el simulador, donde no hay sign-in backend real (SIWA/Google no corren). NO crea sesión real.
    /// «Correo del banco» (2.3): solo con los datos en la nube y sesión, y fuera de solo-grupos.
    private var showsBankEmailRow: Bool {
        CloudSessionRevision.shared.track()
        return UITestHooks.bankEmailFake || BankEmailEntryLogic.showsRow(
            storageIsCloud: CloudSyncFlags.storageMode == .cloud,
            hasSession: CloudAuthService.shared.hasSession,
            isGroupsFocusedShell: isGroupsOnlyShell)
    }

    ///
    /// **Desde el 2026-11-25 (bugs de cuenta nube) también con los datos en la nube y la sesión perdida**: la cuenta existe y
    /// «Eliminar mi cuenta» no puede desaparecer (`AccountDeletionRowLogic.shouldShow(hasSession:storageIsCloud:)`). Al
    /// confirmar sin sesión, se pide entrar antes (`confirmAccountDeletion`).
    private var deleteAccountRowHasSession: Bool {
        // Card n533 · sin esto, la sesión que entra con Ajustes abierto no sacaba «Tu cuenta de Yala» (medido).
        CloudSessionRevision.shared.track()
        return AccountDeletionRowLogic.shouldShow(
            hasSession: UITestHooks.fakeBackendSession || CloudAuthService.shared.hasSession,
            storageIsCloud: CloudSyncFlags.storageMode == .cloud)
    }

    /// El «Eliminar» de la alerta final y su «Reintentar». Con los datos en la nube y sin sesión, primero la puerta de
    /// «Iniciar sesión» —la misma del aviso del Panel, que solo acepta la cuenta de este teléfono— y, con la sesión de
    /// vuelta, el borrado de siempre. Si no se entra (cancelar, otra cuenta), no se borra nada y la fila sigue ahí.
    private func confirmAccountDeletion() async {
        if AccountDeletionRowLogic.needsSignInBeforeDeleting(
            hasSession: UITestHooks.fakeBackendSession || CloudAuthService.shared.hasSession,
            storageIsCloud: CloudSyncFlags.storageMode == .cloud) {
            guard let controller = CloudMigrationController.shared else { return }
            await controller.signInToResumeSync()
            guard CloudAuthService.shared.hasSession else {
                if controller.lastError != nil { showDeleteAccountError = true }
                return
            }
        }
        await AccountDeletionService.shared.deleteAccount(context: modelContext)
    }

    /// §3.3.5: la fila/pantalla "Tu cuenta de Yala" — con sesión backend viva, fuera de secundaria (M1,
    /// que describe la cuenta del DUEÑO, no la de la invitada). Reemplaza el letrero mudo `groupsAccountRow`.
    /// DARK hoy (`hasSession` imposible en prod); `UITestHooks.fakeBackendSession` la fuerza para QA
    /// (seam D5, inerte en release). NO excluye group-invite: un group-invite CON sesión backend (D6,
    /// [FLAG]) SÍ tiene cuenta que explicar (su desenlace de borrado lo gatea `YalaAccountLogic`).
    private var showsYalaAccountRow: Bool {
        deleteAccountRowHasSession
    }

    /// L20-5: la fila de «Vaciar datos» promete conservar solo lo que hay — la cuenta de Yala si hay sesión, los grupos si
    /// hay alguno. Decía «Tu cuenta y tus grupos se conservan» también a quien no tenía ninguno de los dos.
    private var wipeRowSubtitle: String {
        switch ExportRecordsLogic.wipeRowKeeps(hasYalaAccount: deleteAccountRowHasSession,
                                               hasGroups: viewModel.hasExportableGroups) {
        case .accountAndGroups: return L10n.Settings.wipeDataSubtitle
        case .account: return L10n.UXL20D.wipeRowKeepsAccount
        case .groups: return L10n.UXL20D.wipeRowKeepsGroups
        case .nothing: return L10n.UXL20D.wipeRowKeepsNothing
        }
    }

    /// El segundo gesto del cierre sin copia en iCloud, el mismo con «Cerrar sesión y borrar» o «Quitar y borrar».
    private func confirmNoCopySignOut() {
        let path = pendingNoCopyPath
        pendingNoCopyPath = nil
        // La celda pudo cambiar con el aviso abierto (una sesión que caduca): se enseña su hoja —un
        // turno después, para no presentar mientras este aviso se desmonta— en vez de no hacer nada.
        let live = makeSignOutScope()
        guard live.path == path, DestructiveScopeLogic.requiresNoCopyConfirmation(live.operation) else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { signOutScope = live }
            return
        }
        exitInProgressRemovesDeviceData = path.map { DestructiveScopeLogic.signOutRemovesDeviceData(path: $0) }
        Task {
            await CloudSessionSignOut.shared.signOut(
                context: modelContext, confirmedPath: path, confirmedWithoutICloudCopy: true)
        }
    }

    /// UX 2.2 · L20-6: sin cuenta de Yala (celda C) la fila de salida se llama «Quitar mis datos de este iPhone» y va en su
    /// propia tarjeta al final de Ajustes, separada de «Calificar». La regla vive en `DestructiveScopeLogic`, y la hoja que
    /// abre la lee del MISMO camino (`SignOutScope.path`).
    private var signOutRowRemovesDeviceData: Bool {
        DestructiveScopeLogic.signOutRemovesDeviceData(path: signOutRowPath)
    }

    /// «Siguen en tu iCloud», solo si hay copia: sin ella la hoja dice que no queda ninguna, y el subtítulo mentiría. Es la
    /// misma pregunta que hace la hoja al tocar (`makeSignOutScope`).
    private var removeDeviceDataSubtitle: String? {
        guard !UITestHooks.privateSignOutNoCopy, CloudSessionSignOut.privateCopyChannel() == .iCloud else { return nil }
        return L10n.UXCS.removeDeviceDataSubtitle
    }

    /// La fila de salida, UNA sola construcción para los dos sitios donde puede ir (su id lo cuenta un test).
    private var signOutRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                requestSignOut()
            } label: {
                settingsRowContent(
                    icon: "rectangle.portrait.and.arrow.right",
                    // Card «Modo iCloud: la salida se llama Cerrar sesión» (Jürgen, 13-nov): también sin cuenta de Yala, aunque
                    // no haya una sesión de verdad. «Quitar mis datos» sonaba a borrar. La fila sigue en su tarjeta del final.
                    title: L10n.Settings.signOut,
                    subtitle: signOutRowRemovesDeviceData ? removeDeviceDataSubtitle : nil,
                    iconColor: .red,
                    showSpinner: signOutCoordinator.phase == .working)
            }
            .buttonStyle(.plain)
            .disabled(signOutCoordinator.phase == .working || deletionService.phase == .working)
            .accessibilityIdentifier("profile_security_signout")

            signOutWorkingCaption
        }
    }

    /// L20-6: la tarjeta suelta del final, sin cabecera (ninguna decidida), con el mismo bloque que las secciones.
    /// Desde el 2026-11-19 lleva también «Eliminar mi cuenta» en iCloud privado sin cuenta de Yala, debajo de
    /// «Cerrar sesión» y separada por la línea de siempre: dos filas de la misma tarjeta, como en «Tu cuenta».
    private var removeDeviceDataSection: some View {
        VStack(spacing: DS.Spacing.none) {
            signOutRow
            if offersICloudAccountDeletion {
                SubsectionDivider()
                deleteICloudAccountRow
            }
        }
        .solidCard()
        .padding(.horizontal, DS.Spacing.lg)
    }

    /// Card «iCloud privado no tiene “Eliminar mi cuenta”» (Jürgen, 2026-11-19): la cuenta de iCloud privado lo tiene, igual
    /// que las otras. Con cuenta de Yala la fila sigue dentro de «Tu cuenta de Yala»; aquí no hay esa pantalla.
    private var offersICloudAccountDeletion: Bool {
        DestructiveScopeLogic.offersICloudAccountDeletion(
            path: signOutRowPath, hasYalaAccount: deleteAccountRowHasSession)
    }

    /// El mismo toque que «Eliminar mi cuenta» de «Tu cuenta de Yala»: la hoja de alcance, la alerta final y el servicio.
    private var deleteICloudAccountRow: some View {
        Button {
            guard deletionService.phase != .working, deleteAccountScope == nil else { return }
            deleteAccountScope = DeleteAccountScope(summary: GroupService.shared.accountDeletionGroupsSummary())
        } label: {
            settingsRowContent(
                icon: "trash",
                title: L10n.Settings.deleteAccount,
                iconColor: .red,
                showSpinner: deletionService.phase == .working)
        }
        .buttonStyle(.plain)
        .disabled(signOutCoordinator.phase != .idle || deletionService.phase == .working)
        .accessibilityIdentifier("profile_delete_account_icloud")
    }

    /// La alerta final de «Eliminar mi cuenta». Desde el 2026-10-29 es la misma en las tres celdas: también en la cuenta de
    /// grupos con sesión privada (D) se van la cuenta y los datos, así que el texto de la celda D que dejó L20-10 («Lo de este
    /// dispositivo se queda») se retiró.
    private var deleteAccountFinalMessage: String {
        L10n.Settings.deleteAccountFinalMessage
    }

    /// §3.2: subtítulo dinámico de la fila "Dónde viven tus datos" — refleja el modo real.
    private var dataLocationSubtitle: String {
        CloudSyncFlags.storageMode == .cloud
            ? L10n.Settings.dataLocationSubtitleCloud
            : L10n.Settings.dataLocationSubtitleICloud
    }

    /// D4: operación de la hoja de eliminar-cuenta según el modo (misma decisión que `AccountDeletionService`:
    /// `.cloud` vs solo-grupos backend). La composición de líneas condicionales (deudas D5, desvío cruzado,
    /// copia iCloud congelada, huella legacy) la sigue decidiendo `AccountDeletionMessageLogic`, reutilizada
    /// por `DestructiveScopeLogic`; aquí solo se elige la operación (la etiqueta ☁️ es siempre la cuenta de Yala).
    private var deleteAccountScopeOperation: DestructiveScopeLogic.Operation {
        DestructiveScopeLogic.deleteAccountOperation(
            storageMode: CloudSyncFlags.storageMode,
            hasPrivateSession: PrivateSessionMark.hasPrivateSession(),
            hasYalaAccount: deleteAccountRowHasSession,
            deviceHasGroupRows: CloudSessionSignOut.hasAnyGroupRows(context: modelContext))
    }

    private func syncDeletionUI(from phase: AccountDeletionService.Phase) {
        switch phase {
        case .failed: showDeleteAccountError = true
        case .awaitingRelaunch: dismiss()  // belt: el root ya cerró vía CloudSessionSignOut.phase
        case .idle, .working: break
        }
    }

    private var isProUser: Bool {
        FeatureGateService.shared.isProUser
    }

    /// GC-08: en modo solo-grupos el perfil se reduce a lo esencial de grupos +
    /// opciones universales; se ocultan las filas de finanzas personales. Desde la card p0iu, también cuando la
    /// persona eligió «Solo grupos» sobre Yala completo: la misma pregunta que la shell, del espejo observable.
    private var isGroupsOnlyShell: Bool {
        sessionState.isGroupsFocusedShell
    }

    /// Shell reducida a Grupos: oculta la sección «Organización» (finanzas personales).
    /// Reactivo por los espejos observables del eje 1 y de la vista «Solo grupos».
    private var isGroupsFocusedShell: Bool {
        sessionState.isGroupsFocusedShell
    }

    /// Gatea la fila «Activar Yala completo». Es la MISMA pregunta que `isGroupsFocusedShell` y por eso
    /// la delega en vez de responderla por su cuenta — cuando eran dos fuentes distintas, quien llegaba
    /// por invitación no veía esta fila NUNCA. Mismo criterio que el CTA gemelo de `MoreView`.
    private var showsActivateFullRow: Bool {
        isGroupsFocusedShell
    }

    /// En solo-grupos no se muestra cromo Pro (no hay venta de Pro en ese modo).
    private var showsProBadge: Bool {
        isProUser && !isGroupsOnlyShell
    }

    private var isVoiceLocked: Bool {
        !FeatureGateService.shared.canAccess(.voiceInput)
    }

    private var isImageLocked: Bool {
        !FeatureGateService.shared.canAccess(.imageInput)
    }

    private var isSmartInsightsLocked: Bool {
        !FeatureGateService.shared.canAccess(.smartInsightsAI)
    }

    private var isChatLocked: Bool {
        !FeatureGateService.shared.canAccess(.chatAssistant)
    }

    enum ProfileSheet: Identifiable {
        case personalDetails
        case importIntro
        case exportWizard
        /// D6 (§3.3.6): export directo de grupos para el solo-grupos legado (sin wizard personal).
        case groupsExport

        var id: Int {
            hashValue
        }
    }

    // ProfileDestination extracted to Yala/App/Models/ProfileDestination.swift

    @ViewBuilder
    private var settingsContainer: some View {
        if horizontalSizeClass == .regular {
            ListDetailSplit {
                listColumn
            } detail: {
                NavigationStack(path: $detailPath) {
                    ContentUnavailableView(L10n.Settings.detailPlaceholder, systemImage: "gearshape")
                        .yalaScreenBackground(.subtle)
                        .accessibilityIdentifier("settings_detail_placeholder")
                        .marksEmptyDetailColumn()
                        .navigationDestination(for: ProfileDestination.self) { destination in
                            destinationView(destination)
                        }
                }
            }
        } else {
            NavigationStack(path: $navigationPath) {
                listColumn
                    .navigationDestination(for: ProfileDestination.self) { destination in
                        destinationView(destination)
                    }
            }
        }
    }

    /// «Hacerlo ahora» al terminar un tutorial (UX 2.2 · L16-16): lo de Ajustes se abre aquí mismo, en el sitio de la
    /// pila donde estaba el tutorial; lo de fuera cierra Ajustes y va por el router, que retiene el intent hasta que esta
    /// hoja se haya ido (`RouterConsumerGateLogic`, el mismo camino que «Primeros pasos»).
    private func doTutorialNow(_ tutorial: Tutorial) {
        let isWide = horizontalSizeClass == .regular
        switch TutorialDoItNowLogic.target(for: tutorial) {
        case .settings(let destination):
            if isWide {
                detailPath = [destination]
            } else {
                var path = NavigationPath()
                path.append(destination)
                navigationPath = path
            }
        case .importFile:
            // La hoja de importar se pide sin tocar la pila: vaciarla y presentar a la vez pedía la hoja en plena
            // animación de volver atrás (review del lote decidido 15). Al cerrarla se vuelve al cierre del tutorial.
            activeSheet = .importIntro
        case .newRecord:
            // Las hojas de nuevo registro y de la Bandeja las drena el Panel, y solo con el Panel delante: se va al Panel
            // primero, como las demás entradas (`YalaCommands`, el aviso de la Bandeja).
            leaveSettings(then: [.navigate(.panel), .presentNewTransaction])
        case .newBudget:
            // La pantalla, sin abrir el editor encima: el editor lo drena Planificación en cuanto llega, y si Ajustes se
            // abrió desde Planificación su hoja aún se está cerrando en el mismo anchor.
            leaveSettings(then: [.navigate(.budgets)])
        case .newScheduledPayment:
            leaveSettings(then: [.navigate(.scheduledPayments)])
        case .panel:
            leaveSettings(then: [.navigate(.panel)])
        case .inbox:
            leaveSettings(then: [.navigate(.panel), .presentInboxSheet])
        }
    }

    private func leaveSettings(then intents: [RouterIntent]) {
        dismiss()
        for intent in intents { RouterEntryGate.shared.submit(intent) }
    }

    /// Una fila que abre un ajuste: en compacta empuja (`NavigationLink`, como siempre); en ancha lo pone en la
    /// columna de detalle, sustituyendo al que hubiera. En ancha, la fila del ajuste abierto va rellena, con el mismo
    /// relleno que lo elegido en Personalización (UX 2.2 · L16-20, opción C; relleno de L16-9).
    ///
    /// Devuelve `AnyView` a propósito (card YALA-IOS-G, App Hang en producción 2.2 (7)): con `some View`, el tipo de la
    /// lista anidaba el de esta función una vez por fila, y la primera apertura de Ajustes en cada arranque se iba en
    /// descifrarlo (`swift_getTypeByMangledName`, ~170 ms de ~180 en el simulador; más en un iPhone). La barrera corta
    /// ese anidamiento: no la quites sin volver a medir (`ProfileSettingsTypeBarrierWiringTests`).
    private func settingsLink<Label: View>(
        _ destination: ProfileDestination,
        @ViewBuilder label: () -> Label
    ) -> AnyView {
        if horizontalSizeClass == .regular {
            let isOpen = detailPath.first == destination
            return AnyView(
                Button { detailPath = [destination] } label: {
                    label()
                        .selectedOptionFill(isOpen, radius: DS.Radius.md)
                }
                .accessibilityAddTraits(isOpen ? .isSelected : [])
            )
        } else {
            return AnyView(NavigationLink(value: destination) { label() })
        }
    }

    /// ¿Es el ajuste abierto directamente desde la lista, con la lista al lado?
    private func isRootOfDetailColumn(_ destination: ProfileDestination) -> Bool {
        horizontalSizeClass == .regular && detailPath.count == 1 && detailPath.first == destination
    }

    /// La lista de Ajustes: la columna de lista del split en ancha, la raíz de la pila en compacta.
    private var listColumn: some View {
            ScrollViewReader { scrollProxy in
                ScrollView {
                        VStack(spacing: DS.Spacing.xxl) {
                            // Header
                            profileHeader

                            // D1 (retención) + G4: fila permanente «Activar Yala completo» en toda shell
                            // reducida a Grupos —la eligió («Solo mis grupos») o llegó por un grupo—:
                            // la vuelta a la app completa (flujo guiado).
                            if showsActivateFullRow {
                                activateFullYalaSection
                            }

                            // Sections
                            // Organización gestiona finanzas personales (cuentas, categorías,
                            // presupuestos…): se omite en la shell reducida a Grupos.
                            if !isGroupsFocusedShell {
                                organizacionSection
                            }
                            preferenciasSection
                            datosSection
                            seguridadSection
                            if showsAccountSection {
                                cuentaSection
                            }
                            ayudaSection
                            legalSection

                            // UX 2.2 · L20-6: «Quitar mis datos de este iPhone», sola y al final.
                            if signOutRowRemovesDeviceData {
                                removeDeviceDataSection
                            }

                            // Version info
                            Text(AppVersionInfo.footer())
                                .accessibilityIdentifier("profile_version_footer")
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(.tertiary)
                                .padding(.top, DS.Spacing.sm)
                        }
                        .padding(.vertical, DS.Spacing.xxl)
                    }
                    .scrollDisabled(false)
                    .onAppear {
                        LoadTimeMarks.ready(.settings)
                    }
                    // iPhone Duo cerrado: la lista ocupa también la columna de la barra vertical y la cabecera se centra en
                    // la pantalla entera, sin el hueco a la derecha. Excepción a la regla A, decidida por Jürgen el
                    // 2026-10-25 viendo también cómo pasan las filas bajo la hora y la X al desplazar.
                    .extendsUnderVerticalBar()
            }
            .navigationTitle(L10n.Profile.title)
            .navigationBarTitleDisplayMode(.inline)
            .yalaScreenBackground(.subtle)
            // Mientras se genera el archivo que ofrece el aviso de tus datos sin App Attest
            // (`exportAllTransactionsBeforeLosingThem`): la exportación bloquea el hilo principal y, sin esto, nada se mueve.
            .overlay {
                if isExportingBeforeLosingChanges {
                    ProgressView()
                        .controlSize(.large)
                        .padding(DS.Spacing.lg)
                        .glassEffect()
                        .accessibilityIdentifier("profile_signout_export_progress")
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }
            .alert(
                importResult?.title
                    ?? (importResult?.isSuccess == true ? L10n.Profile.importSuccess : L10n.Profile.importError),
                isPresented: $showImportResult,
                presenting: importResult
            ) { result in
                Button(L10n.Common.ok, role: .cancel) {}
                // «Deshacer importación» (H12): abre Importar, que pregunta y enseña el avance.
                if result.offersUndo {
                    Button(L10n.ImportarLote1.undoButton) {
                        importOpensUndo = true
                        activeSheet = .importIntro
                    }
                    .accessibilityIdentifier("profile_import_result_undo")
                }
            } message: { result in
                Text(result.message)
            }
            .onChange(of: signOutCoordinator.phase) { _, newPhase in
                syncSignOutUI(from: newPhase)
            }
            // Recuperación de estados huérfanos: si el sheet se cerró mientras el coordinator
            // trabajaba, al reabrir Ajustes se re-presenta el alert `.blocked` (SEGURO — nada
            // armado, solo informar); con `.awaitingRelaunch` el sheet se cierra solo para
            // despejar el anchor del cover terminal del root (dueño único).
            .onAppear { syncSignOutUI(from: signOutCoordinator.phase) }
            .onChange(of: deletionService.phase) { _, newPhase in
                syncDeletionUI(from: newPhase)
            }
            .onAppear { syncDeletionUI(from: deletionService.phase) }
            .onAppear {
                // Auto-navigate to destination passed by caller (e.g. sync settings sheet).
                if let dest = initialDestination {
                    navigationPath.append(dest)
                    detailPath = [dest]
                }
            }
            // .routerConsumer(.profile) removed in F7 — was dead code (drained
            // .profileNavigate intent but never produced one, and consumed without
            // acting). Profile navigation flows through ContentView.handleMainTabIntent
            // for tab routing instead.
            .onAppear {
                viewModel.setContext(modelContext)
                profileStorage.migrateFromUserDefaultsIfNeeded()
                #if DEBUG
                // Seam de las cards nve0/n533: la sesión fingida que llega tarde, con Ajustes delante.
                CloudAuthService.shared.armUITestDelayedFakeSession()
                #endif
            }
    }

    // MARK: - Hojas de Ajustes

    /// Las hojas de Ajustes (datos personales, importar, exportar), colgadas del CONTENEDOR de la pila y no de su lista
    /// raíz, como las del cierre de sesión. Colgadas de la lista, un cambio del tamaño del texto con una hoja abierta la
    /// reconstruía desde cero sin cerrarla: Exportar volvía a «todas las cuentas» y plegaba «Más opciones» (medido el
    /// 2026-11-05 en el simulador, iOS 27.2; ticket `export-filters-reset-when-the-text-size-changes`).
    private func settingsSheets<Content: View>(_ content: Content) -> some View {
        content
            .sheet(item: $activeSheet, onDismiss: {
                // El resultado de importar sale cuando la hoja YA se fue: con un retardo fijo de 200 ms, en un iPhone
                // real la animación de cierre duraba más y SwiftUI descartaba el aviso, así que «Importación
                // completada» salía unas veces sí y otras no (ticket `import-completed-alert-is-sometimes-lost`).
                importOpensUndo = false
                if importResultAwaitingDismiss {
                    importResultAwaitingDismiss = false
                    showImportResult = true
                }
            }) { item in
                switch item {
                case .personalDetails:
                    PersonalDetailsView()
                case .importIntro:
                    ImportIntroSheet(
                        accounts: viewModel.accounts,
                        categories: viewModel.categories,
                        startsUndo: importOpensUndo,
                        onImportCompleted: { result in
                            // El aviso se pide en el `onDismiss` de esta hoja, no aquí.
                            importResult = result
                            importResultAwaitingDismiss = true
                            activeSheet = nil
                        }
                    )
                case .exportWizard:
                    ExportRecordsView()
                case .groupsExport:
                    GroupsExportView(onFinish: { activeSheet = nil })
                }
            }
    }

    // MARK: - Presentaciones del cierre de sesión y del borrado de cuenta

    /// B5 (lote 20, medido en el simulador el 2026-10-17): estas hojas y alertas colgaban de la RAÍZ de la pila de Ajustes
    /// (`listColumn`). Con «Tu cuenta de Yala» empujada encima —desde el paso 9, la única puerta de «Eliminar mi cuenta»— la
    /// hoja de alcance sí salía, pero la alerta que la sigue («Esto es definitivo») no: tras «Continuar» no pasaba nada y no
    /// había forma de eliminar la cuenta. Lo mismo le pasaba al segundo gesto del cierre sin copia y a los avisos de bloqueo
    /// de un cierre lanzado desde ahí. Ahora cuelgan del contenedor (`body`, fuera de la pila), que siempre está en pantalla.
    /// Un solo anchor por estado, como antes: no las dupliques en `YalaAccountView`. Los `onChange`/`onAppear` que las
    /// encienden se quedan en `listColumn`.
    private func signOutPresentations<Content: View>(_ content: Content) -> some View {
        content
        // H4 + D4 + paso 9: «Cerrar sesión» — hoja de alcance (3 filas 📱/☁️/👥) de la celda que toca, con
        // la operación resuelta al tocar (`makeSignOutScope`). El botón fija `pendingSignOutScope` y cierra la
        // hoja; el `onDismiss` actúa YA con la hoja fuera (anti-carrera): o el segundo gesto del cierre sin
        // copia, o el cierre. El cover terminal lo dueña el root vía `.phase`.
        .sheet(item: $signOutScope, onDismiss: {
            if pendingLossExport == .signOut {
                pendingLossExport = nil
                exportEverythingBeforeLosingIt(returningTo: .signOut)
                return
            }
            guard let scope = pendingSignOutScope else { return }
            pendingSignOutScope = nil
            // La celda pudo cambiar con la hoja abierta (una sesión que caduca, un evento del espejo): se
            // enseña la hoja de la celda de AHORA en vez de ejecutar un borrado que nadie leyó.
            let live = makeSignOutScope()
            guard live.operation == scope.operation else {
                signOutScope = live
                return
            }
            if DestructiveScopeLogic.requiresNoCopyConfirmation(scope.operation) {
                pendingNoCopyPath = scope.path
                if DestructiveScopeLogic.signOutRemovesDeviceData(path: scope.path) {
                    showRemoveDataNoCopyConfirm = true
                } else {
                    showSignOutNoCopyConfirm = true
                }
            } else {
                exitInProgressRemovesDeviceData = DestructiveScopeLogic.signOutRemovesDeviceData(path: scope.path)
                Task { await CloudSessionSignOut.shared.signOut(context: modelContext, confirmedPath: scope.path) }
            }
        }) { scope in
            DestructiveScopeSheet(config: .make(
                operation: scope.operation,
                cloudLabel: scope.cloudLabel,
                onConfirm: { pendingSignOutScope = scope },
                // L20-8: solo las celdas sin copia lo ofrecen (lo decide `DestructiveScopeLogic.secondaryActions`).
                onExport: { pendingLossExport = .signOut }))
        }
        // L20-8: el archivo de todo, antes de cerrar sesión sin copia o de eliminar la cuenta de la nube.
        .sheet(item: $lossExportFile, onDismiss: { returnFromLossExport() }) { file in
            ShareSheet(activityItems: file.urls)
                .yalaSheetDetents([.medium, .large])
        }
        .alert(L10n.Export.exportError, isPresented: $showLossExportError) {
            Button(L10n.Common.ok, role: .cancel) { returnFromLossExport() }
        } message: {
            Text(lossExportErrorMessage)
        }
        // Paso 9 · el segundo gesto del cierre privado sin copia en iCloud: no se bloquea, se avisa.
        .alert(L10n.Settings.signOutNoCopyConfirmTitle, isPresented: $showSignOutNoCopyConfirm) {
            Button(L10n.Settings.signOutNoCopyConfirmAction, role: .destructive) { confirmNoCopySignOut() }
                .accessibilityIdentifier("signout_no_copy_confirm")
            Button(L10n.Common.cancel, role: .cancel) { pendingNoCopyPath = nil }
                .accessibilityIdentifier("signout_no_copy_cancel")
        } message: {
            Text(L10n.Settings.signOutNoCopyConfirmMessage)
        }
        // Decisión A de Jürgen (2026-10-19): sin cuenta de Yala, el segundo gesto usa el verbo de la fila.
        .alert(L10n.Settings.signOutNoCopyConfirmTitle, isPresented: $showRemoveDataNoCopyConfirm) {
            Button(L10n.UXL15.removeDataNoCopyConfirm, role: .destructive) { confirmNoCopySignOut() }
                .accessibilityIdentifier("signout_no_copy_confirm")
            Button(L10n.Common.cancel, role: .cancel) { pendingNoCopyPath = nil }
                .accessibilityIdentifier("signout_no_copy_cancel")
        } message: {
            Text(L10n.Settings.signOutNoCopyConfirmMessage)
        }
        // Paso 9 · la espera del export se agotó: el aviso cuenta lo que no llegó a iCloud y ofrece cerrar
        // igualmente o seguir esperando (decisión de Jürgen del 2026-09-09). Nunca borra sin este gesto.
        //
        // UX 2.2 · L20-7 (decisión de Jürgen, 2026-10-18): **la salida que no pierde nada va primero.** «Exportar mis
        // registros» (el archivo de todo, sin asistente: L20-8) · «Esperar» · «Cerrar sesión igualmente» al final, como
        // el aviso equivalente de la nube. Ninguno lleva `role: .cancel`: iOS manda ese botón al final y desordenaría la
        // lista (medido el 2026-10-19, iOS 27.0: con «Esperar» como `.cancel` sale Exportar · Cerrar sesión igualmente ·
        // Esperar). **El precio, también medido: sin ningún `.cancel`, SwiftUI añade un «Cancelar» suyo al final**, que
        // cierra el aviso y deja el cierre parado (tocar la fila lo vuelve a enseñar). Cuál de las dos formas prefiere
        // Jürgen está preguntado en la card de L20-7. Exportar no toca el cierre, que sigue parado: al cerrar la hoja de
        // compartir vuelve este aviso. Los textos son literales: un `actions` que dependa del `@State` rompe la app
        // (`swiftui-ds.md`).
        .alert(L10n.Settings.signOutExportPendingTitle, isPresented: $showSignOutExportAlert) {
            Button(L10n.Settings.signOutAttestExportButton) {
                exportEverythingBeforeLosingIt(returningTo: .signOutExportNotice)
            }
            .accessibilityIdentifier("signout_export_export")
            // «Esperar» sigue esperando y cierra solo cuando llega lo último: no cancela el cierre.
            Button(L10n.Settings.signOutWaitButton) {
                Task { await CloudSessionSignOut.shared.resumeWaitingForExport(context: modelContext) }
            }
            .accessibilityIdentifier("signout_export_wait")
            Button(L10n.Settings.signOutExportDiscardButton, role: .destructive) {
                Task { await CloudSessionSignOut.shared.exitDiscardingUnconfirmed(context: modelContext) }
            }
            .accessibilityIdentifier("signout_export_discard")
        } message: {
            Text(signOutExportPending > 0
                 ? L10n.Settings.signOutExportPendingMessage(signOutExportPending)
                 : L10n.Settings.signOutExportPendingMessageUnknown)
        }
        // El mismo aviso en la celda sin cuenta de Yala (decisión A de Jürgen, 2026-10-19): «Quitar mis datos igualmente»
        // y «Si los quitas ahora…». Mismos botones y mismo orden que el de arriba (L20-7), con el verbo de la fila.
        .alert(L10n.Settings.signOutExportPendingTitle, isPresented: $showRemoveDataExportAlert) {
            Button(L10n.Settings.signOutAttestExportButton) {
                exportEverythingBeforeLosingIt(returningTo: .signOutExportNotice)
            }
            .accessibilityIdentifier("signout_export_export")
            Button(L10n.Settings.signOutWaitButton) {
                Task { await CloudSessionSignOut.shared.resumeWaitingForExport(context: modelContext) }
            }
            .accessibilityIdentifier("signout_export_wait")
            Button(L10n.UXL15.removeDataExportDiscard, role: .destructive) {
                Task { await CloudSessionSignOut.shared.exitDiscardingUnconfirmed(context: modelContext) }
            }
            .accessibilityIdentifier("signout_export_discard")
        } message: {
            Text(signOutExportPending > 0
                 ? L10n.UXL15.removeDataExportPendingMessage(signOutExportPending)
                 : L10n.UXL15.removeDataExportPendingMessageUnknown)
        }
        // El teléfono sin App Attest (2026-09-15, decisión de Jürgen): el aviso cuenta los cambios de grupos que se
        // pierden y ofrece cerrar igualmente. «Ahora no» reconoce el bloqueo y no pierde nada. Botones literales y
        // sin `accessibilityIdentifier`. [Corregido el 2026-11-05: «SwiftUI no los propaga a los botones de un `.alert`»
        // era falso al menos para el botón `.cancel` — `signout_blocked_ok` llega al árbol, medido con
        // `SessionExitsPerCellUITests`; los `signout_export_*` de arriba tampoco lo cumplían.] Desde el 2026-09-28 es
        // también el de la sesión caducada y el de los cambios de otra cuenta: título y mensaje salen del motivo.
        .alert(SignOutBlockedCopy.groupsLossTitle(for: signOutGroupsLossReason), isPresented: $showSignOutAttestLossAlert) {
            Button(L10n.Groups.Errors.attestUnavailableSignOutLossButton, role: .destructive) {
                Task { await CloudSessionSignOut.shared.exitDiscardingUnsyncedGroups(context: modelContext) }
            }
            Button(L10n.Action.notNow, role: .cancel) {
                CloudSessionSignOut.shared.acknowledgeBlocked()
            }
        } message: {
            Text(SignOutBlockedCopy.groupsLossMessage(for: signOutGroupsLossReason, pending: signOutAttestLossPending,
                                                      readsUncaptured: signOutGroupsLossReadsUncaptured))
        }
        // Tus datos en la nube con el teléfono sin App Attest (2026-09-15, decisión de Jürgen): el aviso cuenta los cambios
        // que no llegaron y ofrece, en este orden, exportar los movimientos, cerrar sesión perdiéndolos o dejarlo. Exportar
        // no toca el cierre, que sigue parado: al cerrar la hoja de compartir vuelve este aviso. Botones literales y sin
        // `accessibilityIdentifier`, como el de grupos.
        //
        // **Desde el 2026-09-28 es también el de la sesión caducada** (ticket
        // `cloud-sign-out-with-an-expired-session-and-personal-changes-has-no-exit`): título y mensaje salen de la causa, y
        // el mensaje dice primero cómo subirlos. «Exportar» va primero y no es destructivo; **no se marca como acción
        // preferida** (`.keyboardShortcut(.defaultAction)`): sería el primer uso en la app, este aviso no se puede montar en
        // el simulador para verlo, y `swiftui-ds.md` mide que un cambio así en el `actions` de un `.alert` rompió flujos de
        // otras pantallas (review adversarial, 2026-09-28).
        .alert(SignOutBlockedCopy.personalLossTitle(for: signOutPersonalLossCause), isPresented: $showSignOutPersonalAttestAlert) {
            Button(L10n.Settings.signOutAttestExportButton) {
                exportAllTransactionsBeforeLosingThem()
            }
            Button(L10n.Settings.signOutAttestLossButton, role: .destructive) {
                Task { await CloudSessionSignOut.shared.exitDiscardingUnsyncedPersonalChanges(context: modelContext) }
            }
            Button(L10n.Action.notNow, role: .cancel) {
                CloudSessionSignOut.shared.acknowledgeBlocked()
            }
        } message: {
            Text(SignOutBlockedCopy.personalLossMessage(for: signOutPersonalLossCause, pending: signOutPersonalAttestPending))
        }
        .sheet(item: $signOutRescueExportFile, onDismiss: { returnToPersonalAttestNotice() }) { file in
            ShareSheet(activityItems: file.urls)
                .yalaSheetDetents([.medium, .large])
        }
        .alert(L10n.Export.exportError, isPresented: $showSignOutRescueExportError) {
            Button(L10n.Common.ok, role: .cancel) { returnToPersonalAttestNotice() }
        } message: {
            Text(signOutRescueExportErrorMessage)
        }
        .alert(L10n.Settings.signOutBlockedTitle, isPresented: $showSignOutBlockedAlert) {
            signOutBlockedButtons(identifier: "signout_blocked_ok")
        } message: {
            Text(signOutBlockedMessage)
        }
        // H-2026-07-18-6: bloqueo TRANSITORIO (solo-grupos, tras agotar el retry interno) —
        // copy que invita a esperar, no a revisar la conexión. Solo un bool se pone a la vez
        // (rutas mutuamente excluyentes en `syncSignOutUI`).
        .alert(L10n.Settings.signOutPendingTitle, isPresented: $showSignOutPendingAlert) {
            signOutBlockedButtons(identifier: "signout_pending_ok")
        } message: {
            Text(signOutPendingMessage)
        }
    }

    /// El texto del aviso pasajero y, si se sabe, cuántos cambios faltan por subir (pulido 2.3.1): entre un intento y
    /// el siguiente la persona ve que avanza.
    private var signOutPendingMessage: String {
        guard case .blocked(let pending, .transient) = signOutCoordinator.phase,
              let count = CloudSignOutFlowLogic.transientProgressCount(pending) else {
            return L10n.Settings.signOutPendingMessage
        }
        return L10n.Settings.signOutPendingMessage + "\n\n" + L10n.Settings.signOutPendingProgress(count)
    }

    private func deleteAccountPresentations<Content: View>(_ content: Content) -> some View {
        content
        // G5-D1b + D4: eliminar cuenta — DOBLE confirmación. Paso 1 = hoja de alcance (📱/☁️/👥 + líneas
        // D5: deudas/desvío/copia congelada/huella legacy). "Continuar" fija `pendingDeleteAccountFinal`;
        // el desvío SEGURO "Ver mis grupos" (D5, id preservado para `DeleteAccountDialogUITests`) fija
        // `pendingViewGroups`. El `onDismiss` actúa YA con la hoja fuera: presenta el alert 2 (irreversible,
        // contenedor DISTINTO → sin carrera) o salta al tab Grupos + cierra Ajustes. INFORMA, jamás bloquea.
        .sheet(item: $deleteAccountScope, onDismiss: {
            // Defense-in-depth: captura el intent y resetea AMBOS flags ANTES de actuar (aunque sean
            // mutuamente excluyentes por construcción, evita un flag stale en un dismiss posterior).
            let goFinal = pendingDeleteAccountFinal
            let goViewGroups = pendingViewGroups
            let goExport = pendingLossExport == .deleteAccount
            pendingDeleteAccountFinal = false
            pendingViewGroups = false
            if goExport { pendingLossExport = nil }
            if goExport {
                exportEverythingBeforeLosingIt(returningTo: .deleteAccount)
            } else if goFinal {
                showDeleteAccountFinal = true
            } else if goViewGroups {
                // Selecciona el tab ANTES del dismiss (patrón de FullModeActivationView): el estado del
                // tab vive en el singleton SessionState y sobrevive al cierre del sheet de Ajustes.
                navigation.selectMainTab(.groups)
                dismiss()
            }
        }) { scope in
            let operation = deleteAccountScopeOperation
            DestructiveScopeSheet(config: .make(
                operation: operation,
                // La cuenta de Yala en las celdas con cuenta; sin ella (iCloud privado), su iCloud.
                cloudLabel: DestructiveScopeLogic.cloudLabel(for: operation, storageMode: CloudSyncFlags.storageMode),
                hasOutstandingDebt: scope.summary.hasOutstandingDebt,
                hasLegacyCloudKitFootprint: scope.summary.hasLegacyCloudKitFootprint,
                onConfirm: { pendingDeleteAccountFinal = true },
                onSecondary: { pendingViewGroups = true },
                // L20-8: solo la cuenta de la nube lo ofrece (lo decide `DestructiveScopeLogic.secondaryActions`).
                onExport: { pendingLossExport = .deleteAccount }))
        }
        .alert(L10n.Settings.deleteAccountFinalTitle, isPresented: $showDeleteAccountFinal) {
            Button(L10n.Settings.deleteAccountFinalAction, role: .destructive) {
                Task { await confirmAccountDeletion() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            // L20-10: el texto de su celda (en la cuenta de grupos con sesión privada, lo de este teléfono se queda).
            Text(deleteAccountFinalMessage)
        }
        .alert(L10n.Settings.deleteAccountErrorTitle, isPresented: $showDeleteAccountError) {
            Button(L10n.Settings.deleteAccountRetry) {
                Task { await confirmAccountDeletion() }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                AccountDeletionService.shared.acknowledgeFailure()
            }
        } message: {
            // iCloud privado (2026-11-19): si lo paró una migración a medias o unos cambios de grupos sin subir, no se tocó
            // nada y el texto es el de ese motivo en «Cerrar sesión» (terminar la migración, o volver a entrar). El de
            // siempre diría «intenta de nuevo en un momento».
            if deletionService.phase == .failed(step: .iCloudPrivateBlocked),
               let reason = deletionService.iCloudPrivateBlockReason {
                Text(SignOutBlockedCopy.message(for: reason))
            } else {
                Text(L10n.Settings.deleteAccountErrorMessage)
            }
        }
    }

    /// Como la app Ajustes: en una hoja ancha, la lista y el ajuste abierto a la vez (`ListDetailSplit`); en
    /// compacta (iPhone), la pila de siempre, la misma de antes de la fase 2. **No es el mismo split plegado**, y está
    /// medido (2026-09-29): con los ajustes presentados desde la lista del split, lo que un ajuste empuja por su cuenta
    /// no se empuja — el «+» de Categorías (`navigationDestination(isPresented:)`) no hacía nada, ni en iPhone ni en
    /// iPad. Una pila de verdad en cada forma lo evita. Redimensionar la hoja cambia de forma y vuelve a la lista.
    ///
    /// La hoja pide tamaño de página (`presentationSizing(.page)`): en iPhone es la hoja de siempre; en iPad, más
    /// ancha que la de antes (575 pt). Medido en el iPad Pro 13: unas veces ocupa la pantalla con lista y ajuste lado
    /// a lado y otras mide 810 pt y la lista flota sobre el ajuste (ticket
    /// `ipad-settings-sheet-size-depends-on-where-it-opens`).
    var body: some View {
        deleteAccountPresentations(signOutPresentations(settingsSheets(
            settingsContainer
                // UX 2.2 · L16-16: «Hacerlo ahora» del cierre de un tutorial, que vive dentro de esta pila.
                .environment(\.tutorialDoItNow, TutorialDoItNowAction { doTutorialNow($0) }))))
        // Sin tour de Ajustes ni tour Pro (opción B de Jürgen, 20-nov-2026): lo de Pro se enseña en «¡Listo! Tienes Pro».
        .task {
            // Como antes, ni en uitest ni en solo grupos.
            guard !UITestHooks.isActive, !isGroupsOnlyShell else { return }
            // Quien volvió por «Ya tengo una cuenta» con sus datos no ve los consejos de principiante.
            ReturningUserBeginnerTips.settleIfPending(context: modelContext)
        }
        // Card ulks: un aviso de integridad del shell (vaciado remoto, cambio de Apple ID, iCloud cambiado) cierra Ajustes
        // y sale después. Va en la raíz de la hoja, fuera de su pila: un empuje no la hace desaparecer.
        .modifier(ClosesForShellIntegrityNotice(navigation: navigation) { dismiss() })
        // Card p9q0 (13-nov-2026) · cerrar sesión, quitar los datos y eliminar la cuenta tienen su propia pantalla mientras
        // trabajan, por encima de Ajustes y de sus hojas: ya no se queda la fila girando con la lista navegable.
        .presentsSignOutProgress(removesDeviceData: exitInProgressRemovesDeviceData ?? signOutRowRemovesDeviceData)
        // Card 7e60 · cerrar sesión o borrar la cuenta en la nube cambian el almacén en caliente con esta hoja todavía
        // montada; al terminar de cerrarse, su contenido volvía a aparecer y leía el almacén soltado (Yala se cerraba).
        // Va fuera de todo lo que lee `modelContext` y dentro de `presentationSizing`, que es de la hoja.
        .detachesFromSwappedStore()
        .presentationSizing(.page)
    }

    /// Una pantalla de Ajustes. En ventana ancha se abre en la columna de detalle del split, junto a la lista; en
    /// compacta se empuja como siempre. La marca retira la lista si estaba superpuesta (iPad mini en vertical).
    @ViewBuilder
    private func destinationView(_ destination: ProfileDestination) -> some View {
        Group {
            switch destination {
            case .accounts:
                AccountsSettingsListView()
            case .categories:
                CategoriesSettingsListView()
            case .tags:
                TagsSettingsListView()
            case .themes:
                ThemeSettingsView()
            case .personalization:
                PersonalizationSettingsView()
            case .currency:
                CurrencySettingsView()
            case .appIcon:
                AppIconSettingsView()
            case .faceIDProtectionGuide:
                FaceIDProtectionGuideView()
            case .subscription:
                SubscriptionView(source: "profile")
            case .tips:
                TutorialsListView()
            case .faq:
                FAQView()
            case .notifications:
                NotificationsSettingsView()
            case .favorites:
                FavoritesListView(mode: .manage)
            case .budgets:
                BudgetsFavoritesSettingsView()
            case .userDataReset:
                UserDataResetView(onRequestCloseSettings: {
                    dismiss()
                })
            case .iCloudSync:
                iCloudSyncSettingsView()
            case .siriShortcuts:
                SiriShortcutsView()
            case .bankEmail:
                BankEmailForwardingView()
            case .bankNotices:
                BankNoticesView()
            case .aiPrivacy:
                AIPrivacySettingsView()
            case .comerciosEnComun:
                ComerciosEnComunAjustesView()
            case .conectaTuIA:
                ConectaTuIAView()
            case .recurringProposals:
                RecurringProposalsSettingsView(presentation: .pushed)
            case .permissions:
                PermissionsSettingsView()
            case .usageMode:
                UsageModeSettingsView(onLeaveSettings: { intents in leaveSettings(then: intents) })
            case .storageMode:
                // Paso 10 · el CTA de asociar cierra ESTE sheet y emite el intent: el sheet del
                // sign-in de Grupos tiene dueño único (`GroupsBackendInviteModifier`, anclado en
                // `ContentView`) y dos anchors ante el mismo observable es el bug de sign-out del
                // 2026-07-14 — UIKit no presenta dos veces y puede tumbar las dos cadenas. Misma
                // forma que los desenlaces de `YalaAccountView`: la vista pide, `ProfileView` cierra.
                StorageSettingsView(onAssociateGroupsAccount: {
                    dismiss()
                    // **Sin `sleep` de por medio, y es lo que hace seguro el gesto.** El intent va por
                    // el router porque el router RETIENE la cola mientras un nodo superior tape
                    // (`RouterConsumerGateLogic`, peek-first): si este sheet todavía no ha terminado
                    // de irse, el intent espera y se drena cuando el anchor quede libre. Un
                    // `Task { sleep 350 ms }` apostaba a un reloj —y el flag que enciende es BLOCKER
                    // de la matriz de readiness, así que una presentación que no monta deja el router
                    // muerto el resto de la sesión, sin `onDismiss` que rescate porque nunca se
                    // presentó. Es el modo de fallo de la regla (4) de Presentaciones.
                    RouterEntryGate.shared.submit(.presentGroupsSignIn(pendingJoin: ""))
                }, onFinishPendingICloudWipe: { notice in
                    // Revisión 2.3, decisión 57: terminar el borrado pendiente es la hoja que ya lo hace en el arranque,
                    // anclada en `ContentView`. Mismo molde que arriba: este sheet se cierra y el router retiene el aviso
                    // hasta que el anchor quede libre.
                    dismiss()
                    RouterEntryGate.shared.submit(.presentLateICloudMirrorNotice(notice))
                })
            case .yalaAccount:
                // §3.3.5: mapa/explainer del enlace privado ↔ nube. Los desenlaces disparan el @State
                // de ProfileView vía closures (dueño único de las hojas/observers/cover-root); "Volver a
                // iCloud" navega por su cuenta a `.storageMode`. «Cerrar sesión» es el MISMO toque que la
                // fila de Ajustes (`requestSignOut`), y el borrado recomputa el resumen D5 READ-ONLY. Desde
                // el paso 9 es la única puerta del borrado, así que hereda el bloqueo cruzado de la fila
                // retirada: con un cierre o un borrado en curso, el otro no arranca.
                YalaAccountView(
                    onSignOut: { requestSignOut() },
                    onDeleteAccount: {
                        deleteAccountScope = DeleteAccountScope(
                            summary: GroupService.shared.accountDeletionGroupsSummary())
                    },
                    signOutDisabled: signOutCoordinator.phase == .working || deletionService.phase == .working,
                    deleteDisabled: signOutCoordinator.phase != .idle || deletionService.phase == .working)
            }
        }
        .announcesShownInDetailColumn()
        // Con la lista al lado, el primer ajuste del detalle no lleva «‹»: la lista ya es la vuelta (UX 2.2 · L16-20).
        // Lo que ese ajuste empuje sí la lleva. El «‹» del sistema se oculta aquí; el propio de cada pantalla, con el
        // valor de entorno.
        //
        // **Y se oculta también en las pantallas que pintan su propio «‹»**: este modificador, por fuera, manda sobre
        // el `swipeBack()` de la pantalla, así que con `false` el del sistema volvía y salían dos «‹» (medido el
        // 2026-10-25 en Ajustes › Categorías, iPhone Duo cerrado: dos chevrons en la barra vertical).
        .navigationBarBackButtonHidden(isRootOfDetailColumn(destination) || paintsOwnBackButton(destination))
        .environment(\.settingsListIsAlongside, isRootOfDetailColumn(destination))
    }

    /// Las pantallas de Ajustes que pintan su propio «‹» (`YalaToolbarButton` y `swipeBack()`). Las demás usan el del
    /// sistema. Sin `default`: una pantalla nueva tiene que decidirlo aquí.
    private func paintsOwnBackButton(_ destination: ProfileDestination) -> Bool {
        switch destination {
        case .accounts, .categories, .tags, .themes, .personalization, .appIcon, .notifications, .budgets,
             .subscription, .tips, .faq, .siriShortcuts, .bankEmail, .bankNotices, .permissions, .usageMode:
            true
        case .currency, .favorites, .userDataReset, .faceIDProtectionGuide, .iCloudSync, .aiPrivacy, .comerciosEnComun,
             .storageMode, .conectaTuIA, .recurringProposals,
             .yalaAccount:
            false
        }
    }

    // MARK: - Header

    /// La cabecera de Ajustes es la tarjeta de perfil (decisión de Jürgen del 18-nov: «el perfil se muestra como
    /// tarjeta»): la misma de «Detalles personales», con el avatar, el color y el fondo elegidos, el nombre y «Yala Pro».
    /// Tocarla abre «Detalles personales», como «Editar perfil».
    private var profileHeader: some View {
        let style = ProfileStyleLogic.decode(appPreferences.userProfileStyle)
        let look = ProfileStyleLogic.cardLook(
            style: style, themeAccentHex: ProfileCardThemeColor.accentHex(theme.accent, colorScheme: colorScheme))
        return VStack(spacing: DS.Spacing.md) {
            Button {
                activeSheet = .personalDetails
            } label: {
                ProfileCardView(
                    look: look, name: appPreferences.userName, showsPro: showsProBadge, identifier: "profile_header_card"
                ) {
                    ProfileCardAvatar(appearance: .stored(appPreferences, photo: profileStorage.image), look: look)
                }
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // La lista de Ajustes no trae margen lateral para la cabecera: el de las secciones de debajo.
            .padding(.horizontal, DS.Spacing.lg)
            .accessibilityLabel(L10n.Accessibility.profile)
            // Dentro de la etiqueta de un botón el id de la tarjeta no llega al árbol: va en el botón.
            .accessibilityIdentifier("profile_header_card")

            Button(L10n.Profile.edit) {
                activeSheet = .personalDetails
            }
            .accessibilityIdentifier("profile_edit_button")
            .font(DS.Typography.label)
            .foregroundStyle(.primary)

        }
        .padding(.top, DS.Spacing.sm)
        // Sin el tinte dorado en degradado que llevaba detrás con Pro (UX 2.2 · L16-12): se veía como un rectángulo.
        .sheet(isPresented: $showUpgradeForVoice) {
            UpgradePromptSheet(feature: .voiceInput, context: .proFeature)
        }
        .sheet(isPresented: $showUpgradeForImage) {
            UpgradePromptSheet(feature: .imageInput, context: .proFeature)
        }
        .sheet(isPresented: $showUpgradeForInsights) {
            UpgradePromptSheet(feature: .smartInsightsAI, context: .proFeature)
        }
        .sheet(isPresented: $showUpgradeForChat) {
            UpgradePromptSheet(feature: .chatAssistant, context: .proFeature)
        }
    }

    // MARK: - Sections

    /// CTA «Activar Yala completo» para quien tiene la shell reducida a Grupos. Abre el flujo guiado
    /// (FullModeActivationView vía router), que enciende el eje 1 y con eso des-reduce la shell.
    /// Molde de `MoreView.activateFullYalaButton`.
    /// UX 2.2 · L19-15 (decisión de Jürgen, 2026-10-18): en solo grupos, la puerta al resto de Yala se DESTACA. Era una fila
    /// más sobre tarjeta blanca; ahora va rellena del color de la app (el mismo relleno que `YalaPrimaryButton`), con el
    /// texto en blanco. Sin degradado ni brillo.
    ///
    /// Card p0iu: quien eligió «Solo grupos» sobre Yala completo ve «Volver a Yala completo · Tus cuentas y registros te
    /// esperan», y el toque cierra Ajustes antes de pedir la vuelta: puede acabar sin hoja, cambiando la shell, y eso no se
    /// hace con Ajustes encima (molde de «Vaciar datos»). El router NO retiene este intent: es `ContentView` quien espera
    /// a que la hoja se haya ido (`beginReturnToFull`).
    private var returnEntry: UsageModeLogic.ReturnEntry {
        UsageModeLogic.returnEntry(hasPrivateSession: sessionState.hasPrivateSession)
    }

    private var activateFullYalaSection: some View {
        Button {
            if returnEntry == .comeBack {
                leaveSettings(then: [.presentFullModeActivation])
            } else {
                RouterEntryGate.shared.submit(.presentFullModeActivation)
            }
        } label: {
            HStack(spacing: DS.FormRow.iconSpacing) {
                Image(systemName: returnEntry == .comeBack ? "arrow.uturn.backward" : "sparkles")
                    .font(DS.Typography.label)
                    .foregroundStyle(theme.onAccent)
                    .frame(width: DS.FormRow.iconWidth, height: DS.FormRow.iconWidth)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(theme.onAccent.opacity(0.2))
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(returnEntry == .comeBack ? L10n.UsageMode.backTitle : L10n.Groups.Activate.title)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(theme.onAccent)

                    Text(returnEntry == .comeBack ? L10n.UsageMode.backSubtitle : L10n.Groups.Activate.subtitle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(theme.onAccent.opacity(0.85))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(DS.Typography.chevron)
                    .foregroundStyle(theme.onAccent.opacity(0.8))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.FormRow.paddingH)
            .padding(.vertical, DS.FormRow.paddingV)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(theme.accent, in: RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        .padding(.horizontal, DS.Spacing.lg)
        .accessibilityIdentifier("profile_activate_full_yala")
    }

    private var organizacionSection: some View {
        // Decisión 47 de la revisión 2.3 (B1): cada fila abre lo que dice. «Presupuestos» (que abría las estrellas del
        // Panel) pasa a Configurar Panel como «Presupuestos en el Panel», «Pagos planificados» (que cerraba Ajustes y te
        // dejaba en otra pestaña) sale, y «Favoritos» pasa a «Registros favoritos». El pie dice dónde quedó cada cosa.
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
        SectionBox(title: L10n.Settings.organization) {
            VStack(spacing: DS.Spacing.none) {
                // «Yala Pro» con el estado del plan, arriba de la primera sección (UX 2.2 · L17-1). Antes era
                // «Administrar suscripciones», la 14.ª fila, dentro de Seguridad, y no decía si eras Pro.
                settingsLink(ProfileDestination.subscription) {
                    settingsRowContent(
                        icon: "sparkles", title: L10n.Subscription.title,
                        subtitle: ProPresentation.settingsStatusLine, iconColor: .orange)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile_yala_pro")
                SubsectionDivider()
                profileRow(
                    icon: "creditcard.fill", title: L10n.Settings.accounts, iconColor: DS.Semantic.successForeground,
                    destination: .accounts)
                    .accessibilityIdentifier("profile_accounts")
                SubsectionDivider()
                profileRow(
                    icon: "tag.fill", title: L10n.Settings.categories, iconColor: .orange,
                    destination: .categories)
                    .accessibilityIdentifier("profile_categories")
                SubsectionDivider()
                profileRow(
                    icon: "number", title: L10n.Settings.tags, iconColor: .purple,
                    destination: .tags)
                    .accessibilityIdentifier("profile_tags")
                SubsectionDivider()
                profileRow(
                    icon: "star.fill", title: L10n.Lote23Chico.favoriteRecords, iconColor: .yellow,
                    destination: .favorites)
                    .accessibilityIdentifier("profile_favorites")
                // «Pagos que se repiten» (lote 5 de 2.3): el interruptor de las propuestas y lo descartado, donde lo pone
                // la definición. La tarjeta y el pie de Pagos planificados siguen abriendo la misma pantalla.
                SubsectionDivider()
                profileRow(
                    icon: "repeat", title: PagosRecurrentesText.settingsTitle, iconColor: .teal,
                    destination: .recurringProposals)
                    .accessibilityIdentifier("profile_recurring_proposals")
            }
        }
            Text(L10n.Lote23Chico.organizationFooter)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DS.Spacing.sm)
                .accessibilityIdentifier("profile_organization_footer")
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private var preferenciasSection: some View {
        SectionBox(title: L10n.Settings.preferences) {
            VStack(spacing: DS.Spacing.none) {
                // «Cómo usas Yala» (card p0iu, entrada A): la primera, y en los dos modos — el mismo sitio sirve para ir y
                // para volver. El subtítulo dice el modo de ahora.
                settingsLink(ProfileDestination.usageMode) {
                    settingsRowContent(
                        icon: "square.grid.2x2.fill", title: L10n.UsageMode.rowTitle,
                        // Decisión 48 (F1): con «Solo gastos» encendido la fila dice el modo entero.
                        subtitle: isGroupsFocusedShell
                            ? L10n.UsageMode.groupsOnlyTitle
                            : (sessionState.isExpensesOnlyMode
                                ? L10n.Lote23Chico.fullExpensesOnly : L10n.UsageMode.fullTitle),
                        iconColor: theme.accent)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile_usage_mode")
                SubsectionDivider()
                // Personalización (formato, calendario, modo solo-gastos…) es de
                // finanzas personales: oculta en solo-grupos.
                if !isGroupsOnlyShell {
                    profileRow(
                        icon: "slider.horizontal.3", title: L10n.Settings.personalization,
                        iconColor: .indigo, destination: .personalization)
                    .accessibilityIdentifier("profile_personalization")
                    SubsectionDivider()
                }
                // Notificaciones: universal (los grupos generan avisos).
                profileRow(
                    icon: "bell.fill", title: L10n.Settings.notifications, iconColor: .red,
                    destination: .notifications)
                .accessibilityIdentifier("profile_notifications")
                // Divisa/tasas e Icono de app: ocultos en solo-grupos (formato queda en
                // defaults: 2 decimales + símbolo de la moneda del grupo).
                if !isGroupsOnlyShell {
                    SubsectionDivider()
                    profileRow(
                        icon: "dollarsign.circle.fill", title: L10n.Settings.currencyAndExchange,
                        iconColor: DS.Semantic.successForeground, destination: .currency
                    )
                    .accessibilityIdentifier("profile_currency")
                    SubsectionDivider()
                    profileRow(
                        icon: "app.fill", title: L10n.Settings.appIcon,
                        iconColor: .blue, destination: .appIcon)
                    .accessibilityIdentifier("profile_app_icon")
                }
                SubsectionDivider()
                profileRow(
                    icon: "paintpalette.fill", title: L10n.Settings.theme, iconColor: .pink,
                    destination: .themes)
                .accessibilityIdentifier("profile_theme")
                // D23: «Siri y Atajos» es una preferencia de cómo registras, no seguridad. Registra gastos personales: fuera
                // de alcance en solo-grupos.
                if !isGroupsOnlyShell {
                    SubsectionDivider()
                    profileRow(
                        icon: "mic.badge.plus", title: L10n.ArreglosFinde23.siriShortcutsRow,
                        iconColor: .blue, destination: .siriShortcuts)
                    .accessibilityIdentifier("profile_siri_shortcuts")
                    // Avisos del banco (2.3, B2): registran gastos personales desde Atajos; fuera en solo-grupos, como Siri.
                    SubsectionDivider()
                    profileRow(
                        icon: "bell.badge.fill", title: L10n.CapturaAtajoParte2.Bank.rowTitle,
                        iconColor: .teal, destination: .bankNotices)
                    .accessibilityIdentifier("profile_bank_notices")
                }
                // Correo del banco (2.3): exige los datos en la nube con sesión. Registra gastos personales: fuera en
                // solo-grupos (lo decide `BankEmailEntryLogic`).
                if showsBankEmailRow {
                    SubsectionDivider()
                    profileRow(
                        icon: "envelope.badge.fill", title: L10n.BankEmail.title,
                        iconColor: .indigo, destination: .bankEmail)
                    .accessibilityIdentifier("profile_bank_email")
                }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }


    private var datosSection: some View {
        SectionBox(title: L10n.Settings.data) {
            VStack(spacing: DS.Spacing.none) {
                // §3.2: orden de DATOS = Exportar → Importar → "Dónde viven tus datos" → Vaciar (escalera
                // de gravedad). La fila "Tu cuenta de Yala" ya NO vive aquí (movida a la subsección "Tu
                // cuenta" de Seguridad). Exportar: personal (wizard con filtros) o SOLO-GRUPOS (D6 §3.3.6 —
                // el builder de grupos vive; el solo-grupos legado exporta directo, sin el wizard personal
                // que exigiría seleccionar una cuenta). Primera fila ⇒ sin divisor arriba.
                Button {
                    activeSheet = isGroupsOnlyShell ? .groupsExport : .exportWizard
                } label: {
                    // L20-4: «Exportar registros · Para Excel o Google Sheets». En solo grupos exporta los grupos, no
                    // registros: conserva «Exportar datos» con el mismo subtítulo (el archivo también se abre ahí).
                    // Lote 10 de las mejoras necesarias 2.3 (D4 de la zona 40): apagada, la fila dice por qué en su
                    // subtítulo, a la vista. Antes salía gris con «Para Excel o Google Sheets» y el motivo solo lo
                    // oía VoiceOver, en la pista; con el motivo en la etiqueta, la pista ya no se repite.
                    settingsRowContent(
                        icon: "square.and.arrow.up.fill",
                        title: isGroupsOnlyShell ? L10n.Settings.exportData : L10n.UXL20D.exportRecordsRow,
                        subtitle: isExportEnabled ? L10n.Settings.exportDataSubtitle : exportDisabledHint,
                        iconColor: .mint
                    )
                    .opacity(isExportEnabled ? 1.0 : 0.5)
                }
                .disabled(!isExportEnabled)
                .buttonStyle(.plain)

                // Importar opera sobre transacciones personales: oculto en solo-grupos.
                if !isGroupsOnlyShell {
                    SubsectionDivider()
                    Button {
                        activeSheet = .importIntro
                    } label: {
                        settingsRowContent(
                            icon: "tray.and.arrow.down.fill", title: L10n.Settings.importData,
                            iconColor: .blue)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile_import")
                }

                // La fila "iCloud" se oculta en Modo Nube (`.cloud`): `iCloudSyncSettingsView` mentiría
                // (el store personal ya no lo espeja el mirror). Cada bloque condicional lleva su divisor
                // arriba ⇒ nunca queda un divisor colgante si una fila anterior se oculta.
                // UX 2.2 · L19-15 (decisión de Jürgen, 2026-10-18): en solo grupos, tampoco. No hay datos personales que
                // sincronizar, y la fila hablaba de iCloud a quien no sabía dónde estaban sus grupos.
                if CloudSyncFlags.storageMode != .cloud && !isGroupsFocusedShell {
                    SubsectionDivider()
                    profileRow(
                        icon: "icloud.fill",
                        title: L10n.iCloud.title,
                        iconColor: .blue,
                        destination: .iCloudSync
                    )
                }

                // §3.2: "Dónde viven tus datos" (antes "Almacenamiento"; key `storage.title` renombrada).
                // Modo Nube (I14): exige backend configurado, abierto en los dos schemes desde D-R1 paso 1
                // ⇒ hoy en producción lo que mantiene la fila oculta es el flag remoto (percent 0), no
                // `isConfigured`. DIFERIDOS #34: el flag remoto gatea solo la ENTRADA — un usuario
                // "engaged" conserva la fila SIEMPRE.
                // Paso 10 (2026-09-11): y una cuenta de grupos que soltar la conserva también. Detrás de
                // esta fila vive la ÚNICA superficie desde la que se suelta esa cuenta, y Grupos va por su
                // propio flag: sin este término, bajar el kill de la nube dejaba la cuenta puesta y sin
                // puerta. El criterio es el MISMO que dibuja el botón «Desasociar» y sale de la misma
                // lectura (`GroupsAssociationPresence`) — leerlo dos veces es cómo divergen, y divergían.
                // Quien decide qué se ofrece DENTRO bajo el kill es `offersCloudMigrationEntry`, en
                // `StorageSettingsView` — abrir la fila no abre la migración.
                //
                // UX 2.2 · L19-15: en solo grupos la fila no sale (opción 1 de
                // `groups-only-session-storage-screen-says-data-lives-in-icloud`). Su pantalla decía «tus datos viven en
                // tu iCloud privado» a quien no tiene datos personales, y su sección de Grupos es `.notApplicable` ahí, así
                // que no se pierde la puerta de desasociar: en solo grupos soltar la cuenta es «Cerrar sesión».
                if !isGroupsFocusedShell, StorageRowGateLogic.isVisible(
                    isConfigured: CloudBackendConfig.isConfigured,
                    remoteEnabled: CloudRemoteFlags.cloudModeEnabled,
                    isEngaged: StorageRowGateLogic.isEngaged(
                        persistedMode: StorageModePersistence.read(),
                        uiState: CloudMigrationController.shared?.uiState ?? .idle),
                    hasGroupsAccountToDetach: GroupsAssociationPresence.offersDetach(
                        hasCompletedOnboarding: appPreferences.hasCompletedOnboarding)
                ) {
                    SubsectionDivider()
                    settingsLink(ProfileDestination.storageMode) {
                        settingsRowContent(
                            icon: "externaldrive.badge.icloud",
                            title: L10n.Storage.title,
                            subtitle: dataLocationSubtitle,
                            iconColor: .indigo)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("storage_settings_row")
                }

                // Vaciar mis datos — SIEMPRE al final (lo más irreversible de la sección).
                SubsectionDivider()
                settingsLink(ProfileDestination.userDataReset) {
                    // Fase 1 (§3.2): "arrow.counterclockwise" (volver al estado inicial);
                    // "trash" queda reservado a "Eliminar mi cuenta". `.red` es color de
                    // sistema (adapta a Dark Mode) → sin marcador A11Y-DM.
                    settingsRowContent(
                        icon: "arrow.counterclockwise", title: L10n.Settings.wipeData,
                        subtitle: wipeRowSubtitle, iconColor: .red)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile_security_reset_data")
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    /// D23 (decisión de Jürgen, 2026-10-23, opción B): «Seguridad y cuenta» se parte en dos bloques que dicen lo que tienen.
    /// Aquí solo lo que protege y controla —Face ID, Permisos, Privacidad y datos IA—; la cuenta va en `cuentaSection`,
    /// «Siri y Atajos» en Preferencias y «Valorar / Recomendar Yala» al final de «¿Necesitas ayuda?».
    private var seguridadSection: some View {
        SectionBox(title: L10n.Settings.security) {
            VStack(spacing: DS.Spacing.none) {
                profileRow(
                    icon: "faceid",
                    title: L10n.Settings.faceIDProtection,
                    iconColor: DS.Semantic.successForeground,
                    destination: .faceIDProtectionGuide)
                    .accessibilityIdentifier("profile_security_faceid")
                SubsectionDivider()
                // UX 2.2 · L16-14: una pantalla propia con el estado de cada permiso. Antes saltaba a Configuración de iOS
                // con el mismo chevron que las pantallas de dentro, sin avisar.
                profileRow(
                    icon: "lock.shield.fill", title: L10n.Settings.permissions,
                    iconColor: .blue, destination: .permissions)
                .accessibilityIdentifier("profile_permissions")
                // Privacidad IA (chat): ligada a finanzas personales. En solo-grupos el upgrade fluye por
                // "Activar Yala completo".
                if !isGroupsOnlyShell {
                    SubsectionDivider()
                    profileRow(
                        icon: "hand.raised.fill", title: L10n.Settings.aiPrivacy,
                        iconColor: .indigo, destination: .aiPrivacy)
                    .accessibilityIdentifier("profile_ai_privacy")
                    // «Comercios en común» (2.3): la salida permanente de aportar a la lista anónima. Personal, como la de IA.
                    SubsectionDivider()
                    profileRow(
                        icon: "person.3.fill", title: L10n.ComerciosEnComun.titulo,
                        iconColor: .teal, destination: .comerciosEnComun)
                    .accessibilityIdentifier("profile_comercios_comun")
                }
                #if DEBUG
                if Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true {
                    SubsectionDivider()
                    devProToggleRow
                    SubsectionDivider()
                    devSeedDataRow
                }
                #endif
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    /// D23 · «Tu cuenta», su propio bloque (antes una subsección al final de la seguridad). Sale solo si tiene alguna fila:
    /// «Tu cuenta de Yala» con sesión backend viva y «Cerrar sesión» cuando no se fue a su tarjeta propia (L20-6).
    private var showsAccountSection: Bool {
        showsConectaTuIARow || showsYalaAccountRow || !signOutRowRemovesDeviceData
    }

    /// «Tu IA» («Conecta tu IA», 2.3, opción C): junto a «Tu cuenta de Yala», también sin la cuenta (su página dice qué
    /// falta). Fuera en la vista de solo grupos: el conector lee las finanzas personales.
    private var showsConectaTuIARow: Bool {
        !isGroupsOnlyShell
    }

    /// Bajo «Tu IA» va «Tu cuenta de Yala» o «Cerrar sesión» (si no se fue a su tarjeta del final): entonces lleva línea.
    private var conectaTuIAHasARowBelow: Bool {
        showsYalaAccountRow || !signOutRowRemovesDeviceData
    }

    private var cuentaSection: some View {
        SectionBox(title: L10n.Settings.accountSubsectionTitle) {
            VStack(spacing: DS.Spacing.none) {
                // §3.2: «Tu cuenta de Yala →» (mapa/explainer, §3.3.5) — SOLO con sesión backend viva. Desde el paso 9
                // es también la puerta de «Eliminar mi cuenta»; «Cerrar sesión» sigue debajo.
                if showsConectaTuIARow {
                    settingsLink(ProfileDestination.conectaTuIA) {
                        settingsRowContent(
                            icon: "sparkles",
                            title: L10n.ConectaTuIA.title,
                            subtitle: L10n.ConectaTuIA.rowSubtitle,
                            iconColor: .purple)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile_conecta_tu_ia")
                    if conectaTuIAHasARowBelow { SubsectionDivider() }
                }
                if showsYalaAccountRow {
                    settingsLink(ProfileDestination.yalaAccount) {
                        settingsRowContent(
                            icon: "person.crop.circle.badge.checkmark",
                            title: L10n.Settings.yalaAccountRowTitle,
                            subtitle: L10n.Settings.yalaAccountRowSubtitle,
                            iconColor: .indigo)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile_yala_account")
                }
                // H4 + paso 9: «Cerrar sesión» — SIEMPRE al final, UNA fila y el mismo verbo en las celdas CON cuenta de
                // Yala (ADR 2026-09-09, §6: «dos botones y nada más»), sin subtítulo: el detalle de qué se borra y qué
                // queda vive en la hoja de alcance, que nombra su celda. «Eliminar mi cuenta» ya no está aquí: vive
                // dentro de «Tu cuenta de Yala» (a dos toques), como pide la App Store 5.1.1(v).
                // UX 2.2 · L20-6: sin cuenta de Yala la fila se va a su propia tarjeta, al final de Ajustes.
                if !signOutRowRemovesDeviceData {
                    if showsYalaAccountRow { SubsectionDivider() }
                    signOutRow
                }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    #if DEBUG
    private var devProToggleRow: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "sparkles")
                .font(DS.Typography.subheadline).fontWeight(.medium)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.orange) // DS-OK: decorative section accent
                )

            Text("Simular Pro")
                .font(DS.Typography.body)
                .foregroundStyle(.primary)

            Spacer()

            Toggle("Simular Pro", isOn: Binding(
                get: { StoreKitManager.shared.devForceProTier },
                set: { _ in StoreKitManager.shared.toggleDevProTier() }
            ))
            .labelsHidden()
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
    }

    private var devSeedDataRow: some View {
        Button {
            if seedService.hasSeeded {
                showSeedConfirmation = true
            } else {
                Task { await seedService.seed(in: modelContext) }
            }
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: seedService.hasSeeded ? "arrow.clockwise" : "square.and.arrow.down.fill")
                    .font(DS.Typography.subheadline).fontWeight(.medium)
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(seedService.hasSeeded ? Color.orange : Color.teal)
                    )

                Text(seedService.hasSeeded ? "Recargar datos de prueba" : "Cargar datos de prueba")
                    .font(DS.Typography.body)
                    .foregroundStyle(.primary)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.FormRow.paddingV)
        }
        .buttonStyle(.plain)
        .alert("¿Recargar datos de prueba?", isPresented: $showSeedConfirmation) {
            Button("Cancelar", role: .cancel) {}
            Button("Recargar", role: .destructive) {
                Task { await seedService.reset(in: modelContext) }
            }
        } message: {
            Text("Se eliminarán todos los datos existentes y se cargarán datos de prueba nuevos.")
        }
        .sheet(isPresented: $showSeedProgress) {
            devSeedProgressSheet
        }
        .onChange(of: seedService.isSeeding) { _, newValue in
            showSeedProgress = newValue
        }
    }

    private var devSeedProgressSheet: some View {
        VStack(spacing: DS.Spacing.xl) {
            Spacer()

            Image(systemName: "cylinder.split.1x2.fill")
                .font(.system(size: 48)) // A11Y-DT: debug-only seed progress view
                .foregroundStyle(DS.Semantic.imageAccent)

            Text("Generando datos de prueba")
                .font(DS.Typography.headline)

            VStack(spacing: DS.Spacing.sm) {
                ProgressView(value: seedService.progress)
                    .tint(DS.Semantic.imageAccent)

                Text(seedService.stepLabel)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, DS.Spacing.xxxl)

            Text("\(Int(seedService.progress * 100))%")
                .font(DS.Typography.headline)
                .foregroundStyle(.secondary)
                .monospacedDigit()

            Spacer()
        }
        .interactiveDismissDisabled()
        .presentationDetents([.medium])
    }
    #endif

    private var ayudaSection: some View {
        SectionBox(title: L10n.Settings.help) {
            VStack(spacing: DS.Spacing.none) {
                // Tutoriales: el catálogo es de finanzas personales (no hay tutorial de
                // grupos) → oculto en solo-grupos.
                if !isGroupsOnlyShell {
                    profileRow(
                        icon: "book.fill", title: L10n.Settings.tutorials,
                        iconColor: .electricIndigo, destination: .tips)
                    .accessibilityIdentifier("profile_help_tutorials")
                    SubsectionDivider()
                }
                profileRow(
                    icon: "questionmark.circle.fill", title: L10n.Settings.faq,
                    iconColor: .orange, destination: .faq)
                SubsectionDivider()
                // Volver a ver las Novedades de esta versión (UX 2.2 · L5-15): cerrada la hoja, no había forma.
                if let whatsNew = WhatsNewConfig.current(version: Self.appVersion) {
                    Button {
                        showWhatsNewSheet = true
                    } label: {
                        settingsRowContent(
                            icon: "sparkles", title: L10n.Settings.whatsNew,
                            iconColor: .pink)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile_help_whats_new")
                    .sheet(isPresented: $showWhatsNewSheet) {
                        WhatsNewSheet(features: whatsNew.features, version: whatsNew.version) {
                            showWhatsNewSheet = false
                        }
                    }
                    SubsectionDivider()
                }
                Button {
                    showSupportSheet = true
                } label: {
                    settingsRowContent(
                        icon: "envelope.fill", title: L10n.Settings.contact,
                        iconColor: .teal)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile_help_contact")
                .sheet(isPresented: $showSupportSheet) {
                    SupportFormSheet()
                }
                // D23: «Valorar» y «Recomendar» cierran «¿Necesitas ayuda?»; bajo «Seguridad» no decían lo que eran.
                SubsectionDivider()
                // UX 2.2 · L16-15: «Valorar Yala» abre «Escribir una reseña» en la App Store. `requestReview()` lo decide
                // Apple (unas pocas veces al año) y casi siempre el toque no hacía nada.
                Button {
                    openURL(AppStoreLinks.writeReviewURL)
                } label: {
                    settingsRowContent(
                        icon: "star.bubble.fill", title: L10n.Settings.rateApp,
                        iconColor: .yellow)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile_rate_app")
                SubsectionDivider()
                // Y «Recomendar Yala» comparte el enlace de la App Store, que es la otra mitad de lo que la fila decía.
                ShareLink(item: AppStoreLinks.listingURL, message: Text(L10n.UXL15.recommendMessage)) {
                    settingsRowContent(
                        icon: "square.and.arrow.up.fill", title: L10n.UXL15.recommendYala,
                        iconColor: .green)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile_recommend_app")
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private var legalSection: some View {
        SectionBox(title: L10n.Settings.legal) {
            VStack(spacing: DS.Spacing.none) {
                // UX 2.2 · L16-19: dentro de Yala, en la hoja de Safari con «Listo». Con `openURL` se acababa en Safari y
                // la vuelta era el «◂ Yala» de la barra de estado.
                Button {
                    legalPage = InAppWebPage(url: AppConstants.privacyURL)
                } label: {
                    settingsRowContent(
                        icon: "hand.raised.fill", title: L10n.Settings.privacy,
                        iconColor: .gray)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile_legal_privacy")
                SubsectionDivider()
                Button {
                    legalPage = InAppWebPage(url: AppConstants.termsURL)
                } label: {
                    settingsRowContent(
                        icon: "doc.text.fill", title: L10n.Settings.terms,
                        iconColor: .gray)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile_legal_terms")
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .inAppSafari($legalPage)
    }


    // MARK: - Reference Builder

    private func profileRow(
        icon: String,
        title: String,
        iconColor: Color = .gray,
        destination: ProfileDestination
    ) -> some View {
        settingsLink(destination) {
            settingsRowContent(icon: icon, title: title, iconColor: iconColor)
        }
        .buttonStyle(.plain)
    }

    private func settingsRowContent(
        icon: String,
        title: String,
        subtitle: String? = nil,
        iconColor: Color = .gray,
        textColor: Color = .primary,
        showSpinner: Bool = false
    ) -> AnyView {
        // `AnyView` por la misma razón que `settingsLink`: cada fila nombraba este tipo y la primera apertura de Ajustes
        // lo descifraba una vez por fila (card YALA-IOS-G).
        AnyView(settingsRowLayout(
            icon: settingsRowIcon(icon: icon, iconColor: iconColor),
            labels: VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(title)
                    .font(DS.Typography.body)
                    .foregroundStyle(textColor)

                if let subtitle {
                    Text(subtitle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            },
            accessory: settingsRowAccessory(showSpinner: showSpinner)
        )
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
        .contentShape(Rectangle()))
    }

    /// Con texto de accesibilidad el icono va encima del título, que se queda con el ancho de la fila: a su lado los
    /// títulos de una palabra se partían por sílabas («Personaliza-ción», «Notificacio-nes»; lote 05 de 2.3, zona 40
    /// P7). El icono se queda: si sobra con esos tamaños es otra decisión (G1 de la revisión). A tamaño normal, la fila
    /// de siempre.
    @ViewBuilder
    private func settingsRowLayout<Icon: View, Labels: View, Accessory: View>(
        icon: Icon, labels: Labels, accessory: Accessory
    ) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                icon
                HStack(spacing: DS.Spacing.md) {
                    labels
                    Spacer()
                    accessory
                }
            }
        } else {
            HStack(spacing: DS.Spacing.md) {
                icon
                labels
                Spacer()
                accessory
            }
        }
    }

    @ViewBuilder
    private func settingsRowIcon(icon: String, iconColor: Color) -> some View {
        // Conditionally show colored or plain icons based on setting
        if effectiveColorfulIcons {
            // iOS-style colored icon with rounded square background
            Image(systemName: icon)
                .font(DS.Typography.subheadline).fontWeight(.medium)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(iconColor)
                )
                .accessibilityHidden(true)
        } else {
            // Plain icon without background
            Image(systemName: icon)
                .font(DS.Typography.body)
                .foregroundStyle(.primary)
                .frame(width: 28)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func settingsRowAccessory(showSpinner: Bool) -> some View {
        // H-2026-07-18-6: spinner inline en la fila mientras el cierre de sesión trabaja
        // (reemplaza el chevron — el resto de filas conservan el chevron por default false).
        if showSpinner {
            ProgressView()
                .controlSize(.small)
        } else {
            Image(systemName: "chevron.right")
                .font(DS.Typography.labelSmall.weight(.medium))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }

}

#Preview {
    ProfileView()
        .environment(SceneNavigation())
        .previewAppPreferences()
}
