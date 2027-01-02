//
//  AppPreferences.swift
//  Yala
//
//  @Observable service con acceso tipado a todas las preferencias persistentes del app.
//  Reemplaza @AppStorage raw strings dispersos en ~30 views por una fuente única tipada.
//
//  Uso:
//      struct MiVista: View {
//          @Environment(AppPreferences.self) private var appPreferences
//
//          var body: some View {
//              Text("Moneda: \(appPreferences.defaultCurrencyCode.rawValue)")
//              Button("Toggle AI") { appPreferences.chatAssistantEnabled.toggle() }
//          }
//      }
//
//  Arquitectura:
//  - Stored properties en el body (único lugar que `@Observable` rastrea).
//  - `didSet` por property: persiste a UserDefaults (+ PreferenceSyncService si es synced),
//    con guard oldValue != newValue para evitar loop con el observer externo.
//  - Init carga TODAS las properties desde UserDefaults ANTES de registrar observers.
//  - Observer de `UserDefaults.didChangeNotification` + `NSUbiquitousKeyValueStore` →
//    `loadFromDefaults()` diferencial (solo asigna si el valor cambió) evitando
//    re-renders innecesarios cuando cambian keys ajenas.
//  - **CARGAR NO ESCRIBE**: `loadFromDefaults()` levanta `isLoadingFromDefaults` y los tres
//    `persist*` se vuelven no-op mientras dura. Sin eso, este objeto es un mirror que RELEE y
//    RE-ESCRIBE lo leído — el porqué completo está en el docblock de `loadFromDefaults`.
//  - Captura `[weak self]` en closures del observer + `deinit` remueve observers.
//
//  Este mirror NO es un mecanismo de sincronización, y conviene no confundirlo con uno: quien
//  escriba una key `synced: true` por fuera (`UserDefaults.set` directo, otro mirror) tiene que
//  publicar ÉL a `PreferenceSyncService` — ver `loadFromDefaults`.
//
//  Backwards compatibility: los callsites legacy con `@AppStorage` siguen funcionando
//  porque leen/escriben a los mismos UserDefaults keys. Ambas rutas conviven sin migración
//  de datos.
//

import Foundation
import SwiftUI

// MARK: - CurrencyDisplayFormat

/// Formato de visualización de la moneda: símbolo ("$") vs código ISO ("USD").
enum CurrencyDisplayFormat: String, CaseIterable, Sendable {
    case code
    case symbol

    /// La etiqueta de una moneda con esta preferencia: «S/» con `.symbol`, «PEN» con `.code`.
    func label(for code: String) -> String {
        switch self {
        case .symbol: return CurrencyCode.symbol(for: code)
        case .code: return code
        }
    }
}

// MARK: - AppPreferences

@Observable
@MainActor
final class AppPreferences {

    // MARK: - Dependencies

    private let defaults: UserDefaults
    /// Si este almacén es el que refleja `PreferenceSyncService` (`local`, que es `.standard`). Solo entonces se
    /// publica una preferencia sincronizada: publicar escribe ADEMÁS en `.standard` y en iCloud KV, y desde un
    /// `AppPreferences` con otro almacén eso planta en el teléfono un valor que nadie eligió. En la app el almacén es
    /// siempre `.standard` y nada cambia; lo pagaban los tests con almacén aislado, que dejaban «solo gastos»,
    /// «incluir gastos de grupo» o la divisa en el `UserDefaults` real del simulador para las suites de después
    /// (ticket `records-summary-approximate-mark-fails-only-alongside-group-suites`).
    private let publishesToSync: Bool

    /// Verdadero SOLO mientras corre `loadFromDefaults()`. Es lo que hace que cargar no escriba;
    /// el porqué —y por qué un `guard oldValue != nuevo` no basta— está en su docblock.
    ///
    /// Su único riesgo es FUGARSE: si cubriera el `init` entero, las migraciones de `:826-855`
    /// dejarían de persistir sus centinelas, correrían en cada arranque y todo quedaría en VERDE.
    /// De ahí el `defer` y el call-site único, y de ahí que el pin lleve un caso dedicado a la
    /// revocación de consent de `aiTogglesRemovedV2`.
    @ObservationIgnored
    private var isLoadingFromDefaults = false

    /// Observer tokens. Marcados `nonisolated(unsafe)` porque (1) se asignan solo durante
    /// `registerObservers()` en MainActor, (2) se leen solo en deinit (nonisolated por
    /// default en Swift 6) — no hay concurrencia real entre ambas operaciones.
    @ObservationIgnored
    nonisolated(unsafe) private var didChangeToken: NSObjectProtocol?
    @ObservationIgnored
    nonisolated(unsafe) private var iKVChangeToken: NSObjectProtocol?

    // MARK: - Currency & Format

    /// Sin divisa guardada, la de la región del dispositivo: la misma que los widgets y el conversor
    /// (`CurrencyDefaults.preferred`, card 2jj6). Antes, soles.
    var defaultCurrencyCode: CurrencyCode = CurrencyDefaults.preferred(storedRaw: nil) {
        didSet {
            guard oldValue != defaultCurrencyCode else { return }
            persistString(defaultCurrencyCode.rawValue, forKey: Keys.defaultCurrencyCode, synced: true)
        }
    }

    /// Comma-separated list of currency codes (e.g. "USD,EUR").
    var secondaryCurrencies: [String] = [] {
        didSet {
            guard oldValue != secondaryCurrencies else { return }
            persistString(secondaryCurrencies.joined(separator: ","), forKey: Keys.secondaryCurrencies, synced: true)
        }
    }

    var currencyDisplayFormat: CurrencyDisplayFormat = .symbol {
        didSet {
            guard oldValue != currencyDisplayFormat else { return }
            persistString(currencyDisplayFormat.rawValue, forKey: Keys.currencyDisplayFormat, synced: true)
        }
    }

    var decimalPlaces: Int = 2 {
        didSet {
            guard oldValue != decimalPlaces else { return }
            persistInt(decimalPlaces, forKey: Keys.decimalPlaces, synced: true)
        }
    }

    // MARK: - Identity

    var userName: String = "Usuario" {
        didSet {
            guard oldValue != userName else { return }
            persistString(userName, forKey: Keys.userName, synced: true)
        }
    }

    /// El nombre con que el Panel titula al bajar («Panel de <nombre>»), o `nil` si no hay nombre de la persona: vacío o
    /// el de relleno («Usuario» guardado en español en cualquier idioma, o el «Usuario/User» del idioma). Sin nombre, el
    /// título es el de la pestaña a secas; antes salía «Usuario's Panel» en inglés y «Usuarioさんの…» en japonés (barrido
    /// final de 2.3.1, H3). No cambia el valor guardado: solo cómo se lee. El nombre se usa entero, como antes.
    nonisolated static func panelTitleName(userName: String, placeholders: Set<String>) -> String? {
        let trimmed = userName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !placeholders.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return nil }
        return userName
    }

    var userAlias: String = "" {
        didSet {
            guard oldValue != userAlias else { return }
            persistString(userAlias, forKey: Keys.userAlias, synced: false)
        }
    }

    var userProfileIcon: String = "" {
        didSet {
            guard oldValue != userProfileIcon else { return }
            persistString(userProfileIcon, forKey: Keys.userProfileIcon, synced: true)
        }
    }

    /// La personalización del perfil (2026-11-18): tipo de avatar, emoji, color del avatar y fondo de la tarjeta, un JSON
    /// corto que se lee y se escribe con `ProfileStyleLogic`. El símbolo sigue en `userProfileIcon`. "" = el de siempre.
    var userProfileStyle: String = "" {
        didSet {
            guard oldValue != userProfileStyle else { return }
            persistString(userProfileStyle, forKey: Keys.userProfileStyle, synced: true)
        }
    }

    var colorfulIcons: Bool = true {
        didSet {
            guard oldValue != colorfulIcons else { return }
            persistBool(colorfulIcons, forKey: Keys.colorfulIcons, synced: true)
        }
    }

    // MARK: - Session / Period

    var defaultPeriod: DetailPeriod = .thisMonth {
        didSet {
            guard oldValue != defaultPeriod else { return }
            if !isLoadingFromDefaults { DefaultPeriodStorage.writePayCycle(defaultPeriod, to: defaults, synced: publishesToSync) }
            persistString(DefaultPeriodStorage.compatible(defaultPeriod).rawValue, forKey: Keys.defaultPeriod, synced: true)
        }
    }

    var firstWeekday: FirstWeekday = .monday {
        didSet {
            guard oldValue != firstWeekday else { return }
            persistInt(firstWeekday.rawValue, forKey: Keys.firstWeekday, synced: true)
        }
    }

    /// Pipe-separated list of account names in sort order.
    /// NOTE: el separador es `|` porque los nombres de cuenta pueden llevar comas legítimamente
    /// («Ahorros, casa») y nunca pipes, así que es a prueba de colisiones. (Este docblock citaba
    /// unos call-sites `@AppStorage("accountsSortOrderNames")` y un
    /// `PanelViewModel.ensureAccountsSortOrderConsistency` que ya no existen: hoy todos los
    /// consumidores van por esta property y el helper vive en `PanelView`.)
    var accountsSortOrderNames: [String] = [] {
        didSet {
            guard oldValue != accountsSortOrderNames else { return }
            persistString(accountsSortOrderNames.joined(separator: "|"), forKey: Keys.accountsSortOrderNames, synced: true)
        }
    }

    /// Pipe-separated list of tag names in sort order. Viaja en la cuenta desde YAL-871, como el de las cuentas.
    /// NOTE: pipe (`|`) chosen for the same reason as `accountsSortOrderNames` — tag names may
    /// legitimately contain commas (e.g. "Comida, casa") but never pipes, so this separator is
    /// collision-safe. Legacy comma-separated data is read transparently in the load path below.
    var tagsSortOrderNames: [String] = [] {
        didSet {
            guard oldValue != tagsSortOrderNames else { return }
            persistString(tagsSortOrderNames.joined(separator: "|"), forKey: Keys.tagsSortOrderNames, synced: true)
            // Ordenar ya lo sube: `TagOrderUpload` no tiene que repetirlo. Sin sesión en la nube no salió nada y le toca a él.
            if publishesToSync, !isLoadingFromDefaults {
                TagOrderUpload.noteOrderSaved(defaults: defaults, sent: PreferenceSyncService.shared.canPublish)
            }
        }
    }

    /// JSON serializado de `TabBarConfiguration`.
    var tabConfigJSON: String = "" {
        didSet {
            guard oldValue != tabConfigJSON else { return }
            persistString(tabConfigJSON, forKey: Keys.tabConfigJSON, synced: false)
        }
    }

    // MARK: - Widget / Trend

    var showVariations: Bool = true {
        didSet {
            guard oldValue != showVariations else { return }
            persistBool(showVariations, forKey: Keys.showVariations, synced: true)
            // Los widgets la leen del App Group. Solo con el almacén real (`publishesToSync`): un test con su almacén
            // aislado no escribe en el App Group del simulador. Va también durante `loadFromDefaults` (a propósito: así
            // llega a los widgets un cambio de otro dispositivo), así que un seam que la registre como efímera la
            // dejaría escrita en el App Group: hoy no la registra ninguno (`UITestEphemeralDefaults`).
            if publishesToSync { WidgetDataCache.mirrorShowVariations(showVariations) }
        }
    }

    var showWidgetHints: Bool = true {
        didSet {
            guard oldValue != showWidgetHints else { return }
            persistInsightsToggle(showWidgetHints, .showWidgetHints)
        }
    }

    // MARK: - Mascota Yala IA (pieza 1 de la construcción, card YAL-447)

    /// «Mostrar a Yala IA»: la maestra. Apagada, la mascota no sale en ningún sitio y el (i) vuelve al de siempre. Las cuatro
    /// viajan en la cuenta desde YAL-883, como «Mostrar ayudas»: la web hace caso. Quién la lee: `muestraMascota(en:)`
    /// (`DesignSystem/Mascota/`).
    var mascotaVisible: Bool = true {
        didSet {
            guard oldValue != mascotaVisible else { return }
            persistInsightsToggle(mascotaVisible, .mascotaVisible)
        }
    }

    /// La mascota en pantallas vacías, carga lenta y errores.
    var mascotaEnVacios: Bool = true {
        didSet {
            guard oldValue != mascotaEnVacios else { return }
            persistInsightsToggle(mascotaEnVacios, .mascotaEnVacios)
        }
    }

    /// La mascota en presupuestos, estadísticas e hitos.
    var mascotaEnPresupuestos: Bool = true {
        didSet {
            guard oldValue != mascotaEnPresupuestos else { return }
            persistInsightsToggle(mascotaEnPresupuestos, .mascotaEnPresupuestos)
        }
    }

    /// La mascota en Grupos.
    var mascotaEnGrupos: Bool = true {
        didSet {
            guard oldValue != mascotaEnGrupos else { return }
            persistInsightsToggle(mascotaEnGrupos, .mascotaEnGrupos)
        }
    }

    /// «Ver proyectado» en la gráfica de Tendencias y del Panel (card «Flujo proyectado en Tendencias y Panel»,
    /// respuesta 9A): una sola clave para las dos pantallas, recordada en este dispositivo. Apagada por defecto.
    var showsProjectedFlow: Bool = false {
        didSet {
            guard oldValue != showsProjectedFlow else { return }
            persistBool(showsProjectedFlow, forKey: Keys.showsProjectedFlow, synced: false)
        }
    }

    /// La vista de Pagos planificados (Lista, Línea de tiempo o Calendario), recordada en este dispositivo (encargo del
    /// 24-nov-2026: hasta entonces vivía en el ViewModel y se perdía al salir de la pantalla).
    var scheduledPaymentsViewMode: PaymentsViewMode = .list {
        didSet {
            guard oldValue != scheduledPaymentsViewMode else { return }
            persistString(scheduledPaymentsViewMode.rawValue, forKey: Keys.scheduledPaymentsViewMode, synced: false)
        }
    }

    var averageLineMode: Int = 1 {
        didSet {
            guard oldValue != averageLineMode else { return }
            persistInt(averageLineMode, forKey: Keys.averageLineMode, synced: true)
        }
    }

    // MARK: - Voice / Image / AI

    // DEPRECATED v2.0.x — removed in remove-ai-toggles refactor. Storage retained
    // for cross-device KV during transition; new code must not read these.
    var voiceInputEnabled: Bool = false {
        didSet {
            guard oldValue != voiceInputEnabled else { return }
            persistBool(voiceInputEnabled, forKey: Keys.voiceInputEnabled, synced: false)
        }
    }

    var voiceLanguage: VoiceLanguage = .system {
        didSet {
            guard oldValue != voiceLanguage else { return }
            persistString(voiceLanguage.rawValue, forKey: Keys.voiceLanguage, synced: true)
        }
    }

    // DEPRECATED v2.0.x — see voiceInputEnabled.
    var imageInputEnabled: Bool = false {
        didSet {
            guard oldValue != imageInputEnabled else { return }
            persistBool(imageInputEnabled, forKey: Keys.imageInputEnabled, synced: false)
        }
    }

    var aiDataConsentAccepted: Bool = false {
        didSet {
            guard oldValue != aiDataConsentAccepted else { return }
            persistBool(aiDataConsentAccepted, forKey: Keys.aiDataConsentAccepted, synced: false)
        }
    }

    /// Qué texto del permiso de voz y foto aceptó la persona (`AIConsentRevision.processing`). La versión 1 (21-nov-2026)
    /// dice que con la foto viajan también los nombres de las cuentas y las reglas de captura; con la 0, en iCloud privado
    /// la foto no los manda (decisión 1 de Jürgen). La 2 (31-dic-2026) añade los nombres de las personas de una boleta
    /// (`AIConsentRevision.receiptNames`). Lo escribe quien acepta el permiso.
    var aiDataConsentVersion: Int = 0 {
        didSet {
            guard oldValue != aiDataConsentVersion else { return }
            persistInt(aiDataConsentVersion, forKey: Keys.aiDataConsentVersion, synced: false)
        }
    }

    /// Hasta qué versión del permiso de voz y foto se le volvió a preguntar a quien aceptó una anterior (una vez por
    /// versión; «Ahora no» también cuenta).
    var aiDataConsentAskedVersion: Int = 0 {
        didSet {
            guard oldValue != aiDataConsentAskedVersion else { return }
            persistInt(aiDataConsentAskedVersion, forKey: Keys.aiDataConsentAskedVersion, synced: false)
        }
    }

    /// El permiso de voz y foto aceptado con el texto vigente.
    var hasCurrentAIDataConsent: Bool {
        aiDataConsentAccepted && aiDataConsentVersion >= AIConsentRevision.processing
    }

    var aiInsightsConsentAccepted: Bool = false {
        didSet {
            guard oldValue != aiInsightsConsentAccepted else { return }
            persistBool(aiInsightsConsentAccepted, forKey: Keys.aiInsightsConsentAccepted, synced: false)
        }
    }

    /// Qué texto del permiso de Estadísticas aceptó la persona (`AIConsentRevision`). El permiso era un `Bool` y el texto
    /// cambió el 2026-11-06 (nombres de las compras pequeñas y la regla de la nube): quien aceptó el anterior tiene 0 y se
    /// le vuelve a pedir para lo que el texto nuevo añade (decisión A de Jürgen). Lo escribe quien acepta el permiso.
    var aiInsightsConsentVersion: Int = 0 {
        didSet {
            guard oldValue != aiInsightsConsentVersion else { return }
            persistInt(aiInsightsConsentVersion, forKey: Keys.aiInsightsConsentVersion, synced: false)
        }
    }

    /// Cuántas veces salió la línea de «por qué» de una cuenta elegida sola al leer una captura
    /// (`CuentaSolaAlLeer.muestraPorque`): tres por persona y luego solo la estrella. De este aparato, sin sincronizar.
    var cuentaSolaPorqueVeces: Int = 0 {
        didSet {
            guard oldValue != cuentaSolaPorqueVeces else { return }
            persistInt(cuentaSolaPorqueVeces, forKey: Keys.cuentaSolaPorqueVeces, synced: false)
        }
    }

    /// El permiso de Estadísticas aceptado con el texto vigente.
    var hasCurrentAIInsightsConsent: Bool {
        aiInsightsConsentAccepted && aiInsightsConsentVersion >= AIConsentRevision.insights
    }

    // DEPRECATED v2.0.x — feature toggle se acopla al consent. Ver `acceptAIInsightsConsent()`.
    var aiInsightsEnabled: Bool = false {
        didSet {
            guard oldValue != aiInsightsEnabled else { return }
            persistBool(aiInsightsEnabled, forKey: Keys.aiInsightsEnabled, synced: false)
        }
    }

    /// Acepta el consent de Insights AI. Mantiene compat con callers legacy
    /// que aún escriben `aiInsightsEnabled = true` durante la transición.
    func acceptAIInsightsConsent() {
        aiInsightsConsentAccepted = true
        aiInsightsConsentVersion = AIConsentRevision.insights
        aiInsightsEnabled = true
    }

    var aiChatConsentAccepted: Bool = false {
        didSet {
            guard oldValue != aiChatConsentAccepted else { return }
            persistBool(aiChatConsentAccepted, forKey: Keys.aiChatConsentAccepted, synced: false)
        }
    }

    /// La respuesta al texto N1 de Yala IA en la nube (`YalaIACloudExploreConsent`); `nil` = aún no se preguntó. Los
    /// permisos de IA viajan con la cuenta por `AIConsentAccountSync`, nunca por `synced: true`. La lee `YalaIAChatRouting` por `YalaIACloudExploreConsentStore`, sobre la misma key.
    var aiCloudExploreConsent: YalaIACloudExploreConsent? = nil {
        didSet {
            guard oldValue != aiCloudExploreConsent, !isLoadingFromDefaults else { return }
            YalaIACloudExploreConsentStore.write(aiCloudExploreConsent, defaults)
        }
    }

    // DEPRECATED v2.0.x — feature toggle redundante con consent. Storage retained.
    var chatAssistantEnabled: Bool = false {
        didSet {
            guard oldValue != chatAssistantEnabled else { return }
            persistBool(chatAssistantEnabled, forKey: Keys.chatAssistantEnabled, synced: false)
        }
    }

    var chatFABVisible: Bool = true {
        didSet {
            guard oldValue != chatFABVisible else { return }
            persistBool(chatFABVisible, forKey: Keys.chatFABVisible, synced: false)
        }
    }

    var cashFlowAIEnabled: Bool = false {
        didSet {
            guard oldValue != cashFlowAIEnabled else { return }
            persistBool(cashFlowAIEnabled, forKey: Keys.cashFlowAIEnabled, synced: false)
        }
    }

    var insightsTone: InsightTone = .normal {
        didSet {
            guard oldValue != insightsTone else { return }
            persistString(insightsTone.rawValue, forKey: Keys.insightsTone, synced: true)
        }
    }

    var insightsFocus: InsightFocus = .balanced {
        didSet {
            guard oldValue != insightsFocus else { return }
            persistString(insightsFocus.rawValue, forKey: Keys.insightsFocus, synced: true)
        }
    }

    var autoFocusField: AutoFocusField = .none {
        didSet {
            guard oldValue != autoFocusField else { return }
            persistString(autoFocusField.rawValue, forKey: Keys.autoFocusField, synced: true)
        }
    }

    // MARK: - Budgets / Alerts

    var budgetsHideInactive: Bool = false {
        didSet {
            guard oldValue != budgetsHideInactive else { return }
            persistBool(budgetsHideInactive, forKey: Keys.budgetsHideInactive, synced: false)
        }
    }

    var budgetAlertsEnabled: Bool = false {
        didSet {
            guard oldValue != budgetAlertsEnabled else { return }
            persistBool(budgetAlertsEnabled, forKey: Keys.budgetAlertsEnabled, synced: true)
        }
    }

    // MARK: - A0-Bridge: Group Visibility Toggles

    /// Si OFF: el feed de Records oculta TX bridgeadas (`splitExpenseID/splitSettlementID != nil`).
    /// Default: ON. Persistencia synced (CloudKit cross-device).
    var includeGroupTransactionsInFeed: Bool = true {
        didSet {
            guard oldValue != includeGroupTransactionsInFeed else { return }
            persistBool(includeGroupTransactionsInFeed, forKey: Keys.includeGroupTransactionsInFeed, synced: true)
        }
    }

    /// Si OFF: el "Total" agregado del Panel suma solo `Account where !isSystemAccount`.
    /// Las cuentas sistema siguen apareciendo en el carrusel pero no se cuentan en el total.
    /// Default: ON. Persistencia synced.
    var includeGroupsInPanelTotal: Bool = true {
        didSet {
            guard oldValue != includeGroupsInPanelTotal else { return }
            persistBool(includeGroupsInPanelTotal, forKey: Keys.includeGroupsInPanelTotal, synced: true)
        }
    }

    /// Si OFF: estadísticas (Insights, Cash Flow, etc.) excluyen TX bridgeadas.
    /// Subcategorías sistema (`isAnySystem`) siempre excluidas de Top categorías/subcategorías
    /// independientemente de este toggle. Default: ON. Persistencia synced.
    var includeGroupTransactionsInStats: Bool = true {
        didSet {
            guard oldValue != includeGroupTransactionsInStats else { return }
            persistBool(includeGroupTransactionsInStats, forKey: Keys.includeGroupTransactionsInStats, synced: true)
        }
    }

    /// Toggle global per-user del bridge `SplitExpense ↔ TransactionItem`.
    /// Si ON (default): cuando el current user paga un gasto de grupo (Caso A) o
    /// liquida (Caso C), el bridge crea TX real en cuenta personal + TX virtual
    /// sistema. Si OFF: solo TX virtual, con alert post-save opcional para crear
    /// draft Inbox que aprueba creación TX real bajo demanda.
    /// Override per-grupo en `GroupBridgePreference` solo restringe (nunca habilita
    /// contra global=OFF). Resolver SSOT: `BridgeResolverLogic.computeEffective(...)`.
    var bridgeGroupExpensesToPersonalAccounts: Bool = true {
        didSet {
            guard oldValue != bridgeGroupExpensesToPersonalAccounts else { return }
            persistBool(
                bridgeGroupExpensesToPersonalAccounts,
                forKey: Keys.bridgeGroupExpensesToPersonalAccounts,
                synced: true
            )
        }
    }

    /// Recordatorio amable de liquidación pendiente: un nudge al DEUDOR cuando una deuda de grupo
    /// lleva semanas sin moverse (`GroupSettlementReminderService`).
    ///
    /// **Default OFF a propósito.** Es el único aviso de la app que habla de dinero que le debes a
    /// otra persona, y encenderlo sin pedirlo convertiría una actualización en un cobro sorpresa.
    /// Se enciende desde Ajustes → Notificaciones, igual que `budgetAlertsEnabled`.
    ///
    /// Apagarlo NO apaga el resto de avisos de Grupos, que dependen del `NotificationItem` `.groups`.
    /// La relación no es simétrica: el maestro de Grupos sí manda sobre este nudge.
    var groupSettlementRemindersEnabled: Bool = false {
        didSet {
            guard oldValue != groupSettlementRemindersEnabled else { return }
            persistBool(groupSettlementRemindersEnabled, forKey: Keys.groupSettlementRemindersEnabled, synced: true)
        }
    }

    // MARK: - UI Feature Flags

    var showSiriTip: Bool = true {
        didSet {
            guard oldValue != showSiriTip else { return }
            persistBool(showSiriTip, forKey: Keys.showSiriTip, synced: false)
        }
    }

    /// Estas dos son las que destaparon el LAVADO (2026-08-05): son las keys que el seam
    /// `-uitest-skip-onboarding` pone en el dominio VOLÁTIL de `UserDefaults`
    /// (`UITestEphemeralDefaults`), y seguían apareciendo en el plist del contenedor tras un launch
    /// `-uitest` porque `loadFromDefaults` re-persistía lo que acababa de leer.
    ///
    /// Llevaron durante unas horas un segundo guard propio («si el store ya dice eso, no hay nada
    /// que persistir»). Ya no lo llevan, y quitarlo es deliberado: el mecanismo general
    /// (`isLoadingFromDefaults`) las cubre y es estrictamente más fuerte —cubre el `init` Y la
    /// recarga por notificación, y las 70 properties, no dos—, y sobre todo **un guard local dejaba
    /// al pin sin caer con el mutante**: borrar el mecanismo general habría dejado
    /// `cargarPreferencias_noReescribeLoQueYaDiceElStore` en verde justo sobre las dos keys que
    /// nombra. Un cinturón que oculta el fallo del mecanismo es peor que no llevarlo.
    var hasCompletedOnboarding: Bool = false {
        didSet {
            guard oldValue != hasCompletedOnboarding else { return }
            persistBool(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding, synced: false)
        }
    }

    /// Welcome Chooser pre-onboarding (A4). Per-device (no synced) — cada device pregunta
    /// una vez al user. Se setea SOLO tras tap consciente en una de las 3 cards (no en
    /// dismissals programáticos por race con CKShare).
    /// La otra mitad del seam de onboarding — ver `hasCompletedOnboarding`.
    var hasShownWelcomeChooser: Bool = false {
        didSet {
            guard oldValue != hasShownWelcomeChooser else { return }
            persistBool(hasShownWelcomeChooser, forKey: Keys.hasShownWelcomeChooser, synced: false)
        }
    }

    /// Onboarding del chat de Yala AI (4 pasos). Per-device (no synced) — cada device
    /// muestra una vez al user. Se setea con tap consciente en CTA Step 4 ("Empezar a
    /// chatear") o "Saltar" topRight. NO se setea con "X" topLeft (interrupción
    /// accidental → reaparece en próxima apertura del chat).
    var hasShownYalaAIOnboarding: Bool = false {
        didSet {
            guard oldValue != hasShownYalaAIOnboarding else { return }
            persistBool(hasShownYalaAIOnboarding, forKey: Keys.hasShownYalaAIOnboarding, synced: false)
        }
    }

    /// Onboarding informativo de la sección Grupos (3 steps). Per-device (no synced) —
    /// cada device muestra una vez al user. Se setea con tap consciente en CTA Step 3
    /// ("Ir a Grupos") o "Saltar" topRight, y con la SEGUNDA "X": la primera la aplaza
    /// (`groupsOnboardingPostponedOnce`) y vuelve en la siguiente entrada a Grupos; la segunda
    /// la da por vista (decisión de Jürgen, 2026-11-06, opción B).
    var hasShownGroupsOnboarding: Bool = false {
        didSet {
            guard oldValue != hasShownGroupsOnboarding else { return }
            persistBool(hasShownGroupsOnboarding, forKey: Keys.hasShownGroupsOnboarding, synced: false)
        }
    }

    /// La bienvenida de Grupos ya se cerró UNA vez con la X: vuelve una vez más y la siguiente X la da por vista
    /// (`GroupsOnboardingLogic.closeOutcome`). Per-device, como `hasShownGroupsOnboarding`.
    var groupsOnboardingPostponedOnce: Bool = false {
        didSet {
            guard oldValue != groupsOnboardingPostponedOnce else { return }
            persistBool(groupsOnboardingPostponedOnce, forKey: Keys.groupsOnboardingPostponedOnce, synced: false)
        }
    }

    /// Coach mark del saldo al tipo de cambio actual ("Tu saldo se mueve solo").
    /// Per-device — discovery local, no propaga via NSUbiquitousKeyValueStore.
    /// Solo se setea una vez que el coach mark se mostró y fue descartado o
    /// completado por el usuario.
    var hasSeenTodayFXCoachMark: Bool = false {
        didSet {
            guard oldValue != hasSeenTodayFXCoachMark else { return }
            persistBool(hasSeenTodayFXCoachMark, forKey: Keys.hasSeenTodayFXCoachMark, synced: false)
        }
    }

    var lastSeenAppVersion: String = "" {
        didSet {
            guard oldValue != lastSeenAppVersion else { return }
            persistString(lastSeenAppVersion, forKey: Keys.lastSeenAppVersion, synced: false)
        }
    }

    /// Acceso tipado; `SessionState.isExpensesOnlyMode` sigue siendo el autor de la
    /// propagación a App Group + Widget — ambos paths conviven sin conflicto.
    var expensesOnlyMode: Bool = false {
        didSet {
            guard oldValue != expensesOnlyMode else { return }
            persistBool(expensesOnlyMode, forKey: Keys.expensesOnlyMode, synced: true)
        }
    }

    // MARK: - One-Off Tours

    var hasSeenSettingsTour: Bool = false {
        didSet {
            guard oldValue != hasSeenSettingsTour else { return }
            persistBool(hasSeenSettingsTour, forKey: Keys.hasSeenSettingsTour, synced: false)
        }
    }

    var hasSeenCashFlowSetupTour: Bool = false {
        didSet {
            guard oldValue != hasSeenCashFlowSetupTour else { return }
            persistBool(hasSeenCashFlowSetupTour, forKey: Keys.hasSeenCashFlowSetupTour, synced: false)
        }
    }

    var hasSeenCashFlowTableTour: Bool = false {
        didSet {
            guard oldValue != hasSeenCashFlowTableTour else { return }
            persistBool(hasSeenCashFlowTableTour, forKey: Keys.hasSeenCashFlowTableTour, synced: false)
        }
    }

    var hasSeenGroupsNotificationPrompt: Bool = false {
        didSet {
            guard oldValue != hasSeenGroupsNotificationPrompt else { return }
            persistBool(hasSeenGroupsNotificationPrompt, forKey: Keys.hasSeenGroupsNotificationPrompt, synced: false)
        }
    }

    // MARK: - Insights Section Visibility

    /// Qué enseña el Resumen de Estadísticas (YAL-875), la mascota y los textos de ayuda (YAL-883). Viaja en la cuenta: los otros
    /// teléfonos y la web hacen caso.
    private func persistInsightsToggle(_ value: Bool, _ key: PrefSyncKey) {
        persistBool(value, forKey: key.rawValue, synced: true)
        // Cambiarlo ya lo sube. Sin sesión en la nube no salió nada y le toca a `InsightsVisibilityUpload`.
        if publishesToSync, !isLoadingFromDefaults {
            InsightsVisibilityUpload.note(key, defaults: defaults, resolved: PreferenceSyncService.shared.canPublish)
        }
    }

    var insightsShowQuickStats: Bool = true {
        didSet {
            guard oldValue != insightsShowQuickStats else { return }
            persistInsightsToggle(insightsShowQuickStats, .insightsShowQuickStats)
        }
    }

    var insightsShowPendingPayments: Bool = true {
        didSet {
            guard oldValue != insightsShowPendingPayments else { return }
            persistInsightsToggle(insightsShowPendingPayments, .insightsShowPendingPayments)
        }
    }

    var insightsShowSubscriptions: Bool = true {
        didSet {
            guard oldValue != insightsShowSubscriptions else { return }
            persistInsightsToggle(insightsShowSubscriptions, .insightsShowSubscriptions)
        }
    }

    var insightsShowBudgetsAtRisk: Bool = true {
        didSet {
            guard oldValue != insightsShowBudgetsAtRisk else { return }
            persistInsightsToggle(insightsShowBudgetsAtRisk, .insightsShowBudgetsAtRisk)
        }
    }

    var insightsShowWeekday: Bool = true {
        didSet {
            guard oldValue != insightsShowWeekday else { return }
            persistInsightsToggle(insightsShowWeekday, .insightsShowWeekday)
        }
    }

    var insightsShowNature: Bool = true {
        didSet {
            guard oldValue != insightsShowNature else { return }
            persistInsightsToggle(insightsShowNature, .insightsShowNature)
        }
    }

    var insightsShowTexts: Bool = true {
        didSet {
            guard oldValue != insightsShowTexts else { return }
            persistInsightsToggle(insightsShowTexts, .insightsShowTexts)
        }
    }

    // MARK: - Panel Sections
    //
    // Comma-separated [WidgetType.rawValue] for order/hidden per section.
    // `panelSectionsHidden` holds PanelSectionKind rawValues. `panelPrefsMigratedV2`
    // is a per-device flag; the other seven sync via iCloud KV.

    var panelTendenciasOrder: [String] = [] {
        didSet {
            guard oldValue != panelTendenciasOrder else { return }
            persistString(panelTendenciasOrder.joined(separator: ","), forKey: Keys.panelTendenciasOrder, synced: true)
        }
    }

    var panelTendenciasHidden: [String] = [] {
        didSet {
            guard oldValue != panelTendenciasHidden else { return }
            persistString(panelTendenciasHidden.joined(separator: ","), forKey: Keys.panelTendenciasHidden, synced: true)
        }
    }

    var panelDistribucionOrder: [String] = [] {
        didSet {
            guard oldValue != panelDistribucionOrder else { return }
            persistString(panelDistribucionOrder.joined(separator: ","), forKey: Keys.panelDistribucionOrder, synced: true)
        }
    }

    var panelDistribucionHidden: [String] = [] {
        didSet {
            guard oldValue != panelDistribucionHidden else { return }
            persistString(panelDistribucionHidden.joined(separator: ","), forKey: Keys.panelDistribucionHidden, synced: true)
        }
    }

    var panelPlanificacionOrder: [String] = [] {
        didSet {
            guard oldValue != panelPlanificacionOrder else { return }
            persistString(panelPlanificacionOrder.joined(separator: ","), forKey: Keys.panelPlanificacionOrder, synced: true)
        }
    }

    var panelPlanificacionHidden: [String] = [] {
        didSet {
            guard oldValue != panelPlanificacionHidden else { return }
            persistString(panelPlanificacionHidden.joined(separator: ","), forKey: Keys.panelPlanificacionHidden, synced: true)
        }
    }

    /// Qué cuentas suman en «Tu dinero hoy», la cifra chica del hero del Panel (2026-11-16). Solo guarda las que la persona
    /// cambió respecto al valor de su tipo; se lee y se escribe con `PanelMoneyScopeLogic`. "" = nada cambiado.
    var panelMoneyAccountOverrides: String = "" {
        didSet {
            guard oldValue != panelMoneyAccountOverrides else { return }
            persistString(panelMoneyAccountOverrides, forKey: Keys.panelMoneyAccountOverrides, synced: true)
        }
    }

    /// El diseño de la tarjeta de cada cuenta del carrusel «Tus finanzas» (2026-11-16). Solo guarda las cuentas que la
    /// persona cambió; se lee y se escribe con `CardDesignLogic`. "" = todas con su diseño por defecto.
    var accountCardDesigns: String = "" {
        didSet {
            guard oldValue != accountCardDesigns else { return }
            persistString(accountCardDesigns, forKey: Keys.accountCardDesigns, synced: true)
        }
    }

    var panelSectionsHidden: [String] = [] {
        didSet {
            guard oldValue != panelSectionsHidden else { return }
            persistString(panelSectionsHidden.joined(separator: ","), forKey: Keys.panelSectionsHidden, synced: true)
        }
    }

    /// User-defined order for the global Panel section list (excluding anchored
    /// sections `accounts` and `health`, which always render first). Empty
    /// array → fall back to `PanelSectionKind.reorderableSections` default.
    var panelSectionsOrder: [String] = [] {
        didSet {
            guard oldValue != panelSectionsOrder else { return }
            persistString(panelSectionsOrder.joined(separator: ","), forKey: Keys.panelSectionsOrder, synced: true)
        }
    }

    /// Orden custom de las secciones del dashboard "Más" (rawValues de
    /// `MoreSectionKind`: statistics, planning, reports, tools). Panel es la card
    /// hero fija y no se reordena. Vacío → orden por defecto (`allCases`).
    var moreSectionOrder: [String] = [] {
        didSet {
            guard oldValue != moreSectionOrder else { return }
            persistString(moreSectionOrder.joined(separator: ","), forKey: Keys.moreSectionOrder, synced: false)
        }
    }

    /// Los dos accesos que van arriba, en grande, en la vista Más (rawValues de `MoreAccess`; «Arriba, en grande» en
    /// Personalizar, vista Más 2.4). Vacío → Panel y Registros. Por aparato, como el orden de secciones.
    var moreTopAccesses: [String] = [] {
        didSet {
            guard oldValue != moreTopAccesses else { return }
            persistString(moreTopAccesses.joined(separator: ","), forKey: Keys.moreTopAccesses, synced: false)
        }
    }

    /// One-shot migration sentinel. Per-device (NOT synced via iCloud KV).
    var panelPrefsMigratedV2: Bool = false {
        didSet {
            guard oldValue != panelPrefsMigratedV2 else { return }
            persistBool(panelPrefsMigratedV2, forKey: Keys.panelPrefsMigratedV2, synced: false)
        }
    }

    /// P20-11: whether the Cuentas section is currently collapsed. Default
    /// is `true` (collapsed on first open). Synced via iCloud KV so the
    /// collapse state follows the user across devices.
    var panelAccountsCollapsed: Bool = true {
        didSet {
            guard oldValue != panelAccountsCollapsed else { return }
            persistBool(panelAccountsCollapsed, forKey: Keys.panelAccountsCollapsed, synced: true)
        }
    }

    /// El ojo junto a la cifra grande del Panel: con `true`, el Panel enseña sus montos como `•••••`
    /// (`AmountPrivacy`). Se queda entre arranques —quien los oculta para usar la app en público espera encontrarlos
    /// ocultos al volver— y NO se sincroniza: es la privacidad de este aparato, no de la cuenta.
    var panelAmountsHidden: Bool = false {
        didSet {
            guard oldValue != panelAmountsHidden else { return }
            persistBool(panelAmountsHidden, forKey: Keys.panelAmountsHidden, synced: false)
            // Los widgets leen del App Group, no de aquí: sin esto seguirían enseñando la cifra recién ocultada.
            if publishesToSync { WidgetDataCache.mirrorAmountsHidden(panelAmountsHidden) }
        }
    }

    /// Label mode for the Sankey flow widget in Statistics → Distribution.
    /// `.amount` shows currency-formatted amounts; `.percentage` shows % of base.
    /// Synced via iCloud KV for cross-device consistency.
    var sankeyLabelMode: SankeyLabelMode = .amount {
        didSet {
            guard oldValue != sankeyLabelMode else { return }
            persistString(sankeyLabelMode.rawValue, forKey: Keys.sankeyLabelMode, synced: false)
        }
    }

    // MARK: - Hero KPI Preferences (DEPRECATED — PP2-01)
    //
    // Introduced in P20-04b and removed in PP2-01 when the Hero compacto
    // eliminated `HeroKPIPreferencesSheet`. Keys + properties persist so
    // cross-device iCloud KV rows written by older builds stay inofensivas
    // (nobody reads them anymore). Safe to remove in a housekeeping PR once
    // all active devices have adopted PP2-01.

    var panelHeroKPIsOrder: [String] = [] {
        didSet {
            guard oldValue != panelHeroKPIsOrder else { return }
            persistString(panelHeroKPIsOrder.joined(separator: ","), forKey: Keys.panelHeroKPIsOrder, synced: false)
        }
    }

    var panelHeroKPIsHidden: [String] = [] {
        didSet {
            guard oldValue != panelHeroKPIsHidden else { return }
            persistString(panelHeroKPIsHidden.joined(separator: ","), forKey: Keys.panelHeroKPIsHidden, synced: false)
        }
    }

    var panelHeroKPIsCustomized: Bool = false {
        didSet {
            guard oldValue != panelHeroKPIsCustomized else { return }
            persistBool(panelHeroKPIsCustomized, forKey: Keys.panelHeroKPIsCustomized, synced: false)
        }
    }

    // MARK: - Panel Section Helpers
    //
    // Tipados por `PanelSectionKind` — evitan switches duplicados en callers.
    // Secciones sin claves persistidas (`health`, `latestRecords`, `tools`)
    // retornan `[]` en getters y son no-op en setters.

    /// True mientras la siembra de predeterminados NO ha corrido en este dispositivo.
    ///
    /// El discriminador es el centinela, **nunca** «la lista está vacía»: una lista
    /// vacía es un estado legítimo del usuario (ningún widget oculto en esa sección,
    /// o ninguna sección oculta) y confundir ambas cosas le impondría el curado a
    /// quien deliberadamente lo quiere todo a la vista.
    private var isAwaitingDefaultsSeed: Bool {
        guard !panelPrefsMigratedV2 else { return false }
        return !hasAnyPanelPreference
    }

    /// True si hay CUALQUIER preferencia del Panel con contenido.
    ///
    /// Segundo término del guard, y no es redundante: entre el `init` y el hook
    /// post-sync, `applyRemoteValues()` puede haber bajado ya la configuración real de
    /// un usuario existente mientras el centinela sigue apagado. Sin esta condición,
    /// la resolución en lectura le taparía su propio Panel con el curado — y peor: su
    /// primera edición lo materializaría encima, pisándoselo en todos sus dispositivos.
    ///
    /// Nótese que esto NO reintroduce el discriminador «lista vacía»: quien ya pasó por
    /// la siembra sale por el `guard` de arriba, así que un usuario que deliberadamente
    /// no oculta nada sigue viéndolo todo.
    private var hasAnyPanelPreference: Bool {
        !panelTendenciasOrder.isEmpty || !panelTendenciasHidden.isEmpty
            || !panelDistribucionOrder.isEmpty || !panelDistribucionHidden.isEmpty
            || !panelPlanificacionOrder.isEmpty || !panelPlanificacionHidden.isEmpty
            || !panelSectionsHidden.isEmpty || !panelSectionsOrder.isEmpty
    }

    /// Secciones ocultas, resueltas.
    ///
    /// La siembra puede tardar hasta 15 s en un arranque con iCloud (espera a que el
    /// sync se asiente antes de decidir; ver `PanelPreferencesMigration`). Sin esto,
    /// durante esa ventana «no hay preferencias» se renderizaba como «enséñalo todo»
    /// y el Panel se encogía a la vista del usuario en cuanto la siembra aterrizaba.
    /// Resolviendo también en LECTURA, el arranque es correcto desde el primer frame
    /// en los cuatro caminos (instalación con y sin iCloud, borrado remoto y
    /// restauración).
    ///
    /// Mismo patrón que `resolvedReorderableSections`, unas líneas más abajo.
    var resolvedSectionsHidden: [String] {
        isAwaitingDefaultsSeed ? PanelDefaults.hiddenSectionRawValues : panelSectionsHidden
    }

    func order(for kind: PanelSectionKind) -> [String] {
        if isAwaitingDefaultsSeed, let defaults = PanelDefaults.section(kind) {
            return defaults.order.map(\.rawValue)
        }
        switch kind {
        case .tendencias:    return panelTendenciasOrder
        case .distribucion:  return panelDistribucionOrder
        case .planificacion: return panelPlanificacionOrder
        default:             return []
        }
    }

    func hidden(for kind: PanelSectionKind) -> [String] {
        if isAwaitingDefaultsSeed, let defaults = PanelDefaults.section(kind) {
            return defaults.hidden.map(\.rawValue)
        }
        switch kind {
        case .tendencias:    return panelTendenciasHidden
        case .distribucion:  return panelDistribucionHidden
        case .planificacion: return panelPlanificacionHidden
        default:             return []
        }
    }

    /// Fija los predeterminados en disco y da por terminada la fase «sin sembrar».
    ///
    /// Hace falta porque la resolución en lectura se apoya en el centinela: si el
    /// usuario edita el Panel ANTES de que la siembra corra —posible en el arranque
    /// con iCloud, que espera al sync—, su cambio se escribiría pero la lectura
    /// seguiría devolviendo el curado y el interruptor volvería solo a su sitio. Al
    /// materializar, lo que el usuario acaba de tocar pasa a ser la verdad.
    ///
    /// Enciende el centinela ANTES de sembrar, y no al revés: `setupDefaultsForNewUser`
    /// escribe a través de `setOrder`/`setHidden`, que vuelven a llamar aquí.
    func materializePanelDefaultsIfNeeded() {
        guard isAwaitingDefaultsSeed else { return }
        panelPrefsMigratedV2 = true
        setupDefaultsForNewUser()
    }

    func setOrder(_ value: [String], for kind: PanelSectionKind) {
        materializePanelDefaultsIfNeeded()
        switch kind {
        case .tendencias:    panelTendenciasOrder    = value
        case .distribucion:  panelDistribucionOrder  = value
        case .planificacion: panelPlanificacionOrder = value
        default:             break
        }
    }

    func setHidden(_ value: [String], for kind: PanelSectionKind) {
        materializePanelDefaultsIfNeeded()
        switch kind {
        case .tendencias:    panelTendenciasHidden    = value
        case .distribucion:  panelDistribucionHidden  = value
        case .planificacion: panelPlanificacionHidden = value
        default:             break
        }
    }

    // MARK: - Panel sections order (global reorder)

    /// Resolved reorderable section list: stored order if present, else
    /// `PanelSectionKind.reorderableSections` default. Always includes every
    /// reorderable kind exactly once (missing kinds appended) so future
    /// `PanelSectionKind` cases added in app updates land at the bottom
    /// instead of disappearing.
    private var resolvedReorderableSections: [PanelSectionKind] {
        let storedKinds = panelSectionsOrder.compactMap { PanelSectionKind(rawValue: $0) }
        let defaults = PanelSectionKind.reorderableSections
        let base = storedKinds.isEmpty ? defaults : storedKinds
        let present = Set(base)
        let missing = defaults.filter { !present.contains($0) }
        return base + missing
    }

    func movePanelSection(from source: IndexSet, to destination: Int) {
        materializePanelDefaultsIfNeeded()
        var updated = resolvedReorderableSections.map(\.rawValue)
        let original = updated
        updated.move(fromOffsets: source, toOffset: destination)
        guard updated != original else { return }
        panelSectionsOrder = updated
    }

    func resetPanelSectionsOrder() {
        // Materializa igual que los demás escritores: `panelSectionsOrder` cuenta para
        // `hasAnyPanelPreference`, así que tocarlo sin fijar antes los predeterminados
        // apagaría la resolución en lectura y devolvería el Panel a «enséñalo todo».
        materializePanelDefaultsIfNeeded()
        panelSectionsOrder = []
    }

    /// Full ordered section list (anchors first, then reorderables per user
    /// preference, with missing kinds appended). Does NOT filter by visibility
    /// or `canBeHidden` — callers apply their own filter (e.g. config sheet
    /// uses `\.canBeHidden`, Panel render uses visibility + active widgets).
    func orderedSectionKinds() -> [PanelSectionKind] {
        let anchored: [PanelSectionKind] = [.accounts, .health]
        return anchored + resolvedReorderableSections.filter { !anchored.contains($0) }
    }

    /// True when a multi-widget section has every widget hidden individually.
    /// Used by P20-02's `PanelSectionsConfigView` to surface a "restore" affordance
    /// so the user can recover from the "oculté todos" edge case.
    func isSectionEffectivelyEmpty(_ kind: PanelSectionKind) -> Bool {
        guard kind.hasMultipleWidgets else { return false }
        let hiddenCount = hidden(for: kind).count
        let total = WidgetType.defaultWidgets(in: kind).count
        return hiddenCount >= total
    }

    /// Persiste los predeterminados de `PanelDefaults`: orden y ocultos por sección,
    /// más las secciones que nacen ocultas.
    ///
    /// La invoca `PanelPreferencesMigration.runIfNeeded` cuando detecta que la
    /// instalación es fresca de verdad (sin blob legacy `panel_widget_configs_v1` y
    /// con `panelPrefsMigratedV2 == false`). NO corre al actualizar: ahí se preserva
    /// lo que el usuario tuviera.
    ///
    /// **No es la fuente de verdad, solo su escritura.** La tabla vive en
    /// `PanelDefaults` y se aplica también en LECTURA mientras el centinela está
    /// apagado, así que el Panel es correcto aunque esta función aún no haya corrido.
    /// Los tamaños van por otro almacén (`WidgetConfigManager`) y no se tocan aquí.
    func setupDefaultsForNewUser() {
        for kind in PanelSectionKind.allCases {
            guard let defaults = PanelDefaults.section(kind) else { continue }
            setOrder(defaults.order.map(\.rawValue), for: kind)
            setHidden(defaults.hidden.map(\.rawValue), for: kind)
        }
        panelSectionsHidden = PanelDefaults.hiddenSectionRawValues
        panelSectionsOrder = PanelDefaults.sectionsOrder.map(\.rawValue)
    }

    /// Vuelve a sembrar los predeterminados del Panel cuando alguien acaba de BORRAR sus claves del disco con esta
    /// instancia ya construida (el bloque `-uitest-reset` de `AppBootstrapper`).
    ///
    /// Sembrar a secas no basta, y por eso existe (ticket `uitest-relaunch-without-reset-can-lose-the-new-user-panel`):
    /// la copia en memoria se cargó del disco ANTES del borrado, así que si ya valía lo mismo que los predeterminados
    /// —lo normal tras una corrida anterior— cada `didSet` ve «sin cambio» y no escribe nada. El disco se quedaba sin
    /// las secciones ocultas y sin el centinela, y el siguiente arranque sin `-uitest-reset` encontraba el blob de
    /// tamaños `panel_widget_configs_v1` y tomaba la rama de ACTUALIZACIÓN de `PanelPreferencesMigration`: Panel con
    /// todas las secciones. Salía en arranques alternos, porque la corrida que partía de un disco vacío sí escribía.
    ///
    /// Vacía la copia en memoria sin escribir (como la carga) y siembra por el camino normal, que ya escribe.
    func reseedPanelDefaultsAfterDiskWipe() {
        isLoadingFromDefaults = true
        panelTendenciasOrder = []
        panelTendenciasHidden = []
        panelDistribucionOrder = []
        panelDistribucionHidden = []
        panelPlanificacionOrder = []
        panelPlanificacionHidden = []
        panelSectionsHidden = []
        panelSectionsOrder = []
        panelPrefsMigratedV2 = false
        isLoadingFromDefaults = false
        setupDefaultsForNewUser()
        panelPrefsMigratedV2 = true
    }

    /// Restablece los predeterminados de UNA sección: orden y ocultos vuelven a la
    /// tabla curada.
    ///
    /// Antes de esto, «Restablecer» escribía `[]` en ambas listas y el render caía al
    /// auto-sanado de `buildOrderedRawWidgets`, que **enciende todos** los widgets de
    /// la sección. O sea: el botón hacía lo contrario de lo que promete su nombre, y
    /// deshacía los predeterminados en vez de restaurarlos. Coincidía con el curado
    /// por casualidad, mientras el curado fue «casi todo visible».
    ///
    /// No toca tamaños: viven en otro almacén y los restaura `PanelViewModel`.
    func applyDefaults(for kind: PanelSectionKind) {
        guard let defaults = PanelDefaults.section(kind) else { return }
        setOrder(defaults.order.map(\.rawValue), for: kind)
        setHidden(defaults.hidden.map(\.rawValue), for: kind)
    }

    // MARK: - Init

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.publishesToSync = defaults === UserDefaults.standard

        // Carga inicial ANTES de registrar observers (mitiga race con notificaciones
        // tempranas durante bootstrap). No persiste nada: `loadFromDefaults` levanta
        // `isLoadingFromDefaults` y los `persist*` se vuelven no-op mientras dura.
        //
        // Todo lo que viene DESPUÉS de esta línea sí persiste, y tiene que seguir haciéndolo: las
        // tres migraciones de abajo escriben sus centinelas y revocan consents por asignación de
        // property. Si alguien mueve el flag para cubrir el `init` entero, las migraciones dejan de
        // grabar, corren en cada arranque y la suite no se entera — por eso el pin lleva un caso
        // dedicado a la revocación de `aiTogglesRemovedV2`.
        loadFromDefaults()

        // Desacople consent/feature de AI Insights: usuarios con consent=true preexistente
        // (pre-refactor, cuando el consent hacía doble papel) mantienen feature activa.
        if !defaults.bool(forKey: Keys.aiInsightsMigratedV1) {
            if defaults.bool(forKey: Keys.aiInsightsConsentAccepted) {
                aiInsightsEnabled = true
            }
            defaults.set(true, forKey: Keys.aiInsightsMigratedV1)
        }

        // remove-ai-toggles refactor: si el usuario tenía `consent ON + toggle OFF`
        // (decisión histórica de pausar la feature), revoca el consent también para
        // forzar re-aceptación. Respeta intención previa post-upgrade.
        if !defaults.bool(forKey: Keys.aiTogglesRemovedV2) {
            if aiInsightsConsentAccepted && !aiInsightsEnabled {
                aiInsightsConsentAccepted = false
            }
            if aiChatConsentAccepted && !chatAssistantEnabled {
                aiChatConsentAccepted = false
            }
            if aiDataConsentAccepted && !(voiceInputEnabled || imageInputEnabled) {
                aiDataConsentAccepted = false
            }
            defaults.set(true, forKey: Keys.aiTogglesRemovedV2)
        }

        // Must run after loadFromDefaults (so the sentinel flag is read) and before
        // registerObservers (so seeded writes don't bounce through the external observer).
        // deferFreshSeed: en init no podemos confirmar si es install fresh real o un device nuevo
        // cuyo iKV aún no bajó. El seed-fresco se difiere a AppBootstrapper post-sync (ver runIfNeeded).
        PanelPreferencesMigration.runIfNeeded(appPreferences: self, defaults: defaults, deferFreshSeed: true)

        // Y23-15: la barra nueva solo para instalaciones nuevas; a quien ya usaba Yala se le deja la de antes. Antes de
        // que ninguna vista lea `tabBarConfiguration`, y solo en el almacén real (los tests pasan el suyo).
        if publishesToSync { TabBarDefaultsMigration.runIfNeeded(defaults: defaults) }

        registerObservers()
    }

    deinit {
        if let token = didChangeToken {
            NotificationCenter.default.removeObserver(token)
        }
        if let token = iKVChangeToken {
            NotificationCenter.default.removeObserver(token)
        }
    }

    // MARK: - Observer Registration

    private func registerObservers() {
        didChangeToken = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: defaults,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.loadFromDefaults()
            }
        }

        iKVChangeToken = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.loadFromDefaults()
            }
        }
    }

    // MARK: - Load from Defaults (init + external change refresh)

    /// Re-lee todas las properties desde `defaults` y asigna solo las que cambiaron. **No escribe.**
    ///
    /// Usado tanto en la carga inicial (`init`) como tras notificaciones externas
    /// (`UserDefaults.didChangeNotification` global, `NSUbiquitousKeyValueStore`).
    ///
    /// EL GUARD `oldValue != newValue` DE CADA `didSet` NO BASTA, y creer que sí es el error que
    /// costó el bug: corta el bucle, pero **no el primer rebote**, que es justo el que escribe.
    /// Asignar un valor que vino del store dispara el `didSet` siempre que difiera del **default
    /// hardcoded** ⇒ toda preferencia tocada por el usuario se RE-PERSISTÍA al cargar. Dos daños,
    /// los dos medidos el 2026-08-05 y ninguno visible desde la app:
    ///
    ///  1. **LAVADO.** El `didSet` no sabe de qué DOMINIO vino el valor. Uno del dominio de REGISTRO
    ///     —volátil, muere con el proceso, el que usan los seams de `UITestEphemeralDefaults`— se
    ///     copiaba al PERSISTENTE y se volvía permanente: es el bug de «tras un XCUITest, abrir Yala
    ///     Dev a mano se salta onboarding». Para un valor que ya estaba en disco el mismo `set` es
    ///     un no-op invisible, y por eso nadie lo vio en once meses.
    ///  2. **TRÁFICO DE SYNC.** Las 38 `synced: true` llaman además a `PreferenceSyncService`. Medido
    ///     contra el plist real del simulador: 6 keys re-empujaban a iKV en CADA lanzamiento (suelo,
    ///     no caso típico), con un `iKV.synchronize()` por key. Y como el `init` de este objeto corre
    ///     estructuralmente ANTES de `PreferenceSyncService.bootstrap()` (`AppBootstrapper:38` es
    ///     property almacenada), esa ráfaga PISABA en iKV lo que otro device hubiera cambiado con la
    ///     app cerrada. Eso no es coste: es corrección.
    ///     El mismo circuito cerraba un ECO: `applyRemoteValues`/`applyPulledPrefs` escriben en
    ///     `UserDefaults.standard` → notificación → esta carga → `didSet` → push. En `.icloud`
    ///     devolvía a iKV lo que acababa de bajar; en `.cloud` lo re-encolaba al outbox con un **HLC
    ///     FRESCO**, convirtiendo al receptor en autor LWW de un valor que no escribió.
    ///
    /// Lo que lo cierra es `isLoadingFromDefaults`: mientras dura esta función, los tres `persist*`
    /// son no-op. **Cargar no escribe, venga el valor del dominio que venga.**
    ///
    /// CONSECUENCIA QUE HAY QUE CONOCER ANTES DE TOCAR ESTO: esta relectura era el ÚNICO puente por
    /// el que un escritor directo de `UserDefaults` llegaba al canal de sync. Era un efecto
    /// colateral y no un mecanismo —cubría por casualidad las keys que tienen mirror, y por eso
    /// `financialMindset`, de forma idéntica y sin mirror, lleva sin sincronizar desde siempre—.
    /// Los dos que dependían de él se pagaron en su punto de INTENCIÓN, como ya hacía
    /// `OnboardingView`: `NotificationPrimerSheet` (`budgetAlertsEnabled`) y el toggle de
    /// `PersonalizationSettingsView` (`expensesOnlyMode`). ⇒ **quien escriba una key `synced: true`
    /// por fuera de aquí publica él a `PreferenceSyncService`; este mirror ya no lo hace por él.**
    private func loadFromDefaults() {
        isLoadingFromDefaults = true
        defer { isLoadingFromDefaults = false }

        // Currency & Format
        // Esta key se relee TAMBIÉN cuando falta (a diferencia del resto, que se relee por presencia): «Empezar de
        // cero» la borra con la app abierta, y quedarse con la de antes pintaba otra divisa que los widgets, que caen
        // a la de la región (card 2jj6). Cargar no escribe (`isLoadingFromDefaults`), así que no planta nada.
        defaultCurrencyCode = CurrencyDefaults.preferred(storedRaw: defaults.string(forKey: Keys.defaultCurrencyCode))
        if let raw = defaults.string(forKey: Keys.secondaryCurrencies) {
            secondaryCurrencies = raw.isEmpty ? [] : raw.split(separator: ",").map { String($0) }
        }
        if let raw = defaults.string(forKey: Keys.currencyDisplayFormat), let fmt = CurrencyDisplayFormat(rawValue: raw) {
            currencyDisplayFormat = fmt
        }
        if defaults.object(forKey: Keys.decimalPlaces) != nil {
            decimalPlaces = defaults.integer(forKey: Keys.decimalPlaces)
        }

        // Identity
        if let raw = defaults.string(forKey: Keys.userName), !raw.isEmpty {
            userName = raw
        }
        userAlias = defaults.string(forKey: Keys.userAlias) ?? ""
        userProfileIcon = defaults.string(forKey: Keys.userProfileIcon) ?? ""
        // Sin la clave, el perfil de siempre: un borrado o un pull que la retira vuelve a él.
        userProfileStyle = defaults.string(forKey: Keys.userProfileStyle) ?? ""
        if defaults.object(forKey: Keys.colorfulIcons) != nil {
            colorfulIcons = defaults.bool(forKey: Keys.colorfulIcons)
        }

        // Session / Period
        if let period = DefaultPeriodStorage.read(defaults) {
            defaultPeriod = period
        }
        if defaults.object(forKey: Keys.firstWeekday) != nil,
           let value = FirstWeekday(rawValue: defaults.integer(forKey: Keys.firstWeekday)) {
            firstWeekday = value
        }
        if let raw = defaults.string(forKey: Keys.accountsSortOrderNames) {
            accountsSortOrderNames = raw.isEmpty ? [] : raw.split(separator: "|").map { String($0) }
        }
        if let raw = defaults.string(forKey: Keys.tagsSortOrderNames) {
            if raw.contains("|") {
                tagsSortOrderNames = raw.split(separator: "|").map(String.init)
            } else if !raw.isEmpty {
                // Legacy comma-separated data — preserves order. NO se re-serializa aquí: cargar no
                // escribe (ver `loadFromDefaults`). El disco conserva el formato viejo hasta que el
                // usuario reordene una etiqueta, y no le importa a nadie — esta rama es permanente e
                // idempotente y ningún otro sitio lee la key en crudo. Antes sí se re-serializaba en
                // esta misma carga, y eso CONGELABA una corrupción: un nombre con coma («Comida,
                // casa») se partía en dos y se persistía ya partido, irreversible.
                tagsSortOrderNames = raw.split(separator: ",").map(String.init)
            } else {
                tagsSortOrderNames = []
            }
        }
        tabConfigJSON = defaults.string(forKey: Keys.tabConfigJSON) ?? ""

        // Widget / Trend
        if defaults.object(forKey: Keys.showVariations) != nil {
            showVariations = defaults.bool(forKey: Keys.showVariations)
        }
        if defaults.object(forKey: Keys.showWidgetHints) != nil {
            showWidgetHints = defaults.bool(forKey: Keys.showWidgetHints)
        }
        // Mascota: sin clave (borrada por «Vaciar datos»), encendida, que es lo de fábrica.
        mascotaVisible = defaults.object(forKey: Keys.mascotaVisible) == nil ? true : defaults.bool(forKey: Keys.mascotaVisible)
        mascotaEnVacios = defaults.object(forKey: Keys.mascotaEnVacios) == nil ? true : defaults.bool(forKey: Keys.mascotaEnVacios)
        mascotaEnPresupuestos = defaults.object(forKey: Keys.mascotaEnPresupuestos) == nil ? true : defaults.bool(forKey: Keys.mascotaEnPresupuestos)
        mascotaEnGrupos = defaults.object(forKey: Keys.mascotaEnGrupos) == nil ? true : defaults.bool(forKey: Keys.mascotaEnGrupos)
        if defaults.object(forKey: Keys.showsProjectedFlow) != nil {
            showsProjectedFlow = defaults.bool(forKey: Keys.showsProjectedFlow)
        }
        // Sin clave (borrada por «Vaciar datos» o por `-uitest-reset`) vuelve a la lista: si solo se asignara con la
        // clave puesta, la vista leída antes del borrado sobreviviría en memoria.
        let storedViewMode = defaults.string(forKey: Keys.scheduledPaymentsViewMode)
            .flatMap(PaymentsViewMode.init(rawValue:)) ?? .list
        if storedViewMode != scheduledPaymentsViewMode {
            scheduledPaymentsViewMode = storedViewMode
        }
        if defaults.object(forKey: Keys.averageLineMode) != nil {
            averageLineMode = defaults.integer(forKey: Keys.averageLineMode)
        }

        // Voice / Image / AI
        voiceInputEnabled = defaults.bool(forKey: Keys.voiceInputEnabled)
        if let raw = defaults.string(forKey: Keys.voiceLanguage), let lang = VoiceLanguage(rawValue: raw) {
            voiceLanguage = lang
        }
        imageInputEnabled = defaults.bool(forKey: Keys.imageInputEnabled)
        aiDataConsentAccepted = defaults.bool(forKey: Keys.aiDataConsentAccepted)
        aiInsightsConsentAccepted = defaults.bool(forKey: Keys.aiInsightsConsentAccepted)
        aiInsightsConsentVersion = defaults.integer(forKey: Keys.aiInsightsConsentVersion)
        aiDataConsentVersion = defaults.integer(forKey: Keys.aiDataConsentVersion)
        aiDataConsentAskedVersion = defaults.integer(forKey: Keys.aiDataConsentAskedVersion)
        cuentaSolaPorqueVeces = defaults.integer(forKey: Keys.cuentaSolaPorqueVeces)
        aiInsightsEnabled = defaults.bool(forKey: Keys.aiInsightsEnabled)
        aiChatConsentAccepted = defaults.bool(forKey: Keys.aiChatConsentAccepted)
        aiCloudExploreConsent = YalaIACloudExploreConsentStore.read(defaults)
        chatAssistantEnabled = defaults.bool(forKey: Keys.chatAssistantEnabled)
        if defaults.object(forKey: Keys.chatFABVisible) != nil {
            chatFABVisible = defaults.bool(forKey: Keys.chatFABVisible)
        }
        cashFlowAIEnabled = defaults.bool(forKey: Keys.cashFlowAIEnabled)
        if let raw = defaults.string(forKey: Keys.insightsTone), let tone = InsightTone(rawValue: raw) {
            insightsTone = tone
        }
        if let raw = defaults.string(forKey: Keys.insightsFocus), let focus = InsightFocus(rawValue: raw) {
            insightsFocus = focus
        }
        if let raw = defaults.string(forKey: Keys.autoFocusField),
           let value = AutoFocusField(rawValue: raw) {
            autoFocusField = value
        }

        // Budgets / Alerts
        budgetsHideInactive = defaults.bool(forKey: Keys.budgetsHideInactive)
        budgetAlertsEnabled = defaults.bool(forKey: Keys.budgetAlertsEnabled)
        // Default `false` ⇒ lectura incondicional (el guard `object(forKey:) != nil` solo hace falta
        // para las de default `true`, donde un store vacío devolvería `false` y las apagaría).
        groupSettlementRemindersEnabled = defaults.bool(forKey: Keys.groupSettlementRemindersEnabled)

        // A0-Bridge: Group Visibility Toggles (default = true cuando key ausente)
        if defaults.object(forKey: Keys.includeGroupTransactionsInFeed) != nil {
            includeGroupTransactionsInFeed = defaults.bool(forKey: Keys.includeGroupTransactionsInFeed)
        }
        if defaults.object(forKey: Keys.includeGroupsInPanelTotal) != nil {
            includeGroupsInPanelTotal = defaults.bool(forKey: Keys.includeGroupsInPanelTotal)
        }
        if defaults.object(forKey: Keys.includeGroupTransactionsInStats) != nil {
            includeGroupTransactionsInStats = defaults.bool(forKey: Keys.includeGroupTransactionsInStats)
        }
        if defaults.object(forKey: Keys.bridgeGroupExpensesToPersonalAccounts) != nil {
            bridgeGroupExpensesToPersonalAccounts = defaults.bool(forKey: Keys.bridgeGroupExpensesToPersonalAccounts)
        }

        // UI Feature Flags
        if defaults.object(forKey: Keys.showSiriTip) != nil {
            showSiriTip = defaults.bool(forKey: Keys.showSiriTip)
        }
        hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)
        hasShownWelcomeChooser = defaults.bool(forKey: Keys.hasShownWelcomeChooser)
        hasShownYalaAIOnboarding = defaults.bool(forKey: Keys.hasShownYalaAIOnboarding)
        hasShownGroupsOnboarding = defaults.bool(forKey: Keys.hasShownGroupsOnboarding)
        groupsOnboardingPostponedOnce = defaults.bool(forKey: Keys.groupsOnboardingPostponedOnce)
        hasSeenTodayFXCoachMark = defaults.bool(forKey: Keys.hasSeenTodayFXCoachMark)
        lastSeenAppVersion = defaults.string(forKey: Keys.lastSeenAppVersion) ?? ""
        expensesOnlyMode = defaults.bool(forKey: Keys.expensesOnlyMode)

        // One-Off Tours
        hasSeenSettingsTour = defaults.bool(forKey: Keys.hasSeenSettingsTour)
        hasSeenCashFlowSetupTour = defaults.bool(forKey: Keys.hasSeenCashFlowSetupTour)
        hasSeenCashFlowTableTour = defaults.bool(forKey: Keys.hasSeenCashFlowTableTour)
        hasSeenGroupsNotificationPrompt = defaults.bool(forKey: Keys.hasSeenGroupsNotificationPrompt)

        // Insights Section Visibility
        if defaults.object(forKey: Keys.insightsShowQuickStats) != nil {
            insightsShowQuickStats = defaults.bool(forKey: Keys.insightsShowQuickStats)
        }
        if defaults.object(forKey: Keys.insightsShowPendingPayments) != nil {
            insightsShowPendingPayments = defaults.bool(forKey: Keys.insightsShowPendingPayments)
        }
        if defaults.object(forKey: Keys.insightsShowSubscriptions) != nil {
            insightsShowSubscriptions = defaults.bool(forKey: Keys.insightsShowSubscriptions)
        }
        if defaults.object(forKey: Keys.insightsShowBudgetsAtRisk) != nil {
            insightsShowBudgetsAtRisk = defaults.bool(forKey: Keys.insightsShowBudgetsAtRisk)
        }
        if defaults.object(forKey: Keys.insightsShowWeekday) != nil {
            insightsShowWeekday = defaults.bool(forKey: Keys.insightsShowWeekday)
        }
        if defaults.object(forKey: Keys.insightsShowNature) != nil {
            insightsShowNature = defaults.bool(forKey: Keys.insightsShowNature)
        }
        if defaults.object(forKey: Keys.insightsShowTexts) != nil {
            insightsShowTexts = defaults.bool(forKey: Keys.insightsShowTexts)
        }

        // Panel Sections
        if let value = parseList(defaults.string(forKey: Keys.panelTendenciasOrder)) {
            panelTendenciasOrder = value
        }
        if let value = parseList(defaults.string(forKey: Keys.panelTendenciasHidden)) {
            panelTendenciasHidden = value
        }
        if let value = parseList(defaults.string(forKey: Keys.panelDistribucionOrder)) {
            panelDistribucionOrder = value
        }
        if let value = parseList(defaults.string(forKey: Keys.panelDistribucionHidden)) {
            panelDistribucionHidden = value
        }
        if let value = parseList(defaults.string(forKey: Keys.panelPlanificacionOrder)) {
            panelPlanificacionOrder = value
        }
        if let value = parseList(defaults.string(forKey: Keys.panelPlanificacionHidden)) {
            panelPlanificacionHidden = value
        }
        if let value = parseList(defaults.string(forKey: Keys.panelSectionsHidden)) {
            panelSectionsHidden = value
        }
        // Sin la clave, nada cambiado: un borrado o un pull que la retira vuelve a los valores de cada tipo.
        let moneyOverrides = defaults.string(forKey: Keys.panelMoneyAccountOverrides) ?? ""
        if moneyOverrides != panelMoneyAccountOverrides {
            panelMoneyAccountOverrides = moneyOverrides
        }
        // Igual que la de arriba: sin la clave, todas las tarjetas vuelven a su diseño por defecto.
        let cardDesigns = defaults.string(forKey: Keys.accountCardDesigns) ?? ""
        if cardDesigns != accountCardDesigns {
            accountCardDesigns = cardDesigns
        }
        if let value = parseList(defaults.string(forKey: Keys.panelSectionsOrder)) {
            panelSectionsOrder = value
        }
        if let value = parseList(defaults.string(forKey: Keys.moreSectionOrder)) {
            moreSectionOrder = value
        }
        if let value = parseList(defaults.string(forKey: Keys.moreTopAccesses)) {
            moreTopAccesses = value
        }
        panelPrefsMigratedV2 = defaults.bool(forKey: Keys.panelPrefsMigratedV2)
        panelAccountsCollapsed = loadBool(Keys.panelAccountsCollapsed, defaultIfMissing: true)
        panelAmountsHidden = defaults.bool(forKey: Keys.panelAmountsHidden)

        if let stored = defaults.string(forKey: Keys.sankeyLabelMode),
           let mode = SankeyLabelMode(rawValue: stored) {
            sankeyLabelMode = mode
        }

        // Hero KPI Preferences (P20-04b)
        if let value = parseList(defaults.string(forKey: Keys.panelHeroKPIsOrder)) {
            panelHeroKPIsOrder = value
        }
        if let value = parseList(defaults.string(forKey: Keys.panelHeroKPIsHidden)) {
            panelHeroKPIsHidden = value
        }
        panelHeroKPIsCustomized = defaults.bool(forKey: Keys.panelHeroKPIsCustomized)
    }

    // MARK: - Reset del espejo (alta solo-grupos)

    /// Devuelve a su valor de fábrica las propiedades de las preferencias SINCRONIZADAS, y el centinela del Panel que
    /// va con ellas. **No escribe en sus almacenes**: corre bajo el mismo `isLoadingFromDefaults` que la carga. La única
    /// excepción es el espejo de `showVariations` en el App Group (S35f1), que se copia también al cargar para que un
    /// cambio de otro dispositivo llegue a los widgets; aquí escribe `true`, que el widget lee igual que la key ausente.
    ///
    /// Existe porque `loadFromDefaults` relee por PRESENCIA: cuando una key desaparece, la propiedad se queda con el
    /// valor que tenía. Lo usa `GroupsOnlySignUpPreferenceReset`, que retira en local las 36 del Apple ID al empezar
    /// un alta solo-grupos; sin esto, quien entra por un grupo seguiría viendo el formato, el Panel o los avisos del
    /// dueño hasta relanzar la app, y el Panel podría volver a materializarlos en disco.
    ///
    /// Los valores son los mismos que los de la declaración de cada propiedad, y
    /// `GroupsOnlySignUpPreferenceResetTests` lo comprueba contra una instancia recién construida sobre un store vacío.
    /// Si añades una propiedad `synced: true`, añádela aquí: ese test enumera `PrefSyncKey` y falla si falta.
    func resetSyncedMirrorToFactoryDefaults() {
        isLoadingFromDefaults = true
        defer { isLoadingFromDefaults = false }

        // Currency & Format
        defaultCurrencyCode = CurrencyDefaults.preferred(storedRaw: nil)
        secondaryCurrencies = []
        currencyDisplayFormat = .symbol
        decimalPlaces = 2

        // Identity
        userName = "Usuario"
        userProfileIcon = ""
        userProfileStyle = ""
        colorfulIcons = true

        // Session / Period
        defaultPeriod = .thisMonth
        firstWeekday = .monday
        accountsSortOrderNames = []
        tagsSortOrderNames = []

        // Widget / Trend
        showVariations = true
        averageLineMode = 1
        showWidgetHints = true

        // Mascota
        mascotaVisible = true
        mascotaEnVacios = true
        mascotaEnPresupuestos = true
        mascotaEnGrupos = true

        // Voice / AI
        voiceLanguage = .system
        insightsTone = .normal
        insightsFocus = .balanced
        autoFocusField = .none

        // Budgets / Alerts / Grupos
        budgetAlertsEnabled = false
        groupSettlementRemindersEnabled = false
        includeGroupTransactionsInFeed = true
        includeGroupsInPanelTotal = true
        includeGroupTransactionsInStats = true
        bridgeGroupExpensesToPersonalAccounts = true

        // UI
        expensesOnlyMode = false

        // Lo que enseña el Resumen
        insightsShowQuickStats = true
        insightsShowPendingPayments = true
        insightsShowSubscriptions = true
        insightsShowBudgetsAtRisk = true
        insightsShowWeekday = true
        insightsShowNature = true
        insightsShowTexts = true

        // Panel: las 8 sincronizadas, su centinela per-device y el colapso de Cuentas.
        panelTendenciasOrder = []
        panelTendenciasHidden = []
        panelDistribucionOrder = []
        panelDistribucionHidden = []
        panelPlanificacionOrder = []
        panelPlanificacionHidden = []
        panelSectionsHidden = []
        panelSectionsOrder = []
        panelMoneyAccountOverrides = ""
        accountCardDesigns = ""
        panelPrefsMigratedV2 = false
        panelAccountsCollapsed = true
    }

    /// Parses a comma-separated stored string into `[String]`. Returns `nil` when the
    /// key is absent (so callers can keep the hardcoded default) and `[]` when the
    /// stored value is an empty string (a valid state — e.g. user hid every entry).
    private func parseList(_ stored: String?) -> [String]? {
        guard let stored else { return nil }
        return stored.isEmpty ? [] : stored.split(separator: ",").map { String($0) }
    }

    /// Lee un Bool del defaults distinguiendo "no escrito" de "false explícito".
    /// Necesario cuando el default deseado no es `false` (UserDefaults.bool
    /// devuelve `false` para keys ausentes).
    private func loadBool(_ key: String, defaultIfMissing: Bool) -> Bool {
        defaults.object(forKey: key) != nil
            ? defaults.bool(forKey: key)
            : defaultIfMissing
    }

    // MARK: - Persistence Helpers

    // El `guard !isLoadingFromDefaults` va en LOS TRES y es el arreglo entero (ver
    // `loadFromDefaults`). Va aquí arriba y no en los `didSet` a propósito: gatea de una sola vez
    // la escritura local Y el push al canal, que es lo que permite pinnear las dos mitades contando
    // escrituras sobre el `UserDefaults` inyectado — `PreferenceSyncService` es un singleton
    // hardcodeado a `.standard` (`:78`) y no se puede espiar desde un test sin refactor.
    // Si alguien separa el guard del push, ese proxy deja de valer: por eso el pin lleva además un
    // source-scan con conteo 3.

    private func persistString(_ value: String, forKey key: String, synced: Bool) {
        guard !isLoadingFromDefaults else { return }
        defaults.set(value, forKey: key)
        if synced && publishesToSync {
            PreferenceSyncService.shared.set(string: value, forKey: key)
        }
    }

    private func persistBool(_ value: Bool, forKey key: String, synced: Bool) {
        guard !isLoadingFromDefaults else { return }
        defaults.set(value, forKey: key)
        if synced && publishesToSync {
            PreferenceSyncService.shared.set(bool: value, forKey: key)
        }
    }

    private func persistInt(_ value: Int, forKey key: String, synced: Bool) {
        guard !isLoadingFromDefaults else { return }
        defaults.set(value, forKey: key)
        if synced && publishesToSync {
            PreferenceSyncService.shared.set(int: value, forKey: key)
        }
    }

    // MARK: - Storage Keys

    /// Centraliza los raw string keys de UserDefaults. Mantiene compatibilidad con
    /// `@AppStorage` callsites legacy (mismo key → misma persistencia).
    nonisolated enum Keys {
        // Currency & Format
        static let defaultCurrencyCode = "defaultCurrencyCode"
        static let secondaryCurrencies = "secondaryCurrencies"
        static let currencyDisplayFormat = "currencyDisplayFormat"
        static let decimalPlaces = "decimalPlaces"

        // Identity
        static let userName = "userName"
        static let userAlias = "userAlias"
        static let userProfileIcon = "userProfileIcon"
        static let userProfileStyle = "userProfileStyle"
        static let colorfulIcons = "colorfulIcons"

        // Session / Period
        static let defaultPeriod = "defaultPeriod"
        static let firstWeekday = "firstWeekday"
        static let accountsSortOrderNames = "accountsSortOrderNames"
        static let tagsSortOrderNames = "tagsSortOrderNames"
        static let tabConfigJSON = "tabBarConfiguration"  // ← TabBarConfiguration.storageKey

        // Widget / Trend
        static let showVariations = "showVariations"
        static let showWidgetHints = "showWidgetHints"
        static let mascotaVisible = "mascotaVisible"
        static let mascotaEnVacios = "mascotaEnVacios"
        static let mascotaEnPresupuestos = "mascotaEnPresupuestos"
        static let mascotaEnGrupos = "mascotaEnGrupos"
        static let showsProjectedFlow = "showsProjectedFlow"
        static let scheduledPaymentsViewMode = "scheduledPaymentsViewMode"
        static let averageLineMode = "averageLineMode"

        // Voice / Image / AI
        static let voiceInputEnabled = "voiceInputEnabled"
        static let voiceLanguage = "voiceLanguage"
        static let imageInputEnabled = "imageInputEnabled"
        static let aiDataConsentAccepted = "aiDataConsentAccepted"
        static let aiInsightsConsentAccepted = "aiInsightsConsentAccepted"
        static let aiInsightsConsentVersion = "aiInsightsConsentVersion"
        static let aiDataConsentVersion = "aiDataConsentVersion"
        static let aiDataConsentAskedVersion = "aiDataConsentAskedVersion"
        static let cuentaSolaPorqueVeces = "cuentaSola.porqueVeces"
        static let aiInsightsEnabled = "aiInsightsEnabled"
        static let aiInsightsMigratedV1 = "aiInsightsMigratedV1"
        static let aiTogglesRemovedV2 = "aiTogglesRemovedV2"
        static let aiChatConsentAccepted = "aiChatConsentAccepted"
        static let aiCloudExploreConsent = "aiCloudExploreConsent"
        static let chatAssistantEnabled = "chatAssistantEnabled"
        static let chatFABVisible = "chatFABVisible"
        static let cashFlowAIEnabled = "cashFlowAIEnabled"
        static let insightsTone = "insightsTone"        // ← InsightTone.storageKey
        static let insightsFocus = "insightsFocus"      // ← InsightFocus.storageKey
        static let autoFocusField = "autoFocusField"

        // Budgets / Alerts
        static let budgetsHideInactive = "budgets.hideInactive"
        static let budgetAlertsEnabled = "budgetAlertsEnabled"

        // A0-Bridge: Group Visibility Toggles
        // Las 3 keys son nonisolated para que widgets/extensions las lean directamente vía AppGroup.
        nonisolated static let includeGroupTransactionsInFeed = "includeGroupTransactionsInFeed"
        nonisolated static let includeGroupsInPanelTotal = "includeGroupsInPanelTotal"
        nonisolated static let includeGroupTransactionsInStats = "includeGroupTransactionsInStats"

        // Bridge opt-out global per-user (synced cross-device).
        static let bridgeGroupExpensesToPersonalAccounts = "bridgeGroupExpensesToPersonalAccounts"

        // Nudge de deuda parada (synced cross-device). Default false.
        static let groupSettlementRemindersEnabled = "groupSettlementRemindersEnabled"

        // Per-device (no synced). Apaga SOLO el hook de dedup-en-oleadas de sync
        // (observeRemoteStoreChanges). El pase de arranque y el force-sync manual
        // siguen activos. Default OFF = hook activo.
        static let subcatDedupRemoteHookDisabled = "subcatDedupRemoteHookDisabled"

        // UI Feature Flags
        static let showSiriTip = "showSiriTip"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let hasShownWelcomeChooser = "hasShownWelcomeChooser"
        static let hasShownYalaAIOnboarding = "hasShownYalaAIOnboarding"
        static let hasShownGroupsOnboarding = "hasShownGroupsOnboarding"
        static let groupsOnboardingPostponedOnce = "groupsOnboardingPostponedOnce"
        static let hasSeenTodayFXCoachMark = "hasSeenTodayFXCoachMark"
        /// ADOPCIÓN del dominio Grupos en ESTE dispositivo. Per-device, no sincronizada, NO se
        /// resetea en el wipe normal (exclusión deliberada, ver abajo) pero SÍ en el handover.
        ///
        /// Nació en la 2.0.1 como gate del código beta «1050» y **conserva ese string a
        /// propósito**: la validación beta se retiró en 2.1 (Grupos abierto para todos) y
        /// renombrar la key obligaría a migrar el parque sin ganar nada. Lo que quedó vivo es la
        /// otra mitad —la que decide si el bridge escribe en un dispositivo SELLADO
        /// (`GroupsDomainAdoptionLogic.isBridgeAllowed`)— y por eso la key sigue teniendo dueño.
        ///
        /// La escriben los actos de adopción deliberados: entrar al tab Grupos
        /// (`GroupsDomainAdoptionMarker`), aceptar una invitación
        /// (`GroupBackendInviteEntryHandler` / `AppBootstrapper.persistBackendInviteIntent`) y el
        /// alta solo-grupos del onboarding. Leída por `GroupTransactionBridge`.
        static let groupsBetaUnlocked = "groupsBetaUnlocked"
        /// SELLO del handover de dispositivo: lo escribe `DataWipeService.wipeLocalGroupsDomain`
        /// cuando alguien elige «empiezo de cero» en el Welcome. Marca que el dominio Grupos que
        /// este dispositivo pueda volver a descargar de iCloud (mismo Apple ID, otro humano) NO es
        /// del usuario actual mientras él no lo adopte con un acto deliberado.
        ///
        /// Es un sello y no un gate general A PROPÓSITO
        /// (`GroupsDomainAdoptionLogic.isBridgeAllowed`): bloquear el bridge por AUSENCIA de
        /// `groupsBetaUnlocked` habría afectado a todo usuario que nunca abrió Grupos, con un
        /// falso negativo silencioso. Con el sello, el único dispositivo cuyo comportamiento
        /// cambia es el que declaró el relevo.
        ///
        /// No se borra nunca: el predicado lo NEUTRALIZA en cuanto el usuario ADOPTA Grupos
        /// (entrar al tab, invitación aceptada u onboarding «Solo Grupos»), así que no hace falta
        /// cablear su limpieza en cada uno de esos sitios. Excluido del barrido del wipe normal.
        static let groupsDomainSealedForFreshStart = "groupsDomainSealedForFreshStart"
        static let lastSeenAppVersion = "lastSeenAppVersion"
        nonisolated static let expensesOnlyMode = "expensesOnlyMode"  // accedida cross-process desde intents
        static let financialMindset = "financialMindset"

        // One-Off Tours
        static let hasSeenSettingsTour = "hasSeenSettingsTour"
        static let hasSeenCashFlowSetupTour = "hasSeenCashFlowSetupTour"
        static let hasSeenCashFlowTableTour = "hasSeenCashFlowTableTour"
        static let hasSeenGroupsNotificationPrompt = "hasSeenGroupsNotificationPrompt"

        // Insights Section Visibility
        static let insightsShowQuickStats = "insightsShowQuickStats"
        static let insightsShowPendingPayments = "insightsShowPendingPayments"
        static let insightsShowSubscriptions = "insightsShowSubscriptions"
        static let insightsShowBudgetsAtRisk = "insightsShowBudgetsAtRisk"
        static let insightsShowWeekday = "insightsShowWeekday"
        static let insightsShowNature = "insightsShowNature"
        static let insightsShowTexts = "insightsShowTexts"

        // Panel 2.0 Sections — per-section order/hidden (synced) + migration flag (not synced)
        static let panelTendenciasOrder = "panelTendenciasOrder"
        static let panelTendenciasHidden = "panelTendenciasHidden"
        static let panelDistribucionOrder = "panelDistribucionOrder"
        static let panelDistribucionHidden = "panelDistribucionHidden"
        static let panelPlanificacionOrder = "panelPlanificacionOrder"
        static let panelPlanificacionHidden = "panelPlanificacionHidden"
        static let panelSectionsHidden = "panelSectionsHidden"
        static let panelSectionsOrder = "panelSectionsOrder"
        static let panelMoneyAccountOverrides = "panelMoneyAccountOverrides"
        static let accountCardDesigns = "accountCardDesigns"
        static let moreSectionOrder = "moreSectionOrder"
        static let moreTopAccesses = "moreTopAccesses"
        static let panelPrefsMigratedV2 = "panelPrefsMigratedV2"

        /// Todo lo que define «lo que ve un usuario nuevo» en el Panel: el centinela
        /// de siembra y las ocho claves que escribe.
        ///
        /// Lo consume el bloque de limpieza de `-uitest-reset`. Sin borrarlo, el
        /// centinela —que es monotónico— sobrevive entre corridas y la siembra no
        /// vuelve a ejecutarse: un XCUITest de los predeterminados mediría lo que dejó
        /// la corrida anterior. Si se añade una clave del Panel, va también aquí.
        static let panelDefaultsUITestResetKeys: [String] = [
            panelPrefsMigratedV2,
            panelTendenciasOrder, panelTendenciasHidden,
            panelDistribucionOrder, panelDistribucionHidden,
            panelPlanificacionOrder, panelPlanificacionHidden,
            panelSectionsHidden, panelSectionsOrder,
        ]
        /// Marca que la regen de UUIDs (Tag.id + Account/Subcategory.shortcutID) corrió.
        /// Se setea en el primer save exitoso independiente del race del backfill CSV.
        /// Evita que `regenerateAllUUIDs` blow away Tag.id cada launch si el CSV
        /// backfill no converge (mantendría Atajos cross-device inválidos).
        static let appEntityShortcutIDsRegeneratedV3 = "appEntityShortcutIDsRegeneratedV3"
        /// Marca que el CSV mirror backfill (per-relation) convergió sin race.
        /// Con maxAttempts=5 cap, se setea aunque sawRace persista tras 5 launches —
        /// el resto queda al auto-heal lazy de `resolvedXIDs(scheduleBackfill: true)`.
        static let appEntityShortcutIDsMigratedV3 = "appEntityShortcutIDsMigratedV3"
        /// Counter de intentos del backfill V3 (cap maxAttempts=5).
        static let appEntityShortcutIDsBackfillAttemptsV3 = "appEntityShortcutIDsBackfillAttemptsV3"

        /// Keys obsoletas que ya no existen como propiedades activas. Existen
        /// como string literals para que la migración V3 + DataWipeService puedan
        /// limpiarlas idempotente en devices que las tienen seteadas desde versiones
        /// pre-V3. Single source of truth evita drift entre los 2 callsites.
        enum LegacyKeys {
            static let v2MigrationSentinels: [String] = [
                "appEntityShortcutIDsMigratedV2",
                "Yala_BudgetFilterCSV_v2",
                "Yala_BudgetFilterCSV_attempts_v2",
            ]
        }
        static let panelAccountsCollapsed = "panelAccountsCollapsed"
        static let panelAmountsHidden = "panelAmountsHidden"
        static let sankeyLabelMode = "sankeyLabelMode"

        // Hero KPI Preferences (P20-04b)
        static let panelHeroKPIsOrder = "panelHeroKPIsOrder"
        static let panelHeroKPIsHidden = "panelHeroKPIsHidden"
        static let panelHeroKPIsCustomized = "panelHeroKPIsCustomized"

        // App Group keys cross-process (intents/widgets/share extension).
        // `nonisolated` permite acceso desde contextos no @MainActor (e.g., LastUsedAccountStore
        // en proceso separado del intent host). expensesOnlyMode ya declarada arriba.
        nonisolated static let isProUser = "isProUser"
        nonisolated static let lastUsedAccountID = "lastUsedAccountID"
        /// Cola JSON (`[ApplePayPendingExpense]`) de gastos de Apple Pay que el intent encoló sin
        /// tocar SwiftData; la app los materializa como `InboxDraft` al abrir (ver `ApplePayPendingStore`
        /// / `ApplePayDraftService`). Acumula varios pagos hechos antes de abrir la app.
        nonisolated static let pendingApplePayExpenses = "pendingApplePayExpenses"
    }
}

/// Las versiones del texto de cada permiso de IA. Sube la de un permiso cuando su texto prometa algo nuevo que la
/// persona tiene que ver antes de que ocurra; quien aceptó una versión anterior vuelve a ver el permiso para lo nuevo.
enum AIConsentRevision {
    /// 2 = 2026-11-06: nombres de las compras pequeñas que se repiten, y en la nube todo lo que haga falta.
    static let insights = 2

    /// Permiso de voz y foto. 1 = 2026-11-21: con la foto viajan también los nombres de las cuentas y las reglas de
    /// captura, nunca saldos ni números (parte 2 de la cuenta sola al leer).
    static let processing = 1

    /// El mismo permiso con el texto que hoy se enseña. 2 = 2026-12-31 (YAL-908): al dividir una boleta viajan también los
    /// nombres de las personas. Aparte de `processing` a propósito: lo que ya se hacía (voz, foto, Bandeja con IA) sigue
    /// valiendo con el texto 1, y solo los nombres de la boleta esperan a este (`ReceiptNamesConsent`). Es lo que escribe
    /// quien acepta el permiso.
    static let receiptNames = 2

    /// El permiso de voz y foto aceptado con el texto vigente, leído del almacén.
    static func hasCurrentProcessingConsent(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: AppPreferences.Keys.aiDataConsentAccepted)
            && defaults.integer(forKey: AppPreferences.Keys.aiDataConsentVersion) >= processing
    }

    /// El permiso de Estadísticas aceptado con el texto vigente, leído del almacén (para quien no tiene `AppPreferences`).
    static func hasCurrentInsightsConsent(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: AppPreferences.Keys.aiInsightsConsentAccepted)
            && defaults.integer(forKey: AppPreferences.Keys.aiInsightsConsentVersion) >= insights
    }
}
