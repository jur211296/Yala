//
//  PreferenceSyncService.swift
//  Yala
//
//  Syncs critical user preferences via NSUbiquitousKeyValueStore (iCloud Key-Value)
//  so they propagate across devices. NOT synced: hasCompletedOnboarding (per-device).
//

import Foundation
import WidgetKit

// MARK: - Cross-Device Wipe Notifications

extension Notification.Name {
    /// Fired when a remote device initiated a data wipe.
    /// `userInfo["onboardingAlreadyDone"]` (Bool) indicates whether another device already completed onboarding.
    static let remoteWipeDetected = Notification.Name("remoteWipeDetected")

    /// Fired when a remote device completed onboarding after a wipe.
    /// Used to pull a device out of mid-onboarding and show a sync banner instead.
    static let remoteOnboardingCompleted = Notification.Name("remoteOnboardingCompleted")

    /// Fired when iCloud became available after the container was created without CloudKit.
    static let iCloudMismatchDetected = Notification.Name("iCloudMismatchDetected")
}

// MARK: - Comportamiento de sync de prefs

/// Resolver PURO del comportamiento de las keys sincronizadas: a dónde va una preferencia según
/// dónde vivan los datos de esta sesión.
nonisolated enum PrefsSyncBehavior: Equatable {
    /// `.icloud`: dual-write local+iKV, apply desde iKV (comportamiento de HOY).
    case icloudKeyValue
    /// `.cloud`: local + outbox durable — el backend es la fuente (I13).
    case cloudOutbox

    static func resolve(storageMode: StorageMode) -> PrefsSyncBehavior {
        switch storageMode {
        case .icloud: return .icloudKeyValue
        case .cloud: return .cloudOutbox
        }
    }
}

@MainActor
final class PreferenceSyncService {

    // MARK: - Singleton

    static let shared = PreferenceSyncService()

    // MARK: - Synced Keys
    //
    // La taxonomía de las keys sincronizadas (37 desde el 2026-11-05) (familias de merge + señales + tipos) vive en el helper
    // pure-logic `PrefSyncKey` (SSOT único, `PreferenceMergeLogic.swift`), consumido por AMBAS ramas
    // (`.icloud` iKV y `.cloud` backend). El merge se decide en `PreferenceMergeLogic.decide` (byte-idéntico
    // a la lógica que vivía inline aquí) y el bloque POST-PASS compartido es `applyMergeOutcome`.

    /// Keys for cross-device wipe coordination (iKV = remote, local = UserDefaults)
    private enum WipeKey {
        static let remoteWipe = "lastWipeTimestamp"           // iKV
        static let remoteOnboarding = "lastOnboardingTimestamp" // iKV
        static let localWipe = "lastKnownWipeTimestamp"       // UserDefaults
        static let localOnboarding = "lastKnownOnboardingTimestamp" // UserDefaults
        /// La señal aparcada a la espera de la marca del parque, y desde cuándo (reloj de este dispositivo). Ver
        /// `wipeMarkWait`. Sobreviven a matar la app: el arranque siguiente cierra la espera.
        static let awaitedMarkSignal = "wipeSignal.awaitedMarkSignal"   // UserDefaults
        static let awaitedMarkSince = "wipeSignal.awaitedMarkSince"     // UserDefaults
    }

    /// Key for notification userInfo
    static let onboardingAlreadyDoneKey = "onboardingAlreadyDone"

    private let iKV: OwnerKeyValueWriting = OwnerKeyValueStore.shared
    /// M1: resuelto POR LLAMADA y jamás capturado. Este servicio es un singleton construido en el
    /// bootstrap, mucho antes de que la visita confirme su entrada; con un `let` se quedaría con el
    /// dominio del dueño para toda la vida del proceso, y en la ventana entre `activate` y el
    /// relanzamiento se escribe el consentimiento RGPD de la invitada.
    private var local: UserDefaults { UserDefaults.standard }
    private var isObserverRegistered = false

    // MARK: - Modo Nube (I13) — cola durable de prefs para la rama `.cloud`

    /// Cola durable App Group de las prefs salientes (`.cloud`). `nil` = App Group no disponible. Lazy:
    /// solo se resuelve al primer uso. Vivo: el Modo Nube sirve al 100 % (`CLOUD_MODE_ROLLOUT_PERCENT`), así
    /// que toda cuenta en la nube escribe aquí.
    private lazy var prefsOutbox: PrefsOutbox? = PrefsOutbox()

    /// El `sub` de la sesión Nube actual (owner-scoping M1 del outbox). Inyectable para tests; por
    /// defecto la sesión viva de `CloudAuthService`. Solo se consulta en la rama `.cloud`.
    var cloudUserIDProvider: () -> String? = { CloudAuthService.shared.currentUserID }

    /// Comportamiento resuelto de las 37 keys (ver `PrefsSyncBehavior`).
    private var behavior: PrefsSyncBehavior {
        PrefsSyncBehavior.resolve(storageMode: CloudSyncFlags.storageMode)
    }

    private init() {}

    // MARK: - Timestamps de coordinación (lectura para detección de returning user)

    /// Último timestamp de onboarding completado (KV-store, per-Apple-ID). `0` si
    /// nunca se completó. Sobrevive al uninstall → señal rápida de returning user.
    var lastOnboardingTimestamp: Double { iKV.double(forKey: WipeKey.remoteOnboarding) }

    /// Último timestamp de wipe (KV-store). `0` si nunca hubo wipe.
    var lastWipeTimestamp: Double { iKV.double(forKey: WipeKey.remoteWipe) }

    // MARK: - Bootstrap

    /// Call early in app launch (before services read preferences).
    /// Pulls remote values into UserDefaults and starts observing changes.
    /// Safe to call multiple times (e.g. pull-to-refresh) — observer registered only once.
    func bootstrap() {
        switch behavior {
        case .icloudKeyValue:
            iKV.synchronize()
            // Tras un cierre de sesión, el KV del Apple ID no se aplica hasta que alguien restaure o termine un
            // onboarding (card ij0i, `SignOutPreferenceHold`): quien entra después no hereda el nombre ni la moneda
            // del dueño.
            if !holdsAppleIDPreferences() {
                applyRemoteValues()
            }
        case .cloudOutbox:
            // En la nube las preferencias bajan del backend: la retención del cierre no tiene nada que retener, y
            // olvidada aquí bloquearía el KV si la cuenta vuelve a iCloud.
            SignOutPreferenceHold.release(local)
            // La fuente de las 37 keys es el BACKEND vía `CloudSyncRuntime` (pull + merge en su ciclo);
            // NO se lee iKV aquí. Las señales wipe/onboarding (WipeKeys) SÍ siguen en iKV en ambos modos
            // v1 (su reemplazo por el summary del backend es I14/§k.4 — documentado).
            //
            // CUTOVER S8 (§g.4) — DIFERIDOS #30 CERRADO (I10-wiring w8): el drenaje único iKV→outbox
            // corre vía `drainiKVToOutboxOnceIfNeeded()`, disparado desde `MigrationPhaseStore.configure`
            // (que conoce la fase journaleada — el gate LÍDER-only) y redundantemente aquí (por si el
            // configure corrió ANTES de que la sesión nube tuviera userID). Idempotente por sentinel.
            drainiKVToOutboxOnceIfNeeded()
        }

        // Offline catch-up: process any wipe/onboarding signals that arrived while app was closed
        // (WipeKeys viven en iKV en AMBOS modos v1).
        checkForRemoteWipeSignal()

        guard !isObserverRegistered else { return }
        isObserverRegistered = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(iCloudDidChange(_:)),
            name: OwnerKeyValueStore.didChangeExternallyNotification,
            // El EMISOR real, no la puerta: `object:` filtra por identidad, así que registrar aquí el
            // wrapper daría un observer que no dispara jamás y las prefs de otro dispositivo dejarían
            // de aplicarse en silencio.
            object: OwnerKeyValueStore.notificationSource
        )
    }

    // MARK: - Write (rama por storageMode: `.icloud` dual-write local+iKV · `.cloud` local + outbox)
    //
    // Los call-sites NO cambian (contrato §k.7/#18): la rama vive 100% dentro del service. `local.set`
    // corre SIEMPRE (fuente de lectura local en ambos modos). `appLanguageOverride` entra por su propio
    // `syncLanguageOverride`, porque su destino local es el App Group y no `.standard` (card p9wf).

    func set(string value: String, forKey key: String) {
        local.set(value, forKey: key)
        switch behavior {
        case .icloudKeyValue:
            iKV.setString(value, forKey: key)
            iKV.synchronize()
        case .cloudOutbox:
            enqueuePref(key: key, value: .string(value))
        }
    }

    func set(bool value: Bool, forKey key: String) {
        local.set(value, forKey: key)
        switch behavior {
        case .icloudKeyValue:
            iKV.setBool(value, forKey: key)
            iKV.synchronize()
        case .cloudOutbox:
            enqueuePref(key: key, value: .bool(value))
        }
    }

    func set(int value: Int, forKey key: String) {
        local.set(value, forKey: key)
        switch behavior {
        case .icloudKeyValue:
            iKV.setInt(value, forKey: key)
            iKV.synchronize()
        case .cloudOutbox:
            enqueuePref(key: key, value: .int(value))
        }
    }

    /// El idioma de la app (`appLanguageOverride`), por el canal de esta sesión (card p9wf). Lo llama
    /// `LanguageManager.overrideLanguage` después de escribir el App Group, que es su destino local (el de los widgets).
    /// `nil` = «idioma del sistema»: en `.icloud` se retira la key del iCloud-KV, y en `.cloud` viaja como `""`, que el
    /// merge de los otros dispositivos lee como quitar el override (`PreferenceMergeLogic`, «vacío = removeObject»).
    /// En `.cloud` NO toca el iCloud-KV: es del Apple ID del teléfono, no de la cuenta.
    func syncLanguageOverride(_ value: String?) {
        Self.routeLanguageOverride(value, behavior: behavior, store: iKV) { prefValue in
            enqueuePref(key: PrefSyncKey.appLanguageOverride.rawValue, value: prefValue)
        }
    }

    /// El cuerpo de `syncLanguageOverride`, sin el singleton: lo fija `LanguageOverrideCloudChannelTests`.
    static func routeLanguageOverride(
        _ value: String?, behavior: PrefsSyncBehavior, store: OwnerKeyValueWriting, enqueue: (PrefValue) -> Void
    ) {
        let key = PrefSyncKey.appLanguageOverride.rawValue
        switch behavior {
        case .icloudKeyValue:
            if let value {
                store.setString(value, forKey: key)
            } else {
                store.removeObject(forKey: key)
            }
            store.synchronize()
        case .cloudOutbox:
            enqueue(.string(value ?? ""))
        }
    }

    /// Elimina una pref (G5-B — limpieza del consent de grupos en el sign-out solo-grupos). Cubre las
    /// dos ramas de `PrefsSyncBehavior` para que el borrado no reviva:
    ///  - `.icloudKeyValue`: `removeObject` local + iKV + `synchronize()` — CR-2: sin limpiar el iKV,
    ///    `applyRemoteValues()` del próximo boot RESUCITARÍA el consent (el iKV es la fuente en `.icloud`).
    ///  - `.cloudOutbox`: `removeObject` local + encola el valor CLEARED al outbox. El wire de prefs no
    ///    tiene tombstone; las únicas keys que se borran hoy son `intPresence` (consent), donde `0` ≡
    ///    ausencia (`isAccepted` es `> 0`) → encolar `.int(0)` limpia la fuente backend de forma honesta.
    func remove(forKey key: String) {
        local.removeObject(forKey: key)
        switch behavior {
        case .icloudKeyValue:
            iKV.removeObject(forKey: key)
            iKV.synchronize()
        case .cloudOutbox:
            enqueuePref(key: key, value: .int(0))
        }
    }

    /// Encola una pref en el outbox durable (`.cloud`). El HLC se estampa en el outbox (verdad temporal).
    /// Latencia de subida = cadencia del `CloudSyncRuntime` (≈60s foreground) — decisión v1 (paridad con
    /// la latencia de dominio; NO se hace un push inmediato fuera de diseño).
    private func enqueuePref(key: String, value: PrefValue) {
        guard let prefsOutbox else {
            #if DEBUG
            print("PreferenceSyncService: prefs outbox unavailable — cannot enqueue \(key)")
            #endif
            return
        }
        guard let userID = cloudUserIDProvider() else {
            #if DEBUG
            print("PreferenceSyncService: no cloud userID — cannot owner-scope pref \(key)")
            #endif
            return
        }
        do {
            try prefsOutbox.enqueue(key: key, userID: userID, value: value)
        } catch {
            // Con el archivo ilegible el outbox no escribe nada: lo pendiente se conserva y este cambio no se encola.
            if case PrefsOutboxError.readFailed = error {
                CloudSyncBreadcrumb.prefsOutboxUnreadable(step: "enqueue")
            }
            #if DEBUG
            print("PreferenceSyncService: enqueue pref \(key) failed: \(error)")
            #endif
        }
    }

    /// ¿Llegaría ahora una preferencia a su destino? En la nube el encolado necesita el `userID` de la sesión.
    var canPublish: Bool {
        behavior == .icloudKeyValue || cloudUserIDProvider() != nil
    }

    // MARK: - Zona horaria del teléfono (para el conector de Claude)

    /// Sube la zona del teléfono como `PrefSyncKey.timeZoneIdentifier` si cambió o si aún no llegó a este destino
    /// (`DeviceTimeZoneReport`). Se llama al volver a primer plano. En `.cloud` sin sesión todavía no hace nada ni
    /// marca: el encolado necesita el `userID`, así que se reintenta en el siguiente primer plano.
    func reportDeviceTimeZoneIfNeeded(current: TimeZone = .autoupdatingCurrent) {
        let owner: String
        switch behavior {
        case .icloudKeyValue:
            owner = "icloud"
        case .cloudOutbox:
            guard let userID = cloudUserIDProvider() else { return }
            owner = userID
        }
        let key = PrefSyncKey.timeZoneIdentifier.rawValue
        guard let value = DeviceTimeZoneReport.valueToReport(
            current: current.identifier,
            stored: local.string(forKey: key),
            lastReport: local.string(forKey: DeviceTimeZoneReport.markerKey),
            owner: owner
        ) else { return }
        set(string: value, forKey: key)
        local.set(DeviceTimeZoneReport.marker(owner: owner, identifier: value), forKey: DeviceTimeZoneReport.markerKey)
    }

    // MARK: - Drenaje único iKV → outbox (CUTOVER S8, DIFERIDOS #30 — I10-wiring w8)

    /// SSOT del prefijo en `PrefsCutoverDrain.sentinelPrefix` (#37: la reversa y el sign-out wipe lo
    /// retiran por prefijo — un literal duplicado aquí divergiría en silencio).
    private static let ikvDrainSentinelPrefix = PrefsCutoverDrain.sentinelPrefix

    /// Drena UNA VEZ por userID el estado iKV → outbox de prefs, SOLO en el device LÍDER de la
    /// migración en su ventana post-relaunch (gate por fase journaleada — ver `PrefsCutoverDrain`, que
    /// documenta POR QUÉ un adoptador/follower NO drena: su iKV puede ser más viejo que el backend y el
    /// HLC fresco del enqueue lo haría ganar). Belt: salta keys con entry ya pendiente en el outbox
    /// (un write local post-relaunch es más nuevo que la réplica iKV). El sentinel se estampa SOLO si
    /// el drenaje completó sin fallos de I/O — un fallo parcial reintenta al próximo boot (LWW absorbe
    /// el re-enqueue). Callers: `MigrationPhaseStore.configure` (orden garantizado post-journal) +
    /// `bootstrap()` rama `.cloud` (redundante benigno).
    func drainiKVToOutboxOnceIfNeeded(sentinelDefaults: UserDefaults = .standard) {
        // Behavior y no storageMode a secas: en SECUNDARIA el modo efectivo es `.cloud`, pero el iKV
        // presente es el del DUEÑO — drenarlo al outbox de la invitada subiría SUS valores a la
        // cuenta de ella. Solo el `.cloud` real (sin descriptor) drena.
        guard behavior == .cloudOutbox else { return }
        // Con la LECTURA: un journal que no se deja leer no drena (el centinela no se estampa, reintenta al arrancar).
        guard PrefsCutoverDrain.isLeaderPostRelaunchPhase(MigrationPhaseStore.shared.currentPhaseRead) else { return }
        guard let userID = cloudUserIDProvider() else { return }
        let sentinelKey = Self.ikvDrainSentinelPrefix + userID
        guard !sentinelDefaults.bool(forKey: sentinelKey) else { return }
        guard let prefsOutbox else {
            #if DEBUG
            print("PreferenceSyncService: drain iKV — outbox no disponible (App Group)")
            #endif
            return
        }

        let present = Set(PrefSyncKey.allCases.filter { readRemoteIKV($0) != nil }.map(\.rawValue))
        let pending = Set(prefsOutbox.entries(forUserID: userID).map(\.key))
        let planned = PrefsCutoverDrain.plan(
            allKeys: PrefSyncKey.allCases.map(\.rawValue),
            presentInIKV: present, pendingInOutbox: pending)

        var failures = 0
        for raw in planned {
            guard let key = PrefSyncKey(rawValue: raw), let value = readRemoteIKV(key) else { continue }
            do {
                try prefsOutbox.enqueue(key: raw, userID: userID, value: value)
            } catch {
                failures += 1
                #if DEBUG
                print("PreferenceSyncService: drain iKV — enqueue \(raw) falló: \(error)")
                #endif
            }
        }
        if failures == 0 {
            sentinelDefaults.set(true, forKey: sentinelKey)
        }
        CloudSyncBreadcrumb.prefsCutoverDrained(count: planned.count - failures, failures: failures)
    }

    // MARK: - La retención del cierre de sesión (card ij0i)

    /// ¿Sigue retenido el iCloud-KV del Apple ID? Con el onboarding ya hecho la retención no tiene a quién proteger —quien
    /// usa la app ya eligió lo suyo— y se suelta aquí: es la red de los caminos que completan el onboarding sin pasar por
    /// `signalOnboardingCompleted` (el adopt de una cuenta en la nube que sale antes de arrancar en `.cloud`, el invitado
    /// que ya tenía cuenta). Sin ella, esa sesión no recibiría nunca lo que cambian sus otros dispositivos (review del
    /// lote N4).
    private func holdsAppleIDPreferences() -> Bool {
        guard SignOutPreferenceHold.isArmed(local) else { return false }
        guard !local.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding) else {
            SignOutPreferenceHold.release(local)
            return false
        }
        return true
    }

    /// Suelta la retención del iCloud-KV que arma el cierre de sesión y, si estaba armada y la sesión va por el KV,
    /// aplica en el acto las preferencias del Apple ID. Lo llaman quienes presentan Restaurar al abrirla: restaurar es
    /// decir «soy el dueño de este Apple ID», y el resumen del restore necesita su `userName`
    /// (`ICloudAccountSummary.isFullyPrefilled`). Sin retención no hace nada.
    func releaseSignOutPreferenceHoldForRestore() {
        guard SignOutPreferenceHold.release(local), behavior == .icloudKeyValue else { return }
        iKV.synchronize()
        applyRemoteValues()
    }

    // MARK: - Apply Detected Defaults (Risk 1 — "data found" with no currency)

    /// Sets sensible defaults when iCloud data arrives but no preferences exist.
    /// Guards on nil currency — only runs once.
    func applyDetectedDefaultsIfNeeded() {
        guard local.string(forKey: PrefSyncKey.defaultCurrencyCode.rawValue) == nil else { return }

        let currency = CurrencyDefaults.detectCurrencyFromRegion()
        set(string: currency.rawValue, forKey: PrefSyncKey.defaultCurrencyCode.rawValue)
        set(string: DetailPeriod.thisMonth.rawValue, forKey: PrefSyncKey.defaultPeriod.rawValue)

        // Push to SessionState (already alive as singleton)
        SessionState.shared.selectedPeriod = .thisMonth

        #if DEBUG
        print("PreferenceSyncService: Applied detected defaults — currency=\(currency.rawValue)")
        #endif
    }

    // MARK: - Remote → Local merge (`.icloud`: iKV → local + SessionState)

    /// Merges iKV values into UserDefaults and pushes to SessionState. Byte-idéntico al comportamiento
    /// previo: la decisión per-key vive en `PreferenceMergeLogic.decide` (oráculo-primero) y el bloque
    /// POST-PASS compartido es `applyMergeOutcome`.
    private func applyRemoteValues() {
        var formattingChanged = false
        var weekdayChanged = false
        for key in PrefSyncKey.allCases {
            applyMergeDecision(
                for: key, remote: readRemoteIKV(key),
                formattingChanged: &formattingChanged, weekdayChanged: &weekdayChanged
            )
        }
        applyMergeOutcome(formattingChanged: formattingChanged, weekdayChanged: weekdayChanged)
    }

    // MARK: - Remote → Local merge (`.cloud`: backend pull → local + SessionState)

    /// Aplica las prefs bajadas del backend (`/prefs/pull`). Reusa `PreferenceMergeLogic` + el POST-PASS
    /// compartido → las semánticas NO-LWW (rank, vacío-válido) se resuelven client-side igual que en iKV.
    /// Lo invoca `CloudSyncRuntime` tras el pull. Una key desconocida se ignora (forward-compat).
    func applyPulledPrefs(_ prefs: [PulledPref]) {
        guard !prefs.isEmpty else { return }
        var formattingChanged = false
        var weekdayChanged = false
        for pref in prefs {
            guard let key = PrefSyncKey(rawValue: pref.key) else { continue }
            let remote: PrefValue? = pref.value.map { PrefValueCodec.decode($0, as: key.kind) }
            applyMergeDecision(
                for: key, remote: remote,
                formattingChanged: &formattingChanged, weekdayChanged: &weekdayChanged
            )
        }
        applyMergeOutcome(formattingChanged: formattingChanged, weekdayChanged: weekdayChanged)
    }

    // MARK: - Per-key apply (compartido por ambas ramas)

    /// Aplica la decisión de merge de UNA key a su destino local (UserDefaults standard, o el App Group
    /// suite para `appLanguageOverride`) y acumula las señales de side-effect.
    private func applyMergeDecision(
        for key: PrefSyncKey, remote: PrefValue?,
        formattingChanged: inout Bool, weekdayChanged: inout Bool
    ) {
        let k = key.rawValue
        let isLanguage = (key == .appLanguageOverride)
        let localValue: PrefValue? = isLanguage ? readLanguageSuite() : readLocal(key)

        let decision = PreferenceMergeLogic.decide(key: key, remote: remote, local: localValue)

        // Antes de escribir: con el día nuevo, un ciclo del de antes ya no se reconoce.
        if key == .payCycleDay, decision.write != .skip { SessionState.shared.forgetPastPayCycle() }
        if key == .tagsSortOrderNames, decision.write != .skip { TagOrderUpload.noteOrderArrived(defaults: local) }
        if key == .temaDeLaApp, decision.write != .skip { TemaEnLaCuenta.noteArrived(defaults: local) }
        if decision.write != .skip { InsightsVisibilityUpload.note(key, defaults: local, resolved: true) }

        switch decision.write {
        case .skip:
            break
        case .set(let value):
            if isLanguage {
                // Storage es App Group suite (compartido con widgets), NO standard.
                LanguageManager.sharedDefaults.set(value.stringValue ?? "", forKey: k)
            } else {
                writeLocal(key, value)
            }
        case .remove:
            // Solo `appLanguageOverride` con remoto vacío → quitar el override.
            LanguageManager.sharedDefaults.removeObject(forKey: k)
        }

        if let signal = decision.signal {
            switch signal {
            case .formatting: formattingChanged = true
            case .weekday: weekdayChanged = true
            case .language: NotificationCenter.default.post(name: .languageDidChange, object: nil)
            case .cashFlowPlan: SessionState.shared.incrementDataVersion()
            case .payCycle:
                if CicloDeCobroStore.shared.adoptRemoteValues() { SessionState.shared.paydayDidChange() }
            case .mainFigure: CifraGrandeStore.shared.adoptRemoteValue()
            case .notices:
                if AvisosEnLaCuenta.adoptar(key, defaults: local) { AppBootstrapper.shared.reprogramarAvisosPorAjustes() }
            }
        }
    }

    /// Lee el value remoto de iKV para `key`, normalizado por presencia (nil = key ausente).
    private func readRemoteIKV(_ key: PrefSyncKey) -> PrefValue? {
        Self.readRemote(key, from: iKV)
    }

    /// Lee el value local actual (UserDefaults standard) para `key`. Ints devuelven `.int(0)` cuando la
    /// key está ausente (paridad con `UserDefaults.integer` y con el diff-check previo).
    private func readLocal(_ key: PrefSyncKey) -> PrefValue? {
        Self.readLocal(key, from: local)
    }

    /// Los dos lectores de arriba, sin el singleton: los mismos que usa el merge, para que un test pueda afirmar
    /// qué haría `applyRemoteValues` con un store y un dominio suyos (`PrivateBirthKeyValueHandoverTests`).
    static func readRemote(_ key: PrefSyncKey, from store: OwnerKeyValueWriting) -> PrefValue? {
        let k = key.rawValue
        guard store.object(forKey: k) != nil else { return nil }
        switch key.kind {
        case .string: return .string(store.string(forKey: k) ?? "")
        case .bool: return .bool(store.bool(forKey: k))
        case .int: return .int(Int(store.longLong(forKey: k)))
        }
    }

    static func readLocal(_ key: PrefSyncKey, from local: UserDefaults) -> PrefValue? {
        let k = key.rawValue
        switch key.kind {
        case .string:
            return local.string(forKey: k).map { .string($0) }
        case .bool:
            return local.object(forKey: k) != nil ? .bool(local.bool(forKey: k)) : nil
        case .int:
            return .int(local.integer(forKey: k))
        }
    }

    /// Lee el value actual del override de idioma desde el App Group suite (destino de esa key).
    private func readLanguageSuite() -> PrefValue? {
        let k = PrefSyncKey.appLanguageOverride.rawValue
        let suite = LanguageManager.sharedDefaults
        return suite.object(forKey: k) != nil ? .string(suite.string(forKey: k) ?? "") : nil
    }

    /// Escribe un `PrefValue` en UserDefaults standard para `key`.
    private func writeLocal(_ key: PrefSyncKey, _ value: PrefValue) {
        let k = key.rawValue
        switch value {
        case .string(let s): local.set(s, forKey: k)
        case .bool(let b): local.set(b, forKey: k)
        case .int(let i): local.set(i, forKey: k)
        }
    }

    // MARK: - POST-PASS compartido (SessionState + formattingVersion + firstWeekday App Group)

    /// Empuja el estado post-merge a `SessionState` y ejecuta los side-effects agregados. Compartido por
    /// AMBAS ramas (`applyRemoteValues` y `applyPulledPrefs`) — byte-idéntico al bloque previo.
    private func applyMergeOutcome(formattingChanged: Bool, weekdayChanged: Bool) {
        // Push to SessionState (critical: init() already ran with possibly empty values)
        if let period = DefaultPeriodStorage.read(local) {
            SessionState.shared.selectedPeriod = period
        }

        // expensesOnlyMode didSet propagates to app group + WidgetCenter.
        // Guard against assigning when the key is absent: Swift's didSet fires even
        // when the value doesn't change, which would write the default `false` to
        // UserDefaults and contaminate fresh-install detection in OnboardingView.
        if local.object(forKey: PrefSyncKey.expensesOnlyMode.rawValue) != nil {
            SessionState.shared.isExpensesOnlyMode = local.bool(forKey: PrefSyncKey.expensesOnlyMode.rawValue)
        }

        // financialMindset (educational UI only)
        if let mindset = local.string(forKey: PrefSyncKey.financialMindset.rawValue), !mindset.isEmpty {
            SessionState.shared.financialMindset = mindset
        }

        // Trigger UI refresh when formatting preferences change remotely
        if formattingChanged {
            SessionState.shared.formattingVersion += 1
        }

        // Sync firstWeekday to App Group for widgets
        if weekdayChanged {
            if let defaults = UserDefaults(suiteName: SharedContainerService.appGroupIdentifier) {
                defaults.set(local.integer(forKey: PrefSyncKey.firstWeekday.rawValue), forKey: "firstWeekday")
            }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    // MARK: - Cross-Device Wipe Signaling

    /// Called by DataWipeService BEFORE deleting data — signals other devices that a wipe occurred.
    ///
    /// `date` es la hora de la señal: «Vaciar datos» escribe antes, con esa misma hora, el reparto de lo que repone
    /// (`GroupsRemoteWipeDivision`), y este `synchronize` sube los dos cambios juntos.
    func signalWipeInitiated(at date: Date = .now) {
        let timestamp = date.timeIntervalSince1970
        iKV.setDouble(timestamp, forKey: WipeKey.remoteWipe)
        iKV.synchronize()

        // Save locally so THIS device doesn't react to its own signal
        local.set(timestamp, forKey: WipeKey.localWipe)

        #if DEBUG
        print("PreferenceSyncService: Signaled wipe initiated (timestamp=\(timestamp))")
        #endif
    }

    /// **«Vaciar datos» que se queda en el Panel: la señal, y con ella la marca de que el parque sigue** (encargo S27i,
    /// 2026-10-29). El origen ya no repite la bienvenida, así que nadie va a escribir `lastOnboardingTimestamp` después del
    /// vaciado, y sin esa marca el otro dispositivo leía la señal como «empieza de cero»: le reseteaba los ajustes y lo
    /// mandaba al onboarding. Con la marca entra por la rama de siempre de «otro dispositivo ya siguió» (`skipOnboarding`):
    /// se queda en la app, corta con `fleetStartedOver` y conserva lo que el origen conserva.
    ///
    /// **La marca va un milisegundo por detrás de la señal y se escribe ANTES que ella, en el mismo `synchronize`.** Tiene que
    /// ser estrictamente mayor (`onboardingAlreadyDone` es `remoteOnboarding > remoteWipe`), y el iCloud KV no garantiza el
    /// orden de entrega entre claves: si la marca llega sola, el «Caso B» del receptor la ignora (no está a mitad de
    /// onboarding) y la señal que llega después ya la encuentra; si llega antes la señal sola, el receptor cae al camino
    /// viejo —onboarding—, que es el residual aceptado.
    func signalWipeKeepingSetup(at date: Date) {
        let onboarding = date.timeIntervalSince1970 + 0.001
        iKV.setDouble(onboarding, forKey: WipeKey.remoteOnboarding)
        local.set(onboarding, forKey: WipeKey.localOnboarding)
        signalWipeInitiated(at: date)
    }

    /// Called after onboarding completes — signals other devices that onboarding is done.
    func signalOnboardingCompleted() {
        // Quien terminó el onboarding ya eligió lo suyo: la retención del cierre (card ij0i) se suelta sin aplicar.
        SignOutPreferenceHold.release(local)
        let timestamp = Date.now.timeIntervalSince1970
        iKV.setDouble(timestamp, forKey: WipeKey.remoteOnboarding)
        iKV.synchronize()

        // Save locally to avoid redundant processing
        local.set(timestamp, forKey: WipeKey.localOnboarding)

        #if DEBUG
        print("PreferenceSyncService: Signaled onboarding completed (timestamp=\(timestamp))")
        #endif
    }

    /// Checks for remote wipe/onboarding signals and posts notifications.
    /// Called from iCloudDidChange and bootstrap (offline catch-up).
    private func checkForRemoteWipeSignal() {
        Self.checkForRemoteWipeSignal(
            iKV: iKV,
            local: local,
            isWipingData: SessionState.shared.isWipingData,
            submit: { RouterEntryGate.shared.submit($0) },
            postRemoteOnboardingCompleted: {
                NotificationCenter.default.post(name: .remoteOnboardingCompleted, object: nil)
            },
            scheduleRecheck: { [weak self] delay in self?.scheduleWipeMarkRecheck(after: delay) })
    }

    /// La vuelta que cierra la espera de la marca (`wipeMarkWait`) si en ese rato no llega ningún cambio del KV. Una sola
    /// a la vez: la que llega después sustituye a la anterior.
    private var wipeMarkRecheckTask: Task<Void, Never>?

    private func scheduleWipeMarkRecheck(after delay: TimeInterval) {
        wipeMarkRecheckTask?.cancel()
        wipeMarkRecheckTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(delay))
            } catch {
                return
            }
            self?.checkForRemoteWipeSignal()
        }
    }

    /// **Cuánto espera el receptor la marca del parque antes de decidir** (ticket
    /// `wipe-signal-arriving-before-the-fleet-mark-takes-the-origin-seed`). `signalWipeKeepingSetup` sube la marca
    /// (`lastOnboardingTimestamp`) y la señal (`lastWipeTimestamp`) en el mismo `synchronize`, pero el iCloud KV no garantiza
    /// el orden de entrega entre claves. Si la señal llega sola, decidir en el acto es decidir «el parque empezó de cero»:
    /// el receptor resetea sus ajustes, vuelve al onboarding y su corte se lleva la semilla de categorías del origen y sus
    /// recordatorios, que viajan borrados al origen. Con la espera, una señal sin marca se aparca y se decide cuando llega la
    /// marca o cuando pasa este rato; un vaciado de los de antes (el origen sí repite la bienvenida) solo se retrasa esto.
    static let wipeMarkWait: TimeInterval = 20

    /// **El cuerpo de la detección, sin el singleton** (card os7l, 2026-11-05; ticket
    /// `remote-wipe-receiver-has-no-behaviour-test`). Recibe el iCloud-KV y el dominio local, y lo que hace con lo que
    /// detecta —encolar el intent, avisar del onboarding remoto— va por los dos cierres: así un test puede afirmar el
    /// COMPORTAMIENTO («sesión en la nube + señal remota ⇒ cero intents», con su control en una sesión privada) en vez de
    /// solo el cableado. El modo de almacenamiento sigue leyéndose de `CloudSyncFlags.storageMode`, que los tests fijan
    /// con su override: la sentencia del eje es la que fija `RemoteWipeSignalWiringTests`. Mismo molde que
    /// `readRemote(_:from:)`/`readLocal(_:from:)`.
    static func checkForRemoteWipeSignal(
        iKV: OwnerKeyValueWriting,
        local: UserDefaults,
        isWipingData: Bool,
        submit: (RouterIntent) -> Void,
        postRemoteOnboardingCompleted: () -> Void,
        now: Date = .now,
        scheduleRecheck: (TimeInterval) -> Void = { _ in }
    ) {
        let remoteWipe = iKV.double(forKey: WipeKey.remoteWipe)
        let localWipe = local.double(forKey: WipeKey.localWipe)
        let remoteOnboarding = iKV.double(forKey: WipeKey.remoteOnboarding)
        let localOnboarding = local.double(forKey: WipeKey.localOnboarding)

        // Bug #6 P0 mitigation: evaluate the decider at SIGNAL TIME (not drain
        // time). If hasCompletedOnboarding=false right now (fresh-install with
        // contaminated KV-Store), don't submit the intent — otherwise the
        // readiness gate would park it across the onboarding session and
        // process it post-onboarding, wiping the user's fresh data.
        //
        // Una función y no un valor: la usan la señal nueva (caso A) y la que se cierra tras esperar la marca (caso A2), y
        // la segunda decide con lo que valga AL CERRARSE, no con lo de hace 20 s.
        func decideNow() -> RemoteWipeSignalDecision {
            let hasCompletedOnboarding = local.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding)
            // El eje de SESIÓN, evaluado aquí y no solo en el drenaje: este es el punto donde la señal
            // se DETECTA, y el `submit` de abajo es lo único que la hace viajar. Una sesión en la nube
            // (E) o solo-grupos (F) ni siquiera pone el intent en la cola. La marca de abajo
            // (`WipeKey.localWipe`) sale incondicionalmente, así que la señal queda procesada.
            let sessionObeysWipeSignal = DestructiveScopeLogic.wipeSignalObeyedByThisSession(
                confirmedPrivateSession: PrivateSessionMark.confirmedPrivateSession(local),
                storageMode: CloudSyncFlags.storageMode,
                personalMountAttachesMirror: RemoteWipeMirrorWitness.mountAttachesMirror())
            let decision = RemoteWipeSignalDecider.decide(
                hasCompletedOnboarding: hasCompletedOnboarding,
                isWipingData: isWipingData,
                hasRemoteWipeTimestamp: remoteWipe > 0,
                sessionObeysWipeSignal: sessionObeysWipeSignal
            )
            return decision
        }

        // El ÚNICO emisor del intent: lo llaman la señal nueva con su marca (caso A) y la espera cerrada (caso A2), los
        // dos después de consumir la señal y de pasar por `decideNow()`.
        func submitRemoteWipe(skipOnboarding: Bool) {
            submit(.remoteWipe(skipOnboarding: skipOnboarding))
        }

        // Caso A: Nueva señal de wipe (remoteWipe > localWipe)
        if remoteWipe > 0 && remoteWipe > localWipe {
            // Mark as processed so we don't react again
            local.set(remoteWipe, forKey: WipeKey.localWipe)
            // Una espera de una señal anterior ya no vale: manda esta.
            local.removeObject(forKey: WipeKey.awaitedMarkSignal)
            local.removeObject(forKey: WipeKey.awaitedMarkSince)

            let onboardingAlreadyDone = remoteOnboarding > remoteWipe

            let decision = decideNow()

            #if DEBUG
            // `shouldMark` va en el log porque desde el eje de sesión un `shouldProcess=false` ya no
            // dice por qué: puede ser una instalación sin estado local o una sesión que no obedece.
            print("PreferenceSyncService: Remote wipe detected (onboardingAlreadyDone=\(onboardingAlreadyDone), shouldProcess=\(decision.shouldProcess), shouldMark=\(decision.shouldMarkSignalsAsProcessed))")
            #endif

            // Mid-onboarding silencing: mark BOTH timestamps so neither Caso A nor B
            // re-fires post-onboarding. Mirrors ContentView.markRemoteSignalsAsProcessed.
            if decision.shouldMarkSignalsAsProcessed {
                if remoteOnboarding > 0 {
                    local.set(remoteOnboarding, forKey: WipeKey.localOnboarding)
                }
            }

            guard decision.shouldProcess else { return }

            // Sin la marca del parque, todavía no se decide: puede venir detrás (ver `wipeMarkWait`). La señal ya quedó
            // consumida arriba; lo que se apunta es la espera, y la cierra el caso A2.
            if !onboardingAlreadyDone {
                local.set(remoteWipe, forKey: WipeKey.awaitedMarkSignal)
                local.set(now.timeIntervalSince1970, forKey: WipeKey.awaitedMarkSince)
                scheduleRecheck(wipeMarkWait)
                return
            }

            submitRemoteWipe(skipOnboarding: onboardingAlreadyDone)
            return
        }

        // Caso A2: la señal de arriba, aparcada esperando la marca del parque. Se cierra cuando llega la marca o cuando
        // vence la espera, lo que pase antes. Va antes del caso B: la marca que llega aquí no es un onboarding remoto
        // «después de un vaciado ya procesado», es la otra mitad de esta misma señal.
        let awaitedSignal = local.double(forKey: WipeKey.awaitedMarkSignal)
        if awaitedSignal > 0 && awaitedSignal == remoteWipe && remoteWipe == localWipe {
            let onboardingAlreadyDone = remoteOnboarding > remoteWipe
            let since = local.double(forKey: WipeKey.awaitedMarkSince)
            let elapsed = now.timeIntervalSince1970 - since
            // Un reloj que va hacia atrás (elapsed < 0) no alarga la espera: se cierra.
            if !onboardingAlreadyDone && elapsed >= 0 && elapsed < wipeMarkWait {
                scheduleRecheck(wipeMarkWait - elapsed)
                return
            }
            local.removeObject(forKey: WipeKey.awaitedMarkSignal)
            local.removeObject(forKey: WipeKey.awaitedMarkSince)

            #if DEBUG
            print("PreferenceSyncService: Awaited wipe mark resolved (onboardingAlreadyDone=\(onboardingAlreadyDone), waited=\(elapsed)s)")
            #endif

            // Lo que valga AHORA: en la espera pudo cambiar la sesión o empezar otro borrado.
            let decision = decideNow()
            guard decision.shouldProcess else { return }
            submitRemoteWipe(skipOnboarding: onboardingAlreadyDone)
            return
        }

        // Caso B: Wipe ya procesado, pero onboarding remoto nuevo
        // (another device completed onboarding after a wipe we already processed)
        if remoteWipe > 0 && remoteWipe == localWipe
            && remoteOnboarding > remoteWipe
            && remoteOnboarding > localOnboarding {

            local.set(remoteOnboarding, forKey: WipeKey.localOnboarding)

            #if DEBUG
            print("PreferenceSyncService: Remote onboarding completed after wipe")
            #endif

            // Dual-path: also post to NotificationCenter so the ContentView
            // observer can dismiss a visible onboarding screen INSTANTLY,
            // bypassing the readiness gate (which blocks .contentView drain
            // while showOnboarding=true — defeating the purpose of this signal).
            postRemoteOnboardingCompleted()
            submit(.remoteOnboardingCompleted)
        }
    }

    // MARK: - External Change Observer

    @objc private func iCloudDidChange(_ notification: Notification) {
        Task { @MainActor in
            // En `.cloud` las 37 keys NO vienen de iKV (el backend es la fuente) → solo se procesan las
            // señales wipe/onboarding, que SÍ viven en iKV en ambos modos v1. En `.icloud`, ambos.
            switch self.behavior {
            case .icloudKeyValue:
                if !self.holdsAppleIDPreferences() {
                    self.applyRemoteValues()
                }
                self.checkForRemoteWipeSignal()
            case .cloudOutbox:
                self.checkForRemoteWipeSignal()
            }

            #if DEBUG
            print("PreferenceSyncService: Applied remote iKV changes")
            #endif
        }
    }
}
