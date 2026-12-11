//
//  XCUIApplication+Yala.swift
//  YalaUITests
//
//  Harness base para XCUITests de Yala: lanzar con launch args de uitest y
//  esperar deterministamente a que bootstrap+seed terminen (señal uitest_ready).
//  Convenciones: ver CLAUDE.md (sin sleeps, page-objects, scheme Yala Dev).
//

import XCTest

extension XCUIApplication {
    /// El locale que `launchForUITest` FIJA a la app (`-AppleLocale`). Un test que construya
    /// una expectativa con formato (fechas, meses) la formatea con ÉSTE, no con `Locale.current`:
    /// `Locale.current` es el del proceso del RUNNER, que hereda el idioma del simulador, y en el
    /// CI ese idioma es inglés. Medido el 2026-10-06 (run 37485294893): la app pintaba «3 oct.»
    /// —la fecha correcta— y la expectativa decía «Oct 3», así que el rojo acusaba a la
    /// conversión de borradores de algo que no hacía.
    static let uiTestLocaleIdentifier = "es_PE"

    /// Lanza la app en modo UI-test con los launch args indicados.
    /// Por defecto: estado limpio + onboarding saltado + seed minimal (rápido).
    @discardableResult
    func launchForUITest(
        reset: Bool = true,
        skipOnboarding: Bool = true,
        pro: Bool = false,
        seed: String? = "minimal",
        deeplink: String? = nil,
        deeplinkURL: String? = nil,
        budgetAlertTap: String? = nil,
        scheduledAlertTap: String? = nil,
        accountAlertTap: String? = nil,
        seedDesync: Bool = false,
        onboarding: Bool = false,
        inboxAlert: Bool = false,
        inboxAlertSiri: Bool = false,
        trialOffer: Bool = false,
        trialOfferArmed: Bool = false,
        forceUpdate: Bool = false,
        aiConsent: Bool = false,
        aiChatReady: Bool = false,
        chatConversation: Bool = false,
        groupInvite: Bool = false,
        fakeICloud: Bool = false,
        cloudSession: Bool = false,
        // S27i: «Eliminar mi cuenta» completa su parte de servidor sin red (`-uitest-fake-account-deletion`).
        fakeAccountDeletion: Bool = false,
        // «Eliminar cuenta» (D) con el servidor ya borrado y la app cerrada antes del cierre local
        // (`-uitest-account-deletion-pending-close`).
        accountDeletionPendingClose: Bool = false,
        // nve0: la sesión fingida aparece N segundos después de que la pestaña pinte «Crea tu cuenta».
        cloudSessionAfterSeconds: Int? = nil,
        // apsn: el arranque tarda N segundos más en asentar, como en un iPhone recién instalado.
        slowBootstrapSeconds: Int? = nil,
        groupsConsent: Bool = false,
        groupsEducativo: Bool = false,
        inviteOnboarding: Bool = false,
        inviteBranded: Bool = false,
        // L19-2: la pregunta de cuentas pendientes sale al abrir Miembros (aceptar de verdad pide el servidor).
        openingBalancePrompt: Bool = false,
        icloudIdentity: Bool = false,
        joinPhase: String? = nil,
        joinSoftTimeout: String? = nil,
        foreignAccount: String? = nil,
        fakeBeacon: String? = nil,
        appleIDChanged: Bool = false,
        appleIDCloseNeverMounts: Bool = false,
        remoteWipeNoticeNeverMounts: Bool = false,
        groupsOutboxPending: Bool = false,
        groupsAttestTerminal: Bool = false,
        fakeAttestSupport: Bool = false,
        pendingICloudWipe: Bool = false,
        pendingICloudWipeHalfway: Bool = false,
        // «Volver a iCloud» en un teléfono nacido en la nube y la respuesta fingida de la pregunta a iCloud (ticket
        // `reverse-to-icloud-merges-prior-icloud-data-without-asking`). NOMBRADOS por lo mismo que sus vecinos: un typo en
        // el primero dejaría la tarjeta de la vuelta sin salir y el rojo culparía a la pantalla.
        bornCloudStorage: Bool = false,
        // `-uitest-adopted-cloud-storage`: la nube, pero la cuenta llegó desde otro dispositivo (card i9qh).
        adoptedCloudStorage: Bool = false,
        syncNeedsSignIn: Bool = false,
        reversePriorICloud: String? = nil,
        reversePriorICloudWipe: String? = nil,
        cloudProgress: String? = nil,
        fakeMigrationIdentity: String? = nil,
        pendingMigrationBlock: String? = nil,
        migrationJournalUnreadable: Bool = false,
        migrationFailed: Bool = false,
        signOutKeepsSession: Bool = false,
        // Una asociación de la cuenta de Grupos sembrada en local (`-uitest-groups-association`, ticket
        // `uitest-seam-for-a-seeded-groups-association`). NOMBRADO como sus vecinos: un typo en un string suelto se ignora.
        groupsAssociation: Bool = false,
        groupsGateMirrorLive: Bool = false,
        groupsGateWipeFailed: Bool = false,
        settlementAmountChange: Bool = false,
        // UX 2.2 · L12-10 y L13-2: la hoja «está listo» del primer grupo, y un pago de Ana por confirmar en el perfil
        // `grupos`. NOMBRADOS por lo mismo que sus vecinos.
        groupCreatedSheet: Bool = false,
        pendingSettlement: Bool = false,
        // Grupos B · card 10: una venta tuya a Ana, la más antigua de «Viaje a Cusco» (`-uitest-seed-group-sale`).
        groupSale: Bool = false,
        // Cuatro presupuestos con lo gastado exacto: 30, 90, 100 y 118 % (`DevSeedBudgetStates`, decisión 23 de 2.3).
        budgetStates: Bool = false,
        lateNoticeKeptGroups: Bool = false,
        welcomeAfterAdoptExit: Bool = false,
        // `-uitest-private-gate-device-reading <present|unreadable>`: la puerta de «Es mi primera vez → privado» mide con
        // esa lectura del teléfono fingida e iCloud «sin cuenta» (ticket `private-gate-device-notice-has-no-forward-exit`).
        privateGateDeviceReading: String? = nil,
        // `-uitest-private-gate-probe-stalled`: la revisión de iCloud de esa puerta contesta «se quedó sin avanzar» (card
        // blqa). `-uitest-invite-opening`: el arranque enciende «Abriendo tu invitación…» (card z81w). NOMBRADOS por lo
        // mismo que sus vecinos: un typo dejaría la pantalla normal y el rojo culparía a la vista.
        privateGateProbeStalled: Bool = false,
        inviteOpening: Bool = false,
        scheduledSeedDay: Int? = nil,
        // `-uitest-scheduled-due-today` + `-uitest-process-due-scheduled`: un pago que vence hoy y, tras la siembra, el
        // procesado de vencidos del arranque real, que deja su borrador en la Bandeja (lote P1). Nombrados: un typo dejaría
        // la Bandeja sin el borrador y el caso rojo por la razón equivocada.
        scheduledDueToday: Bool = false,
        processDueScheduled: Bool = false,
        // `-uitest-last-seen-version <versión|none|keep>`: la última versión cuyas Novedades «vio» el dispositivo
        // (`UITestHooks.lastSeenAppVersionOverride`). Sin él, la actual, y la hoja no sale. NOMBRADO por lo mismo que sus
        // vecinos: un typo dejaría la versión actual y el caso de «viene de actualizar» saldría rojo culpando a la hoja.
        lastSeenAppVersion: String? = nil,
        // `-uitest-pending-trial-offer`: la oferta de prueba queda pendiente, como la deja la 2.0.4 tras «Restaurar»
        // (`UITestHooks.pendingTrialOffer`). NOMBRADO por lo mismo que sus vecinos.
        pendingTrialOffer: Bool = false,
        // `-uitest-cold-start-icloud-check`: enciende bajo `-uitest` el chequeo del ARRANQUE en frío que pide el aviso de «iCloud
        // no está disponible» (card `tablero-con-icloud-drive-apagado-antes-de-abrir-n5zw`). El simulador nunca tiene token de
        // iCloud, así que sin el seam ese chequeo saldría en todo arranque sin seed. NOMBRADO por lo mismo que sus vecinos: un
        // typo dejaría el caso positivo sin aviso y los controles en verde sin haber medido nada.
        coldStartICloudCheck: Bool = false,
        // Idioma y región de la corrida. El default es el de toda la suite (ver abajo); solo lo cambia un test que
        // necesita otro a propósito, como la demo de marketing en es-MX (`DemoIAPizzaUITests`). Va aquí y no por
        // `extraArguments:` porque esos args van ANTES de los fijos: la clave saldría dos veces y cuál gana no es algo
        // que este harness quiera depender de medir.
        // UX 2.2 · L11-7 y L11-12: el consentimiento del «Resumen con IA» ya dado, y el permiso de notificaciones
        // negado para «Probar». Nombrados por lo mismo que sus vecinos.
        insightsAIConsent: Bool = false,
        // Encargo `estadisticas-ia-automatica`: los textos con IA de Estadísticas contestan sin red.
        statsAIReply: Bool = false,
        notificationsDenied: Bool = false,
        appleLanguages: String = "(es)",
        appleLocale: String = XCUIApplication.uiTestLocaleIdentifier,
        // UX 2.2 · lote decidido 06 (Yala Pro). En `xcodebuild test` la tienda de pruebas no da precios: `fakePrices`
        // pinta los de `Configuration.storekit` (con la prueba disponible, o ya usada con `fakePricesTrialUsed`).
        // La oferta de prueba solo se enseña si se MIDIÓ que la cuenta aún tiene la prueba (L17-5), así que
        // `trialOffer`/`trialOfferArmed` la encienden solos. `fakePurchase`: comprar sale bien y enciende Pro.
        // `proTrialDays`/`proPlan` (con `pro`): Pro en prueba con N días, o pagado (`yearly|monthly|yearly-off`).
        fakePrices: Bool = false,
        fakePricesTrialUsed: Bool = false,
        fakePurchase: Bool = false,
        proTrialDays: Int? = nil,
        proPlan: String? = nil,
        extraArguments: [String] = []
    ) -> XCUIApplication {
        var args = ["-uitest"]
        if reset { args.append("-uitest-reset") }
        if skipOnboarding { args.append("-uitest-skip-onboarding") }
        if pro { args.append("-uitest-pro") }
        if let seed {
            args.append("-uitest-seed")
            args.append(seed)
        }
        if seedDesync { args.append("-uitest-seed-desync") }
        // Liquidación aprobada cuyo importe cambia después (`DevSeedSettlementAmountChange`). NOMBRADO por lo mismo que
        // sus vecinos: un typo dejaría el Inbox sin aviso y el rojo culparía a la pantalla.
        if settlementAmountChange { args.append("-uitest-seed-settlement-amount-change") }
        if groupCreatedSheet { args.append("-uitest-group-created-sheet") }
        if pendingSettlement { args.append("-uitest-seed-pending-settlement") }
        if groupSale { args.append("-uitest-seed-group-sale") }
        if budgetStates { args.append("-uitest-seed-budget-states") }
        // La marca de los grupos que conservó el aviso tardío (`LateNoticeKeptGroupsMark`). NOMBRADO por lo mismo que sus
        // vecinos, y con su agravante: el caso del handover real se lanza SIN él, así que un typo que lo dejara fuera
        // pondría verde el control y rojo el caso, culpando al Welcome.
        if lateNoticeKeptGroups { args.append("-uitest-late-notice-kept-groups") }
        if welcomeAfterAdoptExit { args.append("-uitest-welcome-after-adopt-exit") }
        if coldStartICloudCheck { args.append("-uitest-cold-start-icloud-check") }
        if let deeplink {
            args.append("-uitest-deeplink")
            args.append(deeplink)
        }
        if let deeplinkURL {
            args.append("-uitest-deeplink-url")
            args.append(deeplinkURL)
        }
        // Toque fingido en la alerta de ese presupuesto (UX 2.2 · L9-5). NOMBRADO como sus vecinos: un typo dejaría la
        // lista sin abrir nada y el rojo culparía al enrutado.
        if let budgetAlertTap {
            args.append("-uitest-budget-alert-tap")
            args.append(budgetAlertTap)
        }
        // Toque fingido en el recordatorio de un pago y en el aviso de una tarjeta (UX 2.2 · L10-13, L10-14).
        if let scheduledAlertTap {
            args.append("-uitest-scheduled-alert-tap")
            args.append(scheduledAlertTap)
        }
        if let accountAlertTap {
            args.append("-uitest-account-alert-tap")
            args.append(accountAlertTap)
        }
        if onboarding { args.append("-uitest-onboarding") }
        if inboxAlert { args.append("-uitest-inbox-alert") }
        if inboxAlertSiri { args.append("-uitest-inbox-alert-siri") }
        if trialOffer { args.append("-uitest-trial-offer") }
        if fakePricesTrialUsed {
            args.append(contentsOf: ["-uitest-fake-prices", "trial-used"])
        } else if fakePrices || trialOffer || trialOfferArmed {
            args.append("-uitest-fake-prices")
        }
        if fakePurchase { args.append("-uitest-fake-purchase") }
        if let proTrialDays { args.append(contentsOf: ["-uitest-pro-trial-days", String(proTrialDays)]) }
        if let proPlan { args.append(contentsOf: ["-uitest-pro-plan", proPlan]) }
        if trialOfferArmed { args.append("-uitest-trial-offer-armed") }
        if forceUpdate { args.append("-uitest-force-update") }
        if aiConsent { args.append("-uitest-ai-consent") }
        if insightsAIConsent { args.append("-uitest-insights-ai-consent") }
        if statsAIReply { args.append("-uitest-stats-ai-reply") }
        if notificationsDenied { args.append("-uitest-notifications-denied") }
        if aiChatReady { args.append("-uitest-ai-chat-ready") }
        if chatConversation { args.append("-uitest-chat-conversation") }
        if groupInvite { args.append("-uitest-group-invite") }
        if fakeICloud { args.append("-uitest-fake-icloud") }
        // Sesión de nube fingida + consent de Grupos aceptado. Son parámetros nombrados y no
        // `extraArguments:` crudo a propósito: `-uitest-fake-cloud-session` es vecino tipográfico de
        // `-uitest-fake-backend-session` (otro hook, otro significado) y un typo en un string suelto
        // daría un rojo MUDO — el arg desconocido se ignora en silencio.
        if cloudSession { args.append("-uitest-fake-cloud-session") }
        if fakeAccountDeletion { args.append("-uitest-fake-account-deletion") }
        if accountDeletionPendingClose { args.append("-uitest-account-deletion-pending-close") }
        if let cloudSessionAfterSeconds {
            args += ["-uitest-fake-cloud-session-after", String(cloudSessionAfterSeconds)]
        }
        if let slowBootstrapSeconds {
            args += ["-uitest-slow-bootstrap", String(slowBootstrapSeconds)]
        }
        if groupsConsent { args.append("-uitest-groups-consent") }
        // C2 · invierte el early-return que desmonta el educativo bajo `-uitest`. Va aquí, con nombre, y
        // NO por `extraArguments:` por la misma razón que sus dos vecinos: un typo en un string suelto se
        // ignora en silencio y el rojo resultante no menciona el arg. **Por defecto `false`**, así que
        // ninguna corrida existente cambia: el sheet del educativo interceptaría los taps de toda la suite
        // de Grupos, que es justo por lo que ese early-return existe.
        if groupsEducativo { args.append("-uitest-groups-educativo") }
        if inviteOnboarding { args.append("-uitest-invite-onboarding") }
        // La marca de un enlace real en esa hoja (L12-17/18). NOMBRADO por lo mismo que sus vecinos.
        if inviteBranded { args.append("-uitest-invite-branded") }
        if openingBalancePrompt { args.append("-uitest-opening-balance-prompt") }
        // Siembra la identidad iCloud de Grupos. Va NOMBRADO, no por `extraArguments:`, por la
        // misma razón que sus vecinos y con una de propina: este seam decide QUIÉN ERES, así que un
        // typo que lo dejara fuera no da rojo — da un VERDE que prueba el camino del flag creyendo
        // probar el de la identidad resuelta.
        if icloudIdentity { args.append("-uitest-icloud-identity") }
        if let joinPhase {
            args.append("-uitest-join-phase")
            args.append(joinPhase)
        }
        if let joinSoftTimeout {
            args.append("-uitest-join-soft-timeout")
            args.append(joinSoftTimeout)
        }
        // Cuenta en una divisa AUSENTE de la fila de tasas (familia FX). Va NOMBRADO y no por
        // `extraArguments:` por la misma razón que sus vecinos, y con el mismo agravante que el seam
        // de identidad: un typo que lo dejara fuera no da rojo — da un VERDE que mide el corpus SIN
        // filas aproximadas creyendo medirlo con ellas, que es justo el estado que estos tests
        // existen para distinguir.
        if let foreignAccount {
            args.append("-uitest-seed-foreign-account")
            args.append(foreignAccount)
        }
        // Paso 6 · el faro de iCloud-KV fingido, SOLO en lectura (`CloudBeacon`). NOMBRADO y no por
        // `extraArguments:` por la misma razón que sus vecinos: un typo dejaría el faro apagado y el test del
        // encaminamiento caería con un rojo que culparía a la pantalla en vez de al arg.
        if let fakeBeacon {
            args.append("-uitest-fake-beacon")
            args.append(fakeBeacon)
        }
        // La hoja del cambio de Apple ID y el estado REAL que bloquea su cierre. NOMBRADOS y no por
        // `extraArguments:` por lo mismo que sus vecinos, con el agravante más caro de todos: un typo en el
        // seam del outbox no daría un rojo — daría un cierre que TERMINA BIEN, y eso arma un boot-wipe real en
        // el simulador. Dos redes, cada una para su caso: el nombre de los dos args lo fija un test de paridad
        // con `UITestHooks` (`AppleIDCloseNoticeWiringTests`), y si la SIEMBRA fallara, la app no encola la hoja.
        if appleIDChanged { args.append("-uitest-apple-id-changed") }
        // Siembra los pagos planificados como si hoy fuera el día N del mes en curso (`UITestHooks.scheduledSeedToday`).
        // Nombrado y no por `extraArguments:`: un typo dejaría la fecha real y el caso de fin de mes saldría verde sin medirlo.
        if let scheduledSeedDay {
            args.append("-uitest-scheduled-seed-day")
            args.append(String(scheduledSeedDay))
        }
        if scheduledDueToday { args.append("-uitest-scheduled-due-today") }
        if processDueScheduled { args.append("-uitest-process-due-scheduled") }
        // Los dos seams del XCUITest del DESARME: la condición viva se enciende y la presentación no monta
        // nunca. NOMBRADOS por lo mismo que sus vecinos y con un agravante: un typo dejaría el aviso montando
        // de verdad, y el caso del desarme se quedaría esperando un paywall que solo sale al contestarlo.
        if appleIDCloseNeverMounts { args.append("-uitest-apple-id-close-never-mounts") }
        if remoteWipeNoticeNeverMounts { args.append("-uitest-remote-wipe-notice-never-mounts") }
        if groupsOutboxPending { args.append("-uitest-groups-outbox-pending") }
        // El veredicto de App Attest terminal. NOMBRADO por lo mismo que sus vecinos, y con un agravante
        // propio: el test que prueba la AUSENCIA del aviso se lanza con este arg puesto y SIN
        // `cloudSession:` — un typo que lo dejara fuera le quitaría la mitad que discrimina y el caso
        // pasaría en verde sin haber medido nada. Su nombre lo fija el test de paridad con `UITestHooks`.
        if groupsAttestTerminal { args.append("-uitest-groups-attest-terminal") }
        // Finge que el teléfono puede conseguir token, SOLO en la puerta de «Es mi primera vez»: el simulador no tiene App
        // Attest, así que sin esto la card de la nube no sale. NOMBRADO por lo mismo que sus vecinos, y con su agravante:
        // el test que prueba la condición va con `-uitest-cloud-chooser` y SIN este arg, así que un typo aquí dejaría a los
        // positivos cayendo con un rojo que culpa a la pantalla. Su nombre lo fija un test de paridad con `UITestHooks`.
        if fakeAttestSupport { args.append("-uitest-fake-attest-support") }
        // Un borrado de iCloud pendiente, visto solo por la tarjeta de la nube de Ajustes. NOMBRADO por lo mismo que sus
        // vecinos: un typo dejaría la tarjeta sin borrado pendiente, el toque iría directo al consentimiento y el caso
        // positivo caería culpando al diálogo. Su nombre lo fija un test de paridad con `UITestHooks`
        // (`PendingICloudWipeMigrationWiringTests`).
        if pendingICloudWipe { args.append("-uitest-pending-icloud-wipe") }
        if pendingICloudWipeHalfway { args.append("-uitest-pending-icloud-wipe-halfway") }
        if bornCloudStorage { args.append("-uitest-born-cloud-storage") }
        if adoptedCloudStorage { args.append("-uitest-adopted-cloud-storage") }
        if syncNeedsSignIn { args.append("-uitest-sync-needs-sign-in") }
        if let reversePriorICloud {
            args.append("-uitest-reverse-prior-icloud")
            args.append(reversePriorICloud)
        }
        // El borrado de «Empezar sin ellos» fingido: `network`, `stalled` o `progress` (`UITestHooks.fakeReverseForeignWipe`).
        if let reversePriorICloudWipe {
            args.append("-uitest-reverse-prior-icloud-wipe")
            args.append(reversePriorICloudWipe)
        }
        // La activación o la vuelta a iCloud a medias, con su paso y su cifra (`UITestHooks.fakeCloudProgress`): `upload`,
        // `waitingICloud`, `reverseReview`, `reverseUpload` o `reverseStarting`. NOMBRADO por lo mismo que sus vecinos: un
        // typo dejaría la pantalla en «Migrar a la nube» y el rojo culparía a la tarjeta de pasos.
        if let cloudProgress {
            args.append("-uitest-cloud-progress")
            args.append(cloudProgress)
        }
        // La respuesta fingida de la puerta de identidad de «Migrar a la nube» (`personalData`, `proceed` u
        // `otherDeviceMigrating`). NOMBRADO por lo mismo que sus vecinos: un typo en el arg dejaría la puerta preguntando de
        // verdad, la comprobación no podría (sin sesión real) y el flujo seguiría al consentimiento, un rojo que culparía a la
        // hoja. Su nombre y sus valores los fija un test de paridad con `UITestHooks` (`MigrationIdentityGateWiringTests`).
        if let privateGateDeviceReading {
            args.append("-uitest-private-gate-device-reading")
            args.append(privateGateDeviceReading)
        }
        if privateGateProbeStalled { args.append("-uitest-private-gate-probe-stalled") }
        if inviteOpening { args.append("-uitest-invite-opening") }
        if let fakeMigrationIdentity {
            args.append("-uitest-fake-migration-identity")
            args.append(fakeMigrationIdentity)
        }
        // Un aviso de «Migrar a la nube» ya publicado al abrir la pantalla (`personalData` o `personalDataApple`), con
        // «Usar otra cuenta»: la cadena hoja → elección de Apple/Google no se recorre con una sesión fingida. Mismo test de
        // paridad que el de arriba.
        if let pendingMigrationBlock {
            args.append("-uitest-pending-migration-block")
            args.append(pendingMigrationBlock)
        }
        // El fetch del journal de la migración que hace el controller LANZA: la pantalla de Almacenamiento con el journal
        // ilegible. NOMBRADO por lo mismo que sus vecinos: un typo dejaría el journal legible y el caso positivo caería
        // culpando a la pantalla. Su nombre lo fija un test de paridad con `UITestHooks`
        // (`MigrationJournalUnreadableWiringTests`).
        if migrationJournalUnreadable { args.append("-uitest-migration-journal-unreadable") }
        // Los dos fetch del journal devuelven una ida en `failedRollback` y sin efectos pendientes. NOMBRADO por lo mismo:
        // un typo dejaría el journal en reposo y el caso caería culpando al cierre. Su nombre lo fija
        // `PrivateSignOutMigrationWiringTests.seamDeLaIdaFallida`.
        if migrationFailed { args.append("-uitest-migration-failed") }
        // El cierre de la sesión en la nube devuelve «sigue guardada»: el desasociar tiene que pararse antes de soltar nada.
        // NOMBRADO por lo mismo que sus vecinos: un typo dejaría el cierre diciendo que terminó, el gesto seguiría hasta el
        // final y el caso caería culpando al aviso. Su nombre lo fija un test de paridad con `UITestHooks`
        // (`GroupsDetachSessionSurvivesTests`).
        if signOutKeepsSession { args.append("-uitest-sign-out-keeps-session") }
        if groupsAssociation { args.append("-uitest-groups-association") }
        if groupsGateMirrorLive { args.append("-uitest-groups-gate-mirror-live") }
        if groupsGateWipeFailed { args.append("-uitest-groups-gate-wipe-failed") }
        if let lastSeenAppVersion {
            args.append("-uitest-last-seen-version")
            args.append(lastSeenAppVersion)
        }
        if pendingTrialOffer { args.append("-uitest-pending-trial-offer") }
        // Args crudos adicionales (aditivo — p.ej. "-uitest-cloud-chooser").
        args.append(contentsOf: extraArguments)
        // Idioma FIJO para toda la suite. Los seeds nombran sus datos con copy localizado
        // (`DevSeedAccounts.swift:22`/`:31` → `L10n.DevSeed.accountMain`/`accountSavings`), y hay
        // tests que seleccionan filas por un identificador que lleva ese nombre dentro
        // (`accounts_row_<nombre>`, AccountsSettingsListView.swift:197). Sin override, `L10n` cae en
        // `Locale.preferredLanguages.first` = el idioma del DISPOSITIVO: en la Mac del owner es
        // es-PE y pasa; en un runner en inglés el identificador no casa y el rojo culpa a la fila.
        // Mismo remedio que `TEST_RUNNER_TZ` en qa.yml, y por la misma razón: la suite se escribió y
        // se verificó en un idioma, así que se declara en vez de heredarlo del entorno.
        // Los CUATRO elementos son necesarios y el valor de `-AppleLanguages` va entre paréntesis
        // porque es un array serializado; sin ellos el argumento se ignora EN SILENCIO.
        args += ["-AppleLanguages", appleLanguages, "-AppleLocale", appleLocale]
        // La zona horaria de la app, la MISMA del test (2026-11-05, dispatch 41931406144). `TEST_RUNNER_TZ`
        // de qa.yml solo llega al proceso del runner; la app del simulador hereda la del host, que en el CI
        // es UTC. Entre las 19:00 y las 24:00 de Lima los dos «hoy» son días distintos y cayeron dos casos
        // que construyen fechas en el runner: el chip de fecha de `InboxConvertToGroupUITests` («2 nov.»
        // frente a «1 nov.») y el contador de `ChatMessagingLayoutUITests` (la app daba por vieja la fecha
        // del contador y lo reiniciaba). En la Mac del owner las dos zonas ya coinciden: aquí no cambia nada.
        launchEnvironment["TZ"] = TimeZone.current.identifier
        launchArguments = args
        launch()
        return self
    }

    /// Espera a que el root exponga `uitest_ready` (bootstrap + seed completos).
    /// Timeout generoso por si el test usa seed realista/pesado.
    @discardableResult
    func waitForUITestReady(timeout: TimeInterval = 120) -> Bool {
        descendants(matching: .any)
            .matching(identifier: "uitest_ready")
            .firstMatch
            .waitForExistence(timeout: timeout)
    }

    /// Devuelve el «+» flotante del Panel ya alcanzable.
    ///
    /// Desde la variante B (encargo «Fluidez del panel y del scroll», 2-dic-2026) el «+» está siempre montado: la fila de
    /// píldoras bajo el hero se quitó y sus entradas (voz, imagen, manual) van en el menú del «+». Solo falta en la llegada
    /// tranquila (el mazo es la única acción). Por eso primero se ESPERA a que exista y solo se baja si existe pero algo
    /// lo deja sin punto de toque.
    ///
    /// Se comprueba `isHittable` y no `exists`: el nodo puede estar en el árbol y no tener
    /// punto de impacto, y entonces el tap se sintetiza en `{-1, -1}` y se pierde en silencio
    /// — el rojo mudo que documenta `openProfile` más abajo.
    @discardableResult
    func revealPanelFAB(maxSwipes: Int = 4, timeout: TimeInterval = 10) -> XCUIElement {
        let fab = buttons["fab_new_transaction"]
        XCTAssertTrue(
            fab.waitForExistence(timeout: timeout),
            "No apareció el «+» del Panel (fab_new_transaction). ¿La app no llegó al Panel o está en la llegada tranquila?"
        )
        var intentos = 0
        while !fab.isHittable && intentos < maxSwipes {
            swipeUp()
            intentos += 1
        }
        return fab
    }

    /// Toca el «+» (abre su hoja) y una de sus opciones (encargo «Fluidez del scroll», 2-dic-2026).
    ///
    /// `main` es el «+» (`fab_new_transaction` en Panel, Registros y Estadísticas; `groups_fab_new` en Compartido con
    /// grupos) y `optionID` la opción de la hoja (`fab_manual`, `fab_voice`, `fab_image`, `fab_chat`;
    /// `groups_fab_new_expense`, `groups_fab_voice`, `groups_fab_photo`, `groups_fab_ai`). Devuelve `false` si alguno de
    /// los dos no llegó a ser alcanzable.
    @discardableResult
    func tapFABOption(
        _ optionID: String,
        main mainID: String = "fab_new_transaction",
        timeout: TimeInterval = 10,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        let main = buttons[mainID]
        guard main.waitForExistence(timeout: timeout), main.waitForHittable(timeout: timeout) else {
            XCTFail("El «+» flotante (\(mainID)) no es alcanzable.", file: file, line: line)
            return false
        }
        main.tap()
        let option = buttons[optionID]
        guard option.waitForExistence(timeout: timeout), option.waitForHittable(timeout: timeout) else {
            XCTFail("El menú del «+» (\(mainID)) no enseñó la opción \(optionID).", file: file, line: line)
            return false
        }
        option.tap()
        return true
    }

    /// Variante B: «Nuevo registro» manual desde el «+» del Panel, Registros o Estadísticas (antes, la píldora
    /// `panel_action_new` / `stats_action_new` bajo el hero).
    @discardableResult
    func openNewRecordFromFAB(timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        tapFABOption("fab_manual", main: "fab_new_transaction", timeout: timeout, file: file, line: line)
    }

    /// Variante B: «Leer una foto» desde el «+» (antes, `panel_action_image` / `stats_action_image`).
    @discardableResult
    func openImageEntryFromFAB(timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        tapFABOption("fab_image", main: "fab_new_transaction", timeout: timeout, file: file, line: line)
    }

    /// Yala IA desde la hoja del «+» (antes, el botón dorado aparte, `fab_chat`, siempre a la vista).
    @discardableResult
    func openYalaAIFromFAB(timeout: TimeInterval = 15, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        tapFABOption("fab_chat", main: "fab_new_transaction", timeout: timeout, file: file, line: line)
    }

    /// Variante B: «Dictar» desde el «+» (antes, `panel_action_voice` / `stats_action_voice`).
    @discardableResult
    func openVoiceEntryFromFAB(timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        tapFABOption("fab_voice", main: "fab_new_transaction", timeout: timeout, file: file, line: line)
    }

    /// Una opción del «+» de Compartido con grupos activos (`groups_fab_new_expense`, `groups_fab_voice`,
    /// `groups_fab_photo`, `groups_fab_ai`). Sin grupos, la fila de captura sigue y su «Nuevo gasto» es
    /// `groups_action_new_expense`.
    @discardableResult
    func tapGroupsFABOption(
        _ optionID: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line
    ) -> Bool {
        tapFABOption(optionID, main: "groups_fab_new", timeout: timeout, file: file, line: line)
    }

    // MARK: - Navegación reutilizable

    /// Abre el sheet de Perfil desde el avatar del toolbar del Panel.
    /// Falla el test si el avatar no aparece (la app no llegó al Panel) o si
    /// aparece pero no es alcanzable (algo lo tapa y el tap se perdería).
    @discardableResult
    func openProfile(timeout: TimeInterval = 10) -> XCUIApplication {
        let avatar = buttons["profile_avatar"]
        XCTAssertTrue(avatar.waitForExistence(timeout: timeout), "No apareció el avatar de Perfil (profile_avatar) en el Panel.")
        // `exists` NO implica alcanzable, y la diferencia es justo la que produce un
        // rojo MUDO: con un sheet presentado encima, el Panel sigue ENTERO en el árbol
        // de accesibilidad —`profile_avatar` y `fab_new_transaction` «existen»— pero sin
        // punto de impacto. XCUITest computa entonces el hit point en `{-1, -1}`,
        // sintetiza el tap ahí y no pasa nada: sin error, sin excepción, sin traza. El
        // test sigue como si el Perfil se hubiera abierto y muere mucho después, en la
        // pantalla que nunca llegó a montarse. Así se leyó durante dos días el rojo de
        // `profile_favorites` (Lista Negra, 2026-08-02) como «la fila no aparece»
        // cuando el Perfil ni siquiera se había abierto.
        XCTAssertTrue(
            avatar.waitForHittable(timeout: timeout),
            "El avatar de Perfil existe pero NO es alcanzable — algo lo tapa (¿un sheet sin cerrar?) y el tap se perdería."
        )
        avatar.tap()
        return self
    }

    /// Cuentas 2.4 (punto 5, decisión de Jürgen del 2026-12-09): en Ajustes › Cuentas tocar una cuenta abre la CUENTA
    /// (`AccountDetailSheet`), y el formulario sale con «Editar». Las pruebas que entraban al formulario tocando la fila
    /// pasan por aquí. Si la hoja de una cuenta sigue abierta (se guardó el formulario y la hoja queda debajo), primero
    /// se cierra: con ella encima la fila existe en el árbol pero el toque se perdería.
    func openAccountForm(fromRow row: XCUIElement, timeout: TimeInterval = 10) {
        let close = buttons["account_detail_close"]
        if close.exists {
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: timeout), "La hoja de la cuenta no se cerró.")
        }
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "No está la fila de la cuenta en Ajustes › Cuentas.")
        row.tap()
        let edit = buttons["account_detail_edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: timeout), "Tocar la cuenta no abrió su hoja (account_detail_edit).")
        edit.tap()
    }

    /// Desde el Perfil abierto, navega a una sección de ajustes (push del NavigationStack).
    /// `rowID` es el accessibilityIdentifier de la fila — ej. "profile_accounts",
    /// "profile_categories", "profile_tags". Reutilizable por todas las áreas de Settings.
    func openSettingsSection(_ rowID: String, timeout: TimeInterval = 10) {
        let row = buttons[rowID]
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "No apareció la fila de ajustes '\(rowID)'.")
        row.tap()
    }

    // MARK: - Pestañas de la raíz (iPhone e iPad)

    /// Una página de la raíz, por la etiqueta con que la pinta la barra (`launchForUITest` fija el español).
    ///
    /// La `TabView(.sidebarAdaptable)` no sale igual en todos los aparatos (medido el 2026-11-05, iOS 27.2):
    /// - **iPhone**: la barra de abajo, un `TabBar` con un `Button` por pestaña. Por defecto Panel, Estadísticas,
    ///   Planificación, Más y Buscar.
    /// - **iPad en vertical**: pestañas ARRIBA, `Button` sueltos, sin `TabBar` (las dos últimas páginas, tras «›»).
    /// - **iPad en horizontal**: barra lateral, una `Cell` por página, con las seis a la vista y sin «Más».
    /// Por eso aquí no se elige por posición ni por `app.tabBars`, que en el iPad no existe.
    enum RootTab: String {
        case panel = "Panel"
        case statistics = "Estadísticas"
        case planning = "Planificación"
        case records = "Registros"
        case reports = "Reportes"
        /// «Compartido» desde el 26-nov-2026 (la pestaña Grupos cambió de nombre; el id `groups` sigue).
        case groups = "Compartido"
        /// Solo en la barra de pestañas: con barra lateral no existe.
        case more = "Más"
        case search = "Buscar"
    }

    /// La entrada de una pestaña: la de la barra de abajo si la hay; si no, la de arriba o la de la barra lateral.
    func tabEntry(_ tab: RootTab) -> XCUIElement {
        if tabBars.firstMatch.exists {
            return tabBars.buttons[tab.rawValue].firstMatch
        }
        return descendants(matching: .any)
            .matching(Self.rootTabEntryPredicate(labels: [tab.rawValue]))
            .firstMatch
    }

    /// Elige una pestaña de la raíz. Falla con el motivo si no está (p. ej. «Más» con barra lateral).
    func selectTab(_ tab: RootTab, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(waitForRootNavigation(timeout: timeout),
                      "No se montó la navegación raíz (ni barra de pestañas ni barra lateral).", file: file, line: line)
        var entry = tabEntry(tab)
        // iPad en vertical: las pestañas de arriba no caben todas y las últimas quedan tras «Página siguiente» (Reportes,
        // Grupos; medido el 2026-11-06 en el iPad Pro 13, iOS 27.2). La barra lateral las enseña todas: se abre con su
        // botón del sistema (`ToggleSideBar`, id que no depende del idioma) y se elige ahí.
        let sidebarToggle = buttons["ToggleSideBar"]
        if !entry.waitForExistence(timeout: 3), !compactTabBar.exists, sidebarToggle.exists {
            sidebarToggle.tap()
            entry = tabEntry(tab)
        }
        XCTAssertTrue(
            entry.waitForExistence(timeout: timeout),
            "No apareció la pestaña «\(tab.rawValue)»"
                + (tab == .more ? " (con barra lateral no hay «Más»: cada página está a la vista)." : "."),
            file: file, line: line)
        entry.tap()
    }

    /// La barra de pestañas de ABAJO: la forma estrecha de la raíz (iPhone, o iPad con la ventana estrecha). En el iPad a
    /// pantalla completa no existe (pestañas arriba o barra lateral), así que quien la mida comprueba esa forma a
    /// propósito, o la usa solo si `exists` (lo que tapa abajo).
    var compactTabBar: XCUIElement { tabBars.firstMatch }

    /// Hay «Más» en la raíz. En el iPad a pantalla completa no existe (medido en vertical y en horizontal): cada página
    /// está en las pestañas de arriba o en la barra lateral.
    func hasMoreTab(timeout: TimeInterval = 10) -> Bool {
        _ = waitForRootNavigation(timeout: timeout)
        return tabEntry(.more).waitForExistence(timeout: 3)
    }

    /// Salta el caso si prueba la pantalla «Más» (sus tarjetas, su editor o la barra de abajo que se configura ahí) y
    /// la raíz no la tiene: el iPad a pantalla completa. En iPhone no salta nunca: ahí sin «Más» es un fallo.
    func skipUnlessMoreTab(_ what: String) throws {
        guard UIDevice.current.userInterfaceIdiom == .pad, !hasMoreTab() else { return }
        throw XCTSkip("\(what) vive en «Más», y el iPad a pantalla completa no tiene «Más»: cada página está en sus pestañas.")
    }

    /// Abre un informe de Reportes (`comparativa`, `flujoDeCaja`…) por su tarjeta de «Más» (`more_card_<id>`), que lleva
    /// a Reportes con ese chip elegido. Sin «Más» (iPad a pantalla completa), por la página Reportes y su chip
    /// (`report_chip_<id>`): el mismo destino.
    func openReport(_ id: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        if hasMoreTab(timeout: timeout) {
            selectTab(.more, timeout: timeout, file: file, line: line)
            let card = buttons["more_card_\(id)"]
            XCTAssertTrue(card.waitForExistence(timeout: timeout), "No está la tarjeta «\(id)» en Más.", file: file, line: line)
            var tries = 0
            while !card.isHittable, tries < 6 { swipeUp(); tries += 1 }
            card.tap()
        } else {
            selectTab(.reports, timeout: timeout, file: file, line: line)
            let chip = buttons["report_chip_\(id)"]
            XCTAssertTrue(chip.waitForExistence(timeout: timeout), "No está el chip «\(id)» en Reportes.", file: file, line: line)
            chip.tap()
        }
    }

    /// Elige una pestaña aunque la barra de abajo del iPhone esté ENCOGIDA: con una lista bajada solo enseña la pestaña
    /// elegida, y un toque en su sitio (abajo a la izquierda) la despliega sin mover la lista. Sin barra de abajo (iPad),
    /// como `selectTab`.
    func selectTabExpandingCompactBar(
        _ tab: RootTab, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line
    ) {
        guard compactTabBar.exists else { return selectTab(tab, timeout: timeout, file: file, line: line) }
        let entry = tabEntry(tab)
        if !entry.exists {
            coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.955)).tap()
        }
        XCTAssertTrue(entry.waitForExistence(timeout: timeout), "No se pudo desplegar la barra de pestañas.",
                      file: file, line: line)
        entry.tap()
    }

    /// La navegación raíz está montada: la barra de pestañas (iPhone) o las pestañas de arriba / la barra lateral (iPad).
    /// Es la comprobación de «la app llegó a `MainTabView`», sin depender de qué forma pinta.
    func waitForRootNavigation(timeout: TimeInterval = 10) -> Bool {
        let anyPage = descendants(matching: .any).matching(Self.rootTabEntryPredicate(labels: [
            RootTab.panel, .statistics, .planning, .records, .reports, .groups,
        ].map(\.rawValue))).firstMatch
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if tabBars.firstMatch.exists || anyPage.exists { return true }
            _ = anyPage.waitForExistence(timeout: 1)
        } while Date() < deadline
        return tabBars.firstMatch.exists || anyPage.exists
    }

    /// Botón (pestañas de arriba) o celda (barra lateral) con la etiqueta de una página. Deja fuera los textos: el título
    /// de la página y los rótulos de dentro llevan las mismas palabras.
    private static func rootTabEntryPredicate(labels: [String]) -> NSPredicate {
        NSPredicate(
            format: "label IN %@ AND (elementType == %d OR elementType == %d)",
            labels, XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.cell.rawValue)
    }

    /// Planificación › Pagos planificados por la barra de pestañas (desde UX 2.2 · L10-15 es la única lista de pagos).
    func openScheduledPaymentsList(timeout: TimeInterval = 10) {
        selectTab(.planning, timeout: timeout)
        let chip = buttons["planning_chip_scheduledPayments"]
        XCTAssertTrue(chip.waitForExistence(timeout: timeout), "No apareció el chip de Pagos planificados.")
        chip.tap()
        XCTAssertTrue(
            descendants(matching: .any)["scheduled_hero_pending"].waitForExistence(timeout: timeout),
            "No se montó la lista de Pagos planificados."
        )
    }

    // MARK: - Transacciones

    /// Cierra la pantalla de éxito que queda tras guardar una transacción y espera
    /// a que se desmonte de verdad.
    ///
    /// **Guardar NO cierra el sheet de `NewTransactionView`**: su `body` conmuta a
    /// `TransactionSuccessView` (`NewTransactionView.swift:252`), que solo se descarta
    /// con «Aceptar» o «Registrar otro». Mientras siga montada, el Panel de fondo
    /// permanece en el árbol de accesibilidad ⇒ **afirmar que `fab_new_transaction`
    /// existe NO prueba que se volvió al Panel** (se cumple igual con el sheet puesto),
    /// y cualquier tap sobre el Panel se pierde en `{-1, -1}`. La señal determinista es
    /// que la pantalla de éxito desapareció; a partir de ahí el Panel vuelve a ser
    /// alcanzable. Todo test que guarde una transacción y siga interactuando con la app
    /// tiene que pasar por aquí.
    @discardableResult
    func dismissTransactionSuccess(timeout: TimeInterval = 10) -> XCUIApplication {
        let accept = buttons["transaction_success_accept"]
        XCTAssertTrue(
            accept.waitForExistence(timeout: timeout),
            "No apareció la pantalla de éxito de la transacción (transaction_success_accept) — el guardado no completó."
        )
        accept.tap()
        XCTAssertTrue(
            accept.waitForNonExistence(timeout: timeout),
            "La pantalla de éxito no se cerró tras tocar «Aceptar» — el sheet sigue tapando el Panel."
        )
        return self
    }

    // MARK: - Cerrar el formulario de registro

    /// Cierra «Nuevo registro» con su X. Con algo escrito, la X pregunta «¿Descartar este registro?» (UX 2.2 · L2-4): se
    /// confirma. Vacío, cierra sin preguntar y no hay nada que confirmar.
    func closeNewTransactionDiscarding(timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line) {
        let close = buttons["new_transaction_close"]
        XCTAssertTrue(close.waitForExistence(timeout: timeout),
                      "Falta la X de Nuevo registro (new_transaction_close).", file: file, line: line)
        close.tap()
        let discard = alerts.buttons["new_transaction_discard_confirm"].firstMatch
        if discard.waitForExistence(timeout: 2) { discard.tap() }
    }

    // MARK: - Hoja B1: tipo por el título-menú y acciones en «···» (2026-11-20)

    /// Cambia el tipo de «Nuevo registro» por el título-menú de la barra (`new_transaction_type_menu`): el segmentado
    /// Gasto · Ingreso · Transferencia ya no está. `raw` es `expense`, `income` o `transfer`.
    func chooseNewTransactionType(_ raw: String, timeout: TimeInterval = 5, file: StaticString = #filePath,
                                  line: UInt = #line) {
        let menu = buttons["new_transaction_type_menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: timeout), "Falta el título-menú de Nuevo registro.",
                      file: file, line: line)
        menu.tap()
        let item = buttons["new_transaction_type_\(raw)"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: timeout), "El menú no ofreció new_transaction_type_\(raw).",
                      file: file, line: line)
        item.tap()
        XCTAssertTrue(item.waitForNonExistence(timeout: timeout), "El menú de tipo no se cerró.", file: file, line: line)
    }

    /// Abre «···» de «Nuevo registro» (`new_transaction_more`) y devuelve la acción `id` (Mi parte, favorito, recurrente,
    /// Duplicar, Eliminar), sin tocarla. Para comprobar que una acción NO se ofrece, `waitForExistence` sobre lo devuelto
    /// tiene que dar `false`; cierra el menú después con `dismissNewTransactionMoreMenu()`.
    @discardableResult
    func openNewTransactionMoreAction(_ id: String, timeout: TimeInterval = 5, file: StaticString = #filePath,
                                      line: UInt = #line) -> XCUIElement {
        let more = buttons["new_transaction_more"]
        XCTAssertTrue(more.waitForExistence(timeout: timeout), "Falta «···» en Nuevo registro.", file: file, line: line)
        more.tap()
        return buttons[id].firstMatch
    }

    /// Toca una acción de «···».
    func tapNewTransactionMoreAction(_ id: String, timeout: TimeInterval = 5, file: StaticString = #filePath,
                                     line: UInt = #line) {
        let action = openNewTransactionMoreAction(id, timeout: timeout, file: file, line: line)
        XCTAssertTrue(action.waitForExistence(timeout: timeout), "«···» no ofreció \(id).", file: file, line: line)
        action.tap()
    }

    /// Elige la moneda del monto con la cápsula «S/ ▾» (`new_transaction_currency_capsule`) y espera a que la cápsula la
    /// diga. Sustituye a las pastillas PEN · USD de una tarjeta con varias monedas.
    func chooseNewTransactionCurrency(_ code: String, timeout: TimeInterval = 5, file: StaticString = #filePath,
                                      line: UInt = #line) {
        let capsule = buttons["new_transaction_currency_capsule"]
        XCTAssertTrue(capsule.waitForExistence(timeout: timeout), "Falta la cápsula de moneda.", file: file, line: line)
        // Nuevo registro puede seguir moviéndose (la hoja subiendo, el teclado entrando) cuando la cápsula ya existe, y
        // un toque sintetizado donde estaba se pierde sin error (lo señaló la revisión del PR del selector de cuenta y
        // moneda, 2026-11-23). Se espera a que esté quieta y se pueda tocar, con tope corto; si el tope vence se toca
        // igual, como antes, para que la espera no sea un rojo nuevo.
        _ = waitForSettledLayout(of: capsule, timeout: min(timeout, 3))
        _ = capsule.waitForHittable(timeout: min(timeout, 2))
        capsule.tap()
        let option = buttons["new_transaction_currency_option_\(code)"].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: timeout), "La cápsula no ofreció \(code).", file: file, line: line)
        option.tap()
        let chosen = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", code), object: capsule)
        XCTAssertEqual(XCTWaiter().wait(for: [chosen], timeout: timeout), .completed,
                       "La cápsula no pasó a \(code).", file: file, line: line)
    }

    /// La moneda que dice la cápsula del monto.
    var newTransactionCurrency: String? {
        buttons["new_transaction_currency_capsule"].value as? String
            ?? descendants(matching: .any)["new_transaction_currency_capsule"].firstMatch.value as? String
    }

    /// Cierra el menú «···» sin elegir nada (toque fuera, arriba a la izquierda del contenido).
    func dismissNewTransactionMoreMenu() {
        coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
    }

    // MARK: - Selectores (cuenta, subcategoría, etiquetas)

    /// Abre un selector desde su chip (o fila) y devuelve su primera fila, sin tocarla.
    ///
    /// **Por qué no basta con `chip.tap()`** (medido el 2026-10-09, iPhone 17 Pro, iOS 27.0): tras
    /// `typeText` en el monto, el teclado sigue ENTRANDO —su marco estaba en y=891, fuera de la
    /// pantalla— y el formulario aún no ha subido para dejarle sitio. XCUITest sintetiza el toque
    /// donde estaba el chip (y=716); cuando llega, el chip ya está en y=513 y el toque se pierde sin
    /// error. La hoja no se monta y el rojo dice «No se montó AccountSelectorSheet con filas». Un
    /// segundo toque, con todo quieto, la abre. iOS 27 anima el teclado más despacio que 26.x, por
    /// eso el rojo solo salía en 27.0. El aviso «Automation type mismatch … PopUpButton» del log
    /// no era la causa: con la hoja abierta, las filas salen como `Button`.
    ///
    /// Así que antes de tocar se espera a que el teclado acabe de moverse y el chip deje de
    /// moverse (`waitForSettledLayout`), y la fila se busca por identificador con cualquier tipo
    /// de elemento, para que un cambio de tipo de accesibilidad del runtime no la deje ciega.
    ///
    /// Medido con mutantes: sin ninguna espera, rojo; solo con `waitForSettledLayout`, verde, y sus
    /// lecturas la ven esperar (teclado aún fuera de la pantalla, luego el chip una lectura más en su
    /// sitio viejo). El `waitForExistence` previo también lo tapa hoy, por accidente: en iOS 27 tarda
    /// ~1 s aunque el chip ya exista. No te fíes de esa latencia; la guarda es la espera de asentamiento.
    @discardableResult
    func openSelectorFirstRow(
        chip chipID: String,
        rowPrefix: String,
        timeout: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        let chip = buttons[chipID]
        XCTAssertTrue(chip.waitForExistence(timeout: timeout), "No apareció \(chipID).", file: file, line: line)
        XCTAssertTrue(
            waitForSettledLayout(of: chip, timeout: timeout),
            settleFailureMessage(chipID),
            file: file, line: line
        )
        // En la fila horizontal de chips de «Nuevo registro», con cuenta y subcategoría elegidas, el de
        // etiquetas queda a la derecha del borde (x=417 en 402 pt, ticket
        // `record-selectors-uitest-taps-the-tags-chip-off-screen`): se desplaza la fila hasta verlo, con un
        // arrastre horizontal a la altura del chip (la primera vista con scroll que lo contiene es la vertical
        // del formulario, que no se mueve de lado). Se mira el marco y no `isHittable`: con el chip entero
        // fuera de la pantalla, `isHittable` no devuelve `false`, LANZA («Activation point invalid»).
        var swipes = 0
        let origin = coordinate(withNormalizedOffset: .zero)
        let windowFrame = windows.firstMatch.frame
        while !windowFrame.contains(chip.frame) && swipes < 3 {
            let width = windowFrame.width
            origin.withOffset(CGVector(dx: width * 0.75, dy: chip.frame.midY))
                .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: width * 0.25, dy: chip.frame.midY)))
            _ = waitForSettledLayout(of: chip, timeout: timeout)
            swipes += 1
        }
        // En el iPhone SE (667 pt) el teclado numérico TAPA los chips de «Nuevo registro»: con el importe escrito el de
        // cuenta queda en y≈444 y el teclado empieza en y≈432 (medido el 2026-11-05, iOS 27.2, en el vídeo del
        // `.xcresult`). Quieto pero tapado: `waitForHittable` se agotaba con «existe pero no es alcanzable». Con el dedo
        // se sube el formulario; aquí igual, con un arrastre por encima del teclado. En pantallas donde el chip cabe
        // sobre el teclado (iPhone 17 Pro) este bucle no hace nada.
        //
        // Sin teclado tapa lo mismo la barra fija de «Guardar» de «Nuevo registro» (`SaveAreaPlacement`: fuera del scroll
        // mientras no hay teclado). Con una cuenta en dólares (fila del tipo de cambio) y una subcategoría de nombre largo
        // los chips pasan a tres filas y «Etiquetas» queda debajo de la barra en un iPhone 17 Pro (medido el 2026-11-06,
        // iOS 27.2, en el vídeo del `.xcresult`): el toque se perdía y el selector no abría. La primera subcategoría es la
        // del registro más reciente del seed, así que el rojo dependía del día. La persona desliza; aquí igual.
        var lifts = 0
        while lifts < 3 {
            guard let coverTop = selectorChipCoverTop(over: chip) else { break }
            let lift = min(chip.frame.maxY - coverTop + 24, windowFrame.height * 0.3)
            let start = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -lift)))
            _ = waitForSettledLayout(of: chip, timeout: timeout)
            lifts += 1
        }
        XCTAssertTrue(chip.waitForHittable(timeout: timeout), "\(chipID) existe pero no es alcanzable.", file: file, line: line)
        chip.tap()
        let row = descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", rowPrefix))
            .firstMatch
        XCTAssertTrue(
            row.waitForExistence(timeout: timeout),
            "No se montó el selector de \(chipID) con filas (\(rowPrefix)…).",
            file: file, line: line
        )
        return row
    }

    /// Por qué no se asentó. Un teclado que existe ENTERO por debajo de la ventana y no se mueve es el del modo «teclado
    /// físico» del simulador (`HardwareKeyboardLastSeen`, `testing.md`), no uno que entra: medido el 2026-11-16 (iOS 27.2),
    /// el caso del monto 0.01 caía 3 de 3 con el teclado quieto en y=891 y el aviso culpaba a la animación. No se da por
    /// quieto: el que ENTRA arranca en ese mismo sitio, y tocar antes de tiempo pierde el toque (medido el 2026-10-09).
    private func settleFailureMessage(_ chipID: String) -> String {
        let keyboard = keyboards.firstMatch
        let windowMaxY = windows.firstMatch.frame.maxY
        if keyboard.exists, keyboard.frame.minY >= windowMaxY {
            return "\(chipID): el teclado existe pero está fuera de la pantalla (y=\(Int(keyboard.frame.minY))). "
                + "El simulador está en modo «teclado físico»: bórralo (`xcrun simctl erase <udid>`) y repite. No es la app."
        }
        return "\(chipID) no dejó de moverse (¿el teclado sigue entrando o saliendo?)."
    }

    /// El borde de arriba de lo que tapa a `chip` desde abajo: el teclado, o la barra fija de «Guardar» de «Nuevo
    /// registro» (sin teclado, su línea de lo que falta y el botón; con teclado, desde la hoja B1, la barra de encima del
    /// teclado entera: la fila Hoy · Cuenta · # y, debajo, «Agregar otro» y «Guardar»). `nil` si nada lo pisa. Un chip
    /// que vive DENTRO de la barra (cuenta, «#») no lo tapa ella.
    private func selectorChipCoverTop(over chip: XCUIElement) -> CGFloat? {
        let chipFrame = chip.frame
        let keyboardBar = descendants(matching: .any)["new_transaction_keyboard_bar"].firstMatch
        let covers = [
            keyboards.firstMatch,
            descendants(matching: .any)["new_transaction_missing_line"].firstMatch,
            buttons["new_transaction_save"].firstMatch,
            keyboardBar,
        ]
        let tops = covers.compactMap { cover -> CGFloat? in
            guard cover.exists else { return nil }
            let frame = cover.frame
            if cover == keyboardBar, frame.contains(CGPoint(x: chipFrame.midX, y: chipFrame.midY)) { return nil }
            // Pisa si su borde de arriba queda por encima del de abajo del chip, también con el chip ENTERO por debajo:
            // la barra y el teclado llegan hasta el borde de la pantalla. Con la fila de categorías a un toque (decisión 21
            // de 2.3) y una cuenta en dólares, el chip de categoría quedaba bajo «Guardar», sin solaparse con el botón, y
            // el toque caía en la barra (medido el 2026-11-11 en el vídeo del `.xcresult`).
            return frame.minY < chipFrame.maxY ? frame.minY : nil
        }
        return tops.min()
    }

    /// Abre un selector desde su chip y elige su primera fila (sin acoplarse al nombre del seed).
    func chooseFirstSelectorRow(
        chip chipID: String,
        rowPrefix: String,
        timeout: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        openSelectorFirstRow(chip: chipID, rowPrefix: rowPrefix, timeout: timeout, file: file, line: line).tap()
    }

    /// Espera a que el teclado termine de entrar o salir y `element` esté quieto: tres lecturas
    /// seguidas con el teclado en su sitio y el mismo marco. Devuelve `false` si no se asienta
    /// antes de `timeout`.
    ///
    /// **El plazo acota el movimiento, no el coste de leer** (medido el 2026-10-10 en la tanda 2 del
    /// CI, iPhone 17 Pro iOS 26.5): en un runner frío cada consulta a la UI tarda 1–3,5 s y una
    /// vuelta del bucle hace tres, así que en 5 s cabían dos lecturas y nunca la tercera. El helper
    /// devolvía «no dejó de moverse» con todo quieto, y `test_distributionHeroFollowsANewRecord`
    /// caía 3 de 3. Por eso se hacen siempre las `minimumReads` aunque el plazo venza a mitad: son
    /// las justas para poder concluir «quieto». Si en ellas algo se mueve, sigue saliendo `false`.
    func waitForSettledLayout(of element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        let windowMaxY = windows.firstMatch.frame.maxY
        // La que fija el marco y dos iguales detrás.
        let minimumReads = 3
        var reads = 0
        var lastFrame: CGRect?
        var stableReads = 0
        while Date() < deadline || reads < minimumReads {
            reads += 1
            let keyboard = keyboards.firstMatch
            // Entrando o saliendo, el teclado asoma por debajo de la ventana.
            let keyboardSettled = !keyboard.exists || keyboard.frame.maxY <= windowMaxY + 0.5
            let frame = element.frame
            if keyboardSettled, frame == lastFrame {
                stableReads += 1
                if stableReads >= 2 { return true }
            } else {
                stableReads = 0
            }
            lastFrame = frame
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        }
        return false
    }

    // MARK: - Menú (···) de Registros

    /// El menú (···) de la toolbar de Registros (tab Registros de Estadísticas /
    /// RecordsStandaloneView). Visible solo en modo normal (no en modo selección).
    /// Señal canónica de "estamos en la lista de Registros en modo normal".
    var recordsOverflowMenu: XCUIElement { buttons["records_overflow_menu"] }

    /// Abre el menú (···) de Registros y toca "Filtrar". El botón `filters_toolbar_button`
    /// vive ahora DENTRO del menú (antes era un botón directo del toolbar).
    func openRecordsFilters(timeout: TimeInterval = 10) {
        let menu = recordsOverflowMenu
        XCTAssertTrue(menu.waitForExistence(timeout: timeout), "No apareció el menú (···) de Registros.")
        menu.tap()
        let filters = buttons["filters_toolbar_button"]
        XCTAssertTrue(filters.waitForExistence(timeout: timeout), "El menú (···) no ofreció 'Filtrar'.")
        filters.tap()
    }
}

extension XCUIElement {
    /// Espera (sin sleeps) a que el elemento sea REALMENTE alcanzable por un tap.
    /// `exists` solo dice que está en el árbol de accesibilidad; `isHittable` añade
    /// que tiene un punto de impacto válido — la diferencia entre un tap que actúa y
    /// uno que se sintetiza en `{-1, -1}` y se pierde sin error. El predicate
    /// re-consulta, así que absorbe la animación de cierre de un sheet.
    ///
    /// Consultar `isHittable` de un elemento que NO existe lanza, así que llamar a
    /// esto siempre DESPUÉS de `waitForExistence`.
    func waitForHittable(timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"),
            object: self
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
