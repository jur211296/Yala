//
//  PreferenceMergeLogic.swift
//  Yala
//
//  Lógica PURA de merge de las preferencias sincronizadas (Modo Nube, I13). Extracción ORÁCULO-PRIMERO
//  del switch de `PreferenceSyncService.applyRemoteValues()`: el comportamiento por-familia es
//  BYTE-IDÉNTICO al de hoy (la rama iKV no cambia). Lo consumen AMBAS ramas:
//    - `.icloud`: el service lee remoto de iKV + local de UserDefaults, construye `PrefValue`, llama
//      `decide`, aplica la escritura (misma que hoy) — sin cambio de comportamiento.
//    - `.cloud`: el service lee remoto del pull (TEXT decodificado por `PrefValueCodec`) + local, y
//      aplica idéntico → las semánticas NO-LWW (rank de onboarding, vacío-válido del Panel) se
//      resuelven client-side en el READ, exactamente como con iKV (decisión del plan §Decisiones).
//
//  4 semánticas del inventario (§I13-INVENTARIO):
//    1. Strings con guard NO-VACÍO (12) — remoto presente y no vacío y distinto → aplica.
//    2. Strings del Panel donde "" es estado VÁLIDO (8) — por presencia; "" se escribe.
//    3. Bools por presencia (10) — presente → set incondicional (paridad exacta: hoy NO hay diff-check).
//    4. Ints por presencia (3) — presente y distinto → set (+ señal de formato/weekday).
//    + `appLanguageOverride`: destino App Group suite, vacío = removeObject, señal `.language`.
//
//  `nonisolated`: lógica pura sin relación con el main actor (se testea directa; el service la invoca
//  desde `@MainActor`).
//
//  **Aquí vivió una familia de merge NEVER-DOWNGRADE hasta el 2026-09-13, y su retirada cierra un daño
//  que costó caro:** el flag que decidía la shell viajaba por este canal y se resolvía por rango, así que
//  el valor de OTRO dispositivo del mismo Apple ID le ganaba al de éste y le recortaba la shell al dueño,
//  sin vuelta atrás por el canal. El eje que decide la shell es hoy un hecho del DISPOSITIVO (`PrivateSessionMark`) y por
//  definición no viaja. La lección que queda: **antes de sincronizar una preferencia, pregunta de quién
//  es el hecho** — si describe el teléfono y no a la persona, no va al canal.
//

import Foundation

// MARK: - Familia de merge

/// La familia de merge de una key sincronizada. Determina la semántica que aplica `decide`.
nonisolated enum PrefFamily {
    /// Strings con guard no-vacío (12). Aplica si remoto presente, no vacío y distinto del local.
    case stringGuardNonEmpty
    /// Strings del Panel donde "" es estado válido (8). Aplica por presencia si difiere (incl. "").
    case panelPresenceEmptyValid
    /// Bools por presencia (10). Aplica (set incondicional) si remoto presente — SIN diff-check (oráculo).
    case boolPresence
    /// Ints por presencia (3). Aplica si remoto presente y distinto.
    case intPresence
    /// `appLanguageOverride`: destino App Group suite; vacío = remove; señal `.language`.
    case appLanguageOverride
}

// MARK: - Señal de side-effect

/// Señal agregada que dispara el bloque POST-PASS del service (`applyMergeOutcome`) o el post inline.
/// Se emite SOLO cuando la escritura NO es `.skip`.
nonisolated enum PrefSideSignal {
    /// Cambió una preferencia de FORMATO (`currencyDisplayFormat`/`decimalPlaces`) → `formattingVersion += 1`.
    case formatting
    /// Cambió `firstWeekday` → re-espejo a App Group + `WidgetCenter.reloadAllTimelines()`.
    case weekday
    /// Cambió `appLanguageOverride` → post `.languageDidChange` (re-render de UI en caliente).
    case language
    /// Cambió lo apagado en «Considerar a futuro» del flujo de caja → `dataVersion` (Panel, flujo de caja, Tendencias y
    /// widget recalculan con la cifra nueva).
    case cashFlowPlan
    /// Cambió el día en que te pagan, o si Presupuestos va por «Mi mes» → `CicloDeCobroStore` vuelve a leer y, con «Mi mes»
    /// puesto, las pantallas recalculan.
    case payCycle
    /// Cambió la cifra que se ve en grande → `CifraGrandeStore` vuelve a leer.
    case mainFigure
    /// Cambió un ajuste de avisos → `AvisosEnLaCuenta` lo pasa al App Group y los avisos se vuelven a programar.
    case notices
}

// MARK: - PrefSyncKey (SSOT de la taxonomía)

/// Las keys sincronizadas cross-device (SSOT único: el service itera `allCases`). `rawValue` = la key
/// EXACTA de UserDefaults / iKV / backend (no renombrar: rompería la persistencia y el matching).
///
/// El orden de los cases NO importa para el merge (cada key es independiente). El conteo actual es **67**
/// (+1 el 2026-11-05: `timeZoneIdentifier`, la zona del teléfono para el conector de Claude; +1 el 2026-11-16:
/// `panelMoneyAccountOverrides`, qué cuentas suman en «Tu dinero hoy»; +1 el 2026-11-16: `accountCardDesigns`, el diseño
/// de la tarjeta de cada cuenta; +1 el 2026-11-18: `userProfileStyle`, la personalización del perfil; +1 el 2026-11-19:
/// `cashFlowFutureExcludedFixed`, lo apagado en «Considerar a futuro» del flujo de caja; +3 el 2026-12-30: las de «Mi mes»,
/// que también se cambian en la web; +1 el 2026-12-30: `tagsSortOrderNames`, el orden de las etiquetas;
/// +1 el 2026-12-30: `bandejaSugeridosIA`, la marca «Sugerido por Yala IA» de la Bandeja; +7 el 2026-12-30:
/// los `insightsShow…`, qué enseña el Resumen de Estadísticas; +1 el 2026-12-30: `mainFigure`, la cifra que se ve en grande;
/// +6 el 2026-12-31: los cuatro de la mascota, `showWidgetHints` y `temaDeLaApp`; +7 el 2026-12-31: los ajustes de avisos)
/// (34 hasta I13; I14 P5 añadió `cloudConsentAcceptedAt` + `cloudConsentTextVersion`; C1 SACÓ las dos del
/// consent de Grupos — ver el bloque de abajo; y el barrido del 2026-09-13 se llevó las dos del modelo
/// viejo de sesiones, que describían el dispositivo y no a la persona).
nonisolated enum PrefSyncKey: String, CaseIterable {
    // Strings guard no-vacío (17)
    case defaultCurrencyCode
    case userName
    case defaultPeriod
    case secondaryCurrencies
    case userProfileIcon
    case currencyDisplayFormat
    case voiceLanguage
    case autoFocusField
    case accountsSortOrderNames
    // El orden de las etiquetas (YAL-871): los nombres separados por «|», como el de las cuentas. También se cambia en la web.
    case tagsSortOrderNames
    // Qué cifra se ve en grande en el Panel, Estadísticas y Registros (YAL-881): «saldo», «dinero» o «queda»
    // (`CifraGrandeStore`). También se cambia en la web.
    case mainFigure = "cifraGrande.elegida"
    // El tema elegido en el iPhone, solo para que Yala web abra con el mismo (YAL-883, `TemaEnLaCuenta`). Ningún teléfono lo
    // aplica: cada uno sigue con el suyo.
    case temaDeLaApp
    // De cuándo a cuándo es el silencio, en minutos del día: «1320-420» (YAL-884, `AvisosEnLaCuenta`).
    case avisosSilencioHoras = "avisos24.silencio.horas"
    case insightsTone
    case insightsFocus
    case financialMindset
    // La zona IANA del teléfono (2026-11-05). La escribe la app sola (`reportDeviceTimeZoneIfNeeded`), no el
    // usuario; la lee el conector de Claude para saber qué día es hoy (`mcp/src/toolCore.ts`, `zoneOf`). Con dos
    // teléfonos en zonas distintas gana el último que vuelve a primer plano (LWW normal de las prefs).
    case timeZoneIdentifier
    // Merge especial: App Group suite + remove-on-empty + languageDidChange
    case appLanguageOverride
    // Strings del Panel donde "" es válido (8)
    case panelTendenciasOrder
    case panelTendenciasHidden
    case panelDistribucionOrder
    case panelDistribucionHidden
    case panelPlanificacionOrder
    case panelPlanificacionHidden
    case panelSectionsHidden
    case panelSectionsOrder
    // Qué cuentas suman en «Tu dinero hoy» del hero del Panel (2026-11-16): solo las que la persona cambió respecto al
    // valor de su tipo, «shortcutID:1|0» separadas por coma (`PanelMoneyScopeLogic`). "" es válido: nada cambiado.
    case panelMoneyAccountOverrides
    // El diseño de la tarjeta de cada cuenta del carrusel «Tus finanzas» (2026-11-16): JSON compacto por `shortcutID` con
    // solo las cuentas cambiadas (`CardDesignLogic`). "" es válido: todas con su diseño por defecto.
    case accountCardDesigns
    // La personalización del perfil (2026-11-18): avatar con símbolo, emoji o iniciales, su color y el fondo de la tarjeta,
    // JSON corto (`ProfileStyleLogic`). El símbolo sigue en `userProfileIcon`. "" es válido: el perfil de siempre, y volver
    // a él tiene que viajar.
    case userProfileStyle
    // Lo apagado en «Considerar a futuro» del flujo de caja (2026-11-19): lista JSON de claves estables de fijos
    // (`FlujoFijosAFuturo`). "" es válido: todo encendido, y volver a encenderlo todo tiene que viajar.
    case cashFlowFutureExcludedFixed
    // «Mi mes» como período predeterminado (YAL-858): «payCycle», «lastPayCycle» o "", que es «ya no». `defaultPeriod` lleva el
    // período parecido que leen las versiones que no lo conocen (`DefaultPeriodStorage`).
    case payCycleDefaultPeriod = "cicloDeCobro.periodoPredeterminado"
    // La cuenta y la categoría que propuso Yala IA en los últimos 50 pendientes de la Bandeja (YAL-877): «instante:cuenta:
    // subcategoría» separadas por coma (`AvisoBancoSugeridos`). La lee la web para enseñar «Sugerido por Yala IA».
    case bandejaSugeridosIA
    // Bools por presencia (29)
    case budgetAlertsEnabled
    case expensesOnlyMode
    case colorfulIcons
    case showVariations
    case panelAccountsCollapsed
    case includeGroupTransactionsInFeed
    case includeGroupsInPanelTotal
    case includeGroupTransactionsInStats
    case bridgeGroupExpensesToPersonalAccounts
    case groupSettlementRemindersEnabled
    // Presupuestos enseña los mensuales por «Mi mes» (YAL-858).
    case payCycleBudgets = "cicloDeCobro.presupuestos"
    // Qué enseña el Resumen de Estadísticas, de «Personalizar resumen» (YAL-875). La web lo respeta y no lo cambia.
    case insightsShowQuickStats
    case insightsShowPendingPayments
    case insightsShowSubscriptions
    case insightsShowBudgetsAtRisk
    case insightsShowWeekday
    case insightsShowNature
    case insightsShowTexts
    // Los «?» de las gráficas y dónde aparece la mascota (YAL-883). También se cambian en la web.
    case showWidgetHints
    case mascotaVisible
    case mascotaEnVacios
    case mascotaEnPresupuestos
    case mascotaEnGrupos
    // Los ajustes de avisos de 2.4 (YAL-884). Mandan en el App Group; aquí va la copia que viaja (`AvisosEnLaCuenta`). También se
    // cambian en la web.
    case avisosGeneral = "avisos24.general"
    case avisosSilencio = "avisos24.silencio.encendido"
    case avisosGastosPorRevisar = "avisos24.gastosPorRevisar"
    case avisosTarjeta = "avisos24.tarjeta"
    case avisosPrestamos = "avisos24.prestamos"
    case avisosInteligentes = "avisos24.presupuestoInteligente"
    // Ints por presencia (5 — +2 en I14 P5)
    case firstWeekday
    case decimalPlaces
    case averageLineMode
    // El día en que te pagan, de 1 a 31 (YAL-858). Fuera de ahí es «sin elegir» (`CicloDeCobroLogic.savedDay`).
    case payCycleDay = "cicloDeCobro.dia"
    // Consent del Modo Nube (§2.8/§e.6, I14 P5): epoch de aceptación + versión del texto aceptado.
    // Sincronizadas para trazabilidad GDPR — en `.icloud` van a iKV y el drenaje del cutover las lleva
    // al backend; en `.cloud` (adopt) van directo al outbox de prefs. rawValue = key de UserDefaults.
    case cloudConsentAcceptedAt
    case cloudConsentTextVersion
    // El consent de GRUPOS estuvo aquí (`groupsConsentAcceptedAt` + `groupsConsentTextVersion`) y SALIÓ en
    // el chip C1 (2026-08-11). No es limpieza: era el bug. Su destino lo decidía el `behavior` del instante
    // en que se escribían, y con `storageMode == .icloud` —el default del parque, mientras Grupos va al
    // 100 % sin exigir Modo Nube— acababan en el iCloud KV del Apple ID y JAMÁS llegaban a Yala ⇒ no
    // podíamos demostrar el consentimiento (RGPD Art. 7.1). Ahora el registro vive en la CUENTA
    // (`groups_consents`, append-only por grant) y la copia local es un snapshot SELLADO con el `userID`
    // dentro (`GroupsConsentState`), que la frontera M1 no puede confundir con el del dueño.
    // ⇒ **no las devuelvas a este enum**: re-meterlas volvería a subir el consent al iKV y reabriría el
    // camino por el que un `.int(0)` borra por LWW el registro de una cuenta viva (incidente `bdbc46d1`).

    /// La familia de merge de esta key.
    var family: PrefFamily {
        switch self {
        case .defaultCurrencyCode, .userName, .defaultPeriod, .secondaryCurrencies,
             .userProfileIcon, .currencyDisplayFormat, .voiceLanguage, .autoFocusField,
             .accountsSortOrderNames, .tagsSortOrderNames, .mainFigure, .temaDeLaApp, .avisosSilencioHoras, .insightsTone, .insightsFocus, .financialMindset, .timeZoneIdentifier:
            return .stringGuardNonEmpty
        case .appLanguageOverride:
            return .appLanguageOverride
        case .panelTendenciasOrder, .panelTendenciasHidden,
             .panelDistribucionOrder, .panelDistribucionHidden,
             .panelPlanificacionOrder, .panelPlanificacionHidden,
             .panelSectionsHidden, .panelSectionsOrder, .panelMoneyAccountOverrides, .accountCardDesigns,
             .userProfileStyle, .cashFlowFutureExcludedFixed, .payCycleDefaultPeriod,
             .bandejaSugeridosIA:
            return .panelPresenceEmptyValid
        case .budgetAlertsEnabled, .expensesOnlyMode, .colorfulIcons, .showVariations,
             .panelAccountsCollapsed, .includeGroupTransactionsInFeed, .includeGroupsInPanelTotal,
             .includeGroupTransactionsInStats, .bridgeGroupExpensesToPersonalAccounts,
             .groupSettlementRemindersEnabled, .payCycleBudgets,
             .insightsShowQuickStats, .insightsShowPendingPayments, .insightsShowSubscriptions, .insightsShowBudgetsAtRisk,
             .insightsShowWeekday, .insightsShowNature, .insightsShowTexts,
             .showWidgetHints, .mascotaVisible, .mascotaEnVacios, .mascotaEnPresupuestos, .mascotaEnGrupos,
             .avisosGeneral, .avisosSilencio, .avisosGastosPorRevisar, .avisosTarjeta, .avisosPrestamos, .avisosInteligentes:
            return .boolPresence
        case .firstWeekday, .decimalPlaces, .averageLineMode, .payCycleDay,
             .cloudConsentAcceptedAt, .cloudConsentTextVersion:
            return .intPresence
        }
    }

    /// El tipo (para el codec TEXT del pull/outbox). Deriva de la familia.
    var kind: PrefKind {
        switch family {
        case .stringGuardNonEmpty, .panelPresenceEmptyValid, .appLanguageOverride:
            return .string
        case .boolPresence:
            return .bool
        case .intPresence:
            return .int
        }
    }

    /// La señal de side-effect que dispara esta key al aplicarse (nil si ninguna).
    var signal: PrefSideSignal? {
        switch self {
        case .currencyDisplayFormat, .decimalPlaces: return .formatting
        case .firstWeekday: return .weekday
        case .appLanguageOverride: return .language
        case .cashFlowFutureExcludedFixed: return .cashFlowPlan
        case .payCycleDay, .payCycleBudgets: return .payCycle
        case .mainFigure: return .mainFigure
        case .avisosGeneral, .avisosSilencio, .avisosSilencioHoras, .avisosGastosPorRevisar, .avisosTarjeta, .avisosPrestamos,
             .avisosInteligentes: return .notices
        default: return nil
        }
    }
}

// MARK: - Decisión de merge

/// El resultado puro del merge de UNA key. `signal` != nil solo cuando `write` != `.skip`.
nonisolated struct PrefMergeDecision: Equatable {
    /// Qué escribir en el destino local (UserDefaults standard o App Group suite, lo resuelve el service).
    enum Write: Equatable {
        /// No hacer nada (remoto ausente / falla guard / igual al local).
        case skip
        /// Escribir este valor en el destino.
        case set(PrefValue)
        /// Eliminar la key del destino (solo `appLanguageOverride` con remoto vacío).
        case remove
    }

    let write: Write
    let signal: PrefSideSignal?

    static let skip = PrefMergeDecision(write: .skip, signal: nil)
}

// MARK: - PreferenceMergeLogic

nonisolated enum PreferenceMergeLogic {

    /// Decide el merge de UNA key. `remote`/`local` en `PrefValue?` (nil = ausente).
    ///   - `remote`: valor remoto YA normalizado por presencia (el caller pasa nil si la key está
    ///     ausente en la fuente; si presente, el `PrefValue` decodificado — strings del Panel/appLang
    ///     llegan como `.string("")` cuando la fuente tenía "" ). El guard no-vacío se aplica AQUÍ.
    ///   - `local`: valor local actual del destino (nil = ausente; para ints el caller pasa `.int(0)`
    ///     cuando está ausente, paridad con `UserDefaults.integer`).
    static func decide(key: PrefSyncKey, remote: PrefValue?, local: PrefValue?) -> PrefMergeDecision {
        guard let remote else { return .skip }

        switch key.family {
        case .stringGuardNonEmpty:
            guard let r = remote.stringValue, !r.isEmpty else { return .skip }
            if local?.stringValue != r {
                return PrefMergeDecision(write: .set(.string(r)), signal: key.signal)
            }
            return .skip

        case .panelPresenceEmptyValid:
            guard let r = remote.stringValue else { return .skip }
            if local?.stringValue != r {
                return PrefMergeDecision(write: .set(.string(r)), signal: key.signal)
            }
            return .skip

        case .boolPresence:
            guard let r = remote.boolValue else { return .skip }
            // Oráculo: set INCONDICIONAL cuando el remoto está presente (hoy no hay diff-check).
            return PrefMergeDecision(write: .set(.bool(r)), signal: key.signal)

        case .intPresence:
            guard let r = remote.intValue else { return .skip }
            let l = local?.intValue ?? 0
            if l != r {
                return PrefMergeDecision(write: .set(.int(r)), signal: key.signal)
            }
            return .skip

        case .appLanguageOverride:
            guard let r = remote.stringValue else { return .skip }
            let current = local?.stringValue ?? ""
            if current != r {
                let write: PrefMergeDecision.Write = r.isEmpty ? .remove : .set(.string(r))
                return PrefMergeDecision(write: write, signal: .language)
            }
            return .skip
        }
    }
}

// MARK: - Zona horaria del teléfono

/// Cuándo sube la app la zona del teléfono (`PrefSyncKey.timeZoneIdentifier`). Puro, para testear sin UserDefaults.
///
/// Se sube si la guardada no es la del teléfono (cambió de zona, o llegó la de otro teléfono: el que está en uso la
/// recupera), o si todavía no se subió a ESTE destino (`owner`: la cuenta de la nube o el iCloud KV). Lo segundo cubre
/// el arranque en que la sesión de la nube aún no estaba lista y el encolado no se hizo.
nonisolated enum DeviceTimeZoneReport {
    /// UserDefaults: a qué destino y con qué zona se subió por última vez (`marker`).
    static let markerKey = "timeZoneIdentifierReportedTo"

    static func marker(owner: String, identifier: String) -> String { "\(owner)|\(identifier)" }

    /// La zona a subir, o `nil` si no hay que subir nada.
    static func valueToReport(current: String, stored: String?, lastReport: String?, owner: String) -> String? {
        guard !current.isEmpty else { return nil }
        if stored != current { return current }
        if lastReport != marker(owner: owner, identifier: current) { return current }
        return nil
    }
}
