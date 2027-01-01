//
//  AppBootstrapper.swift
//  Yala
//
//  Centraliza la inicialización de servicios y tareas de arranque.
//  Resuelve ARCH-005: Inicialización dispersa en YalaApp.
//

import CloudKit
import CoreData
import GoogleSignIn
import OSLog
import SwiftData
import SwiftUI
import UserNotifications
import WidgetKit

/// Centraliza la inicialización de la app y gestión del ciclo de vida.
@MainActor
final class AppBootstrapper {

    // MARK: - Singleton

    static let shared = AppBootstrapper()

    // MARK: - Services (for @Environment injection)

    let sessionState = SessionState.shared
    let currencyConverter = CurrencyConverter.shared
    let exchangeRateService = ExchangeRateService.shared
    let imageVisionService = ImageVisionService.shared
    let voiceTranscriptionService = VoiceTranscriptionService.shared
    let transcriptionParserService = TranscriptionParserService.shared
    let draftService = DraftService.shared
    let entityDeletionService = EntityDeletionService.shared
    let transactionService = TransactionService.shared
    let budgetAlertService = BudgetAlertService.shared
    /// M1: la puerta de dominio decide si estas 76 properties viven en el cajón del dueño o en el de
    /// la visita. Es el ÚNICO constructor de producción — el resto son `#Preview`.
    let appPreferences = AppPreferences(defaults: UserDefaults.standard)

    // MARK: - Panel Action (Control Center / widgets)

    enum PanelAction {
        case newTransaction
        case voiceEntry
        case imageEntry
    }

    // MARK: - State

    private(set) var isInitialized = false
    /// Enlaces que llegaron antes de `isInitialized` y deciden algo al tratarse (puerta Pro, consentimiento, eje de
    /// sesión): se apartan y se tratan al terminar el arranque (`EntryReadinessLogic`). Viven en memoria a propósito:
    /// si el proceso muere antes, la foto compartida sigue en `PendingImages/` y la recoge el paso 21.
    @ObservationIgnored private var entryURLsAwaitingBootstrap: [URL] = []
    /// Un `bootstrap` en curso. Ver la guarda al principio de `bootstrap(container:)`.
    @ObservationIgnored private var isBootstrapping = false
    private var subscriptionCheckTask: Task<Void, Never>?
    /// C-8: sync del entitlement de CUENTA, fuera del camino crítico del boot (hace red).
    private var accountEntitlementTask: Task<Void, Never>?
    private var remoteChangeTask: Task<Void, Never>?
    private var remoteChangeLeadingFired = false
    private var lastNotificationCheckDate = Date.distantPast
    private var lastProcessDuePaymentsDate = Date.distantPast
    /// El paso 4 del arranque espera a tener el almacén al día antes de crear borradores (card YAL-380): mientras tanto,
    /// el primer plano no los crea con datos viejos.
    private var bootDuePaymentsWaitingForStore = false
    private let logger = Logger(subsystem: "com.yala", category: "Bootstrap")
    /// Cached on the main actor so the `.transactionsImportedFromSync` observer
    /// can resolve it without capturing a non-Sendable `ModelContext` in its
    /// `@Sendable` callback closure.
    private var raceCleanerModelContext: ModelContext?
    /// Cached on the main actor so the `.NSPersistentStoreRemoteChange` observer
    /// can run the subcategory dedup without capturing a non-Sendable `ModelContext`.
    /// Live Activities 2.4 lo lee (`LiveActivities24Contexto`): es el contexto del almacén montado, y se suelta en el swap.
    private(set) var remoteChangeModelContext: ModelContext?
    /// Llegó un ajuste de avisos y lo programado todavía es con el de antes (`reprogramarAvisosPorAjustes`).
    private var ajustesDeAvisosPendientes = false
    private var reprogramacionPorAjustes: Task<Void, Never>?
    /// Token del observer del fan-out del Modo Nube (paso 14.7, DARK). Retenido para poder removerlo
    /// (fix MENOR del review de I9: descartarlo con `_ =` lo hacía irremovible).
    private var cloudSyncFanOutObserver: NSObjectProtocol?

    /// **R4: los cuatro observers de `NotificationCenter` de este bootstrap se instalan UNA vez por
    /// PROCESO, no una vez por bootstrap.** Hasta el swap de persona in-process las dos cosas eran lo
    /// mismo (`bootstrap` corta en `isInitialized` y nadie lo reponía), y ninguno de los cuatro guarda su
    /// token ⇒ un segundo bootstrap los duplicaría y no habría forma de retirarlos: cada
    /// `.NSPersistentStoreRemoteChange` dispararía dos veces el coalescing, y el race-cleaner correría
    /// dos veces por import. Ninguno de ellos captura el `ModelContext` (leen la propiedad del singleton,
    /// que el swap sí repone), así que sobrevivir al remonte es correcto — lo que no puede es multiplicarse.
    private var lifecycleObserversInstalled = false

    // MARK: - Initialization

    private init() {
        // Private to enforce singleton
    }

    // MARK: - Bootstrap

    /// Ejecuta todas las tareas de inicialización al arrancar la app.
    /// Llamar desde el .task{} de YalaApp.
    func bootstrap(container: ModelContainer) async {
        IntentSignalBreadcrumb.bootstrapEntered(alreadyInitialized: isInitialized)
        guard !isInitialized else { return }
        // Con varias ventanas, si la líder se cierra a mitad del arranque la que asciende vuelve a llamar aquí: el
        // primero sigue corriendo (casi ningún paso mira la cancelación), así que el segundo no arranca otro en
        // paralelo. Va antes del `defer` de abajo: este `return` no debe dar el arranque por asentado.
        guard !isBootstrapping else { return }
        isBootstrapping = true
        defer { isBootstrapping = false }

        // El shell no drena intents (ni monta covers) hasta que el arranque asienta: un
        // `fullScreenCover` montado con el bootstrap en curso se queda pegado y la app deja
        // de responder a los taps (blocker `bootstrapPending` de la matriz de readiness —
        // ver `SessionState.isBootstrapSettled`). `defer` y no una asignación al final:
        // ningún camino de salida puede dejar el shell bloqueado para siempre.
        defer { SessionState.shared.isBootstrapSettled = true }

        let context = container.mainContext
        // Antes de la primera espera: el Panel ya calcula mientras el arranque sigue, y sin el almacén el conversor usa la
        // tabla de reserva (el saldo salía a 3,72 en vez de al tipo de cambio guardado, y nada lo recalculaba).
        currencyConverter.setContext(context)
        // Tarjeta con varias divisas (entrega 3): el filtro de cuentas de sesión incluye las líneas de la tarjeta elegida, y
        // para eso necesita leer las cuentas del contenedor montado. Antes de nada que pueda escribir un filtro.
        SessionState.shared.installAccountLinesSource(context)
        // Y las monedas con registros, para la guarda del monto (`revalidateAmountCurrency`).
        SessionState.shared.installCurrenciesWithRecordsSource(context)

        let uiTestActive = UITestHooks.isActive
        #if DEBUG
        // «Comercios en común» bajo XCUITest: estado en memoria y sin disco desde el arranque. La siembra de
        // `handleBecameActive` sola dependía de que la escena llegara a `.active` antes de que la prueba tocara Perfil, y
        // si no llegaba, apagar «Aportar» se guardaba en disco (29-nov-2026). `bootstrap()` corre antes de `uitest_ready`.
        if uiTestActive {
            ComerciosEnComun.shared.prepararParaUITest(UserDefaults.standard.string(forKey: "uitest-comercios-comun-lista"))
        }
        #endif
        // Nota: applyUITestHooksEarly (reset/pro/skip-onboarding) se aplica en
        // YalaApp.init(), ANTES del primer render — no aquí. En el .task de bootstrap
        // competía con el .task de ContentView.checkInitialSyncState, que leía
        // hasCompletedOnboarding=false y presentaba el Welcome Hero (cover sticky)
        // antes de que el flag se seteara → la app quedaba atascada en Welcome.

        // 0.0. CRITICAL: One-shot wipe de Cash Flow (bug sync 1.2.6 — ver CashFlowWipeService)
        //      Debe ir PRIMERO para minimizar ventana con outbox CloudKit corrupta en juego.
        //      Pérdida acotada a config local de Cash Flow (feature Pro nueva que nunca sincronizó).
        CashFlowWipeService.wipeCashFlowDataIfNeeded(in: context)

        // 0.0-cashflow. Los ajustes de un mes pasan de `CashFlowOverride.line` (campo REFERENCE en Production, que
        //      rechaza lo que la app escribe) a `cashFlowLine`. En cada arranque, idempotente: ver
        //      `CashFlowOverrideLineMigration`. Va aquí por lo mismo que el wipe: cuanto antes, menos tiempo con un
        //      registro que iCloud rechaza en la cola.
        //      Solo los grupos (línea + mes) que traen legado: el fundido de lo que llega por iCloud va en el 16.4.9,
        //      detrás de la puerta del import.
        CashFlowOverrideLineMigration.migrateIfNeeded(in: context, scope: .groupsWithLegacy)

        // 0.0-bis. EL EJE 1, backfilleado una sola vez (ADR 2026-09-09 «Sesiones — dos ejes»).
        //
        // Quien ya tiene el onboarding hecho y todavía no tiene marca es el parque existente: se le
        // escribe que SÍ tiene sesión privada. Sin esto, `confirmedPrivateSession` respondería «no puedo
        // afirmarlo» para siempre en esos teléfonos y «Vaciar datos» dejaría de ordenar el vaciado a los
        // demás dispositivos de su Apple ID — un apagón silencioso de una función que hoy existe.
        //
        // **Quién distingue la celda: la marca del mount neutro**, que arman las dos altas solo-grupos y
        // que sobrevive al barrido de preferencias por su prefijo. La primera versión de esta línea
        // escribía `true` sin preguntar, apoyada en que no hay usuarios solo-grupos; la review
        // adversarial midió que Grupos está al 100 en producción y que un alta suya cumple el gate de
        // abajo ⇒ se le habría escrito «tiene vida personal» para siempre. El porqué entero, con su
        // residual, está en `PrivateSessionMark.backfillIfNeeded`.
        //
        // Idempotente por presencia de la key: a partir del segundo arranque es un no-op, y en una
        // instalación fresca no corre porque el gate del onboarding no se cumple.
        PrivateSessionMark.backfillIfNeeded(
            hasGroupsOnlyNeutralMount: StorageModePersistence.isGroupsOnlyNeutralMountArmed(),
            hasCompletedOnboarding: UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding))

        // 0.0-bis-2. La marca de los grupos que conservó el aviso tardío, fuera si el onboarding ya está completo
        // (`groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`). La retira la transición del
        // onboarding en `ContentView`; esto recoge la que un kill dejó atrás, antes de que nada del Welcome la lea.
        LateNoticeKeptGroupsMark.retireIfOnboardingCompleted()

        // 0.0-ter. Y el espejo del eje al día, DESPUÉS del backfill y de los hooks pre-mount.
        //
        // `SessionState.shared` se construye en el prólogo de `YalaApp`, antes de que corra nada de esto,
        // así que en el arranque que consume un cierre de sesión armado el espejo se capturó con el valor
        // de ANTES del boot-wipe. Hoy ese desajuste queda tapado —ese camino aterriza en el Welcome— pero
        // es el que deja la shell y las lecturas persistidas contando cosas distintas, y lo cerró una
        // review adversarial en vez de un síntoma. Es un no-op cuando coinciden.
        sessionState.refreshPrivateSessionMirror()

        // 0.0-quater. La deuda de una activación privada que murió entre el eje y la subida, ANTES del merge del paso 0:
        // al revés, `applyRemoteValues` aplicaría las preferencias viejas del Apple ID sobre las recién elegidas. Con la
        // puerta cerrada (el kill fue antes del eje) la descarta sin subir; reactivar la vuelve a apuntar. Ticket
        // `full-activation-local-state-never-reaches-the-apple-id-kv`.
        PrivateBirthKeyValueHandover.consumeIfArmed()

        // 0. Sync preferences from iCloud (must be FIRST — other services read these)
        if !uiTestActive { PreferenceSyncService.shared.bootstrap() }

        // 0.1. Migración one-shot del override de idioma (UserDefaults.standard → App Group)
        //      Idempotente vía sentinel; sólo corre la primera vez post-update.
        LanguageManager.bootstrapMigrationIfNeeded()

        // 0.2. Cleanup one-shot del Keychain del antiguo bloqueo biométrico in-app (removido).
        //      Idempotente vía sentinel; no toca SwiftData.
        cleanupBiometricKeychainIfNeeded()

        // 0.5. Telemetría propia mínima (sustituye TelemetryDeck): arranque + ping diario
        //      (usuarios activos/día, dedup UTC client-side) + drain del spool de canarios.
        //      Bajo `-uitest` start() es no-op (guard interno) — cero red en XCUITests.
        MetricsService.start()
        MetricsService.dailyActivePingIfNeeded()
        // Lo que esperaba un «¿Era de prueba?» que no llegó a contestarse (iOS cerró Yala): se quedó (card 4b7h).
        NewUserMetrics.releaseWaitingAtLaunch(
            recordTutorialRunning: SetupChecklistManager.shared.isRecordTutorialRunning)

        // 0.55. Track session for upsell frequency capping
        ProUpsellService.shared.incrementSessionCount()

        // 0.6. Record first launch date for review prompt timing
        ReviewPromptService.recordFirstLaunchIfNeeded()

        // 0.7. El registro de sesiones que fecha el dueño de cada cambio de grupos (ticket
        //      `groups-outbox-rows-without-a-live-session-have-no-exit`). La primera vez que este build ve el teléfono,
        //      todo lo anterior es de la cuenta que ya estaba: la sesión guardada o, sin ella, la cuenta de grupos asociada.
        //      ANTES de cualquier drain —el canal de Grupos y el motor personal arrancan más abajo— y de cualquier inicio de
        //      sesión, que necesita pantalla. Idempotente: con el registro ya escrito no hace nada.
        SessionSignInLog.seedIfAbsent(
            sub: CloudAuthService.shared.currentUserID ?? GroupsAccountAssociation.shared.associatedSub)

        // 1. (Retirado el 2026-10-11.) El delegado de notificaciones ya no se asigna aquí: lo pone
        //    `YalaAppDelegate.didFinishLaunching`, antes de que termine el lanzamiento, porque desde este `.task` llegaba
        //    tarde para el toque que abre la app (ticket `notification-delegate-assigned-after-launch`).

        // 2. Load exchange rates (required for currency display)
        await loadExchangeRates(context: context)
        #if DEBUG
        // Seam de la card apsn: un arranque tan lento como el de un iPhone recién instalado.
        if let seconds = UITestHooks.slowBootstrapSeconds {
            do {
                try await Task.sleep(for: .seconds(seconds))
            } catch {
                print("AppBootstrapper: la espera del seam -uitest-slow-bootstrap se cortó: \(error)")
            }
        }
        #endif

        // 2.5. Migración Live Balance multi-divisa diferida — bulk recalc
        //      puede ser O(N) sobre miles de tx. Lanzamos en background tras
        //      bootstrap para no bloquear UI en cold launch.
        Task { @MainActor in
            await migrateToLiveBalanceIfNeeded(context: context)
        }

        // 2.55. Nombres de línea que se quedaron con el nombre viejo de su tarjeta (S30): renombrar la tarjeta no
        //       arrastraba sus líneas («BCP Débito Soles · USD» bajo «BCP Débito»). Idempotente y en cada arranque, así
        //       que arregla también la línea que llega tarde por sincronización. Guarda `Account` del store personal:
        //       detrás de la quiescencia del import, como el resto de escrituras del arranque.
        Task { @MainActor in
            await repairStaleLineNamesIfNeeded(context: context)
        }

        // 2.6. Barrido one-shot del signo del chat. Devuelve a negativo los gastos que
        //      `ChatAssistantViewModel.saveDraft` guardó con la magnitud sin firmar entre el
        //      2026-04-27 y el arreglo (PR #102). Diferido por el mismo motivo que el de arriba
        //      —recorre transacciones— y con su propio gate de quiescencia: escribe `TransactionItem`
        //      del store personal, así que un `save()` durante el import del restore dispararía el
        //      assert de SwiftData.
        //
        //      `!uiTestActive` como sus vecinos de los pasos 4, 4b y 4c. El seed de UI tests siembra
        //      A PROPÓSITO la forma que este barrido busca —`insert(amount: 200, sub: restaurants)`,
        //      comentado «DESYNC: categoría expense, monto POSITIVO» (`DevSeedTransactions.swift`),
        //      con `createdAt = now`— para demostrar que la app clasifica por CATEGORÍA y no por
        //      signo. Es, sembrado, el reembolso legítimo que el ticket dice que hay que respetar.
        //
        //      MEDIDO el 2026-09-08, y NO es lo que yo esperaba: quitando este gate,
        //      `IncomeExpenseClassificationUITests` sigue pasando. El barrido no llega a pisar el
        //      fixture, porque antes espera `awaitPersonalStoreReady()` y el test termina en ~15 s.
        //      O sea que el gate no arregla un rojo: evita que ese verde dependa de GANAR UNA CARRERA
        //      contra un gate de hasta 120 s. Si algún día el seed se adelantara, el resultado no
        //      sería un rojo claro sino uno intermitente, que es el más caro de diagnosticar.
        //      Una migración de datos históricos no tiene nada que hacer sobre un store sembrado
        //      sintéticamente, y con el gate el resultado no depende del reloj.
        if !uiTestActive {
            Task { @MainActor in
                await repairUnsignedChatExpensesIfNeeded(context: context)
            }
        }

        // 2d. El papel de las subcategorías de transferencia y de ajuste (ticket
        //     `transfer-and-adjustment-subcategories-need-a-stable-role`). En CADA arranque —lo que llega sin papel
        //     puede llegar por iCloud o por el canal del Modo Nube en cualquier momento— y tras la quiescencia: escribe
        //     `Subcategory` del store personal. Mientras no corre, `Subcategory.systemRole` deduce el mismo papel.
        //     `!uiTestActive` como sus vecinos: los seeds de UI se leen con esa deducción.
        if !uiTestActive {
            Task { @MainActor in
                guard await awaitPersonalStoreReady(for: context) else {
                    SaveBreadcrumb.deferred("AppBootstrapper.subcategorySystemRoles", "import not quiescent")
                    return
                }
                SubcategorySystemRoleBackfill.run(context: context)
            }
        }

        // 3. Load subscription status
        await loadSubscriptionStatus()

        // 4. Process due scheduled payments (create inbox drafts). Espera a que el almacén esté al día, como sus vecinos
        //    (card YAL-380, 11-dic-2026): en la nube, con lo que este teléfono tenía antes de bajar, creaba el borrador de
        //    pagos que otro dispositivo ya había pagado (medido en producción: Disney+, Supabase y Prime Video). El tope es
        //    el de la espera (120 s); vencido, crea igual con lo que hay, y lo que sobre lo quita el barrido de copias
        //    (`retireDraftsOfPaidOccurrences`). Mientras espera, el primer plano no lo adelanta.
        if !uiTestActive {
            bootDuePaymentsWaitingForStore = true
            Task { @MainActor in
                defer { bootDuePaymentsWaitingForStore = false }
                // `false` es también la espera vencida: entonces crea igual; solo se calla con el almacén cambiado.
                _ = await awaitPersonalStoreReady(for: context)
                guard BootStoreLiveness.isMounted(context) else {
                    SaveBreadcrumb.deferred("AppBootstrapper.processDueScheduledPayments", "store swapped while waiting")
                    return
                }
                processDueScheduledPayments(context: context)
            }
        }

        // 4b. Materializar gastos de Apple Pay / dictados de Siri encolados por sus intents
        // (App Group → InboxDraft). Los intents ya no tocan SwiftData; la app crea los borradores
        // aquí (gateado por quiescencia). El refresh de UI lo cubre el `incrementDataVersion()` del
        // final del bootstrap. Por `InboundCaptureDrain`, que no drena con el borrado de cierre armado.
        if !uiTestActive {
            InboundCaptureDrain.drain(context: context)
            // Refrescar la caché que lee el intent de Siri (subcategorías para el LLM + divisa + si
            // hay cuentas). Read-only (no save) → seguro aunque el import de CloudKit siga en curso;
            // converge en cada foreground.
            SiriIntentContextCache.refresh(context: context, defaultCurrency: appPreferences.defaultCurrencyCode.rawValue)
            // La moneda que pondrá el borrador de un pago de Apple Pay, para que su notificación diga la misma (L15-8).
            ApplePayDraftService.refreshCurrencyHint(context: context)
        }

        // 5. Check for pending inbox drafts and notify user
        if !uiTestActive { checkForPendingInboxDrafts(context: context) }

        // 6. Seed default notifications for existing users
        seedDefaultNotifications(context: context)

        // 6.1. Deduplicate notifications (R9: handles CloudKit race during onboarding)
        NotificationService.shared.deduplicateNotifications(context: context)

        // 6.5. Cancel any old scheduled dynamic notifications (reports)
        // These use background tasks now, not iOS scheduling
        await NotificationService.shared.cancelDynamicNotifications(context: context)

        // 6.55. One-shot: toggle maestro de pagos honesto (decisión owner D2 2026-07-22).
        // DEBE correr ANTES de ensureNotificationsScheduled — con el gate ya honesto, un item
        // inactivo silenciaría este primer pass y el usuario perdería el día.
        ScheduledPaymentNotificationService.flipMasterToggleIfNeeded(context: context)

        // 6.6. Ensure static notifications are scheduled (handles reinstall/update case)
        await ensureNotificationsScheduled(context: context)

        // 7. Clean up stale pending images (>24h). La RECUPERACIÓN de imágenes pendientes
        // (checkForPendingSharedImage) se movió a post-`isInitialized` (paso 21, abajo):
        // correrla aquí la difería porque `isInitialized == false` → RouterEntryGate manda el
        // `.presentSharedImage` (no-serializable) al buffer, que lo descarta en silencio →
        // "no hace nada" en cold launch. Ver Bugs/qa_cold-launch-share-image-no-registro.
        SharedContainerService.clearOldPendingImages(olderThan: 86400)
        SharedContainerService.emptyPendingAudio(olderThan: 86400)

        // 8. Initialize services with context
        // (El conversor recibió el almacén al empezar, antes de la primera espera.)
        budgetAlertService.setContext(context)
        // DraftService se usa fuera del flujo del Inbox (opt-in de gastos/liquidaciones de
        // grupo), por lo que necesita el contexto desde el arranque y no solo just-in-time
        // como lo seteaban las vistas del Inbox.
        draftService.setContext(context)

        // 8.5. Migración V3: regen UUIDs + re-encode CSV mirrors en una sola save atómica.
        // Gated al hook `iCloudFirstImportCompleted` para garantizar que M2M está
        // hidratada antes de re-encodear (cierra el "flash vacío" causado por la
        // ventana lazy de CloudKit en cold launch). Task no-blocking — UI renderiza
        // antes de que la migración complete; mientras corre los readers usan el
        // resolver con fallback M2M.
        Task { @MainActor in
            let started = Date.now
            // Card dtex: la cuenta la dice `hasICloudAccount` (token de Drive O CloudKit `.available`), no el token solo.
            // Con iCloud Drive apagado y la sesión de iCloud abierta el espejo importa igual, y con el token esta
            // migración corría sin esperar sobre un store a medio importar. La respuesta de CloudKit llega asíncrona:
            // se espera con techo y, si no llega, decide el token como siempre.
            await iCloudSyncService.shared.awaitCloudKitAccountStatus(timeout: Self.bootAccountStatusTimeout)
            let decision = MigrationGateLogic.shouldWaitForCloudKit(
                isAccountAvailable: iCloudSyncService.shared.hasICloudAccount,
                hasCompletedFirstImport: iCloudSyncService.shared.hasCompletedFirstImport
            )
            var waitedForSync = false
            var importSettled = true
            if decision == .waitForHook {
                waitedForSync = true
                importSettled = await iCloudSyncService.shared.forceFetchAndWait(timeout: 15)
            }
            let waitDuration = Date.now.timeIntervalSince(started)
            migrateShortcutIDsAndRebuildCSVMirrors(
                context: context,
                waitedForSync: waitedForSync,
                importSettled: importSettled,
                waitDuration: waitDuration
            )
            // Cleanup de subcategorías duplicadas (post-migración: el re-sync masivo que
            // dispara la regen de shortcutID ya convergió aquí). Gateado por quiescencia.
            // También reporta posibles duplicados de Account/Tag (telemetría detectora).
            CategoryDeduplicationService.runDedupIfQuiescent(in: context)
            // Seed diferido de defaults de Panel: en `AppPreferences.init` se difirió para no
            // clobbear la config que el sync aún no había bajado. Aquí (post-hook, o sin cuenta
            // iCloud vía el gate de arriba) la decisión sobre fresh-vs-existente ya es segura.
            PanelPreferencesMigration.runIfNeeded(appPreferences: appPreferences)
            // La nota de salud a la vista, una vez, para quien nunca tocó Configurar Panel (opción A de Jürgen).
            PanelPreferencesMigration.showHealthOnceIfUntouched(appPreferences: appPreferences)
            // «Considerar a futuro» se guardaba solo en este teléfono: una vez, sube lo apagado al canal de preferencias
            // (tras el primer import, como la siembra del Panel, para unir lo que ya llegó de otro teléfono).
            FlujoFijosAFuturo.migrarLoLocalSiHaceFalta()
            // «Mi mes» se guardaba solo en este teléfono: una vez, sube el día y lo elegido con él (YAL-858).
            let preferenceSync = PreferenceSyncService.shared
            CicloDeCobroStore.uploadLocalValuesOnce(canPublish: preferenceSync.canPublish) { key, value in
                switch value {
                case .string(let string): preferenceSync.set(string: string, forKey: key.rawValue)
                case .bool(let bool): preferenceSync.set(bool: bool, forKey: key.rawValue)
                case .int(let int): preferenceSync.set(int: int, forKey: key.rawValue)
                }
            }
            // El orden de las etiquetas, igual (YAL-871).
            TagOrderUpload.uploadOnce(order: appPreferences.tagsSortOrderNames, canPublish: preferenceSync.canPublish) {
                preferenceSync.set(string: $0, forKey: PrefSyncKey.tagsSortOrderNames.rawValue)
            }
            // Y qué enseña el Resumen de Estadísticas (YAL-875), la mascota y los textos de ayuda (YAL-883).
            InsightsVisibilityUpload.uploadOnce(canPublish: preferenceSync.canPublish) {
                preferenceSync.set(bool: $1, forKey: $0.rawValue)
            }
            // Y la cifra que se ve en grande (YAL-881).
            CifraGrandeStore.uploadOnce(canPublish: preferenceSync.canPublish) {
                preferenceSync.set(string: $0, forKey: PrefSyncKey.mainFigure.rawValue)
            }
            // Y el tema, para la web (YAL-883).
            TemaEnLaCuenta.uploadOnce(canPublish: preferenceSync.canPublish) {
                preferenceSync.set(string: $0, forKey: PrefSyncKey.temaDeLaApp.rawValue)
            }
            // Y los ajustes de avisos: el general, el silencio y los interruptores (YAL-884).
            AvisosEnLaCuenta.subirUnaVez(canPublish: preferenceSync.canPublish) {
                AvisosEnLaCuenta.enviar($0, $1, por: preferenceSync)
            }
        }

        // 9. Update widget cache
        WidgetDataCache.updateCache(context: context)

        // 10. Register background tasks
        BackgroundTaskManager.shared.registerTasks()

        // 11. Set model container for background tasks and schedule first report task
        BackgroundTaskManager.shared.setModelContainer(container)
        BackgroundTaskManager.shared.scheduleNextReportTask(context: context)
        // Siembra inicial del widget-refresh — sin esto el request NUNCA entra a la cola: su único
        // otro submit vive DENTRO de su propio handler (re-programación), que jamás corre si nadie
        // sembró la primera vez (bug latente cazado en device durante el spike S7, 2026-07-09).
        // `submit` reemplaza el request pendiente por identifier → re-sembrar en cada boot es seguro.
        BackgroundTaskManager.shared.scheduleWidgetRefresh()

        // 12. Check if any report notifications should be sent now (app launch case)
        await ReportNotificationService.shared.sendDueReports(context: context)

        // 12.5–14.5. Los cuatro observers del ciclo de vida. **R4: por PROCESO, no por bootstrap** — el
        // swap de persona vuelve a llamar a `bootstrap` con el container nuevo y ninguno de los cuatro
        // guarda su token, así que reinstalarlos sería duplicarlos sin poder retirarlos. Las dos
        // propiedades de contexto que alimentan a dos de ellos SÍ se reponen en cada bootstrap (abajo),
        // que es lo que hace correcto que el observer sobreviva al remonte.
        raceCleanerModelContext = context
        remoteChangeModelContext = context
        if !lifecycleObserversInstalled {
            lifecycleObserversInstalled = true
            // 12.5. Observe exchange rate updates to invalidate the latest-rates cache
            observeExchangeRateUpdates()
            // 12.6. Al cambiar de día con la app abierta, la foto de los widgets se rehace (UX 2.2 · saldo de hoy)
            observeDayChangeForWidgets()
            // 13. Observe CloudKit remote changes to auto-refresh UI
            observeRemoteStoreChanges()
            // 14. Observe iCloud account changes — detect mismatch if container was created without CloudKit
            observeICloudAccountChanges()
            // 14.5 (M6). Observe TX imports from CKSync personal — autodelete drafts pendientes Caso A
            // cuyo splitExpenseID ya tiene TX cuenta real (race resuelto por sync).
            observeTransactionsImportedFromSync()
            // 14.58 (YAL-599). Los avisos cuya hora o encendido cambiaron en la web u otro iPhone, tras un tirón del Modo Nube.
            observeCloudChangesForReminders()
        }

        // 14.55 B1 (SIWA revoke 5.1.1(v)): composición de PRODUCCIÓN del hook de canje — el ÚNICO punto
        // que instala el closure real (AJUSTE #2 del brief: CloudAuthService no depende de
        // CloudAccountClient; el default nil = no-op). Gateado como 14.6: desde D-R1 paso 1 el gate está
        // ABIERTO también en producción, así que el hook se instala ahí — pero sin sign-in no se dispara
        // nunca. ContentView espera este bootstrap antes de mostrar UI → el hook está instalado antes de
        // cualquier sign-in interactivo.
        if CloudBackendConfig.isConfigured {
            SIWAExchangeSeam.installProductionHook()
        }

        // 14.56 Remote-config del Modo Nube (DIFERIDOS #34): fetch fire-and-forget de GET /config
        // (kill-switch de las ENTRADAS, §j.1/§j.2). Gateado por `isConfigured` —ABIERTO en producción
        // desde D-R1 paso 1: ÉSTE es el único tráfico nuevo que trajo aquel commit, y es deseado, porque
        // aquí viaja el aviso de versión obligatoria— y por `!uiTestActive` (hermeticidad: los XCUITests
        // no tocan red, como los pasos hermanos; bajo uitest los getters ya devuelven el default).
        // Coalescente con min-interval 6 h. Jamás bloquea el boot; el snapshot se lee en el
        // siguiente render de las superficies gateadas.
        if CloudBackendConfig.isConfigured && !uiTestActive {
            Task { await RemoteConfigClient.shared.refreshIfDue() }
        }

        // 14.6 Modo Nube — coordinator de migración (I14, P4). Dueño único del `MigrationRunner`. Gateado
        // por `CloudBackendConfig.isConfigured` (abierto en los dos schemes desde D-R1 paso 1: en
        // producción SÍ se instancia, y con fase `notStarted` sin efectos pendientes decide `.none`). Retoma una
        // migración/reversa matada a medias (journal transicional o efectos pendientes) ANTES del 14.7 y,
        // al quedar la fase estable, re-arranca el runtime del dominio (que P0 pudo cortar por fase
        // transicional). `startShared` del 14.7 es idempotente (no re-arranca si ya corre).
        if CloudBackendConfig.isConfigured {
            CloudMigrationController.configureShared(context: context)
            Task { await CloudMigrationController.shared?.resumeIfNeeded() }
        }

        // 14.65. ¿Sigue siendo el mismo Apple ID que montó esta sesión privada? (ADR §1).
        //
        // **En el arranque ADEMÁS del observer, y no solo en él**: `NSUbiquityIdentityDidChange` no se
        // entrega a una app que no está corriendo, y cambiar de cuenta de iCloud es justo el gesto que
        // suele hacerse con Yala cerrada. Sin esta línea, el cambio no se detectaría hasta el siguiente
        // cambio de cuenta.
        //
        // **Detrás del 14.6, no antes** (ticket `apple-id-change-boot-check-runs-before-the-migration-guard-can-see`):
        // su guard «no a mitad de una migración» lee el `uiState` del controller, que `configureShared` crea
        // y pinta en su `init`. Delante, el controller aún no existía y el arranque —justo el instante tras
        // un relanzamiento a mitad de migración— no tenía protección. El guard lee además el journal por su
        // cuenta, para cuando el controller no existe. Va FUERA del `if` del 14.6: sin backend configurado
        // también hay sesión privada que comprobar.
        //
        // Dentro del `if lifecycleObserversInstalled` NO, aunque lo parezca: esto no instala nada, es
        // una comprobación, y su idempotencia la da su propio latch por proceso.
        checkForAppleIDChange(trigger: "boot")

        // 14.7 Modo Nube runtime (I9). El gate del dominio (P0) lo corta en `.icloud` o en fase transicional
        // (default de producción HOY): ni observer, ni arranque, ni red. Va ANTES del paso 15 de Grupos
        // (no toca Grupos). El fan-out post-apply se cablea a la UI vía `.cloudSyncAppliedRemoteChanges`
        // (espejo del observer de CloudKit del paso 13 — `markRemoteChangePending`).
        if CloudSyncFlags.syncRuntimeEnabled {
            if cloudSyncFanOutObserver == nil {
                cloudSyncFanOutObserver = NotificationCenter.default.addObserver(
                    forName: .cloudSyncAppliedRemoteChanges, object: nil, queue: .main
                ) { _ in
                    Task { @MainActor in RemoteChangesFanOut.receive(isApplicationActive: UIApplication.shared.applicationState == .active) }
                }
            }
            Task { await CloudSyncRuntime.startShared(context: context) }
        }

        // 15. Canal de sync de Grupos → backend. Era el paso donde además arrancaba el CKSyncEngine de
        // Grupos; la Fase 3 se llevó ese transporte y con él el gate de sesión SECUNDARIA que lo protegía
        // (el engine estaba atado al Apple ID del OS, así que en secundaria habría sincronizado los grupos
        // del DUEÑO). El canal backend no tiene ese problema —va por el `sub` de la sesión Yala— y por eso
        // su propia condición ya contemplaba a la invitada.
        // G2 (DARK): NO-OP salvo con `groupsBackendEnabled` ON (jamás
        // en producción esta fase) — el guard interno retorna antes de tocar red o modelos.
        // `startIfEligible` re-gatea por flag+sesión internamente.
        if !uiTestActive {
            GroupsSyncClient.shared.startIfEligible(context: context)
        }

        // G8-2 (DARK): re-registro del push token de grupos al arrancar el canal (cubre el orden
        // token-antes-de-sesión y el boot). Self-gateado por flag+sesión → no-op total con el flag OFF.
        if !uiTestActive { PushTokenRegistrar.shared.attemptUpload() }

        // 16. Initialize Group Services (GC-03)
        GroupService.shared.setContext(context)
        GroupExpenseService.shared.setContext(context)
        GroupTransactionBridge.shared.setContext(context)
        WidgetGroupsRefresh.shared.setContext(context)
        BridgeModeResolver.shared.setAppPreferences(appPreferences)

        // 16.4. Cleanup duplicate SplitGroups from CloudKit sync race.
        // Runs sync (not Task) so consumers downstream see canonical groups only.
        SplitGroupDeduplicationService.deduplicateSplitGroups(in: context)

        // 16.4.1. Cleanup duplicate GroupBridgePreference records (CloudKit sync race
        // entre devices que crean override simultáneamente). Sync — el resolver consulta
        // el override desde el primer bridge call post-boot, mejor que no haya dups.
        GroupBridgePreferenceDeduplicationService.deduplicate(in: context)

        // 16.4.2. Cleanup overrides huérfanos (grupos abandonados o `isHiddenForAll==true`
        // que el observer/leaveGroup pudo perder por crash). Defensivo idempotente.
        Task { @MainActor in
            do {
                let descriptor = FetchDescriptor<SplitGroup>(
                    predicate: #Predicate<SplitGroup> { $0.isHiddenForAll == false }
                )
                let activeGroups = try context.fetch(descriptor)
                let activeZoneIDs = Set(activeGroups.map(\.cloudKitZoneID))
                try BridgeModeResolver.shared.clearOrphanOverrides(
                    activeZoneIDs: activeZoneIDs,
                    in: context
                )
            } catch {
                #if DEBUG
                print("AppBootstrapper: clearOrphanOverrides failed: \(error)")
                #endif
            }
        }

        // 16.4.4. **RETIRADO en la Fase 3.** Aquí se retomaba `GroupsIdentityPurgeIntent`, la purga del
        // dominio Grupos por cambio de Apple ID que se hubiera diferido. Su armador Y su drenador vivían los
        // dos DENTRO de `SplitSyncManager` (el retome era suyo; solo el call-site estaba aquí), así que el
        // borrado del transporte se lleva el mecanismo entero — no queda una intención sin drenador, queda
        // sin intención: nadie arma ya esa purga. Lo que la motivaba era el boot-guard de identidad iCloud,
        // que también muere con el transporte; el dominio de Grupos del canal vivo se aísla por el `sub` de
        // la sesión Yala, no por el Apple ID del OS. **Declarado como pérdida en el commit 1 de la Fase 3:**
        // un device que se actualice con el intent YA ARMADO en disco no ejecuta esa purga.
        //
        // El commit 2 borró además el TIPO (`GroupsIdentityPurgeIntent.swift`): sin armador, sin drenador y
        // sin un solo call-site, era la familia de `AppAttestClient.ensureRegistered()` — un tipo vivo
        // prometiendo una garantía que nadie ejerce. La key `yala.groups.pendingIdentityPurge` sobrevive
        // en el `UserDefaults` de quien la tuviera armada; es inerte, ya no la lee nadie.

        // 16.4.5. Safety net: hidden groups + removed-self cleanup que el observer pudo perder.
        // Corre ANTES de retryPendingBridges para que el bridge guard `isHiddenForAll` aplique.
        Task { @MainActor in
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.freezeOrphanedGroups", "import not quiescent")
                return
            }
            await freezeOrphanedGroupsAndRemovedSelves(context: context)
        }

        // 16.4.8. Reconciliar transfer pairs huérfanos (F1 legacy CSV imports + F3 collisions + F5 partner missing).
        // Pure-logic + telemetría. Idempotente — re-launches sin orphans son no-op.
        // Task-wrapped (no sync) para no bloquear cold launch en DBs grandes; downstream steps
        // (16.5 retryPendingBridges, etc.) no dependen del resultado.
        Task { @MainActor in
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.reconcileTransferPairs", "import not quiescent")
                return
            }
            TransferPairReconcileService.reconcileTransferPairs(in: context)
        }

        // 16.4.9. Ajustes de un mes del flujo de caja duplicados por iCloud (dos teléfonos que apuntaron el mismo mes):
        //      se queda uno, el mismo en todos los teléfonos. Detrás de la puerta porque los duplicados llegan
        //      importados, y guardar con el import en curso es el crash de `BootSaveGateLogic`. Los lectores ya
        //      enseñan el superviviente mientras tanto (ticket
        //      `cashflow-two-devices-with-the-same-month-adjustment-end-up-with-two`).
        Task { @MainActor in
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.cashFlowOverrideDuplicates", "import not quiescent")
                return
            }
            CashFlowOverrideLineMigration.migrateIfNeeded(in: context, scope: .all)
        }

        // 16.4.10. La categoría nueva que quedó a medias al cerrarse la app: el «+» de Categorías la inserta sin nombre y
        //      guardar su primera subcategoría la guarda así (lote 09 de mejoras necesarias 2.3). Solo mira si este
        //      teléfono dejó la marca; detrás de la puerta como el resto de guardados del arranque.
        Task { @MainActor in
            guard NewCategoryDraftMark.isArmed() else { return }
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.newCategoryDraftSweep", "import not quiescent")
                return
            }
            NewCategoryDraftMark.sweepIfArmed(in: context)
        }

        // 16.5. Retry bridge operations that failed in a previous launch
        Task { @MainActor in
            await retryPendingBridges(context: context)
        }

        // 16.5.5. Barrido de transacciones/borradores puenteados cuyo gasto o liquidación de grupo ya no
        // existe. DESPUÉS de `retryPendingBridges` en la lista, pero los dos son Tasks independientes y no
        // hay orden garantizado entre ellos — no lo necesitan: el retry CREA puentes que le faltan a un
        // gasto vivo y el barrido solo toca punteros que no resuelven, así que no compiten por ninguna
        // fila. Gateado por quiescencia como el resto de boot-saves del store personal, e idempotente sin
        // sentinel: es también la red que recoge lo que un des-puenteo del sync no llegara a hacer.
        //
        // DOS gates y son de cosas DISTINTAS, por eso van los dos: `awaitPersonalStoreReady` dice que es
        // seguro SALVAR el store personal; `awaitGroupsChannelEvidence` dice que el canal de Grupos ya
        // entregó, que es lo único que convierte «el gasto no está en el store» en «el gasto no existe».
        // Sin el segundo, el barrido corre siempre ANTES del primer pull —`startIfEligible` es síncrono en
        // el paso G2 y su ciclo tarda un viaje de red— y decidiría con el store de Grupos a medio poblar.
        Task { @MainActor in
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.orphanedBridgedTxSweep", "import not quiescent")
                return
            }
            guard await awaitGroupsChannelEvidence(context: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.orphanedBridgedTxSweep", "groups channel not fresh")
                return
            }
            OrphanedBridgedTxSweeper.sweep(context: context)
        }

        // 16.5.6. Retirada de los grupos de la era CloudKit (C3): se ocultan y se suelta el puente personal
        // que colgaba de ellos. Su transporte murió en la Fase 3 y desde C4 (`ad291c7f`) ya no puede nacer
        // ninguno más, así que este barrido no puede llevarse un grupo recién creado.
        //
        // UN SOLO gate, y la diferencia con el barrido de arriba no es un descuido: `awaitPersonalStoreReady`
        // hace falta porque esto SALVA el store personal, pero `awaitGroupsChannelEvidence` NO, porque la
        // pregunta es otra. Aquel decide «este gasto no existe», que es una afirmación sobre lo que un canal
        // todavía podría entregar; este decide «esta zona no pertenece a ningún canal vivo», y eso es estable:
        // un grupo del backend lleva `isBackendGroup = true` desde el instante en que su fila existe (las dos
        // ramas de `GroupsSyncClient.applyGroupMeta` y `GroupBackendMembershipService.createGroup`), y un
        // device recién instalado tiene el store de Grupos vacío ⇒ cero zonas ⇒ cero trabajo.
        //
        // Sin orden respecto del barrido de huérfanas, y no hace falta: sus conjuntos de zonas son DISJUNTOS
        // por construcción — aquel excluye las zonas sin canal backend, este actúa solo sobre ellas.
        Task { @MainActor in
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.legacyGroupsRetirement", "import not quiescent")
                return
            }
            // Fixture B2 (`-uitest-seed dead-pointer`): retire() en ESTE boot nilea
            // splitExpenseID y Mini vería una TX personal (falso verde del AC c).
            // Solo DEBUG + uitest + ese perfil. Release siempre retira. Producto intacto.
            #if DEBUG
            if UITestHooks.isActive, UITestHooks.seedProfile == "dead-pointer" {
                return
            }
            #endif
            LegacyGroupsRetirement.retire(context: context)
        }

        // 16.6. A13: Reconcile current user's displayName across groups.
        // Covers kill-app between acceptShare and performSilentSetup (SplitMember
        // would otherwise stay with the "Usuario" default forever). Idempotent.
        Task { @MainActor in
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.reconcileCurrentUserDisplayName", "import not quiescent")
                return
            }
            await reconcileCurrentUserDisplayNameIfNeeded()
        }

        // 16.8. Reconciliar join intents pendientes (PendingJoinStore): members de
        // zonas aceptadas cuyo SplitMember no llegó a nacer (kill-app / zona que
        // materializó tarde). El save del ensure comitea el mainContext compartido
        // → gated por quiescencia (patrón retryPendingBridges). Idempotente: si no
        // asienta, el propio reconciler difiere y reintenta en foreground/fetch.
        //
        // **Salvo con un enlace en este arranque y sin espejo montado** (card z81w, 2026-10-20): ahí no hay import que
        // pueda chocar con ese guardado, y la espera (`forceFetchAndWait(timeout: 15)` de un import que no va a llegar) era
        // lo que dejaba la bienvenida 10-15 s delante de «Conecta tu cuenta».
        let routesInviteNow = InviteOpeningLogic.routesWithoutImportWait(
            mountAttachesMirror: CloudSessionSignOut.personalMountAttachesMirror,
            storageMode: CloudSyncFlags.storageMode,
            tappedBackendInviteThisLaunch: PendingJoinStore.all().contains {
                guard let groupID = $0.backendGroupID else { return false }
                return GroupBackendInviteEntryHandler.isInviteTapArmed(groupID: groupID)
            })
        // L24b · YAL-73: una unión que falló sin red se reintenta en cuanto vuelve, con la app abierta.
        GroupJoinReconciler.startWatchingConnectivity()
        Task { @MainActor in
            let storeReady: Bool
            if routesInviteNow {
                storeReady = true
            } else {
                storeReady = await awaitPersonalStoreReady(for: context)
            }
            guard storeReady else {
                SaveBreadcrumb.deferred("AppBootstrapper.groupJoinReconcile", "import not quiescent")
                return
            }
            await GroupJoinReconciler.reconcile(trigger: .boot, context: context)
        }

        // 16.8.6. Batch "salir de todos mis grupos" (D10): reanuda un batch a medio ejecutar (kill-safe). DARK
        // (flag ON) y solo si quedó trabajo no-terminal en el intent persistido. Gateado por QUIESCENCIA (los
        // pasos mutan el mainContext compartido — el orquestador re-gatea por grupo, pero esperamos el import
        // como los demás Tasks de boot).
        if CloudSyncFlags.groupsBackendEnabled && !uiTestActive && GroupBatchLeaveStore.hasUnfinishedWork() {
            Task { @MainActor in
                guard await awaitPersonalStoreReady(for: context) else {
                    SaveBreadcrumb.deferred("AppBootstrapper.groupBatchLeaveResume", "import not quiescent")
                    return
                }
                await GroupBatchLeaveOrchestrator.resume(trigger: .boot, context: context)
            }
        }

        // Seed current iCloud user identity for groups and refresh local membership flags.
        // Fase 2 bis: entra por `GroupICloudIdentitySeed` (canal nuevo), NO por la fachada del transporte.
        // Este Task es el ÚNICO camino que puebla la identidad en CADA arranque —el resto la lee— así que
        // atarlo a un símbolo que la Fase 3 borra dejaba la key sin escritor en instalación fresca.
        Task { @MainActor in
            // Best-effort a propósito (era un `try?`, ahora con log dentro del seam): sin iCloud el canal
            // backend sigue resolviendo la identidad por el `sub` de la cuenta Yala.
            await GroupICloudIdentitySeed.seedIfNeededBestEffort()
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AppBootstrapper.refreshCurrentUserFlags", "import not quiescent")
                return
            }
            await GroupService.shared.refreshCurrentUserFlags()
        }

        // 16.9. C1 — el registro del consent de Grupos contra la cuenta.
        //
        // Tres cosas en una sola llamada, todas idempotentes y todas no-op sin sesión: adoptar el consent
        // LEGACY de este device (el que vivía en el iKV del Apple ID y nunca llegó a Yala) sellándolo con
        // el `sub`, RETOMAR el intent durable de una aceptación que no consiguió red, y traerse el consent
        // que esta persona ya dio en otro device.
        //
        // SIN `awaitPersonalStoreReady`, al revés que sus vecinos, y no por descuido: aquí no hay ningún
        // `save()` sobre el `mainContext` compartido —es `UserDefaults` y un request— así que el gate de
        // quiescencia no tiene nada que proteger, y esperarlo solo retrasaría el registro (o lo perdería
        // entero en un arranque cuyo import no se asienta, que es justo la cohorte que peor lo lleva).
        Task { @MainActor in
            await GroupsConsentRegistrar.shared.handleSignIn()
        }

        // g15_01: la CORRECCIÓN del tipo de cuenta. `GET /account/exists` solo se consulta en el
        // Welcome, antes de que haya sesión, así que sin este refresco una respuesta sin `kind` —un
        // gateway viejo, o caído en ese instante— dejaría la sesión en el modo equivocado hasta el
        // próximo sign-in. Es la mitad «con corrección» de la decisión de Jürgen (2026-09-09), y va
        // aquí por lo mismo que el consent: silencioso, sin bloquear el arranque y sin nada que
        // esperar.
        Task { @MainActor in
            await AccountKindService.shared.refresh()
            // Paso 10 · el SEGUNDO armador de la asociación, y no es un cinturón defensivo: cubre a quien
            // ya tenía sesión de grupos ANTES de que la asociación existiera como estado. Para esa
            // población no va a ocurrir ningún sign-in futuro, así que sin esto su fila de Ajustes diría
            // «no tienes cuenta de grupos» mientras la tiene, y la puerta de migrar no sabría cuál
            // promover. Mismo razonamiento —y mismo reparto de poblaciones— que el segundo armador de
            // `GroupsSessionHistoryMarker`.
            //
            // Va DESPUÉS del refresco a propósito: así el `kind` que se guarda es el corregido y no el
            // que el Welcome dedujo sin `kind` en la respuesta.
            GroupsAssociationRegistrar.syncFromLiveSessionIfNeeded(
                deviceState: CloudIdentityRoutingLogic.deviceState(
                    hasCompletedOnboarding: UserDefaults.standard.bool(
                        forKey: AppPreferences.Keys.hasCompletedOnboarding),
                    storageMode: StorageModePersistence.read(),
                    hasPrivateSession: PrivateSessionMark.hasPrivateSession()),
                identity: .live(CloudAuthService.shared),
                kind: AccountKindService.shared.current,
                store: GroupsAccountAssociation.shared)
        }

        // 17. Initialize Group Notification Service (GC-06)
        GroupNotificationService.shared.setContext(context)

        // 17.5. One-time backfill of SplitShare.groupZoneID for existing shares.
        // D2: gated on the personal first import (same mechanism as the V3 migration / group sync
        // gate) — this save touches the personal mainContext and must not land on a half-imported
        // graph. Idempotent: if the import doesn't settle in time, the sentinel stays unset and it
        // retries next launch.
        Task { @MainActor in
            guard await awaitPersonalStoreReady(for: context) else { return }
            migrateShareGroupZoneIDs(context: context)
        }

        // 17.6. YAL-937: las marcas «Sugerido por Yala IA» de una versión anterior suben con su pendiente. Mismo gate.
        Task { @MainActor in
            guard await awaitPersonalStoreReady(for: context) else {
                SaveBreadcrumb.deferred("AvisoBancoSugeridos.copiarAlPendiente", "import not quiescent")
                return
            }
            AvisoBancoSugeridos.copiarAlPendiente(context: context)
        }

        // 18. Initialize User Segment Service (GC-08)
        UserSegmentService.shared.setContext(context)
        UserSegmentService.shared.recalculate()

        // 19. Initialize Nudge Service (GC-09)
        NudgeService.shared.setContext(context)

        isInitialized = true

        // Los servicios de Grupos recién recibieron su contexto (paso 16). Una vista de Grupos ya
        // montada (tab inicial de "Solo Grupos") pudo hacer su primer `loadData()` con el contexto
        // aún nil y quedar vacía. Un bump de dataVersion dispara su `.onChange` → recarga con éxito,
        // sin que el usuario tenga que cambiar de tab.
        // Es un empujón, no un cambio de datos: el Panel no recalcula por él si nada cambió desde su carga
        // (`EmpujonFinDeArranque`, lote 7 de eficiencia; antes, dos cálculos completos en cada arranque en frío).
        EmpujonFinDeArranque.subir(SessionState.shared)

        #if DEBUG
        if uiTestActive { await applyUITestSeed(context: context) }
        // Lote P1: el paso 4 (vencidos → borradores) no corre bajo test y la siembra llega después; con el seam, corre aquí.
        if uiTestActive, UITestHooks.processDueScheduled { processDueScheduledPayments(context: context) }
        // Capa de IA liviana de la Bandeja (2.3.1): los dos cobros de Apple Pay del caso Apple One / iCloud, tras la siembra.
        if uiTestActive, UITestHooks.seedBandejaIAApple { await UITestHooks.materializeBandejaIAApple(context: context) }
        // Toque fingido en la notificación de Apple Pay: el pago que la notificación anuncia (los borradores de la semilla
        // son manuales y el aviso no los cuenta), materializado como en el paso 4, y el paso 5 repetido ahora que hay
        // cuentas, delante del paso 20 como en producción.
        if uiTestActive, UITestHooks.inboxNotificationTapMode != nil {
            if UITestHooks.notificationTapLink == "inbox" {
                UITestHooks.materializeApplePayPayment(merchant: "Wong", context: context)
            }
            checkForPendingInboxDrafts(context: context)
        }
        if uiTestActive, UITestHooks.inboxNotificationTapMode == "foreground" {
            Task { @MainActor in
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                NotificationService.routeTap(
                deepLink: UITestHooks.notificationTapLink, targetSessionID: nil,
                awaitsRemoteChange: UITestHooks.groupPushChangeKind != nil)
            }
        }
        // Card th4n: el cambio que trae el aviso de grupo. En frío, el pull del arranque sigue en vuelo cuando el toque abre
        // el grupo; delante, el del propio push empieza al llegar el aviso, medio segundo antes del toque.
        if uiTestActive, UITestHooks.groupPushChangeKind != nil {
            switch UITestHooks.inboxNotificationTapMode {
            case "cold":
                uitestStartGroupPushChange(context: context, lasting: .seconds(8), landsAfterFirstWaiter: .milliseconds(1500))
            case "foreground":
                Task { @MainActor in
                    do { try await Task.sleep(for: .milliseconds(3500)) } catch { return }
                    self.uitestStartGroupPushChange(context: context, lasting: .seconds(3))
                }
            default:
                break
            }
        }
        #endif

        // 20. Drain DeferredIntentBuffer: re-submit any RouterIntent that
        // arrived during pre-bootstrap or mid-onboarding.
        RouterEntryGate.shared.drainDeferredBuffer()

        // 20b. Los enlaces que llegaron durante el arranque y deciden con estado que ahora ya está cargado
        // (`EntryReadinessLogic`), en su orden de llegada. Van ANTES de la recuperación de la foto: si el enlace era
        // `shared-image`, encola la misma foto y el paso 21 colapsa con él por `id`.
        let awaiting = entryURLsAwaitingBootstrap
        entryURLsAwaitingBootstrap.removeAll()
        for url in awaiting { handleIncomingURL(url) }

        // 21. Recuperar imagen compartida pendiente (share extension → PendingImages/).
        // DEBE correr post-`isInitialized` y DESPUÉS del drain: así `submit(.presentSharedImage)`
        // pasa el gate y encola en AppRouter (el consumer .panel la drena al montarse) en vez
        // de diferirse a un buffer que no serializa el intent. Espeja la red de invites del
        // paso 19. Ver Bugs/qa_cold-launch-share-image-no-registro.
        checkForPendingSharedImage(site: "bootstrap")
        checkForPendingSharedAudio()

        // 21b. Una acción del Centro de Control que llegó antes del arranque se quedó en el App Group
        // (`EntryReadinessLogic.controlActionMayRun`): se trata ahora, con la suscripción ya cargada. Con el borrado de
        // cierre de sesión armado no se toca, como en `handleBecameActive`: lo encolado se lo llevaría el relanzamiento.
        if !StorageModePersistence.isSignOutWipeArmed() {
            checkForPendingControlAction()
        }

        #if DEBUG
        // Trigger del spike device S2 (purga de History en `.icloud` REAL — patrón UITestHooks).
        // Desde el 2026-12-09 respeta `CloudSyncFlags.historyPurgeEnabled` (`SpikeS2PurgeGate`): es el
        // interruptor que gobierna la purga en producción y está apagado desde el 2026-11-17 porque una
        // purga dejó vacío el store al volver a iCloud. `syncRuntimeEnabled` no sirve: está siempre en
        // `true`. Historia del spike: medía si `deleteHistory` sobre el container
        // compartido invalida el token del mirror personal de NSPersistentCloudKitContainer (y el del
        // CKSyncEngine de Grupos) en un device con datos reales. Lo corre el OWNER con el launch arg
        // EXACTO `-spike-s2-purge-history` (guion en el vault). Engine efímero: solo necesita el
        // helper + el corte seguro. **Desde el 2026-09-26 la purga corta en el ancla del drain personal
        // (`SyncCursor.lastDrainedTxAt`) y sin ancla no purga**: en `.icloud` no hay drain que la deje, así
        // que este spike sale `purged=0` sin haber purgado. Para volver a medirlo hace falta un cursor con ancla.
        switch SpikeS2PurgeGate.decide(
            arguments: ProcessInfo.processInfo.arguments,
            historyPurgeEnabled: CloudSyncFlags.historyPurgeEnabled
        ) {
        case .notRequested:
            break
        case .skippedPurgeDisabled:
            logger.notice("Spike S2: -spike-s2-purge-history ignorado: historyPurgeEnabled está apagado, no se purga nada")
        case .purge:
            let spikeEngine = CloudSyncEngine()
            let purged = spikeEngine.purgeHistoryOnce(context: context)
            logger.notice("Spike S2: purgeHistoryOnce purged=\(purged ?? 0, privacy: .public)")
        }
        #endif
    }

    #if DEBUG
    // MARK: - UI Test Hooks

    /// Aplicado desde `YalaApp.init()` cuando `-uitest`: reset / Pro / skip-onboarding.
    /// Orden: reset (wipe) primero; skip-onboarding re-setea sus flags tras el wipe.
    /// Se invoca antes del primer render para que `hasCompletedOnboarding` ya esté
    /// resuelto cuando ContentView decide qué pantalla mostrar.
    func applyUITestHooksEarly(context: ModelContext) {
        if UITestHooks.shouldReset {
            do {
                try DataWipeService.wipeAllUserData(in: context, reseedInitialData: false, broadcastSignal: false)
            } catch {
                print("UITestHooks: reset error: \(error)")
            }
            // `wipeAllUserData` preserva los modelos de grupos a propósito (el wipe real de
            // Settings no borra grupos compartidos — el usuario los abandona). En uitest sí
            // los limpiamos para aislar corridas: si no, re-sembrar el perfil `.grupos`
            // apilaría grupos duplicados ("Viaje a Cusco" x2) encima del residual.
            DevSeedGroups.reset(in: context)
            // Las fotos compartidas viven en el App Group y sobreviven al wipe: una que dejó un test la leería la
            // recuperación del arranque del siguiente (medido el 2026-10-10 con `SharedImageEntryUITests`).
            for url in SharedContainerService.pendingImageURLs() {
                SharedContainerService.removePendingImage(at: url)
            }
            SharedContainerService.emptyPendingAudio()
            // Lo mismo con el estado del atajo del banco (B2): bancos activados, contadores y pausa viven en el App Group.
            BankNoticeActivityStore.removeAll()
            // «Comercios en común» guarda en su propio fichero, fuera del almacén: un `aporta = false` que escribió una
            // prueba apagaba «Aportar» en las corridas siguientes de cualquier sesión (29-nov-2026).
            ComerciosEnComun.borrarEstadoParaUITest()
            // Estado limpio entre tests: el wipe de SwiftData no toca UserDefaults, así que
            // un test que reordena/oculta tabs (TabBarConfigView) contaminaría a los demás.
            // La barra de antes (`[.panel, .statistics, .planning]`), o la de una instalación nueva de 2.3 con
            // `-uitest-fresh-install` (Y23-15): las pruebas eligen Estadísticas y Planificación por la barra.
            TabBarDefaultsMigration.applyForUITest(freshInstall: UITestHooks.freshInstall)
            // La guía de «días después» sale una vez: su marca no viaja de una corrida a otra. Y el mazo de Primeros
            // pasos solo se ve en una instalación marcada como nueva: su test la marca (Y23-05, Y23-15).
            UserDefaults.standard.removeObject(forKey: LaterChartsGuideLogic.shownKey)
            // Y23-18: qué oferta se pidió y el aviso prometido tampoco viajan de una corrida a otra.
            UserDefaults.standard.removeObject(forKey: SetupCompleteTrialOfferLogic.pendingOfferKey)
            UserDefaults.standard.removeObject(forKey: SetupCompleteTrialOfferLogic.reminderOwedKey)
            UserDefaults.standard.removeObject(forKey: SetupCompleteTrialOfferLogic.offeredAfterRecordStepKey)
            UserDefaults.standard.removeObject(forKey: SetupCompleteTrialOfferLogic.triedMethodsKey)
            if UITestHooks.showsSetupDeck { SetupChecklistManager.shared.markAsNewInstall() }
            if UITestHooks.showsSetupDeck, let position = UITestHooks.setupDeckPosition {
                for step in SetupStepID.deck.prefix(max(0, position - 1)) { SetupChecklistManager.shared.markSkipped(step) }
            }
            // El avance guardado de las guías por pasos (L15-10): un test que deja una a medias la abriría a medias en
            // el siguiente.
            StepGuideProgressStore.guideIDs.forEach { StepGuideProgressStore.clear($0) }
            // Mismo motivo (UserDefaults sobrevive al wipe): limpiar flags de uitest que
            // contaminarían corridas posteriores con fallos engañosos:
            //  · `expensesOnlyMode` oculta el chip de Ingresos (InsightsTabView) → rompería el
            //    XCUI de clasificación income/expense. Se resetea también la copia YA construida
            //    en SessionState (leída de UserDefaults en su init, antes de este reset).
            //  · `seededGroupIDKey` stale apuntaría a un grupo ya borrado (stale ≠ nil) → el
            //    token `seeded-first` del deep link rutearía a un grupo fantasma.
            UserDefaults.standard.removeObject(forKey: AppPreferences.Keys.expensesOnlyMode)
            SessionState.shared.isExpensesOnlyMode = false
            //  · `-uitest-expenses-only` lo vuelve a encender ya limpio: arranca en «Solo gastos» sin pasar por
            //    Ajustes (auditoría «Solo gastos», 2026-10-26). Por el espejo, como el merge remoto: no publica.
            if UITestHooks.expensesOnly {
                SessionState.shared.isExpensesOnlyMode = true
            }
            //  · las dos marcas de la oferta de prueba (UX 2.2 · L1-12). El wipe las borra del disco, pero la
            //    copia de `SessionState` ya se leyó en su init. `-uitest-trial-offer-armed` la deja ARMADA sin
            //    momento, que es como queda un alta recién terminada.
            SessionState.shared.needsPostOnboardingTrial = UITestHooks.armTrialOffer
            SessionState.shared.trialOfferMomentReached = false
            //  · «Prueba terminada» ya enseñada (UX 2.2 · L17-6). Su drenaje la re-mide ahora, y la marca sigue a la
            //    suscripción (el wipe no la toca): sin esto, el primer test que la enseñara apagaba la de los demás.
            UserDefaults.standard.removeObject(forKey: "pro.trial.expiredSheetShown")
            //  · el «era Pro» que deja el escenario de fin de Pro (`kind=pro-ended`) si el test no llega a confirmar.
            UserDefaults.standard.removeObject(forKey: "yala.wasProUser")
            UserDefaults.standard.removeObject(forKey: UITestHooks.seededGroupIDKey)
            //  · el idioma elegido DENTRO de la app (`appLanguageOverride`, App Group + KV). Vive fuera de
            //    SwiftData y gana al `-AppleLanguages (es)` que fija `launchForUITest`: uno que quedara
            //    puesto —un arranque manual en un simulador en otro idioma basta— cambiaría el idioma de toda
            //    la suite y escondería el selector de idioma que vigila `LanguageSelectionUITests`. El setter
            //    es no-op si ya es `nil`, así que en el caso normal no toca el KV.
            LanguageManager.overrideLanguage = nil
            //  · el EJE 1 (`-uitest-group-invite` escribe la marca en `false` más abajo):
            //    misma clase que su vecina de arriba y PEOR, porque `cloudSync.*` está excluido del
            //    barrido de preferencias a propósito —para que la marca sobreviva a «Vaciar datos»—,
            //    así que sin esta línea NADA en el árbol la borra jamás. La corrida siguiente, aunque
            //    no pida solo-grupos, arrancaría creyendo que no hay sesión privada: las hojas de
            //    cerrar sesión y de vaciar cambian de celda, y el arranque MANUAL de Yala Dev en ese
            //    simulador queda igual de envenenado — la víctima que nadie mira.
            PrivateSessionMark.clear()
            //  · la marca de una «Eliminar cuenta» a medias (`cloudSync.*`, fuera del barrido): pegada, la corrida siguiente
            //    retomaría un cierre que borra el store sin que nadie lo pidiera.
            StorageModePersistence.clearAccountDeletedAwaitingLocalClose()
            UITestHooks.retireSignOutWipeArmForReset()
            //  · y su PAREJA, la marca del mount neutro solo-grupos. Limpiar el eje sin limpiar esto es
            //    peor que no limpiar ninguno de los dos, porque el backfill del arranque DERIVA el eje de
            //    esta marca: una corrida que arme el mount neutro —«Activar Yala completo» y las dos altas
            //    solo-grupos lo hacen— deja a las siguientes arrancando con la shell reducida a Grupos,
            //    aunque pidan lo contrario. Ninguna corrida la quiere sembrada de entrada —no hay seam que
            //    la escriba, `git grep`—: quien la necesita la arma durante el test, después de este bloque.
            //
            //    **Lo que costó, porque el número importa: un día entero y ocho XCUITest rojos.** El
            //    2026-09-13 esta key se quedó pegada en el simulador de esta Mac y con ella el backfill
            //    escribía `hasPrivateSession = false` en cada arranque: caían ocho tests de tres suites
            //    que no tienen nada que ver con Grupos (el Perfil sin «Organización», sin tab «Más», y las
            //    celdas de cierre C y D convertidas en la de solo-grupos). Medido en la sonda del arranque:
            //    `BACKFILL entrada raw=nil neutral=true` ⇒ salida `false`. Lo zanjó un `simctl erase`: con
            //    el simulador limpio las tres suites pasan sin tocar una línea de producción.
            //
            //    **Y la trampa que lo hizo tan caro, para el que venga:** esta línea NO alcanzaba aquella
            //    copia. `removeObject` medía `antes=true despues=true`, la key no aparecía en ningún
            //    dominio enumerable (`volatileDomainNames`, `persistentDomain(forName:)`) ni en el plist
            //    del contenedor, y sin embargo `object(forKey:)` la devolvía. ⇒ **cuando un `removeObject`
            //    no tenga efecto y la key no esté en ningún dominio, deja de buscar al escritor: es el
            //    simulador, y la salida es `simctl erase`.** Esta línea cubre el caso normal —la copia que
            //    sí vive en el contenedor de la app— que es el que se puede cerrar desde aquí.
            StorageModePersistence.clearGroupsOnlyNeutralMount()
            //  · la marca de un desasociar a medias (`GroupsDetachPendingPurge`): la escribe el
            //    CÓDIGO DE PRODUCCIÓN cuando el borrado local falla, y el caso con `-uitest-fail-wipe`
            //    la deja armada a propósito. Sobrevive al wipe de SwiftData —no es una fila, es una
            //    key— así que la corrida SIGUIENTE arrancaba con la sección ofreciendo «Terminar de
            //    soltar la cuenta» en vez de «Desasociar», y el rojo salía en el test de al lado.
            //    Medido el 2026-09-11: es lo que tumbaba el control negativo del seam. Misma familia
            //    que sus vecinas de aquí, con la diferencia de que ésta no la siembra un seam.
            GroupsDetachPendingPurge.clear()
            //  · el espejo local de la asociación de Grupos: lo siembra `-uitest-groups-association` más abajo y es
            //    `groups.*`, fuera de SwiftData. Pegado, la corrida siguiente vería «asociada sin sesión» donde espera
            //    «sin cuenta». Solo el LOCAL: el iCloud-KV es del Apple ID y el seam no lo toca.
            UserDefaults.standard.removeObject(forKey: GroupsAccountAssociation.localKey)
            //  · el testigo «la puerta de Grupos no pudo preparar este teléfono»: lo siembra
            //    `-uitest-groups-gate-wipe-failed` DESPUÉS de este bloque, y si su test cae antes de tocar «Volver» se
            //    quedaba en el simulador — `cloudSync.*`, fuera del barrido — y la puerta siguiente decía «no pudimos»
            //    sin haber intentado nada.
            GroupsGateWipeFailureMarker.clear()
            //  · la marca de los grupos que conservó el aviso tardío: la siembra `-uitest-late-notice-kept-groups` más
            //    abajo, y es `cloudSync.*`, fuera del barrido — sin esto la corrida siguiente vería los grupos de su seed
            //    como de quien está delante y no saldría el alert de «Es mi primera vez».
            LateNoticeKeptGroupsMark.clear()
            //  · identidad iCloud sembrada por `-uitest-icloud-identity`: se PERSISTE en defaults,
            //    así que sin esto una corrida con el arg dejaba al siguiente XCUITest resolviendo
            //    identidad contra un member que no es suyo. Es la trampa que `.claude/rules/
            //    testing.md` documenta como «un seam de QA que persiste pone rojos a los tests de
            //    otro target», y este seam decide QUIÉN ERES: contaminarlo es de los caros.
            GroupICloudIdentitySeed.forgetPersisted()
            GroupUserIdentityService.shared.clearCache()
            //  · Remote-config (DIFERIDOS #34): el snapshot/toggle de una corrida manual en el
            //    mismo sim es estado pegajoso de la MISMA clase (los getters ya cortan bajo
            //    uitest — esto es limpieza de cinturón para corridas manuales posteriores).
            #if DEV_BUILD
            UserDefaults.standard.removeObject(forKey: CloudRemoteFlags.debugForceOffKey)
            UserDefaults.standard.removeObject(forKey: CloudRemoteFlags.debugAICloudExploreForceOnKey)
            #endif
            UserDefaults.standard.removeObject(forKey: CloudRemoteConfigStore.snapshotKey)
            //  · Telemetría propia: spool/guard-del-día/one-shots de registro son keys `metrics.*`
            //    pegajosas de `.standard` (misma clase que el snapshot de remote-config). El
            //    servicio NO arranca bajo uitest, pero una corrida manual previa las deja.
            MetricsService.resetLocalState()
            //  · Consent de Grupos (`-uitest-groups-consent`): su snapshot (y las 2 keys del formato
            //    anterior a C1, que un simulador viejo puede seguir teniendo) son UserDefaults de la
            //    MISMA clase pegajosa. Sin esto, una corrida CON el arg dejaría el consent aceptado
            //    para la siguiente, y un test que espera ver el gate de consent pasaría en verde sin
            //    haberlo ejercitado nunca. Se limpian aquí y se re-siembra abajo si el arg viene.
            GroupsConsentState.clear()
            //  · C2 · el latch «este device tuvo sesión de Grupos alguna vez». Es de la MISMA clase
            //    pegajosa y peor: es MONOTÓNICO, así que una sola corrida con `-uitest-fake-cloud-session`
            //    lo arma —el `onAppear` del tab lo hace— y desde ahí TODAS las siguientes verían el empty
            //    state de re-entrada donde debe salir el de alta, en verde y sin haberlo ejercitado. Y lo
            //    heredaría también un arranque manual del simulador.
            UserDefaults.standard.removeObject(forKey: GroupsSessionHistoryMarker.key)
            //  · Predeterminados del Panel: el centinela de siembra es MONOTÓNICO y de la
            //    misma clase pegajosa. Una sola corrida lo deja armado y, desde ahí, la
            //    siembra no vuelve a ejecutarse nunca: un test de «lo que ve un usuario
            //    nuevo» pasaría a medir lo que dejó la corrida ANTERIOR, en verde y sin
            //    haber ejercitado nada. Se limpian el centinela y las ocho claves que
            //    escribe, o el estado sobreviviente enmascara al que se quiere probar.
            //    Hay que barrer las TRES superficies. El iKV del simulador es la que
            //    más engaña: `PanelPreferencesMigration` decide «usuario existente en
            //    device nuevo» por la sola PRESENCIA de estas claves ahí, así que una
            //    corrida anterior que las empujó hace que la siguiente se salte la
            //    siembra y marque el centinela sin sembrar — dejando el Panel con TODO
            //    visible y un test de predeterminados en rojo por contaminación.
            //    El iKV va por `OwnerKeyValueStore`, nunca crudo: en sesión secundaria
            //    ese store es el del DUEÑO y la puerta es quien lo impide.
            for key in AppPreferences.Keys.panelDefaultsUITestResetKeys {
                UserDefaults.standard.removeObject(forKey: key)
                UserDefaults.standard.removeObject(forKey: key)
                OwnerKeyValueStore.shared.removeObject(forKey: key)
            }
            //    Y borrar no basta: `appPreferences` es propiedad almacenada de este
            //    bootstrapper, así que ya está construido —y con los valores viejos en
            //    memoria— cuando esto corre. Se siembra aquí, a mano, en vez de dejarlo
            //    al paso 8.5: así el estado de partida es el de una instalación recién
            //    hecha pase lo que pase con el iKV, que es lo único que hace honesto a
            //    un test de «lo que ve un usuario nuevo».
            //    Y la copia en memoria se vacía antes: si ya valía lo mismo que los predeterminados, sembrar sobre
            //    ella no escribía nada y el siguiente arranque sin reset enseñaba todas las secciones.
            appPreferences.reseedPanelDefaultsAfterDiskWipe()
        }
        // Estado Pro determinista según el launch arg, EFÍMERO y sin rastro en disco.
        // Va incondicional (no solo bajo `-uitest-reset`): también hay que fijar el estado
        // en los launches con `reset: false`, y la purga tiene que correr en TODOS.
        // Esto era `toggleDevProTier()`, que persistía `dev.forceProTier` y contaminaba al
        // host de unit tests —mismo bundle `.dev`— hasta ponerlo en rojo. El porqué completo
        // está en `StoreKitManager.applyUITestProTier(_:)`.
        StoreKitManager.shared.applyUITestProTier(UITestHooks.forcePro)
        // Onboarding + Welcome Chooser dados por vistos, EFÍMERO y sin rastro en disco. Igual que
        // la línea de arriba, va incondicional: los launches que SÍ quieren ver el onboarding
        // necesitan la purga tanto como estos la necesitan puesta. Esto eran cuatro
        // `UserDefaults.standard.set(true, forKey:)` que persistían y no limpiaba nadie, así que
        // tras cualquier XCUITest abrir la app A MANO en ese simulador saltaba las dos pantallas.
        // El porqué completo está en `UITestEphemeralDefaults`.
        UITestEphemeralDefaults.applyOnboardingAlreadySeen(
            UITestHooks.skipOnboarding || UITestHooks.forceGroupInvite || UITestHooks.welcomeAfterAdoptExit
        )
        // Modo solo-grupos determinista: onboarding saltado (arriba) + eje 1 apagado + tab Grupos
        // seleccionado. El init de SessionState no deriva el tab, así que se setea explícitamente
        // (idempotente; no-op en release vía hasArg).
        // Identidad iCloud sembrada: síncrona y sin red. Va ANTES de cualquier resolución para que
        // el primer render ya vea la identidad — si llegara después, el test mediría la ventana en
        // vez del comportamiento.
        if UITestHooks.seedICloudIdentity {
            GroupICloudIdentitySeed.adopt(UITestHooks.uitestICloudRecordName)
        }
        // La asociación de Grupos, sembrada en local antes del primer render de Ajustes (ticket
        // `uitest-seam-for-a-seeded-groups-association`). Con sesión fingida, la sección ofrece desasociar y la marca de un
        // desasociar a medias se puede sellar; sin ella, es la celda del segundo móvil.
        if UITestHooks.seedGroupsAssociation {
            GroupsAccountAssociation.shared.seedLocalForUITest(
                sub: UITestHooks.uitestGroupsAssociationSub, provider: "apple")
        }
        // El estado que deja el aviso tardío al conservar los grupos: la marca, atada a la sesión que haya —el llavero del
        // simulador puede guardar una real de otra corrida, y con «sin sesión» apuntado no valdría—. Va con el seed
        // `solo-grupos-tras-aviso` y el Welcome visible (`groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`).
        if UITestHooks.lateNoticeKeptGroups {
            LateNoticeKeptGroupsMark.recordNow()
        }
        if UITestHooks.forceGroupInvite {
            // El seam siembra la celda ENTERA, o el XCUITest solo-grupos correría con la marca que dejó
            // la corrida anterior en ese simulador (o con el default conservador, que dice justo lo
            // contrario de lo que el test quiere montar).
            SessionState.shared.hasPrivateSession = false
            // Esto corre en `YalaApp.init`, antes de que exista ninguna ventana: la pestaña la recoge la primera.
            SceneRegistry.shared.firstWindowMainTab = .groups
        }
        // `-uitest-groups-consent`: consent de Grupos por sembrado DIRECTO de su snapshot local. NO se usa
        // `GroupsConsentRegistrar.register()` a propósito: ese camino arma el intent durable y lanza un
        // request al gateway, y un XCUITest no debe registrar consents contra ninguna cuenta.
        //
        // El snapshot va SIN sellar (`userID: nil`), que es lo correcto y no un atajo: el simulador nunca
        // tiene sesión de nube real —`-uitest-fake-cloud-session` fuerza `hasSession` y deja
        // `currentUserID` en `nil` a propósito, para que el tráfico HTTP siga en CERO— así que no hay `sub`
        // con el que sellarlo. `GroupsConsentDecisionLogic` acepta el snapshot sin sello mientras no haya
        // una sesión que lo CONTRADIGA, que es exactamente este caso. Va DESPUÉS del bloque de reset, que
        // borra el snapshot.
        if UITestHooks.groupsConsentAccepted {
            GroupsConsentState.write(GroupsConsentSnapshot(
                userID: nil, textVersion: GroupsConsentText.version, acceptedAt: Date()))
        }
        // El What's New de la versión corriente se marca visto en todo arranque
        // uitest: con contenido publicado para la versión (WhatsNewConfig), el sheet
        // intercepta el primer tap de cualquier XCUITest post-onboarding. Salvo que el
        // test pida otro estado con `-uitest-last-seen-version` (ver `UITestHooks`).
        switch UITestHooks.lastSeenAppVersionOverride {
        case "keep":
            break
        case "none":
            UserDefaults.standard.removeObject(forKey: "lastSeenAppVersion")
        case let version?:
            UserDefaults.standard.set(version, forKey: "lastSeenAppVersion")
        case nil:
            let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
            UserDefaults.standard.set(currentVersion, forKey: "lastSeenAppVersion")
        }
        // La oferta de prueba pendiente que deja la 2.0.4 tras «Restaurar» (`UITestHooks.pendingTrialOffer`). Y con
        // `-uitest-reset` sin el seam, la de la memoria se baja también: `SessionState` la leyó de `UserDefaults` al
        // construirse, ANTES de que el reset borrara la clave, así que una oferta que un test anterior dejó sin presentar
        // (el seam, o un onboarding que la arma y termina antes de drenarla) tapaba el siguiente test entero (medido en el
        // gate del 2026-10-19: once XCUITest con la oferta encima del avatar de Perfil).
        // Desde la 2.2 la oferta armada solo vuelve a salir al arrancar si su momento ya llegó (UX 2.2 · L1-12), así que
        // el seam deja las DOS marcas: es el caso en que Novedades y la oferta compiten por el mismo arranque. Sin el
        // seam, la bajada en memoria con `-uitest-reset` ya la hace el bloque de reset de arriba, que respeta
        // `-uitest-trial-offer-armed`: bajarla aquí otra vez desarmaría ese seam.
        if UITestHooks.pendingTrialOffer {
            SessionState.shared.needsPostOnboardingTrial = true
            SessionState.shared.trialOfferMomentReached = true
        }

        // Adopción del dominio Grupos dada por hecha en uitest: los XCUITests prueban la
        // funcionalidad de Grupos, no el acto de adoptarla, y con el sello del handover puesto un
        // dominio no adoptado deja el bridge cerrado (`GroupsDomainAdoptionLogic.isBridgeAllowed`).
        // EFÍMERO y con purga: esto era un `set(true, forKey:)` que NADIE limpiaba jamás
        // —`removeUserPreferenceKeys` excluye esta key a propósito— así que una sola corrida
        // dejaba Grupos adoptado para siempre en el simulador, también en arranques manuales.
        UITestEphemeralDefaults.applyGroupsBetaUnlocked()
        UITestEphemeralDefaults.applyGroupsNotificationPromptSeen()

        // Centinela del seed de categorías: purga de lo que dejaron las corridas ANTERIORES. Que
        // esta corrida no lo vuelva a escribir lo garantiza el namespacing por store de
        // `CategorySeedSentinel` — bajo `-uitest` el centinela vivo es otra key, porque el store
        // es otro (`YalaModel-UITest`) y `UserDefaults.standard` no. Sin esto, un arranque manual
        // con el store personal VACÍO hacía early-return y se quedaba sin categorías.
        UITestEphemeralDefaults.purgeCategorySeedSentinel()
        // El sobre de la puerta del invitado, por lo mismo que las tres purgas de arriba: bajo `-uitest`
        // la puerta SÍ es alcanzable (el seam del mount lo permite), pero el boot-hook que consume el
        // sobre sale antes de tocar nada (`guard !isRunningTests, !isUITesting`) ⇒ una corrida que llegue
        // al gesto escribe la key en el `UserDefaults.standard` real del simulador y **no la limpia
        // nadie**: `-uitest-reset` no la nombra y `removeUserPreferenceKeys` tampoco. Es la misma clase de
        // key filtrada que este bloque existe para cerrar.
        UITestEphemeralDefaults.purgeGroupInviteResumeEnvelope()
        // La racha de App Attest, a una suite propia: es la ÚNICA de este bloque que también escribe código de
        // producción, así que el desvío tiene que estar puesto antes de que ningún cliente de Grupos responda.
        UITestEphemeralDefaults.applyEphemeralAttestStreak()

        // `-uitest-fake-icloud`: simula cuenta iCloud disponible (+ import asentado) para
        // ejercitar en sim los flujos gated por `isAccountAvailable` (onboarding "Solo
        // grupos", prompts de restore). Debe aplicarse ANTES de `bootstrap()` (este método
        // corre desde `YalaApp.init`) para que el guard del onboarding y los gates de boot
        // lo vean. No habilita CloudKit real (el store uitest es `.none`). La variante
        // standalone `-fake-icloud` (sin `-uitest`, para device-qa agentic) vive en
        // `YalaApp.init` — este método SOLO corre bajo `-uitest`.
        #if DEBUG
        if UITestHooks.fakeICloudAvailable {
            iCloudSyncService.shared._uiTestSimulateAvailableAccount()
        }
        if UITestHooks.fakeICloudDriveOff {
            iCloudSyncService.shared._uiTestSimulateDriveOffWithAccount()
        }
        // **«¿Espeja este arranque?» contesta la verdad del host de test: no.** El store `YalaModel-UITest` monta con
        // `cloudKitDatabase: .none`, pero sale de `personalConfiguration` ANTES de capturar la decisión del mount, así
        // que `personalStoreMountedDecision` se queda en `.iCloudMirror` y `mirrorWillSync()` decía `true` en toda
        // corrida. Con eso los borrados del Welcome esperaban un import de iCloud que aquí no puede llegar —sin cuenta,
        // `waitForImportQuiescence` sale `false` al instante— y devolvían `importNotQuiescent`: «Borrar todo y
        // continuar» con cambios de grupos acababa en «No pudimos borrar todo» en vez de en la oferta de perderlos
        // (ticket `fresh-start-after-adopt-exit-with-group-changes-ends-in-device-wipe-failed`). Es la regla «El
        // testigo del mount MIENTE en los hosts de test» de `swiftdata-cloudkit.md`: el default va en la verdad del
        // host, no en una inversión. Con `-uitest-fake-icloud` también: fingir la cuenta no hace que este store espeje.
        ICloudPersonalCorpusProbe.mirrorWillSync = { false }
        #endif

        // Deep link en cold launch (PRE-init): `-uitest-deeplink-url <url>` entra por
        // `handleIncomingURL` ANTES de que bootstrap ponga `isInitialized` → el intent
        // notification-like se DIFIERE al DeferredIntentBuffer y se re-emite en el drain
        // (bootstrap paso 20), ejercitando el fix del deep link `yala://groups/<id>` perdido
        // en cold launch (`ba8513e5`). El token `seeded-first` se resuelve al id del primer
        // grupo sembrado en una corrida previa (persistido en `seededGroupIDKey`).
        // El scheme se NORMALIZA al del build (`WidgetURLHelper.urlScheme` = `yala` en prod,
        // `yaladev` en Yala Dev): el test no puede conocerlo (corre en otro proceso) y
        // `handleIncomingURL` hace early-return si el scheme no coincide.
        if let raw = UITestHooks.deeplinkURL {
            var resolved = raw
            if let seededID = UserDefaults.standard.string(forKey: UITestHooks.seededGroupIDKey) {
                resolved = resolved.replacingOccurrences(of: "seeded-first", with: seededID)
            }
            #if DEBUG
            if resolved.contains("seeded-first") {
                // Diagnóstico: el token quedó sin resolver (no hay seededGroupID persistido —
                // ¿faltó sembrar 'grupos' en un launch previo?). El deep link no resolverá a un
                // grupo; sin esto el fallo del test sería un timeout opaco en group_members_button.
                print("UITestHooks: -uitest-deeplink-url con token 'seeded-first' pero sin seededGroupID persistido — el deep link no resolverá a un grupo.")
            }
            #endif
            if var components = URLComponents(string: resolved) {
                components.scheme = WidgetURLHelper.urlScheme
                if let url = components.url {
                    handleIncomingURL(url)
                }
            }
        }
    }

    #if DEBUG
    /// `-uitest-seed-ant-spellings`: cuatro compras pequeñas de este mes con dos grafías de la misma tienda
    /// («Starbucks» ×2 y «STARBUCKS COFFEE» ×2). La regla fija no las junta (dos grupos de 2, por debajo de 3) y la
    /// versión Pro con IA sí (ticket `insights-ant-expenses-ai-version-for-pro`). Va encima del perfil sembrado.
    static func seedAntSpellings(in context: ModelContext) {
        do {
            let accounts = try context.fetch(FetchDescriptor<Account>())
            let categories = try context.fetch(FetchDescriptor<Category>())
            guard let account = accounts.first(where: { !$0.isSystemAccount && !$0.isArchived }),
                  let category = categories.first(where: { !$0.isIncome })
            else { return }
            let calendar = Calendar.current
            let now = Date.now
            let dayOfMonth = calendar.component(.day, from: now)
            let entries: [(String, Double, Int)] = [
                ("Starbucks", 9, 0), ("Starbucks", 9, 1), ("STARBUCKS COFFEE", 11, 2), ("STARBUCKS COFFEE", 11, 3),
            ]
            for (note, amount, daysBack) in entries {
                let back = min(daysBack, dayOfMonth - 1)
                let date = calendar.date(byAdding: .day, value: -back, to: now) ?? now
                let tx = TransactionItem(
                    date: date, amount: -amount, currencyCode: account.currencyCode, note: note,
                    category: category, account: account,
                    amountInPreferredCurrency: -amount, preferredCurrencyCode: account.currencyCode
                )
                // Misma divisa que la cuenta: la conversión es exacta (`ManualWriteRateQualityTests`).
                tx.isExchangeRateProvisional = false
                context.insert(tx)
            }
            try context.save()
        } catch {
            print("AppBootstrapper: Error: \(error)")
        }
    }
    #endif

    /// Tras `-uitest-reset`, DataWipeService borra `secondaryCurrencies`. El gráfico
    /// del Panel solo monta con al menos una secundaria. USD+EUR basta para Mini.
    /// Ticket: Bugs/qa_cloud-fx-rates-blob-dos-caras.md (F1).
    static func restoreUITestSecondaryCurrencies(into defaults: UserDefaults) {
        defaults.set("USD,EUR", forKey: AppPreferences.Keys.secondaryCurrencies)
    }

    /// Seed de datos UI-test al final del bootstrap + señal `uitest_ready`.
    private func applyUITestSeed(context: ModelContext) async {
        defer {
            // El paso 9 del arranque escribió la caché de los widgets (y la foto de Siri) ANTES de sembrar: sin esto,
            // con `-uitest-seed` las dos se quedaban vacías hasta el primer cambio, cosa que en un arranque real con
            // datos no pasa. Medido el 2026-10-18 con `SiriIntentsUITests` (Siri no veía ninguna cuenta).
            WidgetDataCache.updateCache(context: context)
            // Lo mismo con la caché que lee «Anotar con Siri» (cuentas y subcategorías): el arranque bajo `-uitest` no la
            // escribe, y la del arranque anterior decía «sin cuentas» y el intent salía sin encolar. Medido el
            // 2026-10-21 con `SiriOnDeviceEntryUITests` (verde a solas, rojo detrás de otro caso).
            SiriIntentContextCache.refresh(context: context, defaultCurrency: appPreferences.defaultCurrencyCode.rawValue)
            UITestHooks.shared.markReady()
        }
        // Excluyente con `-uitest-seed-desync`: el seed aleatorio del perfil contaminaría los
        // totales del XCUI de clasificación → si ambos flags están, gana el desync (aislado).
        if let raw = UITestHooks.seedProfile, !UITestHooks.seedDesync {
            let profile = DevSeedProfile(rawValue: raw) ?? .realista
            // Relanzar con el mismo perfil y sin `-uitest-reset` ya no duplica el corpus (`UITestSeedRelaunch`).
            let relaunch = UITestSeedRelaunch.decide(
                requested: profile.rawValue,
                lastSeeded: UserDefaults.standard.string(forKey: UITestSeedRelaunch.lastSeededProfileKey),
                storeHasCorpus: UITestSeedRelaunch.storeHasCorpus(in: context),
                reset: UITestHooks.shouldReset)
            switch relaunch {
            case .seed:
                await DevSeedService().seed(in: context, profile: profile)
            case .skipAlreadySeeded:
                #if DEBUG
                print("UITestSeedRelaunch: «\(profile.rawValue)» ya está sembrado en este almacén — no se vuelve a sembrar. Para empezar de cero, -uitest-reset.")
                #endif
            case .seedOverExisting(let previous):
                #if DEBUG
                print("UITestSeedRelaunch: el almacén ya tiene datos (\(previous ?? "perfil sin marca")); «\(profile.rawValue)» se siembra ENCIMA. Para un almacén limpio, -uitest-reset.")
                #endif
                await DevSeedService().seed(in: context, profile: profile)
            }
            UserDefaults.standard.set(profile.rawValue, forKey: UITestSeedRelaunch.lastSeededProfileKey)
            // Tras `-uitest-reset`, DataWipeService borra `secondaryCurrencies` y el
            // gráfico del Panel no monta (empty state). Mismo patrón que skip-onboarding
            // re-setea flags tras el wipe. USD+EUR basta: el seed ya escribe esas tasas.
            // Ticket: Bugs/qa_cloud-fx-rates-blob-dos-caras.md (F1 Mini QA).
            Self.restoreUITestSecondaryCurrencies(into: UserDefaults.standard)
            SessionState.shared.needsExchangeRateWidgetRefresh = true
            #if DEBUG
            if UITestHooks.seedAntSpellings { Self.seedAntSpellings(in: context) }
            // `-uitest-capture-rule "Cuenta|kind|valor"`: una regla de captura en esa cuenta (parte 2).
            CuentaSolaAlLeerUITestPerfil.applyCaptureRuleArgument(context: context)
            #endif
        }
        // Registros que la persona ya lleva (UX 2.2 · L2-5). Desde el 2026-11-23 ya no decide qué se ve al guardar (la
        // pantalla de éxito sale siempre): sirve para el respaldo del permiso de notificaciones. Tras el reset, que borra
        // el contador.
        if let saved = UITestHooks.transactionsSavedCount {
            UserDefaults.standard.set(saved, forKey: NotificationPrimerMoments.savedRecordsKey)
            // Quien ya lleva esos registros ya pasó por el respaldo del permiso de notificaciones (sale en el tercero):
            // sin esto, la hoja del permiso saldría al guardar, antes del aviso.
            if saved >= NotificationPrimerMomentLogic.recordsThreshold {
                UserDefaults.standard.set(true, forKey: NotificationPrimerMoments.seenKey)
            }
            // Y por el primer gasto: sin esto, «¿Era de prueba?» saldría sobre el aviso del cuarto registro.
            if saved > 0 {
                SetupChecklistManager.shared.markCompleted(.firstExpense)
            }
        }
        // Seed desync AISLADO (excluyente con `-uitest-seed`): 4 TX con signo↔categoría
        // desincronizada para el XCUI de clasificación income/expense por categoría.
        if UITestHooks.seedDesync {
            await DevSeedService().seedDesyncFixtures(
                in: context,
                currencyCode: appPreferences.defaultCurrencyCode.rawValue
            )
        }
        // Cuenta en una divisa AUSENTE de la fila de tasas (familia FX). Va DESPUÉS del perfil y
        // fuera de su `if` a propósito: es aditivo —el corpus del perfil es el denominador contra
        // el que su parte aproximada tiene que pesar— y también tiene sentido a solas.
        if let iso = UITestHooks.foreignAccountCurrency {
            DevSeedService().seedForeignCurrencyAccount(currencyCode: iso, in: context)
        }
        // Pagos que cambiaron de precio o dejaron de cobrarse (S2 de pagos recurrentes). Aditivo, como el anterior.
        #if DEBUG
        // Cuentas 2.4: una cuenta con muchos registros en años sin tasas, para convertir y cancelar. Aditiva.
        DevSeedCambioDeDivisa24.sembrarSiSePide(in: context)
        if UITestHooks.seedRecurringChanges {
            DevSeedRecurringChanges.create(in: context)
        }
        if UITestHooks.seedSuscripcionAnual {
            DevSeedSuscripcionAnual.create(in: context)
        }
        // Aviso del banco (2.3): un borrador del correo con la cuenta que propuso la IA. Aditivo.
        if AvisoBancoPushUITestSeed.isRequested {
            AvisoBancoPushUITestSeed.create(in: context)
        }
        #endif
        // Fila envenenada por el chat viejo (tasa 1,0 sobre un monto convertido correcto). Aditiva
        // e independiente del arg anterior: aquélla siembra filas sanas-pero-aproximadas y ésta el
        // corpus contrario, el que el barrido `fxOneToOneRepairSweep.v2` cura en el sitio.
        if let iso = UITestHooks.chatSealedRateCurrency {
            DevSeedService().seedChatSealedRateRow(currencyCode: iso, in: context)
        }
        // Gasto de grupo bridgeado con las dos patas selladas con coberturas distintas. Aditivo:
        // su magnitud dudosa tiene que pesar contra el corpus del perfil para que la marca salga.
        if let iso = UITestHooks.groupBridgeFXCurrency {
            DevSeedService().seedGroupBridgeFXLegs(currencyCode: iso, in: context)
        }
        // Nombres largos y etiquetas para la fila de abajo de Nuevo registro (hoja B1). Aditivo.
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uitest-seed-long-names"), UITestHooks.isActive {
            DevSeedLongNames.create(in: context)
        }
        // Favoritos de gasto de más, para medir la fila de Favoritos con 3, 5 o 10. Aditivo.
        if let count = DevSeedExtraFavorites.requestedCount, UITestHooks.isActive {
            DevSeedExtraFavorites.create(count: count, in: context)
        }
        #endif
        // Un gasto fechado mañana: el saldo de hoy lo deja fuera hasta su fecha (UX 2.2 · saldo de hoy).
        #if DEBUG
        if UITestHooks.seedFutureMovement {
            DevSeedFutureMovement.create(in: context)
        }
        // Dos compras grandes de Fitness: los aislados de una línea por promedio del flujo de caja (19-nov-2026).
        if UITestHooks.seedFlujoAislados {
            DevSeedFlujoAislados.create(in: context)
        }
        // Un ingreso grande el mes pasado: la frase de Comparativa de Tendencias sale sea el día que sea (YAL-418).
        if DevSeedComparativaMesPasado.pedido {
            DevSeedComparativaMesPasado.create(in: context)
        }
        // Cobros que se repiten sin pago planificado: el banner de «Pagos que se repiten» (YAL-34).
        if DevSeedCobrosSinPlan.pedido {
            DevSeedCobrosSinPlan.create(in: context)
        }
        // Lo archivado, oculto e inactivo, y un registro con pago planificado y meta (YAL-887).
        if DevSeedParidad4Registros.pedido {
            DevSeedParidad4Registros.create(in: context)
        }
        // Un «Bus» de hace un minuto: un registro conocido en «Este mes» sea el día que sea (card 30pv).
        if UITestHooks.seedTodayRecord {
            DevSeedTodayRecord.create(in: context)
        }
        // Un «Almuerzo de trabajo» de 45,90: «Buscar en Registros» lo encuentra por su importe (decisión 14 de 2.3).
        if UITestHooks.seedRecordsSearch {
            DevSeedRecordsSearch.create(in: context)
        }
        // Cuatro presupuestos con lo gastado exacto: al día, en el límite, justo al límite y pasado (decisión 23 de 2.3).
        if UITestHooks.seedBudgetStates {
            DevSeedBudgetStates.create(in: context)
        }
        // Un presupuesto con 276 + 100 gastados y 85 devueltos: lleva 291 (YAL-915).
        if UITestHooks.seedBudgetRefund {
            DevSeedBudgetRefund.create(in: context)
        }
        // Un presupuesto pasado en 3 de los 4 meses anteriores: «Ajusta el límite a lo real» en la hoja de Salud.
        if UITestHooks.seedBudgetOverLimitHistory {
            DevSeedBudgetOverLimitHistory.create(in: context)
        }
        // Un gasto sin categoría: el trozo «Sin categoría» de la tarta y los rankings (decisión A, 2026-10-23).
        if UITestHooks.seedUncategorizedExpense {
            DevSeedUncategorizedExpense.create(in: context)
        }
        // Un borrador en la tarjeta con su línea y una etiqueta: el registro unificado (opción A, 2026-10-31).
        if UITestHooks.seedRecordForms {
            DevSeedRecordForms.create(in: context)
        }
        // ~3.100 registros DESPUÉS del arranque: sembrados aquí, el iPhone real cierra la app a los 20 s (tirones 2.3.1).
        DevSeedVolumenRegistros.programarSiSePide(context: context)
        #endif
        // Liquidación aprobada cuyo importe cambia después: el aviso de importe cambiado en el Inbox.
        if UITestHooks.seedSettlementAmountChange {
            DevSeedSettlementAmountChange.create(in: context)
        }
        // Grupos B: el caso Pía, con su borrador en la Bandeja (cards 5 y 6).
        #if DEBUG
        if UITestHooks.seedGroupSplitLines {
            DevSeedGroupSplitLines.create(in: context)
        }
        // «Reusar» con gastos de grupo (encargo del 21-nov).
        if UITestHooks.seedReusarGrupo {
            DevSeedReusarGrupo.create(in: context)
        }
        #endif
        // Deeplink simulado en uitest: encola la navegación al tab destino (el gate la
        // drena cuando el routing esté listo). Ejercita el wiring de tabs ocultos.
        if let dest = uitestDeeplinkDestination() {
            RouterEntryGate.shared.submit(.navigate(dest))
        }
        // Toque fingido en la alerta de un presupuesto (UX 2.2 · L9-5): mismo camino que el toque real.
        if let name = UITestHooks.budgetAlertTapName {
            do {
                let budgets = try context.fetch(FetchDescriptor<Budget>(predicate: #Predicate { $0.name == name }))
                if let budget = budgets.first {
                    NotificationService.routeTap(deepLink: BudgetAlertRouting.deepLink(for: budget.id), targetSessionID: nil)
                }
            } catch {
                #if DEBUG
                print("AppBootstrapper: Error: \(error)")
                #endif
            }
        }
        // Toque fingido en el recordatorio de un pago y en el aviso de una tarjeta (UX 2.2 · L10-13, L10-14).
        if let name = UITestHooks.scheduledAlertTapName {
            do {
                let payments = try context.fetch(FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.name == name }))
                if let payment = payments.first {
                    NotificationService.routeTap(deepLink: AlertDeepLink.scheduledPayment.deepLink(for: payment.id), targetSessionID: nil)
                }
            } catch {
                #if DEBUG
                print("AppBootstrapper: Error: \(error)")
                #endif
            }
        }
        #if DEBUG
        // Live Activities 2.4: lo que haría un botón de la tarjeta, por su mismo camino (`LiveActivities24PruebaUI`).
        if LiveActivities24PruebaUI.modoApplePay != nil || LiveActivities24PruebaUI.pagoAEditar != nil
            || LiveActivities24PruebaUI.estadoDemo != nil {
            Task { await LiveActivities24PruebaUI.correr(context: context) { self.handleIncomingURL($0) } }
        }
        #endif
        if let name = UITestHooks.accountAlertTapName {
            do {
                // «*» = la primera cuenta del usuario: el nombre de la del seed está localizado.
                let accounts = name == "*"
                    ? try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)])).filter { !$0.isSystemAccount }
                    : try context.fetch(FetchDescriptor<Account>(predicate: #Predicate { $0.name == name }))
                if let account = accounts.first {
                    NotificationService.routeTap(deepLink: AlertDeepLink.account.deepLink(for: account.shortcutID), targetSessionID: nil)
                }
            } catch {
                #if DEBUG
                print("AppBootstrapper: Error: \(error)")
                #endif
            }
        }
        // InboxAlertModal simulado en uitest: encola `.showInboxAlert` con un payload de
        // muestra (mismo path que el sync real, ver checkInboxDraftsAndNotify) para poder
        // testear el modal sin depender de un evento de CloudKit.
        // El hito va PRIMERO: con la oferta (misma prioridad) la cola los ordena por llegada, y es lo que mide
        // `NoticeOrderUITests`.
        if let milestone = UITestHooks.milestoneUpgrade {
            RouterEntryGate.shared.submit(.presentMilestoneUpgrade(milestone))
        }
        if let notification = UITestHooks.inboxAlertPayload {
            RouterEntryGate.shared.submit(.showInboxAlert(notification))
        }
        // ProTrialOfferSheet simulado en uitest (escenario paywall + alert en cola).
        if UITestHooks.showTrialOffer {
            RouterEntryGate.shared.submit(.presentTrialOffer)
        }
        // Aviso de vaciado remoto simulado en uitest: el productor real (la gracia de 5 s, que cuelga de
        // que las filas desaparezcan del store bajo el proceso vivo) no tiene seam, así que se encola el
        // intent directamente. El drenaje re-mide sus tres condiciones vivas igual que en producción.
        if UITestHooks.showRemoteWipeNotice {
            RouterEntryGate.shared.submit(.presentRemoteWipeNotice)
        }
        // Cambios de grupos sin subir, sin sesión: el estado REAL que bloquea un cierre privado. Va antes
        // del intent de abajo para que la fila exista cuando alguien confirme.
        if UITestHooks.seedPendingGroupsOutboxRow {
            DevSeedGroups.seedPendingOutboxRow(in: context)
        }
        // El resultado de un borrado de arranque que abortó tras armarlo la puerta de Grupos. Ver el seam.
        if UITestHooks.groupsGateWipeFailed {
            GroupsGateWipeFailureMarker.mark()
        }
        // La «Eliminar cuenta» de la celda D que se cerró entre el servidor y el arm. Ver el seam.
        if UITestHooks.accountDeletionPendingClose {
            StorageModePersistence.markAccountDeletedAwaitingLocalClose()
        }
        // Hoja del cambio de Apple ID simulada en uitest: la detección real sale a CloudKit y está apagada
        // bajo test, así que se encola el intent. De ahí en adelante —la cola, la hoja y el cierre del
        // coordinador— es el camino de producción.
        //
        // **Con el seam del outbox pedido, la hoja solo se encola si la fila EXISTE.** Si la siembra fallara,
        // confirmar no se bloquearía: el cierre terminaría bien y armaría un boot-wipe REAL, cuya key
        // sobrevive a `-uitest-reset` y borraría el store en el arranque manual siguiente del simulador. Sin
        // la hoja, el test cae en rojo antes de poder confirmar nada.
        if UITestHooks.showAppleIDChangedNotice,
           !UITestHooks.seedPendingGroupsOutboxRow
            || CloudSessionSignOut.liveGroupsPendingCount(context: context) > 0 {
            RouterEntryGate.shared.submit(.appleIDChangedClosePrivate)
        }
        // Veredicto de App Attest TERMINAL, escrito por el camino de producción: tres rechazos repartidos en
        // más de 24 h. `GroupsAttestVerdictLogic` decide; aquí solo se le dan los relojes.
        //
        // Sin `else`: lo que impide que esta racha sobreviva a la corrida NO es una purga simétrica aquí, sino el
        // desvío de `UITestEphemeralDefaults.applyEphemeralAttestStreak()` en el arranque temprano — la suite nace
        // vacía en cada lanzamiento y el `UserDefaults.standard` real no se toca. Un `else` aquí solo cubriría al
        // seam, y quien contamina el simulador es CUALQUIER escritura de la racha bajo uitest.
        if UITestHooks.groupsAttestTerminal {
            let now = Date.now
            // Uno por hora como mucho (`GroupsAttestVerdictLogic.countingInterval`), así que los tres relojes
            // van separados; el primero a 25 h para pasar el mínimo de duración leído con el reloj de ahora.
            for hoursAgo in [25.0, 24.0, 23.0] {
                GroupsAttestStreakStore.recordRejection(now: now.addingTimeInterval(-hoursAgo * 3600))
            }
        }
        // UpdateAvailableBanner simulado en uitest: fuerza el estado sin red.
        if UITestHooks.forceUpdateBanner {
            AppUpdateService.shared.forceUpdateAvailableForUITest()
        }
        // Pantalla de forzado (min-version) simulada en uitest: fuerza el cover terminal sin red.
        if UITestHooks.forceUpdateRequired {
            ForceUpdateGate.shared._forceRequiredForUITest()
        }
        // Consentimiento IA en uitest: destraba la navegación a voz/imagen Pro sin el
        // alert de consentimiento (no graba/transcribe; solo abre la vista).
        if UITestHooks.aiConsent {
            appPreferences.aiDataConsentAccepted = true
            appPreferences.aiDataConsentVersion = AIConsentRevision.receiptNames
        }
        if UITestHooks.insightsAIConsent {
            appPreferences.aiInsightsConsentAccepted = true
            appPreferences.aiInsightsConsentVersion = AIConsentRevision.insights
        }
        if UITestHooks.aiChatReady {
            appPreferences.aiChatConsentAccepted = true
            appPreferences.hasShownYalaAIOnboarding = true
        }
        #if DEBUG
        if UITestHooks.chatConversation {
            ChatAssistantViewModel.seedTodayConversationForUITest(withLinks: UITestHooks.chatLinks)
        }
        #endif
    }

    /// Mapea `-uitest-deeplink <target>` a un DeepLinkDestination (solo uitest/DEBUG).
    private func uitestDeeplinkDestination() -> DeepLinkDestination? {
        guard let target = UITestHooks.deeplinkTarget else { return nil }
        switch target {
        case "panel": return .panel
        case "statistics": return .statistics
        case "records": return .recordsStandalone
        case "categories": return .categories
        case "planning": return .planning
        case "budgets": return .budgets
        case "groups": return .groups
        case "inbox": return .inbox
        case "scheduledPayments": return .scheduledPayments
        default: return nil
        }
    }
    #endif

    // MARK: - R4 · swap de persona in-process (quiesce + re-bootstrap)

    /// **Fase de QUIESCE del swap: suelta todas las referencias al container que NO cuelgan de la
    /// jerarquía de vistas.** Desmontar la UI se lleva los 37 ViewModels y los 67 `@Query`; esto se lleva
    /// lo otro — los singletons de proceso, el journal, el canal de Grupos y las cuatro piezas de la
    /// migración, que retienen su `ModelContext` con `let` y por eso se sueltan tirando su dueño entero.
    ///
    /// **Esto NO es «la lista de retenedores», y confundirlo sería repetir el error que el spike R3
    /// refutó.** El spec §1.11 enumeró 62 propiedades y las trató como si cerraran la cuestión; el eje 1c
    /// midió que **una fila `@Model` retenida mantiene vivo el container por sí sola**, así que la lista no
    /// se puede cerrar por inspección y este método no puede garantizar nada. Lo que decide es el canario
    /// de `PersonalSwapReleaseLogic` — esto solo maximiza sus posibilidades de salir verde.
    ///
    /// **El orden importa en un solo punto**: los teardowns del motor personal y del canal de Grupos van
    /// ANTES de soltar sus instancias, para que ningún ciclo en vuelo siga escribiendo sobre un store que
    /// está a punto de borrarse. Los llama el coordinador de sign-out antes de invocar esto; aquí se
    /// repiten por idempotencia, porque este método también tiene que ser correcto si se invoca solo.
    func releaseModelContextsForSwap() {
        // Motores: cortar la generación PRIMERO, soltar la instancia después.
        CloudSyncRuntime.shared?.teardownGuestSession()
        CloudSyncRuntime.releaseSharedForSwap()
        GroupsSyncClient.shared.teardownForSignOut()
        GroupsSyncClient.shared.releaseContextForSwap()
        // Las 4 piezas `let` de la migración se van con su dueño (no son re-inyectables).
        CloudMigrationController.releaseSharedForSwap()
        // Journal + BGTasks.
        BackgroundTaskManager.shared.releaseModelContainerForSwap()
        // Servicios de proceso con contexto inyectado.
        currencyConverter.setContext(nil)
        budgetAlertService.setContext(nil)
        draftService.setContext(nil)
        entityDeletionService.setContext(nil)
        transactionService.setContext(nil)
        ScheduledPaymentNotificationService.shared.setContext(nil)
        // Card nmtk: sin soltarlo, un `incrementDataVersion` del swap programaría avisos con la cuenta que se va.
        CreditCardReminderScheduler.shared.setContext(nil)
        NudgeService.shared.setContext(nil)
        UserSegmentService.shared.setContext(nil)
        GroupService.shared.setContext(nil)
        GroupExpenseService.shared.setContext(nil)
        GroupTransactionBridge.shared.setContext(nil)
        WidgetGroupsRefresh.shared.setContext(nil)
        GroupNotificationService.shared.setContext(nil)
        // Una foto de widgets pedida y aún sin hacer leería el contexto que se suelta (`WidgetDataCache.updateCache`).
        WidgetDataCache.cancelPendingUpdate()
        // Barrido del 14-nov (card p9q0): los dos avisos de Grupos reciben el contexto en el chequeo de avisos del arranque,
        // que solo corre con las notificaciones permitidas. Sin soltarlos, el almacén seguía vivo, el cambio en caliente
        // abortaba y cerrar sesión en la nube pedía «Vuelve a abrir Yala».
        GroupSettlementReminderService.shared.setContext(nil)
        GroupBudgetAlertService.shared.setContext(nil)
        // Los dos contextos que alimentan a los observers de proceso (los observers NO se retiran: son
        // por-proceso y leen estas propiedades, que el re-bootstrap repone).
        raceCleanerModelContext = nil
        remoteChangeModelContext = nil
        // Tareas de boot que podrían tocar el contexto viejo tras el remonte.
        remoteChangeTask?.cancel()
        remoteChangeTask = nil
        historicalRatesTask?.cancel()
        historicalRatesTask = nil
        subscriptionCheckTask?.cancel()
        subscriptionCheckTask = nil
        accountEntitlementTask?.cancel()
        accountEntitlementTask = nil
    }

    /// **Re-ejecuta el arranque completo sobre el container NUEVO tras un swap verificado.**
    ///
    /// Reponer `isInitialized` no es un atajo: tras el wipe el device ESTÁ recién instalado —store vacío,
    /// onboarding y preferencias reseteados— y el arranque que le corresponde es exactamente el de una
    /// instalación fresca, que es este. Lo que hace que sea seguro repetirlo es que los cuatro observers de
    /// `NotificationCenter` se instalan por PROCESO (`lifecycleObserversInstalled`) y no aquí.
    ///
    /// `isBootstrapSettled` se baja a propósito antes de empezar: es el blocker `bootstrapPending` de la
    /// matriz de readiness, y un cover montado con el bootstrap en curso se queda PEGADO (medido en iOS
    /// 27.0). El `defer` de `bootstrap` lo vuelve a subir.
    func rebootstrapAfterSwap(container: ModelContainer) async {
        isInitialized = false
        iCloudMismatchAlreadyDetected = false
        SessionState.shared.isBootstrapSettled = false
        await bootstrap(container: container)
    }

    // MARK: - Exchange Rate Cache Invalidation

    /// Subscribes to `.yalaExchangeRatesUpdated` posted by `ExchangeRateService`
    /// after persisting fresh rates. Invalidates the in-memory cache so
    /// subsequent `convertWithLatestRate` calls read updated data.
    private func observeExchangeRateUpdates() {
        NotificationCenter.default.addObserver(
            forName: .yalaExchangeRatesUpdated,
            object: nil,
            queue: .main
        ) { _ in
            CurrencyConverter.shared.invalidateLatestRatesCache()
        }
    }

    // MARK: - Cambio de día: el saldo de los widgets

    /// El saldo de hoy deja fuera lo fechado en el futuro (`LiveBalanceCalculator.TodayCutoff`), y la extensión solo relee
    /// la foto del App Group. Con la app abierta al pasar la medianoche no hay vuelta a primer plano que la rehaga
    /// (`handleBecameActive`), así que lo que llegaba a su fecha no entraba en el widget hasta la siguiente edición.
    private func observeDayChangeForWidgets() {
        NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                guard let context = AppBootstrapper.shared.remoteChangeModelContext else { return }
                WidgetDataCache.refreshIfBuiltOnAnotherDay(context: context)
            }
        }
    }

    // MARK: - iCloud Mismatch Detection

    private func observeICloudAccountChanges() {
        NotificationCenter.default.addObserver(
            forName: .NSUbiquityIdentityDidChange,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                AppBootstrapper.shared.checkForICloudMismatch()
                // El cambio de Apple ID es OTRA pregunta y otro desenlace (ADR §1: la sesión privada es
                // del Apple ID ⇒ se cierra, no se avisa). Comparte disparador con la de arriba y nada
                // más: `checkForICloudMismatch` pregunta «¿monté sin espejo y ahora hay iCloud?», que
                // puede ser cierta con la MISMA cuenta de siempre.
                AppBootstrapper.shared.checkForAppleIDChange(trigger: "identity-notification")
            }
        }
    }

    // MARK: - Cambio de Apple ID → cierre de la sesión privada

    /// Latch POR PROCESO. Dos trabajos: que el aviso salga una vez por lanzamiento (si la persona
    /// elige «Ahora no», no vuelve a aparecer hasta el arranque siguiente — y si vuelve a su Apple ID
    /// anterior, no vuelve a aparecer nunca, porque el predicado deja de disparar solo), y que dos
    /// disparadores seguidos —el boot y la notificación— no encolen dos veces el mismo intent.
    private var appleIDChangeHandledThisLaunch = false

    /// **Hay una comprobación EN VUELO.** No es lo mismo que el latch de arriba y hacen falta los dos:
    /// el latch se pone cuando ya se ha ofrecido el cierre, o sea DESPUÉS del `await` a CloudKit, así
    /// que por sí solo no impide que el boot y la notificación —que llegan con milisegundos de
    /// diferencia en el arranque justo después de cambiar de cuenta— pasen los dos su guard y salgan
    /// los dos a la red. El daño no es solo el viaje duplicado: `AppRouter.enqueue` dedupea por `id`
    /// mientras el intent está EN COLA, pero si el primero ya se drenó, el segundo espera en la cola —la
    /// matriz la retiene mientras la hoja está pendiente— y drena en cuanto la persona contesta: la pregunta
    /// volvería a salir justo después de «Ahora no». Eso es lo que este flag sigue impidiendo, junto al latch.
    private var appleIDChangeCheckInFlight = false

    /// **El cierre por cambio de Apple ID ya se ofreció en este lanzamiento.** Lo lee el OTRO aviso
    /// (`checkForICloudMismatch`), que a partir de ahí se calla: ver su guard. Es la mitad simétrica de
    /// la regla de supersesión `appleIDChanged_supersedes_iCloudMismatch`, que solo puede tirar lo que
    /// ya está EN COLA.
    private var appleIDChangeOffered = false

    /// **¿Sigue siendo el mismo Apple ID que montó esta sesión privada?**
    ///
    /// Corre en DOS sitios y en ninguno más: una vez en el arranque y en cada
    /// `NSUbiquityIdentityDidChange`. **No cuelga de `handleBecameActive`**, y eso es la respuesta al
    /// tercer criterio del ticket: ahí no hay ninguna señal de que la cuenta haya cambiado, así que
    /// colgarlo de la vuelta a primer plano sería una ida a CloudKit por cada foreground para contestar
    /// casi siempre lo mismo. El aviso del espejo tardío (`checkForICloudMismatch`) sí corre ahí, y se
    /// queda como está: es local y no sale a la red.
    ///
    /// El veredicto es asíncrono porque la identidad la contesta CloudKit. Todo lo que puede salir mal
    /// —sin red, sin cuenta, `notAuthenticated`— llega como `nil` y el predicado lo trata como «no sé»:
    /// no cierra nada. El error caro de esta función es el falso positivo, que borra datos.
    ///
    /// **Dos residuales medidos, los dos del lado que no destruye.** (1) Un disparo que llegue con una
    /// comprobación en vuelo se DESCARTA, no se encola: si el fetch del arranque tarda y la cuenta
    /// cambia mientras, ese cambio se detecta en el arranque siguiente y no en éste. (2) El fetch no
    /// lleva timeout ni se guarda su `Task`, así que un `userRecordID()` que se cuelgue deja la
    /// comprobación apagada el resto del lanzamiento. En los dos casos el desenlace es «no se ofrece el
    /// cierre todavía», que converge solo con el arranque siguiente; lo contrario —reintentar contra un
    /// estado que no se pudo leer— es lo que lleva a cerrar sesiones por error. (3) Por lo mismo, un
    /// disparo que llega con la migración fuera de reposo —también con el journal ilegible, como en un
    /// prewarm con el store aún protegido— no se reintenta al volver a primer plano: espera al disparo
    /// siguiente (ticket `apple-id-change-boot-check-is-lost-when-the-journal-is-unreadable-at-launch`).
    func checkForAppleIDChange(trigger: String) {
        guard !appleIDChangeHandledThisLaunch, !appleIDChangeCheckInFlight else { return }
        // Los hosts de test no salen a CloudKit: ahí `personalConfiguration` ni siquiera monta el store
        // de producción, así que preguntarle a la cuenta del simulador no diría nada de nadie.
        guard !SwiftDataConfiguration.isRunningTests, !UITestHooks.isActive else { return }
        // **Y no a mitad de una migración a la nube.** `CloudSyncFlags.storageMode` sigue siendo
        // `.icloud` durante buena parte del cutover —el modo se persiste al final—, así que el término
        // del predicado que excluye la nube todavía no protege: sin este guard, una migración en vuelo
        // podría recibir la oferta de cerrar la sesión y borrar lo local justo mientras sube. No va en
        // el predicado del eje porque no es un hecho del eje: es «ahora no es el momento».
        // Lee el controller Y el journal (`migrationAtRestForAppleIDChange`), y se vuelve a mirar tras el
        // `await`: ver ahí.
        guard migrationAtRestForAppleIDChange() else { return }

        // Los tres términos LOCALES se leen antes de gastar una ida a la red: si esta celda no
        // participa —no hay sesión privada confirmada, es solo-grupos, o lo personal vive en la nube—
        // no hay nada que preguntar. **No es una copia de la condición**: es la mitad extraída del
        // propio predicado, que `decide` vuelve a llamar con la respuesta del fetch.
        guard AppleIDChangeCloseLogic.participates(
            confirmedPrivateSession: PrivateSessionMark.confirmedPrivateSession(),
            groupsOnlySessionArmed: StorageModePersistence.isGroupsOnlyNeutralMountArmed(),
            storageMode: CloudSyncFlags.storageMode) else { return }

        // El flag se pone ANTES de crear el `Task`, no dentro: dos llamadas en el mismo turno del
        // main actor pasarían las dos el guard si la marca esperara a la primera suspensión.
        appleIDChangeCheckInFlight = true
        Task { @MainActor in
            defer { appleIDChangeCheckInFlight = false }
            let identity = await PrivateSessionAppleIDWitness.currentIdentity()
            // **La migración se RE-LEE aquí**, igual que los términos del eje: el `resumeIfNeeded` que el 14.6
            // lanza en un `Task` corre durante este viaje a CloudKit, y la persona pudo tocar «Migrar» mientras
            // tanto. El guard de arriba solo ahorra la ida a la red; el que decide es éste.
            guard migrationAtRestForAppleIDChange() else { return }
            // Los términos se RE-LEEN después del `await`: entre el disparo y la respuesta de CloudKit
            // la persona pudo cerrar sesión o activar Yala completo, y decidir con el snapshot de antes
            // sería borrar sobre un estado que ya no existe.
            let verdict = AppleIDChangeCloseLogic.decide(
                confirmedPrivateSession: PrivateSessionMark.confirmedPrivateSession(),
                groupsOnlySessionArmed: StorageModePersistence.isGroupsOnlyNeutralMountArmed(),
                storageMode: CloudSyncFlags.storageMode,
                witness: PrivateSessionAppleIDWitness.witness(),
                currentIdentity: identity)
            switch verdict {
            case .seedWitness:
                // Primera lectura de este dispositivo (el parque entero, el día que esto se estrena).
                // Se guarda y no se molesta a nadie: una marca ausente no es prueba de un cambio.
                if let identity { PrivateSessionAppleIDWitness.adopt(identity) }
            case .offerClose:
                appleIDChangeHandledThisLaunch = true
                appleIDChangeOffered = true
                #if DEBUG
                print("AppBootstrapper: Apple ID cambiado (\(trigger)) — se ofrece cerrar la sesión privada")
                #endif
                RouterEntryGate.shared.submit(.appleIDChangedClosePrivate)
            case .ignore:
                break
            }
        }
    }

    /// **¿El paso de los datos a la nube deja cerrar la sesión privada?** Reposo, o una ida fallida sin nada pendiente.
    /// Las dos fuentes —el controller y el journal— por `AppleIDChangeCloseLogic.migrationAllowsPrivateSessionClose`. Sin controller —antes del 14.6, sin backend configurado,
    /// en el swap de persona— el `?? .idle` de antes concedía siempre. En el swap tampoco hay journal
    /// (`currentPhaseRead` sin container da `notStarted`) y concede: inferido que es verdad, porque el swap
    /// acaba de borrar ese journal. `isWorking` sin controller es `false`: la fuente que queda es el journal.
    ///
    /// Las lecturas viven en `MigrationRestReading.live` desde el 2026-09-27: el cierre de la sesión privada hace
    /// la misma pregunta (ticket `private-sign-out-proceeds-with-a-migration-in-flight`) y lee por el mismo sitio.
    ///
    /// **Y desde el 2026-10-06 la misma decisión**, `migrationAllowsPrivateSessionClose`: reposo, o una ida fallida sin
    /// nada pendiente (ticket `apple-id-change-check-stays-off-after-a-failed-migration`). El nombre del helper se queda:
    /// lo fijan los scans de cableado.
    private func migrationAtRestForAppleIDChange() -> Bool {
        AppleIDChangeCloseLogic.migrationAllowsPrivateSessionClose(.live)
    }

    // MARK: - M6: Race Cleaner Hook

    /// Subscribe a `.transactionsImportedFromSync` (cada import successful de CKSync personal).
    /// Dispara `GroupBridgeRaceCleaner` para borrar drafts pendientes Caso A obsoletos —
    /// su TX cuenta real ya llegó vía sync personal, el draft ya no aplica.
    ///
    /// **Y la nube también** (bug del 2026-11-09): la limpieza solo escuchaba el import de iCloud, así que con la cuenta en
    /// la nube el borrador «Elige cuenta» y el «Préstamo a grupos» repetido que deja una pasada del puente que no vio tu
    /// registro se quedaban para siempre. Tras cada sincronización de cualquiera de los dos almacenes,
    /// `convergeAfterSync` quita lo que sobra, solo lo nacido desde que se instaló el arreglo (lo de antes, el aviso de la
    /// Bandeja). El sello de «desde cuándo» se pone aquí, en el arranque, y no en la primera sincronización.
    private func observeTransactionsImportedFromSync() {
        _ = GroupBridgeRaceCleaner.leftoverAutoSince()
        // La de las liquidaciones también en el arranque (2026-12-14): la convergencia del arranque puede re-puentear una
        // liquidación antes del primer import, y esa repetición tiene que contar como nueva.
        _ = GroupBridgeRaceCleaner.settlementLeftoverAutoSince()
        NotificationCenter.default.addObserver(
            forName: .transactionsImportedFromSync,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                guard let context = AppBootstrapper.shared.raceCleanerModelContext else { return }
                _ = GroupBridgeRaceCleaner.cleanupPendingDraftsWithMatchingTX(in: context)
                GroupBridgeRaceCleaner.convergeAfterSync(in: context)
            }
        }
        NotificationCenter.default.addObserver(
            forName: .cloudSyncAppliedRemoteChanges,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                guard let context = AppBootstrapper.shared.raceCleanerModelContext else { return }
                GroupBridgeRaceCleaner.convergeAfterSync(in: context)
            }
        }
    }

    private var iCloudMismatchAlreadyDetected = false

    private func checkForICloudMismatch() {
        guard !iCloudMismatchAlreadyDetected else { return }
        // **Si ya se ofreció cerrar la sesión por cambio de Apple ID, este aviso MIENTE.** Su consejo es
        // «cierra y vuelve a abrir la app para sincronizar tus datos», y con la cuenta cambiada eso
        // sincronizaría el corpus del Apple ID anterior contra el NUEVO. Además serían dos `.alert`
        // encadenados del mismo anchor, que es el molde de brick de la rule de presentaciones. La otra
        // mitad —cuando el que llega tarde es éste— la cubre la regla de supersesión.
        // Y también mientras la comprobación está EN VUELO: la ventana es el round-trip a CloudKit, y
        // `handleBecameActive` llama aquí en el primer `.active` de todo arranque en frío — o sea, DENTRO
        // de esa ventana. Sin este término el mismatch se encola, se drena y se presenta antes de que
        // vuelva el fetch, y el aviso del cambio de cuenta se monta detrás: los dos `.alert` encadenados
        // que la regla de presentaciones prohíbe, por el único orden que la supersesión no puede tirar.
        // No se pierde nada: `iCloudMismatchAlreadyDetected` sigue en `false`, así que el foreground
        // siguiente lo vuelve a ofrecer si el veredicto de identidad fue que no había cambio.
        guard !appleIDChangeOffered, !appleIDChangeCheckInFlight else { return }
        // Card gd78: con una entrada a una cuenta a medias el montaje neutro es a propósito (`WelcomeAdoptInFlight`), y
        // «reinicia para sincronizar con iCloud» volvería a montar neutro: un aviso que no se puede cumplir. Sin marcar el
        // «ya detectado»: cuando el traspaso aterrice o se deshaga, el primer plano siguiente vuelve a mirar.
        guard !WelcomeAdoptInFlight.holdsNeutralMount() else { return }

        // R1 (relanzamiento cero): la decisión vive en `SwiftDataConfiguration.shouldOfferICloudRestart`
        // (pura, testeable) e incluye el término R9. Sus dos primeros inputs son testigos de lo que ESTE
        // proceso MONTÓ —no si había cuenta iCloud al arrancar, ni qué modo dice la key AHORA—: esta función
        // corre en cada vuelta a primer plano, y la reversa cambia el modo en caliente sin remontar.
        if SwiftDataConfiguration.shouldOfferICloudRestart(
            mountedDecision: SwiftDataConfiguration.personalStoreMountedDecision,
            mountedWithMirroring: SwiftDataConfiguration.containerWasCreatedWithCloudKit(),
            iCloudAvailableNow: SwiftDataConfiguration.isICloudAvailable(),
            groupsOnlySessionArmed: StorageModePersistence.isGroupsOnlyNeutralMountArmed(),
            corpusWipeCrossedTheZone: StorageModePersistence.hasICloudCorpusWipeCrossedTheZone()) {
            iCloudMismatchAlreadyDetected = true
            #if DEBUG
            print("AppBootstrapper: iCloud mismatch — container was local, iCloud now available")
            #endif
            // Original guard preserved: don't surface the restart alert while
            // the user is still mid-onboarding (the alert was originally gated
            // by `hasCompletedOnboarding` in the ContentView observer).
            // Hasta el 2026-09-12 esto iba al CAJÓN de la sesión (decisión del owner 2026-09-03); hoy hay un
            // solo dominio y la línea lee `.standard`. La pregunta que motivó aquello: «¿la persona que
            // está usando la app AHORA sigue a mitad de su onboarding?», y desde que el escritor bajó
            // al cajón, `.standard` respondía por la dueña aunque quien mire la pantalla sea la visita.
            if UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding) {
                RouterEntryGate.shared.submit(.iCloudMismatch)
            }
        }
    }

    // MARK: - Remote Change Observation

    private func observeRemoteStoreChanges() {
        NotificationCenter.default.addObserver(
            forName: .NSPersistentStoreRemoteChange,
            object: nil,
            queue: .main
        ) { aviso in
            // Tirones 2.3.1: la contabilidad de la nube se guarda en cada ciclo sin cambiar nada que la app enseñe.
            guard AvisoCambioRemoto.cuentaParaLaApp(aviso) else { return }
            MainActor.assumeIsolated {
                let bootstrapper = AppBootstrapper.shared

                // Leading edge: fire immediately on first notification in a burst
                if !bootstrapper.remoteChangeLeadingFired {
                    bootstrapper.remoteChangeLeadingFired = true
                    bootstrapper.sessionState.markRemoteChangePending()
                    IntentSignalBreadcrumb.remoteChangeFired(edge: "leading")
                    #if DEBUG
                    print("AppBootstrapper: Remote CloudKit change — leading edge")
                    #endif
                }

                // Trailing edge: coalesce within 3-second window, then reset
                bootstrapper.remoteChangeTask?.cancel()
                bootstrapper.remoteChangeTask = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(3))
                    guard !Task.isCancelled else { return }
                    bootstrapper.remoteChangeLeadingFired = false
                    bootstrapper.sessionState.markRemoteChangePending()
                    IntentSignalBreadcrumb.remoteChangeFired(edge: "trailing")
                    // Dedup en oleadas: el burst de sync acabó. Gateado por feature flag +
                    // quiescencia (runDedupIfQuiescent decide si la actividad cesó de verdad).
                    if !UserDefaults.standard.bool(forKey: AppPreferences.Keys.subcatDedupRemoteHookDisabled),
                       let ctx = bootstrapper.remoteChangeModelContext {
                        CategoryDeduplicationService.runDedupIfQuiescent(in: ctx)
                    }
                    // Import asentado (3s de quietud): materializar gastos de Apple Pay / dictados de
                    // Siri que se difirieron al abrir con el import activo; refrescar si crearon alguno.
                    // Con el borrado de cierre armado `InboundCaptureDrain` no drena: el store está
                    // condenado y las colas son de la purga del arranque (ticket
                    // `private-exit-loses-unmaterialized-inbound-captures`).
                    if let ctx = bootstrapper.remoteChangeModelContext,
                       InboundCaptureDrain.drain(context: ctx) > 0 {
                        bootstrapper.sessionState.incrementDataVersion()
                    }
                    // La cola común de borradores (correo, web y lo que apuntó la IA de la persona) que no se recogió al
                    // abrir porque el import seguía activo.
                    // YAL-599: un aviso cambiado en otro iPhone baja por el espejo de iCloud; se reprograma aquí.
                    bootstrapper.reprogramarAvisosTrasCambioRemoto()
                    if let ctx = bootstrapper.remoteChangeModelContext {
                        Task { @MainActor in
                            if await BankEmailDraftService.syncIfDeferredByImport(context: ctx) > 0 {
                                bootstrapper.sessionState.incrementDataVersion()
                            }
                            if LiveActivities24Correo.cumplirPendientes(context: ctx) {
                                bootstrapper.sessionState.incrementDataVersion()
                            }
                        }
                    }
                    #if DEBUG
                    print("AppBootstrapper: Remote CloudKit change — trailing edge")
                    #endif
                }
            }
        }
        IntentSignalBreadcrumb.observerRegistered()
    }

    // MARK: - One-Time Migrations

    /// Key persistida (device-global) del contador de DEFERs CONSECUTIVOS del gate de boot-save.
    /// Prefijo `cloudSync.*` → SOBREVIVE los sweeps de sign-out (`DataWipeService.removeUserPreferenceKeys`
    /// es una lista EXPLÍCITA y no lo incluye) — intencional: mide una patología a nivel de DEVICE, no
    /// data de usuario. OJO semántica: los ~8 boot-tasks concurrentes COMPARTEN este contador y sus
    /// resoluciones/DEFERs se interlean (un resolve intercalado lo resetea) → el umbral ≥3 puede
    /// alcanzarse DENTRO de un solo boot y es una señal SUAVE, no un conteo estricto "boot-tras-boot".
    /// Aun así, en H-2026-07-18-8 (todos los boot-saves diferidos para siempre → device semi-funcional)
    /// NINGÚN save resuelve → cero resets → el contador sube sostenido: la firma sigue siendo clara.
    private static let bootSaveDeferCountKey = "cloudSync.quiescenceDeferredBootCount"

    /// Gate for early-boot mainContext saves (retryPendingBridges, migrateShareGroupZoneIDs, y el resto
    /// de los ~8 boot-tasks que pasan por aquí vía `awaitPersonalStoreReady`).
    /// Un `save()` del mainContext personal mientras el import de CloudKit está en curso puede disparar
    /// el `_assertionFailure` interno de SwiftData (trap NO atrapable → crash-loop de restore de iCloud).
    /// Devuelve true cuando es seguro; false → el caller difiere (idempotente, reintenta al próximo
    /// arranque). La decisión (por tick) la resuelve `BootSaveGateLogic.decide` (verdad única testeable)
    /// por TRES caminos, TODOS protegiendo el invariante del restore:
    ///  - sin cuenta → sin mirror CloudKit → no hay grafo a medio importar → seguro.
    ///  - `hasCompletedFirstImport && isImportQuiescent` (fast-path INTACTO) → el import real ocurrió y
    ///    quedó quieto → seguro. Protege el restore genuino: mientras baja (hasObservedImportActivity=true
    ///    pero firstImport aún no), `isImportQuiescent` es false → sigue esperando.
    ///  - EMPTY-STORE (H-8): pasó la gracia de 60s Y jamás se observó `.importEvent` Y está quiescente
    ///    Y NO hay NINGUNA fase `.syncing` en vuelo (`status.isSyncing` — cubre `.setup`/`.exporting`,
    ///    que `isImportQuiescent` no ve). Abre el gate para el store que NADA importa (el fresh-start
    ///    wipe cuyos datos ya están todos en el server → `hasCompletedFirstImport` jamás vuelve a true);
    ///    un store vacío está ocioso, así que el guard extra no reintroduce el hang de H-8. SUPUESTO
    ///    (no garantía) + residual: ver doc de `BootSaveGateLogic.Decision.runEmptyStore` — un restore
    ///    cuyo primer `.import` llega >60s con NADA activo en el tick abriría el gate PRE-import; ese
    ///    save cae sobre el grafo local pre-import, que NO es la condición del crash (el crash es save
    ///    DURANTE import activo sobre grafo a medio importar, device-confirmed 2026-06-22).
    /// El hard-cap de `resolveWaitByQuiescence` se pasa SIEMPRE `false` (dentro de `BootSaveGateLogic`):
    /// promover un ENGINE de grupos export-only al tope es inofensivo, pero forzar un SAVE con un import
    /// genuinamente colgado (`isImporting` → no-quiescente) ES el crash. Por eso el tope total del poll
    /// (120s) solo TERMINA LA ESPERA (→ DEFER), jamás fuerza el save. El `forceFetchAndWait(15s)` inicial
    /// cuenta hacia la gracia de 60s (medida desde la entrada de la función).
    /// Techo de la espera a la respuesta de CloudKit sobre la cuenta en las esperas del arranque (card dtex).
    /// `accountStatus()` contesta en milisegundos con el daemon local; 5 s solo cubre el caso raro que no contesta.
    static let bootAccountStatusTimeout: TimeInterval = 5

    private func awaitPersonalImportForBootSave() async -> Bool {
        let start = Date()
        let noImportGrace: TimeInterval = 60
        let totalPollCap: TimeInterval = 120
        let pollInterval: TimeInterval = 2

        // Card dtex: la cuenta es `hasICloudAccount`, con la respuesta de CloudKit esperada con techo (cuenta hacia la
        // gracia, como el `forceFetchAndWait` de abajo). Con el token solo, Drive apagado abría el gate en `.runNoAccount`
        // mientras el espejo importaba: el save del arranque sobre un import a medio asentar que este gate existe para evitar.
        await iCloudSyncService.shared.awaitCloudKitAccountStatus(timeout: Self.bootAccountStatusTimeout)

        func gateDecision() -> BootSaveGateLogic.Decision {
            BootSaveGateLogic.decide(
                isAccountAvailable: iCloudSyncService.shared.hasICloudAccount,
                hasCompletedFirstImport: iCloudSyncService.shared.hasCompletedFirstImport,
                hasObservedImportActivity: iCloudSyncService.shared.hasObservedImportActivity,
                isQuiescent: iCloudSyncService.shared.isImportQuiescent,
                // El forceFetchAndWait(15s) inicial YA transcurrió cuando llegamos al poll → cuenta
                // hacia la gracia porque medimos elapsed desde `start`.
                noImportGraceElapsed: Date().timeIntervalSince(start) >= noImportGrace,
                // `status.isSyncing` = CUALQUIER fase `.syncing` (setup/importing/exporting) —
                // endurece el escape empty-store contra un `.setup` largo que `isImportQuiescent`
                // no ve (solo chequea `.syncing(.importing)`).
                isSyncingAnyPhase: iCloudSyncService.shared.status.isSyncing
            )
        }

        // 1) Esperar el primer import (restore lento). Estos ≤15s cuentan hacia la gracia de 60s.
        if MigrationGateLogic.shouldWaitForCloudKit(
            isAccountAvailable: iCloudSyncService.shared.hasICloudAccount,
            hasCompletedFirstImport: iCloudSyncService.shared.hasCompletedFirstImport
        ) == .waitForHook {
            _ = await iCloudSyncService.shared.forceFetchAndWait(timeout: 15)
        }

        // 2) Poll hasta que el gate resuelva .run o se agote el tope total (→ DEFER, jamás forzar).
        //    Un import genuinamente colgado mantiene `isQuiescent=false` → nunca resuelve → DEFER al tope.
        //
        //    **El sleep se espera con `try`/`catch`, no con `try?`, y eso no es estilo.** Sobre un `Task`
        //    cancelado un `try? await Task.sleep` vuelve al instante, así que el bucle giraba EN CALIENTE
        //    los 120 s del tope. Lo cerró su propio hermano —la rama `.cloudEngine` de
        //    `awaitPersonalStoreReady`, con el mismo comentario— y esta mitad se quedó sin cerrar; el
        //    arreglo de `forceFetchAndWait` (2026-09-21) la ALCANZA antes, porque el paso 1 ya no se come
        //    15 s antes de llegar aquí. Cancelado ⇒ valor conservador (el caller difiere) y SIN registrar
        //    el outcome: un `Task` que se fue no es un DEFER del gate y no debe inflar su contador de
        //    consecutivos, que es el que dispara el canario a los ≥3.
        while gateDecision() == .wait && Date().timeIntervalSince(start) < totalPollCap {
            do {
                try await Task.sleep(for: .seconds(pollInterval))
            } catch {
                return false
            }
        }

        let decision = gateDecision()
        recordBootSaveGateOutcome(decision)
        return decision.isRun
    }

    /// Visibilidad de H-8 (dirección d del owner): contador persistido device-global de DEFERs
    /// consecutivos + breadcrumb con snapshot para desambiguar en Console el sub-modo
    /// (ningún-import vs import-colgado). Canario a los ≥3 (una vez por proceso vía `canaryOnce`).
    /// El ≥3 es señal SUAVE: los ~8 call-sites concurrentes comparten el contador y puede alcanzarse
    /// dentro de UN solo boot (ver doc de `bootSaveDeferCountKey`) — el canario dice "varios boot-saves
    /// difirieron sin que nada resolviera entremedio", no "N boots consecutivos rotos".
    /// Espejaba el `cloudkitGroupSyncNoImportPromote` de grupos (retirado con el transporte CloudKit de Grupos) para la
    /// rama empty-store.
    private func recordBootSaveGateOutcome(_ decision: BootSaveGateLogic.Decision) {
        let defaults = UserDefaults.standard
        let key = Self.bootSaveDeferCountKey

        guard decision.isRun else {
            // DEFER real (agotó el tope). Incrementa el contador consecutivo device-global.
            let count = defaults.integer(forKey: key) + 1
            defaults.set(count, forKey: key)
            let observedActivity = iCloudSyncService.shared.hasObservedImportActivity
            let isImporting = iCloudSyncService.shared.status.isImporting
            logger.notice("boot-save gate DEFERRED (consecutive=\(count, privacy: .public)) hasObservedImportActivity=\(observedActivity, privacy: .public) isImporting=\(isImporting, privacy: .public)")
            if count >= 3 {
                MetricsService.canaryOnce(
                    .cloudBootSaveDeferredRepeatedly,
                    key: "boot",
                    detail: "activity=\(observedActivity)|importing=\(isImporting)",
                    value: Double(count)
                )
            }
            return
        }

        // Resolvió → red sana: resetea el contador consecutivo.
        if defaults.integer(forKey: key) != 0 { defaults.set(0, forKey: key) }
        if decision == .runEmptyStore {
            // Espejo del antiguo `cloudkitGroupSyncNoImportPromote` de grupos: el gate abrió porque NINGÚN import
            // apareció dentro de la gracia (store vacío / fresh-start wipe), no porque el import se asentara.
            logger.notice("boot-save gate resolved via empty-store escape (no personal import appeared within grace)")
        }
    }

    /// Wrapper de "el store personal está listo para un boot-save", enrutado por `StorageMode` (I9, R2).
    /// En `.icloud` (SIEMPRE hoy) DELEGA 1:1 a `awaitPersonalImportForBootSave` → cero cambio de
    /// comportamiento. En `.cloud` (I10/I11) espera al motor: primer pull asentado + apply quieto
    /// (`SyncQuiescenceCoordinator`). Los call-sites internos de boot-save llaman a ESTE wrapper para que
    /// la coexistencia futura no exija tocarlos de nuevo. `awaitPersonalImportForBootSave` se mantiene
    /// (lo llama el wrapper).
    ///
    /// **Y al terminar la espera, mira que `context` siga siendo el del almacén montado** (Sentry YALA-IOS-18,
    /// build 2.3 (13), 30-nov-2026). La espera dura hasta 120 s, y en ese rato la persona puede cerrar sesión o
    /// borrar su cuenta en la nube: el almacén se cambia en caliente (`PersonalContainerSwap`), el arranque vuelve
    /// a correr con el nuevo y las tareas del viejo siguen vivas con su contexto. Al despertar, la de los ajustes
    /// del flujo de caja hizo `fetch` sobre el almacén soltado y SwiftData abortó (EXC_BREAKPOINT, sin nada que
    /// atrapar), 10 s después de `account/delete`. Con otro almacén montado devuelve `false`: la tarea no hace
    /// nada y su trabajo lo hace la del arranque nuevo. Va aquí y no en cada tarea para que una tarea nueva lo
    /// herede sin acordarse (`BootStoreLivenessTests`).
    private func awaitPersonalStoreReady(for context: ModelContext) async -> Bool {
        let ready = await awaitPersonalStoreQuiescence()
        guard BootStoreLiveness.isMounted(context) else {
            SaveBreadcrumb.deferred("AppBootstrapper.awaitPersonalStoreReady", "store swapped while waiting")
            return false
        }
        return ready
    }

    private func awaitPersonalStoreQuiescence() async -> Bool {
        switch StorageModeSignalRouter.quiescenceSource(mode: CloudSyncFlags.storageMode) {
        case .icloudImport:
            return await awaitPersonalImportForBootSave()
        case .cloudEngine:
            // El motor Modo Nube es la autoridad. Espera el primer pull asentado + apply quieto, con el
            // mismo tope/poll que el import de CloudKit (idempotente: el caller difiere si no asienta).
            let coordinator = SyncQuiescenceCoordinator.shared
            func safe() -> Bool { coordinator.hasCompletedFirstPull && coordinator.isPersonalApplyQuiescent }
            var waited: TimeInterval = 0
            let pollInterval: TimeInterval = 2
            let quiescenceHardCap: TimeInterval = 120
            while !safe() && waited < quiescenceHardCap {
                do {
                    try await Task.sleep(for: .seconds(pollInterval))
                } catch {
                    // Task cancelado: NO busy-spinear el resto del cap — devolver el valor conservador
                    // (el caller difiere; regla "nunca try? que silencia").
                    return false
                }
                waited += pollInterval
            }
            return safe()
        }
    }

    /// Espera acotada a que el canal de Grupos dé EVIDENCIA de haber entregado, antes de dejar barrer
    /// huérfanas. Molde de `CloudSessionSignOut.awaitPersonalQuiescenceForGroupsSignOut` (poll 2 s,
    /// hard-cap, fail-CERRADO en cancelación).
    ///
    /// **Por qué hace falta esperar y no basta con preguntar.** El gate de frescura
    /// (`GroupChannelFreshnessGate`) exige que el canal haya agotado su entrega, y en el arranque eso aún no
    /// ha pasado: `GroupsSyncClient.startIfEligible` corre SÍNCRONO en el paso G2 pero su primer
    /// `syncCycleOnce` incluye un viaje de red, y los engines de CloudKit arrancan export-only hasta que el
    /// import personal se asienta. Preguntar sin esperar daría «no fresco» en TODOS los arranques y el
    /// barrido no repararía nunca nada — que es la forma de romperlo sin que ningún test se ponga rojo.
    ///
    /// **Sale en cuanto ALGUNA zona es fresca**, no cuando lo son todas: el barrido decide por zona, así que
    /// una zona rezagada no debe retener la limpieza de las demás — se queda para el próximo arranque.
    ///
    /// Agotar el tope devuelve `false` y NO barre: perder una limpieza es reversible, destruir una
    /// transacción no. Con el canal apagado (kill-switch, sesión caducada, snapshot de remote-config
    /// ausente) esto es lo que ocurre en cada arranque, y es el comportamiento correcto; el canario
    /// `bridgedTxOrphanSweepDeferred` lo hace visible cuando además había candidatas.
    private func awaitGroupsChannelEvidence(context: ModelContext) async -> Bool {
        let pollInterval: TimeInterval = 2
        let hardCap: TimeInterval = 60

        // Sin nada puenteado no hay nada que esperar: el barrido sale en su primer guard. Se mide UNA vez
        // (el bridge no crea filas mientras esperamos sin que el canal haya entregado, que es justo la
        // condición que estamos esperando).
        do {
            let txs = try context.fetchCount(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitExpenseID != nil || $0.splitSettlementID != nil }))
            let drafts = try context.fetchCount(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitExpenseID != nil || $0.splitSettlementID != nil }))
            if txs == 0 && drafts == 0 { return true }
        } catch {
            #if DEBUG
            print("AppBootstrapper: conteo de filas puenteadas falló: \(error)")
            #endif
            // El barrido hace sus propios fetches y aborta si fallan — dejarle decidir a él.
            return true
        }

        func anyZoneIsFresh() -> Bool {
            GroupChannelFreshness.verdictsByZone(context: context).values.contains { $0.isFresh }
        }

        var waited: TimeInterval = 0
        while !anyZoneIsFresh() && waited < hardCap {
            do {
                try await Task.sleep(for: .seconds(pollInterval))
            } catch {
                return false  // Task cancelado → conservador (regla "nunca try? que silencia").
            }
            waited += pollInterval
        }
        return anyZoneIsFresh()
    }

    private func migrateShareGroupZoneIDs(context: ModelContext) {
        let migKey = "Yala_SplitShareGroupZoneID_v1"
        guard !UserDefaults.standard.bool(forKey: migKey) else { return }
        do {
            let unsetZoneID = ""
            let desc = FetchDescriptor<SplitShare>(predicate: #Predicate { $0.groupZoneID == unsetZoneID })
            let orphans = try context.fetch(desc)
            guard !orphans.isEmpty else {
                UserDefaults.standard.set(true, forKey: migKey)
                return
            }
            let expenses = try context.fetch(FetchDescriptor<SplitExpense>())
            // `uniquingKeysWith` evita un trap fatal si CloudKit sync trae dos
            // SplitExpense con el mismo `id` (UUID sin @Attribute(.unique) por compat).
            let lookup = Dictionary(expenses.map { ($0.id, $0.groupZoneID) },
                                    uniquingKeysWith: { first, _ in first })
            for share in orphans {
                if let zone = lookup[share.expenseID], !zone.isEmpty {
                    share.groupZoneID = zone
                }
            }
            SaveBreadcrumb.willSave("AppBootstrapper.migrateShareGroupZoneIDs")
            try context.save()
            SaveBreadcrumb.didSave("AppBootstrapper.migrateShareGroupZoneIDs")
            UserDefaults.standard.set(true, forKey: migKey)
            #if DEBUG
            print("AppBootstrapper: Backfilled groupZoneID for \(orphans.count) SplitShare records")
            #endif
        } catch {
            #if DEBUG
            print("AppBootstrapper: SplitShare migration failed: \(error) — will retry next launch")
            #endif
        }
    }

    /// Retries pending bridge operations from previous launches.
    /// Bound by `maxAttempts` per expense and `maxPerLaunch` total to keep cold-launch latency capped.
    /// Silent on retry-fail (the user already saw an alert at the original failure);
    /// flag stays true for the next launch until `maxAttempts` is exhausted.
    @MainActor
    /// **La convergencia de los gastos de grupo, con la app ya montada** (ticket
    /// `wipe-data-group-rows-return-only-on-the-next-cold-launch`). «Vaciar datos», «Empezar de cero» al volver de «Solo
    /// grupos» y el borrado por la señal de otro dispositivo que deja a la persona dentro la piden, y hasta este cambio solo
    /// la consumía el arranque (`retryPendingBridges`): Registros y el Panel se quedaban sin los gastos de grupo hasta
    /// cerrar y abrir Yala. Con los MISMOS gates que el arranque —store listo y, dentro de `convergeIfPending`, sesión
    /// privada y dominio abierto—, así que en solo-grupos la petición sigue dormida hasta activar Yala completo. Si el
    /// store no está listo, la petición se queda y la consume el arranque siguiente, como antes.
    ///
    /// Como el arranque, primero recoge el reparto de un vaciado remoto que ya llegó (`resolveIfArrived`). Lo que el origen
    /// prometió y no repuso (`takeOverIfOverdue`, 72 h) se queda en el arranque: aquí no puede haber vencido.
    func convergeGroupsBridgeInSession(context: ModelContext) async {
        // Solo lee el iCloud-KV y las marcas: no escribe en el store, así que no espera al gate.
        GroupsRemoteWipeDivision.resolveIfArrived()
        guard GroupsBridgeRestoreConvergenceStore.isPending() else { return }
        guard await awaitPersonalStoreReady(for: context) else {
            logger.notice("convergeGroupsBridgeInSession deferred — personal store not ready")
            return
        }
        guard GroupsBridgeRestoreConvergence.convergeIfPending(context: context) else { return }
        // El bridge guarda sin subir `dataVersion`, y Registros recarga por él.
        SessionState.shared.incrementDataVersion()
    }

    func retryPendingBridges(context: ModelContext) async {
        // El bridge crea TransactionItems personales y guarda el mainContext — diferir hasta que el
        // import personal esté QUIESCENTE (`awaitPersonalImportForBootSave` espera el primer import + la
        // ventana de quietud, no solo el primer evento), para que el `save()` no caiga sobre un grafo a
        // medio importar (`_assertionFailure`). Idempotente: `bridgePending` queda true y reintenta al
        // próximo arranque si el import no se asentó.
        guard await awaitPersonalStoreReady(for: context) else {
            logger.notice("retryPendingBridges deferred — personal import not quiescent")
            return
        }
        // Gate de dominio (handover): con Grupos cerrado en este dispositivo la cola NO se toca —
        // ni se bridgea ni se consumen `bridgeAttempts`. Los flags `bridgePending` quedan intactos
        // y la cola se drena entera el día que el usuario abra Grupos (idempotente, mismo
        // contrato que el diferido por quiescencia de arriba). El corte duro vive en
        // `GroupTransactionBridge.bridgeExpense`; esto solo evita quemar los 3 intentos contra
        // una puerta cerrada.
        guard GroupTransactionBridge.isDomainOpenForBridge() else {
            logger.notice("retryPendingBridges skipped — groups domain sealed for a new user on this device")
            return
        }

        // Caso REMOTO, antes de la cola del Caso A: gastos y liquidaciones que bajaron por sync —por
        // CUALQUIERA de los dos canales, CloudKit y backend— y cuyo bridge no llegó a ocurrir (el proceso
        // murió en la ventana del import, o el bridge lanzó). Su intención NO puede vivir en una fila
        // —marcarla exige el `save()` que esa ventana prohíbe— así que vive en `GroupsPendingBridgeIntent`
        // y se retoma aquí, DENTRO de esta función y no en un Task hermano: los Tasks de boot resuelven su
        // gate cada uno por su cuenta, y uno que llegara después del fetch de abajo retrasaría el bridge un
        // arranque entero. Hereda los dos gates de arriba, que es justo lo que necesita (el bridge salva el
        // mainContext compartido).
        //
        // El `onBridged` ponía al día el camino rápido en memoria del transporte CloudKit. La Fase 3 se
        // llevó ese argumento y el retome sigue en pie, que es exactamente lo que su diseño prometía.
        //
        // Justo antes, los gastos que la persona conservó al desasociar y cuyo movimiento ya borró: pasan a
        // esa misma intención para que el retome los cree aquí (ticket `groups-detach-ledger-has-no-exit`).
        // Sin esto, un gasto que nadie edita no volvía a pasar por el puente y se quedaba sin movimiento.
        GroupsDetachedBridgeLedger.reviveVanished(context: context)
        GroupsPendingBridgeResume.resumeIfNeeded(context: context)
        // Paso 8 · la convergencia de los gastos de grupo tras restaurar dentro de «Activar Yala completo», si
        // quedó pendiente (el import no se asentó en la sheet, o la app murió). Aquí y no en un Task propio por
        // lo mismo que el retome de arriba: hereda los dos gates —store listo y dominio abierto—, y el de store
        // listo tiene la salida del store vacío que la espera de quiescencia de la sheet no tiene.
        //
        // Antes, lo que un «Vaciar datos» de otro dispositivo dejó sin reponer: con el reparto del origen ya en el KV, se
        // pide la convergencia sin lo que repone él (`GroupsRemoteWipeDivision`). Justo antes, para que corra en este
        // mismo arranque.
        GroupsRemoteWipeDivision.resolveIfArrived()
        GroupsBridgeRestoreConvergence.convergeIfPending(context: context)
        // Y lo que el origen de ese vaciado prometió reponer y no llegó: pasado el techo lo repone este dispositivo
        // (`GroupsRemoteWipeDivision.takeOverIfOverdue`). DESPUÉS de la convergencia y con sus mismos gates.
        GroupsRemoteWipeDivision.takeOverIfOverdue(context: context)
        // Y los borradores de liquidación que otro dispositivo creó antes de ver que la persona ya la había resuelto
        // (aprobada o rechazada): sin esto el Inbox vuelve a preguntar por un pago ya registrado. DESPUÉS de todo lo que
        // re-puentea, que sustituye sus propios pendientes. Mismos gates.
        do {
            try GroupTransactionBridge.pruneSettlementDraftsAlreadyResolved(context: context)
        } catch {
            #if DEBUG
            print("AppBootstrapper: pruneSettlementDraftsAlreadyResolved: Error: \(error)")
            #endif
        }
        // Y los avisos de importe cambiado de las liquidaciones ya aprobadas: la transacción real que llegó después de la
        // marca, o el aviso que duplicó otro dispositivo (`reconcileSettlementAmountChangeNotices`). Mismos gates.
        do {
            try GroupTransactionBridge.reconcileSettlementAmountChangeNotices(context: context)
        } catch {
            #if DEBUG
            print("AppBootstrapper: reconcileSettlementAmountChangeNotices: Error: \(error)")
            #endif
        }

        let descriptor = FetchDescriptor<SplitExpense>(
            predicate: #Predicate { $0.bridgePending == true }
        )
        do {
            let pending = try context.fetch(descriptor)
            guard !pending.isEmpty else { return }

            // Reset one-time de bridgeAttempts para los gastos ya marcados pendientes ANTES del
            // fix de resolución de subcategorías de sistema por idioma: un usuario pudo agotar
            // los 3 intentos reabriendo la app, dejando el gasto sin reintentar pese a que ahora
            // sí se puede resolver. El flag se persiste SOLO tras el `save()` exitoso (abajo), para
            // que un fallo de save no consuma el reset sin haberlo aplicado.
            let attemptsResetFlagKey = "didResetBridgeAttemptsForLocaleFixV1"
            let didResetAttempts = !UserDefaults.standard.bool(forKey: attemptsResetFlagKey)
            if didResetAttempts {
                for expense in pending { expense.bridgeAttempts = 0 }
                logger.info("One-time bridgeAttempts reset (locale-fix) for \(pending.count, privacy: .public) pending expenses")
            }

            let maxAttempts = 3
            let maxPerLaunch = 20
            let batch = Array(pending.prefix(maxPerLaunch))
            logger.info("Retrying bridge for \(batch.count, privacy: .public) of \(pending.count, privacy: .public) pending expenses")

            for expense in batch {
                guard expense.bridgeAttempts < maxAttempts else {
                    logger.error("Bridge retry exhausted for expense \(expense.id, privacy: .public) after \(expense.bridgeAttempts, privacy: .public) attempts")
                    continue
                }

                let zoneID = expense.groupZoneID
                let groupDescriptor = FetchDescriptor<SplitGroup>(
                    predicate: #Predicate { $0.cloudKitZoneID == zoneID }
                )
                guard let group = try context.fetch(groupDescriptor).first else {
                    logger.error("Bridge retry: group not found for expense \(expense.id, privacy: .public)")
                    continue
                }

                expense.bridgeAttempts += 1
                do {
                    // shouldSave:false — save once at the end of the loop instead of
                    // per-expense to avoid N widget rebuilds + N budget checks on launch.
                    // M6: isRemoteSync=true porque el retry no tiene cuenta del user en memoria.
                    // Si Caso A `.full/.completed` y no hay TX real previa: crea draft con hint.
                    try GroupTransactionBridge.shared.bridgeExpense(
                        expense,
                        in: group,
                        accountForCurrentUser: nil,
                        isRemoteSync: true,
                        shouldSave: false
                    )
                    expense.bridgePending = false
                    expense.bridgeAttempts = 0
                } catch {
                    logger.error("Bridge retry failed for \(expense.id, privacy: .public) (attempt \(expense.bridgeAttempts, privacy: .public)): \(error.localizedDescription, privacy: .public)")
                }
            }
            SaveBreadcrumb.willSave("AppBootstrapper.retryPendingBridges")
            try context.save()
            SaveBreadcrumb.didSave("AppBootstrapper.retryPendingBridges")
            // Marca el reset one-time como hecho solo tras persistir (save exitoso arriba).
            if didResetAttempts {
                UserDefaults.standard.set(true, forKey: attemptsResetFlagKey)
            }
        } catch {
            logger.error("retryPendingBridges fetch failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Boot-time safety net para grupos hidden + removed-self que perdieron el observer
    /// del sync engine (app cerrada al momento del fetch remoto). Idempotente:
    /// `freezeForSoftDelete` y `performRemovedSelfCleanup` son no-op si ya están limpios.
    @MainActor
    func freezeOrphanedGroupsAndRemovedSelves(context: ModelContext) async {
        // 1) Hidden groups: dispara freezeForSoftDelete para preservar rastro financiero.
        do {
            let hiddenGroups = try context.fetch(FetchDescriptor<SplitGroup>(
                predicate: #Predicate { $0.isHiddenForAll == true }
            ))
            for group in hiddenGroups {
                if GroupTransactionBridge.shared.isReady {
                    do {
                        try GroupTransactionBridge.shared.freezeForSoftDelete(group: group)
                    } catch {
                        #if DEBUG
                        logger.error("freezeOrphanedGroups: freezeForSoftDelete failed for \(group.cloudKitZoneID, privacy: .public): \(error.localizedDescription, privacy: .public)")
                        #endif
                    }
                }
            }
        } catch {
            #if DEBUG
            logger.error("freezeOrphanedGroups: hidden fetch failed: \(error.localizedDescription, privacy: .public)")
            #endif
        }

        // 2) Removed-self: me expulsaron → flow simétrico a leaveGroup. Solo en las zonas donde NINGUNA fila mía está
        //    activa (YAL-119, decisión de Jürgen del 2026-09-06: manda la fila activa, no se borra nada). La pregunta
        //    es por FILA, así que se contesta con TODAS mis filas de la zona (`resolveAllCurrentUserMembers`), no con la
        //    canónica: con dos filas mías —la expulsada y la de un re-join que estrena `member_key`— la canónica podía
        //    ser la expulsada y el limpiado borraba el grupo al que la persona acababa de volver.
        do {
            for zoneID in try Self.removedSelfCleanupZones(context: context) {
                await GroupService.shared.performRemovedSelfCleanup(zoneName: zoneID)
            }
        } catch {
            #if DEBUG
            logger.error("freezeOrphanedGroups: removed-self fetch failed: \(error.localizedDescription, privacy: .public)")
            #endif
        }
    }

    /// YAL-119: las zonas donde corre el limpiado de «me expulsaron». Una zona entra si alguna fila MÍA está expulsada
    /// y ninguna fila mía está activa; «mía» la decide `resolveMine`, que en producción es la resolución canónica PLURAL
    /// (flag, `sub` del canal backend o identidad de iCloud). Lanza si no puede leer: «no pude leer» no es «no hay nada»,
    /// y aquí lo que sigue es un borrado.
    static func removedSelfCleanupZones(
        context: ModelContext,
        resolveMine: @MainActor ([SplitMember]) -> [SplitMember] = GroupExpenseService.resolveAllCurrentUserMembers
    ) throws -> [String] {
        let removedRaw = SplitMemberStatus.removed.rawValue
        let removedRows = try context.fetch(FetchDescriptor<SplitMember>(
            predicate: #Predicate { $0.status == removedRaw }
        ))
        var zones: [String] = []
        for zoneID in Set(removedRows.map(\.groupZoneID)).sorted() where !zoneID.isEmpty {
            let members = try context.fetch(FetchDescriptor<SplitMember>(
                predicate: #Predicate { $0.groupZoneID == zoneID },
                sortBy: [SortDescriptor(\.joinedAt, order: .forward)]
            ))
            if RemovedSelfCleanupDecision.cleansUp(myRows: resolveMine(members)) { zones.append(zoneID) }
        }
        return zones
    }

    /// A13: Reconcile current user's `displayName` across all SplitMembers if a real
    /// name was already set (UserDefaults `userName`) but a previous onboarding flow
    /// was interrupted (e.g. kill-app between `acceptShare` and `performSilentSetup`).
    /// Idempotent — `updateCurrentUserDisplayName` is a no-op when nothing differs.
    @MainActor
    func reconcileCurrentUserDisplayNameIfNeeded() async {
        let realName = (UserDefaults.standard.string(forKey: AppPreferences.Keys.userName) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !realName.isEmpty else { return }

        do {
            try await GroupService.shared.updateCurrentUserDisplayName(realName)
        } catch {
            logger.error("Reconcile displayName failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Scene Phase Handlers

    /// Skips the first `.active` (that's the cold launch, already covered by appLaunched);
    /// subsequent ones are genuine warm resumes.
    private var hasSeenInitialActive = false

    /// El push del aviso del banco (2.3, aviso-banco-push) despertó a la app en segundo plano. **Ya no trae la cola**
    /// (ticket `2026-12-07-movimiento-banco-perdido-bandeja`, `AvisoBancoPush.traeLaCola`): confirmarla desde aquí la vaciaba
    /// en un teléfono que podía suspenderse antes de subir el borrador, y el teléfono donde se tocaba el aviso no lo veía
    /// nunca. El borrador lo trae la búsqueda del toque (`buscarAvisoDelBanco`) o la vuelta a primer plano. El resto del
    /// cuerpo queda detrás de la política, por si vuelve a cambiar: acotado por `timeout` porque iOS corta la ventana de
    /// segundo plano.
    func syncBankEmailFromPush(timeout: Duration) async -> Int {
        guard AvisoBancoPush.traeLaCola(desde: .avisoEnSegundoPlano) else { return 0 }
        guard let context = remoteChangeModelContext else { return 0 }
        let work = Task { @MainActor in await BankEmailDraftService.syncFromPush(context: context) }
        let watchdog = Task {
            do {
                try await Task.sleep(for: timeout)
            } catch {
                return // cancelado porque el trabajo terminó antes: no hay nada que cortar
            }
            work.cancel()
        }
        let created = await work.value
        watchdog.cancel()
        if created > 0 {
            sessionState.incrementDataVersion()
            // Los demás teléfonos de la cuenta también recibieron el aviso, y la cola ya no lo tiene (este lo confirmó): solo
            // les llega por la nube. Se sube ya, en estos segundos de segundo plano, en vez de esperar a que abran este.
            // Sin cancelar el ciclo si tarda: se deja de esperar y iOS lo retoma o lo corta como a cualquier otro.
            if let runtime = CloudSyncRuntime.shared {
                await EsperaAcotada.comoMucho(segundos: 6) { _ = await runtime.cicloDesdeAviso() }
            }
        }
        return created
    }

    /// Tocar la notificación de un movimiento del banco (`NotificationService.routeTap`): busca el borrador unos segundos
    /// —cola y nube— hasta que llega, y la Bandeja dice «Buscando…» mientras (ticket
    /// `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`). En frío espera a que el arranque monte el contexto.
    func buscarAvisoDelBanco(mailDraftID: String) {
        #if DEBUG
        BusquedaAvisoBancoUITest.olvidarCorridaAnterior(mailDraftID: mailDraftID)
        #endif
        BusquedaAvisoBanco.shared.empezar(mailDraftID: mailDraftID, motor: BusquedaAvisoBanco.Motor(
            listo: { [weak self] in
                guard let self else { return false }
                return self.isInitialized && self.remoteChangeModelContext != nil
            },
            estado: { [weak self] id in
                guard let context = self?.remoteChangeModelContext else { return nil }
                return BorradorDeAvisoBanco.estado(mailDraftID: id, in: context)
            },
            pedirLoNuevo: { [weak self] in
                guard let self, let context = self.remoteChangeModelContext else { return }
                #if DEBUG
                if BusquedaAvisoBancoUITest.isRequested {
                    if BusquedaAvisoBancoUITest.llegaAhora(in: context) { self.sessionState.incrementDataVersion() }
                    return
                }
                #endif
                // Sin esperar al sondeo de 2 min; si hay otra pregunta en curso, esta sale en 0 y la siguiente vuelta la
                // repite. El ciclo de la nube no se espera: con uno en vuelo se encola, y lo que baje sube `dataVersion`.
                // La Bandeja está delante: este teléfono sí trae la cola (`AvisoBancoPush.traeLaCola(desde: .toqueDelAviso)`).
                if AvisoBancoPush.traeLaCola(desde: .toqueDelAviso),
                   await BankEmailDraftService.syncFromPush(context: context) > 0 { self.sessionState.incrementDataVersion() }
                if let runtime = CloudSyncRuntime.shared { Task { @MainActor in _ = await runtime.cicloDesdeAviso() } }
            },
            alEncontrar: { [weak self] in
                // Lo elegido en la pulsación larga del aviso («Otra…», «Cambiar en Yala»), puesto antes de abrirlo.
                LiveActivities24Correo.alAbrirBorrador(mailDraftID: mailDraftID)
                self?.sessionState.incrementDataVersion()
            }
        ))
    }

    /// Llamar cuando la app se activa (scenePhase == .active)
    func handleBecameActive(context: ModelContext) {
        // H4 (S2 del review): con el wipe de sign-out ARMADO (sesión cerrada, esperando
        // relaunch) NADA debe escribir en el store — el boot siguiente lo BORRA y el
        // runtime ya está muerto (nadie pushearía lo escrito). Congela los drains de
        // intents App Group (Apple Pay/Siri), reconciles y demás side-effects de
        // foreground. Las colas App Group NO se consumen aquí: el boot-cleanup las PURGA
        // (`AppGroupInboundPurge`, ver su header) para que no se materialicen en la cuenta
        // siguiente — no las conserva para drenarlas tras el relanzamiento.
        guard !StorageModePersistence.isSignOutWipeArmed() else { return }

        // El primer `active` del proceso es el del arranque, que ya pide las tasas de hoy (`loadExchangeRates`).
        let isWarmStart = hasSeenInitialActive

        // Warm start: ping diario (dedup por día UTC — solo el primero del día encola)
        // + drain del spool de canarios pendientes (offline previo / kill).
        if hasSeenInitialActive {
            MetricsService.dailyActivePingIfNeeded()
        } else {
            hasSeenInitialActive = true
        }

        // La ventana de captura de identidad que el arranque no pudo derivar porque el journal no se dejó leer (un prewarm
        // con el store aún protegido): se deriva ahora, antes de que la persona cree nada. Sin pendiente es un `Bool`.
        MigrationPhaseStore.shared.deriveDeferredIdentityCaptureIfNeeded()

        // Apply any pending remote CloudKit changes on foreground resume
        sessionState.applyPendingChangesIfNeeded()

        // Live Activities 2.4: las tarjetas que nadie tocó y ya pasaron sus 5 minutos se retiran al volver a Yala (iOS
        // no deja cerrarlas desde segundo plano); su aviso de respaldo ya salió.
        Task { await LiveActivities24Gestor.barrer(alArrancar: !isWarmStart) }

        // La zona del teléfono viaja como preferencia: el conector de Claude la usa para saber qué día es hoy y dónde
        // empieza el mes. Solo escribe si cambió o si aún no llegó a esta cuenta.
        if !UITestHooks.isActive { PreferenceSyncService.shared.reportDeviceTimeZoneIfNeeded() }

        // El saldo de los widgets corta en el día (movimientos con fecha futura fuera): si la foto es de otro día, se
        // rehace para que lo que llegó a su fecha entre.
        WidgetDataCache.refreshIfBuiltOnAnotherDay(context: context)

        // Volver a la app en un día nuevo pide las tasas de hoy (ticket
        // `volver-de-segundo-plano-en-un-dia-nuevo-no-trae-las-tasas`): sin esto, con la app viva en segundo plano el
        // converter cambiaba de día, no encontraba la fila y convertía con la de ayer y «≈» hasta reiniciar en frío.
        // `updateTodayIfNeeded` frena solo: con la fila de hoy no pide nada, y como mucho una petición por día. Solo en
        // las vueltas, no en el arranque, que lo hace en su paso; sin red en XCUITest ni en los hosts de test.
        if isWarmStart && !UITestHooks.isActive && !SwiftDataConfiguration.isRunningTests {
            Task { await ExchangeRateService.shared.updateTodayIfNeeded(context: context) }
        }

        // Lo que llegó sincronizado mientras la app no estaba delante entra (o sale) del índice de Spotlight (card ste6).
        // Solo si algo cambió desde la última reconciliación (lote 1 de eficiencia, `SpotlightAlVolver`): leer todos
        // los movimientos en cada vuelta costaba ~1,8 s con 16 k. Va detrás de `applyPendingChangesIfNeeded`, así que lo
        // que bajó CloudKit ya subió `dataVersion`.
        if SpotlightAlVolver.debeReconciliar(ahora: SpotlightIndexService.currentFirma()) {
            SpotlightIndexService.scheduleReconcile(context: context)
        }

        // «Comercios en común» (2.3): el aviso de una vez, la lista común una vez al día y el lote semanal. Sin red en
        // XCUITest: ahí la lista la siembra `-uitest-comercios-comun-lista` (vacía si no se pasa).
        if UITestHooks.isActive {
            #if DEBUG
            ComerciosEnComun.shared.prepararParaUITest(UserDefaults.standard.string(forKey: "uitest-comercios-comun-lista"))
            #endif
        } else if !SwiftDataConfiguration.isRunningTests {
            Task { await ComerciosEnComun.shared.sincronizarSiToca() }
        }

        // Grupos B · card 10: lo cobrado de las ventas de grupo, una pasada por grupo con ventas. Funde las patas cobradas
        // que dos aparatos escribieron a la vez antes de verse. Sin ventas, dos consultas y nada más.
        GroupTransactionBridge.shared.reconcileAllReceivables()

        // Quien volvió por «Ya tengo una cuenta»: si sus datos ya llegaron, los tips de principiante se dan por vistos.
        ReturningUserBeginnerTips.settleIfPending(context: context)

        // Modo Nube runtime (I9, DARK): dispara un ciclo inmediato / re-evalúa stop-states. Inerte con
        // el flag apagado (y sin `shared` asignado, que solo lo pone el wiring del paso 14.7).
        if CloudSyncFlags.syncRuntimeEnabled {
            CloudSyncRuntime.shared?.handleBecameActive()
        }

        // H-2026-07-18-4 (DARK): re-arranque del canal de Grupos → backend si su loop propio murió en
        // silencio (401 transitorio en la ventana de expiry → sessionExpired → break loop; el startIfEligible
        // solo corría en cold boot y NADA lo re-arrancaba hasta relaunch). Mismo gate que el call-site del
        // cold boot (appLaunched paso G2). Con el loop ya vivo no se duplica (single-instance) pero TAMPOCO
        // es un no-op desde el 2026-09-16: le corta el sueño para que cicle ya, que es lo que hace este mismo
        // método con el runtime personal unas líneas más arriba.
        // Con el flag OFF es NO-OP TEMPRANO (startIfEligible retorna en su primer guard flag+sesión).
        if !UITestHooks.isActive {
            GroupsSyncClient.shared.startIfEligible(context: context, trigger: "foreground")
        }

        // Modo Nube auth (I7c, mitigación #23): re-chequea la credencial de Apple al foreground; si fue
        // revocada, cierra la sesión local. Desde D-R1 paso 1 el guard `isConfigured` pasa también en
        // producción, así que `.shared` se instancia; sin sign-in previo es un no-op (no hay appleUserID
        // capturado). Sin side-effects fuera de eso.
        if CloudBackendConfig.isConfigured {
            Task { await CloudAuthService.shared.refreshCredentialStateIfNeeded() }
        }

        // #36 (H1 corrida I14): re-kick de una migración/reversa APARCADA — el resume de boot era
        // one-shot (quiescencia vencida o push transient a mitad de página → aparcada EN SILENCIO
        // hasta tocar "Retomar"). Corre DESPUÉS de los freeze-guards de la cabecera (sign-out wipe /
        // wipe secundario / ventana de entrada M1) y decide por pure-logic (`MigrationForegroundRekick`,
        // no-op puro con fase estable). En producción `shared` ya existe (D-R1 paso 1), pero la fase de
        // todo el parque de 2.x es `notStarted` ⇒ sigue siendo no-op.
        if CloudBackendConfig.isConfigured {
            Task { await CloudMigrationController.shared?.rekickIfParked() }
        }

        // Check if iCloud became available after container was created without it
        checkForICloudMismatch()

        // Re-verify subscription status on foreground resume
        subscriptionCheckTask?.cancel()
        subscriptionCheckTask = Task {
            await refreshSubscriptionStatus()
        }

        #if DEBUG
        // Toque fingido (warm): el pago de Apple Pay que la automatización encoló con la app fuera, y el toque si llega
        // antes que el aviso. Solo en la primera vuelta a primer plano.
        let uitestWarmTap = uitestInboxNotificationWarmTapIfDue()
        if uitestWarmTap == "warm-tap-first" {
            NotificationService.routeTap(
                deepLink: UITestHooks.notificationTapLink, targetSessionID: nil,
                awaitsRemoteChange: UITestHooks.groupPushChangeKind != nil)
        }
        #endif

        // Process due scheduled payments (creates inbox drafts for warm resume)
        // Throttle: skip if bootstrap just ran (< 30 seconds ago) to prevent duplicate drafts
        let shouldProcessPayments = Date.now.timeIntervalSince(lastProcessDuePaymentsDate) > 30.0
        if shouldProcessPayments, !bootDuePaymentsWaitingForStore {
            processDueScheduledPayments(context: context)
        }
        // Materializar gastos de Apple Pay / dictados de Siri encolados por sus intents; refrescar
        // UI si crearon alguno (Bandeja/Registros reaccionan a `dataVersion`).
        if InboundCaptureDrain.drain(context: context) > 0 {
            sessionState.incrementDataVersion()
        }
        // Correo del banco por reenvío (2.3): los movimientos que el gateway leyó de los avisos reenviados pasan a la
        // Bandeja. Solo pregunta con la dirección preparada y los datos en la nube (`BankEmailDraftService.shouldSync`).
        // Lo apuntado en Yala web llega por la misma cola: antes, se pregunta a la web si hay sesiones abiertas (lote 1).
        // Y lo que apuntó la IA de la persona por el conector también: sin correo ni web, pregunta cada 2 minutos.
        Task { @MainActor in
            let webConnected = await ConnectedBrowsersPresence.refreshIfDue(client: ConnectedBrowsersClient())
            if await BankEmailDraftService.syncIfNeeded(context: context, webConnected: webConnected) > 0 {
                sessionState.incrementDataVersion()
            }
            // Lo que se guardó desde la tarjeta con Yala cerrada (2.4, YAL-561), y su permiso de inicio al día.
            if LiveActivities24Correo.cumplirPendientes(context: context) { sessionState.incrementDataVersion() }
            await LiveActivities24Correo.registrarInicio()
        }
        // Refrescar la caché de contexto del intent de Siri (subcategorías/divisa/cuentas).
        SiriIntentContextCache.refresh(context: context, defaultCurrency: appPreferences.defaultCurrencyCode.rawValue)
        ApplePayDraftService.refreshCurrencyHint(context: context)
        // Espeja el gate de bootstrap (paso del check inicial): en UITest el
        // alert de inbox solo se dispara vía el hook explícito -uitest-inbox-alert.
        // La re-emisión del hook aquí es load-bearing: el intent es transient y
        // la emisión temprana del bootstrap puede caer en un blip de scenePhase
        // (resetTransients) antes del primer drain — dedup por id cubre duplicados.
        if UITestHooks.isActive, let milestone = UITestHooks.milestoneUpgrade {
            RouterEntryGate.shared.submit(.presentMilestoneUpgrade(milestone))
        }
        if UITestHooks.isActive, UITestHooks.inboxNotificationTapMode == nil {
            if let notification = UITestHooks.inboxAlertPayload {
                RouterEntryGate.shared.submit(.showInboxAlert(notification))
            }
            if UITestHooks.showTrialOffer {
                RouterEntryGate.shared.submit(.presentTrialOffer)
            }
        } else {
            checkForPendingInboxDrafts(context: context)
        }
        #if DEBUG
        // El toque que llega después del aviso: `didReceive` lo entrega en otra vuelta del main actor.
        if uitestWarmTap == "warm-check-first" {
            Task { @MainActor in NotificationService.routeTap(
                deepLink: UITestHooks.notificationTapLink, targetSessionID: nil,
                awaitsRemoteChange: UITestHooks.groupPushChangeKind != nil) }
        }
        #endif

        checkForPendingControlAction()

        // Recuperar imagen compartida pendiente al volver a foreground (imagen compartida con
        // la app en background, o re-presentación si un intento previo se interrumpió). El gate
        // exige `isInitialized`, así que un `.active` temprano que racee con bootstrap no hace
        // nada aquí (el paso 21 de bootstrap lo cubre).
        checkForPendingSharedImage(site: "becameActive")
        checkForPendingSharedAudio()

        // Drain buffered intents (notif taps that arrived mid-onboarding
        // while app was foregrounded but blocked).
        RouterEntryGate.shared.drainDeferredBuffer()

        // Skip notification checks if bootstrap just ran (< 5 seconds ago)
        let shouldCheckNotifications = Date.now.timeIntervalSince(lastNotificationCheckDate) > 5.0

        if shouldCheckNotifications {
            Task {
                // Reintento del flip one-shot si el boot lo difirió por quiescencia del import
                // (restore de iCloud): sin este pass, esperaría hasta el próximo cold launch.
                ScheduledPaymentNotificationService.flipMasterToggleIfNeeded(context: context)
                await ensureNotificationsScheduled(context: context)
                await ReportNotificationService.shared.sendDueReports(context: context)
            }
        }
    }

    // MARK: - Control Center Action Handling

    /// App Group identifier from shared helper.
    private var appGroupID: String { WidgetURLHelper.appGroupIdentifier }

    /// Checks for and processes pending Control Center widget actions
    private func checkForPendingControlAction() {
        #if DEBUG
        print("AppBootstrapper: Checking for pending Control Center action in App Group: \(appGroupID)")
        #endif

        guard let defaults = UserDefaults(suiteName: appGroupID) else {
            #if DEBUG
            print("AppBootstrapper: Could not access App Group UserDefaults")
            #endif
            return
        }

        guard let action = defaults.string(forKey: "pendingControlAction") else {
            #if DEBUG
            print("AppBootstrapper: No pending Control Center action found")
            #endif
            return
        }

        // Antes del arranque la puerta Pro leería una suscripción sin cargar: la clave se queda y la trata el
        // arranque al terminar (paso 21b).
        guard EntryReadinessLogic.controlActionMayRun(isInitialized: isInitialized) else { return }

        // Clear the action immediately to prevent re-processing
        defaults.removeObject(forKey: "pendingControlAction")
        defaults.synchronize()

        #if DEBUG
        print("AppBootstrapper: Processing Control Center action: \(action)")
        #endif

        switch action {
        case "panel":
            setOrDeferDeepLink(.panel)
        case "new-transaction":
            // El control «Nuevo registro» del Centro de Control (S35f2). Hasta entonces la clave solo podía traer voz,
            // foto o el Panel, y una acción desconocida se borraba sin hacer nada.
            executeAction(.newTransaction)
        case "voice-entry":
            executeAction(.voiceEntry)
        case "image-entry":
            executeAction(.imageEntry)
        default:
            #if DEBUG
            print("AppBootstrapper: Unknown Control Center action: \(action)")
            #endif
        }
    }

    /// «Pruébalo ahora» de «¡Listo! Tienes Pro» (opción B de Jürgen, 20-nov-2026): abre voz o foto por la misma puerta
    /// que el Centro de Control y Siri, con su consentimiento y su paso al Panel.
    func performPanelAction(_ action: PanelAction) {
        executeAction(action)
    }

    /// Enqueues a panel-action intent, respecting feature toggles and Pro gates.
    /// Router handles readiness gating — intents queued while splash/wipe
    /// active drain automatically when consumers become ready.
    ///
    /// Lleva al Panel antes de la hoja, como `enqueueSharedImage` (decisión de Jürgen del 2026-10-12, ticket
    /// `widget-and-siri-entries-wait-for-the-panel-tab`): hasta ese día, con otra pestaña delante, el toque del widget
    /// traía Yala y la hoja esperaba a que la persona volviera al Panel por su cuenta. La hoja de Pro y la del
    /// consentimiento también salen en el Panel. Con una hoja abierta en otra pestaña, la pestaña cambia por debajo sin
    /// cerrarla y el Panel espera a que se cierre para presentar.
    private func executeAction(_ action: PanelAction) {
        // En una sesión solo grupos no hay Panel: el `.navigate(.panel)` se descarta y la hoja esperaba a un Panel que
        // nunca se monta, así que el toque del widget, del Centro de Control o del atajo de Siri abría Yala en Grupos
        // sin hacer nada (auditoría UX 2.2, lote 15). Se ofrece activar Yala completo, como el toque de cualquier
        // widget de datos en esa sesión (decisión de Jürgen del 2026-09-09).
        if sessionState.isGroupsFocusedShell {
            RouterEntryGate.shared.submit(.presentFullModeActivation)
            return
        }
        RouterEntryGate.shared.submit(.navigate(.panel))
        switch action {
        case .newTransaction:
            RouterEntryGate.shared.submit(.presentNewTransaction)
        case .voiceEntry:
            guard FeatureGateService.shared.canAccess(.voiceInput) else {
                RouterEntryGate.shared.submit(.presentUpgradeSheet(.voice))
                return
            }
            if AIConsentRevision.hasCurrentProcessingConsent() {
                RouterEntryGate.shared.submit(.presentVoiceEntry)
            } else {
                RouterEntryGate.shared.submit(.requestAIConsent(.voice))
            }
        case .imageEntry:
            guard FeatureGateService.shared.canAccess(.imageInput) else {
                RouterEntryGate.shared.submit(.presentUpgradeSheet(.image))
                return
            }
            if AIConsentRevision.hasCurrentProcessingConsent() {
                RouterEntryGate.shared.submit(.presentImageEntry)
            } else {
                RouterEntryGate.shared.submit(.requestAIConsent(.image))
            }
        }
    }

    /// Llamar cuando cambia needsExchangeRateReload
    func handleExchangeRateReloadRequest(container: ModelContainer) async {
        guard sessionState.needsExchangeRateReload else { return }
        await loadExchangeRates(context: container.mainContext)
        sessionState.needsExchangeRateReload = false
    }

    // MARK: - Unified shortcutID + CSV Mirror Migration (V3)

    /// Regenera UUIDs en `Account.shortcutID`, `Subcategory.shortcutID` y `Tag.id`,
    /// y rehidrata los CSV mirrors de Budget/TransactionItem/InboxDraft/FavoritePayment/
    /// ScheduledPayment desde M2M — todo en una sola save atómica.
    ///
    /// Estrategia por field:
    /// - `Tag.id` sin historia de persistencia confiable → regeneramos TODOS.
    ///   La heurística por duplicados falla con count==1 (UUID volátil pero único).
    /// - `Account.shortcutID` / `Subcategory.shortcutID` pueden tener UUIDs
    ///   estables sincronizados cross-device → heurística por duplicados preserva
    ///   los únicos (mantiene Atajos guardados).
    ///
    /// CSV mirrors:
    /// - M2M no-nil → encode UUIDs y escribir CSV (fresh state).
    /// - M2M nil (lazy hydration en curso) → nuke CSV stale + `sawRace=true`
    ///   para que el sentinel NO se marque y el próximo launch reintente.
    ///
    /// Atomicidad: si `save()` throwea, sentinel no se toca → próximo launch
    /// reintenta limpio. Si `sawRace=true`, sentinel tampoco se toca.
    ///
    /// Retry: el backfill CSV tiene cap `maxAttempts=5`; tras 5 launches con race
    /// persistente, el sentinel principal se marca igual y el resto queda al
    /// auto-heal lazy de `resolvedXIDs(scheduleBackfill: true)`. Esto evita el
    /// caso patológico donde una M2M `nil` permanente forzaría a `regenerateAllUUIDs`
    /// a reasignar Tag.id en cada cold launch indefinidamente (rompiendo Atajos
    /// cross-device). La regen tiene su propio sentinel `appEntityShortcutIDsRegeneratedV3`
    /// que se marca tras el primer save exitoso, independiente del race del backfill.
    private func migrateShortcutIDsAndRebuildCSVMirrors(
        context: ModelContext,
        waitedForSync: Bool,
        importSettled: Bool,
        waitDuration: TimeInterval
    ) {
        let sentinelKey = AppPreferences.Keys.appEntityShortcutIDsMigratedV3
        let regenKey = AppPreferences.Keys.appEntityShortcutIDsRegeneratedV3
        let attemptsKey = AppPreferences.Keys.appEntityShortcutIDsBackfillAttemptsV3
        let maxAttempts = 5
        guard !UserDefaults.standard.bool(forKey: sentinelKey) else { return }
        // Si esperamos el primer import de CloudKit pero hizo timeout, los records pueden
        // estar incompletos → diferir (retry next launch). Regenerar sobre datos parciales y
        // marcar el sentinel es irrecuperable: el sentinel bloquea re-runs, y los records que
        // lleguen después quedan con el UUID colapsado sin sanar. Backstop repetible:
        // `CategoryDeduplicationService.repairCollapsedIdentityUUIDs`; el backfill diferido lo
        // cubre el auto-heal lazy de CSV.
        guard !MigrationGateLogic.shouldDeferMigration(waitedForSync: waitedForSync, importSettled: importSettled) else {
            #if DEBUG
            print("AppBootstrapper: migrateShortcutIDsAndRebuildCSVMirrors deferred — CloudKit import didn't settle within timeout")
            #endif
            return
        }

        do {
            let accounts = try context.fetch(FetchDescriptor<Account>())
            let subcategories = try context.fetch(FetchDescriptor<Subcategory>())
            let tags = try context.fetch(FetchDescriptor<Tag>())

            // Regen sentinel: si ya corrió en un launch previo, NO re-regenerar
            // (preserva Tag.id cross-device estable aunque el backfill aún no converge).
            let regenAlreadyRan = UserDefaults.standard.bool(forKey: regenKey)
            // DIFERIDOS #29 (§5): en `.cloud` SALTAR la regeneración masiva — la patología del default
            // colapsado es CloudKit-specific; el applier del motor asigna ids explícitos del backend, y una
            // reinstalación post-cutover (sentinels de UserDefaults perdidos) ejecutaría `regenerateAllUUIDs`
            // sobre TODOS los tags pulleados → remap masivo injustificado. El backstop repetible
            // `repairCollapsedIdentityUUIDs` (ahora CON emisión de remap) cubre colisiones residuales legítimas.
            // Los sub-pasos de CSV backfill de abajo se CONSERVAN.
            //
            // INTENCIONAL (MENOR 6 del review): el skip QUEMA el `regenKey` igual (se marca tras el save de
            // abajo) — incluso tras una REVERSA §h posterior (device de vuelta en `.icloud`) la regeneración
            // masiva JAMÁS debe correr sobre ese corpus: los datos vienen del backend con ids explícitos
            // por-fila (sin la patología del default colapsado), el backstop quirúrgico cubre cualquier
            // colisión real, y un mass-regen post-reversa sería exactamente el path peligroso (remap masivo
            // de identidades ya sincronizadas). Quemar el sentinel aquí es el comportamiento deseado.
            let skipRegenInCloud = CloudSyncFlags.storageMode == .cloud
            let accountsRegen: Int
            let subsRegen: Int
            let tagsRegen: Int
            if regenAlreadyRan || skipRegenInCloud {
                accountsRegen = 0
                subsRegen = 0
                tagsRegen = 0
                if skipRegenInCloud && !regenAlreadyRan && !tags.isEmpty {
                    CloudSyncBreadcrumb.identityRemapRegenSkippedInCloud(tags: tags.count)
                }
            } else {
                // Tarjeta con varias divisas: lo de antes de regenerar, para reenlazar las líneas cuya principal
                // cambia de `shortcutID` (mismo reenlace que `repairCollapsedIdentityUUIDs`).
                let oldAccountIDs = accounts.map(\.shortcutID)
                let collidedAccountIDs = Set(collidedUUIDItems(accounts, keyPath: \.shortcutID).map(\.shortcutID))
                let linesToRelink = accounts.filter { account in
                    guard let parentID = account.parentAccountID else { return false }
                    return collidedAccountIDs.contains(parentID)
                }
                accountsRegen = regenerateDuplicateUUIDs(accounts, keyPath: \.shortcutID)
                let regeneratedAccounts = zip(accounts, oldAccountIDs)
                    .filter { $0.0.shortcutID != $0.1 }
                    .map { (account: $0.0, oldID: $0.1) }
                AccountLineService.relinkAfterIdentityRegeneration(linesBefore: linesToRelink,
                                                                   regenerated: regeneratedAccounts)
                subsRegen = regenerateDuplicateUUIDs(subcategories, keyPath: \.shortcutID)
                tagsRegen = regenerateAllUUIDs(tags, keyPath: \.id)
            }

            var sawRace = false

            // Budget: per-relation decision (M2M nil → nuke stale, M2M non-nil → encode).
            let budgets = try context.fetch(FetchDescriptor<Budget>())
            for budget in budgets {
                let plan = MigrationBackfillLogic.planForBudget(
                    accounts: budget.accounts,
                    subcategories: budget.subcategories,
                    tags: budget.tags
                )
                switch plan.accountIDsAction {
                case .writeFromM2M: budget.setAccountIDs(from: budget.accounts ?? [])
                case .nukeStale: budget.accountIDs = nil
                }
                switch plan.subcategoryIDsAction {
                case .writeFromM2M: budget.setSubcategoryIDs(from: budget.subcategories ?? [])
                case .nukeStale: budget.subcategoryIDs = nil
                }
                switch plan.tagIDsAction {
                case .writeFromM2M: budget.setTagIDs(from: budget.tags ?? [])
                case .nukeStale: budget.tagIDs = nil
                }
                if plan.sawRace { sawRace = true }
            }

            // TX/Draft/Favorite/Scheduled: escribir CSV directo SIN reasignar M2M
            // (reasignar marcaría dirty cada record → sync storm en cuentas grandes).
            let txs = try context.fetch(FetchDescriptor<TransactionItem>())
            for tx in txs {
                switch MigrationBackfillLogic.decideAction(m2m: tx.tags) {
                case .writeFromM2M: tx.tagIDs = CSVMirrorCodec.encode((tx.tags ?? []).map(\.id))
                case .nukeStale: tx.tagIDs = nil; sawRace = true
                }
            }
            let drafts = try context.fetch(FetchDescriptor<InboxDraft>())
            for draft in drafts {
                switch MigrationBackfillLogic.decideAction(m2m: draft.tags) {
                case .writeFromM2M: draft.tagIDs = CSVMirrorCodec.encode((draft.tags ?? []).map(\.id))
                case .nukeStale: draft.tagIDs = nil; sawRace = true
                }
            }
            let favorites = try context.fetch(FetchDescriptor<FavoritePayment>())
            for favorite in favorites {
                switch MigrationBackfillLogic.decideAction(m2m: favorite.tags) {
                case .writeFromM2M: favorite.tagIDs = CSVMirrorCodec.encode((favorite.tags ?? []).map(\.id))
                case .nukeStale: favorite.tagIDs = nil; sawRace = true
                }
            }
            let scheduled = try context.fetch(FetchDescriptor<ScheduledPayment>())
            for payment in scheduled {
                switch MigrationBackfillLogic.decideAction(m2m: payment.tags) {
                case .writeFromM2M: payment.tagIDs = CSVMirrorCodec.encode((payment.tags ?? []).map(\.id))
                case .nukeStale: payment.tagIDs = nil; sawRace = true
                }
            }

            SaveBreadcrumb.willSave("AppBootstrapper.migrateShortcutIDsAndRebuildCSVMirrors")
            try context.save()
            SaveBreadcrumb.didSave("AppBootstrapper.migrateShortcutIDsAndRebuildCSVMirrors")

            // Regen sentinel se marca SIEMPRE tras save exitoso (idempotente desde
            // segundo launch). Evita re-regenerar Tag.id si el backfill aún no converge.
            UserDefaults.standard.set(true, forKey: regenKey)

            // Sentinel principal: marca convergencia o cap de retries (whichever first).
            // Tras maxAttempts, se acepta el estado actual y se cede al auto-heal lazy.
            let attempts = UserDefaults.standard.integer(forKey: attemptsKey)
            if !sawRace || attempts + 1 >= maxAttempts {
                UserDefaults.standard.set(true, forKey: sentinelKey)
                UserDefaults.standard.removeObject(forKey: attemptsKey)
                AppPreferences.Keys.LegacyKeys.v2MigrationSentinels.forEach {
                    UserDefaults.standard.removeObject(forKey: $0)
                }
            } else {
                UserDefaults.standard.set(attempts + 1, forKey: attemptsKey)
            }

            MetricsService.canary(
                .appEntityShortcutIDsRegenerated,
                detail: "acc=\(accountsRegen)|sub=\(subsRegen)|tag=\(tagsRegen)|wait=\(migrationWaitBucket(waitDuration))|race=\(sawRace)",
                value: Double(accountsRegen + subsRegen + tagsRegen)
            )

            #if DEBUG
            print("AppBootstrapper: migrateShortcutIDsAndRebuildCSVMirrors — regen accounts=\(accountsRegen)/\(accounts.count), subs=\(subsRegen)/\(subcategories.count), tags=\(tagsRegen)/\(tags.count); CSV \(budgets.count) budgets + \(txs.count) txs + \(drafts.count) drafts + \(favorites.count) favorites + \(scheduled.count) scheduled (sawRace=\(sawRace), sentinel=\(sawRace ? "deferred" : "set"))")
            #endif
        } catch {
            #if DEBUG
            print("AppBootstrapper: migrateShortcutIDsAndRebuildCSVMirrors error: \(error)")
            #endif
            // Do NOT mark sentinel — retry next launch.
        }
    }

    /// Privacy-friendly wait-duration buckets — no exact timings.
    private func migrationWaitBucket(_ seconds: TimeInterval) -> String {
        switch seconds {
        case ..<0.1: return "lt_100ms"  // .runNow path
        case ..<1: return "lt_1s"
        case ..<3: return "1_3s"
        case ..<10: return "3_10s"
        default: return "gt_10s"
        }
    }

    // MARK: - Deep Link Handling

    /// URL Scheme from shared helper.
    private var urlScheme: String { WidgetURLHelper.urlScheme }

    /// Procesa URLs entrantes (deep links y universal links)
    func handleIncomingURL(_ url: URL) {
        // Google Sign-In (sesión 1): el SDK consume su callback (scheme = reversed client ID). Va
        // PRIMERO — el guard de `urlScheme` de abajo descartaría ese scheme. No-op barato para URLs
        // ajenas; sin orden-dependencia con invites (un invite link jamás es del scheme de Google).
        if GIDSignIn.sharedInstance.handle(url) { return }

        // Universal link: https://yala-app.pe/invite?s=...
        if InviteLinkService.isInviteLink(url) {
            handleInviteLink(url)
            return
        }

        guard url.scheme == urlScheme else { return }

        // Antes de terminar el arranque, lo que decide con estado aún sin cargar (Pro, consentimiento) espera.
        if EntryReadinessLogic.waitsForBootstrap(host: url.host, isInitialized: isInitialized) {
            entryURLsAwaitingBootstrap.append(url)
            SharedImageBreadcrumb.entryAwaitsBootstrap(host: url.host ?? "nil")
            return
        }

        #if DEBUG
        print("AppBootstrapper: Received deep link: \(url.absoluteString)")
        #endif

        // Telemetría propia: «abrió desde un widget» (uno al día). Solo los enlaces de la extensión llevan la marca.
        if WidgetURLHelper.cameFromWidget(url) { MetricsService.used(.widget) }

        switch url.host {
        case "shared-image":
            #if DEBUG
            UITestSharedImageStage.stageIfRequested(by: url)
            #endif
            if let firstImageURL = SharedContainerService.pendingImageURLs().first {
                enqueueSharedImage(firstImageURL)
            }

        case "shared-audio":
            #if DEBUG
            UITestSharedAudioStage.stageIfRequested(by: url)
            #endif
            if let audio = SharedContainerService.pendingAudioURLs().first {
                enqueueSharedAudio(audio)
            }

        case "voice-entry":
            executeAction(.voiceEntry)

        case "image-entry":
            executeAction(.imageEntry)

        case "new-transaction":
            executeAction(.newTransaction)

        case "panel":
            setOrDeferDeepLink(.panel)

        case "activate-full":
            // El widget de una sesión solo grupos invita a activar Yala completo (decisión de Jürgen, 2026-09-09). Se
            // decide con el eje VIVO, no con el que tenía el widget al pintarse: si la persona ya lo activó, el toque
            // lleva al Panel, que es lo que ese widget enseña ahora.
            if sessionState.isGroupsFocusedShell {
                RouterEntryGate.shared.submit(.presentFullModeActivation)
            } else {
                setOrDeferDeepLink(.panel)
            }

        case "statistics":
            // `statistics/<pestaña>[/<período>]` con las cuatro pestañas (UX 2.2 · L11-2): antes solo se entendían
            // `records` y `categories`, y `statistics/trends` se quedaba en la última pestaña usada.
            if let request = StatisticsDeepLink.request(fromComponents: url.pathComponents) {
                StatisticsDeepLinkTarget.shared.request(request)
            }
            setOrDeferDeepLink(.statistics)

        case "planning":
            // `planning/scheduled-payments` lo usan los widgets de pagos («Próximos pagos» y «Próximo pago»): sin la
            // sub-pestaña, Planificación abría la última vista, de fábrica Presupuestos (auditoría UX 2.2, lote 15).
            if url.pathComponents.contains("scheduled-payments") {
                setOrDeferDeepLink(.scheduledPayments)
                // «Aún no tienes pagos planificados · Toca para crear uno» del widget (UX 2.2 · L15-2): el editor de un pago
                // nuevo, por el mismo camino que el paso de «Primeros pasos».
                if url.pathComponents.contains("new"), widgetMayOpenAnEditor() {
                    RouterEntryGate.shared.submit(.autoOpenScheduledEditor)
                }
            } else {
                setOrDeferDeepLink(.planning)
            }

        case "budgets":
            setOrDeferDeepLink(.budgets)
            // «Aún no tienes presupuestos · Toca para crear uno» del widget (UX 2.2 · L15-2).
            if url.pathComponents.contains("new"), widgetMayOpenAnEditor() {
                RouterEntryGate.shared.submit(.autoOpenBudgetEditor)
            }

        case "records":
            // `records/<token>`: un resultado de Spotlight abre ese registro (card ste6). El id espera hasta que la
            // ventana que drena Registros lo recoge, como el de la ficha de una cuenta.
            if let token = SpotlightRecordLink.token(fromDeepLink: "records" + url.path),
               let recordID = SpotlightRecordLink.identifier(fromToken: token) {
                SpotlightRecordTarget.shared.request(recordID)
            }
            setOrDeferDeepLink(.recordsStandalone)

        case "accounts":
            // «Abrir cuenta» de Siri (`OpenAccountIntent`, iOS 27): `accounts/<shortcutID>` abre la ficha de esa cuenta en
            // el Panel por el mismo camino que el aviso de la tarjeta (UX 2.2 · L10-14). Sin id válido, el Panel.
            if let accountID = AlertDeepLink.account.id(fromDeepLink: "accounts" + url.path) {
                AlertDeepLinkTarget.account.request(accountID)
            }
            setOrDeferDeepLink(.panel)

        case LiveActivities24Enlaces.host:
            // Un botón de una tarjeta de Live Activities 2.4 («Editar», «Completar», «Elegir cuenta», tocar el
            // presupuesto): el mismo destino que su notificación, por el mismo camino.
            if let (destino, abrirEditor, respaldo) = LiveActivities24Enlaces.leer(url) {
                if abrirEditor, let pagoID = AlertDeepLink.scheduledPayment.id(fromDeepLink: destino) {
                    LiveActivities24AbrirEditor.shared.pedir(pagoID)
                }
                if let respaldo { LiveActivities24Puente.alTocar(respaldo: respaldo) }
                NotificationService.routeTap(deepLink: destino, targetSessionID: nil)
            }

        case "groups":
            if let groupID = url.pathComponents.last, groupID != "/" {
                setOrDeferDeepLink(.groupDetail(groupID: groupID))
            } else {
                setOrDeferDeepLink(.groups)
            }

        #if DEBUG
        case "uitest-notice":
            UITestRouterNoticeStage.submitIfRequested(by: url)
        #endif

        default:
            #if DEBUG
            print("AppBootstrapper: Unknown deep link host: \(url.host ?? "nil")")
            #endif
        }
    }

    /// «Toca para crear uno» de un widget abre el editor solo si la ventana no tiene nada delante: el consumidor de
    /// Planificación no espera a que se cierre una hoja, y encender el editor con el anchor ocupado lo deja pegado (o
    /// cambia una edición abierta por un pago en blanco). Con algo delante, el toque lleva a la pantalla y nada más
    /// (review adversarial del 2026-10-20).
    private func widgetMayOpenAnEditor() -> Bool {
        let navigation = SceneRegistry.shared.routingNavigation
        guard navigation?.shellModalBlocker == nil else { return false }
        let scene = SceneRegistry.shared.routingTargetID.flatMap { SceneRegistry.shared.windowScene(for: $0) }
        return !ModalPresentationProbe.isAnythingPresented(in: scene)
    }

    // MARK: - Invite Link Handling

    /// Procesa un universal link de invitación de grupo.
    /// Acceso internal para que YalaAppDelegate pueda llamarlo.
    func handleInviteLink(_ url: URL) {
        handleInviteLink(url, didRefreshFlags: false)
    }

    /// Enrutado por CANAL. **El parser backend se evalúa SIN gatear por el flag y ANTES del camino
    /// CKShare**, y ese orden es el invariante — ver `GroupInviteChannelRoutingLogic`, que lleva el
    /// porqué completo. Resumen de lo que costó (device, 2026-07-31): el gate `if
    /// CloudSyncFlags.groupsBackendEnabled` prometía «con el flag OFF, byte-idéntico al camino
    /// CKShare», pero un link backend NO cae al `guard let shareURL else` de abajo —
    /// `extractShareURL` LO ACEPTA, porque su `s` decodifica a `…/invite?g=..&t=..`, una URL válida,
    /// y el guard host/path valida el URL EXTERIOR. ⇒ el invite backend se colaba al canal CKShare
    /// disfrazado y moría sin una sola línea de UI.
    ///
    /// `didRefreshFlags` solo lo pone a `true` la continuación de `.refreshFlagsThenRetry`.
    private func handleInviteLink(_ url: URL, didRefreshFlags: Bool) {
        let backendInvite = InviteLinkService.extractBackendInvite(from: url)
        // La marca del grupo (`n`/`i`/`c`/`m`) se extrae UNA vez y acompaña a TODAS las ramas que
        // persisten el intent, no solo a la caliente. Antes solo la calculaba `enterBackendInvite` en su
        // rama inicializada — y era justo la minoría de los casos: el invitado típico llega desde la web
        // con la app cerrada, que cae en el `!isInitialized` de abajo.
        let branded = InviteLinkService.extractMetadata(from: url)

        let route = GroupInviteChannelRoutingLogic.route(
            isBackendLink: backendInvite != nil,
            flagEnabled: CloudSyncFlags.groupsBackendEnabled,
            didRefreshFlags: didRefreshFlags
        )
        // «Abriendo tu invitación…» desde el primer instante (card z81w): con la bienvenida delante, un enlace que se va a
        // encaminar la tapa hasta que la cadena del invitado la releve; uno que no se puede abrir la devuelve.
        switch route {
        case .backend, .refreshFlagsThenRetry:
            if InviteOpeningLogic.showsOpeningScreen(
                hasCompletedOnboarding: UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding)) {
                InviteOpeningState.shared.begin(origin: isInitialized ? "warm" : "cold")
            }
        case .ckShare, .backendUnavailable:
            InviteOpeningState.shared.finish(.linkFailed)
        }

        switch route {
        case .ckShare:
            // **Fase 3: este canal ya no existe.** Un link de CKShare no puede unir a nadie —el transporte
            // que aceptaba el share se borró—, así que la rama INFORMA en vez de quedarse muda. Un apagón
            // silencioso aquí (tapear un enlace y que no pase nada) es el peor modo de fallo de esta épica,
            // y el copy correcto es el mismo de `.backendUnavailable`: el enlace no es inválido, el canal
            // que lo servía es el que ya no está.
            // El copy de `.showInviteError` («ya no es válido o expiró; pídele al admin que regenere uno»)
            // es LITERALMENTE cierto aquí, al revés que en `.backendUnavailable`: el enlace regenerado
            // será del canal backend y ese sí funciona. Por eso este camino no reusa
            // `groups.invite.channelUnavailable`, cuyo «guardamos tu solicitud» sería falso — aquí no se
            // persiste ningún intent.
            logger.error("Invite: CKShare link but that channel no longer exists (Fase 3) — informing user")
            MetricsService.canary(.groupJoinIntentDeferred, detail: "ckShareChannelRemoved")
            RouterEntryGate.shared.submit(.showInviteError(
                String(localized: "groups.invite.linkInvalidDetail")
            ))

        case .backend:
            // `route` devuelve `.backend` solo con `isBackendLink == true` ⇒ el guard no es
            // alcanzable; está por no forzar el unwrap (regla inviolable del repo).
            guard let backendInvite else { return }
            enterBackendInvite(groupID: backendInvite.groupID, token: backendInvite.token, branded: branded)

        case .refreshFlagsThenRetry:
            guard let backendInvite else { return }
            // El intent va ANTES del await: si el refresh no vuelve (red muerta, kill del proceso),
            // la intención del usuario ya está en disco y el reconciler la retoma en el siguiente
            // boot/foreground con el flag ya encendido. `force: true` NO es cosmético — sin él
            // `refreshIfDue` es un no-op en el caso EXACTO del bug («fetcheé hace menos de 6 h»);
            // y es acción de usuario con intención explícita, no un poll, así que no toca
            // `refreshMinInterval` para nadie más. El spam sigue acotado —un `force` que llega con
            // otro fetch en vuelo ESPERA a ése en lugar de abrir uno nuevo— y porque esta rama exige
            // link backend Y flag OFF.
            //
            // Que ese await ESPERE al fetch del arranque es justo lo que hace que la re-entrada de
            // abajo lea un flag ya decidido. Cuando el `force` se rendía ante el en-vuelo (el guard
            // `inFlight` de `refreshIfDue`, hasta el 2026-09-05), este camino no tocaba la red y la
            // re-lectura caía en `.backendUnavailable`: el recién instalado veía «no pudimos abrir
            // esta invitación» con el canal encendido, y en su primer minuto con el producto.
            persistBackendInviteIntent(
                groupID: backendInvite.groupID, token: backendInvite.token, branded: branded)
            logger.notice("Invite: backend link with flag OFF → forcing remote-config refresh")
            Task { @MainActor in
                await RemoteConfigClient.shared.refreshIfDue(force: true)
                self.handleInviteLink(url, didRefreshFlags: true)
            }

        case .backendUnavailable:
            guard let backendInvite else { return }
            // Idempotente (upsert que preserva displayName/currency): cubre el caso de que esta rama
            // se alcance sin haber pasado por la anterior.
            persistBackendInviteIntent(
                groupID: backendInvite.groupID, token: backendInvite.token, branded: branded)
            logger.error("Invite: backend link but channel still OFF after refresh — intent kept, informing user")
            MetricsService.canary(.groupJoinIntentDeferred, detail: "backendChannelOff")
            // `.showGroupSyncError` y NO `.showInviteError`: el título de ese último está hardcodeado
            // a `groups.invite.linkInvalidTitle` («Enlace no válido»), que aquí sería FALSO — el
            // enlace es perfecto, lo que está apagado es el canal — y mandaría al invitado a pedir
            // uno nuevo que tampoco funcionaría. Mismo criterio que `handleJoinError`, que reserva
            // `showInviteError` para el `invalidInvite` de verdad.
            RouterEntryGate.shared.submit(.showGroupSyncError(
                String(localized: "groups.invite.channelUnavailable")
            ))
        }
    }

    /// Adopción del dominio + intent DURABLE + canario. Es el par exacto que ya hacían el cold path
    /// y `GroupBackendInviteEntryHandler.handle`; extraído porque ahora hay un tercer llamador (flag
    /// OFF). La adopción va aquí y no solo en `handle` porque el reconciler completa el join vía
    /// `drive`, que no lo toca: sin esto el invitado entraría al grupo y, en un dispositivo sellado
    /// por «empiezo de cero», sus gastos no llegarían nunca a su Panel.
    private func persistBackendInviteIntent(
        groupID: String,
        token: String,
        branded: InviteLinkService.BrandedMetadata = .empty
    ) {
        UserDefaults.standard.set(true, forKey: AppPreferences.Keys.groupsBetaUnlocked)
        GroupBackendInviteEntryHandler.persistIntent(groupID: groupID, token: token, branded: branded)
        // `canaryOnce` y NO `canary`: el camino `.refreshFlagsThenRetry` persiste el intent y DESPUÉS
        // re-entra en `handleInviteLink`, así que un solo tap pasaba por aquí y luego por el emisor de
        // `GroupBackendInviteEntryHandler.handle` — DOS eventos por una sola intención, y justo en la
        // cohorte del rollout (flag remoto stale) que es la que uno querría medir. La clave es el
        // `groupID` para que una invitación a OTRO grupo sí cuente; el dedup es por sesión de proceso,
        // así que un reintento tras relanzar también cuenta, que es correcto: es otro intento.
        // El otro emisor usa esta MISMA clave a propósito — cambiar una sin la otra reabre el doble conteo.
        MetricsService.canaryOnce(.groupJoinIntentPersisted, key: groupID)
    }

    /// Canal backend con el flag ON (comportamiento previo de la rama C2, sin cambios).
    private func enterBackendInvite(
        groupID: String,
        token: String,
        branded: InviteLinkService.BrandedMetadata
    ) {
        if !isInitialized {
            // R4: persistir el intent backend y RETORNAR — el trigger boot del reconciler lo completa
            // (el link backend JAMÁS cae al deferral CKShare del camino CKShare). M1: alineado con el
            // warm handle() — desbloquea beta, o el invitado cold-launch quedaría detrás del beta gate
            // sin ver su grupo.
            // La marca viaja CON el intent: este es el camino del invitado que llega desde la web con la
            // app cerrada —el caso dominante— y hasta hoy era el único que ni siquiera la extraía.
            persistBackendInviteIntent(groupID: groupID, token: token, branded: branded)
            #if DEBUG
            print("AppBootstrapper: Deferring BACKEND invite (persisted) — not yet initialized")
            #endif
            return
        }
        Task { @MainActor in
            await GroupBackendInviteEntryHandler.handle(
                groupID: groupID,
                token: token,
                branded: branded,
                source: .universalLink
            )
        }
    }

    /// `true` si el error de fetch/accept del share es transitorio (red) y vale la
    /// pena reintentar — vs permanente (share borrado, sin permiso, link inválido),
    /// donde se limpia el store. Espejo de la filosofía de `PendingLeaveShareTracker`
    /// (persistir para reintentar ante fallos de red).
    nonisolated static func isRecoverableInviteFetchError(_ error: Error) -> Bool {
        guard let ckError = error as? CKError else { return false }
        switch ckError.code {
        case .networkUnavailable, .networkFailure, .serviceUnavailable,
             .requestRateLimited, .zoneBusy:
            return true
        default:
            return false
        }
    }

    // MARK: - Deep Link Deferral

    private func setOrDeferDeepLink(_ destination: DeepLinkDestination) {
        RouterEntryGate.shared.submit(.navigate(destination))
    }

    // MARK: - Private Bootstrap Tasks

    private func loadExchangeRates(context: ModelContext) async {
        // Get today's rate
        await ExchangeRateService.shared.updateTodayIfNeeded(context: context)

        // Card apsn · **el histórico va FUERA del camino que el arranque espera.** En el primer arranque (y cada 30 días)
        // `preloadHistoricalIfNeeded` pide 12 meses en 12 peticiones seguidas con 0,5 s de pausa entre cada una: en un
        // iPhone que atesta son más de 6 s solo de pausas, y mientras tanto el bloqueo `bootstrapPending` retiene la cadena
        // de Grupos de la bienvenida —el QA del 21-oct midió ~10 s de pantalla negra tras «Vengo por un grupo»—. En el
        // simulador no se ve: sin App Attest las 12 fallan al instante y el arranque acaba en 1,2 s.
        //
        // Lo que va detrás conserva su orden, dentro de la misma tarea: el barrido del 1:1 justo después de refrescar las
        // tasas y antes del reparador, para que lo que reabra se arregle en este mismo arranque. Para mostrar importes basta
        // la tasa de hoy, que sí se espera arriba.
        guard historicalRatesTask == nil else { return }
        let token = UUID()
        historicalRatesTaskToken = token
        historicalRatesTask = Task { @MainActor in
            // Al terminar se suelta, para que otra carga de tasas en este proceso pueda volver a lanzarla; solo si sigue
            // siendo esta (una cancelada por el swap no suelta la del remonte).
            defer {
                if self.historicalRatesTaskToken == token { self.historicalRatesTask = nil }
            }
            // Preload historical data if needed (first launch or after data wipe)
            await ExchangeRateService.shared.preloadHistoricalIfNeeded(context: context)
            // El swap la cancela al soltar los contextos: lo que sigue escribiría en el contenedor que se va.
            guard !Task.isCancelled else { return }

            // Barrido one-shot: devuelve a la cola las transacciones que el código viejo selló con un 1:1
            // envenenado. Va JUSTO ANTES del reparador y después de refrescar las tasas, para que lo que
            // reabra se arregle en este mismo arranque en vez de esperar al siguiente.
            TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded(context: context)

            // Update transactions with provisional exchange rates
            await TransactionUpdateService.updateProvisionalTransactions(context: context)
        }
    }

    /// Card apsn · la tarea del histórico de tasas (ver `loadExchangeRates`). Una por proceso: el arranque solo se repite en
    /// el remonte del swap, y `releaseModelContextsForSwap` la cancela y la suelta antes, porque retiene el contexto del
    /// contenedor que se va (con ella viva, el release no verificaría y el cierre caería al relanzamiento).
    private var historicalRatesTask: Task<Void, Never>?
    private var historicalRatesTaskToken: UUID?

    /// Clave UserDefaults del flag idempotente de la migración Live Balance.
    // MARK: - Biometric keychain cleanup (removed in-app lock)

    private static let biometricKeychainCleanedKey = "biometricKeychainCleanedV1"

    /// One-shot: borra los items de Keychain que dejó el antiguo bloqueo biométrico
    /// in-app (removido). El Keychain SOBREVIVE a la desinstalación, así que sin esto
    /// quedarían huérfanos para siempre. Idempotente (SecItemDelete de algo inexistente
    /// es no-op); el sentinel sólo evita re-ejecutarlo en cada cold launch. No toca
    /// SwiftData → no requiere gate de quiescencia.
    private func cleanupBiometricKeychainIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: Self.biometricKeychainCleanedKey) else { return }
        KeychainService.delete(forKey: "biometricEnabled")
        KeychainService.delete(forKey: "biometricLockTimeout")
        UserDefaults.standard.set(true, forKey: Self.biometricKeychainCleanedKey)
        #if DEBUG
        print("[AppBootstrapper] Cleaned up orphaned biometric keychain items")
        #endif
    }

    /// S30: las líneas con el nombre automático de una tarjeta que ya se llama de otra forma pasan al nombre de hoy
    /// (`AccountLineService.repairStaleLineNames`). Sin flag: sin nada que arreglar no escribe, y así alcanza a las líneas
    /// que llegan después por sincronización. Si el import no se asienta, espera al próximo arranque.
    private func repairStaleLineNamesIfNeeded(context: ModelContext) async {
        guard await awaitPersonalStoreReady(for: context) else {
            SaveBreadcrumb.deferred("AppBootstrapper.repairStaleLineNames", "import not quiescent")
            return
        }
        do {
            let repaired = try AccountLineService.repairStaleLineNames(in: context)
            if repaired > 0 {
                WidgetDataCache.updateCache(context: context)
                SessionState.shared.incrementDataVersion()
            }
            #if DEBUG
            print("AppBootstrapper: repairStaleLineNames renamed \(repaired) line(s)")
            #endif
        } catch {
            #if DEBUG
            print("AppBootstrapper: repairStaleLineNames failed: \(error) — will retry next launch")
            #endif
        }
    }

    private static let liveBalanceMigrationKey = "hasMigratedToLiveBalance"

    /// Migración v2.0 (épico Live Balance multi-divisa): recalcula
    /// `amountInPreferredCurrency` para TODAS las transacciones existentes
    /// para limpiar snapshots inconsistentes (en particular saldos iniciales
    /// pre-fix B1). El flag `hasMigratedToLiveBalance` solo se setea tras
    /// éxito — si falla por offline o error, próxima apertura reintenta.
    private func migrateToLiveBalanceIfNeeded(context: ModelContext) async {
        guard !UserDefaults.standard.bool(forKey: Self.liveBalanceMigrationKey) else { return }

        // Gate de quiescencia: el bulk recalc (`CurrencyChangeService.updateAllTransactions`) guarda
        // `TransactionItem` (store personal); durante el import del restore dispararía el assert.
        // Espera a que el import asiente y corre esta sesión; si no asienta, NO setea el flag → reintenta.
        guard await awaitPersonalStoreReady(for: context) else {
            SaveBreadcrumb.deferred("AppBootstrapper.migrateToLiveBalance", "import not quiescent")
            return
        }

        do {
            SaveBreadcrumb.willSave("AppBootstrapper.migrateToLiveBalance")
            try await CurrencyChangeService.shared.updateAllTransactions(
                to: CurrencyDefaults.currentPreferred,
                context: context,
                onProgress: { progress in
                    #if DEBUG
                    if Int(progress * 100) % 25 == 0 {
                        print("[LiveBalance] migration: \(Int(progress * 100))%")
                    }
                    #endif
                }
            )
            SaveBreadcrumb.didSave("AppBootstrapper.migrateToLiveBalance")
            // Solo marca completo si el store siguió quieto durante TODO el recalc. Si un lote del
            // import llegó a mitad, `ExchangeRateService.persistRate` pudo diferir tasas (cache
            // incompleta) → NO marcar el flag, reintentar al próximo arranque (evita conversiones stale).
            guard iCloudSyncService.shared.isImportQuiescent else {
                SaveBreadcrumb.deferred("AppBootstrapper.migrateToLiveBalance", "import resumed mid-migration — will retry")
                return
            }
            UserDefaults.standard.set(true, forKey: Self.liveBalanceMigrationKey)
            #if DEBUG
            print("[LiveBalance] migration completed successfully")
            #endif
        } catch {
            #if DEBUG
            print("[LiveBalance] migration failed: \(error). Will retry next launch.")
            #endif
            // NO setear flag → próxima apertura reintentará
        }
    }

    /// Barrido one-shot que le devuelve el signo a los gastos que el chat guardó sin firmar
    /// (ticket `chat-rows-with-unsigned-amount-have-no-repair-path`). El criterio y la decisión de
    /// migrar a ciegas viven en `ChatUnsignedExpenseRepairService`; aquí solo está el gate.
    ///
    /// El flag se consulta ANTES de esperar por el store: una vez que el barrido ha corrido, los
    /// arranques siguientes no deben pagar el poll de quiescencia por nada.
    private func repairUnsignedChatExpensesIfNeeded(context: ModelContext) async {
        guard
            !UserDefaults.standard.bool(forKey: ChatUnsignedExpenseRepairService.repairSweepKey)
        else { return }

        // La ventana cierra AHORA, antes de la espera: lo que la persona registre mientras tanto ya
        // lo escribió un build que firma y no debe voltearse.
        ChatUnsignedExpenseRepairService.armWindowCloseIfNeeded()

        // Gate de quiescencia: el barrido escribe `TransactionItem` (store personal) y hace `save()`;
        // durante el import del restore eso dispara el `_assertionFailure` interno de SwiftData. Si el
        // import no asienta, NO se marca el flag → reintenta en el próximo arranque.
        guard await awaitPersonalStoreReady(for: context) else {
            SaveBreadcrumb.deferred(
                "AppBootstrapper.repairUnsignedChatExpenses", "import not quiescent")
            return
        }

        ChatUnsignedExpenseRepairService.repairUnsignedChatExpensesIfNeeded(context: context)
    }

    private func loadSubscriptionStatus() async {
        let store = StoreKitManager.shared
        await store.loadProducts()
        await refreshSubscriptionStatus()
    }

    /// Re-checks entitlements (local StoreKit cache, no network) and syncs state.
    /// Used by both cold launch and foreground resume.
    private func refreshSubscriptionStatus() async {
        let store = StoreKitManager.shared
        await store.updateSubscriptionStatus()

        // C-8: el derecho de la CUENTA se sincroniza FUERA de este camino — `refreshSubscriptionStatus`
        // se espera secuencialmente en el paso 3 del bootstrap, y `sync()` hace RED: dejarlo aquí ataría
        // el cold launch a la latencia del gateway. El resultado llega por el mismo método (una sola
        // reentrada: tras un sync exitoso el throttle de `shouldRefresh` devuelve false, así que la
        // segunda pasada no vuelve a lanzarlo).
        scheduleAccountEntitlementSync()

        if sessionState.isProUser != store.isProUser {
            sessionState.isProUser = store.isProUser
        }

        checkForDowngrade()

        // Track trial status for upsell service
        if store.isInTrial {
            ProUpsellService.shared.recordTrialStarted()
        }

        // Check for trial expired (shows sheet once). Suprimido en UITest: las
        // emisiones automáticas de monetización presentan sheets no deterministas
        // sobre los flujos bajo test (mismo precedente que checkForPendingInboxDrafts
        // en bootstrap). Post-gate Clase D estos intents encolados SÍ presentan —
        // en baseline quedaban en cola sin drenar y los tests pasaban de suerte.
        if ProUpsellService.shared.shouldShowTrialExpiredSheet(), !UITestHooks.isActive {
            RouterEntryGate.shared.submit(.presentTrialExpired)
        }
    }

    /// C-8: vincula/refresca el derecho de la cuenta en background y, SOLO si cambió, vuelve a
    /// derivar el estado de suscripción (que re-espeja `SessionState`, re-evalúa el downgrade y el
    /// sheet de trial). En producción sigue siendo un no-op inmediato sin tocar la red, pero desde D-R1
    /// paso 1 corta un guard más abajo: `isConfigured` ya pasa, y lo que devuelve `false` es la ausencia
    /// de `userID` (no hay sesión de nube). Task único cancelable — boot y foreground pueden coincidir.
    private func scheduleAccountEntitlementSync() {
        accountEntitlementTask?.cancel()
        accountEntitlementTask = Task { @MainActor in
            guard await AccountEntitlementService.shared.sync(), !Task.isCancelled else { return }
            await refreshSubscriptionStatus()
        }
    }

    /// Check if user has downgraded from Pro and needs to resolve excess items
    private func checkForDowngrade() {
        let store = StoreKitManager.shared

        guard store.justDowngraded else { return }

        #if DEBUG
        print("AppBootstrapper: Detected downgrade from Pro to Free")
        #endif

        // El tema y el icono de Pro ya NO vuelven aquí: los avisa y los devuelve la hoja de fin de Pro al confirmar
        // (UX 2.2 · L16-11 para el icono; el tema, decisión B de Jürgen del 2026-10-21). Antes el tema volvía en silencio
        // al arrancar y la app cambiaba de aspecto sin explicación.

        // Mark that we need to show downgrade resolution
        // The actual resolution sheet is shown from ContentView which has access to data
        // (suprimido en UITest — ver nota en refreshSubscriptionStatus).
        if !UITestHooks.isActive {
            RouterEntryGate.shared.submit(.presentDowngradeResolution)
        }
    }

    private func processDueScheduledPayments(context: ModelContext) {
        // Only create drafts, notification is handled by checkForPendingInboxDrafts
        _ = ScheduledPaymentDraftService.processDuePayments(context: context)
        // El interés de las cuotas cuyo corte ya llegó (card YAL-400): con la misma espera al almacén que los pagos.
        InteresCuotasService.reconciliar(context: context)
        // Lo que otro teléfono pasó a cuotas del saldo inicial de una tarjeta, sin conexión (card YAL-741).
        SaldoInicialEnCuotasService.completarPendientes(context: context)
        lastProcessDuePaymentsDate = Date.now
    }

    /// Signature key for processed inbox draft idempotency. Per-draft stable
    /// across syncs: `createdAt.timeIntervalSince1970 + "-" + sourceTypeRaw`.
    /// Capped at 500 entries (FIFO evict).
    private static let processedSignaturesKey = "processedInboxDraftSignatures"
    private static let processedSignaturesCap = 500

    /// Firmas del último check, pendientes de quemar al presentarse el alert.
    private var pendingInboxSignaturesToBurn: [String] = []

    private func inboxDraftSignature(_ draft: InboxDraft) -> String {
        "\(draft.createdAt.timeIntervalSince1970)-\(draft.sourceTypeRaw)"
    }

    private func loadProcessedInboxSignatures() -> [String] {
        UserDefaults.standard.stringArray(forKey: Self.processedSignaturesKey) ?? []
    }

    private func saveProcessedInboxSignatures(_ signatures: [String]) {
        var bounded = signatures
        if bounded.count > Self.processedSignaturesCap {
            bounded.removeFirst(bounded.count - Self.processedSignaturesCap)
        }
        UserDefaults.standard.set(bounded, forKey: Self.processedSignaturesKey)
    }

    private func checkForPendingInboxDrafts(context: ModelContext) {
        // Card p0iu: en «Solo grupos» la Bandeja no se ve; el aviso esperaría a quien no puede abrirla. Sin firmar nada,
        // así que al volver a Yala completo el primer plano siguiente avisa de lo pendiente.
        guard !PersonalRemindersPause.isPaused() else { return }
        // Idempotency via per-draft signatures (createdAt + sourceType).
        // Legacy Date-based watermark is dropped on migration — the first
        // post-upgrade check emits an alert for all real pending drafts
        // (no silent suppression).
        UserDefaults.standard.removeObject(forKey: "lastInboxDraftCheckDate")

        var processed = Set(loadProcessedInboxSignatures())

        let pendingDescriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate<InboxDraft> { $0.statusRaw == "pending" }
        )

        var notification = PendingInboxNotification()
        var newSignatures: [String] = []

        do {
            let drafts = try context.fetch(pendingDescriptor)
            for draft in drafts {
                let sig = inboxDraftSignature(draft)
                guard !processed.contains(sig) else { continue }
                processed.insert(sig)
                newSignatures.append(sig)
                notification.count(sourceTypeRaw: draft.sourceTypeRaw)
            }
        } catch {
            #if DEBUG
            print("AppBootstrapper: Error checking inbox drafts: \(error)")
            #endif
        }

        // Las firmas se queman en el DRAIN (presentación real del alert), no aquí:
        // quemarlas al emitir perdía la alerta para siempre si el intent transient
        // se dropeaba en background o el cover colisionaba. Retenidas en memoria;
        // una re-corrida del productor antes del drain recomputa el mismo set.
        pendingInboxSignaturesToBurn = newSignatures

        // Con la Bandeja abierta en la ventana que está delante, lo nuevo ya se ve en ella: se da por avisado sin pedir
        // el aviso (la puerta lo tiraría igual y, sin quemar, volvía en el primer plano siguiente con los mismos
        // borradores). Abierta solo en una ventana de detrás (iPad), no se quema: la puerta lo tira y el aviso vuelve
        // cuando esa hoja se cierre, como antes.
        if SceneRegistry.shared.routingNavigation?.isInboxSheetVisible == true {
            commitPendingInboxAlertSignatures()
            return
        }

        if !notification.isEmpty {
            // Enqueue — readiness gating handles splash timing.
            RouterEntryGate.shared.submit(.showInboxAlert(notification))
        }
    }

    #if DEBUG
    private var uitestWarmTapDone = false
    private var uitestGroupPushChangeStarted = false

    /// Card th4n: con la app en segundo plano, el aviso de grupo la despierta y sincroniza fuera (la vuelta dura 1 s y
    /// acaba antes de volver). Lo llama `YalaApp.handleScenePhase` al pasar a segundo plano; solo la primera vez.
    func uitestGroupPushChangeInBackground(context: ModelContext) {
        guard UITestHooks.groupPushChangeKind != nil,
              UITestHooks.inboxNotificationTapMode?.hasPrefix("warm-") == true else { return }
        Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            self.uitestStartGroupPushChange(context: context, lasting: .seconds(1))
        }
    }

    /// La vuelta fingida del canal de Grupos con el cambio de `-uitest-group-push-change`, una vez por proceso.
    private func uitestStartGroupPushChange(
        context: ModelContext, lasting duration: Duration, landsAfterFirstWaiter: Duration? = nil
    ) {
        guard !uitestGroupPushChangeStarted, let kind = UITestHooks.groupPushChangeKind else { return }
        uitestGroupPushChangeStarted = true
        GroupsSyncClient.shared.uitestRunFakeRemoteCycle(lasting: duration, landsAfterFirstWaiter: landsAfterFirstWaiter) {
            UITestHooks.applyGroupPushChange(kind: kind, context: context)
        }
    }
    /// Lo enciende `YalaApp.handleScenePhase` al pasar a segundo plano: el `.active` del arranque no es una vuelta.
    var uitestWentToBackground = false

    /// Devuelve el modo `warm-…` de `-uitest-inbox-notification-tap` la PRIMERA vez que la app vuelve a primer plano (no
    /// en el `.active` del arranque) y encola antes un pago de Apple Pay en el App Group, como la automatización de
    /// Wallet con la app fuera. Las vueltas siguientes no hacen nada: sirven para comprobar que el aviso no vuelve.
    private func uitestInboxNotificationWarmTapIfDue() -> String? {
        guard let mode = UITestHooks.inboxNotificationTapMode, mode.hasPrefix("warm-"),
              uitestWentToBackground, isInitialized, !uitestWarmTapDone else { return nil }
        uitestWarmTapDone = true
        if UITestHooks.notificationTapLink == "inbox" {
            ApplePayPendingStore.append(ApplePayPendingExpense(
                rawAmount: "S/ 25,90", merchant: "Tambo", savedAt: Date.now.timeIntervalSince1970
            ))
        }
        return mode
    }
    #endif

    /// Quema las firmas del último `checkForPendingInboxDrafts` — llamado por el
    /// drain de `.showInboxAlert` en ContentView cuando el alert SÍ se presenta, y
    /// también cuando la Bandeja aparece (`RouterEntryGate.inboxSheetDidAppear`) o
    /// el chequeo corre con ella abierta: lo que el aviso contaría ya se vio.
    /// Si el aviso se tira y la Bandeja no llega a abrirse, las firmas no se queman
    /// y los borradores aún `pending` re-avisan en el próximo primer plano.
    func commitPendingInboxAlertSignatures() {
        guard !pendingInboxSignaturesToBurn.isEmpty else { return }
        var all = loadProcessedInboxSignatures()
        all.append(contentsOf: pendingInboxSignaturesToBurn)
        saveProcessedInboxSignatures(all)
        pendingInboxSignaturesToBurn = []
    }

    private func seedDefaultNotifications(context: ModelContext) {
        // Only seed for existing users who completed onboarding before notification feature
        // Hasta el 2026-09-12, el CAJÓN de la sesión: las notificaciones se siembran en el store de quien
        // está dentro. Con un solo dominio, ese store es `.standard`.
        guard UserDefaults.standard.bool(forKey: "hasCompletedOnboarding") else { return }
        // Card gd78 (medido en el iPhone 14 el 13-nov): con una entrada a una cuenta a medias el onboarding consta hecho
        // (`onAdoptStarted` lo marca antes de conducir), y sembrar aquí dejaba 7 avisos locales sin linaje: el traspaso
        // retomado se paraba en «no demuestra que los datos sean de la cuenta». Los avisos de la cuenta bajan con ella.
        guard !WelcomeAdoptInFlight.holdsNeutralMount() else { return }
        NotificationService.shared.seedDefaultNotificationsIfNeeded(context: context)
    }

    /// Drena `PendingImages/` (share extension) en una ventana ready y re-emite el intent de
    /// presentación. Llamado desde `bootstrap()` (post-`isInitialized`) y `handleBecameActive`.
    /// Gateado por `SharedImageRecoveryGate`: solo re-emite cuando el `submit(.presentSharedImage)`
    /// pasará el readiness gate (init + onboarding + no-lock); en caso contrario la imagen
    /// persiste en el App Group y se reintenta en la próxima ventana. `site` es solo para el
    /// breadcrumb de diagnóstico. Ver Bugs/qa_cold-launch-share-image-no-registro.
    private func checkForPendingSharedImage(site: String) {
        let pending = SharedContainerService.pendingImageURLs().first
        let willReEmit = SharedImageRecoveryGate.shouldReEmit(
            hasPendingImage: pending != nil,
            isInitialized: isInitialized,
            // Hasta el 2026-09-12, el CAJÓN de la sesión: es el mismo readiness gate que `RouterEntryGate`
            // evalúa, y los
            // dos tienen que responder por la misma persona o la imagen se re-emite contra un gate
            // que la va a diferir.
            hasCompletedOnboarding: UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding),
            isHeldForProGate: SharedImageProGateHold.isHolding
        )
        SharedImageBreadcrumb.checked(site: site, found: pending != nil, willReEmit: willReEmit)
        guard willReEmit, let firstImageURL = pending else { return }
        enqueueSharedImage(firstImageURL)
    }

    /// La app acaba de quedar lista para presentar sin pasar por un `.active`: el onboarding se completó con la app
    /// delante. Lo aplazado mientras tanto —intents del buffer y la foto compartida que la recuperación no re-emitía
    /// por el onboarding— sale ahora, no al volver de segundo plano. Lo llama `ContentView` al completarse.
    func resumeEntriesAfterOnboarding() {
        guard isInitialized else { return }
        // Mismo orden que `handleBecameActive`: la recuperación pasa la foto por la puerta Pro antes de que el drenaje
        // devuelva su intent aplazado; si la puerta la descarta, el intent aplazado cae por `fileExists`.
        checkForPendingSharedImage(site: "onboardingCompleted")
        checkForPendingSharedAudio()
        RouterEntryGate.shared.drainDeferredBuffer()
    }

    /// Un recibo soltado sobre Yala (iPad, fase 3 del carril adaptativo), ya guardado en `PendingImages/` por
    /// `ReceiptDropHandler`. Entra por el MISMO camino que la extensión de compartir: consentimiento de IA incluido, y si
    /// no llega a presentarse, la recuperación del arranque lo vuelve a intentar como a cualquier imagen compartida.
    func presentDroppedReceipt(_ url: URL) {
        enqueueSharedImage(url)
    }

    /// Lo soltado no se pudo abrir (PDF vacío o protegido, imagen dañada) o no se pudo guardar. Abre el registro por
    /// imagen en ese fallo, la misma pantalla que enseña Archivo desde dentro, por el mismo camino que un recibo legible:
    /// el router y el consentimiento de IA, porque desde el fallo «Otra foto» lleva a leer. La puerta Pro ya la
    /// pasó `ReceiptDropHandler` antes de leer lo soltado.
    func presentDroppedReceiptFailure(_ failure: ImageEntryFailure) {
        SceneRegistry.shared.routingNavigation?.pendingImageEntryFailure = failure
        RouterEntryGate.shared.submit(.navigate(.panel))
        if AIConsentRevision.hasCurrentProcessingConsent() {
            RouterEntryGate.shared.submit(.presentImageEntry)
        } else {
            RouterEntryGate.shared.submit(.requestAIConsent(.image))
        }
    }

    /// Routes a shared-image URL through the router. Panel navigation and
    /// sheet presentation are separate intents so the mainTab consumer can
    /// switch tabs before the panel consumer presents the sheet (consumer
    /// gate K prevents flicker). The URL also lands in SessionState because
    /// ImageSelectionView reads it directly from there. If AI data consent is
    /// not accepted, presentation is deferred until the user accepts via the
    /// `aiConsentAlert` (whose callback opens the same image sheet).
    private func enqueueSharedImage(_ url: URL) {
        // La misma puerta Pro que el resto de entradas (`executeAction(.imageEntry)`): hasta el 2026-10-04 compartir
        // una foto registraba sin ser Pro. La foto se descarta: si se quedara en `PendingImages/`, la recuperación del
        // arranque volvería a enseñar el aviso en cada vuelta a la app. Con varias compartidas a la vez se va la tanda
        // entera: el aviso sale una vez, no una por foto.
        //
        // Desde el 2026-10-25 (card fazw) la tanda no se descarta aquí: se retiene mientras «Función Pro» está abierta.
        // Si se compra, el Panel abre el registro por imagen con ella; si se cierra sin comprar, la descarta
        // (`SharedImageProGateHold`). Mientras se retiene, la recuperación no la re-emite.
        guard FeatureGateService.shared.canAccess(.imageInput) else {
            guard !SharedImageProGateHold.isHolding else {
                // La puerta ya está abierta (o en cola) por otra tanda: una segunda no saca otra hoja encima.
                if let held = SharedImageProGateHold.heldURL,
                   !SharedContainerService.pendingImageBatch(containing: held).contains(url) {
                    SharedContainerService.removePendingImageBatch(containing: url)
                }
                return
            }
            SharedImageProGateHold.hold(url)
            RouterEntryGate.shared.submit(.navigate(.panel))
            RouterEntryGate.shared.submit(.presentUpgradeSheet(.image))
            return
        }
        // En la ventana que está delante: es a la que el router sella los intents de abajo. El camino del
        // consentimiento abre la misma hoja después y la lee de ahí.
        SceneRegistry.shared.routingNavigation?.pendingSharedImageURL = url
        RouterEntryGate.shared.submit(.navigate(.panel))
        if AIConsentRevision.hasCurrentProcessingConsent() {
            RouterEntryGate.shared.submit(.presentSharedImage(url))
        } else {
            RouterEntryGate.shared.submit(.requestAIConsent(.image))
        }
    }

    /// Lo mismo que `checkForPendingSharedImage` con un audio compartido: lo que no llegó a abrirse vuelve en la siguiente
    /// ventana lista (YAL-941).
    private func checkForPendingSharedAudio() {
        let pending = SharedContainerService.pendingAudioURLs().first
        let willReEmit = SharedImageRecoveryGate.shouldReEmit(
            hasPendingImage: pending != nil,
            isInitialized: isInitialized,
            hasCompletedOnboarding: UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding),
            isHeldForProGate: SharedAudioProGateHold.isHolding
        )
        guard willReEmit, let pending else { return }
        enqueueSharedAudio(pending)
    }

    /// El camino de `enqueueSharedImage` con un audio: la misma puerta Pro y el mismo consentimiento que la voz, y la hoja
    /// de voz lo lee en vez de escuchar. La URL solo se deja en la ventana cuando la hoja la abre el consentimiento; si no,
    /// viaja en el intent, para que una hoja de voz ya abierta no se la quede.
    private func enqueueSharedAudio(_ url: URL) {
        guard FeatureGateService.shared.canAccess(.voiceInput) else {
            guard !SharedAudioProGateHold.isHolding else {
                if SharedAudioProGateHold.heldURL != url { AudioCompartidoLogic.borrar(url) }
                return
            }
            SharedAudioProGateHold.hold(url)
            RouterEntryGate.shared.submit(.navigate(.panel))
            RouterEntryGate.shared.submit(.presentUpgradeSheet(.voice))
            return
        }
        RouterEntryGate.shared.submit(.navigate(.panel))
        if AIConsentRevision.hasCurrentProcessingConsent() {
            RouterEntryGate.shared.submit(.presentSharedAudio(url))
        } else {
            SceneRegistry.shared.routingNavigation?.pendingSharedAudioURL = url
            RouterEntryGate.shared.submit(.requestAIConsent(.voice))
        }
    }

    // MARK: - Notification Management

    /// Verifies permissions and reschedules notifications if needed.
    /// Handles: reinstall, iOS update, and permission re-enabling.
    private func ensureNotificationsScheduled(context: ModelContext) async {
        let status = await NotificationService.shared.checkPermissionStatus()
        guard status == .authorized || status == .provisional else { return }

        // Check pending requests in the system
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()

        // Get active notifications from database
        let activeItems = fetchActiveNotifications(context: context)

        // If there are active items but fewer pending (reinstall/update case), reschedule
        // En «Solo grupos» sobre Yala completo (card p0iu) los recordatorios están en pausa: siempre faltarían, y
        // reprogramar barrería en cada primer plano los avisos de grupos que esperan su segundo de vida.
        // También si un ajuste de avisos llegó de otro aparato antes de que hubiera almacén (`reprogramarAvisosPorAjustes`).
        if ajustesDeAvisosPendientes || (!activeItems.isEmpty && pending.count < activeItems.count),
           !PersonalRemindersPause.isPaused() {
            ajustesDeAvisosPendientes = false
            await NotificationService.shared.rescheduleAllNotifications(items: activeItems)
        }

        // Check scheduled payment notifications (single call fetches data once)
        ScheduledPaymentNotificationService.shared.setContext(context)
        await ScheduledPaymentNotificationService.shared.checkAllPaymentNotifications()

        // El aviso antes de pagar la tarjeta, PROGRAMADO (card nmtk). Sustituye al canal «al abrir el día de pago»: deja
        // en el centro de iOS el aviso con lo facturado, y si el de hoy debía haber salido ya y nunca se programó, lo
        // manda una vez.
        CreditCardReminderScheduler.shared.setContext(context)
        await CreditCardReminderScheduler.shared.replan()

        // Re-plan de las summaries diarias AGENDADAS (canal híbrido D1): convergencia
        // idempotente en cada boot/foreground — también absorbe cambios remotos de CloudSync.
        await ScheduledPaymentNotificationService.shared.replanSummaries()

        // Cleanup old tracker entries
        ScheduledPaymentNotificationTracker.shared.cleanupOldEntries()

        // Check budget alert notifications
        BudgetAlertService.shared.setContext(context)
        await BudgetAlertService.shared.checkBudgetsAndNotify()
        BudgetAlertTracker.shared.cleanupOldEntries()

        // Recordatorio amable de liquidación pendiente (nudge al deudor).
        //
        // En un `Task` propio y NO con `await` en línea, al revés que sus vecinos: este chequeo
        // espera hasta 30 s a que el canal de Grupos dé evidencia (ver `awaitFreshVerdicts`), y
        // encadenarlo aquí retrasaría `lastNotificationCheckDate` esos mismos segundos — con lo que
        // el guard de 5 s del foreground dejaría de proteger nada. Su propio `isChecking` cubre el
        // solape entre dos foregrounds seguidos.
        GroupSettlementReminderService.shared.setContext(context)
        Task { @MainActor in
            await GroupSettlementReminderService.shared.checkPendingSettlementsAndNotify()
            SettlementReminderTracker.shared.cleanupOldEntries()
        }

        // Presupuesto de grupo: aviso al cruzar 50/75/90/100 % (G14).
        //
        // Con `await` en línea, como sus vecinos de presupuesto y NO como el nudge de liquidación de
        // arriba: este chequeo no espera evidencia del canal (avisa de una presencia, no de una
        // ausencia — ver la cabecera del servicio), así que no retrasa `lastNotificationCheckDate`.
        GroupBudgetAlertService.shared.setContext(context)
        await GroupBudgetAlertService.shared.checkGroupBudgetsAndNotify()

        lastNotificationCheckDate = Date.now
    }

    /// El tirón del Modo Nube que trae cambios (`.cloudSyncAppliedRemoteChanges`) reprograma los avisos que cambiaron
    /// (YAL-599). Observador propio y no dentro del fan-out del paso 14.7: aquel solo existe con el motor encendido al
    /// arrancar y su cuerpo lo fija `AccountEntryLandingTests`. El espejo de iCloud entra por `observeRemoteStoreChanges`.
    private func observeCloudChangesForReminders() {
        NotificationCenter.default.addObserver(
            forName: .cloudSyncAppliedRemoteChanges,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                AppBootstrapper.shared.reprogramarAvisosTrasCambioRemoto()
            }
        }
    }

    /// Tras aplicar cambios que llegaron de otro dispositivo (Modo Nube o espejo de iCloud), reprograma los avisos cuya
    /// hora, días, texto o encendido cambiaron (YAL-599). Barato si no cambió ninguno: compara una huella en memoria.
    func reprogramarAvisosTrasCambioRemoto() {
        guard let context = remoteChangeModelContext else { return }
        Task { @MainActor in
            // El contexto pudo soltarse en un cambio de almacén mientras la tarea esperaba turno.
            guard context === remoteChangeModelContext else { return }
            // Un saldo inicial de tarjeta repartido en dos teléfonos sin conexión se completa aquí, con la app abierta
            // (card YAL-741). Barato si no hay ninguno; si guarda, la vuelta siguiente no encuentra nada que hacer.
            SaldoInicialEnCuotasService.completarPendientes(context: context)
            await NotificationService.shared.reprogramarAvisosCambiadosDesdeLaNube(context: context)
        }
    }

    /// Un ajuste de avisos (el general, el silencio, un interruptor) llegó de otro teléfono o de la web y ya está en el App Group:
    /// lo programado se rehace con él, una sola vez si llegan varios. Al arrancar todavía no hay almacén: lo hace
    /// `ensureNotificationsScheduled`.
    func reprogramarAvisosPorAjustes() {
        NotificationCenter.default.post(name: .ajustesDeAvisosCambiaron, object: nil)
        ajustesDeAvisosPendientes = true
        guard remoteChangeModelContext != nil else { return }
        reprogramacionPorAjustes?.cancel()
        reprogramacionPorAjustes = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(400))
            } catch {
                return
            }
            guard let context = remoteChangeModelContext, !PersonalRemindersPause.isPaused() else { return }
            ajustesDeAvisosPendientes = false
            await NotificationService.shared.reprogramarPorAjustes24(items: fetchActiveNotifications(context: context), context: context)
        }
    }

    /// Fetches active NotificationItems from database
    private func fetchActiveNotifications(context: ModelContext) -> [NotificationItem] {
        let descriptor = FetchDescriptor<NotificationItem>(
            predicate: #Predicate { $0.isActive }
        )

        do {
            return try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("AppBootstrapper: Error fetching active notifications: \(error)")
            #endif
            return []
        }
    }
}

/// ¿El contexto con el que una tarea del arranque se puso a esperar sigue siendo el del almacén montado?
///
/// Tras un cambio de almacén en caliente (cerrar sesión o borrar la cuenta en la nube), el contexto viejo sigue vivo en
/// las tareas que lo capturaron, pero su contenedor ya se soltó: cualquier `fetch` sobre él aborta en SwiftData (Sentry
/// YALA-IOS-18). Se compara por identidad con el `mainContext` del contenedor montado, sin guardar una referencia al
/// contenedor (retenerlo impediría el cambio). Sin almacén montado (la ventana del cambio), tampoco vale.
@MainActor
enum BootStoreLiveness {
    static func isMounted(_ context: ModelContext, mountedContainer: ModelContainer?) -> Bool {
        guard let mountedContainer else { return false }
        return mountedContainer.mainContext === context
    }

    static func isMounted(_ context: ModelContext) -> Bool {
        isMounted(context, mountedContainer: PersonalContainerHost.shared.container)
    }
}

#if DEBUG
/// Decisión pura del spike S2 (`-spike-s2-purge-history`): solo purga si se pidió por argumento Y el
/// interruptor de la purga de History (`CloudSyncFlags.historyPurgeEnabled`) está encendido.
enum SpikeS2PurgeGate: Equatable {
    case notRequested
    case skippedPurgeDisabled
    case purge

    static let launchArgument = "-spike-s2-purge-history"

    static func decide(arguments: [String], historyPurgeEnabled: Bool) -> SpikeS2PurgeGate {
        guard arguments.contains(launchArgument) else { return .notRequested }
        return historyPurgeEnabled ? .purge : .skippedPurgeDisabled
    }
}
#endif

/// YAL-119: el limpiado de «me expulsaron» corre solo si alguna fila mía de la zona está expulsada y NINGUNA está activa.
/// Con una fila activa manda esa —la persona volvió al grupo— y no se borra nada, sea la canónica o la gemela.
nonisolated enum RemovedSelfCleanupDecision {
    static func cleansUp(myRows: [SplitMember]) -> Bool {
        myRows.contains { $0.memberStatus == .removed } && !myRows.contains { $0.isActive }
    }
}
