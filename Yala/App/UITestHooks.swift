//
//  UITestHooks.swift
//  Yala
//
//  Hooks de UI testing controlados por launch arguments (`-uitest*`).
//  En release `isActive` es siempre false y todo es no-op — no afecta producción.
//  El seeding y la activación Pro (APIs `#if DEBUG`) se aplican desde
//  AppBootstrapper dentro de bloques `#if DEBUG`; aquí solo viven los flags
//  (lectura de ProcessInfo) y la señal observable de readiness para los XCUITests.
//

import Foundation
import Observation
import SwiftData
import UIKit

@MainActor
@Observable
final class UITestHooks {
    static let shared = UITestHooks()
    private init() {
        guard Self.isActive else { return }
        let center = NotificationCenter.default
        lifecycleObservers.append(center.addObserver(
            forName: UIScene.willConnectNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { UITestHooks.shared.noteLifecycle(.sceneConnected) }
        })
        lifecycleObservers.append(center.addObserver(
            forName: UIScene.didDisconnectNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { UITestHooks.shared.noteLifecycle(.sceneDisconnected) }
        })
        guard Self.rebuildsFormOnReturn else { return }
        lifecycleObservers.append(center.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                UITestHooks.shared.formRebuildToken += 1
                UITestHooks.shared.traceLifecycle("rehecho forzado")
            }
        })
    }

    // MARK: - Flags (false en release)

    /// True solo cuando la app se lanza con `-uitest` (y solo en builds DEBUG).
    nonisolated static var isActive: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-uitest")
        #else
        return false
        #endif
    }

    /// `-uitest-reset`: wipe de datos locales al arranque (estado limpio / vacío).
    nonisolated static var shouldReset: Bool { hasArg("-uitest-reset") }

    /// `-uitest-pro`: fuerza Pro (devForceProTier) al arranque.
    nonisolated static var forcePro: Bool { hasArg("-uitest-pro") }

    /// `-uitest-show-guides`: las guías de primera visita (`ContextualGuideBanner`) se pintan también bajo `-uitest`, donde
    /// por defecto se callan para no tapar lo que cada test busca. Solo para el test que mira la propia guía.
    nonisolated static var showsContextualGuides: Bool { hasArg("-uitest-show-guides") }

    // MARK: Yala Pro (auditoría UX 2.2 · lote decidido 06)

    enum FakePrices: Equatable { case eligible, trialUsed }

    /// `-uitest-fake-prices [trial-used]`: las hojas de compra pintan los planes de `Configuration.storekit` sin
    /// StoreKit (en `xcodebuild test` y en `simctl launch` la tienda de pruebas no devuelve precios). Con `trial-used`,
    /// la cuenta ya no tiene derecho a la prueba.
    nonisolated static var fakePrices: FakePrices? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard isActive, args.contains("-uitest-fake-prices") else { return nil }
        return parseValue(after: "-uitest-fake-prices", from: args) == "trial-used" ? .trialUsed : .eligible
        #else
        return nil
        #endif
    }

    /// `-uitest-pro-history <returning|refunded>`: finge el historial de Pro de la cuenta (lote P15, «Volver a Pro»).
    /// Sin él manda `Transaction.all`.
    nonisolated static var proHistory: ProPlanStatusLogic.ProHistory? {
        #if DEBUG
        guard isActive else { return nil }
        switch parseValue(after: "-uitest-pro-history", from: ProcessInfo.processInfo.arguments) {
        case "returning": return .returning
        case "refunded": return .refunded
        case "never": return .never
        default: return nil
        }
        #else
        return nil
        #endif
    }

    /// `-uitest-fake-purchase`: comprar «sale bien» sin StoreKit y enciende Pro en este proceso (L17-9).
    nonisolated static var fakePurchase: Bool { hasArg("-uitest-fake-purchase") }

    /// `-uitest-pro-trial-days <n>` (con `-uitest-pro`): Pro en prueba, con `n` días por delante (L17-7, L17-1).
    nonisolated static var proTrialDays: Int? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-pro-trial-days", from: ProcessInfo.processInfo.arguments).flatMap { Int($0) }
        #else
        return nil
        #endif
    }

    /// `-uitest-pro-plan <yearly|monthly|yearly-off>` (con `-uitest-pro`): Pro pagado que se renueva en 30 días;
    /// `yearly-off`, con la renovación apagada (L17-8, L17-1).
    nonisolated static var proPlan: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-pro-plan", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-pro-ended-paid`: la hoja de fin de Pro habla de una suscripción pagada y no de la prueba (L17-6).
    nonisolated static var proEndedPaid: Bool { hasArg("-uitest-pro-ended-paid") }

    /// `-uitest-show-setup-deck`: el mazo de Primeros pasos (Y23-05) se pinta también bajo `-uitest`, donde por defecto
    /// se calla para no tapar lo que cada test busca. Solo para los tests del propio mazo.
    nonisolated static var showsSetupDeck: Bool { hasArg("-uitest-show-setup-deck") }

    /// `-uitest-setup-deck-at <n>`: con `-uitest-show-setup-deck`, el mazo arranca en el paso `n` (1…7, y 8 = completo):
    /// los anteriores quedan omitidos. Para probar los pasos 6 y 7 y el final (Y23-14, Y23-16, Y23-18) sin recorrer
    /// los cinco primeros.
    nonisolated static var setupDeckPosition: Int? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-setup-deck-at", from: ProcessInfo.processInfo.arguments).flatMap { Int($0) }
        #else
        return nil
        #endif
    }

    /// `-uitest-later-charts-guide`: la guía de «días después» (Y23-15) puede salir bajo `-uitest`. Solo su XCUITest.
    nonisolated static var showsLaterChartsGuide: Bool { hasArg("-uitest-later-charts-guide") }

    /// `-uitest-fresh-install`: con `-uitest-reset`, la instalación arranca como una nueva de 2.3 (pestañas Panel ·
    /// Grupos · Registros, llegada tranquila). Sin él, el reset deja la barra de antes (`TabBarDefaultsMigration`).
    nonisolated static var freshInstall: Bool { hasArg("-uitest-fresh-install") }

    /// `-uitest-skip-onboarding`: marca onboarding/chooser completados.
    nonisolated static var skipOnboarding: Bool { hasArg("-uitest-skip-onboarding") }

    /// `-uitest-notifications-denied`: «Probar» del editor de avisos lee el permiso como NEGADO (UX 2.2 · L11-12). En el
    /// simulador el permiso nunca está negado, y el aviso del sistema no es determinista: sin esto el camino que explica
    /// y ofrece Ajustes no se puede recorrer en XCUITest.
    nonisolated static var notificationsDenied: Bool { hasArg("-uitest-notifications-denied") }

    /// `-uitest-seed-future-movement`: añade un gasto fechado MAÑANA en la cuenta principal (`DevSeedFutureMovement`),
    /// para ver el saldo de hoy con un movimiento futuro. Aditivo al perfil de `-uitest-seed`.
    nonisolated static var seedFutureMovement: Bool { hasArg("-uitest-seed-future-movement") }

    /// `-uitest-seed-flujo-aislados`: añade dos compras grandes en «Fitness y actividad física», hace 3 meses y el mes
    /// pasado (`DevSeedFlujoAislados`): el ejemplo de los aislados en una línea por promedio del flujo de caja (encargo
    /// del 19-nov-2026). Aditivo al perfil de `-uitest-seed`.
    nonisolated static var seedFlujoAislados: Bool { hasArg("-uitest-seed-flujo-aislados") }

    /// `-uitest-seed-today-record`: añade un gasto «Bus» hace un minuto sin salir de hoy en la cuenta principal
    /// (`DevSeedTodayRecord`), el registro más reciente del corpus, para que el Panel enseñe un registro conocido en «Este
    /// mes» también el día 1 (card 30pv). Aditivo al perfil de `-uitest-seed`.
    nonisolated static var seedTodayRecord: Bool { hasArg("-uitest-seed-today-record") }

    /// `-uitest-seed-records-search`: añade un «Almuerzo de trabajo» de 45,90 de hoy en la cuenta principal
    /// (`DevSeedRecordsSearch`), para buscarlo por importe en Registros (decisión 14 de 2.3). Aditivo a `-uitest-seed`.
    nonisolated static var seedRecordsSearch: Bool { hasArg("-uitest-seed-records-search") }

    /// `-uitest-seed-budget-states`: añade cuatro presupuestos de 1.000 con lo gastado exacto —al día, en el límite (90 %,
    /// con el cupo de hoy superado), justo al límite (100 %) y pasado (118 %)— (`DevSeedBudgetStates`). Aditivo al perfil
    /// de `-uitest-seed`.
    nonisolated static var seedBudgetStates: Bool { hasArg("-uitest-seed-budget-states") }

    /// `-uitest-seed-budget-refund`: añade un presupuesto de 1.000 con 376 gastados y 85 devueltos, que lleva 291
    /// (`DevSeedBudgetRefund`). Aditivo al perfil de `-uitest-seed`.
    nonisolated static var seedBudgetRefund: Bool { hasArg("-uitest-seed-budget-refund") }

    /// `-uitest-seed-budget-over-history`: añade un presupuesto pasado este mes y en 3 de los 4 meses anteriores, para que
    /// la hoja de Salud financiera proponga «Ajusta el límite a lo real» (`DevSeedBudgetOverLimitHistory`). Aditivo al
    /// perfil de `-uitest-seed`.
    nonisolated static var seedBudgetOverLimitHistory: Bool { hasArg("-uitest-seed-budget-over-history") }

    /// `-uitest-seed-uncategorized-expense`: añade un gasto de 40 SIN categoría en la cuenta principal
    /// (`DevSeedUncategorizedExpense`), para ver el trozo «Sin categoría» de la tarta. Aditivo al perfil de `-uitest-seed`.
    nonisolated static var seedUncategorizedExpense: Bool { hasArg("-uitest-seed-uncategorized-expense") }

    /// `-uitest-seed-registro-unificado`: añade un borrador pendiente en la tarjeta «Visa QA», en «Restaurantes» y con la
    /// etiqueta «Trabajo» (`DevSeedRecordForms`), para ver los selectores de la aprobación como los de Nuevo registro.
    /// Aditivo al perfil de `-uitest-seed`.
    nonisolated static var seedRecordForms: Bool { hasArg("-uitest-seed-registro-unificado") }

    /// `-uitest-last-seen-version <valor>`: qué `lastSeenAppVersion` deja el arranque uitest. Sin el flag, la versión
    /// actual (las Novedades no tapan el primer tap de ningún XCUITest). Con una versión (`2.0.4`), esa: el
    /// dispositivo «viene de actualizar». `none` borra la key; `keep` no la toca, para medir lo que dejó el
    /// arranque anterior. Lo usa `WhatsNewLaunchUITests`.
    nonisolated static var lastSeenAppVersionOverride: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-last-seen-version", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-onboarding`: presenta el OnboardingView directo (salta Welcome Hero/Chooser),
    /// SIN marcar onboarding completado. Para testear el flujo de onboarding aislado.
    nonisolated static var startAtOnboarding: Bool { hasArg("-uitest-onboarding") }

    /// `-uitest-group-invite`: arranca en modo solo-grupos (el eje 1 apagado — no hay sesión privada
    /// en este dispositivo), con onboarding saltado y el tab Grupos seleccionado. Para testear el
    /// Perfil reducido.
    nonisolated static var forceGroupInvite: Bool { hasArg("-uitest-group-invite") }
    /// Siembra la marca de los grupos que conservó el aviso tardío (`LateNoticeKeptGroupsMark`), atada a «sin sesión».
    /// Con `-uitest-seed solo-grupos` y el Welcome visible monta el estado del ticket
    /// `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start` sin pasar por iCloud, que el simulador no tiene.
    nonisolated static var lateNoticeKeptGroups: Bool { hasArg("-uitest-late-notice-kept-groups") }
    /// `-uitest-welcome-after-adopt-exit`: arranca en el estado que deja cualquier salida de un adopt (error,
    /// `.adoptExit`, `.lineageExit` o «Cancelar la activación»): el onboarding dado por completo —el `true` temprano de
    /// `onAdoptStarted`, efímero aquí— y el Welcome reabierto en `.chooser`, con el mismo trío que su `onBack`. Existe
    /// para el XCUITest de `fresh-start-alert-cancel-after-an-adopt-exit-lands-in-the-app`: en el simulador no hay SIWA
    /// y el adopt real no se puede conducir. **Finge la ENTRADA, no la decisión**: el alert de «empiezo de cero», sus
    /// botones y el testigo `freshStartAlertPresentedOverWelcome` son los de producción. Solo DEBUG.
    nonisolated static var welcomeAfterAdoptExit: Bool { hasArg("-uitest-welcome-after-adopt-exit") }

    /// `-uitest-cloud-chooser`: destapa las cards de sign-in cloud (Apple/Google) del
    /// 2º nivel del Welcome bajo uitest — opt-in EXPLÍCITO del XCUITest del chooser
    /// (sesión 2 Google). Sin él, uitest conserva el bypass a restore (byte-idéntico).
    /// Solo NAVEGACIÓN determinista: el test jamás tapea el botón de sign-in real.
    /// La card de la nube de «Es mi primera vez» pide además `-uitest-fake-attest-support`: ver abajo.
    nonisolated static var forceCloudChooser: Bool { hasArg("-uitest-cloud-chooser") }

    /// `-uitest-fake-attest-support`: finge que este teléfono puede conseguir token de App Attest, **solo en la entrada
    /// de las puertas que ofrecen la nube**: `WelcomeNewOptionsGate` (la card de «Es mi primera vez» y las salidas al alta
    /// de la pantalla de entrar) y, desde el 2026-09-16, la card de migración de Ajustes
    /// (`StorageSettingsView.offersCloudMigrationEntry`). El simulador no tiene App Attest, así que sin
    /// este arg no sale ninguna de las dos: ni la del Welcome aunque se pida `-uitest-cloud-chooser`, ni la de Ajustes.
    /// No toca `AppAttestClient`: el cliente sigue sin poder conseguir token.
    ///
    /// Los dos args son ortogonales a propósito. `-uitest-cloud-chooser` sin este es el caso que prueba la CONDICIÓN: la
    /// card desaparece porque el host no tiene App Attest, y un mutante que quite el término lo pone en rojo. Un seam que
    /// fingiera las dos cosas a la vez dejaría ciegos a todos sus tests (`.claude/rules/testing.md`). Solo DEBUG.
    nonisolated static var fakeAttestSupport: Bool { hasArg("-uitest-fake-attest-support") }

    /// `-uitest-pending-icloud-wipe`: finge que la persona pidió borrar su iCloud y el borrado no ha terminado, **solo en
    /// la tarjeta de «¿Dónde viven tus datos?»** (`StorageSettingsView.hasPendingICloudWipe`; ticket
    /// `late-wipe-arm-is-dropped-silently-when-the-device-moves-to-the-cloud`). Finge la ENTRADA, no la decisión: el
    /// diálogo y lo que hace cada botón son los de producción. No escribe el arm de verdad porque el arranque del XCUITest
    /// lo reanudaría (`ContentView.runLateICloudMirrorCheck`) y borraría la semilla. Solo DEBUG.
    nonisolated static var fakePendingICloudWipe: Bool { hasArg("-uitest-pending-icloud-wipe") }
    /// El mismo borrado pendiente, pero A MEDIAS (la zona de iCloud ya se borró): la hoja de «Dónde viven tus datos» dice
    /// la verdad de ese estado (revisión 2.3, decisión 57). Finge solo la ENTRADA, como el de arriba.
    nonisolated static var fakePendingICloudWipeHalfway: Bool { hasArg("-uitest-pending-icloud-wipe-halfway") }

    /// Valor de `-uitest-fake-beacon <apple|google|…>`: finge que el faro de iCloud-KV dice que este Apple ID
    /// YA tiene una cuenta en la nube creada con ese método (el `#if DEBUG` vive en las lecturas de
    /// `CloudBeacon`). Existe para el XCUITest de «Crear otra cuenta» (ticket
    /// `beacon-routes-only-never-blocks`): sin él, el encaminamiento por faro solo se veía en un teléfono
    /// con una cuenta real detrás.
    ///
    /// **Finge la ENTRADA, no la decisión**: `WelcomeAccountChoiceLogic.routeNewBranch` sigue decidiendo
    /// entero con el faro fingido y la disponibilidad REAL de la entrada nube, que bajo `-uitest` exige
    /// además `-uitest-cloud-chooser`. Y **no persiste**: no escribe en el iCloud-KV del simulador. Un valor
    /// que no sea un método conocido se pasa tal cual, que es justo el caso del faro con método
    /// desconocido. Solo DEBUG.
    nonisolated static var fakeBeaconProvider: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-fake-beacon", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-fake-icloud`: fuerza `iCloudSyncService.isAccountAvailable = true` en el
    /// simulador (que NO tiene cuenta iCloud). Desbloquea los flujos cuyo único obstáculo
    /// es el guard de disponibilidad de cuenta —prompts de restore de iCloud, por ejemplo—
    /// que de otro modo bloquean ANTES de poder ejercitarlos en sim.
    /// NO habilita CloudKit real: crear grupo/CKShare/sync bidireccional siguen sin
    /// funcionar en sim (el store uitest es local, `cloudKitDatabase: .none`). El
    /// AppBootstrapper también marca el primer import como asentado para que los gates
    /// de boot no esperen un import de CloudKit que en sim nunca llega. Solo DEBUG.
    nonisolated static var fakeICloudAvailable: Bool { hasArg("-uitest-fake-icloud") }

    /// `-uitest-fake-icloud-drive-off`: la sesión de iCloud abierta con iCloud Drive APAGADO (card 6a12). El token de
    /// Drive se fuerza a `false` y CloudKit «contesta» `.available`, que es lo que ve un iPhone así. Como
    /// `-uitest-fake-icloud`, marca el primer import asentado y no habilita CloudKit real. Solo DEBUG.
    nonisolated static var fakeICloudDriveOff: Bool { hasArg("-uitest-fake-icloud-drive-off") }

    /// `-uitest-fake-backend-session`: fuerza el input `hasSession` de «Eliminar mi cuenta» (desde el paso 9 vive en «Tu cuenta de Yala»)
    /// (ProfileView) a `true`, para QA/XCUITest del diálogo de D5 (aviso de deudas + «Ver mis grupos»)
    /// SIN un sign-in backend real —SIWA/Google no corren en sim—. NO crea una sesión Supabase real
    /// (`CloudAuthService.hasSession` global NO se toca): solo hace visible la fila + el diálogo; tocar
    /// «Continuar → Eliminar» no completa (no hay backend). Combinar con `-uitest-seed grupos` para que
    /// el usuario tenga saldos pendientes → aparece el aviso. Solo DEBUG (inerte en release vía `hasArg`).
    ///
    /// NO CONFUNDIR con `-uitest-fake-cloud-session` (abajo), su vecino tipográfico: aquel fuerza el
    /// predicado GLOBAL de sesión y este solo el input de DOS filas de Perfil. Fusionarlos rompería
    /// `YalaAccountUITests` y `DeleteAccountDialogUITests`, que dependen de que con este arg el path de
    /// cierre siga siendo el privado (`.privateSignOut`) y no el del «equipo» con grupos.
    nonisolated static var fakeBackendSession: Bool { hasArg("-uitest-fake-backend-session") }

    /// `-uitest-fake-account-deletion`: «Eliminar mi cuenta» completa su parte de SERVIDOR sin red —`groups_forget_user` y
    /// `POST /account/delete` contestan bien sin salir del teléfono, y no se revoca nada— para que un XCUITest recorra el
    /// cierre LOCAL de verdad hasta su destino (encargo S27i: «Eliminar cuenta → Welcome»). Va con
    /// `-uitest-fake-cloud-session`, que da la sesión que el borrado exige. Solo DEBUG (inerte en release vía `hasArg`).
    nonisolated static var fakeAccountDeletion: Bool { hasArg("-uitest-fake-account-deletion") }

    /// `-uitest-account-deletion-pending-close`: siembra al arrancar la marca durable de una «Eliminar cuenta» de la celda D
    /// cuyo servidor ya se borró y cuyo cierre local no llegó (la app se cerró a medias; ticket
    /// `account-deletion-private-close-has-no-durable-intent`). Es el estado exacto del relanzamiento: un XCUITest no puede
    /// matar la app entre el `200` y el arm. `-uitest-reset` la retira antes, así que no sobrevive a la corrida siguiente.
    nonisolated static var accountDeletionPendingClose: Bool { hasArg("-uitest-account-deletion-pending-close") }

    /// `-uitest-fake-cloud-session`: fuerza el predicado GLOBAL `CloudAuthService.hasSession` a `true`
    /// (el `#if DEBUG` vive en `CloudAuthService.swift`). Existe porque con `groupsBackendEnabled` ON
    /// —lo que ocurre en TODO XCUITest bajo `Yala Dev`, donde el default-ausente de remote-config es ON—
    /// Grupos exige sesión POR DISEÑO: sin ella el tab pinta el empty state de re-entrada
    /// (`GroupsEmptyStateLogic.decide` → `.signInToView`) y «Nuevo grupo» rutea al sign-in
    /// (`GroupCreateRoutingLogic.route` → `.needsSignIn`), así que los XCUI escritos para el canal
    /// CloudKit no llegan ni al empty state estándar ni al formulario.
    ///
    /// NO crea una sesión Supabase real, y eso es deliberado: `currentUserID`, `sessionExpiry`,
    /// `canRenewSession` y `accessToken()` quedan intactos (`nil`/`false`). Es justo lo que mantiene el
    /// tráfico HTTP en CERO —cada cliente del canal tiene un SEGUNDO guard sobre el JWT y lanza antes de
    /// tocar `URLSession`— y lo que deja byte-idéntica la resolución de identidad por `sub`. Fabricar un
    /// JWT mandaría credenciales basura a un backend real. Solo DEBUG (inerte en release vía `hasArg`).
    nonisolated static var fakeCloudSession: Bool { hasArg("-uitest-fake-cloud-session") }

    /// `-uitest-fake-cloud-session-after <segundos>` (card nve0): la sesión fingida de arriba, pero que APARECE con la
    /// pestaña Grupos delante, como al cerrarse la hoja de cuenta tras un inicio de sesión. El reloj lo arma
    /// `CloudAuthService.armUITestDelayedFakeSession()` cuando la pestaña pinta «Crea tu cuenta», o al aparecer Ajustes (card
    /// n533; lo que llegue antes, una sola vez); al vencer, `hasSession`
    /// pasa a `true` y la sesión cambia como en un inicio de sesión real (`sessionEpoch`). Mismo alcance que su vecino: no
    /// toca `currentUserID` ni el token, así que tampoco hay tráfico. Un valor que no es un número se ignora. Solo DEBUG.
    /// `-uitest-slow-bootstrap <segundos>` (card apsn): el arranque tarda N segundos más en asentar, como en un iPhone
    /// recién instalado que atesta y baja tasas de verdad (en el simulador, sin App Attest, acaba en ~1 s y la espera no se
    /// ve). Con él se mide qué pinta la app mientras el bloqueo `bootstrapPending` retiene la cadena de Grupos. No escribe
    /// nada. Solo DEBUG.
    nonisolated static var slowBootstrapSeconds: Double? {
        #if DEBUG
        guard isActive,
              let raw = parseValue(after: "-uitest-slow-bootstrap", from: ProcessInfo.processInfo.arguments)
        else { return nil }
        return Double(raw)
        #else
        return nil
        #endif
    }

    nonisolated static var fakeCloudSessionDelaySeconds: Double? {
        #if DEBUG
        guard isActive,
              let raw = parseValue(after: "-uitest-fake-cloud-session-after", from: ProcessInfo.processInfo.arguments)
        else { return nil }
        return Double(raw)
        #else
        return nil
        #endif
    }

    /// `-uitest-sign-out-keeps-session`: `CloudAuthService.signOut()` devuelve «la sesión sigue guardada», como si el
    /// llavero no la hubiera borrado o un refresco del token en vuelo la hubiera repuesto (ticket
    /// `detach-does-not-verify-the-cloud-session-actually-closed`). En el simulador no hay forma de provocar ninguna de las
    /// dos, y sin el seam el aviso del desasociar parado no se ve. Solo cambia lo que el cierre DEVUELVE: todo lo que hace
    /// antes corre igual. Solo DEBUG.
    nonisolated static var signOutKeepsSession: Bool { hasArg("-uitest-sign-out-keeps-session") }

    /// Valor de `-uitest-fake-migration-identity <personalData|proceed|otherDeviceMigrating>`: finge la RESPUESTA de la puerta de identidad de
    /// «Migrar a la nube» (`CloudMigrationController.checkMigrationIdentity`), para el XCUITest de la hoja del bloqueo
    /// (ticket `settings-migrate-to-cloud-adopts-silently-instead-of-migrating`). El simulador no puede preguntar a
    /// `/account/exists` con una sesión real, así que sin esto la hoja no se ve.
    ///
    /// **Cubre la presentación, no la decisión**: con el seam, cualquier cuenta «tiene datos». Qué cuenta bloquea y cuál no
    /// lo fijan los unit de `StorageMigrationIdentityGateLogic` y de la tabla [I]. Se combina con
    /// `-uitest-fake-cloud-session`, que es lo que hace que la comprobación se adelante al toque. No persiste nada. Un valor
    /// desconocido se ignora. Solo DEBUG.
    nonisolated static var fakeMigrationIdentityCheck: StorageMigrationIdentityGateLogic.Check? {
        #if DEBUG
        guard isActive else { return nil }
        switch parseValue(after: "-uitest-fake-migration-identity", from: ProcessInfo.processInfo.arguments) {
        case "personalData": return .blocked(.accountHasPersonalData)
        case "proceed":      return .proceed
        // Otro dispositivo de esta persona está llevando sus datos a la cuenta (ticket
        // `settings-migrate-blocks-a-second-device-before-its-marker`). Finge la respuesta, no la decisión.
        case "otherDeviceMigrating": return .blocked(.migrationInProgressOnAnotherDevice)
        default:             return nil
        }
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-fake-account-exists <new|complete|groupsOnly|offline>` (card er5c, ticket
    /// `no-test-seam-for-account-exists-blocks-xcuitest-of-identity`): finge el INICIO DE SESIÓN del Welcome y la
    /// RESPUESTA de `GET /account/exists`, para recorrer las celdas del bloque [I] sin SIWA ni red.
    ///
    /// - `CloudAuthService.signIn` no presenta Apple ni Google: deja una sesión fingida (`hasSession` y un
    ///   `currentUserID` fijo) que `signOut()` retira. `accessToken()` sigue en `nil`, así que ningún cliente del canal
    ///   manda nada (el mismo principio que `-uitest-fake-cloud-session`).
    /// - `CloudAccountClient.exists` contesta el valor elegido ANTES de tocar la red: `new` = no existe, `complete` /
    ///   `groupsOnly` = existe de ese tipo, `offline` = fallo de red. Nunca un camino de producción: el getter es `nil`
    ///   fuera de DEBUG y sin `-uitest`.
    ///
    /// **Finge la entrada, no la decisión**: qué pantalla sale lo decide la tabla [I] de siempre. Un valor desconocido
    /// se ignora.
    nonisolated static var fakeAccountExists: FakeAccountExists? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-fake-account-exists", from: ProcessInfo.processInfo.arguments)
            .flatMap(FakeAccountExists.init(rawValue:))
        #else
        return nil
        #endif
    }

    nonisolated enum FakeAccountExists: String {
        case new, complete, groupsOnly, offline

        /// El `userID` de la sesión fingida: no es un uuid de Supabase a propósito, para que no case con nada real.
        static let userID = "uitest-fake-account"

        @MainActor var outcome: ExistsOutcome {
            switch self {
            case .new:        .exists(false, kind: nil)
            case .complete:   .exists(true, kind: .complete)
            case .groupsOnly: .exists(true, kind: .groupsOnly)
            case .offline:    .transient(detail: "uitest: offline")
            }
        }
    }

    /// Valor de `-uitest-private-gate-device-reading <present|unreadable>`: la puerta de «Es mi primera vez → privado»
    /// mide en vez de salir de largo, con iCloud «sin cuenta» y la LECTURA del teléfono fingida (ticket
    /// `private-gate-device-notice-has-no-forward-exit`). En el simulador esa pantalla es inalcanzable por construcción
    /// —bajo XCUITest la puerta no mide y el mount nunca es neutro—, así que sin esto no hay XCUITest ni capturas.
    /// **Finge la entrada, no la decisión**: lo que se pinta lo decide `WelcomePrivateICloudGateLogic.decide`. No toca la
    /// red ni persiste nada. Un valor desconocido se ignora. Solo DEBUG.
    /// `-uitest-private-gate-probe-stalled`: la revisión de iCloud de la puerta privada contesta «se quedó sin avanzar»
    /// (`ICloudZoneScanEnd.stalledReason`) sin tocar CloudKit, para el XCUITest y las capturas del texto que no culpa a la
    /// conexión (card blqa). **Finge la entrada, no la decisión**: lo que se pinta lo decide la tabla de producción. Solo
    /// DEBUG.
    nonisolated static var privateGateProbeStalled: Bool {
        #if DEBUG
        return isActive && ProcessInfo.processInfo.arguments.contains("-uitest-private-gate-probe-stalled")
        #else
        return false
        #endif
    }

    /// `-uitest-private-gate-icloud-has-data`: la revisión de iCloud de la puerta privada contesta que hay datos (214
    /// registros, 3 cuentas, 2 presupuestos) sin tocar CloudKit. Bienvenida 2.3 (Y23-03): con la vitrina, «Traer mis datos»
    /// solo se alcanza por «Entrar con mi iCloud» con datos, y sin esto no hay XCUITest de ese camino. **Finge la entrada,
    /// no la decisión**: lo que se pinta lo decide `WelcomePrivateICloudGateLogic.decide`. Solo DEBUG.
    nonisolated static var privateGateICloudHasData: Bool {
        #if DEBUG
        return isActive && ProcessInfo.processInfo.arguments.contains("-uitest-private-gate-icloud-has-data")
        #else
        return false
        #endif
    }

    /// `-uitest-unified-access-phase <create|confirm>`: el acceso único de la vitrina (bienvenida 2.3, Y23-02) aterriza en
    /// «Vamos a crear tu cuenta» o en «¿Cargamos tus datos y entramos?» sin firmar ni preguntar al servidor, que el
    /// simulador no puede. **Solo pinta la pantalla**: sus botones no tienen sesión detrás (el XCUITest prueba el
    /// contenido; el recorrido con sesión es QA de iPhone). Solo DEBUG.
    ///
    /// Tres valores más llevan la entrada a su FINAL por los callbacks de producción (ticket
    /// `welcome-returns-after-the-account-is-ready`): `reentry-ready` (llama a `onAdoptStarted`, que marca el onboarding
    /// con el cover abierto, y pinta «¡Tu cuenta está lista!»), `born-ready` («Creamos tu cuenta», que sigue a la
    /// conversación) y `groups-only` (la cuenta que el servidor clasifica como solo grupos: `onEnterGroupsOnly`). Lo que
    /// pasa al tocar su botón es lo de producción; lo fija `WelcomeTrasCuentaListaUITests`.
    nonisolated static var unifiedAccessPhase: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-unified-access-phase", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-invite-opening`: al presentar la bienvenida se enciende «Abriendo tu invitación…» como si acabara de llegar
    /// un enlace (card z81w), sin enlace ni red. Lo apagan el techo o la cadena del invitado, como en producción. Solo DEBUG.
    nonisolated static var inviteOpening: Bool {
        #if DEBUG
        return isActive && ProcessInfo.processInfo.arguments.contains("-uitest-invite-opening")
        #else
        return false
        #endif
    }

    nonisolated static var privateGateDeviceReading: WelcomePrivateICloudGateLogic.DeviceDataReading? {
        #if DEBUG
        guard isActive else { return nil }
        switch parseValue(after: "-uitest-private-gate-device-reading", from: ProcessInfo.processInfo.arguments) {
        case "present":    return .present
        case "unreadable": return .unreadable
        default:           return nil
        }
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-pending-migration-block <personalData|personalDataApple>`: el controller nace con un aviso de
    /// «Migrar a la nube» ya publicado, con «Usar otra cuenta» (y, con `…Apple`, la cuenta rechazada de Apple). Existe para
    /// el XCUITest de la cadena hoja → elección de Apple/Google, que con una sesión fingida no se puede recorrer: la
    /// sesión viva quita ese botón a propósito. Finge la SALIDA del controller, no su decisión. No persiste nada. Solo
    /// DEBUG.
    nonisolated static var pendingMigrationBlock: (reason: StorageMigrationIdentityGateLogic.Block,
                                                   rejectedProvider: CloudSignInProvider?, staleAssociation: Bool)? {
        #if DEBUG
        guard isActive else { return nil }
        switch parseValue(after: "-uitest-pending-migration-block", from: ProcessInfo.processInfo.arguments) {
        case "personalData":      return (.accountHasPersonalData, nil, false)
        case "personalDataApple": return (.accountHasPersonalData, .apple, false)
        // Card 9mc6: «Ya usas otra cuenta para tus grupos», con la asociación de otra instalación (`Stale`) o de esta.
        case "otherGroups":       return (.anotherGroupsAccountAssociated, .google, false)
        case "otherGroupsStale":  return (.anotherGroupsAccountAssociated, .google, true)
        default:                  return nil
        }
        #else
        return nil
        #endif
    }

    /// `-uitest-born-cloud-storage`: `CloudMigrationController` LEE el modo persistido como `.cloud` y «la cuenta nació en la
    /// nube aquí» como cierto, al derivar la pantalla de Almacenamiento y la elegibilidad de «Volver a iCloud» (ticket
    /// `reverse-to-icloud-merges-prior-icloud-data-without-asking`). Sin esto la tarjeta de la vuelta es inalcanzable en el
    /// simulador: crear una cuenta en la nube pide App Attest, y el secreto de staging no está en esta Mac.
    ///
    /// **Finge la ENTRADA, no la decisión**, y solo esa lectura: el modo real sigue en `.icloud`, el store monta igual y el
    /// motor no arranca. Lo que la pantalla pinta lo siguen decidiendo `CloudMigrationUIStateDeriver` y
    /// `ReverseEligibility`. No persiste nada. Solo DEBUG.
    nonisolated static var fakeBornCloudStorage: Bool { hasArg("-uitest-born-cloud-storage") }

    /// `-uitest-cloud-adopt-offer` (card vbf9): `CloudMigrationController.markerDecision()` lee el marcador de migración de
    /// otro dispositivo como presente, para que el Panel proponga activar la nube aquí y «Dónde viven tus datos» enseñe la
    /// tarjeta de adopt. Finge solo esa lectura; el resto de condiciones del aviso son las reales. Solo DEBUG.
    nonisolated static var fakeCloudAdoptOffer: Bool { hasArg("-uitest-cloud-adopt-offer") }

    /// `-uitest-adopted-cloud-storage`: como `-uitest-born-cloud-storage`, pero la cuenta NO nació aquí (el teléfono entró
    /// con «Ya tengo una cuenta»). Sin mapa de CloudKit en el simulador, `ReverseEligibility` decide `.degradedNoMap`: la
    /// tarjeta de la vuelta enseña por qué no se puede desde este dispositivo (card i9qh del QA del 19-oct). Finge la
    /// ENTRADA, no la decisión, y no persiste nada. Solo DEBUG.
    nonisolated static var fakeAdoptedCloudStorage: Bool { hasArg("-uitest-adopted-cloud-storage") }

    /// `-uitest-sync-needs-sign-in` (card pz4v): `CloudMigrationController.refreshSyncBanner` da la puerta de firmar por
    /// encendida, con 5 006 cambios esperando —la cifra que vio Jürgen—. Sin esto el aviso del Panel es inalcanzable en el
    /// simulador: pide una sesión de la nube real que caduque. Con `-uitest-born-cloud-storage` el canal se lee estable y
    /// salen el aviso del Panel y la tarjeta de Ajustes. Finge solo esa lectura; no persiste nada. Solo DEBUG.
    nonisolated static var fakeSyncNeedsSignIn: Bool { hasArg("-uitest-sync-needs-sign-in") }

    /// Valor de `-uitest-reverse-prior-icloud <found|foundGroups|none|failed|stalled|noAccount>`: lo que contesta la pregunta a iCloud antes
    /// de «Volver a iCloud» (`ICloudPersonalCorpusProbe.foreignCorpusForReverse`), que en el simulador no tiene CloudKit.
    /// `found`: 12 registros, 2 cuentas y 1 presupuesto ajenos; `foundGroups`: solo 9 registros de grupos, el caso del QA
    /// del 2026-10-15. **Finge la respuesta, no la decisión**: qué hace el botón lo decide `ReverseICloudPriorDataLogic`.
    /// Un valor desconocido se ignora. Solo DEBUG.
    nonisolated static var fakeReverseForeignCorpus: ICloudForeignCorpusCheck? {
        #if DEBUG
        guard isActive else { return nil }
        switch parseValue(after: "-uitest-reverse-prior-icloud", from: ProcessInfo.processInfo.arguments) {
        case "found":
            return .measured(ICloudForeignCorpus(
                transactions: 12, groupTransactions: 0, accounts: 2, budgets: 1, otherRecords: 6,
                truncated: false, fieldsUnread: false))
        case "foundGroups":
            return .measured(ICloudForeignCorpus(
                transactions: 0, groupTransactions: 9, accounts: 0, budgets: 0, otherRecords: 0,
                truncated: false, fieldsUnread: false))
        case "none":      return .measured(.empty)
        case "noAccount": return .noAccount
        case "failed": return .failed("uitest")
        // La revisión que deja de avanzar (card dfja): el motivo real del plazo, para ver el aviso que no culpa a la red.
        case "stalled": return .failed(ICloudZoneScanEnd.stalledReason)
        default:       return nil
        }
        #else
        return nil
        #endif
    }

    /// `-uitest-reverse-reask` (YAL-26): `CloudMigrationController` enseña la pregunta de antes de montar el espejo (una vuelta
    /// retomada días después que encontró registros de otro dispositivo) con lo que conteste `-uitest-reverse-prior-icloud`.
    /// Sin esto la pregunta es inalcanzable en el simulador: no hay CloudKit ni vuelta en curso. Finge la ENTRADA; la hoja,
    /// el texto y las elecciones son los reales. Solo DEBUG.
    nonisolated static var fakeReverseReask: Bool { hasArg("-uitest-reverse-reask") }

    /// `-uitest-reverse-prior-icloud-wipe <network|stalled|progress>`: el borrado de «Empezar sin ellos» fingido. Sin
    /// red, parado sin avanzar, o borrando sin terminar (para ver el progreso). Nunca termina bien: un borrado que
    /// termina empieza la vuelta de verdad, y eso no se conduce en el simulador. Un valor desconocido se ignora. Solo
    /// DEBUG.
    nonisolated static var fakeReverseForeignWipe: FakeReverseForeignWipe? {
        #if DEBUG
        guard isActive else { return nil }
        switch parseValue(after: "-uitest-reverse-prior-icloud-wipe", from: ProcessInfo.processInfo.arguments) {
        case "network":  return .network
        case "stalled":  return .stalled
        case "progress": return .progress
        default:         return nil
        }
        #else
        return nil
        #endif
    }

    /// Lo que finge `fakeReverseForeignWipe`. La cifra es la del QA guiado del 2026-10-19: el primer intento borró unos
    /// 1.200 registros antes de cortarse.
    enum FakeReverseForeignWipe {
        case network, stalled, progress

        static let deletedSoFar = 1_197

        @MainActor
        func run(_ onProgress: @MainActor (Int) -> Void) async -> ForeignWipeOutcome {
            switch self {
            case .network:
                return .failed("uitest", network: true)
            case .stalled:
                onProgress(Self.deletedSoFar)
                return .stalled
            case .progress:
                onProgress(Self.deletedSoFar)
                // Se queda borrando: la tarjeta enseña el progreso hasta que el test termina.
                while true {
                    do {
                        try await Task.sleep(for: .seconds(3_600))
                    } catch {
                        return .stalled
                    }
                }
            }
        }
    }

    /// `-uitest-migration-journal-unreadable`: el fetch del journal de la migración que hace `CloudMigrationController` LANZA
    /// (ticket `an-unreadable-migration-journal-reads-as-never-started`). Existe para el XCUITest de la pantalla de
    /// Almacenamiento con el journal ilegible: con un `ModelContext` real no hay forma de hacer fallar esa lectura desde
    /// fuera. **Finge la ENTRADA, no la decisión**: lo que la pantalla pinta con ella lo sigue decidiendo el controller. No
    /// toca `MigrationPhaseStore`, que tiene su propio seam de tests. Solo DEBUG.
    nonisolated static var migrationJournalUnreadable: Bool { hasArg("-uitest-migration-journal-unreadable") }

    /// `-uitest-migration-failed`: los DOS fetch del journal de producción —el de `CloudMigrationController` y el de
    /// `MigrationPhaseStore`— devuelven una fila en `failedRollback` y SIN efectos pendientes, la de una ida que salió por
    /// un fallo y ya ejecutó su `.rollback` (ticket `apple-id-change-check-stays-off-after-a-failed-migration`). Existe para
    /// el XCUITest de «tras una migración fallida, Cerrar sesión ya no se para»: el simulador no puede llevar una ida real
    /// hasta su techo.
    ///
    /// **Finge la ENTRADA, no la decisión**, molde de `-uitest-migration-journal-unreadable`: la pantalla y el cierre siguen
    /// derivando con su código. La fila no se inserta en ningún store —se construye en cada lectura—, así que no sobrevive a
    /// la corrida. Los fetch del runner (`loadState`) no la ven: ningún gesto que la conduzca entra en el test. Solo DEBUG.
    nonisolated static var migrationFailed: Bool { hasArg("-uitest-migration-failed") }

    /// La fila que devuelven esos dos fetch con `-uitest-migration-failed`, o `nil` sin él.
    static var failedMigrationJournalRow: MigrationState? {
        guard migrationFailed else { return nil }
        let state = MigrationState()
        state.setPhase(.failedRollback)
        state.setPendingEffects([])
        return state
    }

    /// `-uitest-cloud-progress <escenario>`: «Dónde viven tus datos» con la activación o la vuelta a iCloud a medias, en un
    /// paso y con una cifra fijos (ticket `cloud-progress-shows-real-steps-and-counts`). El simulador no tiene iCloud ni
    /// puede llevar una migración real hasta ahí. **Finge la ENTRADA, no la decisión**, molde de `-uitest-migration-failed`:
    /// la fase sale de la lectura del journal del controller (no se inserta ninguna fila, así que el runner no la ve) y la
    /// cifra y la espera de lo que el runner publicaría; qué pasos se pintan lo sigue decidiendo `CloudProgressStepsLogic`.
    /// Solo DEBUG.
    nonisolated static var fakeCloudProgress: FakeCloudProgress? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-cloud-progress", from: ProcessInfo.processInfo.arguments)
            .flatMap(FakeCloudProgress.init(rawValue:))
        #else
        return nil
        #endif
    }

    enum FakeCloudProgress: String {
        /// La ida subiendo: 650 de 1.537 (la cifra del QA guiado del 19-oct).
        case upload
        /// La ida esperando a que iCloud termine de traer datos, antes de preparar.
        case waitingICloud
        /// La vuelta en su último paso, con iCloud revisando lo que ya tiene: 448 por subir y aún sin bajar.
        case reverseReview
        /// La vuelta subiendo: de 448 quedan 212.
        case reverseUpload
        /// «Volver a iCloud» recién confirmado, con la app esperando a iCloud antes de empezar.
        case reverseStarting

        nonisolated var phase: MigrationPhase {
            switch self {
            case .upload:          return .uploadingSnapshot
            case .waitingICloud:   return .assigningIdentity
            case .reverseReview, .reverseUpload: return .reverseUpload
            case .reverseStarting: return .done
            }
        }

        nonisolated var upload: CloudProgressStepsLogic.UploadProgress? {
            self == .upload ? .init(done: 650, total: 1_537) : nil
        }

        nonisolated var waitingForICloud: Bool { self == .waitingICloud || self == .reverseStarting }

        nonisolated var reversePending: Int? {
            switch self {
            case .reverseReview: return 448
            case .reverseUpload: return 212
            default:             return nil
            }
        }

        nonisolated var reverseFirstPending: Int? { reversePending == nil ? nil : 448 }

        nonisolated var startingReverse: Bool { self == .reverseStarting }
    }

    /// La fila que devuelve el fetch del journal del controller con `-uitest-cloud-progress`, o `nil` sin él.
    static var fakeCloudProgressJournalRow: MigrationState? {
        guard let fake = fakeCloudProgress else { return nil }
        let state = MigrationState()
        state.setPhase(fake.phase)
        state.setPendingEffects([])
        return state
    }

    /// `-uitest-icloud-identity`: siembra la identidad iCloud de Grupos con un recordName fijo
    /// (`uitestICloudRecordName`), síncrono y SIN red — `GroupICloudIdentitySeed.adopt` no toca
    /// CloudKit.
    ///
    /// Existe porque sin él NINGÚN XCUITest puede ejercitar la resolución de identidad, que es la
    /// que decide si la app te reconoce como miembro. Las dos fuentes están apagadas bajo test a
    /// propósito: `CloudAuthService.currentUserID` es nil incluso con `-uitest-fake-cloud-session`
    /// (para que el tráfico HTTP siga en cero) y el fetch real de `seedIfNeededBestEffort` falla en
    /// un simulador sin cuenta iCloud. ⇒ el resolvedor caía siempre al primer criterio, el flag, y
    /// como los seeds lo siembran a mano la suite entera era ciega al estado que SÍ ocurre en
    /// producción: «mi member llegó por el pull y el flag no está puesto».
    ///
    /// Es ORTOGONAL a `-uitest-fake-cloud-session`: aquel finge el predicado de sesión, este siembra
    /// una identidad. No fuerza ningún predicado de la lógica bajo prueba — el resolvedor sigue
    /// decidiendo entero, que es lo que hace que el test pueda ponerse rojo.
    nonisolated static var seedICloudIdentity: Bool { hasArg("-uitest-icloud-identity") }

    /// El recordName que siembra `-uitest-icloud-identity`. Mismo literal que usan los perfiles de
    /// `DevSeedGroups` para el member propio, que es lo que hace que casen.
    nonisolated static let uitestICloudRecordName = "uitest-current-user"

    /// `-uitest-groups-association`: siembra una asociación de la cuenta de Grupos (`GroupsAccountAssociation`) SOLO en el
    /// espejo local, con un `sub` fijo (`uitestGroupsAssociationSub`), síncrona y sin red. Molde de
    /// `-uitest-icloud-identity` (ticket `uitest-seam-for-a-seeded-groups-association`).
    ///
    /// Existe porque dos estados de «¿Dónde viven tus datos?» no se alcanzaban en el simulador: la celda «asociada sin
    /// sesión viva» (`.associatedNeedsSignIn`, el segundo móvil) y «Quedó un desasociar a medias», cuya marca
    /// (`GroupsDetachPendingPurge`) va sellada con el `sub` de la asociación —y sin asociación no había `sub`—.
    ///
    /// **No finge la sesión** (`-uitest-fake-cloud-session` es otro eje): combinarlos es lo que produce cada celda. Y no
    /// toca el iCloud-KV del Apple ID del simulador: lo que se escribiera ahí viajaría a sus otros dispositivos. No fuerza
    /// ningún predicado: `GroupsAssociationPresence.sectionState` y `hasPendingPurge` deciden enteros. PERSISTE en
    /// defaults, así que `applyUITestHooksEarly` borra el espejo local en el reset.
    nonisolated static var seedGroupsAssociation: Bool { hasArg("-uitest-groups-association") }

    /// El `sub` que siembra `-uitest-groups-association`. No es el de ninguna cuenta real: nada del canal lo resuelve.
    nonisolated static let uitestGroupsAssociationSub = "uitest-groups-association-sub"

    /// `-uitest-groups-consent`: da por aceptado el consent de Grupos (§C5) sembrando sus dos keys de
    /// `UserDefaults` desde `AppBootstrapper`, SIN pasar por `GroupsConsentState.register()` —ese camino
    /// escribe por `PreferenceSyncService` (iKV en `.icloud`, outbox en `.cloud`) y un XCUITest no debe
    /// encolar preferencias—. Es ORTOGONAL a `-uitest-fake-cloud-session` porque el gate de crear grupo
    /// tiene dos escalones: sin sesión rutea a sign-in, y CON sesión pero sin consent rutea al consent
    /// (`GroupCreateRoutingLogic.route`). Separados, mañana se puede cubrir ese segundo escalón sin tocar
    /// el seam. Solo DEBUG (inerte en release vía `hasArg`).
    nonisolated static var groupsConsentAccepted: Bool { hasArg("-uitest-groups-consent") }

    /// `-uitest-groups-educativo`: **invierte el early-return que desmonta el educativo bajo `-uitest`**
    /// (`GroupsContainerView.evaluateGroupsOnboarding`). Ese early-return existe porque el sheet
    /// interceptaría los taps de toda la suite de Grupos, y por eso NO se retira: lo que este seam hace es
    /// permitir que las corridas que ejercitan el educativo lo monten a propósito.
    ///
    /// **Sin él, C2 dejaría su primer escalón sin ninguna red determinista.** El educativo pasa a ser el
    /// paso 1 de las puertas de Grupos y era, medido, inalcanzable desde XCUITest — `qa/coverage/`
    /// ya anotaba el hueco. La alternativa era cubrirlo solo con unit + device-qa, y el spec lo dice: el
    /// primer escalón de la cadena nacería sin red.
    ///
    /// Es ORTOGONAL a `-uitest-fake-cloud-session` y a `-uitest-groups-consent`, por la misma razón que
    /// ellos entre sí: cada uno abre un escalón distinto de la cadena y combinarlos en uno impediría
    /// ejercitar los intermedios. Solo DEBUG (inerte en release vía `hasArg`).
    nonisolated static var groupsEducativo: Bool { hasArg("-uitest-groups-educativo") }

    /// `-uitest-groups-gate-mirror-live`: le dice a la puerta de «Vengo por un grupo» que el store personal
    /// de este proceso **espeja a iCloud**, para poder recorrer su vuelta al neutro en simulador.
    ///
    /// **Existe porque el testigo del mount MIENTE en los hosts de test, y eso está medido:**
    /// `SwiftDataConfiguration.personalConfiguration` sale por su rama `YalaModel-UITest` —con
    /// `cloudKitDatabase: .none`— **antes** de llamar a `capturePersonalStoreMountedDecisionOnce`, así que
    /// `personalStoreMountedDecision` se queda en el default de su declaración, que es `.iCloudMirror`. La
    /// consecuencia muerde aquí en el sentido contrario al que parece.
    ///
    /// Por eso el default de este seam es **`false`, que es la VERDAD del host de test** (ese store no
    /// espeja), y no una inversión: sin él, la puerta leería `true` en toda corrida y ningún XCUITest
    /// podría volver a ver su rama buena.
    ///
    /// **Quien lo encienda tiene que saber lo que compra:** con él la puerta ejecuta el cierre de sesión
    /// privado de verdad, y ése ARMA el boot-wipe (`StorageModePersistence.armSignOutWipe`) sin guard de
    /// uitest — el guard está en el EJECUTOR. La key es `cloudSync.*`, que `DataWipeService` no toca y
    /// `-uitest-reset` solo retira desde el 5-dic, así que una corrida que llegue hasta el arm deja el simulador
    /// con el borrado puesto para el siguiente arranque MANUAL, donde el ejecutor sí corre. Un test que use este seam
    /// tiene que limpiar el arm al terminar.
    nonisolated static var groupsGateMirrorLive: Bool { hasArg("-uitest-groups-gate-mirror-live") }

    /// `-uitest-groups-gate-wipe-failed`: deja puesta al arrancar la marca «la vuelta al neutro de la puerta de Grupos no
    /// pudo borrar este teléfono» (`GroupsGateWipeFailureMarker`), que en producción escribe el abort S3 del borrado del
    /// arranque. Ese borrado no corre bajo `-uitest` (su wrapper lo corta), así que el aborto no se puede provocar aquí:
    /// se fabrica su RESULTADO y la puerta se recorre de verdad. Con `-uitest-groups-gate-mirror-live` y datos sembrados,
    /// la puerta tiene que enseñar el aviso y NO arrancar el cierre de sesión.
    nonisolated static var groupsGateWipeFailed: Bool { hasArg("-uitest-groups-gate-wipe-failed") }

    /// `-uitest-groups-batch-demo`: QA/XCUITest del batch "salir de todos mis grupos" (D10) SIN backend ni
    /// iCloud (imposibles en sim — la ejecución real de leave/transfer es device/TestFlight). Fuerza que la
    /// Ajustes de Grupos OFREZCA «Salir de todos mis grupos» (`GroupsGlobalSettingsView.offersLeaveAllGroups`, L19-12)
    /// y hace que la vista del batch (`GroupBatchLeaveView`) muestre un RESULTADO determinista fabricado
    /// (2 salidos + 1 transferido + 1 «necesita tu decisión») en vez de ejecutar el orquestador real. Solo
    /// verifica el CABLEADO/UI; la lógica del orquestador va por unit tests (kill-sim). Inerte en release
    /// vía `hasArg`; el seed demo del store está bajo `#if DEBUG`.
    nonisolated static var groupsBatchDemo: Bool { hasArg("-uitest-groups-batch-demo") }

    /// `-uitest-private-signout-no-copy`: la hoja de «Cerrar sesión» de una sesión privada sale como la de SIN copia en
    /// iCloud (L20-8, «Exportar antes»). Solo elige la HOJA (`ProfileView.makeSignOutScope`), no el cierre: el host de
    /// test monta el store sin espejo y su testigo dice siempre que hay copia, así que esa celda no se alcanza sin esto.
    /// Inerte en release vía `hasArg`.
    nonisolated static var privateSignOutNoCopy: Bool { hasArg("-uitest-private-signout-no-copy") }

    /// `-uitest-groups-batch-running`: variante EN CURSO del seam anterior, para el botón «Detener» (D3).
    /// Siembra el intent con entries `.pending` SIN ejecutar el orquestador real (imposible en sim), de modo
    /// que la vista muestre el progreso con «Detener». El tap SÍ recorre la mecánica real
    /// (`requestStop` → `stopPending` → marcador + resultado honesto): esto no fabrica el resultado, solo el
    /// punto de partida. Inerte en release vía `hasArg`; el seed está bajo `#if DEBUG`.
    nonisolated static var groupsBatchRunning: Bool { hasArg("-uitest-groups-batch-running") }

    /// `-uitest-inbox-alert`: tras el seed, encola `.showInboxAlert` con un payload de
    /// muestra para presentar el InboxAlertModal sin depender del sync de CloudKit.
    nonisolated static var showInboxAlert: Bool { hasArg("-uitest-inbox-alert") }

    /// `-uitest-inbox-alert-siri`: añade dos borradores de Siri al aviso de la Bandeja (auditoría UX 2.2, L15-7). Solo,
    /// el aviso trae SOLO borradores de Siri; con `-uitest-inbox-alert`, la muestra de siempre y la línea de Siri.
    nonisolated static var showInboxAlertSiri: Bool { hasArg("-uitest-inbox-alert-siri") }

    /// `-uitest-inbox-duplicate-draft`: la semilla de borradores añade un registro ya guardado con el mismo día, importe
    /// y cuenta que «Almuerzo equipo» (`DevSeedDrafts`). Es el caso del correo del banco y Apple Pay que traen el mismo
    /// pago: el lote y deslizar tienen que verlo como posible duplicado (lote 03 de las necesarias 2.3). No decide nada:
    /// solo pone el registro gemelo; la comprobación es la de producción.
    nonisolated static var seedInboxDuplicateDraft: Bool { hasArg("-uitest-inbox-duplicate-draft") }

    /// `-uitest-inbox-joined-draft`: la semilla de borradores añade «Starbucks» por Apple Pay y el mismo pago por el correo
    /// del banco, unidos al llegar por el camino de producción (`InboxArrivalJoin`), para ver «Separar» (lote 2 de la
    /// Bandeja sin duplicados). No decide nada: la unión es la de producción.
    nonisolated static var seedInboxJoinedDraft: Bool { hasArg("-uitest-inbox-joined-draft") }

    /// `-uitest-inbox-same-expense-pair`: la semilla de borradores añade «Rappi» por Apple Pay ayer a las 23:50 y el cargo
    /// del correo del banco hoy con otro importe (−S/ 89.90 y −S/ 92.40), para ver «¿Es el mismo gasto?» (lote 3 de la
    /// Bandeja sin duplicados). No decide nada: la pareja la calcula el emparejador de producción.
    nonisolated static var seedInboxSameExpensePair: Bool { hasArg("-uitest-inbox-same-expense-pair") }

    /// `-uitest-inbox-planned-match`: la semilla de borradores añade tres pagos planificados y sus cargos (lote 4 de la
    /// Bandeja sin duplicados): Luz del Sur estimado y su correo, la primera vez («¿Es tu pago…?»); Sedapal estimado, ya
    /// aprendido y aún sin vencer (se adelanta con el monto real); y Netflix fijo, aprendido, con su Apple Pay. No decide
    /// nada: los cargos entran por la unión de producción (`InboxArrivalJoin`).
    nonisolated static var seedInboxPlannedMatch: Bool { hasArg("-uitest-inbox-planned-match") }

    /// `-uitest-inbox-group-planned [exact]`: la semilla de borradores añade el grupo «Casa» con «Internet» planificado
    /// (S/ 89.00, tu cuota S/ 44.50; con `exact`, en montos exactos) y el correo de Movistar por S/ 89.90, con la pareja
    /// que diría la IA liviana ya apuntada (YAL-705). No decide nada: la pregunta y la unión son las de producción.
    nonisolated static var seedInboxGroupPlanned: Bool { hasArg("-uitest-inbox-group-planned") }
    nonisolated static var seedInboxGroupPlannedExact: Bool {
        parseValue(after: "-uitest-inbox-group-planned", from: ProcessInfo.processInfo.arguments) == "exact"
    }

    /// `-uitest-bandeja-ia-apple`: la semilla de borradores añade Apple One (−14,58) e iCloud (−12,76), fijos y que vencen
    /// hoy, y dos cargos de Apple Pay «APPLE.COM/BILL» de −14,80 y −12,72 (el caso de la card de la capa de IA liviana,
    /// 2-dic-2026). No decide nada: los cargos entran por la unión de producción.
    nonisolated static var seedBandejaIAApple: Bool { hasArg("-uitest-bandeja-ia-apple") }

    /// `-uitest-bandeja-ia`: enciende la capa de IA liviana de la Bandeja sin red, con la respuesta de
    /// `BandejaIAUITestRespuesta` (nombre limpio y la pareja de importe más parecido). Lo que hace con la respuesta es lo de
    /// producción (`BandejaIAServicio`).
    nonisolated static var bandejaIAFake: Bool { hasArg("-uitest-bandeja-ia") }

    /// `-uitest-invite-email`: enciende «Invitar por correo» en Miembros y finge el envío, sin red. Un correo que empieza
    /// por «tope» contesta como el envío 21 del día (`InvitarPorCorreo.enviar`).
    nonisolated static var inviteByEmailFake: Bool { hasArg("-uitest-invite-email") }

    /// `-uitest-invite-links` (YAL-892): Miembros enseña «Enlaces de invitación» con dos enlaces fingidos, sin red; revocar
    /// sale bien.
    nonisolated static var groupInviteLinksFake: Bool { hasArg("-uitest-invite-links") }

    /// `-uitest-inbox-apple-pair` (lote L09): Apple One (-14,58, vence mañana) e iCloud+ (-12,76, vence hoy) planificados
    /// y dos correos «APPLE.COM/BILL»: -14,80 ayer a las 23:50 y -12,72 hoy a la 1:00. La pareja la decide el emparejador
    /// de producción: por importe, aunque el de -12,72 llegue más cerca de Apple One.
    nonisolated static var seedInboxApplePair: Bool { hasArg("-uitest-inbox-apple-pair") }

    /// «Conecta tu IA»: `-uitest-inbox-empty` deja la Bandeja sin los dos borradores de la semilla (para ver su puerta), y
    /// `-uitest-inbox-ai-drafts` los siembra como apuntados por una IA, «Claude» y «ChatGPT» (la etiqueta y el filtro
    /// «De tu IA»). Solo cambian el origen de la semilla; lo que se pinta lo decide producción.
    nonisolated static var seedInboxEmpty: Bool { hasArg("-uitest-inbox-empty") }
    nonisolated static var seedInboxAIDrafts: Bool { hasArg("-uitest-inbox-ai-drafts") }

    /// `-uitest-siri-model <available|deviceNotEligible|appleIntelligenceNotEnabled|modelNotReady|languageNotSupported>`:
    /// finge el estado del modelo del iPhone para «Anotar con Siri» sin Pro (L15-6, encendido el 2026-10-21). El
    /// simulador no tiene el modelo de Apple: con `available` la lectura del dictado es un stub fijo
    /// (`SiriOnDeviceEntry.parse`). La decisión del gate se prueba sin este seam, en `SiriEntryRouteTests`.
    nonisolated static var siriModelOverride: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-siri-model", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-inbox-notification-tap <cold|warm-tap-first|warm-check-first|foreground>`: finge el toque en una
    /// notificación por el mismo `NotificationService.routeTap` que el toque real, con el aviso de la Bandeja pedido por
    /// su productor de verdad (`checkForPendingInboxDrafts`), no por la muestra de `-uitest-inbox-alert`. El simulador no
    /// deja tocar el banner (`simctl push` sin permiso no llega). El destino es `-uitest-notification-tap-link <deepLink>`
    /// (por defecto `inbox`, el de la notificación de Apple Pay).
    /// - `cold`: el toque llega en `didFinishLaunching` (se aplaza hasta el paso 20, como con la app cerrada).
    /// - `warm-…`: en la primera vuelta a primer plano. Con `inbox`, además, un pago de Apple Pay encolado en el App
    ///   Group mientras la app estaba fuera; el toque llega antes (`tap-first`) o después (`check-first`) del aviso: en
    ///   el iPhone el orden de `didReceive` y del `.active` no está medido, y los dos tienen que acabar igual.
    /// - `foreground`: con la app delante y quieta, unos segundos después del arranque (banner de `willPresent`).
    /// Ticket `notification-tap-opens-inbox-then-inbox-notice-pops-after`.
    nonisolated static var inboxNotificationTapMode: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-inbox-notification-tap", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// El `deepLink` del toque fingido de `-uitest-inbox-notification-tap`. Admite `groups/seeded-first`: el token se
    /// sustituye por el id del primer grupo sembrado (`seededGroupIDKey`) al leerlo, como `-uitest-deeplink-url`. En frío
    /// el toque llega antes de sembrar, así que ese caso relanza sin reset sobre lo que sembró un arranque anterior.
    nonisolated static var notificationTapLink: String {
        #if DEBUG
        guard isActive else { return "inbox" }
        let link = parseValue(after: "-uitest-notification-tap-link", from: ProcessInfo.processInfo.arguments) ?? "inbox"
        guard link.contains("seeded-first"),
              let seededID = UserDefaults.standard.string(forKey: seededGroupIDKey) else { return link }
        return link.replacingOccurrences(of: "seeded-first", with: seededID)
        #else
        return "inbox"
        #endif
    }

    /// `-uitest-group-push-change` (card th4n): el toque fingido en un aviso de grupo llega con el cambio que avisa, como
    /// el de verdad. El cambio (un gasto de Ana, «Cambio remoto») entra en el store por el mismo camino que un pull del
    /// canal de Grupos: guardado, `markRemoteChangePending` por página y `incrementDataVersion` por ciclo. Cuándo entra
    /// depende del estado: en frío y con la app delante, poco DESPUÉS del toque (el pull del arranque o del propio push
    /// sigue en vuelo cuando el grupo se abre); en segundo plano, MIENTRAS la app está fuera (el push la despierta y
    /// sincroniza antes de que la persona toque). No decide nada del producto: solo pone el cambio en el store.
    /// El tipo de cambio: `new` (un gasto nuevo de Ana), `edit` («Mercado» pasa a llamarse «Cambio remoto») o `settlement`
    /// (Beto te paga S/ 30, confirmado). `nil` sin el argumento.
    nonisolated static var groupPushChangeKind: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-group-push-change", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Descripción del gasto que trae el aviso fingido de `-uitest-group-push-change`; el XCUITest la busca en el detalle.
    nonisolated static let groupPushChangeDescription = "Cambio remoto"

    #if DEBUG
    /// El pago de Apple Pay que anuncia la notificación fingida: encolado en el App Group como lo deja la automatización
    /// de Wallet y materializado por el mismo helper que el arranque (los borradores de la semilla son manuales y el aviso
    /// de la Bandeja no los cuenta). Aquí y no en `AppBootstrapper`: `PrivateExitInboundCaptureTests` cuenta los tres
    /// drenajes de producción de ese fichero.
    @MainActor
    static func materializeApplePayPayment(merchant: String, context: ModelContext) {
        ApplePayPendingStore.append(ApplePayPendingExpense(
            rawAmount: "S/ 18,50", merchant: merchant, savedAt: Date.now.timeIntervalSince1970
        ))
        InboundCaptureDrain.drain(context: context)
    }

    /// `-uitest-bandeja-ia-apple`: los dos cobros de Apple Pay «APPLE.COM/BILL» del caso de la card (−14,80 ayer a las
    /// 23:50 y −12,72 hoy a la 1:00), encolados como los deja la automatización de Wallet y drenados por el helper de
    /// siempre, que guarda, une y, con `-uitest-bandeja-ia`, lanza la capa de IA liviana. Va tras la siembra, como
    /// `materializeApplePayPayment`.
    @MainActor
    static func materializeBandejaIAApple(context: ModelContext) async {
        // La cola del App Group sobrevive a `-uitest-reset`: lo que dejó una corrida anterior se retira antes de sembrar.
        ApplePayPendingStore.remove(keys: ApplePayPendingStore.peekAll().map(\.key))
        let today = Calendar.current.startOfDay(for: Date.now)
        for (amount, at) in [("S/ 14.80", today.addingTimeInterval(-10 * 60)), ("S/ 12.72", today.addingTimeInterval(60 * 60))] {
            ApplePayPendingStore.append(ApplePayPendingExpense(
                rawAmount: amount, merchant: "APPLE.COM/BILL", savedAt: at.timeIntervalSince1970))
        }
        // Recién sembrado, la importación puede no estar quieta (Apple Pay aplaza la cola) o la sesión privada no estar
        // escrita todavía (el drenaje deja la cola en el App Group): se reintenta el drenaje, como mucho 10 s, DENTRO del
        // arranque. Drenado después, con la app en pantalla, el aviso de los borradores nuevos cerraba la Bandeja que el
        // XCUITest acababa de abrir (medido el 2026-12-03). La espera pregunta al propio drenaje y no repite sus gates: así
        // esta semilla no es un lector más de la marca de sesión privada (censo de `PrivateSessionMarkTests`).
        // `wipeArmed: false`: una prueba anterior puede dejar armado el borrado del cierre de sesión en los ajustes del
        // simulador (`cloudSync.signOutWipeArmed`), y entonces el drenaje no materializa nada (medido el 2026-12-03).
        // Desde el 5-dic `-uitest-reset` lo retira (`retireSignOutWipeArmForReset`); esto sigue para un lanzamiento sin
        // reset. La semilla no cierra ninguna sesión: ese arm no es de esta prueba.
        var creados = 0
        for intento in 0..<20 {
            creados = InboundCaptureDrain.drain(context: context, wipeArmed: false)
            if creados > 0 || intento == 19 { break }
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
        }
        print("UITestHooks.materializeBandejaIAApple: \(creados) cobros a la Bandeja")
    }

    /// `-uitest-reset` retira el borrado del cierre de sesión que una prueba anterior dejó ARMADO en los ajustes del
    /// simulador (`cloudSync.signOutWipeArmed` y su pareja «incluye grupos»). El ejecutor de ese borrado no corre bajo
    /// `-uitest` (`SwiftDataConfiguration.performSignOutWipeIfArmed` lo corta), así que nadie lo desarmaba: el arm se
    /// quedaba para siempre y `InboundCaptureDrain` y el aviso del banco no dejaban nada en la Bandeja en ninguna prueba
    /// posterior, sin error (card 8v73, 5-dic-2026). Lo deja así, por ejemplo,
    /// `WipeAndDeleteAccountLandingUITests`, que recorre el cierre local de verdad. Solo con `-uitest-reset` (lo llama
    /// el bloque de reset de `AppBootstrapper.applyUITestHooksEarly`): fuera del modo de pruebas nada cambia, y una
    /// prueba que relance SIN reset conserva el arm que acaba de escribir. El par se retira en el orden del arranque
    /// real: primero la marca de grupos, el arm el último.
    @MainActor
    static func retireSignOutWipeArmForReset() {
        guard isActive, shouldReset else { return }
        StorageModePersistence.clearSignOutWipeIncludesGroups()
        StorageModePersistence.clearSignOutWipeArm()
    }

    /// El cambio de `-uitest-group-push-change` en el primer grupo sembrado («Viaje a Cusco»), guardado y anunciado por
    /// página como lo hace el pull del canal (`markRemoteChangePending`); el aviso por ciclo lo da la vuelta fingida.
    @MainActor
    static func applyGroupPushChange(kind: String, context: ModelContext) {
        guard let seeded = UserDefaults.standard.string(forKey: seededGroupIDKey), let groupID = UUID(uuidString: seeded)
        else { return }
        do {
            guard let group = try context.fetch(FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.id == groupID })).first
            else { return }
            let zoneID = group.cloudKitZoneID
            let members = try context.fetch(FetchDescriptor<SplitMember>(predicate: #Predicate { $0.groupZoneID == zoneID }))
            guard let me = members.first(where: { $0.isCurrentUser }),
                  let ana = members.first(where: { $0.displayName == "Ana" }),
                  let beto = members.first(where: { $0.displayName == "Beto" }) else { return }
            switch kind {
            case "edit":
                let expenses = try context.fetch(FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.groupZoneID == zoneID }))
                guard let market = expenses.first(where: { $0.expenseDescription == "Mercado" }) else { return }
                market.expenseDescription = groupPushChangeDescription
                market.amount = 150
            case "settlement":
                let settlement = SplitSettlement(
                    groupZoneID: zoneID, fromMemberID: beto.id.uuidString, toMemberID: me.id.uuidString,
                    amount: 30, currencyCode: "PEN", date: Date.now
                )
                settlement.isConfirmed = true
                settlement.recordedByMemberID = beto.id.uuidString
                context.insert(settlement)
            default:
                let expense = SplitExpense(
                    groupZoneID: zoneID, amount: 45, currencyCode: "PEN",
                    expenseDescription: groupPushChangeDescription, paidByMemberID: ana.id.uuidString,
                    splitType: "equal", subcategoryName: nil
                )
                expense.date = Date.now
                context.insert(expense)
                for member in members where member.status == SplitMemberStatus.active.rawValue {
                    context.insert(SplitShare(
                        expenseID: expense.id, memberID: member.id.uuidString, amount: 15,
                        isPaid: member.id == ana.id, groupZoneID: zoneID
                    ))
                }
            }
            try context.save()
            SessionState.shared.markRemoteChangePending()
        } catch {
            print("UITestHooks: Error: applyGroupPushChange: \(error)")
        }
    }
    #endif

    /// Lo que encola el aviso de la Bandeja simulado, o `nil` sin ninguno de los dos args.
    static var inboxAlertPayload: PendingInboxNotification? {
        guard showInboxAlert || showInboxAlertSiri else { return nil }
        var notification = showInboxAlert
            ? PendingInboxNotification(scheduledPayments: 2, subscriptions: 1, automations: 1)
            : PendingInboxNotification()
        if showInboxAlertSiri { notification.siriDrafts = 2 }
        return notification
    }

    /// `-uitest-remote-wipe-notice`: tras el seed, encola `.presentRemoteWipeNotice` — el aviso de «tus
    /// datos fueron eliminados de iCloud».
    ///
    /// **Cubre la mitad de la PRESENTACIÓN, no la del productor.** Quien pide el aviso en producción es
    /// la gracia de cinco segundos de `ContentView`, que arranca cuando las filas personales
    /// desaparecen del store bajo el proceso vivo — y para eso no hay seam (ticket
    /// `remote-wipe-receiver-has-no-behaviour-test`). Encolando el intent a mano se ejercita lo que este
    /// hook sí puede probar y ningún escáner alcanza: que el aviso entra por la cola del router, que la
    /// red de presentación efectiva NO lo desarma cuando de verdad está en pantalla, y a dónde aterrizan
    /// sus dos botones.
    ///
    /// El eje de sesión que el drenaje re-mide no hace falta armarlo: con el onboarding dado por hecho
    /// (`-uitest-skip-onboarding`), el backfill del arranque ya escribe la marca privada por el camino de
    /// producción. Y el store arranca vacío con `-uitest-reset`, que es la otra condición viva.
    nonisolated static var showRemoteWipeNotice: Bool { hasArg("-uitest-remote-wipe-notice") }

    /// `-uitest-cold-start-icloud-check`: enciende bajo `-uitest` el chequeo del ARRANQUE en frío que pide el aviso de
    /// «iCloud no está disponible» (`ContentView.requestColdStartICloudNoticeIfNeeded`, card
    /// `tablero-con-icloud-drive-apagado-antes-de-abrir-n5zw`). **Habilita al productor, no fuerza la decisión**: el
    /// simulador nunca tiene token de iCloud, así que sin este flag el chequeo saldría en todo XCUITest que arranca sin
    /// seed y con el onboarding hecho. Con él puesto, deciden el eje, la medida del store, el onboarding y la cuenta de
    /// iCloud de producción. Fuera de `-uitest` el chequeo corre siempre. Solo DEBUG.
    nonisolated static var coldStartICloudCheck: Bool { hasArg("-uitest-cold-start-icloud-check") }

    /// `-uitest-remote-wipe-notice-never-mounts`: el aviso de vaciado remoto «no llega a montarse» — la
    /// condición viva se enciende igual, pero su RED VISUAL (`showRemoteWipeAlert`) no, ni en el drenaje ni
    /// en los reintentos de la red. Es lo que pasa cuando UIKit descarta la presentación con el anchor
    /// ocupado, y existe para el XCUITest del DESARME (ticket `presentation-net-desarm-has-no-automated-net`):
    /// la red tiene que recorrer `.retry` hasta `.exhausted` y soltar la condición viva.
    ///
    /// **Finge la ENTRADA, no la decisión**: la sonda (`ModalPresentationProbe`), el veredicto de
    /// `RelaunchNetLogic` y el desarme son los de producción. No toca el binding del alert —eso sería el
    /// setter no-op que prohíbe la regla (1) de `.claude/rules/swiftui-ds.md`— y tampoco ciega a la sonda,
    /// que ejercitaría «la sonda miente», otro escenario con otro desenlace. Solo DEBUG.
    nonisolated static var remoteWipeNoticeNeverMounts: Bool { hasArg("-uitest-remote-wipe-notice-never-mounts") }

    /// `-uitest-apple-id-changed`: tras el seed, encola `.appleIDChangedClosePrivate` — la hoja «Cambiaste
    /// de cuenta de iCloud».
    ///
    /// **Cubre la hoja y el cierre, no la detección.** La detección sale a CloudKit
    /// (`AppBootstrapper.checkForAppleIDChange`) y está apagada bajo test a propósito: el simulador no
    /// tiene cuentas de iCloud reales. Desde el intent en adelante —la cola, la hoja, sus fases y el cierre
    /// del coordinador— todo es el camino de producción.
    ///
    /// **Ningún test debe CONFIRMAR con este hook solo.** Un cierre que termina bien arma un boot-wipe
    /// REAL (`armSignOutWipe` no tiene guard de test); `-uitest-reset` lo retira desde el 5-dic, pero el arranque
    /// manual siguiente del simulador, sin reset, borraría el store. Para recorrer la fase de bloqueo, acompáñalo de
    /// `-uitest-groups-outbox-pending`.
    nonisolated static var showAppleIDChangedNotice: Bool { hasArg("-uitest-apple-id-changed") }

    /// `-uitest-apple-id-close-never-mounts`: la hoja «Cambiaste de cuenta de iCloud» «no llega a montarse» —
    /// la condición viva (`appleIDCloseNotice`) se enciende igual, pero su red visual (`showSheet` de
    /// `AppleIDCloseNoticeModifier`) no, ni al armarse ni en los reintentos. Gemelo de
    /// `remoteWipeNoticeNeverMounts`, para el XCUITest del desarme de esta otra red: el `onAppear` del
    /// contenido no dispara nunca, la red agota el cap y suelta el aviso. Solo DEBUG.
    nonisolated static var appleIDCloseNoticeNeverMounts: Bool { hasArg("-uitest-apple-id-close-never-mounts") }

    /// `-uitest-groups-outbox-pending`: tras el seed, deja UNA fila viva en el outbox de Grupos, sin sesión.
    ///
    /// **Es el estado real que bloquea un cierre privado, no un seam que fuerce el veredicto.** La celda C
    /// no sube grupos, así que con cambios de grupos sin subir el coordinador se bloquea con
    /// `.sessionExpired` (`CloudSessionSignOut.blockIfGroupsCannotUpload`) ANTES de tocar nada. Así se
    /// recorre la fase de bloqueo de la hoja del cambio de Apple ID sin fingir el coordinador: un seam que
    /// forzara `.blocked` dejaría ciego al test (`.claude/rules/testing.md`).
    ///
    /// Sin sesión no hay canal que la suba, y `-uitest-reset` la purga (`DevSeedGroups.reset`): el store
    /// `YalaSyncMeta-UITest` es persistente y, sin esa purga, bloquearía los cierres de la corrida siguiente.
    nonisolated static var seedPendingGroupsOutboxRow: Bool { hasArg("-uitest-groups-outbox-pending") }

    /// `-uitest-groups-attest-terminal`: deja este teléfono con el veredicto de App Attest TERMINAL — tres
    /// rechazos repartidos en más de 24 h, sin un solo acierto.
    ///
    /// **Es el estado real, escrito por el camino de producción, no un seam que fuerce el predicado.** La siembra
    /// llama a `GroupsAttestStreakStore.recordRejection(now:)` tres veces con relojes separados, igual que harían
    /// tres 401 `yala_attest_required`, y deja que `GroupsAttestVerdictLogic` decida. Un seam que devolviera
    /// `isTerminal = true` dejaría ciegos a los tests que entran por él (`.claude/rules/testing.md`): pasarían en
    /// verde con la tabla del veredicto rota.
    ///
    /// **La racha NO la borra `-uitest-reset`**, y es a propósito en producción: describe al teléfono, así que
    /// `DataWipeService.removeUserPreferenceKeys` no la lleva y cerrar sesión no la arregla. Por eso la siembra
    /// tiene su propia purga en el `else` de `AppBootstrapper.applyUITestSeed`: sin ella, una corrida que la
    /// sembrara dejaría el aviso puesto para todas las siguientes del mismo simulador.
    ///
    /// Para VER el aviso del tab Grupos hace falta además sesión en la nube (`-uitest-fake-cloud-session`): sin
    /// ella el veredicto es cierto y la frase sería mentira (`GroupsAttestTabNoticeLogic`). Los dos args son
    /// ortogonales a propósito — el caso «racha sí, sesión no» es justo el que prueba esa mitad.
    nonisolated static var groupsAttestTerminal: Bool { hasArg("-uitest-groups-attest-terminal") }

    /// `-uitest-pending-trial-offer`: el arranque deja la oferta de prueba PENDIENTE (`needsPostOnboardingTrial`), como la
    /// deja la 2.0.4 tras un alta por «Restaurar» con destino directo a la app. No encola nada: decide el arranque del usuario
    /// que vuelve (`WhatsNewLaunchLogic.returningUserSheet`). Lo usa `WhatsNewLaunchUITests` (ticket
    /// `whats-new-yields-to-a-pending-trial-offer-after-updating`).
    nonisolated static var pendingTrialOffer: Bool { hasArg("-uitest-pending-trial-offer") }

    /// `-uitest-trial-offer`: tras el seed, encola `.presentTrialOffer` para presentar
    /// el ProTrialOfferSheet sin depender de StoreKit ni del post-onboarding real —
    /// las emisiones AUTOMÁTICAS de monetización están suprimidas en uitest, este
    /// hook explícito es el único camino (escenario paywall + alert en cola).
    nonisolated static var showTrialOffer: Bool { hasArg("-uitest-trial-offer") }

    /// `-uitest-milestone <n>`: tras el seed, encola `.presentMilestoneUpgrade(n)` (hoja de MainTab · `normal`) ANTES que
    /// los demás avisos de prueba. Junto a `-uitest-inbox-alert` o `-uitest-trial-offer` monta dos avisos de consumidores
    /// distintos a la vez, que es lo que mide `NoticeOrderUITests` (ticket `notices-come-out-one-after-another-by-priority`).
    nonisolated static var milestoneUpgrade: Int? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-milestone", from: ProcessInfo.processInfo.arguments).flatMap { Int($0) }
        #else
        return nil
        #endif
    }

    /// `-uitest-trial-offer-armed` (solo con `-uitest-reset`): deja la oferta de prueba ARMADA y sin momento,
    /// como al terminar un alta, SIN pedirla. Es lo que necesita `TrialOfferMomentUITests` para ver que el
    /// arranque no la presenta y que sale tras el primer registro (UX 2.2 · L1-12).
    nonisolated static var armTrialOffer: Bool { hasArg("-uitest-trial-offer-armed") }

    /// `-uitest-force-update`: fuerza el estado "hay update disponible" en AppUpdateService
    /// (sin red) para testear el UpdateAvailableBanner del Panel.
    nonisolated static var forceUpdateBanner: Bool { hasArg("-uitest-force-update") }

    /// `-uitest-force-required`: fuerza la pantalla BLOQUEANTE de forzado (min-version) sin red ni
    /// snapshot, para QA/XCUITest del cover terminal. Inerte en release (hasArg + seam DEBUG).
    nonisolated static var forceUpdateRequired: Bool { hasArg("-uitest-force-required") }

    /// `-uitest-ai-consent`: marca el consentimiento de datos IA aceptado, para poder
    /// abrir entradas IA Pro (voz/imagen) sin el alert de consentimiento. No graba ni
    /// transcribe — solo destraba la navegación a la vista.
    nonisolated static var aiConsent: Bool { hasArg("-uitest-ai-consent") }

    /// `-uitest-insights-ai-consent`: el consentimiento del «Resumen con IA» de Estadísticas ya dado, para recorrer en
    /// XCUITest lo que Pro ve SIN tocar nada (UX 2.2 · L11-7). Es otro consentimiento que el de `-uitest-ai-consent`.
    nonisolated static var insightsAIConsent: Bool { hasArg("-uitest-insights-ai-consent") }

    /// `-uitest-stats-ai-reply`: los textos con IA de Estadísticas (Resumen/Distribución y Tendencias) contestan con un
    /// texto fijo (`StatsAIUITestReply`) sin red ni App Attest, para ver en XCUITest que salen SOLOS al abrir la página
    /// (encargo `estadisticas-ia-automatica`). Sustituye la llamada, no la decisión: Pro, consentimiento, techo y
    /// antirrebote siguen siendo los de producción.
    nonisolated static var statsAIReply: Bool { hasArg("-uitest-stats-ai-reply") }

    /// `-uitest-seed-ant-spellings`: siembra encima del perfil dos grafías de la misma tienda en compras pequeñas
    /// (`AppBootstrapper.seedAntSpellings`), para ver la unión de los gastos hormiga Pro con IA.
    nonisolated static var seedAntSpellings: Bool { hasArg("-uitest-seed-ant-spellings") }

    /// `-uitest-bank-email`: «Correo del banco» (2.3) sin servidor ni nube. Enseña la fila de Ajustes aunque los datos no
    /// estén en la nube y la pantalla contesta con una dirección fija (`BankEmailModel`), sin red. La decisión de la fila
    /// la prueban los unit tests de `BankEmailEntryLogic`, sin el seam. `-uitest-bank-email-gmail-code` añade el código de
    /// Gmail ya recibido. Solo DEBUG (inerte en release vía `hasArg`).
    nonisolated static var bankEmailFake: Bool { hasArg("-uitest-bank-email") }
    /// `-uitest-seed-s2-changes`: Netflix que subió de precio y Spotify que dejó de cobrarse (lote S2 de pagos
    /// recurrentes, `DevSeedRecurringChanges`). Aditivo al perfil.
    nonisolated static var seedRecurringChanges: Bool { hasArg("-uitest-seed-s2-changes") }

    /// `-uitest-seed-suscripcion-anual`: una suscripción de S/ 120 al año, con nota y avisos (`DevSeedSuscripcionAnual`).
    /// Aditivo al perfil.
    nonisolated static var seedSuscripcionAnual: Bool { hasArg("-uitest-seed-suscripcion-anual") }

    nonisolated static var bankEmailFakeGmailCode: Bool { hasArg("-uitest-bank-email-gmail-code") }
    /// Aviso del banco (2.3): finge el estado del permiso de notificaciones al terminar la guía de reenvío.
    /// `-uitest-bank-email-notify-ask` = iOS aún no preguntó (sale el aviso propio); `-uitest-bank-email-notify-granted` =
    /// ya concedido (no sale). Con el seam, «Avisarme» no llama al permiso real. Solo DEBUG.
    nonisolated static var bankEmailNotifyPermission: AvisoBancoPush.EstadoPermiso? {
        if hasArg("-uitest-bank-email-notify-ask") { return .sinPreguntar }
        if hasArg("-uitest-bank-email-notify-granted") { return .concedido }
        return nil
    }
    /// `-uitest-bank-email-gmail-link`: con `-uitest-bank-email`, el enlace de confirmación de Gmail ya recibido (la forma
    /// que tiene el correo de Gmail desde 2025: sin código). `-uitest-bank-email-gmail-link-after N`: llega en la búsqueda
    /// número N, para ver «Buscando…» y «Todavía no llegó» antes. `-uitest-bank-email-search-fails`: la búsqueda falla.
    nonisolated static var bankEmailFakeGmailLink: Bool { hasArg("-uitest-bank-email-gmail-link") }
    nonisolated static var bankEmailFakeGmailLinkAfter: Int? {
        guard bankEmailFake, UserDefaults.standard.object(forKey: "uitest-bank-email-gmail-link-after") != nil else { return nil }
        return UserDefaults.standard.integer(forKey: "uitest-bank-email-gmail-link-after")
    }
    nonisolated static var bankEmailFakeSearchFails: Bool { hasArg("-uitest-bank-email-search-fails") }

    /// `-uitest-ai-chat-ready`: el chat de Yala IA ya tiene su consentimiento y su onboarding vistos, así que
    /// tocar la entrada abre el chat directo (`YalaAIOnboardingLogic.nextScreen` → `.chat`). Lo usa el XCUITest de
    /// la columna de Yala IA en iPad: solo monta la vista, no envía nada.
    nonisolated static var aiChatReady: Bool { hasArg("-uitest-ai-chat-ready") }

    /// `-uitest-ai-cloud-explore`: Yala IA lee «cuenta en la nube y camino ampliado encendido» al decidir si pregunta N1
    /// y si enseña su fila en Privacidad de la IA (`YalaIAChatRouting.cloudExploreAvailableNow`). **Finge la ENTRADA, no
    /// la decisión**: si sale N1 y qué hace cada respuesta lo decide `YalaIAChatRouteLogic`. No toca el modo guardado ni
    /// el flag, y sin sesión la pregunta sale por el camino de siempre. Solo DEBUG.
    nonisolated static var fakeAICloudExplore: Bool { hasArg("-uitest-ai-cloud-explore") }

    /// `-uitest-chat-links`: la conversación de hoy que guarda `-uitest-chat-conversation` trae en la respuesta dos
    /// enlaces markdown, uno a yala-app.pe y otro a otro dominio, para probar que solo el primero se puede tocar.
    nonisolated static var chatLinks: Bool { hasArg("-uitest-chat-links") }

    /// `-uitest-chat-conversation`: deja guardada una conversación de hoy (una pregunta y su respuesta) donde el chat
    /// la lee al abrirse. Sin red no hay forma de conversar en un XCUITest, y hace falta una conversación para
    /// probar que redimensionar la ventana con Yala IA abierto no la pierde.
    nonisolated static var chatConversation: Bool { hasArg("-uitest-chat-conversation") }

    /// `-uitest-chat-suggestions`: el chat vacío enseña tres sugerencias fijas en vez de pedirlas al LLM. Sin red las
    /// sugerencias fallan, y con el fallo la caja de escribir se apaga: así el XCUITest y las capturas del chat vacío
    /// no dependen de la red.
    nonisolated static var chatSuggestions: Bool { hasArg("-uitest-chat-suggestions") }

    /// `-uitest-network-offline`: `NetworkMonitor` dice «sin conexión» y no escucha a la red real (decisión 42 de 2.3,
    /// Yala IA sin conexión). Finge la ENTRADA: qué dicen el chat y el muro de Pro lo deciden `ChatAvailabilityLogic`
    /// y `ProGateOfflineLogic`. Solo DEBUG.
    nonisolated static var networkOffline: Bool { hasArg("-uitest-network-offline") }

    /// `-uitest-chat-draft`: el chat abre con un mensaje del asistente que propone dos registros —uno completo y otro
    /// sin subcategoría— resueltos contra los datos sembrados. Sin red Yala IA no propone nada, y hace falta una card
    /// en pantalla para capturar y probar su diseño.
    nonisolated static var chatDraft: Bool { hasArg("-uitest-chat-draft") }

    /// Valor de `-uitest-chat-reply <pizza>`: enviar en el chat no llama a la red. El mensaje del usuario entra en el
    /// hilo, el indicador de «pensando» se ve un momento y Yala IA contesta con lo que diga el perfil, resuelto contra
    /// los datos sembrados (`pizza`: un gasto completo «Pizza», 280 en la divisa principal, Restaurantes, hoy). Existe
    /// para la demo grabada del chat (`DemoIAPizzaUITests`): `-uitest-chat-draft` abre con la respuesta ya puesta, y el
    /// vídeo tiene que ver escribir y contestar.
    nonisolated static var chatReply: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-chat-reply", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-voice-result <one|incomplete|two|trial-used-up>`: el registro por voz no graba ni llama a la red.
    /// La hoja abre escuchando sin pedir el micro y, al tocar Listo, «entiende» lo que diga el perfil, resuelto contra los
    /// datos sembrados (`one`: un gasto completo · `incomplete`: sin subcategoría · `two`: dos gastos completos ·
    /// `trial-used-up`: el gateway contesta que el cupo de prueba de voz se agotó). Sin red no
    /// hay transcripción, y hacen falta borradores en pantalla para capturar y probar «Lo entendido».
    nonisolated static var voiceResult: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-voice-result", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-voice-live` (card tjws): junto a `-uitest-voice-result`, la hoja de voz pinta la onda con un nivel de
    /// mentira y la frase en vivo con un texto fijo que aparece palabra a palabra, sin micro ni reconocedor (el simulador
    /// no trae los modelos de voz).
    nonisolated static var voiceLivePreview: Bool {
        #if DEBUG
        return isActive && ProcessInfo.processInfo.arguments.contains("-uitest-voice-live")
        #else
        return false
        #endif
    }

    /// Valor de `-uitest-image-result <one|incomplete|two|partial|none|trial-used-up|busy|daily-limit|pages|pages-trial|many>`: el registro por imagen no abre
    /// Fotos ni llama a la red (`trial-used-up`: el gateway contesta que el cupo de prueba de fotos se agotó; `busy` y
    /// `daily-limit`: un 429 por ráfaga o por el cupo del día). «Fotos» usa los recibos de ejemplo de la práctica guiada y la hoja «lee» lo que diga el perfil,
    /// resuelto contra los datos sembrados (`one`: un gasto · `incomplete`: sin subcategoría · `two`: dos fotos, un gasto
    /// cada una · `partial`: dos fotos y la segunda falla · `none`: ninguna trae importe · `pages`: un gasto distinto por
    /// página de PDF · `pages-trial`: la primera página se lee y en las demás se acaba el cupo de prueba · `many`: siete movimientos en cuatro días, dos sin categoría, para la hoja de varios). El selector de Fotos es de
    /// otro proceso y en el simulador el servicio no contesta: sin esto no hay lectura que capturar ni probar.
    nonisolated static var imageResult: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-image-result", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-receipt-split <perfil>`: «Desde un recibo» de Grupos lee sin red (card «repartir un recibo con IA», 2.3).
    /// `cusco`: cinco líneas de una cena con Ana y Beto y un servicio · `trial`: la prueba de fotos agotada. La foto la
    /// «elige» Fotos con el recibo de ejemplo. Nil si falta.
    nonisolated static var receiptSplitProfile: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-receipt-split", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-image-file <ruta>`: con `-uitest-image-result one`, la foto que «elige» Fotos es este fichero en
    /// vez del recibo de ejemplo de la práctica guiada. Lo pasa el molde de la ficha de la App Store
    /// (`ficha-app-store/`) con el recibo de cada idioma, para que la foto que se «lee» diga lo mismo que la hoja: los
    /// recibos de ejemplo traducidos siguen siendo de Lima y en soles. Nil si falta.
    nonisolated static var imageFile: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-image-file", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-receipt-drop <unreadable|readable|pdf3|pdf3-locked>`: en cuanto la ventana queda libre, suelta un
    /// recibo por el camino real del `onDrop` (`ReceiptDropHandler.handle`). `unreadable`: un «PDF» que no lo es ·
    /// `readable`: el recibo de ejemplo como imagen · `pdf3`: un extracto ficticio de tres páginas · `pdf3-locked`: el mismo
    /// con la contraseña «1234» (con `-uitest-image-result` para que la hoja «lea» sin red). El arrastre entre apps no se puede
    /// conducir desde XCUITest; esto prueba todo lo que hay detrás de soltar.
    nonisolated static var receiptDrop: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-receipt-drop", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-invite-onboarding`: presenta el cover de GroupInviteOnboarding directo
    /// (sin CKShare real — no funciona en sim). Combinar con `-uitest-join-phase` para
    /// congelar la fase del GroupJoinIntentTracker y testear cada step determinista.
    nonisolated static var startAtInviteOnboarding: Bool { hasArg("-uitest-invite-onboarding") }

    /// `-uitest-invite-branded` (con `-uitest-invite-onboarding`): la hoja recibe la marca de un enlace real —«Depa
    /// Miraflores», «Lucía te invita», Ana y Beto— para ver la tarjeta del grupo (L12-17) y «Ya estás en «X»» (L12-18) sin
    /// pasar por el enlace.
    nonisolated static var inviteBranded: Bool { hasArg("-uitest-invite-branded") }

    /// `-uitest-opening-balance-prompt`: al abrir Miembros sale la pregunta que sigue a aceptar a alguien («¿Carla ya
    /// tenía cuentas pendientes con el grupo?», L19-2). Aceptar de verdad pide el servidor, que en el simulador no está.
    nonisolated static var openingBalancePrompt: Bool { hasArg("-uitest-opening-balance-prompt") }

    /// `-uitest-invitee-admin` (con el perfil `grupos-invitado`): «Tú» entra como ADMIN del grupo sin ser su dueño (Ana
    /// sigue siéndolo). Es el caso de la card yd2w: cualquier admin gestiona los saldos iniciales, no solo el dueño.
    nonisolated static var inviteeIsAdmin: Bool { hasArg("-uitest-invitee-admin") }

    /// `-uitest-invitee-frozen` (con el perfil `grupos-invitado`): «Viaje a Cusco» nace CONGELADO por la migración —
    /// `movedToBackendAt` puesto y fuera del canal backend—, como lo ve en producción un miembro que aún no volvió a entrar.
    /// Solo pone la ENTRADA: el freeze lo sigue decidiendo `GroupFreezeLogic.isFrozen`. Existe para el XCUITest de la
    /// card jqgy: en un grupo congelado, «Saldos iniciales» se ve pero no deja guardar.
    nonisolated static var inviteeGroupFrozen: Bool { hasArg("-uitest-invitee-frozen") }

    /// `-uitest-opening-balance-legacy-pair`: en `grupos-invitado`, dos saldos iniciales de la MISMA pareja y moneda (Beto
    /// le debe a Ana), como los que quedaron de antes de la regla «uno por pareja». Para el XCUITest de la pregunta de
    /// «Reemplazar» al añadir (hallazgo h-ccbb43d7c5, lote A de 2.3.1): tiene que nombrar los dos.
    nonisolated static var openingBalanceLegacyPair: Bool { hasArg("-uitest-opening-balance-legacy-pair") }

    /// Valor de `-uitest-opening-balance-server-rejection <código>` (`yala_opening_balance_not_admin|…_locked|
    /// …_group_closed`): al abrir un grupo, deja en el buzón ese rechazo del servidor como si acabara de volver de una
    /// subida (card 6n1o). Solo pone la ENTRADA: el código pasa por `OpeningBalanceServerRejectionLogic` y el aviso,
    /// por el mismo camino que en producción. El servidor de verdad no está en el simulador.
    nonisolated static var openingBalanceServerRejectionSlug: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-opening-balance-server-rejection", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-join-phase <waitingForZone|creatingMember|pendingApproval|active|failed>`:
    /// congela la fase del tracker para los XCUI del onboarding de invitación.
    nonisolated static var joinPhaseOverride: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-join-phase", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-join-soft-timeout <segundos>`: acorta el soft-timeout del
    /// onboarding de invitación (default 20s) para no dormir en los XCUI.
    var joinSoftTimeoutOverride: TimeInterval? {
        #if DEBUG
        guard Self.isActive,
              let raw = Self.parseValue(after: "-uitest-join-soft-timeout", from: ProcessInfo.processInfo.arguments)
        else { return nil }
        return TimeInterval(raw)
        #else
        return nil
        #endif
    }

    /// `-uitest-seed-desync`: siembra un set MÍNIMO y determinista de transacciones
    /// "desincronizadas" (categoría income con monto NEGATIVO y categoría expense con
    /// monto POSITIVO) para el XCUI de clasificación income/expense por CATEGORÍA
    /// (fix `8347a776`/`13f2cbb0`). Excluyente con `-uitest-seed <perfil>`: el test lo
    /// lanza SIN perfil para no contaminar los totales. Ver `DevSeedTransactions.createDesyncFixtures`.
    nonisolated static var seedDesync: Bool { hasArg("-uitest-seed-desync") }

    /// `-uitest-seed-settlement-amount-change`: una liquidación que Ana me pagó, aprobada a «Banco QA» por 25, cuyo importe
    /// pasa después a 30 como lo deja una edición remota (`DevSeedSettlementAmountChange`). Deja en el Inbox el aviso de
    /// importe cambiado (`settlement-amount-edited-after-approval-leaves-the-bank-stale`).
    nonisolated static var seedSettlementAmountChange: Bool { hasArg("-uitest-seed-settlement-amount-change") }

    /// `-uitest-seed-group-split-lines`: el caso Pía de Grupos B (`DevSeedGroupSplitLines`). En «Pía y yo», Pía paga
    /// «Recarga Sip» S/ 510 y es todo tuyo; el puente real deja tu parte en «Grupos» y un borrador en la Bandeja que pide
    /// la categoría. Con la cuenta Sip para partirlo en recarga 500 + comisión 10.
    nonisolated static var seedGroupSplitLines: Bool { hasArg("-uitest-seed-group-split-lines") }

    /// `-uitest-seed-reusar-grupo`: gastos de grupo en Registros para «Reusar» (`DevSeedReusarGrupo`): «Jurpi» con uno que
    /// pagaste tú y otro que pagó Pía, más uno de un grupo archivado y otro de un grupo del que saliste.
    nonisolated static var seedReusarGrupo: Bool { hasArg("-uitest-seed-reusar-grupo") }

    /// `-uitest-group-created-sheet`: al cargar la pestaña Grupos, abre la hoja «está listo» (UX 2.2 · L12-10) del primer
    /// grupo, como si acabara de crearse. Crear un grupo exige el backend y el simulador no tiene sesión real; el
    /// cableado del formulario con la hoja lo fija `UXAudit22Lote12y13WiringTests`.
    nonisolated static var presentGroupCreatedSheet: Bool { hasArg("-uitest-group-created-sheet") }

    /// `-uitest-seed-pending-settlement`: con el perfil `grupos`, Ana apunta en «Viaje a Cusco» que me pagó S/ 50 y queda
    /// pendiente de que yo lo confirme (UX 2.2 · L13-2). La app iOS crea los pagos ya confirmados; uno pendiente solo
    /// llega de otro dispositivo.
    nonisolated static var seedPendingSettlement: Bool { hasArg("-uitest-seed-pending-settlement") }

    /// `-uitest-seed-pending-settlement-already-settled`: con `-uitest-seed-pending-settlement`, Ana ya saldó en soles con
    /// otro pago, confirmado. Su pago de S/ 50 por confirmar ya no cabe en la deuda: «Sí, lo recibí» avisa antes de
    /// confirmarlo (Grupos 2.3, pago por confirmar, opción B).
    nonisolated static var seedPendingSettlementAlreadySettled: Bool {
        hasArg("-uitest-seed-pending-settlement-already-settled")
    }

    /// `-uitest-seed-group-sale`: con el perfil `grupos`, un grupo más, «Ventas con Ana», con una venta tuya a Ana de S/ 50
    /// ya puenteada (por cobrar) y el pago de Ana de S/ 50 por confirmar, que la cobra entera (Grupos B · card 10).
    nonisolated static var seedGroupSale: Bool { hasArg("-uitest-seed-group-sale") }
    /// La descripción de esa venta y el nombre de su grupo.
    nonisolated static let seededGroupSaleName = "Venta de bici"
    nonisolated static let seededSaleGroupName = "Ventas con Ana"

    /// `-uitest-seed-group-cross-debts`: con el perfil `grupos`, dos grupos más (mejoras necesarias 2.3 · lote 06).
    /// «Piso compartido», con «Menos pagos» apagado: debes S/ 40 a Ana y Beto te debe S/ 30 (pagó 10 de 40), y tu nombre
    /// es «Lucía», no «Tú», para ver dónde la app lo cambia. Y «Grupo sin gastos», recién creado y sin nada apuntado.
    nonisolated static var seedGroupCrossDebts: Bool { hasArg("-uitest-seed-group-cross-debts") }
    nonisolated static let seededCrossDebtsGroupName = "Piso compartido"
    /// `-uitest-seed-group-cross-debts-simplified`: con la semilla de arriba, «Piso compartido» con «Menos pagos»
    /// ENCENDIDO (lote chico de 2.3, decisión 36): juntadas quedan Beto → Ana S/ 70 y tú → Ana S/ 10, distintas de las de
    /// cada par (tú → Ana 40, Beto → Ana 40, Beto → tú 30), así que Saldos enseña la línea al pie.
    nonisolated static var seedGroupCrossDebtsSimplified: Bool { hasArg("-uitest-seed-group-cross-debts-simplified") }
    nonisolated static let seededEmptyGroupName = "Grupo sin gastos"
    /// `-uitest-seed-group-cuentas-claras`: con el perfil `grupos`, «Cena saldada», un grupo en cero con gastos y pagos
    /// (mascota Yala IA, punto 22: «Cuentas claras»).
    nonisolated static var seedGroupCuentasClaras: Bool { hasArg("-uitest-seed-group-cuentas-claras") }
    nonisolated static let seededCuentasClarasGroupName = "Cena saldada"
    /// `-uitest-seed-person-loans` (préstamos con personas, 2.4): con el perfil `grupos`, Diego como persona «sin grupo»
    /// (el grupo de dos oculto, `isPerson`) con un gasto sin grupo de S/ 85 que pagaste tú a medias: te debe S/ 42.50, el
    /// resto del desglose del criterio 3. No siembra ningún préstamo: los crea la prueba desde la ficha.
    nonisolated static var seedPersonLoans: Bool { hasArg("-uitest-seed-person-loans") }
    nonisolated static let seededLoanPersonName = "Diego"
    /// `-uitest-seed-person-loans-flujo` (YAL-126), junto a la anterior: además, los préstamos de Diego y el plan de flujo
    /// de caja ya creados (`DevSeedPrestamosFlujo`).
    nonisolated static var seedPersonLoansFlujo: Bool { hasArg("-uitest-seed-person-loans-flujo") }

    /// `-uitest-scheduled-due-today`: añade al seed UN pago planificado «una sola vez» que vence
    /// HOY (`DevSeedScheduledPayments.dueTodayName`). Los 8 del fixture base se reparten por el
    /// mes y `min(day, 28)` capa los días 29-31, así que NINGUNO vence hoy de forma garantizada.
    ///
    /// Por qué existe: el escenario de vencimiento se alcanzaba solo eligiendo «Una sola vez» en
    /// el segmentado de Recurrencia, y los `Picker` segmentados NO se enumeran en el árbol de
    /// accesibilidad de `snapshot_ui` ⇒ el QA por referencia de elemento no podía llegar. Este
    /// seam produce el mismo estado sin la interacción imposible.
    ///
    /// Es ADITIVO y apagado por defecto a propósito: el pago que vence hoy encabeza la lista, y
    /// `ScheduledPaymentSkipUITests` opera sobre el `firstMatch` de las filas.
    nonisolated static var scheduledDueToday: Bool { hasArg("-uitest-scheduled-due-today") }

    /// `-uitest-process-due-scheduled`: tras la siembra, procesa los pagos planificados vencidos como el arranque real
    /// (paso 4 de `AppBootstrapper.bootstrap`, que bajo `-uitest` no corre) y deja su borrador en la Bandeja. Con
    /// `-uitest-scheduled-due-today`, el de «Recibo vence hoy». Aparte de ese seam a propósito: Estadísticas cuenta el pago
    /// que vence hoy como «por pagar», y procesarlo siempre lo retiraría (lote P1, ticket
    /// `scheduled-due-draft-cannot-be-reached-in-uitest`).
    nonisolated static var processDueScheduled: Bool { hasArg("-uitest-process-due-scheduled") }

    /// `-uitest-scheduled-seed-day <N>`: siembra los pagos planificados como si hoy fuera el día `N` del mes
    /// EN CURSO (recortado a su longitud: `31` es siempre el último día). Solo mueve el «hoy» de
    /// `DevSeedScheduledPayments` —sus fechas y su `createdAt`—; la app sigue mirando el reloj real, así que
    /// «Este mes» es el mismo mes. Existe para reproducir sin esperar a fin de mes el rojo de
    /// `scheduled-payment-skip-uitests-fail-at-the-end-of-the-month`: sembrando del 29 en adelante, «Este mes»
    /// se quedaba vacío. Nil si falta o no es un número.
    nonisolated static var scheduledSeedToday: Date? {
        #if DEBUG
        guard isActive,
              let raw = parseValue(after: "-uitest-scheduled-seed-day", from: ProcessInfo.processInfo.arguments),
              let day = Int(raw)
        else { return nil }
        return seedDate(dayOfCurrentMonth: day, now: .now)
        #else
        return nil
        #endif
    }

    /// Pure-logic de `scheduledSeedToday`: mediodía del día `day` del mes de `now`, recortado a `1...longitud`.
    /// Mediodía y no medianoche: una fecha a medianoche cae en la frontera cerrada de `DateInterval`.
    nonisolated static func seedDate(dayOfCurrentMonth day: Int, now: Date, calendar: Calendar = .current) -> Date? {
        guard let monthLength = calendar.range(of: .day, in: .month, for: now)?.count else { return nil }
        var comps = calendar.dateComponents([.year, .month], from: now)
        comps.day = min(max(day, 1), monthLength)
        comps.hour = 12
        return calendar.date(from: comps)
    }

    /// `-uitest-fail-wipe`: hace que los borrados LANCEN antes de tocar nada, dejando los datos
    /// intactos. Es la superficie que faltaba para ver en pantalla las ramas de FALLO que en producción
    /// son mudas.
    ///
    /// **Cubre TRES caminos, y desde el 2026-09-11 por un solo sitio.** `wipeAllUserData` lo consulta
    /// aparte; los otros dos lo heredan de `DataWipeService.deleteLocalGroupsRows`, el escritor común
    /// del dominio Grupos: «Empiezo de cero» (`wipeLocalGroupsDomain` → canario `freshStartWipeFailed`
    /// + alert) y **el desasociar del paso 10** (`CloudSessionSignOut.purgeGroupsDomainForDetach` →
    /// canario `groupsDetachPurgeFailed` + su propio aviso). Ese tercero estuvo fuera hasta entonces:
    /// el seam se repetía en cada llamador en vez de vivir en el escritor, así que el camino que no se
    /// acordó de copiarlo se quedó sin forma de verse en pantalla.
    ///
    /// NO simula un wipe a medias: lanza ANTES del primer borrado, así que el estado observable
    /// tras el fallo es «todo sigue ahí», que es exactamente el caso que el alert debe cubrir.
    /// Un wipe parcial es otro escenario y este seam no lo representa.
    ///
    /// **Gateado por `isReady` a propósito, y esto es lo que lo hace utilizable:** `-uitest-reset`
    /// limpia el estado llamando al MISMO `wipeAllUserData` desde `applyUITestHooksEarly`, en
    /// `YalaApp.init()`. Sin el gate, combinar los dos seams hacía fallar el reset del ARRANQUE —
    /// y su `catch` solo imprime, así que el test habría corrido sobre un estado sucio en
    /// silencio. `markReady()` corre al final del bootstrap (`applyUITestSeed`), después del
    /// reset y antes de que nadie pueda tocar «Empiezo de cero» ⇒ separa los dos casos exactos.
    @MainActor
    static var shouldFailWipeNow: Bool {
        hasArg("-uitest-fail-wipe") && shared.isReady
    }

    /// Valor de `-uitest-transactions-saved <n>`: los registros que la persona ya lleva guardados
    /// (`transactionsSavedCount`). Alimenta el respaldo del permiso de notificaciones y los hitos; desde el 2026-11-23 ya no
    /// decide qué se ve al guardar (la pantalla de éxito sale siempre).
    nonisolated static var transactionsSavedCount: Int? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-transactions-saved", from: ProcessInfo.processInfo.arguments).flatMap(Int.init)
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-seed <perfil>` (ej. "realista", "pesado", "dead-pointer"). Nil si ausente.
    /// `dead-pointer` siembra UNA TX personal cuyo puntero de grupo no resuelve — AC (c) de
    /// `qa_groups-tx-fantasma-al-borrar-gasto-de-grupo`. Ver `DevSeedTransactions.createDeadPointerFixture`.
    nonisolated static var seedProfile: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseSeedProfile(from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Pure-logic: extrae el valor que sigue a `-uitest-seed`. Nil si ausente, si es el
    /// último token, o si el siguiente token es otro flag (`-...`). Separado para test.
    nonisolated static func parseSeedProfile(from args: [String]) -> String? {
        parseValue(after: "-uitest-seed", from: args)
    }

    /// Valor de `-uitest-seed-foreign-account <ISO>`: siembra una cuenta en esa divisa con gasto e
    /// ingreso, para el estado de partida que necesita toda la familia FX — **una divisa AUSENTE de
    /// la fila de tasas del día**. Ver `DevSeedForeignCurrencyAccount`.
    ///
    /// Existe porque a ese estado no se llegaba por ninguna de las dos vías: el selector de Moneda
    /// del formulario de cuenta es un `NavigationLink` y no responde a los taps sintéticos de la
    /// automatización (medido el 2026-09-08, cuatro técnicas; el otro `NavigationLink` del mismo
    /// formulario tampoco abre, así que va con el patrón y no es un bug de la app), y el seed crea
    /// PEN + USD sembrando tasas de PEN/EUR/USD — multi-divisa, pero nunca una divisa fuera de la
    /// fila, que es el único estado en el que este módulo falla.
    ///
    /// Es **ADITIVO** al perfil y ortogonal a él: se aplica después de `-uitest-seed <perfil>` y
    /// también funciona a solas (siembra las categorías que le falten). Aditivo y apagado por
    /// defecto a propósito — la cuenta añade filas con tasa aproximada, y encenderlas siempre le
    /// pondría «≈» a los totales de toda la suite, que es justo el control negativo que hoy
    /// sostiene los tickets de FX.
    nonisolated static var foreignAccountCurrency: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-seed-foreign-account", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-seed-chat-sealed-rate <ISO>`: siembra UNA fila **envenenada por el chat
    /// viejo** —monto convertido correcto, `exchangeRate` sellado a 1,0— que es el corpus que el
    /// barrido `fxOneToOneRepairSweep.v2` cura en el sitio. Ver `DevSeedChatSealedRate`.
    ///
    /// Es el caso CONTRARIO al de `foreignAccountCurrency`, y por eso son dos args y no uno: aquél
    /// siembra filas sanas-pero-aproximadas (tasa buena, flag encendido) y éste una fila con la
    /// tasa falsa y el flag apagado, que es lo que la deja fuera del reparador de arranque.
    ///
    /// **El veredicto necesita dos arranques**: el que siembra deja la fila envenenada (el barrido
    /// ya había corrido sobre un store vacío) y el siguiente, sin `-uitest-reset`, la cura. El seed
    /// es idempotente para que ese segundo arranque no plante una fila nueva al lado de la curada.
    nonisolated static var chatSealedRateCurrency: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-seed-chat-sealed-rate", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Valor de `-uitest-seed-group-bridge-fx <ISO>`: siembra un gasto de grupo bridgeado cuyas dos
    /// patas tienen **coberturas de tasa distintas** —la real exacta, la de préstamo provisional—,
    /// que es el escenario de `bridge-de-grupos-pierde-la-marca-de-sus-patas`.
    /// Ver `DevSeedGroupBridgeFXLegs`.
    ///
    /// No se llega a él con los otros seeds: `GroupTransactionBridge` crea las dos patas con la
    /// misma divisa y la misma fecha, así que **nacen con el mismo flag**; la asimetría solo
    /// aparece después (aprobar un draft tarde, el reparador por cola, o editar la pata real).
    nonisolated static var groupBridgeFXCurrency: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-seed-group-bridge-fx", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-deeplink <target>`: simula un deeplink externo a un tab al arranque
    /// (panel/statistics/records/planning/budgets/groups/inbox/scheduledPayments/categories).
    /// Ejercita el wiring de routing a tabs ocultos (bug review-deeplinks).
    /// `-uitest-budget-alert-tap <nombre>`: finge el TOQUE en la alerta de ese presupuesto (UX 2.2 · L9-5). El simulador
    /// no deja a Yala mostrar notificaciones, así que se entra por el mismo `NotificationService.routeTap` que el toque.
    nonisolated static var budgetAlertTapName: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-budget-alert-tap", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-scheduled-alert-tap <nombre>`: finge el TOQUE en el recordatorio de ese pago planificado (UX 2.2 ·
    /// L10-13). Entra por el mismo `NotificationService.routeTap` que el toque real.
    nonisolated static var scheduledAlertTapName: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-scheduled-alert-tap", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-account-alert-tap <nombre>`: finge el TOQUE en el aviso de pago de esa tarjeta (UX 2.2 · L10-14).
    nonisolated static var accountAlertTapName: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-account-alert-tap", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-inbox-removal-delay-seconds <N>`: alarga la espera entre quitar una fila de la Bandeja y borrarla o
    /// descartarla de verdad (400 ms). Un XCUITest tarda más que eso entre dos gestos, y la carrera de dos borrados
    /// seguidos (card f8rj, crash de TestFlight 2.2 (2)) solo se recorre si el segundo cae dentro de la espera del
    /// primero. Solo cambia CUÁNTO espera, no qué decide nadie.
    nonisolated static var inboxRemovalDelaySeconds: Double? {
        #if DEBUG
        guard isActive, let raw = parseValue(after: "-uitest-inbox-removal-delay-seconds", from: ProcessInfo.processInfo.arguments),
              let seconds = Double(raw), seconds > 0
        else { return nil }
        return seconds
        #else
        return nil
        #endif
    }

    /// `-uitest-undo-notice-seconds <N>`: alarga el aviso con «Deshacer» (y con él el plazo de los borrados que esperan).
    /// En iOS 27 un XCUITest tarda más de los 5 s reales en borrar un segundo registro, y «dos borrados seguidos» no se
    /// podía recorrer. Solo cambia CUÁNTO dura, no qué decide nadie.
    nonisolated static var undoNoticeSeconds: Double? {
        #if DEBUG
        guard isActive, let raw = parseValue(after: "-uitest-undo-notice-seconds", from: ProcessInfo.processInfo.arguments),
              let seconds = Double(raw), seconds > 0
        else { return nil }
        return seconds
        #else
        return nil
        #endif
    }

    /// `-uitest-records-load-fails`: la lectura de los movimientos de Registros y Estadísticas falla siempre
    /// (`DetailContainerViewModel.loadData`). Finge el ENTORNO —un almacén que no se deja leer, que el simulador no
    /// reproduce—; qué enseña la lista con eso lo decide `RecordsListStateLogic`, sin seam (decisión 78 de 2.3).
    nonisolated static var recordsLoadFails: Bool {
        #if DEBUG
        return isActive && ProcessInfo.processInfo.arguments.contains("-uitest-records-load-fails")
        #else
        return false
        #endif
    }

    /// `-uitest-metas-load-fails`: la lectura de las metas y sus cuentas falla siempre (`MetasServicio.tablasDelAlmacen`).
    /// Finge un almacén que no se deja leer; la lista de Metas enseña el error con «Reintentar» (YAL-130).
    nonisolated static var metasLoadFails: Bool {
        #if DEBUG
        return isActive && ProcessInfo.processInfo.arguments.contains("-uitest-metas-load-fails")
        #else
        return false
        #endif
    }

    /// El error que lanza la lectura fingida de `recordsLoadFails` (y de `metasLoadFails`).
    struct SimulatedLoadFailure: Error {}

    /// `-uitest-skeleton-fade-seconds <N>`: alarga el fundido del esqueleto a los datos (card C1). A 0,25 s un XCUITest
    /// no llega a mirar el árbol de accesibilidad mientras dura; alargado, puede contar las copias de un botón a mitad del
    /// fundido. Solo cambia CUÁNTO dura, no qué decide nadie.
    nonisolated static var skeletonFadeSeconds: Double? {
        #if DEBUG
        guard isActive, let raw = parseValue(after: "-uitest-skeleton-fade-seconds", from: ProcessInfo.processInfo.arguments),
              let seconds = Double(raw), seconds > 0
        else { return nil }
        return seconds
        #else
        return nil
        #endif
    }

    /// `-uitest-stats-calculation-delay-seconds <N>`: alarga la espera antes de la pasada de Estadísticas (G1 de la
    /// decisión 28). Con los datos de un XCUITest la pasada dura décimas y el esqueleto no llega a verse; alargada, el
    /// test puede comprobar que la pestaña respondió al toque antes de tener cifras. Solo cambia CUÁNTO se espera.
    nonisolated static var statisticsCalculationDelaySeconds: Double? {
        #if DEBUG
        guard isActive,
              let raw = parseValue(after: "-uitest-stats-calculation-delay-seconds", from: ProcessInfo.processInfo.arguments),
              let seconds = Double(raw), seconds > 0
        else { return nil }
        return seconds
        #else
        return nil
        #endif
    }

    nonisolated static var deeplinkTarget: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-deeplink", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// `-uitest-deeplink-url <url>`: a diferencia de `-uitest-deeplink <target>` (que
    /// mapea un target BARE a un tab POST-seed vía `uitestDeeplinkDestination`), esta URL
    /// COMPLETA entra PRE-init por `AppBootstrapper.handleIncomingURL(_:)` → el intent se
    /// DIFIERE al DeferredIntentBuffer y se re-emite en el drain (bootstrap paso 20),
    /// ejercitando el defer→drain REAL de un deep link en cold launch (fix `ba8513e5`).
    /// Soporta el token `seeded-first` en el path (`yala://groups/seeded-first`), que el
    /// hook sustituye por el id del primer grupo sembrado (persistido en `seededGroupIDKey`).
    nonisolated static var deeplinkURL: String? {
        #if DEBUG
        guard isActive else { return nil }
        return parseValue(after: "-uitest-deeplink-url", from: ProcessInfo.processInfo.arguments)
        #else
        return nil
        #endif
    }

    /// Key en `UserDefaults.standard` donde `DevSeedGroups.create` publica el
    /// `SplitGroup.id.uuidString` del primer grupo sembrado, para que el hook de
    /// `-uitest-deeplink-url` resuelva el token `seeded-first` a un id real en una
    /// corrida posterior (patrón de 2 launches del XCUI de deep link en cold launch).
    nonisolated static let seededGroupIDKey = "uitest.seededGroupID"

    /// Pure-logic: extrae el valor que sigue a `flag`. Nil si ausente, si es el último
    /// token, o si el siguiente token es otro flag (`-...`). Separado para test.
    nonisolated static func parseValue(after flag: String, from args: [String]) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        let value = args[i + 1]
        return value.hasPrefix("-") ? nil : value
    }

    /// `-uitest-seed-marketing`: la semilla `ficha` para material público de lanzamiento. Los grupos son los de casa
    /// («Depa compartido», «Almuerzos de la oficina») en vez de los viajes, y el presupuesto de mascota no lleva nombre
    /// propio. Ver `DevSeedGroups.FichaCasa`.
    nonisolated static var marketingSeed: Bool { hasArg("-uitest-seed-marketing") }

    /// `-uitest-expenses-only`: con `-uitest-reset`, arranca en modo «Solo gastos» (sin pasar por Ajustes). Lo usa
    /// `ExpensesOnlyHeroesUITests` (auditoría «Solo gastos», 2026-10-26).
    nonisolated static var expensesOnly: Bool { hasArg("-uitest-expenses-only") }

    nonisolated private static func hasArg(_ flag: String) -> Bool {
        #if DEBUG
        return isActive && ProcessInfo.processInfo.arguments.contains(flag)
        #else
        return false
        #endif
    }

    // MARK: - Readiness (observado por ContentView)

    /// Flip a true cuando bootstrap + seed terminan. Los XCUITests esperan a que
    /// el root exponga `uitest_ready` antes de interactuar (evita sleeps frágiles).
    private(set) var isReady = false

    func markReady() { isReady = true }

    /// accessibilityIdentifier del root: "" en release / sin uitest, "uitest_loading"
    /// mientras arranca, "uitest_ready" cuando todo está listo.
    var rootIdentifier: String {
        guard Self.isActive else { return "" }
        return isReady ? "uitest_ready" : "uitest_loading"
    }

    // MARK: - Ciclo de vida (diagnóstico de un rojo que solo sale en el CI, card 5xj4)

    /// Lo que puede rehacer un formulario a medias mientras Yala está en segundo plano. Un XCUITest lo lee del marcador
    /// `uitest_lifecycle` (`UITestLifecycleMarker`) antes de salir de Yala y al volver, y lo cita en su mensaje de fallo:
    /// así la nocturna dice si iOS mató el proceso (otro `pid`), descartó la escena (`escenas`), desmontó la barra de
    /// pestañas (`shell`) o rehízo el formulario sin nada de eso (`formularios`). Solo cuenta con `-uitest`.
    enum LifecycleEvent {
        case sceneConnected, sceneDisconnected, shellUnmounted, freshForm
    }

    private(set) var lifecycleSceneConnects = 0
    private(set) var lifecycleSceneDisconnects = 0
    private(set) var lifecycleShellUnmounts = 0
    private(set) var lifecycleFreshForms = 0
    @ObservationIgnored private var lifecycleObservers: [NSObjectProtocol] = []

    func noteLifecycle(_ event: LifecycleEvent) {
        guard Self.isActive else { return }
        switch event {
        case .sceneConnected: lifecycleSceneConnects += 1
        case .sceneDisconnected: lifecycleSceneDisconnects += 1
        case .shellUnmounted: lifecycleShellUnmounts += 1
        case .freshForm: lifecycleFreshForms += 1
        }
        traceLifecycle(String(describing: event))
    }

    /// Los últimos sucesos, en orden, con las hojas presentadas en ese instante (`d=`): pestaña elegida, fase de la
    /// escena, hoja que se cierra. Los contadores dicen QUÉ se rehízo; la traza, después de QUÉ.
    private(set) var lifecycleTrace: [String] = []

    /// `-uitest-rebuild-form-on-return`: al volver Yala a primer plano, la hoja de «Nuevo registro» rehace su contenido
    /// (`.id` nuevo) sin cerrarse, como lo hizo el runner del CI de una a tres veces por noche (card «Nuevo registro a
    /// medias vuelve vacío», 2026-11-04). Hace determinista lo que en el CI salía por azar: el formulario rehecho tiene
    /// que retomar lo escrito (`NewRecordDraft`).
    nonisolated static var rebuildsFormOnReturn: Bool { hasArg("-uitest-rebuild-form-on-return") }

    /// Sube cada vez que Yala vuelve a primer plano con `-uitest-rebuild-form-on-return`. Siempre 0 fuera de los tests.
    private(set) var formRebuildToken = 0

    func traceLifecycle(_ event: @autoclosure () -> String) {
        guard Self.isActive else { return }
        lifecycleTrace.append("\(event()) d=\(ModalPresentationProbe.presentationDepth(in: nil))")
        if lifecycleTrace.count > 14 { lifecycleTrace.removeFirst(lifecycleTrace.count - 14) }
    }

    /// `pid=… escenas=+…/-… shell=… formularios=… · traza: …`: el valor del marcador.
    var lifecycleSummary: String {
        "pid=\(ProcessInfo.processInfo.processIdentifier) escenas=+\(lifecycleSceneConnects)/-\(lifecycleSceneDisconnects)"
            + " shell=\(lifecycleShellUnmounts) formularios=\(lifecycleFreshForms)"
            + " · traza: \(lifecycleTrace.joined(separator: ", "))"
    }
}
