//
//  LateICloudMirrorNoticeView.swift
//  Yala
//
//  Paso 4 del rediseño de sesiones · **el aviso del espejo que llega TARDE.**
//
//  El hueco lo encontró Jürgen el 2026-09-09, y es el bug del ticket por la puerta de atrás: quien elige
//  privado sin poder validar iCloud sigue en local —correcto, no poder preguntar nunca bloquea— pero el
//  día que su espejo puede sincronizar le baja el histórico viejo encima de lo que acaba de crear, sin
//  decirle nada. La validación no desapareció: se aplazó, y esto es su cobro.
//
//  **Es una PANTALLA y no dos alerts encadenados, y eso es una corrección de la review adversarial del
//  2026-09-10.** La primera versión eran dos `.alert` colgados del mismo anchor de `ContentView`, con el
//  botón destructivo del primero encendiendo el segundo. Tres cosas iban mal y las tres se van con la
//  pantalla:
//
//   1. **Los dos `.alert` compiten por el mismo anchor.** El molde que su propio comentario citaba
//      (`UserDataResetView`) encadena sheet → alert **por su `onDismiss`**, y un `.alert` no tiene
//      `onDismiss`. Si UIKit descartaba el segundo, `showLateICloudWipeConfirm` se quedaba en `true` para
//      siempre — y como es blocker de la matriz de readiness, el router no volvía a drenar NADA en toda la
//      sesión (avisos de bandeja, paywall, invitaciones): un brick silencioso que solo se arreglaba
//      matando la app.
//   2. **El botón anulaba el `presenting:` del alert que lo contenía**, dejando sus builders sin dato a
//      mitad del desmontaje.
//   3. **El borrado no tenía dónde enseñarse.** Entre «sí, borra» y el final pasan decenas de segundos y
//      la app no mostraba nada; si fallaba, tampoco. La puerta del Welcome sí tiene su fase `.wiping` y su
//      `.wipeFailed`: la asimetría era del mismo flujo consigo mismo.
//
//  Fases, no presentaciones anidadas — el mismo criterio que `WelcomePrivateICloudGateView`, con el que
//  comparte todo el copy: son el mismo hecho contado en dos momentos.
//
//  **Dos salidas y no tres, y no es una salida perdida.** El aviso de la puerta ofrece «restaurar» como
//  tercer camino porque allí los datos NO están todavía en el dispositivo; aquí el espejo ya los está
//  trayendo, así que «son míos» y «déjalo así» son literalmente el mismo desenlace. Pedirle a alguien que
//  distinga dos botones que hacen lo mismo es peor que darle uno. La salida por defecto es la que NO
//  destruye: decisión de Jürgen del 2026-09-10 —«déjalo así», los dos corpus conviven, ahora avisado—.
//  Lo que este ticket arregla no es que convivan: es que convivieran **en silencio**.
//
//  **Y un borrado que falla no es UNO** (ticket `late-icloud-notice-exit-after-a-failed-wipe-leaves-the-blind-resume-armed`).
//  Antes de la zona de iCloud no se tocó nada: `.failed`, se desarma y el aviso vuelve. Después, la zona ya no está y lo
//  del teléfono sí: `.leftHalfway`, que lo dice y deja elegir. Hasta el 2026-09-26 los dos caían en `.failed`, cuyo copy
//  («Tus datos siguen en iCloud, intactos») era falso en el segundo, y salir dejaba el arm puesto: el arranque siguiente
//  terminaba el borrado a ciegas sobre quien acababa de decir «déjalo así».
//

import SwiftUI

struct LateICloudMirrorNoticeView: View {

    /// El aviso de siempre (con sus cifras) o el borrado que quedó a medias.
    let notice: LateICloudNotice
    /// «Déjalo así»: los dos corpus conviven. Retira el testigo — la persona ya decidió.
    var onKeep: () -> Void
    /// Borrar el corpus viejo de iCloud y lo que el espejo bajó. `nil` si fue bien.
    var performWipe: @MainActor () async -> String?
    /// El borrado terminó bien: `ContentView` reabre el onboarding.
    var onWiped: () -> Void

    @State private var phase: Phase
    /// El alcance del borrado pendiente al abrir desde Ajustes. Un fallo con los cambios de grupos sin subir desarma el
    /// borrado y con él su alcance, y el reintento rearmaría sin alcance: `.handover`, que purga los grupos que el alcance
    /// apuntado conservaba (review adversarial de la decisión 57). `runPhase` lo devuelve al rearmar.
    private let scopeAtOpen: ICloudWipeScope?
    /// ¿Terminar se lleva también los grupos de este dispositivo? Lo dice el «¿seguro?» de sin empezar.
    private let finishPurgesGroups: Bool
    @Environment(\.dismiss) private var dismiss

    /// La fase inicial la decide QUÉ se presenta, no la vista al montarse: el borrado a medias empieza en su pantalla.
    init(notice: LateICloudNotice,
         onKeep: @escaping () -> Void,
         performWipe: @escaping @MainActor () async -> String?,
         onWiped: @escaping () -> Void) {
        self.notice = notice
        self.onKeep = onKeep
        self.performWipe = performWipe
        self.onWiped = onWiped
        switch notice {
        case .corpus: _phase = State(initialValue: .notice)
        case .wipeLeftHalfway: _phase = State(initialValue: .leftHalfway)
        case .wipeCancelledInCloud: _phase = State(initialValue: .cancelledInCloud)
        case .finishArmedWipe: _phase = State(initialValue: .confirmingArmedFinish)
        case .finishHalfwayWipe: _phase = State(initialValue: .confirmingFinish)
        }
        scopeAtOpen = notice.finishesFromSettings ? StorageModePersistence.icloudCorpusWipeScope() : nil
        finishPurgesGroups = notice == .finishArmedWipe
            && LateICloudNotice.finishingPendingWipePurgesGroups(leftHalfway: false)
    }

    private enum Phase: Equatable {
        /// `.failed` es el fallo ANTES de la zona de iCloud: nada se tocó y su copy lo dice.
        case notice, confirming, wiping, failed
        /// El fallo DESPUÉS de la zona: iCloud ya se borró y el teléfono no. También es la fase con la que abre la hoja
        /// cuando el arranque encuentra un borrado a medias.
        case leftHalfway
        /// El «¿seguro?» de «Terminar de borrar». Puede llegar días después del fallo, y se lleva también lo creado
        /// entretanto: un toque no basta (review adversarial del 2026-09-26).
        case confirmingFinish
        /// El «¿seguro?» de «Terminar de borrar y empezar de cero» desde Ajustes, con el borrado armado sin empezar
        /// (revisión 2.3, decisión 57): se va lo de este dispositivo Y lo de iCloud. «Mantener» cierra sin tocar el arm.
        case confirmingArmedFinish
        /// El borrado no corrió: quedan cambios de grupos sin subir (ticket
        /// `fresh-start-wipe-kills-unsent-group-writes-silently`). Nada se tocó.
        case groupsPending(CloudSessionSignOut.FreshStartGroupsBlock)
        /// El «¿seguro?» de «Empezar de cero y perderlos» (ticket
        /// `fresh-start-has-no-way-out-when-group-writes-can-never-upload`): solo desde un `.groupsPending` cuyo motivo
        /// ofrece la salida, con el mismo bloqueo dentro para volver a él sin re-medir.
        case confirmingGroupsLoss(CloudSessionSignOut.FreshStartGroupsBlock)
        /// Un borrado de iCloud que la persona pidió se canceló al activar la nube (ticket
        /// `late-wipe-arm-is-dropped-silently-when-the-device-moves-to-the-cloud`). Solo informa: el borrado ya se retiró
        /// en el arranque, y en la nube no hay nada que ofrecer terminar —se llevaría los datos de la cuenta—.
        case cancelledInCloud
    }

    var body: some View {
        NavigationStack {
            // Si cabe, se ve como siempre; si no (texto muy grande, iPhone pequeño, alemán), se desplaza y los dos botones
            // se alcanzan. Sin el scroll quedaban fuera de la pantalla y la persona no podía decidir (YAL-79).
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: DS.Spacing.xl) {
                        Spacer(minLength: DS.Spacing.lg)
                        content
                        Spacer()
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .yalaScreenBackground(.subtle)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // En el aviso y su «¿seguro?», el cierre por la barra significa lo mismo que «déjalo así»: la
                    // persona vio el aviso y no pidió borrar nada. Tras un fallo o en grupos pendientes es «luego» (abajo).
                    // **Desaparece durante el borrado**, que no admite abandono.
                    if phase != .wiping {
                        YalaToolbarTextButton(L10n.Action.close) {
                            // Desde «faltan cambios de grupos» —y su «¿seguro?»— la barra hace lo mismo que «Dejarlo por
                            // ahora»: desarma y CONSERVA el testigo, para que el aviso vuelva a preguntar. `onKeep` lo
                            // retiraba, y los dos controles salían al mismo sitio con efectos distintos (review del
                            // 2026-09-26).
                            if isGroupsPending {
                                leaveGroupsPending()
                            } else if phase == .cancelledInCloud {
                                // El aviso del borrado cancelado en la nube solo informa: `onKeep` retiraría un testigo
                                // que no es suyo.
                                dismiss()
                            } else if phase == .failed || phase == .leftHalfway || phase == .confirmingFinish
                                        || phase == .confirmingArmedFinish {
                                // Tras un fallo la barra es «luego», como «Dejarlo por ahora»: el arm ya se retiró al
                                // entrar en la fase, y `onKeep` retiraría el testigo y el aviso no volvería a preguntar
                                // (ticket `late-icloud-notice-exit-after-a-failed-wipe-leaves-the-blind-resume-armed`).
                                // A medias, además, la pantalla vuelve en el próximo arranque.
                                dismiss()
                            } else {
                                onKeep(); dismiss()
                            }
                        }
                            .accessibilityIdentifier("late_icloud_close")
                    }
                }
            }
            // La fase conduce el trabajo, con cancelación real al desmontar (mismo criterio que la puerta).
            .task(id: phase) { await runPhase() }
        }
        // **El aviso del borrado cancelado se consume cuando la hoja MONTA**, no al pedirlo (regla 3 de presentaciones):
        // si el anchor estaba ocupado o la app murió antes, la marca sigue y el arranque siguiente vuelve a contarlo.
        .onAppear {
            if notice == .wipeCancelledInCloud {
                StorageModePersistence.clearICloudCorpusWipeCancelledInCloudNotice()
            }
        }
        // Sin marcha atrás por swipe mientras se borra: el gesto interactivo desmontaría la vista con la
        // operación en vuelo, que es justo lo que el arm existe para no tener que adivinar.
        .interactiveDismissDisabled(phase == .wiping)
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .notice:
            // UX 2.2 · L6-6 (variante 1 elegida por Jürgen): las cifras salen del párrafo y van en píldoras, y cada botón
            // dice lo que hace —«Juntarlos con lo de ahora» o «Borrarlos de iCloud y empezar de cero»—, con una línea que
            // cuenta qué significa juntarlos. Antes era un párrafo de seis líneas con las cifras dentro y un «Déjalo así»
            // que no decía qué dejaba. Las salidas no cambian: juntar es `onKeep` y borrar pasa por su «¿seguro?».
            lateNotice
        case .confirming:
            noticeBody(
                icon: "trash",
                title: L10n.Settings.wipeDataSecondConfirmTitle,
                body: L10n.Welcome.PrivateICloud.wipeConfirmBody,
                identifier: "late_icloud_confirm",
                primary: L10n.Welcome.PrivateICloud.wipeConfirmKeep,
                primaryAction: { phase = .notice },
                destructive: L10n.Settings.deleteAllDataAction,
                destructiveAction: { phase = .wiping })
        case .wiping:
            VStack(spacing: DS.Spacing.lg) {
                ProgressView().controlSize(.large)
                Text(L10n.Welcome.PrivateICloud.wiping)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .accessibilityIdentifier("late_icloud_wiping")
        case .failed:
            noticeBody(
                icon: "exclamationmark.icloud",
                title: L10n.Welcome.PrivateICloud.wipeFailedTitle,
                body: L10n.Welcome.PrivateICloud.wipeFailedBody,
                identifier: "late_icloud_failed",
                // `wipeRetry` y no `Restore.retry` («Reintentar búsqueda»): lo que se reintenta es el BORRADO.
                primary: L10n.Welcome.PrivateICloud.wipeRetry,
                primaryAction: { phase = .wiping },
                destructive: L10n.Welcome.PrivateICloud.wipeFailedBack,
                // Rendirse deja el testigo puesto a propósito: el corpus sigue en iCloud y la persona no
                // ha dicho que se lo quede, solo que ahora no. El aviso vuelve en el próximo arranque —y eso es verdad
                // desde el 2026-09-26: el arm se retira al ENTRAR aquí (`runPhase`), así que el arranque ya no reanuda
                // el borrado a ciegas—.
                destructiveAction: { dismiss() })
        case .leftHalfway:
            // **El borrado quedó a medias**: iCloud ya se borró y lo del teléfono no (o no del todo). Mismo molde que
            // `.notice`: la salida que NO borra va arriba, y terminar pasa por su «¿seguro?». Esta pantalla puede salir
            // días después del fallo, con datos nuevos en el teléfono (review adversarial del 2026-09-26).
            noticeBody(
                icon: "exclamationmark.icloud",
                title: L10n.Welcome.PrivateICloud.leftHalfwayTitle,
                body: L10n.Welcome.PrivateICloud.leftHalfwayBody,
                identifier: "late_icloud_left_halfway",
                primary: L10n.Welcome.PrivateICloud.lateKeep,
                primaryAction: keepAfterHalfway,
                destructive: L10n.Welcome.PrivateICloud.leftHalfwayFinish,
                destructiveAction: { phase = .confirmingFinish })
        case .confirmingFinish:
            noticeBody(
                icon: "trash",
                title: L10n.Settings.wipeDataSecondConfirmTitle,
                body: L10n.Welcome.PrivateICloud.leftHalfwayConfirmBody,
                identifier: "late_icloud_left_halfway_confirm",
                primary: L10n.Welcome.PrivateICloud.wipeConfirmKeep,
                primaryAction: { phase = .leftHalfway },
                destructive: L10n.Settings.deleteAllDataAction,
                destructiveAction: {
                    // Desde Ajustes el aviso pudo esperar en la cola: sin borrado pendiente no se arma uno nuevo.
                    if notice.finishesFromSettings && !StorageModePersistence.hasPendingICloudCorpusWipe() {
                        dismiss()
                    } else {
                        phase = .wiping
                    }
                })
        case .confirmingArmedFinish:
            // Desde Ajustes, con el borrado armado sin empezar: la persona ya eligió terminarlo, y aquí lo confirma con lo
            // que se lleva. «Mantener» cierra sin retirar el arm: `onKeep` lo retiraría y el borrado que pidió se perdería.
            noticeBody(
                icon: "trash",
                title: L10n.Settings.wipeDataSecondConfirmTitle,
                body: finishPurgesGroups
                    ? L10n.Storage.PendingICloudWipe.finishConfirmBodyWithGroups
                    : L10n.Storage.PendingICloudWipe.finishConfirmBody,
                identifier: "late_icloud_armed_finish_confirm",
                primary: L10n.Welcome.PrivateICloud.wipeConfirmKeep,
                primaryAction: { dismiss() },
                destructive: L10n.Settings.deleteAllDataAction,
                destructiveAction: {
                    // El aviso pudo esperar en la cola del router: si el borrado ya terminó o se retiró, no se arma uno
                    // nuevo (sin alcance sería `.handover`). Se cierra sin borrar.
                    guard StorageModePersistence.hasPendingICloudCorpusWipe() else { dismiss(); return }
                    phase = .wiping
                })
        case .groupsPending(let block) where block.offersLossExit:
            // **Esperar no los va a subir**: la salida «perderlos» (ticket
            // `fresh-start-has-no-way-out-when-group-writes-can-never-upload`). La que no destruye va arriba, como en
            // `.notice`. Sin «Volver a intentarlo»: con estos motivos un reintento no cambia nada, y el «¿seguro?» ya
            // vuelve a subir antes de perder nada.
            noticeBody(
                icon: "exclamationmark.triangle",
                title: SignOutBlockedCopy.freshStartGroupsPendingTitle(block),
                body: SignOutBlockedCopy.freshStartGroupsPendingMessage(block, retryOffersTheLossExit: true),
                identifier: "late_icloud_groups_pending",
                primary: L10n.Welcome.PrivateICloud.wipeFailedBack,
                primaryAction: leaveGroupsPending,
                destructive: L10n.Groups.FreshStartPending.lossAction,
                destructiveAction: { phase = .confirmingGroupsLoss(block) })
        case .confirmingGroupsLoss(let block):
            // El botón destructivo es el ÚNICO del gesto que acepta la pérdida, y relanza el mismo borrado: vuelve a subir
            // antes de perder nada (`CloudSessionSignOut.acceptFreshStartGroupsLoss`).
            noticeBody(
                icon: "trash",
                title: L10n.Groups.FreshStartPending.lossConfirmTitle,
                body: SignOutBlockedCopy.freshStartGroupsLossConfirmMessage(block),
                identifier: "late_icloud_groups_loss_confirm",
                primary: L10n.Welcome.PrivateICloud.wipeConfirmKeep,
                primaryAction: { phase = .groupsPending(block) },
                destructive: L10n.Groups.FreshStartPending.lossConfirmAction,
                destructiveAction: {
                    CloudSessionSignOut.shared.acceptFreshStartGroupsLoss()
                    phase = .wiping
                })
        case .groupsPending(let block):
            // Mismo molde que `.failed`, con el texto de lo que pasó: no se borró nada porque quedan cambios de grupos,
            // cuántos y qué hacer. `wipeRetry` y no `Restore.retry` («Reintentar búsqueda»): aquí no se busca nada.
            noticeBody(
                icon: "exclamationmark.triangle",
                title: SignOutBlockedCopy.freshStartGroupsPendingTitle(block),
                body: SignOutBlockedCopy.freshStartGroupsPendingMessage(block, retryOffersTheLossExit: true),
                identifier: "late_icloud_groups_pending",
                primary: L10n.Welcome.PrivateICloud.wipeRetry,
                primaryAction: { phase = .wiping },
                destructive: L10n.Welcome.PrivateICloud.wipeFailedBack,
                destructiveAction: leaveGroupsPending)
        case .cancelledInCloud:
            // Sin botón destructivo: no queda nada que decidir, solo que la persona lo sepa.
            noticeBody(
                icon: "icloud.slash",
                title: L10n.Welcome.PrivateICloud.cancelledInCloudTitle,
                body: L10n.Welcome.PrivateICloud.cancelledInCloudBody,
                identifier: "late_icloud_cancelled_in_cloud",
                primary: L10n.Common.understood,
                primaryAction: { dismiss() })
        }
    }

    /// El aviso con sus cifras (L6-6). **«Cerrar» de la barra se queda** y hace lo mismo que «Juntarlos»: la persona vio
    /// el aviso y no pidió borrar nada, y el espejo ya está trayendo los datos —juntar es dejar que siga—. Lo que faltaba
    /// era decir qué significa eso, y ahora lo dice la línea de debajo de los botones.
    private var lateNotice: some View {
        VStack(spacing: DS.Spacing.xl) {
            VStack(spacing: DS.Spacing.md) {
                SolidIconTile(systemName: "icloud.fill", fill: SolidIconTilePalette.transactions, size: 56)
                VStack(spacing: DS.Spacing.sm) {
                    Text(L10n.Welcome.PrivateICloud.lateTitle)
                        .font(DS.Typography.title2)
                        .multilineTextAlignment(.center)
                    Text(L10n.UXLote6.lateLead)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ICloudCorpusChipsView(chips: ICloudCorpusChipsLogic.chips(
                    for: corpus, monthYear: { WelcomePrivateICloudGateView.monthYearText($0) }))
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("late_icloud_notice")

            VStack(spacing: DS.Spacing.sm) {
                YalaPrimaryButton(L10n.UXLote6.lateMerge) { onKeep(); dismiss() }
                    .accessibilityIdentifier("late_icloud_notice_primary")
                Button(role: .destructive) { phase = .confirming } label: {
                    Text(L10n.UXLote6.lateWipe)
                        .font(DS.Typography.label)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: DS.Button.actionSize)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("late_icloud_notice_destructive")
                Text(L10n.UXLote6.lateMergeExplainer)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// «Dejarlo por ahora» desde «faltan cambios de grupos». **Retira el arm y deja el testigo** (review adversarial del
    /// 2026-09-26, las tres lentes). A diferencia de `.failed`, aquí no se borró NADA —la subida va antes de la zona—, así
    /// que el arm no protege ningún estado a medias; y dejarlo puesto hacía que `runLateICloudMirrorCheck` reanudara el
    /// borrado a ciegas en cada arranque hasta que, semanas después, los cambios subieran y se llevara todo lo creado
    /// entretanto sin una sola pantalla. Con el testigo puesto, el aviso vuelve a preguntar en el próximo arranque.
    private func leaveGroupsPending() {
        StorageModePersistence.clearICloudCorpusWipeArm()
        dismiss()
    }

    /// Las cifras del aviso. Solo `.notice` las enseña, y a `.notice` solo se llega abriendo con `.corpus`: el borrado a
    /// medias no tiene camino de vuelta al aviso.
    private var corpus: ICloudPersonalCorpus {
        if case .corpus(let corpus) = notice { return corpus }
        return .empty
    }

    /// «Déjalo así» desde el borrado a medias: se queda con lo que hay en el teléfono. Retira la marca —ya decidió, y la
    /// pantalla no vuelve— y el testigo por `onKeep`, como «Déjalo así» en el aviso: preguntarle otra vez por un corpus
    /// que ya no está en iCloud no tendría sentido. El arm ya se había retirado.
    private func keepAfterHalfway() {
        StorageModePersistence.clearICloudCorpusWipeLeftHalfway()
        onKeep()
        dismiss()
    }

    /// «Faltan cambios de grupos» o su «¿seguro?»: las dos fases en las que no se borró nada y el arm no protege nada.
    private var isGroupsPending: Bool {
        switch phase {
        case .groupsPending, .confirmingGroupsLoss: return true
        case .notice, .confirming, .wiping, .failed, .leftHalfway, .confirmingFinish, .confirmingArmedFinish,
             .cancelledInCloud: return false
        }
    }

    private func noticeBody(icon: String, title: String, body: String, identifier: String,
                            primary: String, primaryAction: @escaping () -> Void,
                            destructive: String? = nil,
                            destructiveAction: @escaping () -> Void = {}) -> some View {
        VStack(spacing: DS.Spacing.xl) {
            VStack(spacing: DS.Spacing.lg) {
                Image(systemName: icon)
                    .font(.system(size: 44)) // A11Y-DT: icono decorativo hero, tamaño fijo (patrón del flow)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)

                VStack(spacing: DS.Spacing.sm) {
                    Text(title)
                        .font(DS.Typography.title2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(body)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityIdentifier(identifier)

            VStack(spacing: DS.Spacing.sm) {
                YalaPrimaryButton(primary) { primaryAction() }
                    .accessibilityIdentifier(identifier + "_primary")
                if let destructive {
                    Button(role: .destructive, action: destructiveAction) {
                        Text(destructive)
                            .font(DS.Typography.label)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: DS.Button.actionSize)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier(identifier + "_destructive")
                }
            }
        }
    }

    /// Mismo orden kill-safe que la puerta: armar antes de la primera llamada, desarmar solo cuando el
    /// borrado confirma. Un kill en medio deja el arm puesto y el arranque siguiente vuelve a medir.
    private func runPhase() async {
        guard phase == .wiping else { return }
        StorageModePersistence.armICloudCorpusWipe()
        // Desde Ajustes se termina el borrado que se pidió, con SU alcance, también en un reintento.
        if notice.finishesFromSettings, let scopeAtOpen, StorageModePersistence.icloudCorpusWipeScope() == nil {
            StorageModePersistence.recordICloudCorpusWipeScope(scopeAtOpen)
        }
        let failure = await performWipe()
        guard !Task.isCancelled else { return }
        if let failure {
            let block = failure == CloudSessionSignOut.freshStartGroupsPendingFailure
                ? CloudSessionSignOut.shared.freshStartGroupsBlock : nil
            // **El estado durable cambia al ENTRAR en el fallo, no al salir** (ticket
            // `late-icloud-notice-exit-after-a-failed-wipe-leaves-the-blind-resume-armed`): así da igual por dónde se vaya
            // la persona —botón, barra, deslizar o matar la app mirando la pantalla—, el arranque siguiente no reanuda a
            // ciegas un borrado que ella vio fallar.
            switch WelcomePrivateICloudGateLogic.classifyLateWipeFailure(
                groupsPending: block != nil,
                zoneDone: StorageModePersistence.isICloudCorpusWipeZoneDone(),
                wasLeftHalfway: StorageModePersistence.isICloudCorpusWipeLeftHalfway()
            ) {
            case .groupsPending:
                // **También se desarma al entrar** (review adversarial del 2026-09-26): con el arm puesto, un kill mirando
                // «faltan cambios de grupos» hacía que el arranque reanudara el borrado a ciegas, y si para entonces los
                // cambios habían subido, se lo llevaba todo sin pantalla. «Volver a intentarlo» no lo necesita: `.wiping`
                // re-arma. Si la zona ya se había ido en este borrado, queda «a medias».
                StorageModePersistence.disarmFailedICloudCorpusWipe()
                if let block { phase = .groupsPending(block) }
            case .untouched:
                // Nada se tocó: sin arm, el testigo sigue y el aviso vuelve a preguntar. «Volver a intentarlo» re-arma.
                // **Desde Ajustes el borrado ya estaba armado antes de abrir** (revisión 2.3, decisión 57): se queda como
                // estaba, con su alcance, y Ajustes lo sigue preguntando. Retirarlo perdía en silencio lo que la persona
                // pidió.
                if !notice.finishesFromSettings {
                    StorageModePersistence.clearICloudCorpusWipeArm()
                }
                phase = .failed
            case .leftHalfway:
                StorageModePersistence.leaveICloudCorpusWipeHalfway()
                phase = .leftHalfway
            }
            return
        }
        StorageModePersistence.clearPrivateChoseWithoutICloud()
        StorageModePersistence.clearICloudCorpusWipeLeftHalfway()
        StorageModePersistence.clearICloudCorpusWipeArm()
        onWiped()
        dismiss()
    }
}
