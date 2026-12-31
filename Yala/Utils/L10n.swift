//
//  L10n.swift
//  Yala
//
//  Localization helper for type-safe string access.
//

import Foundation

// MARK: - Language Manager

extension Notification.Name {
    /// Fired when the user's language override changes (locally or via iCloud KV sync).
    /// Observers should invalidate cached strings/locale and force re-render.
    static let languageDidChange = Notification.Name("LanguageDidChange")
}

/// Single point of truth para bundle Y locale juntos. Evita divergencia entre
/// formatters (que leen `AppLocale.current`) y strings (que leen `LanguageManager.bundle`).
nonisolated struct LocaleResolution {
    let bundle: Bundle
    let parentBundle: Bundle?
    let locale: Locale
}

/// Manages in-app language override for users whose device language is not supported.
/// Consume `SupportedLocale` como single source of truth — añadir un idioma se hace
/// agregando case en `SupportedLocale.swift`, no aquí.
///
/// **Storage:** App Group suite (compartido con widgets) + el canal de preferencias (iCloud KV en `.icloud`, outbox en `.cloud`).
/// Migración one-shot desde `UserDefaults.standard` ejecutada en `bootstrapMigrationIfNeeded`.
enum LanguageManager {
    nonisolated static let overrideKey = "appLanguageOverride"
    private static let migrationSentinelKey = "appLanguageOverrideMigratedV1"

    /// App Group suite — compartido con widgets, share extension y procesos hermanos.
    /// Si por alguna razón el suite no está disponible, fallback a `UserDefaults.standard`.
    ///
    /// **El App Group a propósito, y NO `.standard`:** ahí es donde leen el idioma los procesos
    /// hermanos —widget y share extension—. Éste es el único consumidor de preferencias cuyo dominio
    /// normal no es `.standard`, y por eso cualquier barrido que trate «el dominio local» como
    /// sinónimo de `.standard` se lo salta o se lo cambia a todo el mundo.
    ///
    /// **Hasta el 2026-09-12 aquí había un desvío al cajón de preferencias de la sesión secundaria**,
    /// para que la invitada no le dejara al dueño el móvil en otro idioma. Se retiró con la puerta
    /// entera: sin sesiones secundarias no hay dos idiomas que separar. **Se borró la línea en vez de
    /// sustituirla por `.standard`**, que es la trampa evidente de ese barrido — habría cambiado el
    /// almacén del idioma al 100 % de los usuarios y roto widget y share extension a la vez.
    ///
    /// La lección de verificación que dejó, porque sigue valiendo: un E2E que compruebe el idioma
    /// **puede salir verde sin estar arreglado**, porque `applyRemoteValues` lo restaura desde el
    /// iCloud KV. Un test que pasa por la razón equivocada es una familia de fallo ya pagada aquí.
    ///
    /// **Una sola instancia por proceso** (2026-10-30, encargo `eficiencia-carga-por-vista`): `ls()` lo lee en cada
    /// texto traducido, y crear un `UserDefaults(suiteName:)` en cada lectura costaba ~110 ms del arranque solo en las
    /// etiquetas de la gráfica de tendencia (perfil de Instruments). El App Group es constante en el proceso y varias
    /// instancias del mismo dominio ven las mismas escrituras, así que guardarla no cambia ningún valor leído.
    nonisolated static var sharedDefaults: UserDefaults { cachedSharedDefaults }
    // `(unsafe)` porque `UserDefaults` no es `Sendable`; es seguro entre hilos y aquí no se reasigna.
    nonisolated(unsafe) private static let cachedSharedDefaults: UserDefaults =
        UserDefaults(suiteName: SharedContainerService.appGroupIdentifier) ?? .standard

    /// Supported locales as the typed enum. Use `.code/.nativeName/.flag` properties.
    static var supportedLanguages: [SupportedLocale] { SupportedLocale.selectableCases }

    /// El idioma base («es», «pt», «en») de una localización de Yala.
    ///
    /// `Bundle.main.preferredLocalizations.first` es la VARIANTE con que Yala pinta («es-419» en un teléfono es-PE,
    /// «es-AR», «es-ES», «pt-BR», «pt-PT», «en-GB»). Comparada con una lista de idiomas base, una variante se lee como
    /// «idioma sin soporte» y cae al inglés: las imágenes de ejemplo de «Prueba el registro con foto» salían en inglés
    /// en cualquier teléfono en español o portugués (medido el 2026-10-14 en un simulador es-PE), y el enlace de
    /// privacidad llevaba a la página en inglés.
    static func baseLanguageCode(of localization: String) -> String {
        Locale(identifier: localization).language.languageCode?.identifier ?? localization
    }

    /// Whether the device's preferred language is one of our supported locales.
    static var deviceLanguageIsSupported: Bool {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return SupportedLocale.from(preferred) != nil
    }

    /// User's language override (nil = use system language).
    /// Setter persiste en App Group + iCloud KV y emite `.languageDidChange`.
    /// No-op si `newValue == oldValue` (evita iKV.synchronize() bloqueante + notif spam).
    static var overrideLanguage: String? {
        get { sharedDefaults.string(forKey: overrideKey) }
        set {
            guard newValue != sharedDefaults.string(forKey: overrideKey) else { return }
            sharedDefaults.set(newValue, forKey: overrideKey)
            // **A dónde viaja lo decide el canal de preferencias, como las otras 36 keys** (card p9wf, 2026-11-05). En
            // `.icloud`, al iCloud-KV por la PUERTA (`OwnerKeyValueStore`: el guard del móvil prestado y el conteo de
            // `OwnerKeyValueWiringTests`); en `.cloud`, al outbox de preferencias y NO al iCloud-KV. Hasta ese día
            // escribía aquí directo al KV en los dos modos: en una cuenta en la nube el idioma no llegaba a los otros
            // dispositivos de la cuenta, y en un móvil prestado se lo cambiaba al dueño del Apple ID.
            PreferenceSyncService.shared.syncLanguageOverride(newValue)
            NotificationCenter.default.post(name: .languageDidChange, object: nil)
        }
    }

    /// Best guess for pre-selecting a language when the device language is not supported.
    /// Falls back to English if no match found.
    static var closestSupportedLanguage: String {
        SupportedLocale.bestMatch(
            forPreferredLanguages: Locale.preferredLanguages,
            region: Locale.current.region?.identifier
        ).code
    }

    /// Bundle for loading localized strings (override or main)
    static var bundle: Bundle {
        resolved.bundle
    }

    /// Resolución completa de bundle + parentBundle + locale para el override actual.
    /// `parentBundle` se usa en `ls()` para fallback variante→padre cuando una key
    /// no existe en la variante (iOS NO hace este fallback automáticamente al cargar
    /// `Bundle(path:)` directamente).
    ///
    /// Vale desde cualquier hilo: el import escribe textos (la nota del saldo inicial, los nombres de sistema) fuera del
    /// principal (YAL-102). Por eso lee el idioma del almacén y no de `overrideLanguage`, cuyo setter es del principal.
    nonisolated static var resolved: LocaleResolution {
        if let override = sharedDefaults.string(forKey: overrideKey),
           let overrideLocale = SupportedLocale(rawValue: override),
           let overrideBundle = bundleFor(overrideLocale) {
            let parentBundle = overrideLocale.parent.flatMap { bundleFor($0) }
            return LocaleResolution(
                bundle: overrideBundle,
                parentBundle: parentBundle,
                locale: Locale(identifier: override)
            )
        }
        let systemLocale: Locale = {
            if let preferred = Locale.preferredLanguages.first,
               SupportedLocale.from(preferred) != nil {
                return Locale(identifier: preferred)
            }
            return Locale(identifier: "en_US")
        }()
        return LocaleResolution(bundle: .main, parentBundle: nil, locale: systemLocale)
    }

    nonisolated private static func bundleFor(_ locale: SupportedLocale) -> Bundle? {
        guard let path = Bundle.main.path(forResource: locale.bundleResourceName, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return nil }
        return bundle
    }

    // MARK: - Migration (one-shot)

    /// Aliases legacy a remappear a su variante canónica cuando ya existen.
    /// Tipo enum-to-enum (no raw strings) para que un rename del case detecte el drift.
    private static let aliasRemap: [SupportedLocale: SupportedLocale] = [
        .pt: .ptBR,
        .es: .es419
    ]

    /// Migra el override desde `UserDefaults.standard` al App Group suite y remappea
    /// aliases legacy (`pt` → `pt-BR`, `es` → `es-419`) a su variante canónica.
    /// Llamar al inicio del app launch, después de `PreferenceSyncService.bootstrap()`.
    /// Idempotente vía `migrationSentinelKey`.
    static func bootstrapMigrationIfNeeded() {
        let suite = sharedDefaults

        // Step 1: standard → App Group (corre solo la primera vez).
        if !suite.bool(forKey: migrationSentinelKey) {
            let legacy = UserDefaults.standard.string(forKey: overrideKey)
            if let legacy {
                suite.set(legacy, forKey: overrideKey)
                UserDefaults.standard.removeObject(forKey: overrideKey)
            }
            suite.set(true, forKey: migrationSentinelKey)

            #if DEBUG
            print("LanguageManager: Migrated legacy override '\(legacy ?? "nil")' from standard → App Group")
            #endif
        }

        // Step 2: alias remap. Idempotente — si el valor ya es canónico, no hace nada.
        if let current = suite.string(forKey: overrideKey),
           let alias = SupportedLocale(rawValue: current),
           let canonical = aliasRemap[alias] {
            suite.set(canonical.code, forKey: overrideKey)
            // Por el mismo canal que el setter de arriba (card p9wf): en `.icloud` al iCloud-KV por la puerta, en
            // `.cloud` al outbox de preferencias.
            PreferenceSyncService.shared.syncLanguageOverride(canonical.code)

            #if DEBUG
            print("LanguageManager: Remapped legacy alias '\(current)' → '\(canonical.code)'")
            #endif
        }
    }
}

/// Localized string lookup con fallback chain manual: variante → padre → main → key.
/// iOS NO hace este fallback automáticamente cuando se carga `Bundle(path:)` para
/// una variante regional, así que componemos cada nivel manualmente.
nonisolated private func ls(_ key: String, comment: String = "") -> String {
    let resolution = LanguageManager.resolved
    let sentinel = "__YALA_MISSING__"

    let variantValue = NSLocalizedString(key, bundle: resolution.bundle, value: sentinel, comment: comment)
    if variantValue != sentinel { return variantValue }

    if let parent = resolution.parentBundle {
        let parentValue = NSLocalizedString(key, bundle: parent, value: sentinel, comment: comment)
        if parentValue != sentinel { return parentValue }
    }

    let mainValue = NSLocalizedString(key, bundle: .main, value: sentinel, comment: comment)
    if mainValue != sentinel { return mainValue }

    return key
}

// MARK: - Multi-locale lookup

nonisolated extension L10n {
    /// Conjunto de TODOS los valores de `key` a través de los locales soportados.
    ///
    /// Barre cada `.lproj` directamente (no la cadena `ls()` del idioma actual), así que
    /// captura el nombre persistido aunque la app haya cambiado de idioma desde que se sembró
    /// una entidad. Cubre además los padres de variantes regionales porque esos también
    /// están en `SupportedLocale.allCases`. Usado para resolver entidades de sistema (que se
    /// persisten con su nombre localizado) por identidad de rol en vez de por idioma actual.
    static func allLocalizedValues(forKey key: String) -> Set<String> {
        let sentinel = "__YALA_MISSING__"
        var values: Set<String> = []
        for locale in SupportedLocale.allCases {
            guard let path = Bundle.main.path(forResource: locale.bundleResourceName, ofType: "lproj"),
                  let bundle = Bundle(path: path) else { continue }
            let value = bundle.localizedString(forKey: key, value: sentinel, table: nil)
            if value != sentinel { values.insert(value) }
        }
        return values
    }
}

// MARK: - Localized Strings

/// Namespace for localized strings.
/// Usage: L10n.Panel.accounts or L10n.Trend.balance
nonisolated enum L10n {

    // MARK: - Panel

    /// iPad con teclado: menús que salen al mantener ⌘, y los menús contextuales que añade la fase 3 del carril
    /// adaptativo. Los verbos que ya existían (Editar, Eliminar, Duplicar, Buscar…) se reusan de `Action`/`Common`.
    enum Keyboard {
        static var goMenu: String { ls("keyboard.menu.go", comment: "Menú de teclado: ir a una sección") }
        static var recordMenu: String { ls("keyboard.menu.record", comment: "Menú de teclado: el registro abierto") }
        static var newGroupExpense: String { ls("keyboard.newGroupExpense", comment: "⌘⇧N: nuevo gasto de grupo") }
        static var previousRecord: String { ls("keyboard.previousRecord", comment: "↑: registro anterior") }
        static var nextRecord: String { ls("keyboard.nextRecord", comment: "↓: registro siguiente") }
        static var changeCategory: String { ls("records.contextMenu.changeCategory", comment: "Menú contextual de registro") }
        static var filterByAccount: String { ls("panel.accounts.filterByAccount", comment: "Menú contextual de cuenta") }
        static var openGroup: String { ls("groups.contextMenu.open", comment: "Menú contextual de grupo") }
    }

    /// Etiqueta encima del importe de la tarjeta de cuenta del Panel: dice qué es ese número.
    enum PanelAccountCard {
        static var balance: String { ls("panel.accounts.card.balance", comment: "Label above the amount on a Panel account card") }
        static var toPay: String { ls("panel.accounts.card.toPay", comment: "Label above the amount on a credit card account with debt") }
        /// Etiqueta de la tarjeta (y del chip) de la cuenta que filtra el Panel (UX 2.2 · L3-16).
        static var filtering: String { ls("panel.accounts.card.filtering", comment: "Tag on the account card that is filtering the Panel") }
        /// Chip «Agregar» al final de la fila de cuentas de «Tus finanzas» (UX 2.2 · L3-9, variante 3).
        static var addChip: String { ls("panel.accounts.addChip", comment: "Last chip in the Panel account chips row: adds an account") }
        /// Rótulo del total convertido de una tarjeta con varias divisas.
        static var total: String { ls("panel.accounts.card.total", comment: "Label of the converted total on a card with lines in several currencies") }
        static func spentInPeriod(_ period: String) -> String {
            String(format: ls("panel.accounts.card.spentInPeriod %@", comment: "Label above the amount in expenses-only mode"), period)
        }
    }

    /// «Por tarjeta · Por línea» en la tabla de informes y en el flujo de caja por cuenta (tarjeta con varias divisas,
    /// entrega 4).
    enum AccountCardGrouping {
        static var byCard: String { ls("accountCardGrouping.byCard", comment: "Report and cash flow by account: show a card with several currencies as one row, converted") }
        static var byLine: String { ls("accountCardGrouping.byLine", comment: "Report and cash flow by account: show each line of a card in its own currency") }
        static var label: String { ls("accountCardGrouping.label", comment: "Accessibility label of the By card / By line segmented control") }
    }

    /// Vista de una cuenta (la hoja que abre el toque en su tarjeta del Panel).
    enum AccountDetail {
        static var moneyIn: String { ls("accountDetail.moneyIn", comment: "Money that came into the account in the period") }
        static var moneyOut: String { ls("accountDetail.moneyOut", comment: "Money that left the account in the period") }
        static var topCategories: String { ls("accountDetail.topCategories", comment: "Section with top expense categories") }
        static var latest: String { ls("accountDetail.latest", comment: "Section with latest records") }
        static var empty: String { ls("accountDetail.empty", comment: "No records in the period") }
        static var linePicker: String { ls("accountDetail.linePicker", comment: "Picker that chooses which currency line of a card to show") }
        static func chartLabel(account: String, period: String) -> String {
            String(format: ls("accountDetail.chartLabel %@ %@", comment: "Accessibility label of the balance chart"), account, period)
        }
        // UX 2.2 · L3-11: la cuenta del saldo en la ficha.
        static func balanceOn(_ date: String) -> String {
            String(format: ls("accountDetail.balanceOn", comment: "Account sheet, balance equation: balance on a date. %@ = date"), date)
        }
        static var balanceToday: String { ls("accountDetail.balanceToday", comment: "Account sheet, balance equation: last line when the period runs until today") }
        static var equationTitle: String { ls("accountDetail.equationTitle", comment: "Account sheet: heading of the balance equation for the period") }
    }

    /// Varias ventanas (iPad, iPhone Duo abierto): fase 4 del carril adaptativo.
    enum Window {
        static var openInNewWindow: String { ls("window.openInNewWindow", comment: "Menú contextual de grupo o registro: abrirlo en una ventana nueva de Yala") }
        static var followerTitle: String { ls("window.follower.title", comment: "Ventana secundaria mientras la principal pregunta algo que hay que contestar allí") }
        static var followerBody: String { ls("window.follower.body", comment: "Ventana secundaria: explicación bajo el título") }
        static var followerCta: String { ls("window.follower.cta", comment: "Botón: traer al frente la otra ventana de Yala") }
    }

    enum Panel {
        /// VoiceOver de una cifra con «Ocultar montos» puesto (`AmountPrivacy`).
        static var amountHidden: String {
            ls("panel.amountHidden", comment: "VoiceOver label of an amount hidden by the eye button of the Panel")
        }
        /// El ojo junto al rótulo del hero, con los montos a la vista: los oculta.
        static var hideAmounts: String {
            ls("panel.hideAmounts", comment: "Eye button next to the Panel headline amount: hides every amount on the Panel")
        }
        /// El ojo con los montos ocultos: los vuelve a enseñar.
        static var showAmounts: String {
            ls("panel.showAmounts", comment: "Eye button next to the Panel headline amount while amounts are hidden: shows them again")
        }
        static var accounts: String {
            ls("panel.accounts", comment: "Accounts section title")
        }
        static var widgets: String {
            ls("panel.widgets", comment: "Widgets section title")
        }
        static var sectionHealth: String {
            ls("panel.section.health", comment: "Panel 2.0 Salud financiera section title")
        }
        static var sectionTendencias: String {
            ls("panel.section.tendencias", comment: "Panel 2.0 Tendencias section title")
        }
        static var sectionDistribucion: String {
            ls("panel.section.distribucion", comment: "Panel 2.0 Distribución section title")
        }
        static var sectionPlanificacion: String {
            ls("panel.section.planificacion", comment: "Panel 2.0 Planificación section title")
        }
        static var sectionLatestRecords: String {
            ls("panel.section.latestRecords", comment: "Panel 2.0 Últimos registros section title")
        }
        static var sectionTools: String {
            ls("panel.section.tools", comment: "Panel 2.0 Herramientas section title")
        }

        // MARK: - P20-11 Section footer CTAs

        static var seeMoreInTrends: String {
            ls("panel.seeMoreInTrends", comment: "P20-11 CTA at the bottom of the Tendencias section — navigates to Statistics")
        }
        static var seeMoreInDistribution: String {
            ls("panel.seeMoreInDistribution", comment: "P20-11 CTA at the bottom of the Distribución section — navigates to Statistics")
        }
        static var seeAllRecords: String {
            ls("panel.seeAllRecords", comment: "P20-11 CTA at the bottom of the Últimos registros section — navigates to Records")
        }
        static var seeBudgets: String {
            ls("panel.seeBudgets", comment: "P20-11 per-widget CTA below Budgets in Planificación — navigates to Budgets")
        }
        static var seeScheduledPayments: String {
            ls("panel.seeScheduledPayments", comment: "P20-11 per-widget CTA below Scheduled Payments in Planificación")
        }
        static var seeMoreHintTrends: String {
            ls("panel.seeMoreHint.trends", comment: "P20-11 VoiceOver hint for Tendencias CTA")
        }
        static var seeMoreHintDistribution: String {
            ls("panel.seeMoreHint.distribution", comment: "P20-11 VoiceOver hint for Distribución CTA")
        }
        static var seeMoreHintRecords: String {
            ls("panel.seeMoreHint.records", comment: "P20-11 VoiceOver hint for Últimos registros CTA")
        }
        static var seeMoreHintBudgets: String {
            ls("panel.seeMoreHint.budgets", comment: "P20-11 VoiceOver hint for Budgets CTA")
        }
        static var seeMoreHintScheduled: String {
            ls("panel.seeMoreHint.scheduled", comment: "P20-11 VoiceOver hint for Scheduled Payments CTA")
        }

        // MARK: - P20-11 Widget size picker

        enum WidgetSize {
            static var small: String {
                ls("panel.widgetSize.small", comment: "Widget size picker — small label")
            }
            static var medium: String {
                ls("panel.widgetSize.medium", comment: "P20-11 M/L size picker — medium label")
            }
            static var large: String {
                ls("panel.widgetSize.large", comment: "P20-11 M/L size picker — large label")
            }
        }

        // MARK: - Panel Polish #2 — Widget Info Sheets (sheet pedagógica)

        enum WidgetInfo {
            /// «Con tus datos»: la línea del «?» con los números de la persona (UX 2.2 · L3-7, opción B).
            enum YourData {
                static var title: String { ls("panel.widgetInfo.yourData.title", comment: "Widget help sheet: heading of the line with the user's own numbers") }
                static func trend(_ total: String) -> String {
                    String(format: ls("panel.widgetInfo.yourData.trend", comment: "Widget help, balance chart: what the user has today. %@ = amount"), total)
                }
                static func cashFlow(income: String, expense: String) -> String {
                    String(format: ls("panel.widgetInfo.yourData.cashFlow", comment: "Widget help, cash flow: income and expenses of the period. %1$@ = income, %2$@ = expenses"), income, expense)
                }
                static func topSpending(name: String, amount: String) -> String {
                    String(format: ls("panel.widgetInfo.yourData.topSpending", comment: "Widget help, spending breakdown: where the user spends most. %1$@ = category, %2$@ = amount"), name, amount)
                }
                static func topTag(name: String, amount: String) -> String {
                    String(format: ls("panel.widgetInfo.yourData.topTag", comment: "Widget help, tags: tag with most spending. %1$@ = tag, %2$@ = amount"), name, amount)
                }
                static func scheduled(total: String, pending: Int) -> String {
                    String(format: ls("panel.widgetInfo.yourData.scheduled", comment: "Widget help, planned payments: total this month and how many are still to pay. %1$@ = amount, %2$d = count"), total, pending)
                }
                static func scheduledNext(name: String, date: String) -> String {
                    String(format: ls("panel.widgetInfo.yourData.scheduledNext", comment: "Widget help, planned payments: nothing left this month, the next due payment. %1$@ = payment name, %2$@ = date"), name, date)
                }
                static func weekday(_ day: String) -> String {
                    String(format: ls("panel.widgetInfo.yourData.weekday", comment: "Widget help, weekday chart: the day with the highest average spending. %@ = weekday name"), day)
                }
            }
            static var addToPanel: String {
                ls("panel.widgetInfo.addToPanel", comment: "Panel Polish #2 — CTA en sheet pedagógica para restaurar widget oculto")
            }

            enum CashFlow {
                static var title: String {
                    ls("panel.widgetInfo.cashFlow.title", comment: "Panel Polish #2 — Title sheet pedagógico CashFlow")
                }
                static var chip1: String {
                    ls("panel.widgetInfo.cashFlow.chip1", comment: "Panel Polish #2 — Chip 1 CashFlow")
                }
                static var chip2: String {
                    ls("panel.widgetInfo.cashFlow.chip2", comment: "Panel Polish #2 — Chip 2 CashFlow")
                }
                static var chip3: String {
                    ls("panel.widgetInfo.cashFlow.chip3", comment: "Panel Polish #2 — Chip 3 CashFlow")
                }
                static var chip4: String {
                    ls("panel.widgetInfo.cashFlow.chip4", comment: "Panel Polish #2 — Chip 4 CashFlow (Interactiva — solo en large)")
                }
                // Q&A — small (sin interacción)
                static var smallWhatQ: String {
                    ls("panel.widgetInfo.cashFlow.smallWhatQ", comment: "Panel Polish #2 — CashFlow S: pregunta '¿Qué estás viendo?'")
                }
                static var smallWhatA: String {
                    ls("panel.widgetInfo.cashFlow.smallWhatA", comment: "Panel Polish #2 — CashFlow S: respuesta a '¿Qué estás viendo?'")
                }
                // Q&A — medium (sin interacción, mismo contenido más espacioso)
                static var mediumWhatQ: String {
                    ls("panel.widgetInfo.cashFlow.mediumWhatQ", comment: "Panel Polish #2 — CashFlow M: pregunta '¿Qué estás viendo?'")
                }
                static var mediumWhatA: String {
                    ls("panel.widgetInfo.cashFlow.mediumWhatA", comment: "Panel Polish #2 — CashFlow M: respuesta a '¿Qué estás viendo?'")
                }
                // Q&A — large (chart con scrubbing)
                static var largeWhatQ: String {
                    ls("panel.widgetInfo.cashFlow.largeWhatQ", comment: "Panel Polish #2 — CashFlow L: pregunta '¿Qué estás viendo?'")
                }
                static var largeWhatA: String {
                    ls("panel.widgetInfo.cashFlow.largeWhatA", comment: "Panel Polish #2 — CashFlow L: respuesta a '¿Qué estás viendo?'")
                }
                static var largeHowQ: String {
                    ls("panel.widgetInfo.cashFlow.largeHowQ", comment: "Panel Polish #2 — CashFlow L: pregunta '¿Cómo interactúo con la gráfica?'")
                }
                static var largeHowA: String {
                    ls("panel.widgetInfo.cashFlow.largeHowA", comment: "Panel Polish #2 — CashFlow L: respuesta a '¿Cómo interactúo con la gráfica?'")
                }
                // Q&A — común a las 3 sizes
                static var balanceQ: String {
                    ls("panel.widgetInfo.cashFlow.balanceQ", comment: "Panel Polish #2 — CashFlow: pregunta '¿Qué es el balance?' (común a S/M/L)")
                }
                static var balanceA: String {
                    ls("panel.widgetInfo.cashFlow.balanceA", comment: "Panel Polish #2 — CashFlow: respuesta a '¿Qué es el balance?'")
                }
            }

            enum Trend {
                static var title: String {
                    ls("panel.widgetInfo.trend.title", comment: "Panel Polish #2 — Title sheet pedagógico Trend")
                }
                static var chip1: String {
                    ls("panel.widgetInfo.trend.chip1", comment: "Panel Polish #2 — Chip 1 Trend")
                }
                static var chip2: String {
                    ls("panel.widgetInfo.trend.chip2", comment: "Panel Polish #2 — Chip 2 Trend")
                }
                // Q&A — small (sin interacción)
                static var smallWhatQ: String {
                    ls("panel.widgetInfo.trend.smallWhatQ", comment: "Panel Polish #2 — Trend S: pregunta '¿Qué estás viendo?'")
                }
                static var smallWhatA: String {
                    ls("panel.widgetInfo.trend.smallWhatA", comment: "Panel Polish #2 — Trend S: respuesta a '¿Qué estás viendo?'")
                }
                // Q&A — large (chart con scrubbing + selector métrica)
                static var largeWhatQ: String {
                    ls("panel.widgetInfo.trend.largeWhatQ", comment: "Panel Polish #2 — Trend L: pregunta '¿Qué estás viendo?'")
                }
                static var largeWhatA: String {
                    ls("panel.widgetInfo.trend.largeWhatA", comment: "Panel Polish #2 — Trend L: respuesta a '¿Qué estás viendo?'")
                }
                static var largeHowQ: String {
                    ls("panel.widgetInfo.trend.largeHowQ", comment: "Panel Polish #2 — Trend L: pregunta '¿Cómo interactúo con la gráfica?'")
                }
                static var largeHowA: String {
                    ls("panel.widgetInfo.trend.largeHowA", comment: "Panel Polish #2 — Trend L: respuesta a '¿Cómo interactúo con la gráfica?'")
                }
                // Q&A — FX coherence (live balance multi-currency fix)
                static var fxMatchQ: String {
                    ls("panel.widgetInfo.trend.fxMatchQ", comment: "Live Balance — Trend M/L: pregunta sobre por qué el último punto puede no coincidir con el saldo total")
                }
                static var fxMatchA: String {
                    ls("panel.widgetInfo.trend.fxMatchA", comment: "Live Balance — Trend M/L: respuesta sobre fluctuación cambiaria")
                }
            }

            // MARK: - Bloque 1 (Pies + Need)

            enum CategoriesPie {
                static var title: String { ls("panel.widgetInfo.categoriesPie.title", comment: "Panel Polish #2 — Title sheet pedagógico CategoriesPie") }
                static var chip1: String { ls("panel.widgetInfo.categoriesPie.chip1", comment: "Panel Polish #2 — Chip 1 CategoriesPie (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.categoriesPie.chip2", comment: "Panel Polish #2 — Chip 2 CategoriesPie (período)") }
                static var chip3: String { ls("panel.widgetInfo.categoriesPie.chip3", comment: "Panel Polish #2 — Chip 3 CategoriesPie (Interactiva)") }
                static var smallWhatQ: String { ls("panel.widgetInfo.categoriesPie.smallWhatQ", comment: "Panel Polish #2 — CategoriesPie S: pregunta '¿Qué estás viendo?'") }
                static var smallWhatA: String { ls("panel.widgetInfo.categoriesPie.smallWhatA", comment: "Panel Polish #2 — CategoriesPie S: respuesta") }
                static var smallHowQ: String { ls("panel.widgetInfo.categoriesPie.smallHowQ", comment: "Panel Polish #2 — CategoriesPie S: pregunta '¿Cómo interactúo?'") }
                static var smallHowA: String { ls("panel.widgetInfo.categoriesPie.smallHowA", comment: "Panel Polish #2 — CategoriesPie S: respuesta a 'cómo interactúo'") }
                static var largeWhatQ: String { ls("panel.widgetInfo.categoriesPie.largeWhatQ", comment: "Panel Polish #2 — CategoriesPie L: pregunta '¿Qué estás viendo?'") }
                static var largeWhatA: String { ls("panel.widgetInfo.categoriesPie.largeWhatA", comment: "Panel Polish #2 — CategoriesPie L: respuesta") }
                static var largeHowQ: String { ls("panel.widgetInfo.categoriesPie.largeHowQ", comment: "Panel Polish #2 — CategoriesPie L: pregunta '¿Cómo interactúo con la gráfica?'") }
                static var largeHowA: String { ls("panel.widgetInfo.categoriesPie.largeHowA", comment: "Panel Polish #2 — CategoriesPie L: respuesta a 'cómo interactúo'") }
            }

            enum SubcategoriesPie {
                static var title: String { ls("panel.widgetInfo.subcategoriesPie.title", comment: "Panel Polish #2 — Title sheet pedagógico SubcategoriesPie") }
                static var chip1: String { ls("panel.widgetInfo.subcategoriesPie.chip1", comment: "Panel Polish #2 — Chip 1 SubcategoriesPie (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.subcategoriesPie.chip2", comment: "Panel Polish #2 — Chip 2 SubcategoriesPie (período)") }
                static var chip3: String { ls("panel.widgetInfo.subcategoriesPie.chip3", comment: "Panel Polish #2 — Chip 3 SubcategoriesPie (Interactiva)") }
                static var smallWhatQ: String { ls("panel.widgetInfo.subcategoriesPie.smallWhatQ", comment: "Panel Polish #2 — SubcategoriesPie S: pregunta") }
                static var smallWhatA: String { ls("panel.widgetInfo.subcategoriesPie.smallWhatA", comment: "Panel Polish #2 — SubcategoriesPie S: respuesta") }
                static var smallHowQ: String { ls("panel.widgetInfo.subcategoriesPie.smallHowQ", comment: "Panel Polish #2 — SubcategoriesPie S: pregunta") }
                static var smallHowA: String { ls("panel.widgetInfo.subcategoriesPie.smallHowA", comment: "Panel Polish #2 — SubcategoriesPie S: respuesta") }
                static var largeWhatQ: String { ls("panel.widgetInfo.subcategoriesPie.largeWhatQ", comment: "Panel Polish #2 — SubcategoriesPie L: pregunta") }
                static var largeWhatA: String { ls("panel.widgetInfo.subcategoriesPie.largeWhatA", comment: "Panel Polish #2 — SubcategoriesPie L: respuesta") }
                static var largeHowQ: String { ls("panel.widgetInfo.subcategoriesPie.largeHowQ", comment: "Panel Polish #2 — SubcategoriesPie L: pregunta '¿Cómo interactúo con la gráfica?'") }
                static var largeHowA: String { ls("panel.widgetInfo.subcategoriesPie.largeHowA", comment: "Panel Polish #2 — SubcategoriesPie L: respuesta") }
            }

            enum TagsPie {
                static var title: String { ls("panel.widgetInfo.tagsPie.title", comment: "Panel Polish #2 — Title sheet pedagógico TagsPie") }
                static var chip1: String { ls("panel.widgetInfo.tagsPie.chip1", comment: "Panel Polish #2 — Chip 1 TagsPie (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.tagsPie.chip2", comment: "Panel Polish #2 — Chip 2 TagsPie (período)") }
                static var chip3: String { ls("panel.widgetInfo.tagsPie.chip3", comment: "Panel Polish #2 — Chip 3 TagsPie (Interactiva)") }
                static var smallWhatQ: String { ls("panel.widgetInfo.tagsPie.smallWhatQ", comment: "Panel Polish #2 — TagsPie S: pregunta") }
                static var smallWhatA: String { ls("panel.widgetInfo.tagsPie.smallWhatA", comment: "Panel Polish #2 — TagsPie S: respuesta") }
                static var smallHowQ: String { ls("panel.widgetInfo.tagsPie.smallHowQ", comment: "Panel Polish #2 — TagsPie S: pregunta") }
                static var smallHowA: String { ls("panel.widgetInfo.tagsPie.smallHowA", comment: "Panel Polish #2 — TagsPie S: respuesta") }
                static var largeWhatQ: String { ls("panel.widgetInfo.tagsPie.largeWhatQ", comment: "Panel Polish #2 — TagsPie L: pregunta") }
                static var largeWhatA: String { ls("panel.widgetInfo.tagsPie.largeWhatA", comment: "Panel Polish #2 — TagsPie L: respuesta") }
                static var largeHowQ: String { ls("panel.widgetInfo.tagsPie.largeHowQ", comment: "Panel Polish #2 — TagsPie L: pregunta") }
                static var largeHowA: String { ls("panel.widgetInfo.tagsPie.largeHowA", comment: "Panel Polish #2 — TagsPie L: respuesta") }
            }

            // MARK: - Bloque 2 (Tops)

            enum TopCategories {
                static var title: String { ls("panel.widgetInfo.topCategories.title", comment: "Panel Polish #2 — Title sheet pedagógico TopCategories") }
                static var chip1: String { ls("panel.widgetInfo.topCategories.chip1", comment: "Panel Polish #2 — Chip 1 TopCategories (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.topCategories.chip2", comment: "Panel Polish #2 — Chip 2 TopCategories (período)") }
                static var chip3: String { ls("panel.widgetInfo.topCategories.chip3", comment: "Panel Polish #2 — Chip 3 TopCategories (Interactiva)") }
                static var smallWhatQ: String { ls("panel.widgetInfo.topCategories.smallWhatQ", comment: "Panel Polish #2 — TopCategories S: pregunta") }
                static var smallWhatA: String { ls("panel.widgetInfo.topCategories.smallWhatA", comment: "Panel Polish #2 — TopCategories S: respuesta") }
                static var regularWhatQ: String { ls("panel.widgetInfo.topCategories.regularWhatQ", comment: "Panel Polish #2 — TopCategories M/L: pregunta (compartida)") }
                static var regularWhatA: String { ls("panel.widgetInfo.topCategories.regularWhatA", comment: "Panel Polish #2 — TopCategories M/L: respuesta (compartida)") }
                static var howQ: String { ls("panel.widgetInfo.topCategories.howQ", comment: "Panel Polish #2 — TopCategories: pregunta '¿Cómo interactúo?' (compartida S/M/L)") }
                static var howA: String { ls("panel.widgetInfo.topCategories.howA", comment: "Panel Polish #2 — TopCategories: respuesta a 'cómo interactúo' (compartida S/M/L)") }
            }

            enum TopSubcategories {
                static var title: String { ls("panel.widgetInfo.topSubcategories.title", comment: "Panel Polish #2 — Title sheet pedagógico TopSubcategories") }
                static var chip1: String { ls("panel.widgetInfo.topSubcategories.chip1", comment: "Panel Polish #2 — Chip 1 TopSubcategories (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.topSubcategories.chip2", comment: "Panel Polish #2 — Chip 2 TopSubcategories (período)") }
                static var chip3: String { ls("panel.widgetInfo.topSubcategories.chip3", comment: "Panel Polish #2 — Chip 3 TopSubcategories (Interactiva)") }
                static var smallWhatQ: String { ls("panel.widgetInfo.topSubcategories.smallWhatQ", comment: "Panel Polish #2 — TopSubcategories S: pregunta") }
                static var smallWhatA: String { ls("panel.widgetInfo.topSubcategories.smallWhatA", comment: "Panel Polish #2 — TopSubcategories S: respuesta") }
                static var regularWhatQ: String { ls("panel.widgetInfo.topSubcategories.regularWhatQ", comment: "Panel Polish #2 — TopSubcategories M/L: pregunta (compartida)") }
                static var regularWhatA: String { ls("panel.widgetInfo.topSubcategories.regularWhatA", comment: "Panel Polish #2 — TopSubcategories M/L: respuesta (compartida)") }
                static var howQ: String { ls("panel.widgetInfo.topSubcategories.howQ", comment: "Panel Polish #2 — TopSubcategories: pregunta '¿Cómo interactúo?' (compartida S/M/L)") }
                static var smallHowA: String { ls("panel.widgetInfo.topSubcategories.smallHowA", comment: "Panel Polish #2 — TopSubcategories S: respuesta a 'cómo interactúo' (sin selector)") }
                static var regularHowA: String { ls("panel.widgetInfo.topSubcategories.regularHowA", comment: "Panel Polish #2 — TopSubcategories M/L: respuesta a 'cómo interactúo' (con selector)") }
            }

            // MARK: - Bloque 3 (Listas)

            enum RecentRecords {
                static var title: String { ls("panel.widgetInfo.recentRecords.title", comment: "Panel Polish #2 — Title sheet pedagógico RecentRecords") }
                static var chip1: String { ls("panel.widgetInfo.recentRecords.chip1", comment: "Panel Polish #2 — Chip 1 RecentRecords (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.recentRecords.chip2", comment: "Panel Polish #2 — Chip 2 RecentRecords (período)") }
                static var whatQ: String { ls("panel.widgetInfo.recentRecords.whatQ", comment: "Panel Polish #2 — RecentRecords: pregunta") }
                static var whatA: String { ls("panel.widgetInfo.recentRecords.whatA", comment: "Panel Polish #2 — RecentRecords: respuesta") }
            }

            enum ScheduledPayments {
                static var title: String { ls("panel.widgetInfo.scheduledPayments.title", comment: "Panel Polish #2 — Title sheet pedagógico ScheduledPayments") }
                static var chip1: String { ls("panel.widgetInfo.scheduledPayments.chip1", comment: "Panel Polish #2 — Chip 1 ScheduledPayments (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.scheduledPayments.chip2", comment: "Panel Polish #2 — Chip 2 ScheduledPayments (mes en curso)") }
                static var chip3: String { ls("panel.widgetInfo.scheduledPayments.chip3", comment: "Panel Polish #2 — Chip 3 ScheduledPayments (Interactiva)") }
                static var whatQ: String { ls("panel.widgetInfo.scheduledPayments.whatQ", comment: "Panel Polish #2 — ScheduledPayments: pregunta '¿Qué estás viendo?' (compartida S/M)") }
                static var smallWhatA: String { ls("panel.widgetInfo.scheduledPayments.smallWhatA", comment: "Panel Polish #2 — ScheduledPayments S: respuesta") }
                static var mediumWhatA: String { ls("panel.widgetInfo.scheduledPayments.mediumWhatA", comment: "Panel Polish #2 — ScheduledPayments M: respuesta") }
                static var howQ: String { ls("panel.widgetInfo.scheduledPayments.howQ", comment: "Panel Polish #2 — ScheduledPayments: pregunta '¿Cómo interactúo?' (compartida S/M)") }
                static var smallHowA: String { ls("panel.widgetInfo.scheduledPayments.smallHowA", comment: "Panel Polish #2 — ScheduledPayments S: respuesta a 'cómo interactúo'") }
                static var mediumHowA: String { ls("panel.widgetInfo.scheduledPayments.mediumHowA", comment: "Panel Polish #2 — ScheduledPayments M: respuesta a 'cómo interactúo'") }
            }

            enum Budgets {
                static var title: String { ls("panel.widgetInfo.budgets.title", comment: "Panel Polish #2 — Title sheet pedagógico Budgets") }
                static var chip1: String { ls("panel.widgetInfo.budgets.chip1", comment: "Panel Polish #2 — Chip 1 Budgets (Favoritos)") }
                static var chip2: String { ls("panel.widgetInfo.budgets.chip2", comment: "Panel Polish #2 — Chip 2 Budgets (período)") }
                static var chip3: String { ls("panel.widgetInfo.budgets.chip3", comment: "Panel Polish #2 — Chip 3 Budgets (Interactiva)") }
                static var smallWhatQ: String { ls("panel.widgetInfo.budgets.smallWhatQ", comment: "Panel Polish #2 — Budgets S: pregunta") }
                static var smallWhatA: String { ls("panel.widgetInfo.budgets.smallWhatA", comment: "Panel Polish #2 — Budgets S: respuesta") }
                static var regularWhatQ: String { ls("panel.widgetInfo.budgets.regularWhatQ", comment: "Panel Polish #2 — Budgets M/L: pregunta (compartida)") }
                static var regularWhatA: String { ls("panel.widgetInfo.budgets.regularWhatA", comment: "Panel Polish #2 — Budgets M/L: respuesta (compartida)") }
                static var howQ: String { ls("panel.widgetInfo.budgets.howQ", comment: "Panel Polish #2 — Budgets: pregunta '¿Cómo interactúo?' (compartida S/M/L)") }
                static var howA: String { ls("panel.widgetInfo.budgets.howA", comment: "Panel Polish #2 — Budgets: respuesta a 'cómo interactúo' (compartida S/M/L)") }
            }

            // MARK: - Bloque 4 (Misc)

            enum ExchangeRate {
                static var title: String { ls("panel.widgetInfo.exchangeRate.title", comment: "Panel Polish #2 — Title sheet pedagógico ExchangeRate") }
                static var chip1: String { ls("panel.widgetInfo.exchangeRate.chip1", comment: "Panel Polish #2 — Chip 1 ExchangeRate (multi-divisa)") }
                static var chip2: String { ls("panel.widgetInfo.exchangeRate.chip2", comment: "Panel Polish #2 — Chip 2 ExchangeRate (tasas actuales)") }
                static var chip3: String { ls("panel.widgetInfo.exchangeRate.chip3", comment: "Panel Polish #2 — Chip 3 ExchangeRate (Interactiva)") }
                static var whatQ: String { ls("panel.widgetInfo.exchangeRate.whatQ", comment: "Panel Polish #2 — ExchangeRate: pregunta") }
                static var whatA: String { ls("panel.widgetInfo.exchangeRate.whatA", comment: "Panel Polish #2 — ExchangeRate: respuesta") }
                static var howQ: String { ls("panel.widgetInfo.exchangeRate.howQ", comment: "Panel Polish #2 — ExchangeRate: pregunta '¿Cómo interactúo con la gráfica?'") }
                static var howA: String { ls("panel.widgetInfo.exchangeRate.howA", comment: "Panel Polish #2 — ExchangeRate: respuesta a 'cómo interactúo'") }
                // Q&A — balance impact (live balance multi-currency fix)
                static var balanceImpactQ: String { ls("panel.widgetInfo.exchangeRate.balanceImpactQ", comment: "Live Balance — ExchangeRate: pregunta sobre cómo el TC afecta al balance") }
                static var balanceImpactA: String { ls("panel.widgetInfo.exchangeRate.balanceImpactA", comment: "Live Balance — ExchangeRate: respuesta sobre cómo el TC afecta al balance") }
            }

            enum WeekdayBar {
                static var title: String { ls("panel.widgetInfo.weekdayBar.title", comment: "Panel Polish #2 — Title sheet pedagógico WeekdayBar") }
                static var chip1: String { ls("panel.widgetInfo.weekdayBar.chip1", comment: "Panel Polish #2 — Chip 1 WeekdayBar (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.weekdayBar.chip2", comment: "Panel Polish #2 — Chip 2 WeekdayBar (período)") }
                static var whatQ: String { ls("panel.widgetInfo.weekdayBar.whatQ", comment: "Panel Polish #2 — WeekdayBar: pregunta '¿Qué estás viendo?' (compartida S/L)") }
                static var smallWhatA: String { ls("panel.widgetInfo.weekdayBar.smallWhatA", comment: "Panel Polish #2 — WeekdayBar S: respuesta") }
                static var largeWhatA: String { ls("panel.widgetInfo.weekdayBar.largeWhatA", comment: "Panel Polish #2 — WeekdayBar L: respuesta") }
            }

            enum ExpensesByNeed {
                static var title: String { ls("panel.widgetInfo.expensesByNeed.title", comment: "Panel Polish #2 — Title sheet pedagógico ExpensesByNeed") }
                static var chip1: String { ls("panel.widgetInfo.expensesByNeed.chip1", comment: "Panel Polish #2 — Chip 1 ExpensesByNeed (entidad)") }
                static var chip2: String { ls("panel.widgetInfo.expensesByNeed.chip2", comment: "Panel Polish #2 — Chip 2 ExpensesByNeed (período)") }
                static var chip3: String { ls("panel.widgetInfo.expensesByNeed.chip3", comment: "Panel Polish #2 — Chip 3 ExpensesByNeed (Interactiva)") }
                static var smallWhatQ: String { ls("panel.widgetInfo.expensesByNeed.smallWhatQ", comment: "Panel Polish #2 — ExpensesByNeed S: pregunta") }
                static var smallWhatA: String { ls("panel.widgetInfo.expensesByNeed.smallWhatA", comment: "Panel Polish #2 — ExpensesByNeed S: respuesta") }
                static var smallHowQ: String { ls("panel.widgetInfo.expensesByNeed.smallHowQ", comment: "Panel Polish #2 — ExpensesByNeed S: pregunta") }
                static var smallHowA: String { ls("panel.widgetInfo.expensesByNeed.smallHowA", comment: "Panel Polish #2 — ExpensesByNeed S: respuesta") }
                static var mediumWhatQ: String { ls("panel.widgetInfo.expensesByNeed.mediumWhatQ", comment: "Panel Polish #2 — ExpensesByNeed M: pregunta") }
                static var mediumWhatA: String { ls("panel.widgetInfo.expensesByNeed.mediumWhatA", comment: "Panel Polish #2 — ExpensesByNeed M: respuesta") }
                static var mediumHowQ: String { ls("panel.widgetInfo.expensesByNeed.mediumHowQ", comment: "Panel Polish #2 — ExpensesByNeed M: pregunta") }
                static var mediumHowA: String { ls("panel.widgetInfo.expensesByNeed.mediumHowA", comment: "Panel Polish #2 — ExpensesByNeed M: respuesta") }
                static var largeWhatQ: String { ls("panel.widgetInfo.expensesByNeed.largeWhatQ", comment: "Panel Polish #2 — ExpensesByNeed L: pregunta") }
                static var largeWhatA: String { ls("panel.widgetInfo.expensesByNeed.largeWhatA", comment: "Panel Polish #2 — ExpensesByNeed L: respuesta") }
                static var largeHowQ: String { ls("panel.widgetInfo.expensesByNeed.largeHowQ", comment: "Panel Polish #2 — ExpensesByNeed L: pregunta '¿Cómo interactúo con la gráfica?'") }
                static var largeHowA: String { ls("panel.widgetInfo.expensesByNeed.largeHowA", comment: "Panel Polish #2 — ExpensesByNeed L: respuesta") }
            }

            enum Sankey {
                static var title: String { ls("panel.widgetInfo.sankey.title", comment: "Stats Categories — Title sheet pedagógico Sankey (Flujo del dinero)") }
                static var chip1: String { ls("panel.widgetInfo.sankey.chip1", comment: "Stats Categories — Chip 1 Sankey (Flujo)") }
                static var chip2: String { ls("panel.widgetInfo.sankey.chip2", comment: "Stats Categories — Chip 2 Sankey (Por necesidad)") }
                static var chip3: String { ls("panel.widgetInfo.sankey.chip3", comment: "Stats Categories — Chip 3 Sankey (Interactiva)") }
                static var whatQ: String { ls("panel.widgetInfo.sankey.whatQ", comment: "Stats Categories — Sankey: pregunta '¿Qué estás viendo?'") }
                static var whatA: String { ls("panel.widgetInfo.sankey.whatA", comment: "Stats Categories — Sankey: respuesta") }
                static var howQ: String { ls("panel.widgetInfo.sankey.howQ", comment: "Stats Categories — Sankey: pregunta '¿Cómo interactúo?'") }
                static var howA: String { ls("panel.widgetInfo.sankey.howA", comment: "Stats Categories — Sankey: respuesta") }
            }
        }

        // MARK: - Panorama group (Cuentas + Salud financiera)

        static var panoramaTitle: String {
            ls("panel.panorama.title", comment: "Collapsible group title that wraps Accounts + Financial Health")
        }
        static var panoramaExpand: String {
            ls("panel.panorama.expand", comment: "VoiceOver action — expand Tu panorama")
        }
        static var panoramaCollapse: String {
            ls("panel.panorama.collapse", comment: "VoiceOver action — collapse Tu panorama")
        }
        static var panoramaCollapsedValue: String {
            ls("panel.panorama.collapsedValue", comment: "Accessibility value when Tu panorama is collapsed")
        }
        static var panoramaExpandedValue: String {
            ls("panel.panorama.expandedValue", comment: "Accessibility value when Tu panorama is expanded")
        }
        /// Resumen mostrado bajo el título de Tus finanzas cuando la sección
        /// está colapsada. Pluraliza por número de cuentas activas.
        static func panoramaCollapsedSummary(_ totalBalance: String, accounts: Int) -> String {
            String.localizedStringWithFormat(
                ls("panel.panorama.collapsedSummary", comment: "Subtitle under panorama title when collapsed: balance + active account count"),
                totalBalance,
                accounts
            )
        }

        static var weekdaySubtitle: String {
            ls("panel.weekdaySubtitle", comment: "Panel weekday widget subtitle — follows selected period")
        }

        enum WeekdayBar {
            /// Title shown in `.small` variant of the weekday bar widget.
            static var smallTitle: String {
                ls("panel.weekdayBar.smallTitle", comment: "Weekday bar widget title shown in the .small size — 'Day of the week'")
            }
            /// Title shown in `.large` / full-width variant of the weekday bar widget.
            static var largeTitle: String {
                ls("panel.weekdayBar.largeTitle", comment: "Weekday bar widget full-width title — 'Average spend by weekday'")
            }
            /// Inline suffix after the weekly KPI amount (e.g. "PEN 1,234 /semana").
            static var perWeekSuffix: String {
                ls("panel.weekdayBar.perWeekSuffix", comment: "Inline suffix after the weekly average amount in .small")
            }
        }

        enum FilterBar {
            /// Section title shown above the active-filter chips when at least
            /// one filter is applied. Hidden entirely when there are no chips.
            static var sectionTitle: String {
                ls("panel.filterBar.sectionTitle", comment: "Section title for the Panel's active-filter chips strip — 'Applied filters'")
            }
        }

        enum PeriodComparison {
            static func vs(_ month: String) -> String {
                String(format: ls("panel.periodComparison.vs %@", comment: "Delta chip 'vs [month]' when current and previous share year"), month)
            }
            static func vsWithYear(_ month: String, _ year: String) -> String {
                String(format: ls("panel.periodComparison.vsWithYear %@ %@", comment: "Delta chip 'vs [month] [yy]' when previous is from a different year"), month, year)
            }
            static var requiresPeriod: String {
                ls("panel.periodComparison.requiresPeriod", comment: "Empty state shown when period is all-time — no bounded previous interval")
            }
        }

        enum SectionsConfig {
            static var title: String { ls("panel.sectionsConfig.title", comment: "Panel sections config sheet title") }
            static var footer: String { ls("panel.sectionsConfig.footer", comment: "Footer hint in Panel sections config") }
            static var emptySection: String { ls("panel.sectionsConfig.emptySection", comment: "Subtitle shown when every widget in a section is individually hidden") }
            // UX 2.2 · L3-6: qué hay en cada sección.
            static var descAccounts: String { ls("panel.sectionsConfig.desc.accounts", comment: "Panel sections config: what the accounts section shows") }
            static var descHealth: String { ls("panel.sectionsConfig.desc.health", comment: "Panel sections config: what the financial health section shows") }
            static var descTrends: String { ls("panel.sectionsConfig.desc.trends", comment: "Panel sections config: what the trends section shows") }
            static var descDistribution: String { ls("panel.sectionsConfig.desc.distribution", comment: "Panel sections config: what the distribution section shows") }
            static var descPlanning: String { ls("panel.sectionsConfig.desc.planning", comment: "Panel sections config: what the planning section shows") }
            static var descLatestRecords: String { ls("panel.sectionsConfig.desc.latestRecords", comment: "Panel sections config: what the latest records section shows") }
            static var descTools: String { ls("panel.sectionsConfig.desc.tools", comment: "Panel sections config: what the tools section shows") }
            static func restoreWidgets(_ name: String) -> String {
                String(format: ls("panel.sectionsConfig.restoreWidgets %@", comment: "Button/accessibility label to restore all widgets of a section"), name)
            }
            // Revisión por vistas 2.3, PN-8: ↻ dice lo que hace y pregunta antes.
            static var resetOrder: String { ls("panel.sectionsConfig.resetOrder", comment: "Accessibility label of the ↻ button in Configure Panel: puts the sections back in their original order") }
            static var resetOrderTitle: String { ls("panel.sectionsConfig.resetOrder.title", comment: "Alert title asking before putting the Panel sections back in their original order") }
            static var resetOrderMessage: String { ls("panel.sectionsConfig.resetOrder.message", comment: "Alert message: only the order of the Panel sections changes; which ones are on or off stays") }
            static var resetConfirm: String { ls("panel.sectionsConfig.resetOrder.confirm", comment: "Alert button that confirms resetting (Panel sections order or a section's widgets)") }
        }

        enum SectionPrefs {
            static var title: String {
                ls("panel.sectionPrefs.title", comment: "Per-section preferences sheet title (P20-03)")
            }
            static func resetTitle(_ section: String) -> String {
                String(format: ls("panel.sectionPrefs.reset.title %@", comment: "Alert title asking before putting a Panel section's widgets back as they came; %@ is the section name"), section)
            }
            static var resetMessage: String { ls("panel.sectionPrefs.reset.message", comment: "Alert message: the section's widgets go back to how they came (which show, order and size)") }
        }

        /// Salud financiera (P20-06 — Financial Score).
        enum Health {
            // Section title inside the card header.
            static var cardTitle: String {
                ls("panel.health.cardTitle", comment: "Salud financiera card header title")
            }

            // Em-dash placeholder used whenever a sub-score is N/A.
            static var emptyBadge: String {
                ls("panel.health.emptyBadge", comment: "Em-dash placeholder for a mini-ring with no data")
            }

            // Sub-score labels shown under each mini ring.
            static var subScoreBudget: String {
                ls("panel.health.subScore.budget", comment: "Budget sub-score label")
            }
            static var subScoreActivity: String {
                ls("panel.health.subScore.activity", comment: "Activity sub-score label")
            }
            static var subScoreBills: String {
                ls("panel.health.subScore.bills", comment: "Bills sub-score label")
            }

            // MARK: Detail sheet — Total (ring principal).
            static var totalSheetTitle: String {
                ls("panel.health.total.sheet.title", comment: "Total score detail sheet title")
            }
            static var totalSheetExplanation: String {
                ls("panel.health.total.sheet.explanation", comment: "Total score explanation — how the composite is built")
            }
            static var totalHeadlineHigh: String {
                ls("panel.health.total.headline.high", comment: "Encouraging headline for total score ≥ 90")
            }
            static var totalHeadlineMid: String {
                ls("panel.health.total.headline.mid", comment: "Encouraging headline for total score 70-89")
            }
            static var totalHeadlineLow: String {
                ls("panel.health.total.headline.low", comment: "Encouraging headline for total score < 70")
            }
            static var totalHeadlineEmpty: String {
                ls("panel.health.total.headline.empty", comment: "Warm headline when there's no data yet")
            }

            // MARK: Detail sheet — Budget.
            static var budgetSheetTitle: String {
                ls("panel.health.budget.sheet.title", comment: "Budget detail sheet title")
            }
            static var budgetSheetExplanation: String {
                ls("panel.health.budget.sheet.explanation", comment: "Budget explanation — how it is calculated")
            }
            static var budgetHeadlineHigh: String {
                ls("panel.health.budget.headline.high", comment: "Encouraging headline for budget sub-score ≥ 90")
            }
            static var budgetHeadlineMid: String {
                ls("panel.health.budget.headline.mid", comment: "Encouraging headline for budget sub-score 70-89")
            }
            static var budgetHeadlineLow: String {
                ls("panel.health.budget.headline.low", comment: "Encouraging headline for budget sub-score < 70")
            }
            static var budgetHeadlineEmpty: String {
                ls("panel.health.budget.headline.empty", comment: "Warm headline when the user has no budgets yet")
            }
            static var budgetCTAView: String {
                ls("panel.health.budget.cta.view", comment: "CTA label: Go to budgets tab")
            }
            static var budgetCTACreate: String {
                ls("panel.health.budget.cta.create", comment: "CTA label: Create first budget")
            }
            // UX 2.2 · L3-14: de dónde sale la nota.
            static func partTitle(_ name: String, weight: Int) -> String {
                String(format: ls("panel.health.part.title", comment: "Health breakdown row: part name and its weight. %1$@ = name, %2$d = percent"), name, weight)
            }
            static var partBudget: String { ls("panel.health.part.budget", comment: "Health breakdown: what the budgets part measures") }
            static var partActivity: String { ls("panel.health.part.activity", comment: "Health breakdown: what the rhythm part measures") }
            static var partBills: String { ls("panel.health.part.bills", comment: "Health breakdown: what the commitments part measures") }
            static var partNotCounting: String { ls("panel.health.part.notCounting", comment: "Health breakdown: a part without data, so it does not count") }
            static var improveBudget: String { ls("panel.health.improve.budget", comment: "Health: what would raise the score most (budgets)") }
            static var improveActivity: String { ls("panel.health.improve.activity", comment: "Health: what would raise the score most (rhythm)") }
            static var improveBills: String { ls("panel.health.improve.bills", comment: "Health: what would raise the score most (commitments)") }
            static var improveNothing: String { ls("panel.health.improve.nothing", comment: "Health: all three parts are fine") }
            static var scaleNote: String { ls("panel.health.scaleNote", comment: "Health sheet: the scale of the total score") }
            // Lote 1 de la nota de salud (11-nov-2026): el mensaje breve de la tarjeta, siempre un paso concreto.
            static var cardStepActivity: String { ls("panel.health.card.step.activity", comment: "Health card: step to raise rhythm") }
            static var cardStepBudget: String { ls("panel.health.card.step.budget", comment: "Health card: step to raise budgets") }
            static var cardStepBills: String { ls("panel.health.card.step.bills", comment: "Health card: step to raise planned payments") }
            static var cardStepGood: String { ls("panel.health.card.step.good", comment: "Health card: every part is doing well") }
            static var cardStartActivity: String { ls("panel.health.card.start.activity", comment: "Health card, no score: rhythm has no data") }
            static var cardStartBudget: String { ls("panel.health.card.start.budget", comment: "Health card, no score: budgets have no data") }
            static var cardStartBills: String { ls("panel.health.card.start.bills", comment: "Health card, no score: planned payments have no data") }
            // Revisión 2.3, decisión 9 (PN-2): sin nota hasta tener dos de tres partes, y lo que la nota no ve.
            static var missingAllParts: String {
                ls("panel.health.missing.all", comment: "Health card without a score and no part with data: the score needs data in two of the three parts")
            }
            static func missingTwoParts(_ first: String, _ second: String) -> String {
                String(format: ls("panel.health.missing.two", comment: "Health card without a score: only one part has data. %1$@ and %2$@ = names of the two parts still without data (e.g. Budgets, Commitments)"), first, second)
            }
            static func unseen(_ items: String) -> String {
                String(format: ls("panel.health.unseen", comment: "Health card: line with what is going wrong and the score does not count. %@ = list of items joined with ' · '"), items)
            }
            static func unseenNegativeAccount(_ name: String) -> String {
                String(format: ls("panel.health.unseen.negativeAccount", comment: "Health card, item of the 'not counted' line: an account with a negative balance. %@ = account name"), name)
            }
            static var totalHeadlineHighWithAlerts: String {
                ls("panel.health.total.headline.highWithAlerts", comment: "Health sheet headline for a total score ≥ 90 while something is going wrong (over budget, account below zero)")
            }
            static var totalHeadlineNotYet: String {
                ls("panel.health.total.headline.notYet", comment: "Health sheet headline when there is data but not enough for a score yet")
            }

            // MARK: Detail sheet — Activity.
            static var activitySheetTitle: String {
                ls("panel.health.activity.sheet.title", comment: "Activity detail sheet title")
            }
            static var activitySheetExplanation: String {
                ls("panel.health.activity.sheet.explanation", comment: "Activity explanation — how it is calculated")
            }
            static var activityHeadlineHigh: String {
                ls("panel.health.activity.headline.high", comment: "Encouraging headline for activity sub-score ≥ 90")
            }
            static var activityHeadlineMid: String {
                ls("panel.health.activity.headline.mid", comment: "Encouraging headline for activity sub-score 70-89")
            }
            static var activityHeadlineLow: String {
                ls("panel.health.activity.headline.low", comment: "Encouraging headline for activity sub-score < 70")
            }
            static var activityHeadlineEmpty: String {
                ls("panel.health.activity.headline.empty", comment: "Warm headline when the user has no transactions yet")
            }
            static var activityCTAView: String {
                ls("panel.health.activity.cta.view", comment: "CTA label: Go to records")
            }
            static var activityCTACreate: String {
                ls("panel.health.activity.cta.create", comment: "CTA label: Register first transaction")
            }

            // MARK: Detail sheet — Bills.
            static var billsSheetTitle: String {
                ls("panel.health.bills.sheet.title", comment: "Bills detail sheet title")
            }
            static var billsSheetExplanation: String {
                ls("panel.health.bills.sheet.explanation", comment: "Bills explanation — how it is calculated")
            }
            static var billsSheetExplanationExpensesOnly: String {
                ls("panel.health.bills.sheet.explanation.expensesOnly", comment: "Bills explanation in expenses-only mode — coverage only, no income mention")
            }
            static var billsHeadlineHigh: String {
                ls("panel.health.bills.headline.high", comment: "Encouraging headline for bills sub-score ≥ 90")
            }
            static var billsHeadlineMid: String {
                ls("panel.health.bills.headline.mid", comment: "Encouraging headline for bills sub-score 70-89")
            }
            static var billsHeadlineLow: String {
                ls("panel.health.bills.headline.low", comment: "Encouraging headline for bills sub-score < 70")
            }
            static var billsHeadlineEmpty: String {
                ls("panel.health.bills.headline.empty", comment: "Warm headline when the user has no scheduled payments yet")
            }
            static var billsCTAView: String {
                ls("panel.health.bills.cta.view", comment: "CTA label: Go to scheduled payments")
            }
            static var billsCTACreate: String {
                ls("panel.health.bills.cta.create", comment: "CTA label: Create first scheduled payment")
            }

            /// VoiceOver summary for the whole Salud Financiera card.
            /// Placeholders receive strings so they can carry em-dashes or numbers.
            static func voiceoverSummary(
                total: String, budget: String, activity: String, bills: String
            ) -> String {
                String(
                    format: ls("panel.health.voiceover.summary", comment: "VoiceOver summary for the Salud Financiera card"),
                    total, budget, activity, bills
                )
            }

            /// VoiceOver snippet for a single sub-score bar ("94 out of 100").
            static func scoreVoiceover(score: Int) -> String {
                String(
                    format: ls("panel.health.voiceover.score", comment: "VoiceOver — sub-score value + out of 100"),
                    score
                )
            }

            /// VoiceOver fallback read when a sub-score is nil (no data yet).
            static var noData: String {
                ls("panel.health.voiceover.noData", comment: "VoiceOver fallback when a sub-score has no data")
            }
        }

        /// Hero del Panel (PP2-01). El chip conserva el sufijo de mes sólo durante la primera semana.
        enum Hero {
            /// Label inline arriba del monto disponible — desambigua qué
            /// representa el monto. Se compone con el `displayName` del
            /// período actual ("Disponible · Este mes", "Available · This year").
            // Decisión 8 de la revisión 2.3 (9-nov-2026): el mismo vocabulario en toda la app. «Tienes» es lo que hay
            // en las cuentas; «Te queda» es lo que entró menos lo que salió. Estadísticas usa estas mismas claves.
            static var haveToday: String {
                ls("panel.hero.haveToday", comment: "Panel hero label of the big figure: the money in the accounts today. Does not follow the period")
            }
            static var oweToday: String {
                ls("panel.hero.oweToday", comment: "Panel hero label of the big figure when the accounts add up to a debt. The figure is shown without sign")
            }
            static func leftInMonth(_ month: String) -> String {
                String(format: ls("panel.hero.leftInMonth", comment: "Label before the amount of income minus expenses of last month, with its name (\"In October you had left\"). %@ = month name"), month)
            }

            // UX 2.2 · L3-1/L3-2/L3-3: el rótulo dice qué mide la cifra y una línea dice de dónde sale.
            static func expensesOfMonth(_ month: String) -> String {
                String(format: ls("panel.hero.expensesOfMonth", comment: "Panel hero label when only expenses are shown. %@ = month name"), month)
            }
            static func incomeOfMonth(_ month: String) -> String {
                String(format: ls("panel.hero.incomeOfMonth", comment: "Panel hero label when only income is shown. %@ = month name"), month)
            }
            /// VoiceOver de la pastilla de ingresos del hero: qué es y cuánto. Clave propia y no `accountDetail.moneyIn`: misma
            /// palabra hoy, pero acoplar dos pantallas por un literal es cómo acaban cambiando juntas.
            static func incomePill(_ amount: String) -> String {
                String(format: ls("panel.hero.incomePill", comment: "VoiceOver label of the income pill under the panel hero. %@ = amount"), amount)
            }
            static func expensePill(_ amount: String) -> String {
                String(format: ls("panel.hero.expensePill", comment: "VoiceOver label of the expense pill under the panel hero. %@ = amount"), amount)
            }
            static var noMovements: String {
                ls("panel.hero.noMovements", comment: "Line under the panel hero when the period has no income or expenses yet")
            }
            static var seeDetail: String {
                ls("panel.hero.seeDetail", comment: "Small hint next to the panel hero label: tapping opens Statistics")
            }
            static var onlyExpensesChip: String {
                ls("panel.hero.onlyExpensesChip", comment: "Chip under the panel hero while the expenses-only filter is on")
            }
            static var onlyIncomeChip: String {
                ls("panel.hero.onlyIncomeChip", comment: "Chip under the panel hero while the income-only filter is on")
            }
            static var clearNatureFilter: String {
                ls("panel.hero.clearNatureFilter", comment: "VoiceOver label of the chip that removes the income/expense filter")
            }
        }
        static var totalBalance: String {
            ls("panel.totalBalance", comment: "Total balance label")
        }
        static func greeting(_ name: String) -> String {
            String(format: ls("panel.greeting", comment: ""), name)
        }
        static func title(_ name: String) -> String {
            String(format: ls("panel.title", comment: ""), name)
        }
        /// Píldora de IA en la fila de acciones del Panel. Clave propia y no la
        /// de `cashFlowPlan`: misma palabra hoy, pero acoplar dos pantallas por
        /// un literal es cómo acaban cambiando juntas sin querer.
        /// Nombre de la línea discontinua de la gráfica de saldo (UX 2.2 · L3-17). %@ = cifra corta («99K»).
        static func trendAverageLabel(_ value: String) -> String {
            String(format: ls("panel.trend.averageLabel", comment: "Balance chart: label of the dashed average line. %@ = short amount"), value)
        }
        /// Junto al chip de variación de la gráfica: contra qué fecha compara (decisión 11 de 2.3). %@ = «20 oct».
        static func trendVersusDate(_ date: String) -> String {
            String(format: ls("panel.trend.versusDate", comment: "Trend chart: next to the % chip, the date of the previous period it compares against. %@ = short date, e.g. '20 Oct'"), date)
        }
        /// La fila de inicio y fin bajo la gráfica de saldo: «1 nov S/ X → hoy S/ Y».
        static var trendToday: String {
            ls("panel.trend.today", comment: "Balance chart start-to-end row: the word for 'today' in '1 Nov S/ X → today S/ Y'. Lowercase mid-sentence")
        }
        /// VoiceOver de la fila de inicio y fin. %1$@ = fecha de inicio, %2$@ = saldo de inicio, %3$@ = «hoy» o fecha
        /// final, %4$@ = saldo final.
        static func trendStartEndAccessibility(_ startDate: String, _ startAmount: String, _ endDate: String, _ endAmount: String) -> String {
            String(format: ls("panel.trend.startEnd.a11y", comment: "VoiceOver for the balance chart start-to-end row. %1$@ = start date, %2$@ = start balance, %3$@ = 'today' or end date, %4$@ = end balance"), startDate, startAmount, endDate, endAmount)
        }
        /// Los días 1 y 2 de «Este mes» (decisión 10 de 2.3): la línea del hero que dice que el mes acaba de empezar.
        enum MonthStart {
            static func dayOfMonth(_ day: Int, _ total: Int) -> String {
                String(format: ls("panel.monthStart.dayOfMonth", comment: "Panel hero, first two days of the month: 'Day 1 of 31'. %1$d = day of month, %2$d = days in month"), day, total)
            }
            static var last30Days: String {
                ls("panel.monthStart.last30Days", comment: "Panel hero, first two days of the month: link that switches the period selector to 'Last 30 days'")
            }
            static func previousMonth(_ month: String) -> String {
                String(format: ls("panel.monthStart.previousMonth", comment: "Panel hero, first two days of the month: link that switches the period selector to last month. %@ = month name, e.g. 'October'"), month)
            }
        }
        /// La cola de avisos del Panel (UX 2.2 · L3-8).
        enum Notices {
            static func position(_ index: Int, _ total: Int) -> String {
                String(format: ls("panel.notices.position", comment: "Panel notices pager: which notice of how many. %1$d = position, %2$d = total"), index, total)
            }
            static var next: String { ls("panel.notices.next", comment: "Panel notices pager: button that shows the next notice") }
        }
        /// Botón rosa del Panel sin cuentas, en lugar de la fila de acciones apagada (UX 2.2 · L3-10).
        static var createFirstAccount: String { ls("panel.createFirstAccount", comment: "Panel with no accounts: pink button that creates the first account") }
        static var createFirstAccountHint: String { ls("panel.createFirstAccountHint", comment: "Line under the create-first-account button on the Panel") }
        /// Línea bajo «Crear categorías» del Panel: hay cuenta pero ninguna categoría con la que registrar (card omw5).
        static var createCategoriesHint: String { ls("panel.createCategoriesHint", comment: "Line under the create-categories button on the Panel: there is an account but no category to record with") }

        /// Palabra bajo el icono de voz y de foto en la fila de acciones del Panel (UX 2.2 · L4-1). Corta a
        /// propósito: va debajo del icono, dentro del mismo botón, y no puede ensanchar la fila.
        static var voiceShort: String { ls("panel.voiceShort", comment: "Panel quick actions — one short word under the voice icon") }
        static var photoShort: String { ls("panel.photoShort", comment: "Panel quick actions — one short word under the photo icon") }

        static var fabVoice: String {
            ls("panel.fabVoice", comment: "")
        }
        static var fabImage: String {
            ls("panel.fabImage", comment: "")
        }
        static var fabManual: String {
            ls("panel.fabManual", comment: "")
        }
        static var spent: String {
            ls("panel.spent", comment: "Spent label for expenses-only mode account cards")
        }
        static var aiInsightsTitle: String {
            ls("panel.aiInsightsTitle", comment: "AI insights toggle title")
        }
        static var aiInsightsDescription: String {
            ls("panel.aiInsightsDescription", comment: "AI insights toggle description")
        }
        static var dismissInsight: String {
            ls("panel.dismissInsight", comment: "Dismiss contextual insight accessibility label")
        }
        static var aiConsentRequired: String {
            ls("panel.aiConsentRequired", comment: "Hint when AI consent not accepted")
        }
        static var preparingInsight: String {
            ls("panel.preparingInsight", comment: "Loading state before LLM call")
        }
        static var insightMenuRegenerate: String {
            ls("panel.insightMenuRegenerate", comment: "Regenerate insight menu option")
        }
        static var insightMenuDifferentAngle: String {
            ls("panel.insightMenuDifferentAngle", comment: "Different angle menu option")
        }
        static var insightMenuHideHour: String {
            ls("panel.insightMenuHideHour", comment: "Hide for one hour menu option")
        }
        static var insightMenuHideToday: String {
            ls("panel.insightMenuHideToday", comment: "Hide for today menu option")
        }

        // MARK: - Live Anchor Education ("Tu saldo hoy" sheet)

        enum FXPnL {
            static var titleGain: String {
                ls("panel.fxPnL.titleGain", comment: "FX P&L card title when the user gained value from exchange rates")
            }
            static var titleLoss: String {
                ls("panel.fxPnL.titleLoss", comment: "FX P&L card title when the user lost value from exchange rates")
            }
            static func sentenceHoldingUpFormat(_ currency: String, _ percent: String) -> String {
                String(format: ls("panel.fxPnL.sentenceHoldingUpFormat", comment: "Card sentence, positive balance, rate rose. %1$@ is the plural currency name (e.g. 'dolares'), %2$@ a percentage"), currency, percent)
            }
            static func sentenceHoldingDownFormat(_ currency: String, _ percent: String) -> String {
                String(format: ls("panel.fxPnL.sentenceHoldingDownFormat", comment: "Card sentence, positive balance, rate fell. %1$@ plural currency name, %2$@ percentage"), currency, percent)
            }
            static func sentenceDebtUpFormat(_ currency: String, _ percent: String) -> String {
                String(format: ls("panel.fxPnL.sentenceDebtUpFormat", comment: "Card sentence, NEGATIVE balance (a debt), rate rose so the debt got more expensive. %1$@ plural currency name, %2$@ percentage"), currency, percent)
            }
            static func sentenceDebtDownFormat(_ currency: String, _ percent: String) -> String {
                String(format: ls("panel.fxPnL.sentenceDebtDownFormat", comment: "Card sentence, NEGATIVE balance (a debt), rate fell so the debt got cheaper. %1$@ plural currency name, %2$@ percentage"), currency, percent)
            }
            static var openDetail: String {
                ls("panel.fxPnL.openDetail", comment: "Accessibility hint: opens the per-currency FX detail sheet")
            }
            static var sheetTitle: String {
                ls("panel.fxPnL.sheetTitle", comment: "Title of the FX gain/loss detail sheet")
            }
            static var totalLabel: String {
                ls("panel.fxPnL.totalLabel", comment: "Label above the total FX gain/loss amount in the sheet")
            }
            static func sheetIntroFormat(_ currency: String) -> String {
                String(format: ls("panel.fxPnL.sheetIntroFormat", comment: "Sheet paragraph explaining where the number comes from. %@ is the preferred currency code or symbol"), currency)
            }
            static func rowRatesFormat(_ entryRate: String, _ todayRate: String) -> String {
                String(format: ls("panel.fxPnL.rowRatesFormat", comment: "Per-currency row subtitle: %1$@ is the average entry exchange rate, %2$@ today's rate"), entryRate, todayRate)
            }
            static func rowValueTodayFormat(_ value: String) -> String {
                String(format: ls("panel.fxPnL.rowValueTodayFormat", comment: "Per-currency row: what that balance is worth today in the preferred currency. %@ is the formatted amount"), value)
            }
            static var averageNote: String {
                ls("panel.fxPnL.averageNote", comment: "The entry rate is that of the money you still hold (first in, first out)")
            }
            static var estimatedRateNote: String {
                ls("panel.fxPnL.estimatedRateNote", comment: "Caveat shown when some conversion used a rate that was not today's")
            }
        }

        enum LiveAnchorEducation {
            static var title: String {
                ls("panel.liveAnchorEducation.title", comment: "Sheet title: educative sheet about today's balance at current FX rate")
            }
            static func heroFormat(_ amount: String) -> String {
                String(format: ls("panel.liveAnchorEducation.heroFormat", comment: "Hero of the sheet, e.g. 'Hoy tienes S/ 28,594'"), amount)
            }
            static func bodyLineOneFormat(_ currency: String) -> String {
                String(format: ls("panel.liveAnchorEducation.bodyLineOneFormat", comment: "Explanation line 1, %@ is preferred currency code or symbol"), currency)
            }
            static func bodyLineTwoFormat(_ historical: String) -> String {
                String(format: ls("panel.liveAnchorEducation.bodyLineTwoFormat", comment: "Explanation line 2, %@ is historical balance formatted"), historical)
            }
            static var bodyLineThree: String {
                ls("panel.liveAnchorEducation.bodyLineThree", comment: "Explanation line 3: why the difference exists")
            }
            static var todayQuestion: String {
                ls("panel.liveAnchorEducation.todayQuestion", comment: "Section title above the hero amount: 'How much you have today'")
            }
            static var whyQuestion: String {
                ls("panel.liveAnchorEducation.whyQuestion", comment: "Section title above the explanation paragraph: 'Why this amount?'")
            }
            static var breakdownToggle: String {
                ls("panel.liveAnchorEducation.breakdownToggle", comment: "Section header above the per-currency rows: 'By currency'")
            }
            /// UX 2.2 · L3-15: título de la suma moneda por moneda, y la segunda frase de la explicación corta.
            static var sumTitle: String { ls("panel.liveAnchorEducation.sumTitle", comment: "Live balance sheet: heading of the per-currency sum") }
            static var bodyShortWhy: String { ls("panel.liveAnchorEducation.bodyShortWhy", comment: "Live balance sheet: why the balance moves on its own (second sentence)") }
            static func breakdownRowConvertedFormat(_ converted: String) -> String {
                String(format: ls("panel.liveAnchorEducation.breakdownRowConvertedFormat", comment: "Per-row conversion suffix, e.g. '≈ S/ 1,140 hoy'"), converted)
            }
            static var coachTitle: String {
                ls("panel.liveAnchorEducation.coachTitle", comment: "Coach mark title shown first time on multi-currency users")
            }
            static var coachMessage: String {
                ls("panel.liveAnchorEducation.coachMessage", comment: "Coach mark body shown first time on multi-currency users")
            }
            static var dotA11yLabel: String {
                ls("panel.liveAnchorEducation.dotA11yLabel", comment: "VoiceOver label for the today dot in the trend chart")
            }
        }
    }

    // MARK: - Balance Status

    enum BalanceStatus {
        static var good: String { ls("balance.status.good", comment: "") }
        static var critical: String { ls("balance.status.critical", comment: "") }
        static var normal: String { ls("balance.status.normal", comment: "") }
    }

    // MARK: - Budget

    enum Budget {
        static var noInactive: String { ls("budget.noInactive", comment: "") }
    }

    // MARK: - Trend

    enum Trend {
        static var title: String {
            ls("trend.title", comment: "Trends section title")
        }
        static var balanceTitle: String {
            ls("trend.balance.title", comment: "Balance trend title")
        }
        static var incomeTitle: String {
            ls("trend.income.title", comment: "Income trend title")
        }
        static var expenseTitle: String {
            ls("trend.expense.title", comment: "Expense trend title")
        }
        static var filterBlockedMessage: String {
            ls(
                "trend.filterBlockedMessage",
                comment: "Message shown when user tries to select balance/income with category filters active"
            )
        }
        static var filterBlockedTitle: String {
            ls("trend.filterBlockedTitle", comment: "")
        }
    }

    // MARK: - Trend Types

    enum TrendType {
        static var balance: String {
            ls("trendType.balance", comment: "Balance type")
        }
        static var income: String { ls("trendType.income", comment: "Income type") }
        static var expense: String {
            ls("trendType.expense", comment: "Expense type")
        }
    }

    // MARK: - Cash Flow

    enum CashFlow {
        static var title: String { ls("cashFlow.title", comment: "Cash flow title") }
        static var income: String { ls("cashFlow.income", comment: "Income label") }
        static var expense: String {
            ls("cashFlow.expense", comment: "Expense label")
        }
        static var net: String { ls("cashFlow.net", comment: "Net label") }
        static var netFlow: String {
            ls("cashFlow.netFlow", comment: "Net flow label")
        }
    }

    // MARK: - Cash Flow Plan

    enum CashFlowPlan {
        // Setup
        static var title: String { ls("cashFlowPlan.title", comment: "") }
        static var description: String { ls("cashFlowPlan.description", comment: "") }
        static var createButton: String { ls("cashFlowPlan.createButton", comment: "") }
        static var startingBalance: String { ls("cashFlowPlan.startingBalance", comment: "") }
        static var startingBalanceHelper: String { ls("cashFlowPlan.startingBalanceHelper", comment: "") }
        static var incomeSection: String { ls("cashFlowPlan.incomeSection", comment: "") }
        static var expenseSection: String { ls("cashFlowPlan.expenseSection", comment: "") }
        static var recommendedBadge: String { ls("cashFlowPlan.recommendedBadge", comment: "") }
        static var otherExpensesLabel: String { ls("cashFlowPlan.otherExpenses", comment: "") }
        static var otherExpensesDesc: String { ls("cashFlowPlan.otherExpensesDesc", comment: "") }
        static var otherIncomeLabel: String { ls("cashFlowPlan.otherIncome", comment: "") }
        static var emptyState: String { ls("cashFlowPlan.emptyState", comment: "") }
        static var emptyStateMessage: String { ls("cashFlowPlan.emptyStateMessage", comment: "") }
        static var monthsActive: String { ls("cashFlowPlan.monthsActive", comment: "") }
        static func suggestedSource(_ months: Int) -> String {
            String(format: ls("cashFlowPlan.suggestedSource", comment: ""), months)
        }
        static var bannerTitle: String { ls("cashFlowPlan.bannerTitle", comment: "") }
        static var bannerBody: String { ls("cashFlowPlan.bannerBody", comment: "") }
        static var selectAll: String { ls("cashFlowPlan.selectAll", comment: "") }
        static var total: String { ls("cashFlowPlan.total", comment: "") }
        static var aiChipLabel: String { ls("cashFlowPlan.aiChipLabel", comment: "AI chip toggle — IA/AI/KI per locale") }
        static var lineNameLabel: String { ls("cashFlowPlan.lineNameLabel", comment: "") }
        static var lineNameHint: String { ls("cashFlowPlan.lineNameHint", comment: "") }

        // Hints
        static var availableHintTitle: String { ls("cashFlowPlan.availableHintTitle", comment: "") }
        static var availableHintMessage: String { ls("cashFlowPlan.availableHintMessage", comment: "") }
        static var accumulatedHintTitle: String { ls("cashFlowPlan.accumulatedHintTitle", comment: "") }
        static var accumulatedHintMessage: String { ls("cashFlowPlan.accumulatedHintMessage", comment: "") }

        // Edit starting balance
        static var editStartingBalance: String { ls("cashFlowPlan.editStartingBalance", comment: "") }
        static var editStartingBalanceSave: String { ls("cashFlowPlan.editStartingBalanceSave", comment: "") }
        static var startingBalanceDateLabel: String { ls("cashFlowPlan.startingBalanceDateLabel", comment: "") }
        static var startingBalanceDateHelper: String { ls("cashFlowPlan.startingBalanceDateHelper", comment: "") }

        // Horizon config
        static var configureHorizon: String { ls("cashFlowPlan.configureHorizon", comment: "") }
        static var monthsAhead: String { ls("cashFlowPlan.monthsAhead", comment: "") }
        static var monthsBack: String { ls("cashFlowPlan.monthsBack", comment: "") }
        static var showAccumulatedBalance: String { ls("cashFlowPlan.showAccumulatedBalance", comment: "") }

        // Month summary
        static func monthSummaryOnTrack(_ percent: Int) -> String {
            String(format: ls("cashFlowPlan.monthSummaryOnTrack", comment: ""), percent)
        }
        static func monthSummaryOver(_ percent: Int) -> String {
            String(format: ls("cashFlowPlan.monthSummaryOver", comment: ""), percent)
        }
        static func monthSummaryUnder(_ percent: Int) -> String {
            String(format: ls("cashFlowPlan.monthSummaryUnder", comment: ""), percent)
        }

        // Table / Detail
        static var available: String { ls("cashFlowPlan.available", comment: "") }
        static var accumulated: String { ls("cashFlowPlan.accumulated", comment: "") }
        static var accumulatedShort: String { ls("cashFlowPlan.accumulatedShort", comment: "") }
        static var addLine: String { ls("cashFlowPlan.addLine", comment: "") }
        static var thisMonth: String { ls("cashFlowPlan.thisMonth", comment: "") }
        static var pastMonth: String { ls("cashFlowPlan.pastMonth", comment: "") }
        static var futureMonth: String { ls("cashFlowPlan.futureMonth", comment: "") }
        static func executionPercent(_ percent: Int) -> String {
            String(format: ls("cashFlowPlan.executionPercent", comment: ""), percent)
        }

        // Config
        static var estimationMethod: String { ls("cashFlowPlan.estimationMethod", comment: "") }
        static var calculationMethodTitle: String { ls("cashFlowPlan.calculationMethodTitle", comment: "") }
        static var average3m: String { ls("cashFlowPlan.average3m", comment: "") }
        static var average6m: String { ls("cashFlowPlan.average6m", comment: "") }
        static var average12m: String { ls("cashFlowPlan.average12m", comment: "") }
        static var lastMonth: String { ls("cashFlowPlan.lastMonth", comment: "") }
        static var manual: String { ls("cashFlowPlan.manual", comment: "") }
        static var scheduled: String { ls("cashFlowPlan.scheduled", comment: "") }
        static var trend: String { ls("cashFlowPlan.trend", comment: "") }
        static var custom: String { ls("cashFlowPlan.custom", comment: "") }
        static var contextLabel: String { ls("cashFlowPlan.context", comment: "") }

        // Method descriptions
        static var average3mDesc: String { ls("cashFlowPlan.average3mDesc", comment: "") }
        static var average6mDesc: String { ls("cashFlowPlan.average6mDesc", comment: "") }
        static var average12mDesc: String { ls("cashFlowPlan.average12mDesc", comment: "") }
        static var lastMonthDesc: String { ls("cashFlowPlan.lastMonthDesc", comment: "") }
        static var manualDesc: String { ls("cashFlowPlan.manualDesc", comment: "") }
        static var scheduledDesc: String { ls("cashFlowPlan.scheduledDesc", comment: "") }
        static var trendDesc: String { ls("cashFlowPlan.trendDesc", comment: "") }
        static var customDesc: String { ls("cashFlowPlan.customDesc", comment: "") }
        static var trendLabel: String { ls("cashFlowPlan.trendLabel", comment: "") }
        static var rangeLabel: String { ls("cashFlowPlan.rangeLabel", comment: "") }

        // Popover
        static var plan: String { ls("cashFlowPlan.plan", comment: "") }
        static var real: String { ls("cashFlowPlan.real", comment: "") }
        static var realIncome: String { ls("cashFlowPlan.realIncome", comment: "") }
        static var difference: String { ls("cashFlowPlan.difference", comment: "") }
        static var adjustAmount: String { ls("cashFlowPlan.adjustAmount", comment: "") }

        // Others
        static var othersTitle: String { ls("cashFlowPlan.othersTitle", comment: "") }
        static var othersDesc: String { ls("cashFlowPlan.othersDesc", comment: "") }
        static var othersHint: String { ls("cashFlowPlan.othersHint", comment: "") }
        static var othersIncomeTitle: String { ls("cashFlowPlan.othersIncomeTitle", comment: "") }
        static var othersIncomeDesc: String { ls("cashFlowPlan.othersIncomeDesc", comment: "") }
        static var othersIncomeHint: String { ls("cashFlowPlan.othersIncomeHint", comment: "") }
        static var promoteCategory: String { ls("cashFlowPlan.promoteCategory", comment: "") }

        // Actions
        static var resetPlan: String { ls("cashFlowPlan.resetPlan", comment: "") }
        static var resetConfirmation: String { ls("cashFlowPlan.resetConfirmation", comment: "") }
        static var deleteLineConfirmation: String { ls("cashFlowPlan.deleteLineConfirmation", comment: "") }
        static var deleteLine: String { ls("cashFlowPlan.deleteLine", comment: "") }
        static func suggestPayment(_ name: String) -> String {
            String(format: ls("cashFlowPlan.suggestPayment", comment: ""), name)
        }

        // Charts
        static var chartsTitle: String { ls("cashFlowPlan.chartsTitle", comment: "") }
        static var chartsSectionTitle: String { ls("cashFlowPlan.chartsSectionTitle", comment: "") }
        static var accumulatedBalance: String { ls("cashFlowPlan.accumulatedBalance", comment: "") }
        static var incomeVsExpense: String { ls("cashFlowPlan.incomeVsExpense", comment: "") }
        static var composition: String { ls("cashFlowPlan.composition", comment: "") }
        static var realVsPlan: String { ls("cashFlowPlan.realVsPlan", comment: "") }
        static var trendByLine: String { ls("cashFlowPlan.trendByLine", comment: "") }

        // Cell Detail (Inc 4)
        static var cellDetailOf: String { ls("cashFlowPlan.cellDetailOf", comment: "") }
        static func cellDetailRemaining(_ amount: String) -> String {
            String(format: ls("cashFlowPlan.cellDetailRemaining", comment: ""), amount)
        }
        static func cellDetailPendingIncome(_ amount: String) -> String {
            String(format: ls("cashFlowPlan.cellDetailPendingIncome", comment: ""), amount)
        }
        static var cellDetailRecentTransactions: String { ls("cashFlowPlan.cellDetailRecentTransactions", comment: "") }
        static var cellDetailSpent: String { ls("cashFlowPlan.cellDetailSpent", comment: "") }
        static var cellDetailEarned: String { ls("cashFlowPlan.cellDetailEarned", comment: "") }
        /// «Gastaste S/ 120; el estimado era S/ 100.» Una frase entera: pegar «vs» a mano salía «vs» en los 16 idiomas.
        static func cellDetailSpentVsPlan(_ real: String, _ planned: String) -> String {
            String(format: ls("cashFlowPlan.cellDetailSpentVsPlan", comment: "Cash flow line detail, past month. %1$@ = amount spent, %2$@ = amount estimated in the plan"), real, planned)
        }
        static func cellDetailEarnedVsPlan(_ real: String, _ planned: String) -> String {
            String(format: ls("cashFlowPlan.cellDetailEarnedVsPlan", comment: "Cash flow line detail, past month. %1$@ = amount received, %2$@ = amount estimated in the plan"), real, planned)
        }
        static var cellDetailMore: String { ls("cashFlowPlan.cellDetailMore", comment: "") }
        static var cellDetailLess: String { ls("cashFlowPlan.cellDetailLess", comment: "") }
        static var cellDetailOverrideActive: String { ls("cashFlowPlan.cellDetailOverrideActive", comment: "") }
        static var cellDetailNote: String { ls("cashFlowPlan.cellDetailNote", comment: "") }
        static var cellDetailSaveAdjustment: String { ls("cashFlowPlan.cellDetailSaveAdjustment", comment: "") }
        static var overrideScopeTitle: String { ls("cashFlowPlan.overrideScopeTitle", comment: "") }
        static var overrideScopeMessage: String { ls("cashFlowPlan.overrideScopeMessage", comment: "") }
        static var overrideScopeThisMonth: String { ls("cashFlowPlan.overrideScopeThisMonth", comment: "") }
        static var overrideScopeThisAndFuture: String { ls("cashFlowPlan.overrideScopeThisAndFuture", comment: "") }
        static var cellDetailDailyProgress: String { ls("cashFlowPlan.cellDetailDailyProgress", comment: "") }

        // Config improvements (Inc 5)
        static var contextHistory: String { ls("cashFlowPlan.contextHistory", comment: "") }
        static func monthsWithActivity(_ count: Int) -> String {
            String(format: ls("cashFlowPlan.monthsWithActivity", comment: ""), count)
        }
        static var addOverride: String { ls("cashFlowPlan.addOverride", comment: "") }
        static var overrideMonth: String { ls("cashFlowPlan.overrideMonth", comment: "") }
        static var overrideAmount: String { ls("cashFlowPlan.overrideAmount", comment: "") }
        static var configLine: String { ls("cashFlowPlan.configLine", comment: "") }

        // Add Line redesign (Inc 6)
        static var addFromExpenses: String { ls("cashFlowPlan.addFromExpenses", comment: "") }
        static var addFromIncome: String { ls("cashFlowPlan.addFromIncome", comment: "") }
        static var addFromExpensesDesc: String { ls("cashFlowPlan.addFromExpensesDesc", comment: "") }
        static var addFromScheduled: String { ls("cashFlowPlan.addFromScheduled", comment: "") }
        static var addFromScheduledDesc: String { ls("cashFlowPlan.addFromScheduledDesc", comment: "") }
        static var addCustomLine: String { ls("cashFlowPlan.addCustomLine", comment: "") }
        static var addCustomLineDesc: String { ls("cashFlowPlan.addCustomLineDesc", comment: "") }
        static var monthlyAverage: String { ls("cashFlowPlan.monthlyAverage", comment: "") }
        static var frequency: String { ls("cashFlowPlan.frequency", comment: "") }
        static var noScheduledPayments: String { ls("cashFlowPlan.noScheduledPayments", comment: "") }
        static var noCategories: String { ls("cashFlowPlan.noCategories", comment: "") }

        // Charts redesign (Inc 7)
        static var chartProjection: String { ls("cashFlowPlan.chartProjection", comment: "") }
        static var chartDeviation: String { ls("cashFlowPlan.chartDeviation", comment: "") }
        static var chartDeviationSubtitle: String { ls("cashFlowPlan.chartDeviationSubtitle", comment: "") }
        static var chartSavings: String { ls("cashFlowPlan.chartSavings", comment: "") }
        static var chartProjectionSubtitle: String { ls("cashFlowPlan.chartProjectionSubtitle", comment: "") }
        static var chartDeviationOver: String { ls("cashFlowPlan.chartDeviationOver", comment: "") }
        static var chartDeviationUnder: String { ls("cashFlowPlan.chartDeviationUnder", comment: "") }
        static var chartDangerZone: String { ls("cashFlowPlan.chartDangerZone", comment: "") }
        static var chartRollingAvg: String { ls("cashFlowPlan.chartRollingAvg", comment: "") }
        static var chartNeedMoreData: String { ls("cashFlowPlan.chartNeedMoreData", comment: "") }
        static var analyzingProjection: String { ls("cashFlowPlan.analyzingProjection", comment: "") }
        static var enableAIObservations: String { ls("cashFlowPlan.enableAIObservations", comment: "") }
        static func commentNegative(_ month: String) -> String {
            String(format: ls("cashFlowPlan.commentNegative", comment: ""), month)
        }
        static func commentTight(_ margin: String) -> String {
            String(format: ls("cashFlowPlan.commentTight", comment: ""), margin)
        }
        static func commentHealthy(_ balance: String) -> String {
            String(format: ls("cashFlowPlan.commentHealthy", comment: ""), balance)
        }
        static func commentDefault(_ count: Int) -> String {
            String(format: ls("cashFlowPlan.commentDefault", comment: ""), count)
        }
        static var chartAllWithinPlan: String { ls("cashFlowPlan.chartAllWithinPlan", comment: "") }
        // La frase de «Gastos por revisar» dice que la cifra es un promedio y de cuántos meses (decisión 35 de la
        // revisión 2.3): «En Bares gastaste S/ 47 más» no casaba con los S/ 17.75 del mes.
        static func deviationAverageSingle(_ months: Int, _ name: String, _ amount: String) -> String {
            String(format: ls("cashFlowPlan.deviationAverageSingle", comment: "Cash flow charts: %1$d = months averaged, %2$@ = plan line, %3$@ = average monthly excess"), months, name, amount)
        }
        static func deviationAverageMultiple(_ months: Int, _ name: String, _ amount: String, _ total: String) -> String {
            String(format: ls("cashFlowPlan.deviationAverageMultiple", comment: "Cash flow charts: %1$d = months averaged, %2$@ = line with the largest excess, %3$@ = its average monthly excess, %4$@ = average monthly excess of all lines"), months, name, amount, total)
        }
        static func deviationThisMonthSingle(_ name: String, _ amount: String) -> String {
            String(format: ls("cashFlowPlan.deviationThisMonthSingle", comment: "Cash flow charts, only the current month: %1$@ = plan line, %2$@ = excess"), name, amount)
        }
        static func deviationThisMonthMultiple(_ name: String, _ amount: String, _ total: String) -> String {
            String(format: ls("cashFlowPlan.deviationThisMonthMultiple", comment: "Cash flow charts, only the current month: %1$@ = line with the largest excess, %2$@ = its excess, %3$@ = excess of all lines"), name, amount, total)
        }
        static var chartSavingsSubtitle: String { ls("cashFlowPlan.chartSavingsSubtitle", comment: "") }
        static var chartPlanned: String { ls("cashFlowPlan.chartPlanned", comment: "") }
        static func commentSavingsBelow(_ diff: String) -> String {
            String(format: ls("cashFlowPlan.commentSavingsBelow", comment: ""), diff)
        }
        static func commentSavingsAbove(_ diff: String, _ balance: String) -> String {
            String(format: ls("cashFlowPlan.commentSavingsAbove", comment: ""), diff, balance)
        }
        static func commentHealthyWithSavings(_ avg: String, _ balance: String) -> String {
            String(format: ls("cashFlowPlan.commentHealthyWithSavings", comment: ""), avg, balance)
        }
    }

    // MARK: - Groupings

    enum Groupings {
        static var daily: String { ls("grouping.day", comment: "") }
        static var weekly: String { ls("grouping.week", comment: "") }
        static var monthly: String { ls("grouping.month", comment: "") }
    }

    // MARK: - Tab

    enum Tab {
        static var panel: String { ls("tab.panel", comment: "") }
        static var statistics: String { ls("tab.statistics", comment: "") }
        static var planning: String { ls("tab.planning", comment: "") }
        static var more: String { ls("tab.more", comment: "") }
        static var search: String { ls("tab.search", comment: "") }
        static var records: String { ls("tab.records", comment: "") }
        static var reports: String { ls("tab.reports", comment: "") }
        static var groups: String { ls("tab.groups", comment: "") }
    }

    // MARK: - Period

    enum Period {
        static var thisWeek: String { ls("period.thisWeek", comment: "") }
        static var lastWeek: String { ls("period.lastWeek", comment: "") }
        static var nextWeek: String { ls("period.nextWeek", comment: "") }
        static var last7Days: String { ls("period.last7Days", comment: "") }
        static var last30Days: String {
            ls("period.last30Days", comment: "Last 30 days")
        }
        static var thisMonth: String {
            ls("period.thisMonth", comment: "This month")
        }
        static var lastMonth: String {
            ls("period.lastMonth", comment: "Last month")
        }
        static var nextMonth: String {
            ls("period.nextMonth", comment: "Next month")
        }
        static var thisYear: String { ls("period.thisYear", comment: "This year") }
        static var lastYear: String { ls("period.lastYear", comment: "Last year") }
        static var nextYear: String { ls("period.nextYear", comment: "Next year") }
        static var allTime: String { ls("period.allTime", comment: "All time") }
        static var custom: String { ls("period.custom", comment: "Custom period") }
        static var startDate: String {
            ls("period.startDate", comment: "Start date")
        }
        static var endDate: String { ls("period.endDate", comment: "End date") }
        static var selectRange: String {
            ls("period.selectRange", comment: "Select range")
        }
        static var selectedRange: String {
            ls("period.selectedRange", comment: "Selected range")
        }
    }

    // MARK: - Insights
    enum Insights {
        static var title: String { ls("insights.title", comment: "") }
        static var records: String { ls("insights.records", comment: "") }
        static var inThisPeriod: String { ls("insights.inThisPeriod", comment: "") }
        static var dailyAverage: String { ls("insights.dailyAverage", comment: "") }
        static var topCategory: String { ls("insights.topCategory", comment: "") }
        static var topSubcategory: String { ls("insights.topSubcategory", comment: "") }
        static var highestExpense: String { ls("insights.highestExpense", comment: "") }
        static var highestAvgWeekday: String { ls("insights.highestAvgWeekday", comment: "") }
        static var subscriptions: String { ls("insights.subscriptions", comment: "") }
        // Gastos hormiga (card ea78, 2.3)
        static var antExpensesTitle: String { ls("insights.antExpenses.title", comment: "") }
        static func antExpensesSummary(total: String, count: Int) -> String {
            String(format: ls("insights.antExpenses.summary", comment: ""), total, count)
        }
        static func antExpensesMonthly(_ amount: String) -> String {
            String(format: ls("insights.antExpenses.monthly", comment: ""), amount)
        }
        static func antExpensesRow(count: Int, total: String) -> String {
            String(format: ls("insights.antExpenses.row", comment: ""), count, total)
        }
        static func antExpensesRule(threshold: String, minCount: Int) -> String {
            String(format: ls("insights.antExpenses.rule", comment: ""), threshold, minCount)
        }
        // Gastos hormiga con IA, solo Pro (ticket insights-ant-expenses-ai-version-for-pro)
        static var antExpensesAITitle: String { ls("insights.antExpenses.ai.title", comment: "") }
        static func antExpensesAIAlsoWritten(_ names: String) -> String {
            String(format: ls("insights.antExpenses.ai.alsoWritten", comment: ""), names)
        }
        static func antExpensesAICombined(total: String, count: Int) -> String {
            String(format: ls("insights.antExpenses.ai.combined", comment: ""), total, count)
        }
        static var antExpensesAICta: String { ls("insights.antExpenses.ai.cta", comment: "") }
        static var quickStats: String { ls("insights.quickStats", comment: "") }
        static var comparison: String { ls("insights.comparison", comment: "") }
        static var weekdayAverage: String { ls("insights.weekdayAverage", comment: "") }
        static var needDistribution: String { ls("insights.needDistribution", comment: "") }
        static var commitments: String { ls("insights.commitments", comment: "") }
        static var commitmentsNote: String { ls("insights.commitmentsNote", comment: "") }
        static var pendingPayments: String { ls("insights.pendingPayments", comment: "") }
        static var activeSubscriptions: String { ls("insights.activeSubscriptions", comment: "") }
        static var budgetsAtRisk: String { ls("insights.budgetsAtRisk", comment: "") }
        static var yearOverYear: String { ls("insights.yearOverYear", comment: "") }
        static func yearComparison(previous: String, current: String) -> String {
            String(format: ls("insights.yearComparison", comment: ""), previous, current)
        }
        static var intelligentInsights: String { ls("insights.intelligentInsights", comment: "") }
        static var funFact: String { ls("insights.funFact", comment: "") }
        static var emptyTitle: String { ls("insights.emptyTitle", comment: "") }
        static var emptyBody: String { ls("insights.emptyBody", comment: "") }
        static var fewTransactions: String { ls("insights.fewTransactions", comment: "") }
        static var monthly: String { ls("insights.monthly", comment: "") }
        static var perDay: String { ls("insights.perDay", comment: "") }
        static var ofTotal: String { ls("insights.ofTotal", comment: "") }
        static var analyzingData: String { ls("insights.analyzingData", comment: "") }
        // Tarjeta de error del análisis de IA (Resumen, Distribución y Tendencias): `AIInsightCardComponents.message(for:)`.
        static var aiErrorOffline: String { ls("insights.aiError.offline", comment: "") }
        static var aiErrorDailyLimit: String { ls("insights.aiError.dailyLimit", comment: "") }
        static var aiErrorTooManyRequests: String { ls("insights.aiError.tooManyRequests", comment: "") }
        static var aiErrorProRequired: String { ls("insights.aiError.proRequired", comment: "") }
        static var activateAITitle: String { ls("insights.activateAITitle", comment: "") }
        static var activateAIBody: String { ls("insights.activateAIBody", comment: "") }
        static var activate: String { ls("insights.activate", comment: "") }
        static var goToSettings: String { ls("insights.goToSettings", comment: "") }
        static var notInterested: String { ls("insights.notInterested", comment: "") }
        static var offlineCached: String { ls("insights.offlineCached", comment: "") }
        static var offlineNoCache: String { ls("insights.offlineNoCache", comment: "") }
        static var aiSectionTitle: String { ls("insights.aiSectionTitle", comment: "") }
        static var aiToggle: String { ls("insights.aiToggle", comment: "") }
        static var metricsSection: String { ls("insights.metricsSection", comment: "") }
        static var chartsSection: String { ls("insights.chartsSection", comment: "") }
        static var analysisSection: String { ls("insights.analysisSection", comment: "") }
        static var restoreDefaults: String { ls("insights.restoreDefaults", comment: "") }
        // Rule-based insight templates (with tone variants)
        static func ruleTopCategory(_ name: String, _ pct: Int, tone: InsightTone = .normal) -> String {
            let key = "insights.ruleTopCategory.\(tone.rawValue)"
            return String(format: ls(key, comment: ""), name, pct)
        }
        static func ruleExpenseUp(_ formatted: String, tone: InsightTone = .normal) -> String {
            let key = "insights.ruleExpenseUp.\(tone.rawValue)"
            return String(format: ls(key, comment: ""), formatted)
        }
        static func ruleExpenseDown(_ formatted: String, tone: InsightTone = .normal) -> String {
            let key = "insights.ruleExpenseDown.\(tone.rawValue)"
            return String(format: ls(key, comment: ""), formatted)
        }
        static func ruleBudgetRisk(_ name: String, _ pct: Int, tone: InsightTone = .normal) -> String {
            let key = "insights.ruleBudgetRisk.\(tone.rawValue)"
            return String(format: ls(key, comment: ""), name, pct)
        }
        static func ruleOptionalHigh(_ pct: Int, tone: InsightTone = .normal) -> String {
            let key = "insights.ruleOptionalHigh.\(tone.rawValue)"
            return String(format: ls(key, comment: ""), pct)
        }

        // Tips (no tone variant)
        static func tipTopCategory(_ name: String) -> String {
            String(format: ls("insights.tipTopCategory", comment: ""), name)
        }
        static var tipExpenseUp: String { ls("insights.tipExpenseUp", comment: "") }
        static func tipBudgetRisk(_ name: String) -> String {
            String(format: ls("insights.tipBudgetRisk", comment: ""), name)
        }
        static var tipOptionalHigh: String { ls("insights.tipOptionalHigh", comment: "") }

        // Universal rules (sin tonos, válidas para todos los períodos)
        static func ruleDailyAverage(_ amount: String) -> String {
            String(format: ls("insights.ruleDailyAverage %@", comment: "Universal daily average snapshot"), amount)
        }
        static func ruleSavingsPositive(_ pct: Int) -> String {
            String(format: ls("insights.ruleSavingsPositive %d", comment: "Savings ratio positive — income exceeds expenses by N%%"), pct)
        }
        static var ruleSavingsNegative: String {
            ls("insights.ruleSavingsNegative", comment: "Savings ratio negative — expenses exceed income in period")
        }

        // Group insight rules
        static func ruleSharedRatio(_ pct: Int, tone: InsightTone = .normal) -> String {
            String(format: ls("insights.ruleSharedRatio.\(tone.rawValue)", comment: ""), pct)
        }
        static func ruleMostExpensiveGroup(_ name: String, _ pct: Int, tone: InsightTone = .normal) -> String {
            String(format: ls("insights.ruleMostExpensiveGroup.\(tone.rawValue)", comment: ""), name, pct)
        }
        static func ruleSharedFrequency(_ count: Int, tone: InsightTone = .normal) -> String {
            String(format: ls("insights.ruleSharedFrequency.\(tone.rawValue)", comment: ""), count)
        }
        static func ruleDominantSharedCategory(_ name: String, _ pct: Int, tone: InsightTone = .normal) -> String {
            String(format: ls("insights.ruleDominantSharedCategory.\(tone.rawValue)", comment: ""), name, pct)
        }
        static func ruleSharedMoM(_ variation: String, tone: InsightTone = .normal) -> String {
            String(format: ls("insights.ruleSharedMoM.\(tone.rawValue)", comment: ""), variation)
        }

        // Tone/Focus display names
        static func toneName(_ tone: InsightTone) -> String {
            ls("insights.tone.\(tone.rawValue)", comment: "")
        }
        static func tonePreview(_ tone: InsightTone) -> String {
            ls("insights.tone.\(tone.rawValue).preview", comment: "")
        }
        static func focusName(_ focus: InsightFocus) -> String {
            ls("insights.focus.\(focus.rawValue)", comment: "")
        }
        static func focusDescription(_ focus: InsightFocus) -> String {
            ls("insights.focus.\(focus.rawValue).desc", comment: "")
        }

        // Settings labels
        static var toneLabel: String { ls("insights.toneLabel", comment: "") }
        static var focusLabel: String { ls("insights.focusLabel", comment: "") }

        // AI teaser
        static var aiTeaserPlaceholder1: String { ls("insights.aiTeaserPlaceholder1", comment: "") }
        static var aiTeaserPlaceholder2: String { ls("insights.aiTeaserPlaceholder2", comment: "") }

        // AI on-demand
        static var generateAI: String { ls("insights.generateAI", comment: "") }
        static var generateAIHint: String { ls("insights.generateAIHint", comment: "") }
    }

    // MARK: - Statistics
    enum Statistics {
        static var title: String { ls("statistics.title", comment: "") }
        static var trends: String { ls("statistics.trends", comment: "") }
        static var categories: String { ls("statistics.categories", comment: "") }
        static var records: String { ls("statistics.records", comment: "") }
        static var noRecordsFiltered: String {
            ls("statistics.noRecordsFiltered", comment: "")
        }
        static var noRecordsDescription: String {
            ls("statistics.noRecordsDescription", comment: "")
        }
        static var periodComparison: String {
            ls("statistics.periodComparison", comment: "")
        }
        static var vsPreviousPeriod: String {
            ls("statistics.vsPreviousPeriod", comment: "")
        }
        static var vsPreviousYear: String {
            ls("statistics.vsPreviousYear", comment: "")
        }
        static var currentPeriod: String {
            ls("statistics.currentPeriod", comment: "")
        }
        static var previousPeriod: String {
            ls("statistics.previousPeriod", comment: "")
        }
        static var latestRecords: String {
            ls("statistics.latestRecords", comment: "")
        }
        static var noCategoryData: String {
            ls("statistics.noCategoryData", comment: "")
        }
        static var noSubcategoryData: String {
            ls("statistics.noSubcategoryData", comment: "")
        }
        static var noExpensesInPeriod: String {
            ls("statistics.noExpensesInPeriod", comment: "")
        }
        static var topCategories: String {
            ls("statistics.topCategories", comment: "")
        }
        static var topSubcategories: String {
            ls("statistics.topSubcategories", comment: "")
        }
        static var topMerchants: String { ls("statistics.topMerchants", comment: "Distribution list title: by merchant") }
        static var topAccounts: String { ls("statistics.topAccounts", comment: "Distribution list title: by account") }
        static var noDataToShow: String {
            ls("statistics.noDataToShow", comment: "")
        }
        static var noRecords: String {
            ls("statistics.noRecords", comment: "")
        }
        static var ofExpense: String {
            ls("statistics.ofExpense", comment: "")
        }
        /// Detalle de una categoría en Distribución (decisión 25 de la revisión 2.3): lleva a sus registros.
        static var categoryDetailSeeInRecords: String {
            ls("statistics.categoryDetail.seeInRecords", comment: "Category detail in Statistics: link that opens Records showing only this category")
        }
        static var spendingAnalysis: String {
            ls("statistics.spendingAnalysis", comment: "")
        }
        static var incomeAnalysis: String {
            ls("statistics.incomeAnalysis", comment: "")
        }

        enum Sankey {
            static var title: String { ls("statistics.sankey.title", comment: "") }
            static var expenses: String { ls("statistics.sankey.expenses", comment: "") }
            static var others: String { ls("statistics.sankey.others", comment: "") }
            static var planned: String { ls("statistics.sankey.planned", comment: "") }
            static var plannedRecurring: String { ls("statistics.sankey.plannedRecurring", comment: "") }
            static var plannedSubscription: String { ls("statistics.sankey.plannedSubscription", comment: "") }
            static var otherFunds: String { ls("statistics.sankey.otherFunds", comment: "") }
            static var plannedHint: String { ls("statistics.sankey.plannedHint", comment: "") }
            static var toggleAmount: String { ls("statistics.sankey.toggleAmount", comment: "") }
            static var togglePercentage: String { ls("statistics.sankey.togglePercentage", comment: "") }
        }
    }

    // MARK: - Report

    enum Report {
        static var title: String { ls("report.title", comment: "") }

        enum Tab {
            static var comparative: String { ls("report.tab.comparative", comment: "") }
            static var cashFlow: String { ls("report.tab.cashFlow", comment: "") }
        }

        static var income: String { ls("report.income", comment: "") }
        static var expense: String { ls("report.expense", comment: "") }
        static var netFlow: String { ls("report.netFlow", comment: "") }
        static var noData: String { ls("report.noData", comment: "") }
        static var noDataDescription: String { ls("report.noDataDescription", comment: "") }
        /// El vacío de Flujo de caja: el flujo de caja no tiene período, así que no dice «en este período».
        static var cashFlowNoDataDescription: String { ls("report.cashFlowNoDataDescription", comment: "Cash flow empty state: no records yet") }
        static var uncategorized: String { ls("report.uncategorized", comment: "") }
        static var noSubcategory: String { ls("report.noSubcategory", comment: "") }
        static var noTag: String { ls("report.noTag", comment: "") }
        static var noAccount: String { ls("report.noAccount", comment: "") }

        enum Grouping {
            static var type: String { ls("report.grouping.type", comment: "") }
            static var category: String { ls("report.grouping.category", comment: "") }
            static var subcategory: String { ls("report.grouping.subcategory", comment: "") }
            static var tag: String { ls("report.grouping.tag", comment: "") }
            static var account: String { ls("report.grouping.account", comment: "") }
            static var currency: String { ls("report.grouping.currency", comment: "") }
            static var nature: String { ls("report.grouping.nature", comment: "") }
            static var drillDown: String { ls("report.grouping.drillDown", comment: "") }
            static var hint: String { ls("report.grouping.hint", comment: "") }
            static var active: String { ls("report.grouping.active", comment: "") }
            static var available: String { ls("report.grouping.available", comment: "") }
        }
    }

    // MARK: - Nature
    enum Need {
        static var title: String {
            ls("need.expensesByNeed", comment: "Expenses by need")
        }
        static var label: String {
            ls("need.title", comment: "Need label")
        }
        static var essential: String { ls("need.essential", comment: "") }
        static var essentialDesc: String {
            ls("need.essential.desc", comment: "")
        }
        static var priority: String { ls("need.priority", comment: "") }
        static var priorityDesc: String {
            ls("need.priority.desc", comment: "")
        }
        static var optional: String { ls("need.optional", comment: "") }
        static var optionalDesc: String {
            ls("need.optional.desc", comment: "")
        }
        static var unclassified: String {
            ls("need.unclassified", comment: "")
        }
        static var unclassifiedDesc: String {
            ls("need.unclassified.desc", comment: "")
        }
        static var incomeNotApplicable: String {
            ls(
                "need.incomeNotApplicable",
                comment: "Message shown when income filter is active - need classification doesn't apply"
            )
        }
    }

    // MARK: - Records

    enum Records {
        static var title: String { ls("records.title", comment: "") }
        static var latest: String { ls("records.latest", comment: "") }
        static var noRecords: String { ls("records.noRecords", comment: "") }
        static var noRecordsThisDay: String { ls("records.noRecordsThisDay", comment: "Calendario: día seleccionado sin registros") }
        static var detailPlaceholder: String { ls("records.detailPlaceholder", comment: "iPad/ventana ancha: columna de detalle vacía en Registros") }
        /// «Por cobrar»: la pata de una venta de grupo que aún no te pagan (Grupos B · card 8).
        static var receivable: String { ls("records.receivable", comment: "Fila de Registros: lo que te deben por una venta en un grupo") }
        /// «Cobrado»: la parte de una venta de grupo que ya te pagaron (Grupos B · card 10).
        static var collected: String { ls("records.collected", comment: "Fila de Registros: lo cobrado de una venta en un grupo") }
        static var viewModeListA11y: String { ls("records.viewModeListA11y", comment: "A11y: botón vista lista") }
        static var viewModeCalendarA11y: String { ls("records.viewModeCalendarA11y", comment: "A11y: botón vista calendario") }
        /// C2 (decisión 19 de 2.3): pista de VoiceOver de la cabecera de la semana plegada («13–19 oct 2026 ▾»).
        static var calendarShowMonthHint: String { ls("records.calendarShowMonthHint", comment: "A11y: pista de la cabecera de la semana plegada del calendario; al tocarla se ve el mes entero") }
        static func deleteConfirmTitle(_ count: Int) -> String {
            String(format: ls("records.deleteConfirmTitle", comment: ""), locale: AppLocale.current, count)
        }
        /// Barra del modo selección: «1 seleccionado», «3 seleccionados». Plural en el `.stringsdict`.
        static func selectedCount(_ count: Int) -> String {
            String(format: ls("records.selectedCount", comment: "Modo selección: cuántos registros hay elegidos"), locale: AppLocale.current, count)
        }
        /// Borrado en lote: los elegidos que vienen de un grupo se quedan. Plural en el `.stringsdict`.
        static func groupRecordsKept(_ count: Int) -> String {
            String(format: ls("records.groupRecordsKept", comment: "Borrado en lote: cuántos de los elegidos vienen de un grupo y no se borran"), locale: AppLocale.current, count)
        }
        static var groupRecordsOnlyTitle: String { ls("records.groupRecordsOnlyTitle", comment: "Borrado en lote: todo lo elegido viene de un grupo") }
        static var groupRecordsDeleteFromGroup: String { ls("records.groupRecordsDeleteFromGroup", comment: "Borrado en lote: por qué lo de un grupo se borra desde el grupo") }

        enum Duplicates {
            static var menuTitle: String { ls("records.duplicates.menuTitle", comment: "") }
            static var matchBy: String { ls("records.duplicates.matchBy", comment: "") }
            static var deactivate: String { ls("records.duplicates.deactivate", comment: "") }
            static var emptyTitle: String { ls("records.duplicates.emptyTitle", comment: "") }
            static var emptyMessage: String { ls("records.duplicates.emptyMessage", comment: "") }
            static var bannerTitle: String { ls("records.duplicates.bannerTitle", comment: "") }
        }
    }

    // MARK: - Filters

    enum Filters {
        static var title: String { ls("filters.title", comment: "") }
        static var all: String { ls("filters.all", comment: "") }
        /// «Todas» para cuentas, categorías, etiquetas y monedas (UX 2.2 · L3-5): en español salía «Categorías (Todos)».
        static var allFeminine: String { ls("filters.allFeminine", comment: "Filter status when nothing narrows a feminine noun list (accounts, categories, tags, currencies)") }
        static var allAccounts: String { ls("filters.allAccounts", comment: "") }
        static var allCategories: String { ls("filters.allCategories", comment: "") }
        static var clearFilters: String { ls("filters.clearFilters", comment: "") }
        static var selectCategories: String {
            ls("filters.selectCategories", comment: "")
        }
        static var selectAll: String {
            ls("filters.selectAll", comment: "")
        }
        static var deselectAll: String {
            ls("filters.deselectAll", comment: "")
        }
        static var noSubcategories: String {
            ls("filters.noSubcategories", comment: "")
        }
        static var noneSelected: String {
            ls("filters.noneSelected", comment: "")
        }
        static var allSubcategories: String {
            ls("filters.allSubcategories", comment: "")
        }
        static var filterOptions: String {
            ls("filters.filterOptions", comment: "")
        }
        static var noteContains: String {
            ls("filters.noteContains", comment: "")
        }
        static var selectAccounts: String {
            ls("filters.selectAccounts", comment: "")
        }
        static var selectTags: String {
            ls("filters.selectTags", comment: "")
        }
        static var selectCurrencies: String {
            ls("filters.selectCurrencies", comment: "")
        }
        static var allTags: String {
            ls("filters.allTags", comment: "")
        }
        static var noTags: String {
            ls("filters.noTags", comment: "")
        }
        static var allCurrencies: String {
            ls("filters.allCurrencies", comment: "")
        }
        static var allNeeds: String {
            ls("filters.allNeeds", comment: "")
        }
        static func selectedCount(_ count: Int) -> String {
            String(format: ls("filters.selectedCount", comment: ""), count)
        }
        static func subcategoriesSelectedCount(_ count: Int) -> String {
            String(format: ls("filters.subcategoriesSelectedCount", comment: ""), count)
        }
        static var categories: String { ls("filters.categories", comment: "") }
        static var type: String { ls("filters.type", comment: "") }
        static var need: String { ls("filters.need", comment: "") }
        static var currency: String { ls("filters.currency", comment: "") }
        static var includeMode: String { ls("filters.includeMode", comment: "") }
        static var excludeMode: String { ls("filters.excludeMode", comment: "") }
        static var includeModeExplanation: String { ls("filters.includeModeExplanation", comment: "Filters sheet: what the include mode does") }
        static var excludeModeExplanation: String { ls("filters.excludeModeExplanation", comment: "Filters sheet: what the exclude mode does") }
        static var nothingExcluded: String { ls("filters.nothingExcluded", comment: "") }
        static func datePrefix(_ date: String) -> String { String(format: ls("filters.datePrefix %@", comment: ""), date) }
    }

    // MARK: - Actions

    enum Action {
        static var apply: String { ls("action.apply", comment: "") }
        static var cancel: String { ls("action.cancel", comment: "") }
        static var done: String { ls("action.done", comment: "") }
        static var save: String { ls("action.save", comment: "") }
        static var delete: String { ls("action.delete", comment: "") }
        static var edit: String { ls("action.edit", comment: "") }
        static var add: String { ls("action.add", comment: "") }
        static var viewAll: String { ls("action.viewAll", comment: "") }
        static var viewLess: String { ls("action.viewLess", comment: "") }
        static var multipleEdit: String { ls("action.multipleEdit", comment: "") }
        static var back: String { ls("action.back", comment: "") }
        static var next: String { ls("action.next", comment: "") }
        static var duplicate: String { ls("action.duplicate", comment: "") }
        static var favorite: String { ls("action.favorite", comment: "") }
        static var recurring: String { ls("action.recurring", comment: "") }
        static var saveAsFavorite: String { ls("action.saveAsFavorite", comment: "") }
        static var saveAsRecurring: String { ls("action.saveAsRecurring", comment: "") }
        static var savedAsFavorite: String { ls("action.savedAsFavorite", comment: "") }
        static var savedAsRecurring: String { ls("action.savedAsRecurring", comment: "") }
        static var select: String { ls("action.select", comment: "") }
        static var retry: String { ls("action.retry", comment: "") }
        static var later: String { ls("action.later", comment: "") }
        /// «Ahora no»: la salida que no destruye de un aviso que ofrece perder algo (2026-09-15, el cierre de sesión sin
        /// App Attest). Genérica a propósito, para que otro aviso no tenga que tomar prestada la del cambio de Apple ID.
        static var notNow: String { ls("action.notNow", comment: "") }
        static var close: String { ls("action.close", comment: "") }
        static var reorder: String { ls("action.reorder", comment: "") }
        static var clearAll: String { ls("action.clearAll", comment: "") }
        static var calculate: String { ls("action.calculate", comment: "") }
        // Naming `continueAction` para evitar choque con keyword `continue` de Swift.
        static var continueAction: String { ls("action.continue", comment: "") }
    }

    // MARK: - Split Calculator

    enum Split {
        static var title: String { ls("split.title", comment: "") }
        static var totalAmount: String { ls("split.totalAmount", comment: "") }
        static var yourPortion: String { ls("split.yourPortion", comment: "") }
        static var useAmount: String { ls("split.useAmount", comment: "") }
        static var typePercentage: String { ls("split.typePercentage", comment: "") }
        static var typeEqual: String { ls("split.typeEqual", comment: "") }
        static var typeExact: String { ls("split.typeExact", comment: "") }
        static var typeShares: String { ls("split.typeShares", comment: "") }
        // Short labels for the segmented selector (full names stay in the chip below the amount).
        static var typePercentageShort: String { ls("split.typePercentageShort", comment: "") }
        static var typeEqualShort: String { ls("split.typeEqualShort", comment: "") }
        static var typeExactShort: String { ls("split.typeExactShort", comment: "") }
        static var typeSharesShort: String { ls("split.typeSharesShort", comment: "") }
        // Inline labels for the "Dividido [modo]" chip below the amount (GroupExpenseFormView).
        static var inlineEqual: String { ls("split.inlineEqual", comment: "") }
        static var inlinePercentage: String { ls("split.inlinePercentage", comment: "") }
        static var inlineExact: String { ls("split.inlineExact", comment: "") }
        static var inlineShares: String { ls("split.inlineShares", comment: "") }
        static var percentage: String { ls("split.percentage", comment: "") }
        static var people: String { ls("split.people", comment: "") }
        static var yourPart: String { ls("split.yourPart", comment: "") }
        static var yourShares: String { ls("split.yourShares", comment: "") }
        static var totalShares: String { ls("split.totalShares", comment: "") }
        static var tipPercentage: String { ls("split.tipPercentage", comment: "") }
        static var tipEqual: String { ls("split.tipEqual", comment: "") }
        static var tipExact: String { ls("split.tipExact", comment: "") }
        static var tipShares: String { ls("split.tipShares", comment: "") }
        // Description templates for chip display
        static func descPercentage(_ pct: String, _ total: String) -> String { String(format: ls("split.descPercentage %@ %@", comment: ""), pct, total) }
        static func descEqual(_ people: Int) -> String { String(format: ls("split.descEqual %d", comment: ""), people) }
        static func descShares(_ my: Int, _ total: Int) -> String { String(format: ls("split.descShares %d %d", comment: ""), my, total) }
        static func descExact(_ amount: String) -> String { String(format: ls("split.descExact %@", comment: ""), amount) }
        // Shares inline labels
        static var sharesYouPay: String { ls("split.sharesYouPay", comment: "") }
        static var sharesOf: String { ls("split.sharesOf", comment: "") }
        static var sharesParts: String { ls("split.sharesParts", comment: "") }
        /// «1 parte» / «2 partes»: la etiqueta que va detrás de un número de partes.
        static func sharesUnit(_ count: Int) -> String {
            count == 1 ? sharesPart : sharesParts
        }
        static var sharesPart: String { ls("split.sharesPart", comment: "") }
        // Chip detail labels (renderiza "Tu: X · Resto: Y" debajo del monto en GroupExpenseFormView)
        static var totalLabel: String { ls("split.totalLabel", comment: "") }
        static var youLabel: String { ls("split.you", comment: "") }
        static var restLabel: String { ls("split.rest", comment: "") }
        /// "Pagaste todo" — chip cuando current user paga pero NO participa en la división.
        static var youPaidAll: String { ls("split.youPaidAll", comment: "") }
        /// "(50%)" — suffix percentual del chip-detalle. `pct` ya viene como string trimmed (ej. "50" o "33.3").
        static func percentSuffix(_ pct: String) -> String {
            String(format: ls("split.percentSuffix %@", comment: ""), pct)
        }
        /// "(1/3 partes)" — suffix de proporciones del chip-detalle.
        static func sharesSuffix(_ n: Int, _ total: Int) -> String {
            String(format: ls("split.sharesSuffix %d %d", comment: ""), n, total)
        }
    }

    // MARK: - Groups

    enum Groups {
        static var detailPlaceholder: String { ls("groups.detailPlaceholder", comment: "iPad/ventana ancha: columna de detalle vacía en Grupos") }

        /// Grupos B · tarjeta «Tu parte» y hoja de una línea (`GroupSplitLinesCard`, `GroupSplitLineSheet`).
        enum SplitLines {
            static func title(_ share: String) -> String { String(format: ls("groups.splitLines.title %@"), share) }
            static var addLine: String { ls("groups.splitLines.addLine") }
            static var balanced: String { ls("groups.splitLines.balanced") }
            static func missing(_ amount: String) -> String { String(format: ls("groups.splitLines.missing %@"), amount) }
            static func over(_ amount: String) -> String { String(format: ls("groups.splitLines.over %@"), amount) }
            static var kindTransfer: String { ls("groups.splitLines.kindTransfer") }
            static func transferTo(_ account: String) -> String { String(format: ls("groups.splitLines.transferTo %@"), account) }
            static var transferSubtitle: String { ls("groups.splitLines.transferSubtitle") }
            static var chooseCategory: String { ls("groups.splitLines.chooseCategory") }
            static var chooseAccount: String { ls("groups.splitLines.chooseAccount") }
            static var destinationUnavailable: String { ls("groups.splitLines.destinationUnavailable") }
            static var sheetTitle: String { ls("groups.splitLines.sheetTitle") }
            static func from(_ account: String) -> String { String(format: ls("groups.splitLines.from %@"), account) }
            static func transferExplanation(_ account: String) -> String {
                String(format: ls("groups.splitLines.transferExplanation %@"), account)
            }
            static var transferExplanationNoAccount: String { ls("groups.splitLines.transferExplanationNoAccount") }
            static var saveLine: String { ls("groups.splitLines.saveLine") }
            static var deleteLine: String { ls("groups.splitLines.deleteLine") }
            static var kindPicker: String { ls("groups.splitLines.kindPicker") }
            /// Card 5: la pastilla de la hoja de la Bandeja que abre la tarjeta «Tu parte».
            static var splitAction: String { ls("groups.splitLines.splitAction") }
            /// Card 6: el enlace de la pantalla de éxito y del detalle del registro.
            static var splitYourShare: String { ls("groups.splitLines.splitYourShare") }
            /// Card 6: título de la hoja «Tu parte».
            static var yourShareTitle: String { ls("groups.splitLines.yourShareTitle") }
            /// Línea resumen bajo la tarjeta: «Debes S/ 510.00 a Pía».
            static func summaryOwe(_ amount: String, _ name: String) -> String {
                String(format: ls("groups.splitLines.summaryOwe %@ %@"), amount, name)
            }
            /// Línea resumen bajo la tarjeta: «Sip sube S/ 500.00».
            static func summaryRaises(_ account: String, _ amount: String) -> String {
                String(format: ls("groups.splitLines.summaryRaises %@ %@"), account, amount)
            }
        }
        /// **«Empezar de cero» no borró: quedan cambios de grupos sin subir** (ticket
        /// `fresh-start-wipe-kills-unsent-group-writes-silently`). Lo enseñan las tres pantallas del gesto —la puerta
        /// privada del Welcome, el aviso del espejo tardío y el alert del shell—, seguido del motivo de la subida
        /// (`SignOutBlockedCopy.freshStartGroupsPendingMessage`). Espacio propio y no `Welcome.FreshStart`: aquel copy
        /// describe el borrado de datos del DISPOSITIVO, y la puerta tiene prohibido reusarlo.
        enum FreshStartPending {
            static var title: String { ls("groups.freshStartPending.title", comment: "") }
            static func lead(_ count: Int) -> String {
                String(format: ls("groups.freshStartPending.lead", comment: ""), count)
            }
            /// Sin cifra: el recuento falló (`CloudSignOutFlowLogic.shownLossCount` devolvió `nil`).
            static var leadUnknown: String { ls("groups.freshStartPending.leadUnknown", comment: "") }

            // MARK: «Empezar de cero y perderlos» (ticket `fresh-start-has-no-way-out-when-group-writes-can-never-upload`)
            //
            // Van detrás de `lead`, en vez del texto del cierre de sesión, con los tres motivos que esperar no arregla
            // (`CloudSignOutFlowLogic.freshStartOffersGroupsLossExit`). Dicen por qué no suben y ofrecen perderlos.
            /// La sesión que los apuntó ya no está. **No pide «vuelve a iniciar sesión»**: en un iPhone heredado esa cuenta
            /// no es de quien empieza de cero.
            static var lossSessionExpired: String { ls("groups.freshStartPending.lossSessionExpired", comment: "") }
            /// La cuenta que los apuntó ya no puede subirlos (`.permanent`).
            static var lossPermanent: String { ls("groups.freshStartPending.lossPermanent", comment: "") }
            /// La sesión abierta es de OTRA cuenta que la que los apuntó (`.groupsChangesFromAnotherAccount`, ticket
            /// `groups-outbox-rows-without-a-live-session-have-no-exit`). Sin número de cuentas desde el 2026-10-05: pueden
            /// ser de varias, y decía «esa cuenta».
            static var lossOtherAccount: String { ls("groups.freshStartPending.lossOtherAccount", comment: "") }
            /// Lo mismo cuando la cifra cuenta además cambios que el drain no capturó (2026-10-05, ticket
            /// `stuck-groups-drain-hides-held-rows-of-another-account`): pueden ser tuyos, así que nombra las dos causas.
            static var lossOtherAccountAndCaptureUnfinished: String {
                ls("groups.freshStartPending.lossOtherAccountAndCaptureUnfinished", comment: "")
            }
            /// Más de un día sin App Attest (`.attestUnavailable`), con las palabras de `Groups.Errors.attestUnavailable`.
            static var lossAttest: String { ls("groups.freshStartPending.lossAttest", comment: "") }
            /// El botón destructivo del aviso, que lleva al «¿seguro?».
            static var lossAction: String { ls("groups.freshStartPending.lossAction", comment: "") }
            /// La segunda confirmación.
            static var lossConfirmTitle: String { ls("groups.freshStartPending.lossConfirmTitle", comment: "") }
            static func lossConfirmBody(_ count: Int) -> String {
                String(format: ls("groups.freshStartPending.lossConfirmBody", comment: ""), count)
            }
            /// Sin cifra honesta: el recuento falló.
            static var lossConfirmBodyUnknown: String { ls("groups.freshStartPending.lossConfirmBodyUnknown", comment: "") }
            /// El botón que borra perdiéndolos. Es el único de todo el gesto que acepta la pérdida.
            static var lossConfirmAction: String { ls("groups.freshStartPending.lossConfirmAction", comment: "") }

            // MARK: Cambios tuyos y de otra cuenta (ticket
            // `fresh-start-copy-for-another-accounts-group-changes-borrows-the-own-reason`, decisión A de Jürgen, 2026-10-05)
            //
            // Con cambios de otra cuenta en la cifra, el aviso no dice «tus grupos», y si además hay tuyos parte la cifra y da
            // a cada parte su motivo (`SignOutBlockedCopy.freshStartGroupsPendingMessage`). Plurales con «Etiqueta: %d.»,
            // el patrón de `lossConfirmBody`: las variantes no tienen stringsdict.
            static var titleNeutral: String { ls("groups.freshStartPending.titleNeutral", comment: "") }
            static func leadNeutral(_ count: Int) -> String {
                String(format: ls("groups.freshStartPending.leadNeutral", comment: ""), count)
            }
            static var leadNeutralUnknown: String { ls("groups.freshStartPending.leadNeutralUnknown", comment: "") }
            /// La cifra partida: los tuyos y los apuntados con otra cuenta.
            static func leadSplit(own: Int, anotherAccount: Int) -> String {
                String(format: ls("groups.freshStartPending.leadSplit", comment: ""), own, anotherAccount)
            }
            /// El motivo de los tuyos con `.permanent`: `lossPermanent` habla de «los» (todos).
            static var splitOwnPermanent: String { ls("groups.freshStartPending.splitOwnPermanent", comment: "") }
            /// El motivo de los tuyos con `.sessionExpired`, sin pedir que vuelva a entrar (como `lossSessionExpired`).
            static var splitOwnSessionExpired: String {
                ls("groups.freshStartPending.splitOwnSessionExpired", comment: "")
            }
            /// El motivo de los de otra cuenta: solo suben con la cuenta que apuntó cada uno, y esperar no los sube.
            static var splitAnotherAccount: String { ls("groups.freshStartPending.splitAnotherAccount", comment: "") }
            /// La cola con la salida en pantalla: el botón pierde los dos.
            static var splitLossTail: String { ls("groups.freshStartPending.splitLossTail", comment: "") }
            /// La cola sin la salida: cuando suban los tuyos, el intento siguiente ofrece perder solo los de otra cuenta
            /// (`CloudSignOutFlowLogic.heldRowsVerdict` y `freshStartResidualReason` dan entonces «otra cuenta»).
            static var splitAfterOwnUpload: String { ls("groups.freshStartPending.splitAfterOwnUpload", comment: "") }
            static func lossConfirmBodySplit(own: Int, anotherAccount: Int) -> String {
                String(format: ls("groups.freshStartPending.lossConfirmBodySplit", comment: ""), own, anotherAccount)
            }
            static func lossConfirmBodyNeutral(_ count: Int) -> String {
                String(format: ls("groups.freshStartPending.lossConfirmBodyNeutral", comment: ""), count)
            }
            static var lossConfirmBodyNeutralUnknown: String {
                ls("groups.freshStartPending.lossConfirmBodyNeutralUnknown", comment: "")
            }
        }

        static var title: String { ls("groups.title", comment: "") }
        static var newGroup: String { ls("groups.new", comment: "") }
        static var editGroup: String { ls("groups.edit", comment: "") }
        /// Título del sheet selector de grupo (al crear un gasto desde el FAB del tab).
        static var selectGroup: String { ls("groups.selectGroup", comment: "") }
        /// Etiqueta singular "Grupo" — chip de contexto de grupo en el form de gasto.
        static var groupLabel: String { ls("groups.groupLabel", comment: "") }

        /// **Aviso FIJO de la pestaña Grupos** (2026-09-15, ticket `groups-tab-does-not-say-this-phone-cannot-sync-groups`,
        /// decisión de Jürgen): el cuerpo que acompaña a `Groups.Errors.attestUnavailableTitle` cuando el veredicto de
        /// App Attest es terminal. **Reusa ese título a propósito** — es el mismo hecho que ya cuentan los gestos que
        /// pueden perder algo, y decirlo con otras palabras dejaría dos vocabularios para una sola avería.
        ///
        /// Se diferencia de `Groups.Errors.attestUnavailable`, que dice el hecho y para ahí, en que **este ofrece qué
        /// hacer**: usar otro teléfono. Ver `GroupsAttestTabNoticeLogic`.
        static var attestTerminalBanner: String { ls("groups.attestTerminalBanner", comment: "") }

        enum Empty {
            static var title: String { ls("groups.empty.title", comment: "") }
            static var message: String { ls("groups.empty.message", comment: "") }
            static var action: String { ls("groups.empty.action", comment: "") }

            /// Empty state tras cerrar sesión solo-grupos (H-2026-07-18-7): los grupos viven en la cuenta.
            enum SignedOut {
                static var title: String { ls("groups.empty.signedOut.title", comment: "") }
                static var message: String { ls("groups.empty.signedOut.message", comment: "") }
                static var action: String { ls("groups.empty.signedOut.action", comment: "") }
                /// D2 (§3.3.3): banner one-shot sobre el empty state tras "Cerrar sesión de grupos".
                static var reentryBanner: String { ls("groups.empty.signedOut.reentryBanner", comment: "") }
            }

            /// C2 · aún no vio ningún educativo de Grupos: primero se le cuenta, después se le pide nada.
            enum NeedsEducational {
                static var title: String { ls("groups.empty.needsEducational.title", comment: "") }
                static var message: String { ls("groups.empty.needsEducational.message", comment: "") }
                static var action: String { ls("groups.empty.needsEducational.action", comment: "") }
            }

            /// C2 · NUNCA tuvo cuenta. `SignedOut` le mentía dos veces: no hay grupos suyos esperando en
            /// ninguna cuenta, y la cuenta hay que CREARLA, no «iniciar sesión» en ella.
            enum CreateAccount {
                static var title: String { ls("groups.empty.createAccount.title", comment: "") }
                static var message: String { ls("groups.empty.createAccount.message", comment: "") }
                static var action: String { ls("groups.empty.createAccount.action", comment: "") }
            }

            /// C2 · sesión viva sin consent: el tap de «crear grupo» acabaría en `GroupsConsentView`, así
            /// que el empty state lo anuncia en vez de que aparezca como sorpresa.
            enum NeedsConsent {
                static var title: String { ls("groups.empty.needsConsent.title", comment: "") }
                static var message: String { ls("groups.empty.needsConsent.message", comment: "") }
                static var action: String { ls("groups.empty.needsConsent.action", comment: "") }
            }
        }

        enum Summary {
            static var owedToMe: String { ls("groups.summary.owedToMe", comment: "") }
            static var iOwe: String { ls("groups.summary.iOwe", comment: "") }
            static var pendingSettlements: String { ls("groups.summary.pendingSettlements", comment: "") }
            static var allSettled: String { ls("groups.summary.allSettled", comment: "") }
        }

        /// «Cierre del viaje»: la imagen compartible con los totales del grupo y la lista mínima de
        /// pagos para saldar. Namespace APARTE de `Summary` (que es la banda de «te deben / debes»
        /// del header) porque son dos cosas distintas con nombres parecidos: aquel resume TU saldo,
        /// éste resume el grupo entero para mandarlo al chat. `groups.summary.allSettled` ya existía
        /// y dice otra cosa, así que estas claves cuelgan de `groups.shareableSummary.*`.
        enum ShareableSummary {
            /// Título de la sección en Ajustes del grupo Y del sheet — es literalmente el mismo
            /// rótulo, así que comparten clave en vez de duplicar texto en dieciséis idiomas.
            static var title: String { ls("groups.shareableSummary.title", comment: "") }
            static var action: String { ls("groups.shareableSummary.action", comment: "") }
            static var hint: String { ls("groups.shareableSummary.hint", comment: "") }
            static var totalSpent: String { ls("groups.shareableSummary.totalSpent", comment: "") }
            static var whoPaid: String { ls("groups.shareableSummary.whoPaid", comment: "") }
            static var paidLabel: String { ls("groups.shareableSummary.paidLabel", comment: "") }
            static var owedLabel: String { ls("groups.shareableSummary.owedLabel", comment: "") }
            static var settleUp: String { ls("groups.shareableSummary.settleUp", comment: "") }
            static var allSettled: String { ls("groups.shareableSummary.allSettled", comment: "") }
            static var unknownMember: String { ls("groups.shareableSummary.unknownMember", comment: "") }
            static var footer: String { ls("groups.shareableSummary.footer", comment: "") }
            static var renderFailed: String { ls("groups.shareableSummary.renderFailed", comment: "") }
        }

        enum Detail {
            static var records: String { ls("groups.detail.records", comment: "") }
            static var balances: String { ls("groups.detail.balances", comment: "") }
            static var stats: String { ls("groups.detail.stats", comment: "") }
            static var comingSoon: String { ls("groups.detail.comingSoon", comment: "") }
            // A0-Bridge V2.0 (P1-3): CTA desde TX bridgeada read-only
            static var openGroup: String { ls("groups.detail.openGroup", comment: "") }
            // Banda de balance del header del detalle
            static var yourBalance: String { ls("groups.detail.yourBalance", comment: "") }
            static var settledUp: String { ls("groups.detail.settledUp", comment: "") }
            static func memberCount(_ count: Int) -> String { String(format: ls("groups.detail.memberCount", comment: ""), count) }
        }

        enum Options {
            static var ownerOnlyHint: String { ls("groups.options.ownerOnlyHint", comment: "") }
        }

        enum Stats {
            static var totalSpent: String { ls("groups.stats.totalSpent", comment: "") }
            static var myPortion: String { ls("groups.stats.myPortion", comment: "") }
            /// UX 2.2 · L13-13: bajo «Mi parte», qué mide («lo que te tocaba»).
            static var myPortionHint: String { ls("groups.stats.myPortionHint", comment: "") }
            static var whoMadeMostPayments: String { ls("groups.stats.whoMadeMostPayments", comment: "") }
            static var categories: String { ls("groups.stats.categories", comment: "") }
            static var monthlyTrend: String { ls("groups.stats.monthlyTrend", comment: "") }
            static var noExpenses: String { ls("groups.stats.noExpenses", comment: "") }
            static var uncategorized: String { ls("groups.stats.uncategorized", comment: "") }
            static var thisMonth: String { ls("groups.stats.thisMonth", comment: "") }
            static var last3Months: String { ls("groups.stats.last3Months", comment: "") }
            static var last6Months: String { ls("groups.stats.last6Months", comment: "") }
            static var thisYear: String { ls("groups.stats.thisYear", comment: "") }
            static var allTime: String { ls("groups.stats.allTime", comment: "") }
            static var assignCategoriesHint: String {
                ls("groups.stats.assignCategoriesHint", comment: "")
            }
            static func convertedToNote(_ currency: String) -> String {
                String(format: ls("groups.stats.convertedToNote", comment: "Nota bajo el donut (modo Todas): moneda destino de la conversión"), currency)
            }
        }

        // MARK: - Bridge (A0-Bridge)

        enum OpeningBalance {
            /// UX 2.2 · L13-10: línea de ayuda bajo el título del formulario.
            static var formHelp: String { ls("groups.openingBalance.formHelp", comment: "") }
            /// Lote 12.3 (card rhgi): la línea con lo que falta al tocar «Guardar».
            static var missingDebtor: String { ls("groups.openingBalance.missingDebtor", comment: "") }
            static var missingCreditor: String { ls("groups.openingBalance.missingCreditor", comment: "") }
            static var missingDistinctPeople: String { ls("groups.openingBalance.missingDistinctPeople", comment: "") }
            /// Descripción del SplitExpense de saldo inicial (también label base del feed).
            static var entryDescription: String { ls("groups.openingBalance.entryDescription", comment: "") }
            /// Fila del feed: "%1$@ le debe a %2$@".
            static func feedRow(_ debtor: String, _ creditor: String) -> String {
                String(format: ls("groups.openingBalance.feedRow", comment: ""), debtor, creditor)
            }
            // Editor
            static var editorTitle: String { ls("groups.openingBalance.editorTitle", comment: "") }
            static var debtorLabel: String { ls("groups.openingBalance.debtorLabel", comment: "") }   // "Quién debe"
            static var creditorLabel: String { ls("groups.openingBalance.creditorLabel", comment: "") } // "A quién"
            static var dateLabel: String { ls("groups.openingBalance.dateLabel", comment: "") }       // "Fecha"
            // Sección de Ajustes (owner-only)
            static var sectionTitle: String { ls("groups.openingBalance.sectionTitle", comment: "") }
            static var addButton: String { ls("groups.openingBalance.addButton", comment: "") }
            static var emptyState: String { ls("groups.openingBalance.emptyState", comment: "") }
            /// Card jqgy: nota de la sección en un grupo congelado (neutra para los tres estados: volver a entrar, actualizar, pausa).
            static var frozenNote: String { ls("groups.openingBalance.frozenNote", comment: "") }
            /// Rollup por miembro: "%@ debe" (deudor neto).
            static var rollupOwes: String { ls("groups.openingBalance.rollupOwes", comment: "") }
            /// Rollup por miembro: "a %@ le deben" (acreedor neto).
            static var rollupOwed: String { ls("groups.openingBalance.rollupOwed", comment: "") }
            // Atajo al aprobar miembro
            static func approvalPromptTitle(_ name: String) -> String {
                String(format: ls("groups.openingBalance.approvalPromptTitle", comment: ""), name)
            }
            static var approvalPromptBody: String { ls("groups.openingBalance.approvalPromptBody", comment: "") }
            static var approvalPromptAdd: String { ls("groups.openingBalance.approvalPromptAdd", comment: "") }
            static var approvalPromptSkip: String { ls("groups.openingBalance.approvalPromptSkip", comment: "") }
            // Errores
            static var errorNotAdmin: String { ls("groups.openingBalance.errorNotAdmin", comment: "") }
            static var errorSameMember: String { ls("groups.openingBalance.errorSameMember", comment: "") }
            /// Editar o quitar un saldo inicial con pagos confirmados de quienes están en él (lote 2.3 de Grupos). Antes
            /// salía el aviso de BORRAR un gasto (`groups.bridge.deleteExpenseBlocked`).
            static var errorLockedBySettlements: String {
                ls("groups.openingBalance.errorLockedBySettlements", comment: "")
            }
            /// Añadir uno entre dos personas que ya tienen otro editable en esa moneda: se pregunta antes de reemplazarlo.
            static func replaceTitle(_ first: String, _ second: String) -> String {
                String(format: ls("groups.openingBalance.replaceTitle", comment: ""), first, second)
            }
            /// «Ahora dice: Beto le debe a Ana · S/ 50.00. Si sigues, …».
            static func replaceMessage(_ current: String) -> String {
                String(format: ls("groups.openingBalance.replaceMessage", comment: ""), current)
            }
            static var replaceConfirm: String { ls("groups.openingBalance.replaceConfirm", comment: "") }
            // El servidor rechazó la subida (card 6n1o, g27_01): aviso en el detalle del grupo.
            static var serverRejectedTitle: String { ls("groups.openingBalance.serverRejected.title", comment: "") }
            static var serverRejectedNotAdmin: String { ls("groups.openingBalance.serverRejected.notAdmin", comment: "") }
            static var serverRejectedLocked: String { ls("groups.openingBalance.serverRejected.locked", comment: "") }
            static var serverRejectedGroupClosed: String { ls("groups.openingBalance.serverRejected.groupClosed", comment: "") }
        }

        enum Bridge {
            // Delete guards
            static var deleteExpenseBlocked: String { ls("groups.bridge.deleteExpenseBlocked", comment: "") }
            // Read-only TX edit
            static var editFromGroup: String { ls("groups.bridge.editFromGroup", comment: "") }
            static var assignFromInbox: String { ls("groups.bridge.assignFromInbox", comment: "") }
            static var editSettlementInGroup: String { ls("groups.bridge.editSettlementInGroup", comment: "") }
            // M6: Caso A edit parcial banner + draft hint reasons
            static var editPartialBanner: String { ls("groups.bridge.editPartialBanner", comment: "") }
            // Caso B clasificable: subcat/tags editables, cuenta no.
            static var editPartialBannerCaseB: String { ls("groups.bridge.editPartialBannerCaseB", comment: "") }
            static var draftReasonRemoteCreate: String { ls("groups.bridge.draftReasonRemoteCreate", comment: "") }
            static var draftReasonCurrencyChanged: String { ls("groups.bridge.draftReasonCurrencyChanged", comment: "") }
            /// Grupos B: las líneas de tu parte ya no cuadran. %@ = nombre del grupo.
            static var draftReasonSplitLinesMismatch: String { ls("groups.bridge.draftReasonSplitLinesMismatch", comment: "") }
            // Activation/deactivation modals (F12)
            static var activateTitle: String { ls("groups.bridge.activateTitle", comment: "") }
            static func activateBody(_ count: Int) -> String {
                String(format: ls("groups.bridge.activateBody", comment: ""), count)
            }
            static var activateOptionFromNow: String { ls("groups.bridge.activateOptionFromNow", comment: "") }
            static var activateOptionFromNowHint: String { ls("groups.bridge.activateOptionFromNowHint", comment: "") }
            static var activateOptionImportAll: String { ls("groups.bridge.activateOptionImportAll", comment: "") }
            static func activateOptionImportAllHint(_ count: Int) -> String {
                String(format: ls("groups.bridge.activateOptionImportAllHint", comment: ""), count)
            }
            static var activateImportRegenerationNote: String { ls("groups.bridge.activateImportRegenerationNote", comment: "") }
            static var deactivateTitle: String { ls("groups.bridge.deactivateTitle", comment: "") }
            static var deactivateBody: String { ls("groups.bridge.deactivateBody", comment: "") }
            static var deactivateOptionDelete: String { ls("groups.bridge.deactivateOptionDelete", comment: "") }
            static var deactivateOptionKeep: String { ls("groups.bridge.deactivateOptionKeep", comment: "") }
            // Deactivation sheet (F5)
            static var deactivationSheetTitle: String { ls("groups.bridge.deactivationSheetTitle", comment: "") }
            /// UX 2.2 · L13-14: confirmación de «Eliminar de mis cuentas». El cuerpo lleva el número entre los dos puntos y el
            /// punto, sin concordancia de plural a propósito.
            static var deleteConfirmTitle: String { ls("groups.bridge.deleteConfirmTitle", comment: "") }
            static func deleteConfirmMessage(_ count: Int) -> String {
                String(format: ls("groups.bridge.deleteConfirmMessage", comment: ""), count)
            }
            static var deactivationSheetBody: String { ls("groups.bridge.deactivationSheetBody", comment: "") }
            static var deactivationOptionFreeze: String { ls("groups.bridge.deactivationOptionFreeze", comment: "") }
            static var deactivationOptionDelete: String { ls("groups.bridge.deactivationOptionDelete", comment: "") }
            static var importing: String { ls("groups.bridge.importing", comment: "") }
            static var importError: String { ls("groups.bridge.importError", comment: "") }
            // Upsell para sesiones solo-grupos
            static var upsellGroupInviteSettlement: String { ls("groups.bridge.upsellGroupInviteSettlement", comment: "") }
            // Opt-out alert (F2c)
            static var optoutAlertTitle: String { ls("groups.bridge.optoutAlertTitle", comment: "") }
            static var optoutAlertBody: String { ls("groups.bridge.optoutAlertBody", comment: "") }
            static var optoutAlertYes: String { ls("groups.bridge.optoutAlertYes", comment: "") }
            static var optoutAlertNo: String { ls("groups.bridge.optoutAlertNo", comment: "") }
        }

        enum GlobalSettings {
            static var title: String { ls("groups.globalSettings.title", comment: "") }
            static var bridgeSectionTitle: String { ls("groups.globalSettings.bridgeSectionTitle", comment: "") }
            static var bridgeToggleLabel: String { ls("groups.globalSettings.bridgeToggleLabel", comment: "") }
            static var bridgeCaption: String { ls("groups.globalSettings.bridgeCaption", comment: "") }
            static var visibilitySectionTitle: String { ls("groups.globalSettings.visibilitySectionTitle", comment: "") }
            static var visibilityCaption: String { ls("groups.globalSettings.visibilityCaption", comment: "") }
            static var includeGroupTransactionsInFeedLabel: String { ls("groups.globalSettings.includeGroupTransactionsInFeedLabel", comment: "") }
        }

        enum Form {
            static var name: String { ls("groups.form.name", comment: "") }
            static var namePlaceholder: String { ls("groups.form.namePlaceholder", comment: "") }
            static var currency: String { ls("groups.form.currency", comment: "") }
            static var icon: String { ls("groups.form.icon", comment: "") }
            static var simplifyDebts: String { ls("groups.form.simplifyDebts", comment: "") }
            static var simplifyDebtsHint: String { ls("groups.form.simplifyDebtsHint", comment: "") }
            static var showDebtsInSingleCurrency: String { ls("groups.form.showDebtsInSingleCurrency", comment: "") }
            static var showDebtsInSingleCurrencyHint: String { ls("groups.form.showDebtsInSingleCurrencyHint", comment: "") }
            static var defaultSplitType: String { ls("groups.form.defaultSplitType", comment: "") }
            static var membersCanInvite: String { ls("groups.form.membersCanInvite", comment: "") }
            static var membersCanInviteHint: String { ls("groups.form.membersCanInviteHint", comment: "") }
        }

        /// Presupuesto del grupo (G14): UN límite por grupo, expresado en `SplitGroup.currencyCode`.
        enum Budget {
            static var title: String { ls("groups.budget.title", comment: "") }
            /// `%@` = código de moneda del grupo (el límite no tiene moneda propia).
            static func hint(_ currencyCode: String) -> String {
                String(format: ls("groups.budget.hint", comment: ""), currencyCode)
            }
            static var none: String { ls("groups.budget.none", comment: "") }
            static var set: String { ls("groups.budget.set", comment: "") }
            static var remove: String { ls("groups.budget.remove", comment: "") }
            static var adminOnly: String { ls("groups.budget.adminOnly", comment: "") }
            static var invalidAmount: String { ls("groups.budget.invalidAmount", comment: "") }
            static var removeConfirm: String { ls("groups.budget.removeConfirm", comment: "") }
            /// `%1$@` = gastado, `%2$@` = tope. Ambos llegan YA formateados como importe (y el gastado
            /// puede traer el `≈` si hubo conversión), así que aquí no se formatea ningún número.
            static func spentOfLimit(_ spent: String, _ limit: String) -> String {
                String(format: ls("groups.budget.spentOfLimit", comment: ""), spent, limit)
            }
            static func remaining(_ amount: String) -> String {
                String(format: ls("groups.budget.remaining", comment: ""), amount)
            }
            static func exceededBy(_ amount: String) -> String {
                String(format: ls("groups.budget.exceededBy", comment: ""), amount)
            }
            static var convertedNote: String { ls("groups.budget.convertedNote", comment: "") }
            /// `%@` = nombre del grupo.
            static func alertTitle(_ groupName: String) -> String {
                String(format: ls("groups.budget.alertTitle", comment: ""), groupName)
            }
            /// Cuerpo del aviso por umbral cruzado. Devuelve `nil` para un umbral sin copy propio: quien
            /// llama no debe inventarse un texto genérico ni mandar la key cruda.
            static func alertBody(threshold: Int) -> String? {
                switch threshold {
                case 50: return ls("groups.budget.alertBody50", comment: "")
                case 75: return ls("groups.budget.alertBody75", comment: "")
                case 90: return ls("groups.budget.alertBody90", comment: "")
                case 100: return ls("groups.budget.alertBody100", comment: "")
                default: return nil
                }
            }
        }

        enum Settings {
            static var title: String { ls("groups.settings.title", comment: "") }
            static var members: String { ls("groups.settings.members", comment: "") }
            static var addMember: String { ls("groups.settings.addMember", comment: "") }
            static var addMemberPrompt: String { ls("groups.settings.addMemberPrompt", comment: "") }
            static var invite: String { ls("groups.settings.invite", comment: "") }
            static var inviteLinkHint: String { ls("groups.settings.inviteLinkHint", comment: "") }
            static var leaveGroup: String { ls("groups.settings.leaveGroup", comment: "") }
            static var leaveGroupConfirm: String { ls("groups.settings.leaveGroupConfirm", comment: "") }
            static var leaveGroupWithDebtWarning: String { ls("groups.settings.leaveGroupWithDebtWarning", comment: "") }
            static var deleteGroup: String { ls("groups.settings.deleteGroup", comment: "") }
            static var deleteGroupConfirm: String { ls("groups.settings.deleteGroupConfirm", comment: "") }
            static var deleteGroupFinalConfirm: String { ls("groups.settings.deleteGroupFinalConfirm", comment: "") }
            static var deleteGroupDisabledHint: String { ls("groups.settings.deleteGroupDisabledHint", comment: "") }
            /// Variante del hint anterior para cuando SÍ hay a quién transferirle el grupo. El original
            /// («liquida las deudas antes de eliminar») manda al dueño a una acción imposible cuando el
            /// saldo que le bloquea es entre TERCEROS. Ver `GroupOwnerExitLogic.DeleteHint`.
            static var deleteGroupDisabledHintTransfer: String { ls("groups.settings.deleteGroupDisabledHintTransfer", comment: "") }
            /// Dueño con deuda, sin heredero y con el grupo aún sin archivar: se le nombra «Archivar».
            static var deleteGroupDisabledHintArchive: String { ls("groups.settings.deleteGroupDisabledHintArchive", comment: "") }
            // Transferir y salir — la salida del dueño (ticket `groups-owner-transfer-and-leave`).
            static var transferAndLeave: String { ls("groups.settings.transferAndLeave", comment: "") }
            static var transferAndLeaveHint: String { ls("groups.settings.transferAndLeaveHint", comment: "") }
            /// `%@` = nombre de quien hereda el grupo. Lo elige el SERVIDOR
            /// (`transfer_group_ownership`); la app solo lo replica para poder nombrarlo.
            static func transferAndLeaveConfirm(_ heirName: String) -> String {
                String(format: ls("groups.settings.transferAndLeaveConfirm", comment: ""), heirName)
            }
            static var transferAndLeaveConfirmUnknownHeir: String { ls("groups.settings.transferAndLeaveConfirmUnknownHeir", comment: "") }
            /// Párrafo APARTE que se añade a la confirmación cuando el usuario sale con saldo propio.
            /// Las otras dos salidas de esta pantalla ya avisan; ésta callaba, y encima borra el
            /// histórico local del grupo al salir.
            static var transferAndLeaveDebtWarning: String { ls("groups.settings.transferAndLeaveDebtWarning", comment: "") }
            static var archive: String { ls("groups.settings.archive", comment: "") }
            static var unarchive: String { ls("groups.settings.unarchive", comment: "") }
            static var archiveHint: String { ls("groups.settings.archiveHint", comment: "") }
            static var archiveConfirm: String { ls("groups.settings.archiveConfirm", comment: "") }
            static var archiveWithDebtWarning: String { ls("groups.settings.archiveWithDebtWarning", comment: "") }
            static var generatingInvite: String { ls("groups.settings.generatingInvite", comment: "") }
            static var options: String { ls("groups.settings.options", comment: "") }
            static var info: String { ls("groups.settings.info", comment: "") }
            static var showArchived: String { ls("groups.settings.showArchived", comment: "") }
            static func showArchivedCount(_ count: Int) -> String { String(format: ls("groups.settings.showArchivedCount", comment: ""), count) }
            static var hideArchived: String { ls("groups.settings.hideArchived", comment: "") }
            // Personal integration (Bridge override per-grupo, F4)
            static var personalIntegrationSectionTitle: String { ls("groups.settings.personalIntegrationSectionTitle", comment: "") }
            static var personalIntegrationToggleLabel: String { ls("groups.settings.personalIntegrationToggleLabel", comment: "") }
            static var personalIntegrationHintInheritOn: String { ls("groups.settings.personalIntegrationHintInheritOn", comment: "") }
            static var personalIntegrationHintLocalOff: String { ls("groups.settings.personalIntegrationHintLocalOff", comment: "") }
            static var personalIntegrationHintBlockedByGlobal: String { ls("groups.settings.personalIntegrationHintBlockedByGlobal", comment: "") }
            /// UX 2.2 · L13-14: enlace bajo el aviso, abre Ajustes de Grupos.
            static var openGroupsSettings: String { ls("groups.settings.openGroupsSettings", comment: "") }
        }

        /// «Convertir a gasto compartido» desde Editar de un registro (2.3).
        enum Convert {
            /// En la revisión: el registro se queda en su cuenta y pasa a ser el gasto del grupo. `%@` = la cuenta.
            static func notice(_ account: String) -> String {
                String(format: ls("groups.convert.notice", comment: ""), account)
            }
            /// El aviso tras convertir: el registro sigue en tus cuentas y ahora es un gasto del grupo. `%@` = el grupo.
            static func done(_ group: String) -> String {
                String(format: ls("groups.convert.done", comment: ""), group)
            }
            /// En el editor, con «Mi parte»: por qué no se ofrece.
            static var personalSplitHint: String { ls("groups.convert.personalSplitHint", comment: "") }
            /// En el editor, con cambios sin guardar.
            static var saveFirstHint: String { ls("groups.convert.saveFirstHint", comment: "") }
        }

        enum Errors {
            /// surfaced cuando el current user pending intenta una acción que requiere active.
            static var pendingApproval: String { ls("groups.errors.pendingApproval", comment: "") }
            /// Acción de grupo que necesita el sync pero el primer import de iCloud no se asentó.
            static var syncPreparing: String { ls("groups.errors.syncPreparing", comment: "") }
            /// Falló la generación del enlace de invitación **por RED** («revisa tu conexión»). Es el
            /// `catch` del RPC y solo eso: los dos bloqueos previos tienen copy propio abajo, porque
            /// culpar a la conexión cuando el fallo es permanente manda al admin a reintentar para
            /// siempre. Ver `GroupInviteLinkCreationLogic`.
            static var inviteFailed: String { ls("groups.errors.inviteFailed", comment: "") }
            /// El último co-member elegible salió entre que se pintó «Transferir y salir» y la
            /// confirmación: el servidor devolvió `no_eligible_owner`. No es un fallo — es un cambio
            /// de estado, y por eso no pasa por `GroupLeaveErrorLogic`.
            static var transferNoHeir: String { ls("groups.errors.transferNoHeir", comment: "") }
            /// Variante de `ownerCannotLeave` para cuando SÍ hay a quién transferirle el grupo. El
            /// original acaba en «puedes eliminarlo», y con deuda ese botón está en gris apuntando a
            /// «transfiérelo y sal»: el error mandaba a un sitio y el sitio devolvía al error.
            static var ownerCannotLeaveCanTransfer: String { ls("groups.errors.ownerCannotLeaveCanTransfer", comment: "") }
            /// Bloqueo PERMANENTE: el grupo es de la era CloudKit y no admite enlaces por ninguna vía.
            static var inviteLegacyGroup: String { ls("groups.errors.inviteLegacyGroup", comment: "") }
            /// Bloqueo TRANSITORIO: el canal de grupos está apagado ahora mismo (kill remoto o
            /// snapshot de remote-config ausente). Reintentar más tarde sí tiene sentido.
            static var inviteChannelOff: String { ls("groups.errors.inviteChannelOff", comment: "") }
            /// Fallo genérico de una acción de grupo (eliminar gasto, liquidar, aprobar/rechazar).
            static var actionFailed: String { ls("groups.errors.actionFailed", comment: "") }
            /// G6-3: el grupo se migró a la nube de Yala y está congelado en este device (hay que re-entrar).
            static var movedToBackend: String { ls("groups.errors.movedToBackend", comment: "") }
            /// El servidor rechazó la SALIDA porque el usuario es el dueño server-side del grupo
            /// (`yala_owner_cannot_leave`). No es un fallo del usuario ni sirve reintentar: se le
            /// ofrece la acción que su rol real sí permite (eliminar el grupo). El flag local
            /// `SplitGroup.isOwner` puede decir lo contrario — solo lo escribe el creador y el pull
            /// jamás lo actualiza —, así que este error es la ÚNICA afirmación autoritativa de
            /// ownership que llega al device. Ver `GroupLeaveErrorLogic`.
            static var ownerCannotLeave: String { ls("groups.errors.ownerCannotLeave", comment: "") }
            /// Salida no completada por un motivo TRANSITORIO (red, 5xx, sesión que se renueva sola o
            /// kill-switch del canal). Reintentar más tarde sí tiene sentido, y el mismo criterio que
            /// `groups.invite.channelUnavailable` en el enlace de invitación: no se culpa al usuario.
            static var leaveUnavailable: String { ls("groups.errors.leaveUnavailable", comment: "") }
            /// La sesión no sirve (`GroupsRPCError.sessionExpired`): el SDK la borró, o el servidor
            /// rechazó su token. Acción concreta: volver a iniciar sesión. Se separa de `leaveUnavailable`
            /// porque aquí el usuario SÍ tiene algo que hacer. Un token que no se renovó con la sesión
            /// guardada, casi siempre por falta de red, ya no llega aquí desde el 2026-09-17: es
            /// `leaveUnavailable` (`GroupsMembershipClient.call`).
            static var sessionExpired: String { ls("groups.errors.sessionExpired", comment: "") }
            /// El canal de Grupos está apagado a propósito (403 `yala_groups_disabled`) y quedan cambios
            /// sin subir, así que el gesto que los necesitaba —cerrar sesión, o soltar la cuenta de
            /// grupos— no pudo completarse. **Una sola key para las DOS pantallas**: el hecho que cuenta
            /// es el mismo y sus títulos ya las distinguen («No pudimos cerrar tu sesión» / «No pudimos
            /// soltar la cuenta»). Dice lo único cierto —el canal volverá— y no manda a revisar una
            /// conexión que funciona. Ver `CloudSignOutFlowLogic.BlockReason.channelPaused`.
            static var channelPaused: String { ls("groups.errors.channelPaused", comment: "") }
            /// La subida de los cambios de grupos falló por algo PASAJERO —un corte de red, un 5xx, un
            /// cortafuegos delante del servidor— mientras se cerraba la sesión en la nube, y ese camino no
            /// reintenta (decisión de Jürgen, 2026-09-14). Dice lo único cierto: no se pudo subir, no se
            /// pierde nada y se vuelve a intentar en un rato. Sustituye al genérico «revisa tu conexión»,
            /// que mandaba a buscar un fallo que no existe. Ver
            /// `CloudSignOutFlowLogic.BlockReason.uploadRetryLater`.
            static var uploadRetryLater: String { ls("groups.errors.uploadRetryLater", comment: "") }
            /// **Este teléfono no consigue preparar para subir algunos cambios de grupos**: el drain no termina en ninguna
            /// vuelta y nada abre la salida que los pierde (`CloudSignOutFlowLogic.BlockReason.groupsCaptureUnfinished`,
            /// opción A de Jürgen del 2026-10-05). `Settings.signOutCaptureUnfinished` dicho de tus grupos: no promete
            /// plazo, dice que no se pierde nada y que se cierre y abra Yala, o se actualice.
            static var captureUnfinished: String { ls("groups.errors.captureUnfinished", comment: "") }
            /// **Este teléfono lleva más de un día sin conseguir App Attest** (2026-09-15, ticket
            /// `groups-phone-that-never-attests-is-told-to-retry-forever`). Título del aviso en Ajustes, en la hoja del
            /// cambio de Apple ID y en la puerta de Grupos del Welcome. Ver `CloudSignOutFlowLogic.BlockReason.attestUnavailable`.
            static var attestUnavailableTitle: String { ls("groups.errors.attestUnavailableTitle", comment: "") }
            /// El mismo hecho SIN salida: el desasociar, la invitada del Welcome y todo bloqueo de ese motivo que no puso
            /// un cierre. No dice «en un rato», que dejó de ser verdad, y no ofrece nada.
            static var attestUnavailable: String { ls("groups.errors.attestUnavailable", comment: "") }
            /// El aviso que OFRECE salir perdiendo los cambios de grupos. Accessor-FUNCIÓN y cifra tras dos puntos, por lo
            /// mismo que `Settings.signOutExportPendingMessage`: la key entra en `L10nFormatAccessorsTests` y el plural no
            /// se arrastra a los 16 idiomas.
            static func attestUnavailableSignOutLoss(_ count: Int) -> String {
                String(format: ls("groups.errors.attestUnavailableSignOutLoss", comment: "Cerrar sesión sin App Attest; %d = cambios de grupos que se pierden"), count)
            }
            /// Sin cifra: el recuento del outbox de Grupos falló, así que no hay número honesto que dar.
            static var attestUnavailableSignOutLossUnknown: String { ls("groups.errors.attestUnavailableSignOutLossUnknown", comment: "") }
            /// El botón destructivo del aviso: nombra la pérdida (decisión de Jürgen). Literal, como todo botón de `.alert`.
            static var attestUnavailableSignOutLossButton: String { ls("groups.errors.attestUnavailableSignOutLossButton", comment: "") }
            /// **Quedan cambios de grupos de otra cuenta, sin salida** (`CloudSignOutFlowLogic.BlockReason
            /// .groupsChangesFromAnotherAccount`, ticket `groups-outbox-rows-without-a-live-session-have-no-exit`): el
            /// desasociar y todo bloqueo de ese motivo que no ofrece perderlos. Dice que no se pierden y con qué se suben.
            static var groupsChangesFromAnotherAccount: String {
                ls("groups.errors.groupsChangesFromAnotherAccount", comment: "")
            }
            /// **El aviso que OFRECE perder los cambios de grupos que solo suben con una sesión que no está**: la de su cuenta
            /// caducó, o la abierta es de otra (mismo ticket). Un texto para las dos causas, porque las dos se arreglan igual
            /// —entrando con la cuenta que los apuntó— y la persona no tiene por qué distinguirlas. Accessor-FUNCIÓN y cifra
            /// tras dos puntos, como `attestUnavailableSignOutLoss`. El botón es `attestUnavailableSignOutLossButton`, que ya
            /// dice «Cerrar sesión y perderlos» sin nombrar el attest.
            static func noSessionSignOutLoss(_ count: Int) -> String {
                String(format: ls("groups.errors.noSessionSignOutLoss", comment: "Cerrar sesión sin la sesión de la cuenta que apuntó los cambios; %d = cambios de grupos que se pierden"), count)
            }
            /// Sin cifra: el recuento del outbox de Grupos falló.
            static var noSessionSignOutLossUnknown: String { ls("groups.errors.noSessionSignOutLossUnknown", comment: "") }
            /// **Otra cuenta y la captura atascada, en el aviso que ofrece perderlos** (ticket
            /// `stuck-groups-drain-hides-held-rows-of-another-account`, decisión A de Jürgen del 2026-10-05): la cifra suma lo
            /// de la otra cuenta y lo que el drain no capturó, que puede ser tuyo. Nombra las dos causas, dice qué hace subir
            /// cada parte y ofrece perderlos, sin plazo. Lo elige `SignOutBlockedCopy.groupsLossMessage`.
            static func otherAccountAndCaptureUnfinishedSignOutLoss(_ count: Int) -> String {
                String(format: ls("groups.errors.otherAccountAndCaptureUnfinishedSignOutLoss", comment: "Cerrar sesión con cambios de grupos de otra cuenta y otros que no se pudieron preparar; %d = cambios de grupos que se pierden"), count)
            }
            /// Sin cifra: alguna mitad de lo que se perdería no se pudo leer.
            static var otherAccountAndCaptureUnfinishedSignOutLossUnknown: String {
                ls("groups.errors.otherAccountAndCaptureUnfinishedSignOutLossUnknown", comment: "")
            }
            /// Salir de un grupo con el attest ya terminal (`GroupLeaveErrorLogic.Kind.deviceCannotSyncGroups`): no hay
            /// salida local, así que no ofrece nada.
            static var leaveAttestUnavailable: String { ls("groups.errors.leaveAttestUnavailable", comment: "") }
        }

        /// G6-3: grupo migrado a la nube de Yala (congelado en CloudKit) — banner/CTA/borrar copia.
        enum Migrated {
            /// Banner de progreso del uploader ("moviendo tus grupos a la nube de Yala…").
            static var migratingBanner: String { ls("groups.migrated.migratingBanner", comment: "") }
            static var bannerTitle: String { ls("groups.migrated.bannerTitle", comment: "") }
            static var bannerBody: String { ls("groups.migrated.bannerBody", comment: "") }
            static var rejoinCTA: String { ls("groups.migrated.rejoinCTA", comment: "") }
            /// C-10: cuerpo del banner cuando ESTE build no puede volver a entrar (hay que actualizar).
            static var updateBody: String { ls("groups.migrated.updateBody", comment: "") }
            /// C-10: cuerpo del banner cuando el canal está en pausa (kill remoto). Sin CTA.
            static var pausedBody: String { ls("groups.migrated.pausedBody", comment: "") }
            /// C-10: nota de solo lectura bajo el banner, en los TRES estados congelados.
            static var readOnlyNote: String { ls("groups.migrated.readOnlyNote", comment: "") }
        }

        /// G4-invites (A2, §8): consentimiento informado de grupos (molde Storage.Consent).
        enum Consent {
            static var title: String { ls("groups.consent.title", comment: "") }
            static var point1: String { ls("groups.consent.point1", comment: "") }
            static var point2: String { ls("groups.consent.point2", comment: "") }
            static var point3: String { ls("groups.consent.point3", comment: "") }
            static var point4: String { ls("groups.consent.point4", comment: "") }
            static var accept: String { ls("groups.consent.accept", comment: "") }
        }

        /// **Bloque [I]** · el bloqueo de «privada + asociar una cuenta que ya tiene Yala completo».
        enum AccountIsComplete {
            static var title: String { ls("groups.accountIsComplete.title", comment: "") }
            static var body: String { ls("groups.accountIsComplete.body", comment: "") }
            static var useAnotherAccount: String {
                ls("groups.accountIsComplete.useAnotherAccount", comment: "")
            }
            /// La otra salida del ADR: dónde se decide usar esa cuenta como tu Yala.
            static var settingsHint: String {
                ls("groups.accountIsComplete.settingsHint", comment: "")
            }
        }

        /// G4-invites (A2, §16d): sign-in solo-grupos (SIWA para unirse por link backend).
        enum SignIn {
            static var title: String { ls("groups.signin.title", comment: "") }
            static var body: String { ls("groups.signin.body", comment: "") }
            /// Lo mismo cuando NO hay invitación detrás (crear un grupo, o la pestaña sin sesión): `body` habla de «tu
            /// invitación» y a esa persona no la invitó nadie (auditoría UX 2.2, lote 12).
            static var bodyNoInvite: String { ls("groups.signin.bodyNoInvite", comment: "") }
            /// Invariante R9: esta será LA cuenta si algún día migra lo personal.
            static var accountNote: String { ls("groups.signin.accountNote", comment: "") }
            static var error: String { ls("groups.signin.error", comment: "") }
            /// C-10: fallo de sign-in NO terminal — dice que no se pierde nada y que el grupo sigue ahí.
            static var retryLater: String { ls("groups.signin.retryLater", comment: "") }
        }

        /// #26: chips mostrados en GroupCardView cuando el current user está
        /// en estado pendingApproval o rejected (en lugar del balance trailing).
        enum Card {
            static var pendingApprovalChip: String { ls("groups.card.pendingApprovalChip", comment: "") }
            static var rejectedChip: String { ls("groups.card.rejectedChip", comment: "") }
            /// G6-3: chip "se movió" en la card de un grupo migrado y congelado.
            static var movedChip: String { ls("groups.card.movedChip", comment: "") }
            /// C-10: chip cuando el grupo se movió y ESTE build no puede volver a entrar.
            static var movedUpdateChip: String { ls("groups.card.movedUpdateChip", comment: "") }
            /// C-10: chip cuando el canal de grupos está en pausa (kill remoto).
            static var movedPausedChip: String { ls("groups.card.movedPausedChip", comment: "") }
            static var leaveGroupAlertTitle: String { ls("groups.card.leaveGroupAlertTitle", comment: "") }
            static var leaveGroupAlertBody: String { ls("groups.card.leaveGroupAlertBody", comment: "") }

            /// Aviso al tocar la tarjeta de un grupo en el que sigo `pendingApproval` (decisión owner
            /// 2026-09-06). Claves PROPIAS y no las de `Invite.waitingApproval*`: aquélla es la pantalla
            /// del alta —se ve una vez, justo al unirse— y ésta se ve cada vez que toco la tarjeta días
            /// después. Compartirlas ataría dos superficies que van a divergir.
            enum PendingNotice {
                static var title: String { ls("groups.card.pendingNotice.title", comment: "") }
                static var body: String { ls("groups.card.pendingNotice.body", comment: "") }
            }
            // M6 D3: chip overflow cuando hay más de 3 deudas en la card.
            static func moreDebts(_ count: Int) -> String {
                String(format: ls("groups.card.moreDebts", comment: ""), count)
            }
            /// "%@ te debe" — otro miembro le debe al usuario actual (perspectiva theyOweMe).
            static func theyOweYou(_ name: String) -> String {
                String(format: ls("groups.card.theyOweYou", comment: ""), name)
            }
            /// "Le debes a %@" — el usuario actual le debe a otro miembro (perspectiva iOwe).
            static func youOwe(_ name: String) -> String {
                String(format: ls("groups.card.youOwe", comment: ""), name)
            }
            /// «y %d más» — las personas que no caben en las tres filas de la tarjeta.
            static func andMore(_ count: Int) -> String {
                String(format: ls("groups.card.andMore", comment: ""), count)
            }
        }

        /// El rótulo de la cifra grande de la lista: el neto en tu moneda principal (Yala completo, 2026-11-03).
        enum Hero {
            /// «Te deben en total · en S/»
            static func netOwedToMe(_ symbol: String) -> String {
                String(format: ls("groups.hero.netOwedToMe", comment: ""), symbol)
            }
            /// «Debes en total · en S/»
            static func netIOwe(_ symbol: String) -> String {
                String(format: ls("groups.hero.netIOwe", comment: ""), symbol)
            }
            /// «Estás a mano · en S/»
            static func netEven(_ symbol: String) -> String {
                String(format: ls("groups.hero.netEven", comment: ""), symbol)
            }
        }

        enum Member {
            static var admin: String { ls("groups.member.admin", comment: "") }
            static var member: String { ls("groups.member.member", comment: "") }
            static var you: String { ls("groups.member.you", comment: "") }
            /// "Tú" sin paréntesis: el nombre del usuario actual dentro de una lista o frase.
            static var youName: String { ls("groups.member.youName", comment: "") }
            /// «ti» tras preposición: «Pagado por ti».
            static var youObject: String { ls("groups.member.youObject", comment: "") }
            static var deletedUser: String { ls("groups.member.deletedUser", comment: "") }
            static var left: String { ls("groups.member.left", comment: "") }
            static var removed: String { ls("groups.member.removed", comment: "") }
            static var changeRole: String { ls("groups.member.changeRole", comment: "") }
            static var remove: String { ls("groups.member.remove", comment: "") }
            static var removeConfirm: String { ls("groups.member.removeConfirm", comment: "") }
            static var removeWithDebtWarning: String { ls("groups.member.removeWithDebtWarning", comment: "") }
            static var actions: String { ls("groups.member.actions", comment: "") }
            static func activeCount(_ count: Int) -> String { String(format: ls("groups.member.activeCount", comment: ""), count) }
            static func pendingCount(_ count: Int) -> String { String(format: ls("groups.member.pendingCount", comment: ""), count) }
            static var statusPending: String { ls("groups.member.statusPending", comment: "") }
            static var statusRejected: String { ls("groups.member.statusRejected", comment: "") }
            static var approve: String { ls("groups.member.approve", comment: "") }
            static var reject: String { ls("groups.member.reject", comment: "") }
            static func approveConfirm(_ name: String) -> String {
                String(format: ls("groups.member.approveConfirm", comment: ""), name)
            }
            static func rejectConfirm(_ name: String) -> String {
                String(format: ls("groups.member.rejectConfirm", comment: ""), name)
            }
            static var pendingRequestsSection: String { ls("groups.member.pendingRequestsSection", comment: "") }
            static func pendingRequestsCount(_ count: Int) -> String {
                String(format: ls("groups.member.pendingRequestsCount", comment: ""), count)
            }
        }

        enum Balance {
            static var title: String { ls("groups.balance.title", comment: "") }
            static var noDebts: String { ls("groups.balance.noDebts", comment: "") }
            static var pendingDebts: String { ls("groups.balance.pendingDebts", comment: "") }
            static var settlements: String { ls("groups.balance.settlements", comment: "") }
            static var confirmed: String { ls("groups.balance.confirmed", comment: "") }
            static var pending: String { ls("groups.balance.pending", comment: "") }
        }

        enum Expense {
            static var noExpenses: String { ls("groups.expense.noExpenses", comment: "") }
            static var newExpense: String { ls("groups.expense.newExpense", comment: "") }
            static var paidByTitle: String { ls("groups.expense.paidByTitle", comment: "") }
            /// "Pagaste %@" — when current user is the payer.
            static func youPaid(_ amount: String) -> String {
                String(format: ls("groups.expense.youPaid", comment: ""), amount)
            }
            /// "%@ pagó %@" — when another member is the payer.
            static func memberPaid(_ name: String, _ amount: String) -> String {
                String(format: ls("groups.expense.memberPaid", comment: ""), name, amount)
            }
            /// Caption: "Prestaste" — current user paid, others owe.
            static var youAreOwed: String { ls("groups.expense.youAreOwed", comment: "") }
            /// Caption: "Te prestaron" — current user owes their share.
            static var youOwe: String { ls("groups.expense.youOwe", comment: "") }
            /// Caption: "No participaste" — current user not in the split.
            static var notIncluded: String { ls("groups.expense.notIncluded", comment: "") }
            /// Cabecera de la tarjeta con cuánto pone cada persona en el detalle del gasto.
            static var breakdownTitle: String { ls("groups.expense.breakdownTitle", comment: "") }
            /// "Pagó %@" — bajo el nombre de quien pagó, en el reparto del detalle.
            static func paidAmount(_ amount: String) -> String {
                String(format: ls("groups.expense.paidAmount", comment: ""), amount)
            }
            /// Fila del detalle con el movimiento personal enlazado (cuenta y monto).
            static var inYourFinances: String { ls("groups.expense.inYourFinances", comment: "") }
            static var selectAll: String { ls("groups.expense.selectAll", comment: "") }
            static var deselectAll: String { ls("groups.expense.deselectAll", comment: "") }
            static func membersSelected(_ count: Int, _ total: Int) -> String {
                String(format: ls("groups.expense.membersSelected %d %d", comment: ""), count, total)
            }
            /// Chip "Dividir entre" cuando TODOS los miembros están seleccionados.
            static var allMembers: String { ls("groups.expense.allMembers", comment: "") }
            /// Título (toolbar) del sheet de división del gasto.
            static var dividePayment: String { ls("groups.expense.dividePayment", comment: "") }
            /// Label inline antes del chip de modo de división ("Dividido [en partes iguales]").
            static var dividedLabel: String { ls("groups.expense.dividedLabel", comment: "") }
            /// «y dividido»: mitad de la frase «Pagado por <quién> y dividido <modo>» del formulario.
            static var andDividedLabel: String { ls("groups.expense.andDividedLabel", comment: "") }
            /// Alert al tocar el chip "Dividido" (o la pre-pantalla de 2 personas) con monto 0:
            /// no se abre el sheet de división (dividir 0 no tiene sentido) y se pide el monto.
            static var amountRequiredTitle: String { ls("groups.expense.amountRequiredTitle", comment: "") }
            static var amountRequiredMessage: String { ls("groups.expense.amountRequiredMessage", comment: "") }
            /// Banner cuando lo asignado supera el total.
            static func overAllocated(_ amount: String) -> String {
                String(format: ls("groups.expense.overAllocated %@", comment: ""), amount)
            }
            /// Pre-pantalla de split rápido para grupos de 2: 4 opciones en lenguaje natural.
            enum TwoPerson {
                /// Título (toolbar) del sheet de 4 opciones.
                static var sheetTitle: String { ls("groups.expense.twoPerson.sheetTitle", comment: "") }
                /// Acción: pagaste tú, partes iguales.
                static var actionIPaidEqual: String { ls("groups.expense.twoPerson.actionIPaidEqual", comment: "") }
                /// Acción: pagaste tú, el gasto es todo de %@.
                static func actionIPaidOwedFull(_ name: String) -> String {
                    String(format: ls("groups.expense.twoPerson.actionIPaidOwedFull", comment: ""), name)
                }
                /// Acción: pagó %@, partes iguales.
                static func actionTheyPaidEqual(_ name: String) -> String {
                    String(format: ls("groups.expense.twoPerson.actionTheyPaidEqual", comment: ""), name)
                }
                /// Acción: pagó %@, el gasto es todo tuyo.
                static func actionTheyPaidOwedFull(_ name: String) -> String {
                    String(format: ls("groups.expense.twoPerson.actionTheyPaidOwedFull", comment: ""), name)
                }
                /// Deuda: "%1$@ te debe %2$@" (nombre, monto).
                static func theyOweAmount(_ name: String, _ amount: String) -> String {
                    String(format: ls("groups.expense.twoPerson.theyOweAmount", comment: ""), name, amount)
                }
                /// Deuda: "Le debes %2$@ a %1$@" (nombre, monto).
                static func youOweAmount(_ name: String, _ amount: String) -> String {
                    String(format: ls("groups.expense.twoPerson.youOweAmount", comment: ""), name, amount)
                }
                /// Botón: bajar al editor detallado (%, exacto, partes).
                static var moreOptions: String { ls("groups.expense.twoPerson.moreOptions", comment: "") }
                /// Botón: volver a las 4 opciones rápidas desde el editor detallado.
                static var quickOptions: String { ls("groups.expense.twoPerson.quickOptions", comment: "") }
            }
            /// Título + explicación del sheet de división, por tipo.
            enum SplitSheet {
                static var equalTitle: String { ls("groups.expense.splitSheet.equalTitle", comment: "") }
                static var equalHint: String { ls("groups.expense.splitSheet.equalHint", comment: "") }
                static var percentageTitle: String { ls("groups.expense.splitSheet.percentageTitle", comment: "") }
                static var percentageHint: String { ls("groups.expense.splitSheet.percentageHint", comment: "") }
                static var exactTitle: String { ls("groups.expense.splitSheet.exactTitle", comment: "") }
                static var exactHint: String { ls("groups.expense.splitSheet.exactHint", comment: "") }
                static var sharesTitle: String { ls("groups.expense.splitSheet.sharesTitle", comment: "") }
                static var sharesHint: String { ls("groups.expense.splitSheet.sharesHint", comment: "") }
            }
            /// Pantalla de éxito tras crear/editar un gasto de grupo (GroupExpenseSuccessView).
            enum Success {
                static var titleCreated: String { ls("groups.expense.success.titleCreated", comment: "") }
                static var titleUpdated: String { ls("groups.expense.success.titleUpdated", comment: "") }
                /// Card 00xj: la pantalla de éxito de una venta de grupo.
                static var titleSaleCreated: String { ls("groups.expense.success.titleSaleCreated", comment: "Éxito: se guardó una venta de grupo") }
                static var titleSaleUpdated: String { ls("groups.expense.success.titleSaleUpdated", comment: "Éxito: se editó una venta de grupo") }
                static var group: String { ls("groups.expense.success.group", comment: "") }
                static var splitLabel: String { ls("groups.expense.success.splitLabel", comment: "") }
                static var participants: String { ls("groups.expense.success.participants", comment: "") }
                static var addAnother: String { ls("groups.expense.success.addAnother", comment: "") }
            }
            static var title: String { ls("groups.expense.title", comment: "") }
            static var editTitle: String { ls("groups.expense.editTitle", comment: "") }
            static var descriptionLabel: String { ls("groups.expense.description", comment: "") }
            static var descriptionPlaceholder: String { ls("groups.expense.descriptionPlaceholder", comment: "") }
            static var noteLabel: String { ls("groups.expense.note", comment: "") }
            static var notePlaceholder: String { ls("groups.expense.notePlaceholder", comment: "") }
            static var category: String { ls("groups.expense.category", comment: "") }
            static var currency: String { ls("groups.expense.currency", comment: "") }
            static var date: String { ls("groups.expense.date", comment: "") }
            static var splitType: String { ls("groups.expense.splitType", comment: "") }
            static var remaining: String { ls("groups.expense.remaining", comment: "") }
            static func remainingAmount(_ amount: String) -> String { String(format: ls("groups.expense.remainingAmount", comment: ""), amount) }
            static var balanced: String { ls("groups.expense.balanced", comment: "") }
            /// UX 2.2 · L13-4: «¿Eliminar «Mercado»?» y su alcance.
            static func deleteTitle(_ name: String) -> String {
                name.trimmingCharacters(in: .whitespaces).isEmpty
                    ? ls("groups.expense.deleteTitleUnnamed", comment: "")
                    : String(format: ls("groups.expense.deleteTitle", comment: ""), name)
            }
            static var deleteMessage: String { ls("groups.expense.deleteMessage", comment: "") }
            /// UX 2.2 · L13-9: la línea sobre «Guardar» con lo que falta.
            static var missingDescription: String { ls("groups.expense.missingDescription", comment: "") }
            static var missingAmount: String { ls("groups.expense.missingAmount", comment: "") }
            static var missingPayer: String { ls("groups.expense.missingPayer", comment: "") }
            static var missingParticipants: String { ls("groups.expense.missingParticipants", comment: "") }
            static var missingSplit: String { ls("groups.expense.missingSplit", comment: "") }
            static var missingAccount: String { ls("groups.expense.missingAccount", comment: "") }
            static var eachPays: String { ls("groups.expense.eachPays", comment: "") }
            /// «Salen S/ 240.00 de tu cuenta y te deben S/ 160.00»: bajo los selectores, cuando pagas tú (registro unificado).
            static func outflowLine(_ paidOut: String, _ owedToYou: String) -> String {
                String(format: ls("groups.expense.outflowLine", comment: ""), paidOut, owedToYou)
            }
            /// «Salen S/ 240.00 de tu cuenta»: lo mismo cuando nadie te debe nada.
            static func outflowLineNoDebt(_ paidOut: String) -> String {
                String(format: ls("groups.expense.outflowLineNoDebt", comment: ""), paidOut)
            }
            /// «Ana te debe S/ 120.00. Cuenta como ingreso cuando te pague.»: una venta con un solo deudor (Grupos B · card 7).
            static func saleLineOne(_ debtor: String, _ owed: String) -> String {
                String(format: ls("groups.expense.saleLineOne", comment: ""), debtor, owed)
            }
            /// «Te deben S/ 120.00. Cuenta como ingreso cuando te paguen.»: una venta con varios deudores.
            static func saleLineMany(_ owed: String) -> String {
                String(format: ls("groups.expense.saleLineMany", comment: ""), owed)
            }
        }

        enum Settlement {
            /// Título de la fila de una liquidación confirmada en el feed del grupo.
            static var entryDescription: String { ls("groups.settlement.entryDescription", comment: "") }
            /// Subtítulo del feed: "%1$@ le pagó a %2$@".
            static func feedRow(_ from: String, _ to: String) -> String {
                String(format: ls("groups.settlement.feedRow", comment: ""), from, to)
            }
            static var title: String { ls("groups.settlement.title", comment: "") }
            static var payTo: String { ls("groups.settlement.payTo", comment: "") }
            static var registerPayment: String { ls("groups.settlement.registerPayment", comment: "") }
            static var confirm: String { ls("groups.settlement.confirm", comment: "") }
            static var reject: String { ls("groups.settlement.reject", comment: "") }
            static var settle: String { ls("groups.settlement.settle", comment: "") }
            static var settleHint: String { ls("groups.settlement.settleHint", comment: "") }
            static var confirmQuestion: String { ls("groups.settlement.confirmQuestion", comment: "") }
            static var rejectQuestion: String { ls("groups.settlement.rejectQuestion", comment: "") }
            /// Eliminar una liquidación CONFIRMADA (menú de la fila en Balances + su diálogo).
            static var deleteAction: String { ls("groups.settlement.deleteAction", comment: "") }
            static var deleteTitle: String { ls("groups.settlement.deleteTitle", comment: "") }
            static var deleteMessage: String { ls("groups.settlement.deleteMessage", comment: "") }
            static var deleteFailed: String { ls("groups.settlement.deleteFailed", comment: "") }
            // A0-Bridge Caso C proactivo
            static var fromAccount: String { ls("groups.settlement.fromAccount", comment: "") }
            static var fromAccountNone: String { ls("groups.settlement.fromAccountNone", comment: "") }
        }

        enum Notifications {
            static var promptTitle: String { ls("groups.notifications.prompt.title", comment: "") }
            static var promptMessage: String { ls("groups.notifications.prompt.message", comment: "") }
            static var promptEnable: String { ls("groups.notifications.prompt.enable", comment: "") }
            /// title de la notif "👋 %@ quiere unirse a %@" — solo recibida por admins.
            static func newPendingRequest(_ name: String, _ groupName: String) -> String {
                String(format: ls("groups.notifications.newPendingRequest", comment: ""), name, groupName)
            }
            /// body de la notif: "Aprueba o rechaza desde Yala."
            static var newPendingRequestBody: String {
                ls("groups.notifications.newPendingRequestBody", comment: "")
            }
        }

        enum Invite {
            static var welcome: String { ls("groups.invite.welcome", comment: "") }
            static func welcomeWithGroup(_ name: String) -> String { String(format: ls("groups.invite.welcomeWithGroup", comment: ""), name) }
            static var subtitle: String { ls("groups.invite.subtitle", comment: "") }
            static var namePlaceholder: String { ls("groups.invite.namePlaceholder", comment: "") }
            static var joinButton: String { ls("groups.invite.joinButton", comment: "") }
            static var ready: String { ls("groups.invite.ready", comment: "") }
            static var goToGroup: String { ls("groups.invite.goToGroup", comment: "") }
            static var waitingApprovalTitle: String { ls("groups.invite.waitingApproval.title", comment: "") }
            /// **No promete ningún aviso, y eso está MEDIDO** (2026-08-12). Decía «Te avisamos cuando esté
            /// listo» y era falso por dos vías independientes: el único push del gateway es un *silent*
            /// `content-available:1` de fan-out disparado SOLO por `/groups/push` (deltas de sync) —los RPC,
            /// donde vive `approve_member`, no hacen fan-out— y además `get_group_push_tokens` EXCLUYE a los
            /// `pendingApproval`, así que ni siquiera recibiría ese.
            ///
            /// Y nombra lo que NO se ve: un endurecimiento del DDL pasó las policies SELECT de
            /// `split_expenses`/`split_shares`/`split_settlements` a `is_group_writer` (solo `active`), así
            /// que mientras espera le llegan el grupo y el roster y CERO contenido financiero. El copy
            /// hablaba de «participar» cuando el hecho es que tampoco VE.
            static var waitingApprovalBody: String { ls("groups.invite.waitingApproval.body", comment: "") }
            static var waitingApprovalBanner: String { ls("groups.invite.waitingApproval.banner", comment: "") }
            static var rejectedTitle: String { ls("groups.invite.rejected.title", comment: "") }
            static var rejectedBody: String { ls("groups.invite.rejected.body", comment: "") }
            static var joiningTitle: String { ls("groups.invite.joining.title", comment: "") }
            static var joiningBody: String { ls("groups.invite.joining.body", comment: "") }
            static var slowTitle: String { ls("groups.invite.slow.title", comment: "") }
            static var slowBody: String { ls("groups.invite.slow.body", comment: "") }
            static var slowContinueButton: String { ls("groups.invite.slow.continueButton", comment: "") }
            static var errorTitle: String { ls("groups.invite.error.title", comment: "") }
            static var errorBody: String { ls("groups.invite.error.body", comment: "") }
            static var errorExitButton: String { ls("groups.invite.error.exitButton", comment: "") }
            static var syncBanner: String { ls("groups.invite.syncBanner", comment: "") }
            static var expiredBanner: String { ls("groups.invite.expired.banner", comment: "") }
        }

        enum Reconnect {
            static var title: String { ls("groups.reconnect.title", comment: "") }
            static var subtitle: String { ls("groups.reconnect.subtitle", comment: "") }
            static func subtitleWithGroup(_ name: String) -> String { String(format: ls("groups.reconnect.subtitleWithGroup", comment: ""), name) }
            /// Fallback nombre genérico cuando el invite link no trae `n=` (ej. CKShare nativo).
            static var fallbackGroupName: String { ls("groups.reconnect.fallbackGroupName", comment: "") }

            // E1 — archived
            static func archivedTitle(_ name: String) -> String { String(format: ls("groups.reconnect.archived.title", comment: ""), name) }
            static var archivedBody: String { ls("groups.reconnect.archived.body", comment: "") }
            static var archivedCta: String { ls("groups.reconnect.archived.cta", comment: "") }

            // E2 — alreadyMember
            static func alreadyMemberTitle(_ name: String) -> String { String(format: ls("groups.reconnect.alreadyMember.title", comment: ""), name) }
            static var alreadyMemberBody: String { ls("groups.reconnect.alreadyMember.body", comment: "") }
            static var alreadyMemberCta: String { ls("groups.reconnect.alreadyMember.cta", comment: "") }

            // E3 — pendingDuplicate
            static func pendingDuplicateTitle(_ name: String) -> String { String(format: ls("groups.reconnect.pendingDuplicate.title", comment: ""), name) }
            static var pendingDuplicateBody: String { ls("groups.reconnect.pendingDuplicate.body", comment: "") }
            static var pendingDuplicateCta: String { ls("groups.reconnect.pendingDuplicate.cta", comment: "") }

            // E4 — rejectedRetry
            static var rejectedRetryTitle: String { ls("groups.reconnect.rejectedRetry.title", comment: "") }
            static var rejectedRetryBody: String { ls("groups.reconnect.rejectedRetry.body", comment: "") }

            // E5 — leftRetry
            static func leftRetryTitle(_ name: String) -> String { String(format: ls("groups.reconnect.leftRetry.title", comment: ""), name) }
            static var leftRetryBody: String { ls("groups.reconnect.leftRetry.body", comment: "") }

            // E6 — removedRetry
            static func removedRetryTitle(_ name: String) -> String { String(format: ls("groups.reconnect.removedRetry.title", comment: ""), name) }
            static var removedRetryBody: String { ls("groups.reconnect.removedRetry.body", comment: "") }

            /// CTA compartido por rejectedRetry / leftRetry / removedRetry: "Volver a pedir".
            static var retryCta: String { ls("groups.reconnect.retryCta", comment: "") }

            // B-16 — override CTA cuando user pre-onboarded llega a modes que normalmente
            // navegan (alreadyMember/pendingDuplicate). MainTabView no está montado en
            // pre-onboarding → CTA dismissea + vuelve al Chooser.
            static var backToStart: String { ls("groups.reconnect.backToStart", comment: "") }

            // FU-02 — deletedForAll (grupo eliminado por owner, irreversible)
            static func deletedForAllTitle(_ name: String) -> String { String(format: ls("groups.reconnect.deletedForAll.title", comment: ""), name) }
            static var deletedForAllBody: String { ls("groups.reconnect.deletedForAll.body", comment: "") }
            static var deletedForAllCta: String { ls("groups.reconnect.deletedForAll.cta", comment: "") }
        }

        enum Activate {
            static var title: String { ls("groups.activate.title", comment: "") }
            static var subtitle: String { ls("groups.activate.subtitle", comment: "") }
            static var accountStep: String { ls("groups.activate.accountStep", comment: "") }
            static var accountName: String { ls("groups.activate.accountName", comment: "") }
            static var notificationStep: String { ls("groups.activate.notificationStep", comment: "") }
            static var notificationMessage: String { ls("groups.activate.notificationMessage", comment: "") }
            static var enableNotifications: String { ls("groups.activate.enableNotifications", comment: "") }
            static var skipNotifications: String { ls("groups.activate.skipNotifications", comment: "") }
            static var done: String { ls("groups.activate.done", comment: "") }
        }

        /// Paso 8 del rediseño de sesiones · «Activar Yala completo» pregunta dónde viven los datos personales.
        enum FullActivation {
            static var chooserTitle: String { ls("groups.fullActivation.chooserTitle", comment: "") }
            static var chooserSubtitle: String { ls("groups.fullActivation.chooserSubtitle", comment: "") }
            /// La card de nube en este contexto: LA MISMA cuenta que ya usa para grupos (decisión de Jürgen).
            static var cloudBody: String { ls("groups.fullActivation.cloudBody", comment: "") }
            static var historyTitle: String { ls("groups.fullActivation.historyTitle", comment: "") }
            static var historyBody: String { ls("groups.fullActivation.historyBody", comment: "") }
            static var historyShow: String { ls("groups.fullActivation.historyShow", comment: "") }
            static var historyKeepInGroups: String { ls("groups.fullActivation.historyKeepInGroups", comment: "") }
            static var historyFootnote: String { ls("groups.fullActivation.historyFootnote", comment: "") }
            static var promoting: String { ls("groups.fullActivation.promoting", comment: "") }
            static var failedTitle: String { ls("groups.fullActivation.failedTitle", comment: "") }
            static var failedBody: String { ls("groups.fullActivation.failedBody", comment: "") }
            static var unavailableBody: String { ls("groups.fullActivation.unavailableBody", comment: "") }
            static var blockedPersonalDataTitle: String { ls("groups.fullActivation.blockedPersonalDataTitle", comment: "") }
            static var blockedPersonalDataBody: String { ls("groups.fullActivation.blockedPersonalDataBody", comment: "") }
            static var blockedBusyTitle: String { ls("groups.fullActivation.blockedBusyTitle", comment: "") }
            static var blockedBusyBody: String { ls("groups.fullActivation.blockedBusyBody", comment: "") }
            static var blockedSessionTitle: String { ls("groups.fullActivation.blockedSessionTitle", comment: "") }
            static var blockedSessionBody: String { ls("groups.fullActivation.blockedSessionBody", comment: "") }
            /// Instalación solo-grupos anterior al paso 5, con el espejo ya adjunto: se reinstala antes.
            static var reinstallTitle: String { ls("groups.fullActivation.reinstallTitle", comment: "") }
            static var reinstallBody: String { ls("groups.fullActivation.reinstallBody", comment: "") }
        }

        // MARK: iCloud Availability Gate (§i.8(c)2 — endurecimiento Grupos-v1)

        enum ICloudGate {
            static var title: String { ls("groups.icloud.gate.title", comment: "") }
            static var message: String { ls("groups.icloud.gate.message", comment: "") }
            static var openSettings: String { ls("groups.icloud.gate.openSettings", comment: "") }
        }

        // MARK: Nudge (GC-09)

        enum Nudge {
            // Titles (static)
            static func title(for nudge: NudgeType) -> String {
                ls("groups.nudge.\(nudge.rawValue).title", comment: "")
            }

            // CTA labels (static)
            static func cta(for nudge: NudgeType) -> String {
                ls("groups.nudge.\(nudge.rawValue).cta", comment: "")
            }

            // Messages (dynamic — some have placeholders)
            static func message(for nudge: NudgeType, context: NudgeTriggerContext) -> String {
                let template = ls("groups.nudge.\(nudge.rawValue).message", comment: "")
                switch nudge {
                case .invitedSpendingInsight:
                    return String(format: template, formattedAmount(context.totalSharedAmount))
                case .invitedPostSettlement:
                    return template
                case .invitedMonthTwo:
                    let pct = context.personalTransactionCount > 0
                        ? Int(Double(context.sharedExpenseCount) / Double(context.sharedExpenseCount + context.personalTransactionCount) * 100)
                        : 100
                    return String(format: template, pct)
                case .invitedSocialProof:
                    return String(format: template, context.groupMemberCount)
                case .dormantNewExpenses:
                    return String(format: template, context.sharedExpenseCount)
                case .sporadicImbalance:
                    return String(format: template, context.sharedExpenseCount, context.personalTransactionCount)
                case .sporadicTrendAlert:
                    return String(format: template, Int(context.monthOverMonthVariation * 100))
                default:
                    return template
                }
            }

            /// Quick format for amounts in nudge messages (no currency symbol — too complex per-user).
            private static func formattedAmount(_ amount: Double) -> String {
                let formatter = NumberFormatter()
                formatter.numberStyle = .decimal
                formatter.maximumFractionDigits = 0
                return formatter.string(from: NSNumber(value: amount)) ?? "\(Int(amount))"
            }
        }

        // MARK: - Groups Onboarding (3 steps informativo, primer tap del tab)

        enum Onboarding {
            // Common
            static var progressLabel: String { ls("groups.onboarding.progressLabel", comment: "") }

            // Step 1 — Hero animado
            static var step1Title: String { ls("groups.onboarding.step1.title", comment: "") }
            static var step1Subtitle: String { ls("groups.onboarding.step1.subtitle", comment: "") }
            static var step1DemoMemberName: String { ls("groups.onboarding.step1.demoMemberName", comment: "") }
            static var step1DemoGroupName: String { ls("groups.onboarding.step1.demoGroupName", comment: "") }
            /// "%1$@ agregó %2$@ al grupo %3$@" — positional para reorder por locale.
            static var step1DemoNotifTemplate: String { ls("groups.onboarding.step1.demoNotifTemplate", comment: "") }
            /// "Saldo: %@" — label inicial del balance demo.
            static var step1DemoBalanceLabelInitial: String { ls("groups.onboarding.step1.demoBalanceLabelInitial", comment: "") }
            /// "Debes %@" — label tras transición (monto positivo abs(value)).
            static var step1DemoBalanceLabelDebt: String { ls("groups.onboarding.step1.demoBalanceLabelDebt", comment: "") }
            /// "%1$@ agregó %2$@ al grupo %3$@. Ahora debes %4$@." — 4 placeholders positional.
            static var step1A11yLabelTemplate: String { ls("groups.onboarding.step1.a11yLabelTemplate", comment: "") }

            // Step 2 — Capabilities
            static var step2Title: String { ls("groups.onboarding.step2.title", comment: "") }
            static var step2Subtitle: String { ls("groups.onboarding.step2.subtitle", comment: "") }
            static var step2Card1Title: String { ls("groups.onboarding.step2.card1.title", comment: "") }
            static var step2Card1Body: String { ls("groups.onboarding.step2.card1.body", comment: "") }
            static var step2Card2Title: String { ls("groups.onboarding.step2.card2.title", comment: "") }
            static var step2Card2Body: String { ls("groups.onboarding.step2.card2.body", comment: "") }
            static var step2Card3Title: String { ls("groups.onboarding.step2.card3.title", comment: "") }
            static var step2Card3Body: String { ls("groups.onboarding.step2.card3.body", comment: "") }
            /// F6 awareness Perfil A: bridge crea TX real automáticamente.
            static var step2BridgeAwareness: String { ls("groups.onboarding.step2.bridgeAwareness", comment: "") }

            // Step 3 — Privacy + CTA
            static var step3CTA: String { ls("groups.onboarding.step3.cta", comment: "") }
            /// A1 (D-A7): CTA de sign-in del cierre. Solo se pinta sin sesión Yala viva
            /// (`GroupsOnboardingLogic.shouldShowSignInCTA`).
            static var step3SignInCTA: String { ls("groups.onboarding.step3.signInCTA", comment: "") }
            /// C2 · la variante del mismo CTA para quien NUNCA tuvo cuenta. «Iniciar sesión» le pide volver
            /// a un sitio donde no ha estado; el hecho es que se le está creando una cuenta de Yala.
            static var step3CreateAccountCTA: String { ls("groups.onboarding.step3.createAccountCTA", comment: "") }
        }
    }

    // MARK: - AI Consent

    // MARK: - AI Settings (Personalization Sheet from Chat)

    enum AISettings {
        static var title: String { ls("aiSettings.title", comment: "") }
        static var toneSection: String { ls("aiSettings.toneSection", comment: "") }
        static var styleSection: String { ls("aiSettings.styleSection", comment: "") }
        static var appliesHint: String { ls("aiSettings.appliesHint", comment: "") }
    }

    // MARK: - AI Privacy (sub-view from Profile > Security)

    enum AIPrivacy {
        static var title: String { ls("aiPrivacy.title", comment: "") }
        static var processingRow: String { ls("aiPrivacy.processingRow", comment: "") }
        static var chatRow: String { ls("aiPrivacy.chatRow", comment: "") }
        static var insightsRow: String { ls("aiPrivacy.insightsRow", comment: "") }
        static var cloudExploreRow: String { ls("aiPrivacy.cloudExploreRow", comment: "") }
        static var revokeConfirmMessage: String { ls("aiPrivacy.revokeConfirmMessage", comment: "") }
        static var revokeConfirmAction: String { ls("aiPrivacy.revokeConfirmAction", comment: "") }
        static var footerHint: String { ls("aiPrivacy.footerHint", comment: "") }
        static var policyLink: String { ls("aiPrivacy.policyLink", comment: "") }
    }

    enum AIConsent {
        static var processingTitle: String { ls("aiConsent.processingTitle", comment: "") }
        static var processingMessage: String { ls("aiConsent.processingMessage", comment: "") }
        /// Botón principal del aviso de voz y foto (UX 2.2 · L4-2). Propio: el «Aceptar y activar» lo comparten el chat y
        /// el resumen inteligente.
        static var processingAccept: String { ls("aiConsent.processingAccept", comment: "Primary button of the voice/photo AI notice") }
        static var insightsTitle: String { ls("aiConsent.insightsTitle", comment: "") }
        static var insightsMessage: String { ls("aiConsent.insightsMessage", comment: "") }
        static var accept: String { ls("aiConsent.accept", comment: "") }
        static var privacyPolicy: String { ls("aiConsent.privacyPolicy", comment: "") }
        static var inlineHintProcessing: String { ls("aiConsent.inlineHintProcessing", comment: "") }
        static var inlineHintInsights: String { ls("aiConsent.inlineHintInsights", comment: "") }
        static var inlineHintBoth: String { ls("aiConsent.inlineHintBoth", comment: "") }
        static var chatTitle: String { ls("aiConsent.chatTitle", comment: "") }
        static var chatMessage: String { ls("aiConsent.chatMessage", comment: "") }
        /// N1: Yala IA con la cuenta en la nube puede consultar más datos (decisión 1A, 2026-10-18).
        static var cloudExploreTitle: String { ls("aiConsent.cloudExploreTitle", comment: "") }
        static var cloudExploreMessage: String { ls("aiConsent.cloudExploreMessage", comment: "") }
        static var inlineHintChat: String { ls("aiConsent.inlineHintChat", comment: "") }
        static var inlineHintMultiple: String { ls("aiConsent.inlineHintMultiple", comment: "") }
    }

    // MARK: - Chat Assistant

    enum Chat {
        static var inputPlaceholder: String { ls("chat.inputPlaceholder", comment: "") }
        static var send: String { ls("chat.send", comment: "") }
        static var emptySubtitle: String { ls("chat.emptySubtitle", comment: "") }
        static var errorTimeout: String { ls("chat.errorTimeout", comment: "") }
        static var errorOffline: String { ls("chat.errorOffline", comment: "") }
        /// Sin conexión, debajo de `errorOffline` al abrir el chat (decisión 42 de 2.3).
        static var offlineBody: String { ls("chat.offline.body", comment: "Yala IA sin conexión: vuelve con internet; mientras, apuntar a mano") }
        static var errorGeneric: String { ls("chat.errorGeneric", comment: "") }
        static var errorNoData: String { ls("chat.errorNoData", comment: "") }
        static var dailyLimitReached: String { ls("chat.dailyLimitReached", comment: "") }
        static func questionsRemaining(_ count: Int) -> String {
            String(format: ls("chat.questionsRemaining", comment: ""), count)
        }
        static var loading: String { ls("chat.loading", comment: "") }
        static var questionTooLong: String { ls("chat.questionTooLong", comment: "") }
        static var contextHint: String { ls("chat.contextHint", comment: "") }

        // MARK: - Yala IA Redesign (Fases 3 & 5)
        static var assistantName: String { ls("chat.assistantName", comment: "") }
        static var greeting: String { ls("chat.greeting", comment: "") }
        static var dailyResetSubtitle: String { ls("chat.dailyResetSubtitle", comment: "") }
        static var disclaimer: String { ls("chat.disclaimer", comment: "") }
        static var daySeparatorToday: String { ls("chat.daySeparatorToday", comment: "") }
        static var topicsButton: String { ls("chat.topicsButton", comment: "") }
        static var errorTranscription: String { ls("chat.errorTranscription", comment: "") }
        static var errorMicPermission: String { ls("chat.errorMicPermission", comment: "") }
        static var resetContext: String { ls("chat.resetContext", comment: "") }
        static var listening: String { ls("chat.listening", comment: "") }
        static var transcribing: String { ls("chat.transcribing", comment: "") }
        static var voiceHint: String { ls("chat.voice.hint", comment: "") }
        static var voiceTranscribingHint: String { ls("chat.voice.transcribingHint", comment: "") }
        static func voiceRecorded(_ duration: String) -> String { String(format: ls("chat.voice.recorded", comment: ""), duration) }
        static var preparingAI: String { ls("chat.preparingAI", comment: "") }
        static var noVoiceDetected: String { ls("chat.noVoiceDetected", comment: "") }
        static var unavailable: String { ls("chat.unavailable", comment: "") }
        static var retry: String { ls("chat.retry", comment: "") }

        enum Topics {
            static var title: String { ls("chat.topics.title", comment: "") }
        }

        // Chat → Registrar transacciones (incremento Yala IA Registrar)
        enum Draft {
            static var chipExpense: String { ls("chat.draft.chipExpense", comment: "") }
            static var chipIncome: String { ls("chat.draft.chipIncome", comment: "") }
            static var amountPlaceholder: String { ls("chat.draft.amountPlaceholder", comment: "") }
            static var accountLabel: String { ls("chat.draft.accountLabel", comment: "") }
            static var subcategoryLabel: String { ls("chat.draft.subcategoryLabel", comment: "") }
            static var dateLabel: String { ls("chat.draft.dateLabel", comment: "") }
            static var noteLabel: String { ls("chat.draft.noteLabel", comment: "") }
            static var tagsLabel: String { ls("chat.draft.tagsLabel", comment: "") }
            static var tagsNone: String { ls("chat.draft.tagsNone", comment: "") }
            static var savedBadge: String { ls("chat.draft.savedBadge", comment: "") }
            static var discardedBadge: String { ls("chat.draft.discardedBadge", comment: "") }
            static var discardButton: String { ls("chat.draft.discardButton", comment: "") }
            static var saveFailedGeneric: String { ls("chat.draft.saveFailedGeneric", comment: "") }
            static var saveFailedAccount: String { ls("chat.draft.saveFailedAccount", comment: "") }
            static var saveFailedSubcategory: String { ls("chat.draft.saveFailedSubcategory", comment: "") }
            static var saveFailedAmount: String { ls("chat.draft.saveFailedAmount", comment: "") }
            static var viewRecordsButton: String { ls("chat.draft.viewRecordsButton", comment: "") }
            static var selectAccount: String { ls("chat.draft.selectAccount", comment: "") }
            static var selectSubcategory: String { ls("chat.draft.selectSubcategory", comment: "") }
            static var saveButton: String { ls("chat.draft.saveButton", comment: "") }
            static var detailsButton: String { ls("chat.draft.detailsButton", comment: "") }
            static var detailsTitle: String { ls("chat.draft.detailsTitle", comment: "") }
            static var openFullForm: String { ls("chat.draft.openFullForm", comment: "") }
            static var missingSubcategory: String { ls("chat.draft.missingSubcategory", comment: "") }
            static var missingAccount: String { ls("chat.draft.missingAccount", comment: "") }
            static var missingAmount: String { ls("chat.draft.missingAmount", comment: "") }
            static var addTag: String { ls("chat.draft.addTag", comment: "") }
            static var failedSavingLine: String { ls("chat.draft.failedSavingLine", comment: "") }
            static var retryButton: String { ls("chat.draft.retryButton", comment: "") }
            static var noAccountsBlocking: String { ls("chat.draft.noAccountsBlocking", comment: "") }
            static var ambiguousCanned: String { ls("chat.draft.ambiguousCanned", comment: "") }
            static var ambiguousChipRegister: String { ls("chat.draft.ambiguousChipRegister", comment: "") }
            static var ambiguousChipAsk: String { ls("chat.draft.ambiguousChipAsk", comment: "") }
            static var confirmRegisterSingular: String { ls("chat.draft.confirmRegisterSingular", comment: "") }
            static var confirmRegisterPlural: String { ls("chat.draft.confirmRegisterPlural", comment: "") }
            static func overflowFormat(_ detected: Int, _ kept: Int) -> String {
                String(format: ls("chat.draft.overflowFormat", comment: ""), detected, kept)
            }
        }
    }

    // MARK: - Accessibility

    enum Accessibility {
        static var closeMenu: String { ls("accessibility.closeMenu", comment: "") }
        static var newRecord: String { ls("accessibility.newRecord", comment: "") }
        static var filters: String { ls("accessibility.filters", comment: "") }
        static var clearFilters: String { ls("accessibility.clearFilters", comment: "") }
        static var cancelRecording: String { ls("accessibility.cancelRecording", comment: "") }
        static var stopRecording: String { ls("accessibility.stopRecording", comment: "") }
        static var discardRecording: String { ls("accessibility.discardRecording", comment: "") }
        static var startRecording: String { ls("accessibility.startRecording", comment: "") }
        static var cancelPreview: String { ls("accessibility.cancelPreview", comment: "") }
        static var cancelProcessing: String { ls("accessibility.cancelProcessing", comment: "") }
        static var cashFlowChart: String { ls("accessibility.cashFlowChart", comment: "") }
        static var categoryPieChart: String { ls("accessibility.categoryPieChart", comment: "") }
        static var subcategoryPieChart: String { ls("accessibility.subcategoryPieChart", comment: "") }
        static var tagPieChart: String { ls("accessibility.tagPieChart", comment: "") }
        static var widgetFixed: String { ls("accessibility.widgetFixed", comment: "") }
        static var favoriteTemplates: String { ls("accessibility.favoriteTemplates", comment: "") }
        static var exceeded: String { ls("accessibility.exceeded", comment: "") }
        static var inbox: String { ls("accessibility.inbox", comment: "") }
        static var previousPeriod: String { ls("accessibility.previousPeriod", comment: "") }
        static var nextPeriod: String { ls("accessibility.nextPeriod", comment: "") }
        static var expand: String { ls("accessibility.expand", comment: "") }
        static var collapse: String { ls("accessibility.collapse", comment: "") }
        static var widgetPreferences: String { ls("accessibility.widgetPreferences", comment: "") }
        static var sectionsConfig: String { ls("accessibility.sectionsConfig", comment: "Opens the Panel sections config sheet") }
        static func toggleSection(_ name: String) -> String { String(format: ls("accessibility.toggleSection %@", comment: "Accessibility label for the per-section visibility toggle"), name) }
        static func sectionPrefsButton(_ name: String) -> String { String(format: ls("accessibility.sectionPrefsButton %@", comment: "Accessibility label for the per-section preferences gear button (P20-03)"), name) }
        static var createAccountFirst: String { ls("accessibility.createAccountFirst", comment: "") }
        static var removeFilter: String { ls("accessibility.removeFilter", comment: "") }
        static var viewDetails: String { ls("accessibility.viewDetails", comment: "") }
        static var viewAllRecords: String { ls("accessibility.viewAllRecords", comment: "") }
        static var viewAllCategories: String { ls("accessibility.viewAllCategories", comment: "") }
        static var deleteSubcategory: String { ls("accessibility.deleteSubcategory", comment: "") }
        static var deleteCategory: String { ls("accessibility.deleteCategory", comment: "") }
        static var deleteTag: String { ls("accessibility.deleteTag", comment: "") }
        static var processAudio: String { ls("accessibility.processAudio", comment: "") }
        static var exchangeRateChart: String { ls("accessibility.exchangeRateChart", comment: "") }
        static var periodComparison: String { ls("accessibility.periodComparison", comment: "") }
        static var needTrend: String { ls("accessibility.needTrend", comment: "") }
        static var noData: String { ls("accessibility.noData", comment: "") }
        static var completeFormHint: String { ls("accessibility.completeFormHint", comment: "") }
        static var completeSelectionHint: String { ls("accessibility.completeSelectionHint", comment: "") }
        static func periodComparisonValue(_ count: Int) -> String { String(format: ls("accessibility.periodComparisonValue %d", comment: ""), count) }
        static func trendChart(_ type: String) -> String { String(format: ls("accessibility.trendChart %@", comment: ""), type) }
        static func dataPoints(_ count: Int) -> String { String(format: ls("accessibility.dataPoints %d", comment: ""), count) }
        static func categoriesCount(_ count: Int, _ total: String) -> String { String(format: ls("accessibility.categoriesCount %d %@", comment: ""), count, total) }
        static func subcategoriesCount(_ count: Int, _ total: String) -> String { String(format: ls("accessibility.subcategoriesCount %d %@", comment: ""), count, total) }
        static func tagsCount(_ count: Int, _ total: String) -> String { String(format: ls("accessibility.tagsCount %d %@", comment: ""), count, total) }
        static func periodsCount(_ count: Int) -> String { String(format: ls("accessibility.periodsCount %d", comment: ""), count) }
        static func currenciesCount(_ count: Int) -> String { String(format: ls("accessibility.currenciesCount %d", comment: ""), count) }
        static func cashFlowSummary(income: String, expense: String) -> String { String(format: ls("accessibility.cashFlowSummary %@ %@", comment: ""), income, expense) }

        /// Lo que VoiceOver dice de una gráfica: la conclusión con cifras (decisión 26 de la revisión 2.3, V1) y los
        /// nombres de los ejes de la descripción de gráficas de iOS (V2). Las arma `ChartSpokenSummary`.
        enum Chart {
            static func single(_ date: String, _ amount: String) -> String { String(format: ls("accessibility.chart.single %@ %@", comment: ""), date, amount) }
            static func trendRose(_ range: String, _ from: String, _ to: String) -> String { String(format: ls("accessibility.chart.trendRose %@ %@ %@", comment: ""), range, from, to) }
            static func trendFell(_ range: String, _ from: String, _ to: String) -> String { String(format: ls("accessibility.chart.trendFell %@ %@ %@", comment: ""), range, from, to) }
            static func trendFlat(_ range: String, _ amount: String) -> String { String(format: ls("accessibility.chart.trendFlat %@ %@", comment: ""), range, amount) }
            static func highest(_ amount: String, _ date: String) -> String { String(format: ls("accessibility.chart.highest %@ %@", comment: ""), amount, date) }
            static func lowest(_ amount: String, _ date: String) -> String { String(format: ls("accessibility.chart.lowest %@ %@", comment: ""), amount, date) }
            static func comparisonMore(_ now: String, _ gap: String, _ before: String) -> String { String(format: ls("accessibility.chart.comparisonMore %@ %@ %@", comment: ""), now, gap, before) }
            static func comparisonLess(_ now: String, _ gap: String, _ before: String) -> String { String(format: ls("accessibility.chart.comparisonLess %@ %@ %@", comment: ""), now, gap, before) }
            static func comparisonSame(_ now: String) -> String { String(format: ls("accessibility.chart.comparisonSame %@", comment: ""), now) }
            static func comparisonNoPrevious(_ now: String) -> String { String(format: ls("accessibility.chart.comparisonNoPrevious %@", comment: ""), now) }
            static func rest(_ share: String) -> String { String(format: ls("accessibility.chart.rest %@", comment: ""), share) }
            static func parts(_ total: String, _ list: String) -> String { String(format: ls("accessibility.chart.parts %@ %@", comment: ""), total, list) }
            static func cashFlowNet(_ totals: String, _ label: String, _ amount: String) -> String { String(format: ls("accessibility.chart.cashFlowNet %@ %@ %@", comment: ""), totals, label, amount) }
            static func weekdayTop(_ day: String, _ amount: String) -> String { String(format: ls("accessibility.chart.weekdayTop %@ %@", comment: ""), day, amount) }
            static func weekdayLow(_ day: String, _ amount: String) -> String { String(format: ls("accessibility.chart.weekdayLow %@ %@", comment: ""), day, amount) }
            static var weekdayTitle: String { ls("accessibility.chart.weekdayTitle", comment: "") }
            static var axisDate: String { ls("accessibility.chart.axisDate", comment: "") }
            static var axisAmount: String { ls("accessibility.chart.axisAmount", comment: "") }
            static var axisCategory: String { ls("accessibility.chart.axisCategory", comment: "") }
            static var axisWeekday: String { ls("accessibility.chart.axisWeekday", comment: "") }
        }
        static var selectAtLeastOneDraft: String { ls("accessibility.selectAtLeastOneDraft", comment: "") }
        static var approveCompleteHint: String { ls("accessibility.approveCompleteHint", comment: "") }
        static var updatingExchangeRates: String { ls("accessibility.updatingExchangeRates", comment: "") }
        static var authenticating: String { ls("accessibility.authenticating", comment: "") }
        static var showMoreSubcategories: String { ls("accessibility.showMoreSubcategories", comment: "") }
        static var subscriptionToggle: String { ls("accessibility.subscriptionToggle", comment: "") }
        static var skipSync: String { ls("accessibility.skipSync", comment: "") }
        static var tabLimitReached: String { ls("accessibility.tabLimitReached", comment: "") }
        static var noTransactionsToExport: String { ls("accessibility.noTransactionsToExport", comment: "") }
        /// D6 (§3.3.6): "Exportar datos" deshabilitada en solo-grupos sin grupos activos.
        static var noGroupsToExport: String { ls("accessibility.noGroupsToExport", comment: "") }
        static var editAccount: String { ls("accessibility.editAccount", comment: "") }
        static func pageIndicator(_ current: Int, _ total: Int) -> String { String(format: ls("accessibility.pageIndicator %d %d", comment: ""), current, total) }
        static func accountRow(_ name: String, _ currency: String) -> String { String(format: ls("accessibility.accountRow %@ %@", comment: ""), name, currency) }
        static func budgetRow(_ name: String, _ percent: Int, _ spent: String, _ limit: String) -> String { String(format: ls("accessibility.budgetRow %@ %d %@ %@", comment: ""), name, percent, spent, limit) }
        static func searchResultRow(_ note: String, _ amount: String, _ category: String) -> String { String(format: ls("accessibility.searchResultRow %@ %@ %@", comment: ""), note, amount, category) }
        static var regeneratingInsights: String { ls("accessibility.regeneratingInsights", comment: "") }
        static var completeCalculation: String { ls("accessibility.completeCalculation", comment: "") }
        static var noDraftsToApprove: String { ls("accessibility.noDraftsToApprove", comment: "") }
        static var categoriesLocked: String { ls("accessibility.categoriesLocked", comment: "") }
        static var systemMonochromeIcons: String { ls("accessibility.systemMonochromeIcons", comment: "") }
        static var maxCurrenciesSelected: String { ls("accessibility.maxCurrenciesSelected", comment: "") }
        static var invalidThreshold: String { ls("accessibility.invalidThreshold", comment: "") }
        static var filterScheduledAll: String { ls("accessibility.filterScheduledAll", comment: "") }
        static var filterScheduledRecurring: String { ls("accessibility.filterScheduledRecurring", comment: "") }
        static var filterScheduledSubscriptions: String { ls("accessibility.filterScheduledSubscriptions", comment: "") }
        static func calendarDay(_ day: Int) -> String { String(format: ls("accessibility.calendarDay %d", comment: ""), day) }
        static func recentRecord(_ note: String, _ amount: String, _ time: String) -> String { String(format: ls("accessibility.recentRecord %@ %@ %@", comment: ""), note, amount, time) }
        static var sourceAmount: String { ls("accessibility.sourceAmount", comment: "") }
        static var destinationAmount: String { ls("accessibility.destinationAmount", comment: "") }
        static var exchangeRate: String { ls("accessibility.exchangeRate", comment: "") }
        static func draftRow(_ note: String, _ amount: String, _ status: String) -> String { String(format: ls("accessibility.draftRow %@ %@ %@", comment: ""), note, amount, status) }
        static var metricBalance: String { ls("accessibility.metricBalance", comment: "") }
        static var metricIncome: String { ls("accessibility.metricIncome", comment: "") }
        static var metricExpense: String { ls("accessibility.metricExpense", comment: "") }
        static func colorOption(_ name: String) -> String { String(format: ls("accessibility.colorOption %@", comment: ""), name) }
        static var close: String { ls("accessibility.close", comment: "") }
        static var dismiss: String { ls("accessibility.dismiss", comment: "") }
        static var remove: String { ls("accessibility.remove", comment: "") }
        static var clearSelection: String { ls("accessibility.clearSelection", comment: "") }
        static var selectColor: String { ls("accessibility.selectColor", comment: "") }
        static var newBudget: String { ls("accessibility.newBudget", comment: "") }
        static var newPayment: String { ls("accessibility.newPayment", comment: "") }
        static var importingHint: String { ls("accessibility.importingHint", comment: "") }
        static func variationIncrease(_ value: String) -> String { String(format: ls("accessibility.variationIncrease %@", comment: ""), value) }
        /// Un cambio que redondea a cero (UX 2.2 · L18-4): «Sin cambio», no «Aumento +0 %».
        static var variationNoChange: String { ls("accessibility.variationNoChange", comment: "") }
        static func variationDecrease(_ value: String) -> String { String(format: ls("accessibility.variationDecrease %@", comment: ""), value) }
        static var processing: String { ls("accessibility.processing", comment: "") }
        static func removeTab(_ name: String) -> String { String(format: ls("accessibility.removeTab %@", comment: ""), name) }
        static var selectAtLeastOneColumn: String { ls("accessibility.selectAtLeastOneColumn", comment: "") }
        static var completeRequiredFilters: String { ls("accessibility.completeRequiredFilters", comment: "") }
        static var exportingHint: String { ls("accessibility.exportingHint", comment: "") }
        static var assignAllCurrencies: String { ls("accessibility.assignAllCurrencies", comment: "") }
        static var fillRequiredFields: String { ls("accessibility.fillRequiredFields", comment: "") }
        static var noTransactions: String { ls("accessibility.noTransactions", comment: "") }
        static var selectDraftsFirst: String { ls("accessibility.selectDraftsFirst", comment: "") }
        static var proFeature: String { ls("accessibility.proFeature", comment: "") }
        static var noActiveAccounts: String { ls("accessibility.noActiveAccounts", comment: "") }
        static var noInactiveBudgets: String { ls("accessibility.noInactiveBudgets", comment: "") }
        static var profile: String { ls("accessibility.profile", comment: "") }
    }

    // MARK: - Search

    enum Search {
        static var noResults: String { ls("search.noResults", comment: "") }
        static var tryAnotherTerm: String { ls("search.tryAnotherTerm", comment: "") }
        /// Plural en el `.stringsdict` («1 resultado»).
        static func resultsCount(_ count: Int) -> String { String(format: ls("search.resultsCount", comment: ""), count) }

        enum Filter {
            static var all: String { ls("search.filter.all", comment: "") }
            static var note: String { ls("search.filter.note", comment: "") }
            static var category: String { ls("search.filter.category", comment: "") }
            static var subcategory: String { ls("search.filter.subcategory", comment: "") }
            static var account: String { ls("search.filter.account", comment: "") }
            static var need: String { ls("search.filter.need", comment: "") }
            static var tag: String { ls("search.filter.tag", comment: "") }
        }
    }

    // MARK: - Date Helpers

    enum Date {
        static var today: String { ls("date.today", comment: "") }
        static var yesterday: String { ls("date.yesterday", comment: "") }

        static func weekOf(_ date: String) -> String {
            String(format: ls("date.weekOf %@", comment: ""), date)
        }
    }

    // MARK: - Exchange Rate

    enum ExchangeRate {
        static var title: String { ls("exchangeRate.title", comment: "") }
        static var updated: String { ls("exchangeRate.updated", comment: "") }
        static var loadError: String { ls("exchangeRate.loadError", comment: "") }
        static var noSecondaryCurrenciesHint: String {
            ls("exchangeRate.noSecondaryCurrenciesHint", comment: "")
        }
        static var noSecondaryCurrenciesPath: String {
            ls("exchangeRate.noSecondaryCurrenciesPath", comment: "")
        }
    }

    // MARK: - Currency Names

    enum Currency {
        // Latinoamérica
        static var pen: String { ls("currency.pen", comment: "") }
        static var usd: String { ls("currency.usd", comment: "") }
        static var mxn: String { ls("currency.mxn", comment: "") }
        static var cop: String { ls("currency.cop", comment: "") }
        static var brl: String { ls("currency.brl", comment: "") }
        static var ars: String { ls("currency.ars", comment: "") }
        static var clp: String { ls("currency.clp", comment: "") }
        static var uyu: String { ls("currency.uyu", comment: "") }
        static var bob: String { ls("currency.bob", comment: "") }
        static var pyg: String { ls("currency.pyg", comment: "") }
        static var crc: String { ls("currency.crc", comment: "") }
        static var gtq: String { ls("currency.gtq", comment: "") }
        static var hnl: String { ls("currency.hnl", comment: "") }
        static var nio: String { ls("currency.nio", comment: "") }
        static var pab: String { ls("currency.pab", comment: "") }
        static var dop: String { ls("currency.dop", comment: "") }
        // Europa
        static var eur: String { ls("currency.eur", comment: "") }
        static var gbp: String { ls("currency.gbp", comment: "") }
        static var chf: String { ls("currency.chf", comment: "") }
        static var sek: String { ls("currency.sek", comment: "") }
        static var nok: String { ls("currency.nok", comment: "") }
        static var dkk: String { ls("currency.dkk", comment: "") }
        static var pln: String { ls("currency.pln", comment: "") }
        static var czk: String { ls("currency.czk", comment: "") }
        static var huf: String { ls("currency.huf", comment: "") }
        static var ron: String { ls("currency.ron", comment: "") }
        static var rub: String { ls("currency.rub", comment: "") }
        static var uah: String { ls("currency.uah", comment: "") }
        static var `try`: String { ls("currency.try", comment: "") }
        // Asia
        static var jpy: String { ls("currency.jpy", comment: "") }
        static var cny: String { ls("currency.cny", comment: "") }
        static var krw: String { ls("currency.krw", comment: "") }
        static var inr: String { ls("currency.inr", comment: "") }
        static var idr: String { ls("currency.idr", comment: "") }
        static var php: String { ls("currency.php", comment: "") }
        static var thb: String { ls("currency.thb", comment: "") }
        static var myr: String { ls("currency.myr", comment: "") }
        static var sgd: String { ls("currency.sgd", comment: "") }
        static var hkd: String { ls("currency.hkd", comment: "") }
        static var twd: String { ls("currency.twd", comment: "") }
        static var vnd: String { ls("currency.vnd", comment: "") }
        // Oceanía
        static var aud: String { ls("currency.aud", comment: "") }
        static var nzd: String { ls("currency.nzd", comment: "") }
        // Medio Oriente
        static var aed: String { ls("currency.aed", comment: "") }
        static var sar: String { ls("currency.sar", comment: "") }
        static var ils: String { ls("currency.ils", comment: "") }
        static var qar: String { ls("currency.qar", comment: "") }
        static var kwd: String { ls("currency.kwd", comment: "") }
        // África
        static var zar: String { ls("currency.zar", comment: "") }
        static var egp: String { ls("currency.egp", comment: "") }
        static var ngn: String { ls("currency.ngn", comment: "") }
        static var kes: String { ls("currency.kes", comment: "") }
        static var mad: String { ls("currency.mad", comment: "") }
        // Norteamérica
        static var cad: String { ls("currency.cad", comment: "") }

        /// Nombres cortos en plural (sin país) para ejemplos de voz
        enum Plural {
            // Latinoamérica
            static var pen: String { ls("currency.plural.pen", comment: "") }
            static var usd: String { ls("currency.plural.usd", comment: "") }
            static var mxn: String { ls("currency.plural.mxn", comment: "") }
            static var cop: String { ls("currency.plural.cop", comment: "") }
            static var brl: String { ls("currency.plural.brl", comment: "") }
            static var ars: String { ls("currency.plural.ars", comment: "") }
            static var clp: String { ls("currency.plural.clp", comment: "") }
            static var uyu: String { ls("currency.plural.uyu", comment: "") }
            static var bob: String { ls("currency.plural.bob", comment: "") }
            static var pyg: String { ls("currency.plural.pyg", comment: "") }
            static var crc: String { ls("currency.plural.crc", comment: "") }
            static var gtq: String { ls("currency.plural.gtq", comment: "") }
            static var hnl: String { ls("currency.plural.hnl", comment: "") }
            static var nio: String { ls("currency.plural.nio", comment: "") }
            static var pab: String { ls("currency.plural.pab", comment: "") }
            static var dop: String { ls("currency.plural.dop", comment: "") }
            // Europa
            static var eur: String { ls("currency.plural.eur", comment: "") }
            static var gbp: String { ls("currency.plural.gbp", comment: "") }
            static var chf: String { ls("currency.plural.chf", comment: "") }
            static var sek: String { ls("currency.plural.sek", comment: "") }
            static var nok: String { ls("currency.plural.nok", comment: "") }
            static var dkk: String { ls("currency.plural.dkk", comment: "") }
            static var pln: String { ls("currency.plural.pln", comment: "") }
            static var czk: String { ls("currency.plural.czk", comment: "") }
            static var huf: String { ls("currency.plural.huf", comment: "") }
            static var ron: String { ls("currency.plural.ron", comment: "") }
            static var rub: String { ls("currency.plural.rub", comment: "") }
            static var uah: String { ls("currency.plural.uah", comment: "") }
            static var `try`: String { ls("currency.plural.try", comment: "") }
            // Asia
            static var jpy: String { ls("currency.plural.jpy", comment: "") }
            static var cny: String { ls("currency.plural.cny", comment: "") }
            static var krw: String { ls("currency.plural.krw", comment: "") }
            static var inr: String { ls("currency.plural.inr", comment: "") }
            static var idr: String { ls("currency.plural.idr", comment: "") }
            static var php: String { ls("currency.plural.php", comment: "") }
            static var thb: String { ls("currency.plural.thb", comment: "") }
            static var myr: String { ls("currency.plural.myr", comment: "") }
            static var sgd: String { ls("currency.plural.sgd", comment: "") }
            static var hkd: String { ls("currency.plural.hkd", comment: "") }
            static var twd: String { ls("currency.plural.twd", comment: "") }
            static var vnd: String { ls("currency.plural.vnd", comment: "") }
            // Oceanía
            static var aud: String { ls("currency.plural.aud", comment: "") }
            static var nzd: String { ls("currency.plural.nzd", comment: "") }
            // Medio Oriente
            static var aed: String { ls("currency.plural.aed", comment: "") }
            static var sar: String { ls("currency.plural.sar", comment: "") }
            static var ils: String { ls("currency.plural.ils", comment: "") }
            static var qar: String { ls("currency.plural.qar", comment: "") }
            static var kwd: String { ls("currency.plural.kwd", comment: "") }
            // África
            static var zar: String { ls("currency.plural.zar", comment: "") }
            static var egp: String { ls("currency.plural.egp", comment: "") }
            static var ngn: String { ls("currency.plural.ngn", comment: "") }
            static var kes: String { ls("currency.plural.kes", comment: "") }
            static var mad: String { ls("currency.plural.mad", comment: "") }
            // Norteamérica
            static var cad: String { ls("currency.plural.cad", comment: "") }
        }
    }

    // MARK: - Continents

    enum Continent {
        static var latinAmerica: String { ls("continent.latinAmerica", comment: "") }
        static var europe: String { ls("continent.europe", comment: "") }
        static var asia: String { ls("continent.asia", comment: "") }
        static var oceania: String { ls("continent.oceania", comment: "") }
        static var middleEast: String { ls("continent.middleEast", comment: "") }
        static var africa: String { ls("continent.africa", comment: "") }
        static var northAmerica: String { ls("continent.northAmerica", comment: "") }
    }

    // MARK: - Empty States

    enum Empty {
        static var noData: String { ls("empty.noData", comment: "") }
        static var noTransactions: String { ls("empty.noTransactions", comment: "") }
        static var noFavorites: String { ls("empty.noFavorites", comment: "") }
        static var noTags: String { ls("empty.noTags", comment: "") }
        static var noAccounts: String { ls("empty.noAccounts", comment: "") }
        static var noCategories: String { ls("empty.noCategories", comment: "") }
        static var categoriesDescription: String {
            ls("empty.categoriesDescription", comment: "")
        }
        static var noSubcategories: String {
            ls("empty.noSubcategories", comment: "")
        }
        static var noExpenses: String { ls("empty.noExpenses", comment: "") }
        static var tagsDescription: String {
            ls("empty.tagsDescription", comment: "")
        }
        static var accountsDescription: String {
            ls("empty.accountsDescription", comment: "")
        }
        static var activateCategoriesTitle: String {
            ls("empty.activateCategoriesTitle", comment: "")
        }
        static var activateCategoriesMessage: String {
            ls("empty.activateCategoriesMessage", comment: "")
        }
        static var activateCategoriesAction: String {
            ls("empty.activateCategoriesAction", comment: "")
        }
    }

    // MARK: - Transaction

    enum Transaction {
        static var new: String { ls("transaction.new", comment: "") }
        static var edit: String { ls("transaction.edit", comment: "") }
        static var newTransaction: String {
            ls("transaction.newTransaction", comment: "")
        }
        static var editTransaction: String {
            ls("transaction.editTransaction", comment: "")
        }
        static var type: String { ls("transaction.type", comment: "") }
        static var amount: String { ls("transaction.amount", comment: "") }
        static var description: String { ls("transaction.description", comment: "") }
        /// Rótulo de VoiceOver de la fila de sugerencias de descripción (card y6du, 2.3).
        static var descriptionSuggestions: String { ls("transaction.descriptionSuggestions", comment: "") }
        static var descriptionHint: String {
            ls("transaction.descriptionHint", comment: "")
        }
        static var note: String { ls("transaction.note", comment: "") }
        static var notePlaceholder: String {
            ls("transaction.notePlaceholder", comment: "")
        }
        static var date: String { ls("transaction.date", comment: "") }
        static var tags: String { ls("transaction.tags", comment: "") }
        static var addTags: String { ls("transaction.addTags", comment: "") }
        static var category: String { ls("transaction.category", comment: "") }
        static var subcategory: String { ls("transaction.subcategory", comment: "") }
        static var select: String { ls("transaction.select", comment: "") }
        static var total: String { ls("transaction.total", comment: "") }
        static var income: String { ls("transaction.income", comment: "") }
        static var expense: String { ls("transaction.expense", comment: "") }
        static var transfer: String { ls("transaction.transfer", comment: "") }
        static var origin: String { ls("transaction.origin", comment: "") }
        static var destination: String { ls("transaction.destination", comment: "") }
        static var sourceAccount: String {
            ls("transaction.sourceAccount", comment: "")
        }
        static var destinationAccount: String {
            ls("transaction.destinationAccount", comment: "")
        }
        static var account: String { ls("transaction.account", comment: "") }
        /// Caption abreviado del tipo de cambio bajo el monto convertido ("TC: 3.7500")
        static func exchangeRateShort(_ rate: String) -> String {
            String(format: ls("transaction.exchangeRateShort %@", comment: ""), rate)
        }
        static var exchangeRate: String {
            ls("transaction.exchangeRate", comment: "")
        }
        /// Fila «Tipo de cambio» del detalle cuando la conversión no se escribió y no hay tasa de la fecha
        /// del registro: sustituye al importe, que nunca se pinta como 0.
        static var exchangeRateMissingForDay: String {
            ls("transaction.exchangeRateMissingForDay", comment: "")
        }
        static var willReceive: String { ls("transaction.willReceive", comment: "") }
        static var createAnother: String {
            ls("transaction.createAnother", comment: "")
        }
        static var recents: String { ls("transaction.recents", comment: "") }
        static var successTitle: String {
            ls("transaction.successTitle", comment: "")
        }

        enum TransactionType {
            static var expense: String {
                ls("transaction.type.expense", comment: "")
            }
            static var income: String {
                ls("transaction.type.income", comment: "")
            }
            static var transfer: String {
                ls("transaction.type.transfer", comment: "")
            }
        }
    }

    // MARK: - Movimientos sin cuenta

    /// El aviso del Panel y la hoja «Movimientos sin cuenta» (card `tablero-los-movimientos-que-quedaron-sin-cuenta-sovw`).
    enum OrphanedRecords {
        static var title: String { ls("orphanedRecords.title", comment: "") }
        static var bannerTitle: String { title }
        static var bannerMessage: String { ls("orphanedRecords.bannerMessage", comment: "") }
        static var bannerAction: String { ls("orphanedRecords.bannerAction", comment: "") }
        static var intro: String { ls("orphanedRecords.intro", comment: "") }
        static var listHeader: String { ls("orphanedRecords.listHeader", comment: "") }
        static func moreNote(_ count: Int) -> String {
            String(format: ls("orphanedRecords.moreNote", comment: ""), count)
        }
        static var noDestination: String { ls("orphanedRecords.noDestination", comment: "") }
        static var keptCurrencyNote: String { ls("orphanedRecords.keptCurrencyNote", comment: "") }
        static var groupKeptCurrencyNote: String { ls("orphanedRecords.groupKeptCurrencyNote", comment: "") }
        static func convertNote(_ to: String) -> String {
            String(format: ls("orphanedRecords.convertNote", comment: ""), to)
        }
        static func collapsedNote(_ destination: String) -> String {
            String(format: ls("orphanedRecords.collapsedNote", comment: ""), destination)
        }
        static func moveAction(_ destination: String) -> String {
            String(format: ls("orphanedRecords.moveAction", comment: ""), destination)
        }
        static var moveActionGeneric: String { ls("orphanedRecords.moveActionGeneric", comment: "") }
        static var working: String { ls("orphanedRecords.working", comment: "") }
        static var failedTitle: String { ls("orphanedRecords.failedTitle", comment: "") }
        static var failedUnreadable: String { ls("orphanedRecords.failedUnreadable", comment: "") }
        static var failedChanged: String { ls("orphanedRecords.failedChanged", comment: "") }
        static var untitled: String { ls("orphanedRecords.untitled", comment: "") }
    }

    // MARK: - Account

    enum Account {
        static var new: String { ls("account.new", comment: "") }
        static var edit: String { ls("account.edit", comment: "") }
        static var configure: String { ls("account.configure", comment: "") }
        static var name: String { ls("account.name", comment: "") }
        static var accountName: String { ls("account.accountName", comment: "") }
        static var accountNumber: String { ls("account.accountNumber", comment: "") }
        static var type: String { ls("account.type", comment: "") }
        static var currency: String { ls("account.currency", comment: "") }
        static var balance: String { ls("account.balance", comment: "") }
        static var initialBalance: String {
            ls("account.initialBalance", comment: "")
        }
        static var sign: String { ls("account.sign", comment: "") }
        static var positive: String { ls("account.positive", comment: "") }
        static var negative: String { ls("account.negative", comment: "") }
        static var adjustment: String { ls("account.adjustment", comment: "") }

        enum Sign {
            static var inFavor: String { ls("account.sign.inFavor", comment: "") }
            static var consumed: String { ls("account.sign.consumed", comment: "") }
        }

        // MARK: - System Account (A0-Bridge)

        enum System {
            /// "Grupos %@" — nombre de cuenta virtual sistema con currency code (ej: "Grupos PEN").
            /// Format string para String(format:_:).
            static var groups: String { ls("account.system.groups", comment: "") }
            /// "Sistema" — badge/etiqueta para distinguir cuentas sistema.
            static var badge: String { ls("account.system.badge", comment: "") }
        }
        static var selected: String { ls("account.selected", comment: "") }
        static var selectAccount: String { ls("account.selectAccount", comment: "") }
        static var archived: String { ls("account.archived", comment: "") }
        static var archive: String { ls("account.archive", comment: "") }
        static var unarchive: String { ls("account.unarchive", comment: "") }
        static var excludeFromStats: String {
            ls("account.excludeFromStats", comment: "")
        }
        /// Aviso bajo «Archivar cuenta» cuando archivar encendió «Excluir de las estadísticas».
        static var archiveKeepsHistoryNotice: String { ls("account.archiveKeepsHistoryNotice", comment: "") }
        static var delete: String { ls("account.delete", comment: "") }
        static var deleteError: String { ls("account.deleteError", comment: "") }
        /// «¿Eliminar «Tarjeta BCP»?» — la confirmación de borrar una cuenta (auditoría UX 2.2, lote 7, B1).
        static func deleteConfirmTitle(_ name: String) -> String {
            String(format: ls("account.deleteConfirmTitle", comment: ""), name)
        }
        /// Cuántos registros tiene y a dónde van: no se borran, quedan en Registros sin cuenta (plural).
        /// `localizedStringWithFormat` y no `String(format:)`: con 2202 registros, «2,202».
        static func deleteConfirmMessage(_ count: Int) -> String {
            String.localizedStringWithFormat(ls("account.deleteConfirmMessage", comment: ""), count)
        }
        static var deleteConfirmMessageEmpty: String { ls("account.deleteConfirmMessageEmpty", comment: "") }
        /// El guardado del formulario falló con parte de lo escrito ya en el contexto compartido: no se puede decir «no se
        /// guardó» (ticket `save-error-alert-lies-when-the-context-autosaves`).
        static var saveErrorPartial: String { ls("account.saveErrorPartial", comment: "") }
        static var addAccount: String { ls("account.addAccount", comment: "") }

        // MARK: - Eliminar con movimientos (card tablero-al-eliminar-una-cuenta-sus-movimientos-q-ofst)
        enum Removal {
            static func convertNote(_ to: String) -> String {
                String(format: ls("account.removal.convertNote", comment: ""), to)
            }
            static func budgetsMovedNote(_ destination: String) -> String {
                String(format: ls("account.removal.budgetsMovedNote", comment: ""), destination)
            }
            static var noAllowedDestination: String { ls("account.removal.noAllowedDestination", comment: "") }
            static var countBudgets: String { ls("account.removal.countBudgets", comment: "") }
            static var budgetsOnlyNote: String { ls("account.removal.budgetsOnlyNote", comment: "") }
            static func collapsedNote(_ source: String, _ destination: String) -> String {
                String(format: ls("account.removal.collapsedNote", comment: ""), source, destination)
            }
            /// Propuesta A de la card rd7z (2026-10-29): cabecera, pregunta y tarjeta de mover con su destino y saldo.
            static var question: String { ls("account.removal.question", comment: "") }
            static func recordCount(_ count: Int) -> String {
                String.localizedStringWithFormat(ls("account.removal.recordCount", comment: ""), count)
            }
            static func destinationLine(_ name: String) -> String {
                String(format: ls("account.removal.destinationLine", comment: ""), name)
            }
            static var change: String { ls("account.removal.change", comment: "") }
            static func balanceChange(_ name: String, _ before: String, _ after: String) -> String {
                String(format: ls("account.removal.balanceChange", comment: ""), name, before, after)
            }
            static func moveActionNamed(_ name: String) -> String {
                String(format: ls("account.removal.moveActionNamed", comment: ""), name)
            }
            static var countRecords: String { ls("account.removal.countRecords", comment: "") }
            static var countScheduled: String { ls("account.removal.countScheduled", comment: "") }
            static var countFavorites: String { ls("account.removal.countFavorites", comment: "") }
            static var countDrafts: String { ls("account.removal.countDrafts", comment: "") }
            static var moveTitle: String { ls("account.removal.moveTitle", comment: "") }
            static var moveSubtitle: String { ls("account.removal.moveSubtitle", comment: "") }
            static var noDestination: String { ls("account.removal.noDestination", comment: "") }
            static var deleteTitle: String { ls("account.removal.deleteTitle", comment: "") }
            static var deleteSubtitle: String { ls("account.removal.deleteSubtitle", comment: "") }
            static var deleteBlockedGroups: String { ls("account.removal.deleteBlockedGroups", comment: "") }
            static var destinationHeader: String { ls("account.removal.destinationHeader", comment: "") }
            static var destinationBlockedCurrency: String { ls("account.removal.destinationBlockedCurrency", comment: "") }
            static var partnersNote: String { ls("account.removal.partnersNote", comment: "") }
            static var plansNote: String { ls("account.removal.plansNote", comment: "") }
            static var deleteAction: String { ls("account.removal.deleteAction", comment: "") }
            static var confirmDeleteTitle: String { ls("account.removal.confirmDeleteTitle", comment: "") }
            static var confirmDeleteCount: String { ls("account.removal.confirmDeleteCount", comment: "") }
            static var confirmDeleteMessage: String { ls("account.removal.confirmDeleteMessage", comment: "") }
            static var confirmDeleteAction: String { ls("account.removal.confirmDeleteAction", comment: "") }
            static var working: String { ls("account.removal.working", comment: "") }
            static var failedTitle: String { ls("account.removal.failedTitle", comment: "") }
            static var failedUnreadable: String { ls("account.removal.failedUnreadable", comment: "") }
            static var failedChanged: String { ls("account.removal.failedChanged", comment: "") }
            static var failedRates: String { ls("account.removal.failedRates", comment: "") }
        }

        enum AccountType {
            static var general: String { ls("account.type.general", comment: "") }
            static var cash: String { ls("account.type.cash", comment: "") }
            static var current: String { ls("account.type.current", comment: "") }
            static var savings: String { ls("account.type.savings", comment: "") }
            static var creditCard: String {
                ls("account.type.creditCard", comment: "")
            }
            static var investment: String {
                ls("account.type.investment", comment: "")
            }
            static var loan: String { ls("account.type.loan", comment: "") }
            static var other: String { ls("account.type.other", comment: "") }
        }

        // Balance Adjustments
        static var newBalance: String { ls("account.newBalance", comment: "") }
        static var currentBalance: String {
            ls("account.currentBalance", comment: "")
        }
        static func adjustmentPreview(_ amount: String) -> String {
            String(format: ls("account.adjustmentPreview", comment: ""), amount)
        }
        static var initialBalanceNote: String {
            ls("account.initialBalanceNote", comment: "")
        }
        static var adjustmentNote: String {
            ls("account.adjustmentNote", comment: "")
        }
        static func existingInitialBalance(_ amount: String) -> String {
            String(format: ls("account.existingInitialBalance", comment: ""), amount)
        }
        static var modifyInitialBalance: String {
            ls("account.modifyInitialBalance", comment: "")
        }
        static var adjustmentDate: String {
            ls("account.adjustmentDate", comment: "")
        }
        static var finalBalance: String {
            ls("account.finalBalance", comment: "")
        }
        static var adjustByEntry: String {
            ls("account.adjustByEntry", comment: "")
        }
        static var adjustByEntryDesc: String {
            ls("account.adjustByEntryDesc", comment: "")
        }
        static var changeInitialBalanceName: String {
            ls("account.changeInitialBalanceName", comment: "")
        }
        static var changeInitialBalanceDesc: String {
            ls("account.changeInitialBalanceDesc", comment: "")
        }

        // MARK: - Secondary Currency Suggestion
        static var secondaryCurrencyTitle: String {
            ls("account.secondaryCurrency.title", comment: "")
        }
        static func secondaryCurrencyMessage(_ currency: String, _ preferred: String, _ target: String) -> String {
            String(format: ls("account.secondaryCurrency.message", comment: ""), currency, preferred, target)
        }
        static var secondaryCurrencyAccept: String {
            ls("account.secondaryCurrency.accept", comment: "")
        }
        static var secondaryCurrencyReject: String {
            ls("account.secondaryCurrency.reject", comment: "")
        }

        // MARK: - Cambio de divisa con histórico
        enum CurrencyChange {
            static var blockedTitle: String { ls("account.currencyChange.blockedTitle", comment: "") }
            static func blockedMessage(_ reasons: String) -> String {
                String(format: ls("account.currencyChange.blockedMessage", comment: ""), reasons)
            }
            static var blockedReasonTransfer: String {
                ls("account.currencyChange.blockedReasonTransfer", comment: "")
            }
            static var blockedReasonGroupExpense: String {
                ls("account.currencyChange.blockedReasonGroupExpense", comment: "")
            }
            static var blockedReasonGroupSettlement: String {
                ls("account.currencyChange.blockedReasonGroupSettlement", comment: "")
            }
            /// Plural: vive en `.stringsdict` (y flat en las variantes, que no llevan uno propio).
            static func confirmTitle(_ count: Int) -> String {
                String(format: ls("account.currencyChange.confirmTitle", comment: ""), count)
            }
            static func confirmMessage(_ from: String, _ to: String) -> String {
                String(format: ls("account.currencyChange.confirmMessage", comment: ""), from, to)
            }
            static var confirmAction: String {
                ls("account.currencyChange.confirmAction", comment: "")
            }
            static var progressTitle: String {
                ls("account.currencyChange.progressTitle", comment: "")
            }
            static var progressSubtitle: String {
                ls("account.currencyChange.progressSubtitle", comment: "")
            }
            static var ratesUnavailableTitle: String {
                ls("account.currencyChange.ratesUnavailableTitle", comment: "")
            }
            static var ratesUnavailableMessage: String {
                ls("account.currencyChange.ratesUnavailableMessage", comment: "")
            }
            // Programados, favoritos y borradores (ticket
            // `account-currency-change-leaves-scheduled-and-favorites-stale`).
            static func confirmTitleNoHistory(_ to: String) -> String {
                String(format: ls("account.currencyChange.confirmTitleNoHistory", comment: ""), to)
            }
            static func draftsLine(_ count: Int, _ to: String) -> String {
                String(format: ls("account.currencyChange.draftsLine", comment: ""), count, to)
            }
            static func plansHeader(_ to: String) -> String {
                String(format: ls("account.currencyChange.plansHeader", comment: ""), to)
            }
            static func planItem(_ name: String, _ before: String, _ after: String) -> String {
                String(format: ls("account.currencyChange.planItem", comment: ""), name, before, after)
            }
            static func plansMore(_ count: Int) -> String {
                String(format: ls("account.currencyChange.plansMore", comment: ""), count)
            }
            static var cannotUndo: String {
                ls("account.currencyChange.cannotUndo", comment: "")
            }
        }

        // MARK: - Credit Card
        enum CreditCard {
            static var sectionTitle: String { ls("account.creditCard.sectionTitle", comment: "") }
            static var paymentReminder: String { ls("account.creditCard.paymentReminder", comment: "") }
            static var paymentDay: String { ls("account.creditCard.paymentDay", comment: "") }
            static func paymentNotification(_ accountName: String) -> String {
                String(format: ls("account.creditCard.paymentNotification", comment: ""), accountName)
            }
        }

        // MARK: - Tarjeta con varias divisas (entrega 2)
        enum Lines {
            /// VoiceOver de la pastilla de divisa del formulario cuando la cuenta elegida es una tarjeta con varias divisas.
            static func cardCurrencyChip(_ currencyCode: String) -> String {
                String(format: ls("account.lines.cardCurrencyChip", comment: "VoiceOver label of a currency pill next to a multi-currency card in the transaction form. %@ = ISO code"), currencyCode)
            }
            static func lineLabel(_ currencyCode: String) -> String {
                String(format: ls("account.lines.lineLabel %@", comment: ""), currencyCode)
            }
            static var sectionTitle: String { ls("account.lines.sectionTitle", comment: "") }
            static var sectionFooter: String { ls("account.lines.sectionFooter", comment: "") }
            static var add: String { ls("account.lines.add", comment: "") }
            /// Tras crear una cuenta (S12j): la pregunta que descubre que puede tener varias divisas.
            static var offerTitle: String { ls("account.lines.offerTitle", comment: "Title shown right after creating an account, offering to add a line in another currency") }
            static func offerMessage(_ accountName: String) -> String {
                String(format: ls("account.lines.offerMessage %@", comment: "Body of the post-create offer. %@ = the new account's name"), accountName)
            }
            static var link: String { ls("account.lines.link", comment: "") }
            static var addTitle: String { ls("account.lines.addTitle", comment: "") }
            static func addFooter(_ lineName: String) -> String {
                String(format: ls("account.lines.addFooter %@", comment: ""), lineName)
            }
            static var addBalance: String { ls("account.lines.addBalance", comment: "") }
            static var linkTitle: String { ls("account.lines.linkTitle", comment: "") }
            static func linkFooter(_ cardName: String) -> String {
                String(format: ls("account.lines.linkFooter %@", comment: ""), cardName)
            }
            static var linkEmpty: String { ls("account.lines.linkEmpty", comment: "") }
            static var rejectSameCurrency: String { ls("account.lines.reject.sameCurrency", comment: "") }
            static var rejectHasLines: String { ls("account.lines.reject.hasLines", comment: "") }
            static func rejectCurrencyTaken(_ currencyCode: String) -> String {
                String(format: ls("account.lines.reject.currencyTaken %@", comment: ""), currencyCode)
            }
            static var rejectOther: String { ls("account.lines.reject.other", comment: "") }
            static func isLineOf(currencyCode: String, cardName: String) -> String {
                String(format: ls("account.lines.isLineOf %@ %@", comment: ""), currencyCode, cardName)
            }
            /// Editar cuenta con varias divisas (S30): el selector de moneda, el pie del saldo de una línea y eliminarla.
            static var currencyPicker: String { ls("account.lines.currencyPicker", comment: "VoiceOver label of the currency segmented control in Edit account") }
            static func lineBalanceFooter(_ currencyCode: String) -> String {
                String(format: ls("account.lines.lineBalanceFooter %@", comment: "Footer under a line's initial balance. %@ = ISO code"), currencyCode)
            }
            static func delete(_ currencyCode: String) -> String {
                String(format: ls("account.lines.delete %@", comment: "Button that deletes one currency line. %@ = ISO code"), currencyCode)
            }
            static func deleteConfirmTitle(_ currencyCode: String) -> String {
                String(format: ls("account.lines.deleteConfirmTitle %@", comment: "Title of the confirmation to delete an empty line. %@ = ISO code"), currencyCode)
            }
            static var deleteConfirmMessage: String { ls("account.lines.deleteConfirmMessage", comment: "") }
            static var unlink: String { ls("account.lines.unlink", comment: "") }
            static var unlinkFooter: String { ls("account.lines.unlinkFooter", comment: "") }
            static var broken: String { ls("account.lines.broken", comment: "") }
            static var currencyLocked: String { ls("account.lines.currencyLocked", comment: "") }
            static func currencyCollision(_ currencyCode: String) -> String {
                String(format: ls("account.lines.currencyCollision %@", comment: ""), currencyCode)
            }
            static var archiveTitle: String { ls("account.lines.archiveTitle", comment: "") }
            static func archiveMessage(_ cardName: String) -> String {
                String(format: ls("account.lines.archiveMessage %@", comment: ""), cardName)
            }
            static var archiveAll: String { ls("account.lines.archiveAll", comment: "") }
            static var archiveOnlyCard: String { ls("account.lines.archiveOnlyCard", comment: "") }
        }

    }

    // MARK: - Category

    enum Category {
        static var new: String { ls("category.new", comment: "") }
        static var edit: String { ls("category.edit", comment: "") }
        static var editTitle: String { ls("category.editTitle", comment: "") }
        static var name: String { ls("category.name", comment: "") }
        static var need: String { ls("category.need", comment: "") }
        static var show: String { ls("category.show", comment: "") }
        static var hiddenTitle: String { ls("category.hiddenTitle", comment: "") }
        static var hiddenDescription: String {
            ls("category.hiddenDescription", comment: "")
        }
        static var addSubcategory: String {
            ls("category.addSubcategory", comment: "")
        }
        static var subcategories: String {
            ls("category.subcategories", comment: "")
        }
        static var noSubcategoriesYet: String {
            ls("category.noSubcategoriesYet", comment: "")
        }
        static var requiresSubcategory: String {
            ls("category.requiresSubcategory", comment: "")
        }
        static var addOneSubcategory: String {
            ls("category.addOneSubcategory", comment: "")
        }
        static var delete: String { ls("category.delete", comment: "") }
        static var deleteConfirmTitle: String {
            ls("category.deleteConfirmTitle", comment: "")
        }
        static var deleteConfirmMessage: String {
            ls("category.deleteConfirmMessage", comment: "")
        }
        static var cannotDeleteTitle: String {
            ls("category.cannotDeleteTitle", comment: "")
        }
        static func cannotDeleteMessage(_ count: Int) -> String {
            String(
                format: ls("category.cannotDeleteMessage", comment: ""),
                count
            )
        }
        static var newCategory: String {
            ls("category.newCategory", comment: "")
        }
        static var namePlaceholder: String {
            ls("category.namePlaceholder", comment: "")
        }
        static var activeSubcategories: String {
            ls("category.activeSubcategories", comment: "")
        }
        static var hiddenSubcategories: String {
            ls("category.hiddenSubcategories", comment: "")
        }
        static var details: String {
            ls("category.details", comment: "")
        }
        static var others: String {
            ls("category.others", comment: "")
        }
        // Seed names
        static var food: String { ls("category.food", comment: "") }
        static var shopping: String { ls("category.shopping", comment: "") }
        static var transport: String { ls("category.transport", comment: "") }
        static var finance: String { ls("category.finance", comment: "") }
        static var housing: String { ls("category.housing", comment: "") }
        static var entertainment: String { ls("category.entertainment", comment: "") }
        static var personal: String { ls("category.personal", comment: "") }
        static var pets: String { ls("category.pets", comment: "") }
        static var vehicle: String { ls("category.vehicle", comment: "") }
        static var incomeCategory: String { ls("category.income", comment: "") }
        static var other: String { ls("category.other", comment: "") }

        // MARK: - System Categories (A0-Bridge)

        enum System {
            /// "Grupos" — categoría sistema expense para subcategorías sistema del bridge.
            static var groups: String { ls("category.system.groups", comment: "") }
            /// "Cobros de grupos" — categoría sistema income para subcategorías sistema del bridge.
            static var groupCollections: String { ls("category.system.groupCollections", comment: "") }
        }
    }

    // MARK: - Subcategory

    enum Subcategory {
        static var newTitle: String { ls("subcategory.newTitle", comment: "") }
        static var editTitle: String { ls("subcategory.editTitle", comment: "") }
        static var delete: String { ls("subcategory.delete", comment: "") }
        static var deleteConfirmTitle: String {
            ls("subcategory.deleteConfirmTitle", comment: "")
        }
        static var deleteConfirmMessage: String {
            ls("subcategory.deleteConfirmMessage", comment: "")
        }
        static var cannotDeleteTitle: String {
            ls("subcategory.cannotDeleteTitle", comment: "")
        }
        static func cannotDeleteMessage(_ count: Int) -> String {
            String(
                format: ls("subcategory.cannotDeleteMessage", comment: ""),
                count
            )
        }

        // Transfer sheet
        static var transferTitle: String {
            ls("subcategory.transferTitle", comment: "")
        }
        static var transferHeader: String {
            ls("subcategory.transferHeader", comment: "")
        }
        static func transferDescription(_ count: Int, _ name: String) -> String {
            String(
                format: ls("subcategory.transferDescription", comment: ""),
                count,
                name
            )
        }
        static var transferToSpecific: String {
            ls("subcategory.transferToSpecific", comment: "")
        }
        static var transferToSpecificDesc: String {
            ls("subcategory.transferToSpecificDesc", comment: "")
        }
        static var transferToUnassigned: String {
            ls("subcategory.transferToUnassigned", comment: "")
        }
        static var transferToUnassignedDesc: String {
            ls("subcategory.transferToUnassignedDesc", comment: "")
        }
        static var deleteTransactions: String {
            ls("subcategory.deleteTransactions", comment: "")
        }
        static var deleteTransactionsDesc: String {
            ls("subcategory.deleteTransactionsDesc", comment: "")
        }
        static var selectDestination: String {
            ls("subcategory.selectDestination", comment: "")
        }
        static var deleteTransactionsConfirmTitle: String {
            ls("subcategory.deleteTransactionsConfirmTitle", comment: "")
        }
        static var deleteTransactionsConfirm: String {
            ls("subcategory.deleteTransactionsConfirm", comment: "")
        }
        static func deleteTransactionsConfirmMessage(_ count: Int) -> String {
            String(
                format: ls("subcategory.deleteTransactionsConfirmMessage", comment: ""),
                count
            )
        }
        static var details: String {
            ls("subcategory.details", comment: "")
        }
        static var namePlaceholder: String {
            ls("subcategory.namePlaceholder", comment: "")
        }
        static var unassigned: String {
            ls("subcategory.unassigned", comment: "")
        }
        static var noSubcategory: String {
            ls("subcategories.noSubcategory", comment: "")
        }
        // Seed names - Alimentación
        static var delivery: String { ls("subcategory.delivery", comment: "") }
        static var restaurants: String { ls("subcategory.restaurants", comment: "") }
        static var supplements: String { ls("subcategory.supplements", comment: "") }
        static var supermarkets: String { ls("subcategory.supermarkets", comment: "") }
        // Seed names - Compras
        static var personalCare: String { ls("subcategory.personalCare", comment: "") }
        static var pharmacy: String { ls("subcategory.pharmacy", comment: "") }
        static var homeDecor: String { ls("subcategory.homeDecor", comment: "") }
        static var otherShopping: String { ls("subcategory.otherShopping", comment: "") }
        static var gifts: String { ls("subcategory.gifts", comment: "") }
        static var clothing: String { ls("subcategory.clothing", comment: "") }
        static var tech: String { ls("subcategory.tech", comment: "") }
        // Seed names - Transporte
        static var occasionalMobility: String { ls("subcategory.occasionalMobility", comment: "") }
        static var rideshare: String { ls("subcategory.rideshare", comment: "") }
        static var publicTransport: String { ls("subcategory.publicTransport", comment: "") }
        // Seed names - Finanzas
        static var fees: String { ls("subcategory.fees", comment: "") }
        static var taxes: String { ls("subcategory.taxes", comment: "") }
        static var pensions: String { ls("subcategory.pensions", comment: "") }
        static var loans: String { ls("subcategory.loans", comment: "") }
        static var insurance: String { ls("subcategory.insurance", comment: "") }
        // Seed names - Hogar
        static var rent: String { ls("subcategory.rent", comment: "") }
        static var maintenance: String { ls("subcategory.maintenance", comment: "") }
        static var otherHousing: String { ls("subcategory.otherHousing", comment: "") }
        static var supportStaff: String { ls("subcategory.supportStaff", comment: "") }
        static var homeInsurance: String { ls("subcategory.homeInsurance", comment: "") }
        static var utilities: String { ls("subcategory.utilities", comment: "") }
        // Seed names - Entretenimiento
        static var bars: String { ls("subcategory.bars", comment: "") }
        static var sports: String { ls("subcategory.sports", comment: "") }
        static var shows: String { ls("subcategory.shows", comment: "") }
        static var nightlife: String { ls("subcategory.nightlife", comment: "") }
        static var hobbies: String { ls("subcategory.hobbies", comment: "") }
        static var coupleDates: String { ls("subcategory.coupleDates", comment: "") }
        static var streaming: String { ls("subcategory.streaming", comment: "") }
        static var travel: String { ls("subcategory.travel", comment: "") }
        // Seed names - Personal
        static var consulting: String { ls("subcategory.consulting", comment: "") }
        static var beauty: String { ls("subcategory.beauty", comment: "") }
        static var education: String { ls("subcategory.education", comment: "") }
        static var fitness: String { ls("subcategory.fitness", comment: "") }
        static var health: String { ls("subcategory.health", comment: "") }
        static var leisureSubs: String { ls("subcategory.leisureSubs", comment: "") }
        static var utilitySubs: String { ls("subcategory.utilitySubs", comment: "") }
        static var phone: String { ls("subcategory.phone", comment: "") }
        // Seed names - Mascotas
        static var petAccessories: String { ls("subcategory.petAccessories", comment: "") }
        static var petFood: String { ls("subcategory.petFood", comment: "") }
        static var vet: String { ls("subcategory.vet", comment: "") }
        static var petServices: String { ls("subcategory.petServices", comment: "") }
        // Seed names - Vehículo
        static var fuel: String { ls("subcategory.fuel", comment: "") }
        static var parking: String { ls("subcategory.parking", comment: "") }
        static var leasing: String { ls("subcategory.leasing", comment: "") }
        static var vehicleMaintenance: String { ls("subcategory.vehicleMaintenance", comment: "") }
        static var vehicleLoan: String { ls("subcategory.vehicleLoan", comment: "") }
        static var vehicleInsurance: String { ls("subcategory.vehicleInsurance", comment: "") }
        // Seed names - Ingresos
        static var rentalIncome: String { ls("subcategory.rentalIncome", comment: "") }
        static var subsidies: String { ls("subcategory.subsidies", comment: "") }
        static var freelance: String { ls("subcategory.freelance", comment: "") }
        static var dividends: String { ls("subcategory.dividends", comment: "") }
        static var refunds: String { ls("subcategory.refunds", comment: "") }
        static var giftIncome: String { ls("subcategory.giftIncome", comment: "") }
        static var salary: String { ls("subcategory.salary", comment: "") }
        static var sales: String { ls("subcategory.sales", comment: "") }
        static var accountTransfer: String { ls("subcategory.accountTransfer", comment: "") }
        // Seed names - Otros
        static var balanceAdjustment: String { ls("subcategory.balanceAdjustment", comment: "") }
        static var accountTransferOther: String { ls("subcategory.accountTransferOther", comment: "") }

        /// Palabras del día a día que llevan a una categoría sembrada en el buscador de la hoja, separadas por comas
        /// (decisión 21 de 2.3, C3). `seed` es el sufijo de `subcategory.<seed>`; la lista vive en `CategoryEverydayWords`.
        static func everydayWords(_ seed: String) -> String {
            ls("subcategory.words.\(seed)", comment: "Palabras de búsqueda de la categoría, separadas por comas")
        }

        /// «Más…» al final de la fila de categorías frecuentes de Nuevo registro: abre la hoja con todas (decisión 21, C2).
        static var quickPickMore: String { ls("subcategory.quickPick.more", comment: "Abre la hoja con todas las categorías") }

        // MARK: - System Subcategories (A0-Bridge)

        enum System {
            /// "Préstamo a grupos" — Caso A TX2 (income, virtual): pagué un gasto del grupo, me deben el total.
            static var loanToGroups: String { ls("subcategory.system.loanToGroups", comment: "") }
            /// "Cobro de préstamo" — Caso D TX1 (expense, virtual): mi crédito virtual se redujo (alguien me liquidó).
            static var loanCollection: String { ls("subcategory.system.loanCollection", comment: "") }
            /// "Pago de liquidación" — Caso C TX1 (income, virtual): pagué a otro, mi deuda virtual se canceló.
            static var settlementPayment: String { ls("subcategory.system.settlementPayment", comment: "") }
            /// "Liquidación enviada" — Caso C TX2 (expense, cuenta real): salida a cuenta real para liquidar.
            static var settlementSent: String { ls("subcategory.system.settlementSent", comment: "") }
            /// "Liquidación recibida" — Caso D TX2 (income, cuenta real): entrada a cuenta real desde otro miembro.
            static var settlementReceived: String { ls("subcategory.system.settlementReceived", comment: "") }
            /// "Saldo inicial (me deben)" — saldo de apertura donde soy acreedor (income, virtual).
            static var openingBalanceOwed: String { ls("subcategory.system.openingBalanceOwed", comment: "") }
            /// "Saldo inicial (debo)" — saldo de apertura donde soy deudor (expense, virtual).
            static var openingBalanceDebt: String { ls("subcategory.system.openingBalanceDebt", comment: "") }
        }
    }

    // MARK: - Tag

    enum Tag {
        static var new: String { ls("tag.new", comment: "") }
        static var edit: String { ls("tag.edit", comment: "") }
        static var newTag: String { ls("tag.newTag", comment: "") }
        static var editTag: String { ls("tag.editTag", comment: "") }
        static var createFirstDescription: String {
            ls("tag.createFirstDescription", comment: "")
        }
        static var delete: String { ls("tag.delete", comment: "") }
        static var deleteConfirmation: String {
            ls("tag.deleteConfirmation", comment: "")
        }
        static var namePlaceholder: String {
            ls("tag.namePlaceholder", comment: "")
        }
        static var color: String {
            ls("tag.color", comment: "")
        }
        static func colorSelected(_ hex: String) -> String {
            String(format: ls("tag.colorSelected", comment: ""), hex)
        }
        /// El nombre de un color de etiqueta («Naranja»); fuera de la paleta, «Color propio» (lote 09 de mejoras 2.3).
        static func colorName(hex: String) -> String {
            guard let color = TagPaletteColor(hex: hex) else { return ls("tag.colorName.custom") }
            switch color {
            case .orange: return ls("tag.colorName.orange")
            case .green: return ls("tag.colorName.green")
            case .blue: return ls("tag.colorName.blue")
            case .pink: return ls("tag.colorName.pink")
            case .indigo: return ls("tag.colorName.indigo")
            case .yellow: return ls("tag.colorName.yellow")
            case .cyan: return ls("tag.colorName.cyan")
            case .purple: return ls("tag.colorName.purple")
            case .oceanBlue: return ls("tag.colorName.oceanBlue")
            case .coral: return ls("tag.colorName.coral")
            case .brown: return ls("tag.colorName.brown")
            case .red: return ls("tag.colorName.red")
            case .turquoise: return ls("tag.colorName.turquoise")
            case .lavender: return ls("tag.colorName.lavender")
            case .skyBlue: return ls("tag.colorName.skyBlue")
            }
        }
        /// «17 de 20»: el nombre se acerca al límite.
        static func nameCount(_ count: Int, of limit: Int) -> String {
            String(format: ls("tag.nameCount %lld %lld", comment: ""), count, limit)
        }
        /// «20 de 20: el resto no cabe»: lo que se escriba de más se corta.
        static func nameLimitReached(_ limit: Int) -> String {
            String(format: ls("tag.nameLimitReached %lld %lld", comment: ""), limit, limit)
        }
    }

    // MARK: - Alert

    enum Alert {
        static var unsavedChanges: String { ls("alert.unsavedChanges", comment: "") }
        static var discardChanges: String { ls("alert.discardChanges", comment: "") }
        static var keepEditing: String { ls("alert.keepEditing", comment: "") }
        static var confirmDelete: String { ls("alert.confirmDelete", comment: "") }
        static var deleteWarning: String { ls("alert.deleteWarning", comment: "") }
    }

    // MARK: - Import

    enum Import {
        static var title: String { ls("import.title", comment: "") }
        static var selectFile: String { ls("import.selectFile", comment: "") }
        static var importing: String { ls("import.importing", comment: "") }
        static var downloadTemplate: String {
            ls("import.downloadTemplate", comment: "")
        }
        static var createCategories: String {
            ls("import.createCategories", comment: "")
        }
        static var continueBtn: String { ls("import.continue", comment: "") }
        static var noAccountsAvailable: String {
            ls("import.noAccountsAvailable", comment: "")
        }
        static var createAccountFirst: String {
            ls("import.createAccountFirst", comment: "")
        }
        static var templateGenerated: String {
            ls("import.templateGenerated", comment: "")
        }
        static var templateGeneratedMessage: String {
            ls("import.templateGeneratedMessage", comment: "")
        }
        static var introDescription: String {
            ls("import.introDescription", comment: "")
        }
        static var templateDescription: String {
            ls("import.templateDescription", comment: "")
        }
        static var categoriesDescription: String {
            ls("import.categoriesDescription", comment: "")
        }
        static var selectAccount: String {
            ls("import.selectAccount", comment: "")
        }
        static var fileUrlError: String {
            ls("import.fileUrlError", comment: "")
        }
        static var createAccountBeforeImport: String {
            ls("import.createAccountBeforeImport", comment: "")
        }

        // Multi-currency import
        static var multiCurrencyDetected: String {
            ls("import.multiCurrencyDetected", comment: "")
        }
        static var assignAccountPerCurrency: String {
            ls("import.assignAccountPerCurrency", comment: "")
        }
        static var selectAccountForCurrency: String {
            ls("import.selectAccountForCurrency", comment: "")
        }
        static func currenciesDetected(_ count: Int) -> String {
            String(format: ls("import.currenciesDetected", comment: ""), count)
        }
        static func recordsImported(_ count: Int) -> String {
            String(format: ls("import.recordsImported", comment: ""), count)
        }
        static func recordsImportedMultiCurrency(_ count: Int, _ currencies: Int) -> String {
            String(format: ls("import.recordsImportedMultiCurrency", comment: ""), count, currencies)
        }
        static func noAccountsForCurrency(_ currency: String) -> String {
            String(format: ls("import.noAccountsForCurrency", comment: ""), currency)
        }
        static var noCurrenciesDetected: String {
            ls("import.noCurrenciesDetected", comment: "")
        }
        static var importAction: String {
            ls("import.importAction", comment: "")
        }
    }

    // MARK: - Export

    enum Export {
        static var title: String { ls("export.title", comment: "") }
        static var filters: String { ls("export.filters", comment: "") }
        static var columns: String { ls("export.columns", comment: "") }
        static var summary: String { ls("export.summary", comment: "") }
        static var format: String { ls("export.format", comment: "") }
        static var period: String { ls("export.period", comment: "") }
        static var selectAll: String { ls("export.selectAll", comment: "") }
        static var deselectAll: String { ls("export.deselectAll", comment: "") }
        /// F1 review G5-D2: el usuario pidió incluir grupos y el CSV de grupos falló — cero silencios.
        static var groupsExportFailedNote: String {
            ls("export.groupsExportFailedNote", comment: "")
        }
        static var exportToCSV: String {
            ls("export.exportToCSV", comment: "")
        }
        static var exportBtn: String {
            ls("export.exportBtn", comment: "")
        }
        static var exportError: String {
            ls("export.exportError", comment: "")
        }
        // B4 (lote 20, ticket `export-errors-are-hardcoded-in-spanish`): los tres motivos de `TransactionsExportError`.
        static var errorInvalidDateRange: String { ls("export.error.invalidDateRange", comment: "") }
        static var errorNoTransactions: String { ls("export.error.noTransactions", comment: "") }
        static var errorFileWriteFailed: String { ls("export.error.fileWriteFailed", comment: "") }
        static var backToSettings: String {
            ls("export.backToSettings", comment: "")
        }
        static var exportData: String {
            ls("export.exportData", comment: "")
        }
        // D6 (§3.3.6): export directo de grupos (solo-grupos legado, sin wizard personal).
        static var groupsOnlyTitle: String {
            ls("export.groupsOnlyTitle", comment: "")
        }
        static var groupsOnlyDescription: String {
            ls("export.groupsOnlyDescription", comment: "")
        }
        static var groupsOnlyEmptyTitle: String {
            ls("export.groupsOnlyEmptyTitle", comment: "")
        }
        static var groupsOnlyEmpty: String {
            ls("export.groupsOnlyEmpty", comment: "")
        }
        static var greaterThan: String {
            ls("export.greaterThan", comment: "")
        }
        static var lessThan: String {
            ls("export.lessThan", comment: "")
        }
        static var selectSingleCurrency: String {
            ls("export.selectSingleCurrency", comment: "")
        }
        static var allAvailable: String {
            ls("export.allAvailable", comment: "")
        }
        static var noTagsSelected: String {
            ls("export.noTagsSelected", comment: "")
        }
        static var noSubcategorySelected: String {
            ls("export.noSubcategorySelected", comment: "")
        }
        static var any: String {
            ls("export.any", comment: "")
        }
        static var between: String {
            ls("export.between", comment: "")
        }
        static var condition: String {
            ls("export.condition", comment: "")
        }
        static var noneSelected: String {
            ls("export.noneSelected", comment: "")
        }
        static func accountsSelected(_ count: Int) -> String {
            String(format: ls("export.accountsSelected", comment: ""), count)
        }
        static var allCategories: String {
            ls("export.allCategories", comment: "")
        }
        static func subcategoriesSelected(_ count: Int) -> String {
            String(format: ls("export.subcategoriesSelected", comment: ""), count)
        }
        static var allTags: String {
            ls("export.allTags", comment: "")
        }
        static var allCurrencies: String {
            ls("export.allCurrencies", comment: "")
        }

        // Column display names
        static var columnDate: String { ls("export.column.date", comment: "") }
        static var columnAmount: String { ls("export.column.amount", comment: "") }
        static var columnCurrency: String { ls("export.column.currency", comment: "") }
        static var columnAccount: String { ls("export.column.account", comment: "") }
        static var columnCategory: String { ls("export.column.category", comment: "") }
        static var columnSubcategory: String { ls("export.column.subcategory", comment: "") }
        static var columnTags: String { ls("export.column.tags", comment: "") }
        static var columnNote: String { ls("export.column.note", comment: "") }
        static var columnSplitTotal: String { ls("export.column.splitTotal", comment: "") }
        static var columnSplitPortion: String { ls("export.column.splitPortion", comment: "") }
        /// Las columnas de la ida y vuelta exacta (H18 de la auditoría del import).
        static var columnTime: String { ls("export.column.time", comment: "Export column with the time of the record") }
        static var columnExchangeRate: String { ls("export.column.exchangeRate", comment: "Export column with the exchange rate") }
        static var columnNeed: String { ls("export.column.need", comment: "Export column with the nature changed by hand") }

        // Column descriptions
        static var columnDateDesc: String { ls("export.column.date.description", comment: "") }
        static var columnAmountDesc: String { ls("export.column.amount.description", comment: "") }
        static var columnCurrencyDesc: String { ls("export.column.currency.description", comment: "") }
        static var columnAccountDesc: String { ls("export.column.account.description", comment: "") }
        /// Columna con la tarjeta con varias divisas de la cuenta (entrega 4).
        static var columnCard: String { ls("export.column.card", comment: "Export column with the card the account belongs to") }
        static var columnCardDesc: String { ls("export.column.card.description", comment: "Description of the card export column") }
        static var columnCategoryDesc: String { ls("export.column.category.description", comment: "") }
        static var columnSubcategoryDesc: String { ls("export.column.subcategory.description", comment: "") }
        static var columnTagsDesc: String { ls("export.column.tags.description", comment: "") }
        static var columnNoteDesc: String { ls("export.column.note.description", comment: "") }
        static var columnSplitTotalDesc: String { ls("export.column.splitTotal.description", comment: "") }
        static var columnSplitPortionDesc: String { ls("export.column.splitPortion.description", comment: "") }
        static var columnTimeDesc: String { ls("export.column.time.description", comment: "") }
        static var columnExchangeRateDesc: String { ls("export.column.exchangeRate.description", comment: "") }
        static var columnNeedDesc: String { ls("export.column.need.description", comment: "") }

        // G5-D2: export ampliado con grupos (archivo CSV aparte)
        static var includeGroups: String { ls("export.includeGroups", comment: "") }
        static var includeGroupsDescription: String { ls("export.includeGroups.description", comment: "") }

        enum Groups {
            // Headers de columnas del CSV de grupos
            static var headerGroup: String { ls("export.groups.header.group", comment: "") }
            static var headerType: String { ls("export.groups.header.type", comment: "") }
            static var headerDate: String { ls("export.groups.header.date", comment: "") }
            static var headerDescription: String { ls("export.groups.header.description", comment: "") }
            static var headerFrom: String { ls("export.groups.header.from", comment: "") }
            static var headerTo: String { ls("export.groups.header.to", comment: "") }
            static var headerPaidBy: String { ls("export.groups.header.paidBy", comment: "") }
            static var headerAmount: String { ls("export.groups.header.amount", comment: "") }
            static var headerMyShare: String { ls("export.groups.header.myShare", comment: "") }
            static var headerCurrency: String { ls("export.groups.header.currency", comment: "") }

            // Valores de la columna "tipo"
            static var typeExpense: String { ls("export.groups.type.expense", comment: "") }
            static var typeSettlement: String { ls("export.groups.type.settlement", comment: "") }
            static var typeBalance: String { ls("export.groups.type.balance", comment: "") }
        }
    }

    // MARK: - Favorites

    enum Favorites {
        static var title: String { ls("favorites.title", comment: "") }
        static var new: String { ls("favorites.new", comment: "") }
        static var edit: String { ls("favorites.edit", comment: "") }
        static var noFavorites: String { ls("favorites.noFavorites", comment: "") }
        static var createTemplate: String {
            ls("favorites.createTemplate", comment: "")
        }
        static var newTitle: String {
            ls("favorites.newTitle", comment: "")
        }
        static var editTitle: String {
            ls("favorites.editTitle", comment: "")
        }
        static var namePlaceholder: String {
            ls("favorites.namePlaceholder", comment: "")
        }
        static var notConfigured: String {
            ls("favorites.notConfigured", comment: "")
        }
        static var descriptionPlaceholder: String {
            ls("favorites.descriptionPlaceholder", comment: "")
        }
        static var saveDescription: String {
            ls("favorites.saveDescription", comment: "")
        }
    }

    // MARK: - Scheduled

    enum Scheduled {
        // Logo de suscripción en el editor (card 9nn7, 2.3)
        static var logoTitle: String { ls("scheduled.editor.logo.title", comment: "") }
        static var logoNone: String { ls("scheduled.editor.logo.none", comment: "") }
        static var logoAuto: String { ls("scheduled.editor.logo.auto", comment: "") }
        static func logoAutoNamed(_ brand: String) -> String {
            String(format: ls("scheduled.editor.logo.autoNamed", comment: ""), brand)
        }

        static var saveDescription: String {
            ls("scheduled.saveDescription", comment: "")
        }

        static var paid: String {
            ls("scheduled.paid", comment: "Paid badge for scheduled payments")
        }

        static var draftCreatedTitle: String {
            ls("scheduled.draftCreatedTitle", comment: "Alert title when drafts created")
        }

        static func draftCreatedMessage(_ count: Int) -> String {
            String(format: ls("scheduled.draftCreatedMessage", comment: "Alert message"), count)
        }

        static var viewInbox: String {
            ls("scheduled.viewInbox", comment: "Button to view inbox")
        }

        enum Recurrence {
            static var daily: String { ls("scheduled.recurrence.daily", comment: "") }
            static var weekly: String { ls("scheduled.recurrence.weekly", comment: "") }
            static var monthly: String { ls("scheduled.recurrence.monthly", comment: "") }
            static var yearly: String { ls("scheduled.recurrence.yearly", comment: "") }
            static var day: String { ls("scheduled.recurrence.day", comment: "") }
            static var week: String { ls("scheduled.recurrence.week", comment: "") }
            static var month: String { ls("scheduled.recurrence.month", comment: "") }
            static var year: String { ls("scheduled.recurrence.year", comment: "") }
            static var days: String { ls("scheduled.recurrence.days", comment: "") }
            static var weeks: String { ls("scheduled.recurrence.weeks", comment: "") }
            static var months: String { ls("scheduled.recurrence.months", comment: "") }
            static var years: String { ls("scheduled.recurrence.years", comment: "") }
        }

        enum Category {
            static var recurring: String { ls("scheduled.category.recurring", comment: "") }
            static var subscription: String { ls("scheduled.category.subscription", comment: "") }
        }

        enum Status {
            static var past: String { ls("scheduled.status.past", comment: "") }
            static var today: String { ls("scheduled.status.today", comment: "") }
            static var upcoming: String { ls("scheduled.status.upcoming", comment: "") }
        }

        enum Filter {
            static var all: String { ls("scheduled.filter.all", comment: "") }
            static var paid: String { ls("scheduled.filter.paid", comment: "") }
            static var pending: String { ls("scheduled.filter.pending", comment: "") }
        }

        enum Tab {
            static var recurring: String { ls("scheduled.tab.recurring", comment: "") }
            static var subscriptions: String { ls("scheduled.tab.subscriptions", comment: "") }
            static var all: String { ls("scheduled.tab.all", comment: "") }
            /// Nombre del segmentado para VoiceOver («Tipo de pago»).
            static var pickerLabel: String { ls("scheduled.tab.pickerLabel", comment: "") }
        }

        enum Widget {
            static var count: String { ls("scheduled.widget.count", comment: "") }
            static var emptyTitle: String { ls("scheduled.widget.empty.title", comment: "") }
            static var emptyMessage: String { ls("scheduled.widget.empty.message", comment: "") }
            /// El vacío cuando el widget mira un mes que no es desde hoy (el Panel en «Mes pasado» o en un rango pasado).
            static func emptyPeriodTitle(_ periodo: String) -> String {
                String(format: ls("scheduled.widget.empty.periodTitle", comment: ""), periodo)
            }
            static var emptyPeriodMessage: String { ls("scheduled.widget.empty.periodMessage", comment: "") }
            static var daysAgo: String { ls("scheduled.widget.daysAgo", comment: "") }
            static var tomorrow: String { ls("scheduled.widget.tomorrow", comment: "") }
            static var inDays: String { ls("scheduled.widget.inDays", comment: "") }
            static var smallTitle: String { ls("scheduled.widget.smallTitle", comment: "") }
            static var smallToPay: String { ls("scheduled.widget.smallToPay", comment: "") }
            static var smallPaidAmount: String { ls("scheduled.widget.smallPaidAmount", comment: "") }
            static var smallActivePending: String { ls("scheduled.widget.smallActivePending", comment: "") }
            static var smallAllPaid: String { ls("scheduled.widget.smallAllPaid", comment: "") }
            static var largeTitleRecurring: String { ls("scheduled.widget.largeTitle.recurring", comment: "PP2-07 large-mode dynamic title when filter = recurring") }
        }

        enum Help {
            static var title: String { ls("scheduled.help.title", comment: "") }
            static var message: String { ls("scheduled.help.message", comment: "") }
        }

        enum Associate {
            static var paymentHeader: String { ls("scheduled.associate.paymentHeader", comment: "") }
            static var candidatesHeader: String { ls("scheduled.associate.candidatesHeader", comment: "") }
        }

        enum VariableAmount {
            static var toggle: String { ls("scheduled.variableAmount.toggle", comment: "") }
            static var helper: String { ls("scheduled.variableAmount.helper", comment: "") }
            static var badge: String { ls("scheduled.variableAmount.badge", comment: "") }
        }

        enum GroupExpense {
            static var toggle: String { ls("scheduled.groupExpense.toggle", comment: "") }
            static var toggleHelper: String { ls("scheduled.groupExpense.toggleHelper", comment: "") }
            static var sectionTitle: String { ls("scheduled.groupExpense.sectionTitle", comment: "") }
            static var groupRow: String { ls("scheduled.groupExpense.groupRow", comment: "") }
            static var currencyRow: String { ls("scheduled.groupExpense.currencyRow", comment: "") }
            static var divisionRow: String { ls("scheduled.groupExpense.divisionRow", comment: "") }
            static var totalHint: String { ls("scheduled.groupExpense.totalHint", comment: "") }
            static var sharedBadge: String { ls("scheduled.groupExpense.sharedBadge", comment: "") }
            /// "Entre %d · %@ · Tu parte %@" — participantes, modo de división, tu parte.
            static func splitSummary(_ count: Int, _ mode: String, _ share: String) -> String {
                String(format: ls("scheduled.groupExpense.splitSummary", comment: ""), count, mode, share)
            }
        }

        enum Editor {
            static var recurrence: String { ls("scheduled.editor.recurrence", comment: "") }
            static var dayOfMonth: String { ls("scheduled.editor.day.of.month", comment: "") }
            static var isSubscription: String { ls("scheduled.is.subscription", comment: "") }
            static var onetime: String { ls("scheduled.recurrence.onetime", comment: "") }
            static var recurring: String { ls("scheduled.recurrence.recurring", comment: "") }
            static var every: String { ls("scheduled.every", comment: "") }
            static var whichDays: String { ls("scheduled.which.days", comment: "") }
            static var paymentDate: String { ls("scheduled.payment.date", comment: "") }
            static var startDate: String { ls("scheduled.start.date", comment: "") }
            static var hasEndDate: String { ls("scheduled.has.end.date", comment: "") }
            static var endDate: String { ls("scheduled.end.date", comment: "") }
            static var yearlyDate: String { ls("scheduled.yearly.date", comment: "") }
            static var account: String { ls("scheduled.editor.account", comment: "") }
            static var subcategory: String { ls("scheduled.editor.subcategory", comment: "") }
            static var preview: String { ls("scheduled.editor.preview", comment: "") }
            /// Estado de UN pago («Activo»). `common.active` es el rótulo de un filtro de Cuentas («Activas»).
            static var active: String { ls("scheduled.active", comment: "") }
            /// VoiceOver del ✓ apagado: «Para guardar, falta: cuenta y subcategoría».
            static func saveMissing(_ fields: String) -> String {
                String(format: ls("scheduled.editor.save.missing", comment: ""), fields)
            }
        }

        /// «Cada 2 meses»: la frecuencia de un pago que se repite cada N (N > 1) días, semanas, meses o años.
        enum Frequency {
            static func every(_ interval: Int, _ type: RecurrenceType) -> String {
                let key: String
                switch type {
                case .daily: key = "scheduled.frequency.every.days"
                case .weekly: key = "scheduled.frequency.every.weeks"
                case .monthly: key = "scheduled.frequency.every.months"
                case .yearly: key = "scheduled.frequency.every.years"
                }
                return String(format: ls(key, comment: ""), interval)
            }
        }

        enum Detail {
            static var frequency: String { ls("scheduled.detail.frequency", comment: "") }
            static var nextDate: String { ls("scheduled.detail.next.date", comment: "") }
            static var endDate: String { ls("scheduled.detail.end.date", comment: "") }
            static var upcoming: String { ls("scheduled.detail.upcoming", comment: "") }
            static var history: String { ls("scheduled.detail.history", comment: "") }
            static var infoNote: String { ls("scheduled.detail.info.note", comment: "") }
            static var statusInactive: String { ls("scheduled.status.inactive", comment: "") }
            static var statusSkipped: String { ls("scheduled.status.skipped", comment: "") }
            static var statusPaid: String { ls("scheduled.status.paid", comment: "") }
            static var statusOverdue: String { ls("scheduled.status.overdue", comment: "") }
            static var skip: String { ls("scheduled.skip", comment: "") }
            static var skipUndo: String { ls("scheduled.skip.undo", comment: "") }
            static var nextFirst: String { ls("scheduled.next.first", comment: "") }
            static var nextSecond: String { ls("scheduled.next.second", comment: "") }
            static var nextThird: String { ls("scheduled.next.third", comment: "") }
            static var associateTitle: String { ls("scheduled.associate.title", comment: "") }
            static var unlink: String { ls("scheduled.unlink", comment: "") }
            static var advance: String { ls("scheduled.advance", comment: "") }
            static var viewRecord: String { ls("scheduled.view.record", comment: "") }
        }
    }

    // MARK: - Settings

    enum Settings {
        static var title: String { ls("settings.title", comment: "") }
        static var detailPlaceholder: String { ls("settings.detailPlaceholder", comment: "iPad/ventana ancha: columna de detalle vacía en Ajustes") }
        static var theme: String { ls("settings.theme", comment: "") }
        static var themeDescription: String {
            ls("settings.themeDescription", comment: "")
        }
        static var currency: String { ls("settings.currency", comment: "") }
        static var appIcon: String { ls("settings.appIcon", comment: "") }
        static var appIconDescription: String {
            ls("settings.appIconDescription", comment: "")
        }
        static var personalization: String {
            ls("settings.personalization", comment: "")
        }
        static var personalizationDescription: String {
            ls("settings.personalizationDescription", comment: "")
        }
        static var sectionInterface: String { ls("settings.sectionInterface", comment: "") }
        static var sectionCalendar: String { ls("settings.sectionCalendar", comment: "") }
        static var sectionIndicators: String { ls("settings.sectionIndicators", comment: "") }
        static var sectionFormat: String { ls("settings.sectionFormat", comment: "") }
        static var accounts: String { ls("settings.accounts", comment: "") }
        static var categories: String { ls("settings.categories", comment: "") }
        static var tags: String { ls("settings.tags", comment: "") }
        static var notifications: String {
            ls("settings.notifications", comment: "")
        }
        static var favorites: String { ls("settings.favorites", comment: "") }
        static var budgets: String { ls("settings.budgets", comment: "") }
        static var budgetsFavorites: String {
            ls("settings.budgetsFavorites", comment: "")
        }
        static var budgetsFavoritesInfo: String {
            ls("settings.budgetsFavoritesInfo", comment: "")
        }
        static var budgetsFavoritesEmptyHint: String {
            ls("settings.budgetsFavoritesEmptyHint", comment: "")
        }
        static var budgetsFavoritesReorder: String {
            ls("settings.budgetsFavoritesReorder", comment: "")
        }
        static var tabBarConfig: String {
            ls("settings.tabBarConfig", comment: "")
        }
        static var tabBarConfigInfo: String {
            ls("settings.tabBarConfigInfo", comment: "")
        }
        static var tabBarConfigActive: String {
            ls("settings.tabBarConfigActive", comment: "")
        }
        static var tabBarConfigAvailable: String {
            ls("settings.tabBarConfigAvailable", comment: "")
        }
        static var tabBarConfigReorderHint: String {
            ls("settings.tabBarConfigReorderHint", comment: "")
        }
        static var tabBarConfigMinWarning: String {
            ls("settings.tabBarConfigMinWarning", comment: "")
        }
        static var customizeAISummary: String {
            ls("settings.customizeAISummary", comment: "")
        }
        static var customizeAISummaryHint: String {
            ls("settings.customizeAISummaryHint", comment: "")
        }
        static var tabBarConfigMaxWarning: String {
            ls("settings.tabBarConfigMaxWarning", comment: "")
        }
        static var plannedPayments: String {
            ls("settings.plannedPayments", comment: "")
        }
        static var voiceInputEnabled: String {
            ls("settings.voiceInputEnabled", comment: "")
        }
        static var voiceLanguage: String {
            ls("settings.voiceLanguage", comment: "")
        }
        static var appLanguage: String {
            ls("settings.appLanguage", comment: "")
        }
        /// Pie de «Idioma de la app». El cambio se aplica en caliente (`.languageDidChange` reconstruye la app):
        /// decía «Reinicia la app para aplicar el cambio», que era falso (auditoría UX 2.2, lote 16).
        static var appLanguageAppliesNow: String {
            ls("settings.appLanguageAppliesNow", comment: "Footer under the in-app language row: the change applies immediately")
        }
        static var imageInputEnabled: String {
            ls("settings.imageInputEnabled", comment: "")
        }
        static var resetData: String { ls("settings.resetData", comment: "") }
        static var version: String { ls("settings.version", comment: "") }
        static var light: String { ls("settings.light", comment: "") }
        static var dark: String { ls("settings.dark", comment: "") }
        static var system: String { ls("settings.system", comment: "") }
        static var themeIndigo: String { ls("settings.theme.indigo", comment: "") }
        static var themeRosa: String { ls("settings.theme.rosa", comment: "") }
        static var themeTeal: String { ls("settings.theme.teal", comment: "") }
        static var themeMinimalist: String { ls("settings.theme.minimalist", comment: "") }
        static var themeTranslucent: String { ls("settings.theme.translucent", comment: "") }
        static var themeLiquidGlass: String { ls("settings.theme.liquidGlass", comment: "") }
        static var defaultCurrency: String {
            ls("settings.defaultCurrency", comment: "")
        }
        static var currentIcon: String { ls("settings.currentIcon", comment: "") }
        static var deleteAllData: String {
            ls("settings.deleteAllData", comment: "")
        }
        static var currencyAndExchange: String {
            ls("settings.currencyAndExchange", comment: "")
        }
        static var currencyDescription: String {
            ls("settings.currencyDescription", comment: "")
        }
        static var preferredCurrency: String {
            ls("settings.preferredCurrency", comment: "")
        }
        static var exchangeRate: String { ls("settings.exchangeRate", comment: "") }
        /// El grupo de arriba de la tabla de tasas: las secundarias y las de tus cuentas.
        static var exchangeRateYours: String { ls("settings.exchangeRate.yours", comment: "") }
        static var secondaryCurrencies: String {
            ls("settings.secondaryCurrencies", comment: "")
        }
        static var secondaryCurrenciesHint: String {
            ls("settings.secondaryCurrenciesHint", comment: "")
        }
        static var showMoreCurrencies: String {
            ls("settings.showMoreCurrencies", comment: "")
        }
        static var recommendedCurrencies: String {
            ls("settings.recommendedCurrencies", comment: "")
        }

        /// Pie de Ajustes con la versión REAL del bundle. Antes era un texto fijo («Versión 1.0.0 (Build 1)»).
        static func versionInfo(version: String, build: String) -> String {
            String(format: ls("settings.versionInfo", comment: "Settings footer: %1$@ = marketing version, %2$@ = build"), version, build)
        }

        // Sections
        static var organization: String { ls("settings.organization", comment: "") }
        static var preferences: String { ls("settings.preferences", comment: "") }
        static var aiFeatures: String { ls("settings.aiFeatures", comment: "") }
        static var chatAssistant: String { ls("settings.chatAssistant", comment: "") }
        static var data: String { ls("settings.data", comment: "") }
        static var security: String { ls("settings.security", comment: "") }
        static var help: String { ls("settings.help", comment: "") }
        static var legal: String { ls("settings.legal", comment: "") }

        // Rows
        static var importData: String { ls("settings.importData", comment: "") }
        static var exportData: String { ls("settings.exportData", comment: "") }
        static var wipeData: String { ls("settings.wipeData", comment: "") }
        static var faceId: String { ls("settings.faceId", comment: "") }
        static var permissions: String { ls("settings.permissions", comment: "") }
        static var faceIDProtection: String { ls("settings.faceIDProtection", comment: "") }
        static var aiPrivacy: String { ls("settings.aiPrivacy", comment: "") }
        static var subscriptions: String {
            ls("settings.subscriptions", comment: "")
        }
        static var rateApp: String { ls("settings.rateApp", comment: "") }
        static var tutorials: String { ls("settings.tutorials", comment: "") }
        static var faq: String { ls("settings.faq", comment: "") }
        /// Ajustes › Ayuda › Novedades: volver a ver la hoja de la versión (UX 2.2 · L5-15).
        static var whatsNew: String { ls("settings.whatsNew", comment: "") }
        static var contact: String { ls("settings.contact", comment: "") }
        static var privacy: String { ls("settings.privacy", comment: "") }
        static var terms: String { ls("settings.terms", comment: "") }

        // system, light, dark removed (duplicates)

        static var defaultPeriod: String {
            ls("settings.defaultPeriod", comment: "")
        }
        static var defaultPeriodDescription: String {
            ls("settings.defaultPeriodDescription", comment: "")
        }
        static var colorfulIcons: String {
            ls("settings.colorfulIcons", comment: "")
        }
        static var colorfulIconsDescription: String {
            ls("settings.colorfulIconsDescription", comment: "")
        }
        static var colorfulIconsDisabledByTheme: String {
            ls("settings.colorfulIconsDisabledByTheme", comment: "")
        }
        static var firstWeekday: String {
            ls("settings.firstWeekday", comment: "")
        }
        static var firstWeekdayDescription: String {
            ls("settings.firstWeekdayDescription", comment: "")
        }
        static var sunday: String {
            ls("settings.sunday", comment: "")
        }
        static var monday: String {
            ls("settings.monday", comment: "")
        }
        static var widgetHints: String {
            ls("settings.widgetHints", comment: "")
        }
        static var widgetHintsDescription: String {
            ls("settings.widgetHintsDescription", comment: "")
        }
        static var showVariations: String {
            ls("settings.showVariations", comment: "")
        }
        static var showVariationsDescription: String {
            ls("settings.showVariationsDescription", comment: "")
        }
        static var averageLine: String {
            ls("settings.averageLine", comment: "")
        }
        static var averageLineDescription: String {
            ls("settings.averageLineDescription", comment: "")
        }
        static var averageLineOff: String {
            ls("settings.averageLine.off", comment: "")
        }
        static var averageLineTotal: String {
            ls("settings.averageLine.total", comment: "")
        }
        static var averageLineSegmented: String {
            ls("settings.averageLine.segmented", comment: "")
        }
        static var averageLineOffDescription: String {
            ls("settings.averageLine.offDescription", comment: "")
        }
        static var averageLineTotalDescription: String {
            ls("settings.averageLine.totalDescription", comment: "")
        }
        static var averageLineSegmentedDescription: String {
            ls("settings.averageLine.segmentedDescription", comment: "")
        }
        static var decimalPlaces: String {
            ls("settings.decimalPlaces", comment: "")
        }
        static var decimalPlacesDescription: String {
            ls("settings.decimalPlacesDescription", comment: "")
        }
        static var decimalsNone: String {
            ls("settings.decimalsNone", comment: "")
        }
        static var decimalsOne: String {
            ls("settings.decimalsOne", comment: "")
        }
        static var decimalsTwo: String {
            ls("settings.decimalsTwo", comment: "")
        }
        static var currencyFormat: String {
            ls("settings.currencyFormat", comment: "")
        }
        static var currencyFormatDescription: String {
            ls("settings.currencyFormatDescription", comment: "")
        }
        static var currencyCode: String {
            ls("settings.currencyCode", comment: "")
        }
        static var currencySymbol: String {
            ls("settings.currencySymbol", comment: "")
        }
        static var autoFocusField: String {
            ls("settings.autoFocusField", comment: "")
        }
        static var autoFocusFieldDescription: String {
            ls("settings.autoFocusFieldDescription", comment: "")
        }
        static var autoFocusAmount: String {
            ls("settings.autoFocusAmount", comment: "")
        }
        static var autoFocusNote: String {
            ls("settings.autoFocusNote", comment: "")
        }
        static var autoFocusNone: String {
            ls("settings.autoFocusNone", comment: "")
        }
        // resetData removed (duplicate)
        // deleteAllData removed (duplicate)
        static var deleteDataConfirmation: String {
            ls("settings.deleteDataConfirmation", comment: "")
        }
        // D4: `deleteDataWarning`/`wipeICloudWarning`/`wipeICloudWarningCloud`/`wipeGroupsExclusionNote`
        // RETIRADAS — el mensaje concatenado de Vaciar lo sustituyen las filas de la hoja de alcance.
        /// Fase 1 (C3): segunda confirmación corta de Vaciar.
        static var wipeDataSecondConfirmTitle: String {
            ls("settings.wipeDataSecondConfirmTitle", comment: "")
        }
        /// Aviso tras «Vaciar datos» con la persona en el Panel vacío (encargo S27i, texto de Jürgen del 2026-10-29).
        static var wipeLandingToast: String { ls("settings.wipeLandingToast", comment: "") }
        /// Fase 1 (§3.2): subtítulos de una línea de las filas de Ajustes.
        static var exportDataSubtitle: String { ls("settings.exportDataSubtitle", comment: "") }
        static var wipeDataSubtitle: String { ls("settings.wipeDataSubtitle", comment: "") }
        // D4: `deleteDataWarningGroupsOnly` RETIRADA — sustituida por las filas de la hoja (5a).
        // Cierre de sesión universal (H4 — privada y nube)
        /// La fila «Cerrar sesión» no lleva subtítulo desde el paso 9 del rediseño (2026-09-11): es el mismo
        /// verbo en las cuatro celdas, y el detalle de qué se borra vive en la hoja de alcance.
        static var signOut: String { ls("settings.signOut", comment: "") }
        static var signOutConfirmTitle: String { ls("settings.signOutConfirmTitle", comment: "") }
        static var signOutConfirmAction: String { ls("settings.signOutConfirmAction", comment: "") }
        // D4: `signOutConfirmMessage{Cloud,ICloud,Secondary,GroupsOnly}` RETIRADAS — el copy por-path
        // lo sustituyen las filas de la hoja de alcance (operación resuelta por `signOutScopeOperation`).
        // §3.3.5: pantalla "Tu cuenta de Yala" (mapa/explainer del enlace privado ↔ nube).
        static var yalaAccountRowTitle: String { ls("settings.yalaAccountRowTitle", comment: "") }
        static var yalaAccountRowSubtitle: String { ls("settings.yalaAccountRowSubtitle", comment: "") }
        static var yalaAccountTitle: String { ls("settings.yalaAccountTitle", comment: "") }
        static var yalaAccountMethodApple: String { ls("settings.yalaAccountMethodApple", comment: "") }
        static var yalaAccountMethodGoogle: String { ls("settings.yalaAccountMethodGoogle", comment: "") }
        static var yalaAccountMethodUnknown: String { ls("settings.yalaAccountMethodUnknown", comment: "") }
        static var yalaAccountLinkingNote: String { ls("settings.yalaAccountLinkingNote", comment: "") }
        static var yalaAccountDataLocationTitle: String { ls("settings.yalaAccountDataLocationTitle", comment: "") }
        static var yalaAccountDataLocationCloud: String { ls("settings.yalaAccountDataLocationCloud", comment: "") }
        static var yalaAccountDataLocationGroupsOnly: String { ls("settings.yalaAccountDataLocationGroupsOnly", comment: "") }
        /// Paso 9: solo grupos SIN sesión privada — no hay datos personales en ninguna parte.
        static var yalaAccountDataLocationGroupsOnlyNoPrivate: String { ls("settings.yalaAccountDataLocationGroupsOnlyNoPrivate", comment: "") }
        static var yalaAccountSignOutScope: String { ls("settings.yalaAccountSignOutScope", comment: "") }
        static var yalaAccountReturnICloud: String { ls("settings.yalaAccountReturnICloud", comment: "") }
        static var yalaAccountReturnICloudScope: String { ls("settings.yalaAccountReturnICloudScope", comment: "") }
        static var yalaAccountDeleteScope: String { ls("settings.yalaAccountDeleteScope", comment: "") }
        // §3.2: reorganización de Ajustes (subsección "Tu cuenta" + subtítulo de "Dónde viven tus datos").
        static var accountSubsectionTitle: String { ls("settings.accountSubsectionTitle", comment: "") }
        static var dataLocationSubtitleICloud: String { ls("settings.dataLocationSubtitleICloud", comment: "") }
        static var dataLocationSubtitleCloud: String { ls("settings.dataLocationSubtitleCloud", comment: "") }
        static var signOutBlockedTitle: String { ls("settings.signOutBlockedTitle", comment: "") }
        static var signOutBlockedMessage: String { ls("settings.signOutBlockedMessage", comment: "") }
        // H-2026-07-18-6 — espera/retry interno del sign-out solo-grupos
        static var signOutWorking: String { ls("settings.signOutWorking", comment: "") }
        static var signOutPendingTitle: String { ls("settings.signOutPendingTitle", comment: "") }
        static var signOutPendingMessage: String { ls("settings.signOutPendingMessage", comment: "") }
        /// «Cambios por subir: %d»: cuántos faltan, para que entre intentos se vea que avanza (pulido 2.3.1).
        static func signOutPendingProgress(_ count: Int) -> String { String(format: ls("settings.signOutPendingProgress", comment: ""), locale: AppLocale.current, count) }
        // Decisión del owner 2026-09-03 — la sesión de VISITA suma «salir igualmente» al aviso de
        // bloqueo: está en el móvil de otra persona y hay que devolverlo, así que un cierre que no se
        // puede completar la deja atrapada.
        static var signOutWaitButton: String { ls("settings.signOutWaitButton", comment: "") }
        static var signOutExitAnywayButton: String { ls("settings.signOutExitAnywayButton", comment: "") }
        // Paso 9 (2026-09-11): «Salir de Yala en este dispositivo» y «Cerrar sesión de grupos» RETIRADAS —
        // un solo verbo, «Cerrar sesión», en las cuatro celdas del ADR 2026-09-09.
        // Cierre PRIVADO: la espera del export de iCloud y su salida de emergencia avisada (decisión de
        // Jürgen, 2026-09-09) + la confirmación reforzada cuando no hay copia en iCloud.
        static var signOutExportPendingTitle: String { ls("settings.signOutExportPendingTitle", comment: "") }
        /// «Cambios de este dispositivo que aún no llegaron a iCloud: N.» El número va tras dos puntos a
        /// propósito: evita la concordancia de plural en los 16 idiomas.
        static func signOutExportPendingMessage(_ count: Int) -> String {
            String(format: ls("settings.signOutExportPendingMessage", comment: "Aviso de cierre de sesión con cambios sin subir a iCloud; %d = cuántos"), count)
        }
        /// Variante cuando el historial no se pudo leer: no hay número honesto que dar.
        static var signOutExportPendingMessageUnknown: String { ls("settings.signOutExportPendingMessageUnknown", comment: "") }
        static var signOutExportDiscardButton: String { ls("settings.signOutExportDiscardButton", comment: "") }
        // Cierre en la NUBE con un teléfono sin App Attest y cambios PERSONALES sin subir (decisión de Jürgen, 2026-09-15,
        // ticket `cloud-phone-without-app-attest-cannot-sign-out-with-personal-changes`): el aviso ofrece exportar los
        // movimientos, cerrar sesión perdiéndolos o dejarlo. Ver `CloudSignOutFlowLogic.BlockReason.personalAttestUnavailable`.
        static var signOutAttestTitle: String { ls("settings.signOutAttestTitle", comment: "") }
        /// El aviso, con la cifra tras dos puntos por lo mismo que `signOutExportPendingMessage`: la key entra en
        /// `L10nFormatAccessorsTests` y el plural no se arrastra a los 16 idiomas.
        static func signOutAttestMessage(_ count: Int) -> String {
            String(format: ls("settings.signOutAttestMessage", comment: "Cerrar sesión en la nube sin App Attest; %d = cambios personales que se pierden"), count)
        }
        /// Sin cifra: el recuento del outbox personal falló, así que no hay número honesto que dar.
        static var signOutAttestMessageUnknown: String { ls("settings.signOutAttestMessageUnknown", comment: "") }
        /// El botón que exporta todos los movimientos antes de decidir. Literal, como todo botón de `.alert`.
        static var signOutAttestExportButton: String { ls("settings.signOutAttestExportButton", comment: "") }
        /// El botón destructivo: nombra la pérdida, como el del aviso de grupos.
        static var signOutAttestLossButton: String { ls("settings.signOutAttestLossButton", comment: "") }
        /// El mismo hecho SIN salida, para un bloqueo de ese motivo cuya oferta ya no está.
        static var signOutAttestBlocked: String { ls("settings.signOutAttestBlocked", comment: "") }
        /// Cierre en la nube bloqueado con la sincronización parada porque no se pudo leer el registro de la migración
        /// (`CloudSignOutFlowLogic.BlockReason.syncStoppedNeedsUpdate`): la salida es reabrir o actualizar Yala, no la red.
        static var signOutSyncStoppedNeedsUpdate: String { ls("settings.signOutSyncStoppedNeedsUpdate", comment: "") }
        /// Cierre en la nube bloqueado porque este teléfono no consigue preparar para subir algunos cambios: el drain no
        /// termina en ninguna vuelta (`CloudSignOutFlowLogic.BlockReason.personalCaptureUnfinished`). No promete segundos: dice
        /// que no se pierde nada y que se cierre y abra Yala, o se actualice.
        static var signOutCaptureUnfinished: String { ls("settings.signOutCaptureUnfinished", comment: "") }
        /// Lo mismo con el paso entre la nube e iCloud a medias o fallido
        /// (`CloudSignOutFlowLogic.BlockReason.syncStoppedMidMigration`): la salida está en «Dónde viven tus datos».
        static var signOutSyncStoppedMidMigration: String { ls("settings.signOutSyncStoppedMidMigration", comment: "") }
        /// Lo mismo con el paso terminado pero el espejo de iCloud aún montado
        /// (`CloudSignOutFlowLogic.BlockReason.syncStoppedNeedsRelaunch`): la salida es reabrir Yala.
        static var signOutSyncStoppedNeedsRelaunch: String { ls("settings.signOutSyncStoppedNeedsRelaunch", comment: "") }
        /// La subida de tus cambios a la nube no llegó al servidor —sin red, un 5xx— y el cierre en la nube bloquea sin borrar
        /// nada (`CloudSignOutFlowLogic.BlockReason.personalUploadRetryLater`). El texto de `Groups.Errors.uploadRetryLater`,
        /// dicho de tus datos.
        static var signOutUploadRetryLater: String { ls("settings.signOutUploadRetryLater", comment: "") }
        /// La sesión en la nube caducó y quedan cambios sin subir (`CloudSignOutFlowLogic.BlockReason.cloudSessionExpired`).
        /// Nombra la puerta: «Dónde viven tus datos» y su «Iniciar sesión» (ticket
        /// `cloud-session-expiry-with-only-group-changes-has-no-sign-in-door`).
        static var signOutCloudSessionExpired: String { ls("settings.signOutCloudSessionExpired", comment: "") }
        /// Lo mismo cuando el aviso OFRECE perder los cambios de GRUPOS (ticket
        /// `groups-outbox-rows-without-a-live-session-have-no-exit`): nombra la puerta para subirlos y la salida para quien
        /// no puede entrar. Accessor-FUNCIÓN y cifra tras dos puntos, como `Groups.Errors.attestUnavailableSignOutLoss`.
        static func signOutCloudSessionExpiredGroupsLoss(_ count: Int) -> String {
            String(format: ls("settings.signOutCloudSessionExpiredGroupsLoss", comment: "Cerrar sesión en la nube con la sesión caducada; %d = cambios de grupos que se pierden"), count)
        }
        /// Sin cifra: el recuento del outbox de Grupos falló.
        static var signOutCloudSessionExpiredGroupsLossUnknown: String {
            ls("settings.signOutCloudSessionExpiredGroupsLossUnknown", comment: "")
        }
        /// Lo mismo cuando el aviso OFRECE exportar y perder los cambios PERSONALES (ticket
        /// `cloud-sign-out-with-an-expired-session-and-personal-changes-has-no-exit`): nombra la puerta para subirlos,
        /// ofrece exportar antes y dice qué se pierde, en la línea de `signOutAttestMessage`. Accessor-FUNCIÓN.
        static func signOutCloudSessionExpiredPersonalLoss(_ count: Int) -> String {
            String(format: ls("settings.signOutCloudSessionExpiredPersonalLoss", comment: "Cerrar sesión en la nube con la sesión caducada; %d = cambios personales que se pierden"), count)
        }
        /// Sin cifra: el recuento del outbox personal falló.
        static var signOutCloudSessionExpiredPersonalLossUnknown: String {
            ls("settings.signOutCloudSessionExpiredPersonalLossUnknown", comment: "")
        }
        /// El cierre soltó la sesión en la nube y la sesión SIGUE guardada: no se armó el borrado
        /// (`CloudSignOutFlowLogic.BlockReason.signOutSessionSurvived`, ticket `sign-out-exits-do-not-verify-the-cloud-session-closed`).
        static var signOutSessionSurvived: String { ls("settings.signOutSessionSurvived", comment: "") }
        /// El cierre de una sesión privada se paró con el paso de los datos entre iCloud y la nube fuera de reposo
        /// (`CloudSignOutFlowLogic.BlockReason.migrationInFlight`, ticket `private-sign-out-proceeds-with-a-migration-in-flight`).
        static var signOutMigrationInFlight: String { ls("settings.signOutMigrationInFlight", comment: "") }
        /// Lo mismo con el journal de la migración ilegible (`BlockReason.migrationUnreadable`).
        static var signOutMigrationUnreadable: String { ls("settings.signOutMigrationUnreadable", comment: "") }
        /// La exportación de ese aviso no encontró ningún movimiento que exportar.
        static var signOutAttestExportEmpty: String { ls("settings.signOutAttestExportEmpty", comment: "") }
        /// La exportación de ese aviso no pudo generar el archivo.
        static var signOutAttestExportFailed: String { ls("settings.signOutAttestExportFailed", comment: "") }

        /// **Aviso FIJO del canal personal** (2026-09-15, ticket
        /// `cloud-tab-does-not-say-this-phone-cannot-sync-personal-data`): el cuerpo que acompaña a
        /// `signOutAttestTitle` cuando el veredicto de App Attest es terminal y los datos personales viven en la
        /// nube. **Reusa ese título a propósito** —es el mismo hecho que ya cuentan los gestos que pueden perder
        /// algo— y vive en este namespace, junto a los seis `signOutAttest*`, para que la avería entera esté en un
        /// sitio; la superficie donde se pinta no decide el prefijo.
        ///
        /// Se diferencia de `signOutAttestBlocked`, que dice el hecho y para ahí, en que **este ofrece qué hacer**:
        /// usar otro teléfono, y exportar los datos, que el #175 ya construyó. Ver `CloudAttestNoticeLogic`.
        static var attestTerminalBanner: String { ls("settings.attestTerminalBanner", comment: "") }
        static var signOutNoCopyConfirmTitle: String { ls("settings.signOutNoCopyConfirmTitle", comment: "") }
        static var signOutNoCopyConfirmMessage: String { ls("settings.signOutNoCopyConfirmMessage", comment: "") }
        static var signOutNoCopyConfirmAction: String { ls("settings.signOutNoCopyConfirmAction", comment: "") }
        // Eliminar mi cuenta (G5-D1b — borrado GDPR, DARK)
        static var deleteAccount: String { ls("settings.deleteAccount", comment: "") }
        /// Fase 1 (§3.2): subtítulo de la fila "Eliminar mi cuenta".
        /// Fase 1 (§3.3.4): desvío cruzado del diálogo de eliminar cuenta hacia Vaciar.
        static var deleteAccountCrossReferHint: String {
            ls("settings.deleteAccountCrossReferHint", comment: "")
        }
        /// D5 (§3.3.4): aviso condicional de saldos pendientes en grupos (informa, no bloquea).
        static var deleteAccountDebtWarning: String {
            ls("settings.deleteAccountDebtWarning", comment: "")
        }
        /// D5 (§3.3.4): botón que lleva a la pestaña Grupos para saldar antes de borrar.
        static var deleteAccountViewGroups: String {
            ls("settings.deleteAccountViewGroups", comment: "")
        }
        /// D5 (§3.3.4): aviso (.cloud) de que la copia iCloud congelada pre-migración sobrevive.
        static var deleteAccountFrozenICloudNote: String {
            ls("settings.deleteAccountFrozenICloudNote", comment: "")
        }
        /// D5 (§3.3.4): huella legacy — el nombre persiste en zonas CloudKit tras el borrado.
        static var deleteAccountLegacyFootprintNote: String {
            ls("settings.deleteAccountLegacyFootprintNote", comment: "")
        }

        // MARK: - D4 · Hoja de alcance destructiva (§3.1/§3.3)
        // Etiquetas de fila compartidas + detalles por operación + notas de conservación. Las decide
        // `DestructiveScopeLogic`; aquí solo el mapeo token→string. La fila ☁️ es dinámica por `storageMode`.
        static var scopeDeviceLabel: String { ls("settings.scopeDeviceLabel", comment: "") }
        static var scopeICloudLabel: String { ls("settings.scopeICloudLabel", comment: "") }
        static var scopeCloudAccountLabel: String { ls("settings.scopeCloudAccountLabel", comment: "") }
        static var scopeGroupsLabel: String { ls("settings.scopeGroupsLabel", comment: "") }
        static var scopeUntouchedShort: String { ls("settings.scopeUntouchedShort", comment: "") }
        static var scopeForgetGroups: String { ls("settings.scopeForgetGroups", comment: "") }
        static var scopePersonalInICloud: String { ls("settings.scopePersonalInICloud", comment: "") }
        static var wipeScopeDevice: String { ls("settings.wipeScopeDevice", comment: "") }
        static var wipeScopeDeviceGroupsOnly: String { ls("settings.wipeScopeDeviceGroupsOnly", comment: "") }
        /// Vaciar en privada: el borrado sale de iCloud, así que alcanza a los dispositivos cuyos datos
        /// personales viven en ESE iCloud — y a ningún otro. **No nombra el Apple ID** (decisión de Jürgen,
        /// 2026-09-14): desde que la señal de vaciado solo la obedece un dispositivo con los datos de ese
        /// iCloud, un iPad prestado o con la cuenta de Yala no la cumple, y prometerlo era falso.
        static var wipeScopeCloudICloudPersonal: String { ls("settings.wipeScopeCloudICloudPersonal", comment: "") }
        static var wipeScopeCloudAccount: String { ls("settings.wipeScopeCloudAccount", comment: "") }
        static var wipeScopeGroups: String { ls("settings.wipeScopeGroups", comment: "") }
        static var wipeScopeConservation: String { ls("settings.wipeScopeConservation", comment: "") }
        static var wipeScopeMultiDeviceResidual: String { ls("settings.wipeScopeMultiDeviceResidual", comment: "") }
        static var wipeScopeGroupsDebt: String { ls("settings.wipeScopeGroupsDebt", comment: "") }
        static var wipeExportBeforeButton: String { ls("settings.wipeExportBeforeButton", comment: "") }
        static var wipeExportBeforeCloudCaption: String { ls("settings.wipeExportBeforeCloudCaption", comment: "") }
        // D10 — batch "salir de todos mis grupos"
        static var batchLeaveTitle: String { ls("settings.batchLeaveTitle", comment: "") }
        static var batchLeaveProgress: String { ls("settings.batchLeaveProgress", comment: "") }
        static var batchLeaveAllDone: String { ls("settings.batchLeaveAllDone", comment: "") }
        static var batchLeaveSomeNeedDecision: String { ls("settings.batchLeaveSomeNeedDecision", comment: "") }
        static var batchLeaveNoneLeft: String { ls("settings.batchLeaveNoneLeft", comment: "") }
        static var batchLeaveStatLeft: String { ls("settings.batchLeaveStatLeft", comment: "") }
        static var batchLeaveStatTransferred: String { ls("settings.batchLeaveStatTransferred", comment: "") }
        static var batchLeaveNeedsDecisionHeader: String { ls("settings.batchLeaveNeedsDecisionHeader", comment: "") }
        static var batchLeaveNeedsDecisionBody: String { ls("settings.batchLeaveNeedsDecisionBody", comment: "") }
        static var batchLeaveReasonManual: String { ls("settings.batchLeaveReasonManual", comment: "") }
        static var batchLeaveReasonDebt: String { ls("settings.batchLeaveReasonDebt", comment: "") }
        static var batchLeaveReasonFailed: String { ls("settings.batchLeaveReasonFailed", comment: "") }
        static var batchLeaveDone: String { ls("settings.batchLeaveDone", comment: "") }
        // D3 — botón «Detener» del batch
        static var batchLeaveStop: String { ls("settings.batchLeaveStop", comment: "") }
        static var batchLeaveStopped: String { ls("settings.batchLeaveStopped", comment: "") }
        static var batchLeaveStoppedBody: String { ls("settings.batchLeaveStoppedBody", comment: "") }
        static var batchLeaveStatSkipped: String { ls("settings.batchLeaveStatSkipped", comment: "") }
        static var deleteAccountScopeDeviceCloud: String { ls("settings.deleteAccountScopeDeviceCloud", comment: "") }
        static var deleteAccountScopeDeviceGroupsOnly: String { ls("settings.deleteAccountScopeDeviceGroupsOnly", comment: "") }
        static var deleteAccountScopeCloudCloud: String { ls("settings.deleteAccountScopeCloudCloud", comment: "") }
        static var deleteAccountScopeCloudGroupsOnly: String { ls("settings.deleteAccountScopeCloudGroupsOnly", comment: "") }
        static var deleteAccountScopeGroups: String { ls("settings.deleteAccountScopeGroups", comment: "") }
        static var signOutScopeDevicePrivate: String { ls("settings.signOutScopeDevicePrivate", comment: "") }
        static var signOutScopeCloudPrivate: String { ls("settings.signOutScopeCloudPrivate", comment: "") }
        static var signOutScopeDeviceCloud: String { ls("settings.signOutScopeDeviceCloud", comment: "") }
        static var signOutScopeCloudCloud: String { ls("settings.signOutScopeCloudCloud", comment: "") }
        static var signOutScopeDeviceNoCopy: String { ls("settings.signOutScopeDeviceNoCopy", comment: "") }
        static var signOutScopeCloudNoCopy: String { ls("settings.signOutScopeCloudNoCopy", comment: "") }
        static var signOutNoCopyWarning: String { ls("settings.signOutNoCopyWarning", comment: "") }
        static var signOutScopeConservationPrivate: String { ls("settings.signOutScopeConservationPrivate", comment: "") }
        static var signOutScopeConservationCloud: String { ls("settings.signOutScopeConservationCloud", comment: "") }
        static var signOutScopeConservationGroups: String { ls("settings.signOutScopeConservationGroups", comment: "") }
        static var signOutScopeConservationPrivateWithGroups: String { ls("settings.signOutScopeConservationPrivateWithGroups", comment: "") }

        static var deleteAccountConfirmTitle: String { ls("settings.deleteAccountConfirmTitle", comment: "") }
        // D4: `deleteAccountConfirmMessage{Cloud,GroupsOnly}` RETIRADAS — la línea `.base` se reparte en
        // las 3 filas de la hoja; las condicionales (deudas/desvío/copia congelada/huella) se conservan.
        static var deleteAccountContinue: String { ls("settings.deleteAccountContinue", comment: "") }
        static var deleteAccountFinalTitle: String { ls("settings.deleteAccountFinalTitle", comment: "") }
        static var deleteAccountFinalMessage: String { ls("settings.deleteAccountFinalMessage", comment: "") }
        static var deleteAccountFinalAction: String { ls("settings.deleteAccountFinalAction", comment: "") }
        static var deleteAccountErrorTitle: String { ls("settings.deleteAccountErrorTitle", comment: "") }
        static var deleteAccountErrorMessage: String { ls("settings.deleteAccountErrorMessage", comment: "") }
        static var deleteAccountRetry: String { ls("settings.deleteAccountRetry", comment: "") }
        static var delete: String { ls("settings.delete", comment: "") }
        static var cancel: String { ls("settings.cancel", comment: "") }
        static var iconOriginal: String { ls("settings.iconOriginal", comment: "") }
        static var iconDark: String { ls("settings.iconDark", comment: "") }
        static var iconLight: String { ls("settings.iconLight", comment: "") }
        static var iconNeon: String { ls("settings.iconNeon", comment: "") }
        static var deleteAllDataAction: String {
            ls("settings.deleteAllDataAction", comment: "")
        }
        static var deletingData: String {
            ls("settings.deletingData", comment: "")
        }
        static var appIconTitle: String {
            ls("settings.appIconTitle", comment: "")
        }
        static var iconNotSupported: String {
            ls("settings.iconNotSupported", comment: "")
        }
        static func iconChangeFailed(_ error: String) -> String {
            String(format: ls("settings.iconChangeFailed", comment: ""), error)
        }
        static var deleteDataError: String {
            ls("settings.deleteDataError", comment: "")
        }
        static var deleteDataUnknownError: String {
            ls("settings.deleteDataUnknownError", comment: "")
        }

        // Expenses Only Mode
        static var sectionUsageMode: String { ls("settings.sectionUsageMode", comment: "") }
        static var expensesOnlyMode: String { ls("settings.expensesOnlyMode", comment: "") }
        // A0-Bridge: Group visibility settings
        static var sectionGroups: String { ls("settings.sectionGroups", comment: "") }
        static var sectionGroupsHint: String { ls("settings.sectionGroupsHint", comment: "") }
        static var includeGroupsInPanelTotal: String { ls("settings.includeGroupsInPanelTotal", comment: "") }
        static var includeGroupTransactionsInStats: String { ls("settings.includeGroupTransactionsInStats", comment: "") }
        static var expensesOnlyModeDescription: String { ls("settings.expensesOnlyModeDescription", comment: "") }
        static var expensesOnlyActivateTitle: String { ls("settings.expensesOnlyActivateTitle", comment: "") }
        static var expensesOnlyActivateMessage: String { ls("settings.expensesOnlyActivateMessage", comment: "") }
        static var expensesOnlyActivateConfirm: String { ls("settings.expensesOnlyActivateConfirm", comment: "") }
        static var expensesOnlyDeactivateTitle: String { ls("settings.expensesOnlyDeactivateTitle", comment: "") }
        static var expensesOnlyDeactivateMessage: String { ls("settings.expensesOnlyDeactivateMessage", comment: "") }
        static var expensesOnlyDeactivateConfirm: String { ls("settings.expensesOnlyDeactivateConfirm", comment: "") }
        static var expensesOnlyActive: String { ls("settings.expensesOnlyActive", comment: "") }
        static var categoryHidden: String { ls("settings.categoryHidden", comment: "") }
    }

    // MARK: - Support

    enum Support {
        static var title: String { ls("support.title", comment: "") }
        static var type: String { ls("support.type", comment: "") }
        static var typeError: String { ls("support.typeError", comment: "") }
        static var typeImprovement: String { ls("support.typeImprovement", comment: "") }
        static var typeIdea: String { ls("support.typeIdea", comment: "") }
        static var message: String { ls("support.message", comment: "") }
        static var messagePlaceholder: String { ls("support.messagePlaceholder", comment: "") }
        static var send: String { ls("support.send", comment: "") }
        /// Aviso cuando iOS no puede abrir `mailto:` (no hay app de correo): el formulario se queda abierto.
        static var noMailTitle: String { ls("support.noMailTitle", comment: "Alert title when no email app can open the support message") }
        static func noMailMessage(_ email: String) -> String {
            String(format: ls("support.noMailMessage", comment: "Alert body: %@ = support email address"), email)
        }
        static var copyMessage: String { ls("support.copyMessage", comment: "Button that copies the support message to the clipboard") }
    }

    // MARK: - Profile

    enum Profile {
        static var defaultName: String { ls("profile.defaultName", comment: "") }
        static var title: String { ls("profile.title", comment: "") }
        static var edit: String { ls("profile.edit", comment: "") }
        static var importSuccess: String { ls("profile.importSuccess", comment: "") }
        static var importError: String { ls("profile.importError", comment: "") }
        static var appearance: String { ls("profile.appearance", comment: "") }
        static var personalDetails: String {
            ls("profile.personalDetails", comment: "")
        }
        static var changePhoto: String { ls("profile.changePhoto", comment: "") }
        static var addPhoto: String { ls("profile.addPhoto", comment: "") }
        static var yourName: String { ls("profile.yourName", comment: "") }
        static var aliasPlaceholder: String {
            ls("profile.aliasPlaceholder", comment: "")
        }
        static var characters: String { ls("profile.characters", comment: "") }
        static var aliasHelper: String { ls("profile.aliasHelper", comment: "") }
        static var privacyTitle: String { ls("profile.privacyTitle", comment: "") }
        static var privacyDesc: String { ls("profile.privacyDesc", comment: "") }
        static var aliasFutureNote: String {
            ls("profile.aliasFutureNote", comment: "")
        }
        static var proMember: String {
            ls("profile.proMember", comment: "Pro member subtitle")
        }
        /// Nombre visible de cada icono de perfil (`IconPickerSheet`). Antes eran literales en español en los 16 idiomas.
        static var iconPerson: String { ls("profile.icon.person", comment: "Name of a profile avatar icon") }
        static var iconSmiley: String { ls("profile.icon.smiley", comment: "Name of a profile avatar icon") }
        static var iconStar: String { ls("profile.icon.star", comment: "Name of a profile avatar icon") }
        static var iconHeart: String { ls("profile.icon.heart", comment: "Name of a profile avatar icon") }
        static var iconBolt: String { ls("profile.icon.bolt", comment: "Name of a profile avatar icon") }
        static var iconCrown: String { ls("profile.icon.crown", comment: "Name of a profile avatar icon") }
        static var iconLeaf: String { ls("profile.icon.leaf", comment: "Name of a profile avatar icon") }
        static var iconFlame: String { ls("profile.icon.flame", comment: "Name of a profile avatar icon") }
        static var iconMoon: String { ls("profile.icon.moon", comment: "Name of a profile avatar icon") }
        static var iconSun: String { ls("profile.icon.sun", comment: "Name of a profile avatar icon") }
        static var iconCloud: String { ls("profile.icon.cloud", comment: "Name of a profile avatar icon") }
        static var iconDrop: String { ls("profile.icon.drop", comment: "Name of a profile avatar icon") }
        static var editAvatar: String { ls("profile.editAvatar", comment: "") }
    }

    // MARK: - Common

    enum Common {
        static var accept: String { ls("common.accept", comment: "") }
        static var name: String { ls("common.name", comment: "") }
        static var alias: String { ls("common.alias", comment: "") }
        static var color: String { ls("common.color", comment: "") }
        static var icon: String { ls("common.icon", comment: "") }
        static var changeIcon: String { ls("common.changeIcon", comment: "") }
        static var search: String { ls("common.search", comment: "") }
        static var loading: String { ls("common.loading", comment: "") }
        static var error: String { ls("common.error", comment: "") }
        static var success: String { ls("common.success", comment: "") }
        static var unknownError: String { ls("common.unknownError", comment: "") }
        static var saveError: String { ls("common.saveError", comment: "") }
        static var deleteError: String { ls("common.deleteError", comment: "") }
        static var dataPrivacy: String { ls("common.dataPrivacy", comment: "") }
        static var active: String { ls("common.active", comment: "") }
        static var inactive: String { ls("common.inactive", comment: "") }
        static var hidden: String { ls("common.hidden", comment: "") }
        static var archived: String { ls("common.archived", comment: "") }
        static var recent: String { ls("common.recent", comment: "") }
        static var updatingRecords: String {
            ls("common.updatingRecords", comment: "")
        }
        static var recalculatingConversions: String {
            ls("common.recalculatingConversions", comment: "")
        }
        static var next: String { ls("common.next", comment: "") }
        static var vs: String { ls("common.vs", comment: "Separator between current and previous amount in chart comparisons") }
        static var moreOptions: String { ls("common.moreOptions", comment: "") }
        static var comingSoon: String { ls("common.comingSoon", comment: "") }
        static var all: String { ls("common.all", comment: "") }
        static var others: String { ls("common.others", comment: "") }
        static var remaining: String { ls("common.remaining", comment: "") }
        static var uncategorized: String { ls("common.uncategorized", comment: "") }
        static var date: String { ls("common.date", comment: "") }
        static var amount: String { ls("common.amount", comment: "") }
        static var base: String { ls("common.base", comment: "") }
        static var selectedDate: String { ls("common.selectedDate", comment: "") }
        static var selectedValue: String { ls("common.selectedValue", comment: "") }
        static var selectColor: String { ls("common.selectColor", comment: "") }
        static var useThisColor: String { ls("common.useThisColor", comment: "") }
        static var newColor: String { ls("common.newColor", comment: "") }
        static var understood: String { ls("common.understood", comment: "") }
        static var cannotUndo: String { ls("common.cannotUndo", comment: "") }
        static var general: String { ls("common.general", comment: "") }
        static var status: String { ls("common.status", comment: "") }
        static var actions: String { ls("common.actions", comment: "") }
        static var lastUpdate: String { ls("common.lastUpdate", comment: "") }
        static var cancel: String { ls("action.cancel", comment: "") }
        static var apply: String { ls("common.apply", comment: "Apply action") }
        static var selected: String { ls("common.selected", comment: "") }
        static var details: String { ls("common.details", comment: "") }
        static var select: String { ls("common.select", comment: "") }
        static var seeAll: String { ls("common.seeAll", comment: "") }
        static var none: String { ls("common.none", comment: "") }
        static var ok: String { ls("common.ok", comment: "") }
    }

    // MARK: - Widgets

    enum Widget {
        static var today: String { ls("widget.today", comment: "") }
        static var noData: String { ls("widget.noData", comment: "") }
        static var loading: String { ls("widget.loading", comment: "") }
        static var visible: String { ls("widget.visible", comment: "") }
        static var summary: String { ls("widget.summary", comment: "") }
        static var list: String { ls("widget.list", comment: "") }
        static var calendar: String { ls("widget.calendar", comment: "") }
        static var preferencesDescription: String {
            ls("widget.preferences.description", comment: "")
        }
        static var resetLayout: String { ls("widget.resetLayout", comment: "") }
        static var alwaysVisible: String { ls("widget.alwaysVisible", comment: "") }
        static var fixedPosition: String { ls("widget.fixedPosition", comment: "") }
        static var sizeLabel: String { ls("widget.sizeLabel", comment: "") }
        static var chatFabToggle: String { ls("widget.chatFab.toggle", comment: "") }
        static var chatFabDescription: String { ls("widget.chatFab.description", comment: "") }
        static var chatFabHint: String { ls("widget.chatFab.hint", comment: "") }
        static var aiCapabilitiesHeader: String { ls("widget.aiCapabilities.header", comment: "") }
        static var main: String { ls("widget.main", comment: "") }
        static var topCategories: String { ls("widget.topCategories", comment: "") }
        static var topSubcategories: String {
            ls("widget.topSubcategories", comment: "")
        }

        static var subcategories: String { ls("widget.subcategories", comment: "") }
        static var categories: String { ls("widget.categories", comment: "") }
        static var noExpensesPeriod: String {
            ls("widget.noExpensesPeriod", comment: "")
        }
        static var noExpensesSubcategoriesPeriod: String {
            ls("widget.noExpensesSubcategoriesPeriod", comment: "")
        }
        static var noExpensesNeedPeriod: String {
            ls("widget.noExpensesNeedPeriod", comment: "")
        }
        static var noExpensesDescriptionCategories: String {
            ls("widget.noExpensesDescriptionCategories", comment: "")
        }
        static var noExpensesDescriptionSubcategories: String {
            ls("widget.noExpensesDescriptionSubcategories", comment: "")
        }
        static var of: String { ls("widget.of", comment: "") }
        static var ofTotal: String { ls("widget.ofTotal", comment: "") }
        static var ofExpense: String { ls("widget.ofExpense", comment: "") }
        static var categoryAbbr: String { ls("widget.categoryAbbr", comment: "") }
        static var distributionByCategory: String {
            ls("widget.distributionByCategory", comment: "")
        }
        static var distributionBySubcategory: String {
            ls("widget.distributionBySubcategory", comment: "")
        }
        static var distributionByNeed: String {
            ls("widget.distributionByNeed", comment: "")
        }
        static var distributionByTag: String {
            ls("widget.distributionByTag", comment: "")
        }
        static var noDataForPeriod: String {
            ls("widget.noDataForPeriod", comment: "")
        }
        static func selectCurrencies(_ currency: String) -> String {
            String(format: ls("widget.selectCurrencies", comment: ""), currency)
        }
        static var currenciesToCompare: String {
            ls("widget.currenciesToCompare", comment: "")
        }
        static var noRecordsForFilters: String {
            ls("widget.noRecordsForFilters", comment: "")
        }
        static var recordsWillAppear: String {
            ls("widget.recordsWillAppear", comment: "")
        }
        static var total: String { ls("widget.total", comment: "") }
        static var average: String { ls("widget.average", comment: "") }

        // Widget Hints
        enum Hint {
            static var trend: String {
                ls("widget.hint.trend", comment: "")
            }
            static var topCategories: String {
                ls("widget.hint.topCategories", comment: "")
            }
            static var topSubcategories: String {
                ls("widget.hint.topSubcategories", comment: "")
            }
            static var categoriesPie: String {
                ls("widget.hint.categoriesPie", comment: "")
            }
            static var subcategoriesPie: String {
                ls("widget.hint.subcategoriesPie", comment: "")
            }
            static var tagsPie: String {
                ls("widget.hint.tagsPie", comment: "")
            }
            static var needTrend: String {
                ls("widget.hint.needTrend", comment: "")
            }
            static var cashFlow: String {
                ls("widget.hint.cashFlow", comment: "")
            }
            static var recentRecords: String {
                ls("widget.hint.recentRecords", comment: "")
            }
            static var budgets: String {
                ls("widget.hint.budgets", comment: "")
            }
            static var exchangeRate: String {
                ls("widget.hint.exchangeRate", comment: "")
            }
            static var scheduledPayments: String {
                ls("widget.hint.scheduledPayments", comment: "")
            }
            static var spendingAnalysis: String {
                ls("widget.hint.spendingAnalysis", comment: "")
            }
            static var incomeAnalysis: String {
                ls("widget.hint.incomeAnalysis", comment: "")
            }
        }
    }

    // MARK: - Widget Types

    enum WidgetType {
        static var trend: String { ls("widgetType.trend", comment: "") }
        static var topSpending: String { ls("widgetType.topSpending", comment: "") }
        static var topSubcategories: String {
            ls("widgetType.topSubcategories", comment: "")
        }
        static var cashFlow: String { ls("widgetType.cashFlow", comment: "") }
        static var categoriesPie: String {
            ls("widgetType.categoriesPie", comment: "")
        }
        static var subcategoriesPie: String {
            ls("widgetType.subcategoriesPie", comment: "")
        }
        static var latestRecords: String {
            ls("widgetType.latestRecords", comment: "")
        }
        static var expensesByNeed: String {
            ls("widgetType.expensesByNeed", comment: "")
        }
        static var expensesByTag: String {
            ls("widgetType.expensesByTag", comment: "")
        }
        static var exchangeRate: String {
            ls("widgetType.exchangeRate", comment: "")
        }
        static var budgets: String {
            ls("widgetType.budgets", comment: "")
        }
        static var scheduledPayments: String {
            ls("widgetType.scheduledPayments", comment: "")
        }
        static var weekdayBar: String {
            ls("widgetType.weekdayBar", comment: "")
        }
    }

    // MARK: - Budgets

    enum Budgets {
        /// «N días restantes», en singular cuando queda uno: el último día del presupuesto todavía
        /// cuenta (decisión de Jürgen, 2026-09-06).
        static func daysRemaining(_ days: Int) -> String {
            days == 1
                ? ls("budgets.days.remaining.one", comment: "")
                : String(format: ls("budgets.days.remaining", comment: ""), "\(days)")
        }

        enum Widget {
            static var selectFavorites: String {
                ls("budgets.widget.selectFavorites", comment: "")
            }
            static var noFavoritesTitle: String {
                ls("budgets.widget.noFavorites.title", comment: "")
            }
            static var noFavoritesMessage: String {
                ls("budgets.widget.noFavorites.message", comment: "")
            }
        }

        static var emptyTitle: String { ls("budgets.empty.title", comment: "") }

        /// Vacío de UN tipo de período: «Aún no tienes presupuestos anuales». El genérico («Aún no tienes
        /// presupuestos») mentía a quien tiene presupuestos de otro tipo (auditoría UX 2.2, lote 9).
        static func emptyTitle(for periodType: BudgetPeriodType) -> String {
            switch periodType {
            case .weekly: ls("budgets.empty.weekly.title", comment: "")
            case .monthly: ls("budgets.empty.monthly.title", comment: "")
            case .yearly: ls("budgets.empty.yearly.title", comment: "")
            case .unique: ls("budgets.empty.unique.title", comment: "")
            }
        }

        /// Estado de UN presupuesto («Activo» / «Inactivo»). `BudgetStatus.localizedName` es el rótulo de una
        /// SECCIÓN de la lista («Activos») y `common.active` el de un filtro («Activas»).
        static func state(isActive: Bool) -> String {
            isActive ? ls("budgets.state.active", comment: "") : ls("budgets.state.inactive", comment: "")
        }

        /// VoiceOver de la línea del límite en las gráficas («Límite: S/ 600.00»).
        static func chartLimitAccessibility(_ amount: String) -> String {
            String(format: ls("budgets.charts.limitAccessibility", comment: ""), amount)
        }
        static var emptyMessage: String { ls("budgets.empty.message", comment: "") }

        // Shared expenses
        static var includeSharedExpenses: String { ls("budgets.includeSharedExpenses", comment: "") }
        static var includeSharedExpensesHint: String { ls("budgets.includeSharedExpensesHint", comment: "") }

        // Alert notifications
        static var alertsTitle: String {
            ls("budgets.alerts.title", comment: "")
        }
        static var alertsEnable: String {
            ls("budgets.alerts.enable", comment: "")
        }
        static var alertsThresholds: String {
            ls("budgets.alerts.thresholds", comment: "")
        }
        /// "Presupuesto \"%@\" al 50%% — %@ de %@ gastados" (name, spent, limit)
        static func alertMessage50(_ name: String, _ spent: String, _ limit: String) -> String {
            String(format: ls("budgets.alerts.message.50", comment: ""), name, spent, limit)
        }

        /// "Presupuesto \"%@\" al 75%% — %@ de %@ gastados" (name, spent, limit)
        static func alertMessage75(_ name: String, _ spent: String, _ limit: String) -> String {
            String(format: ls("budgets.alerts.message.75", comment: ""), name, spent, limit)
        }

        /// "Cuidado: \"%@\" casi agotado — %@ de %@" (name, spent, limit)
        static func alertMessage90(_ name: String, _ spent: String, _ limit: String) -> String {
            String(format: ls("budgets.alerts.message.90", comment: ""), name, spent, limit)
        }

        /// "Presupuesto \"%@\" agotado — Gastaste %@ de %@" (name, spent, limit)
        static func alertMessage100(_ name: String, _ spent: String, _ limit: String) -> String {
            String(format: ls("budgets.alerts.message.100", comment: ""), name, spent, limit)
        }

        /// Hint when budget alerts are globally disabled
        static var alertsGlobalDisabledHint: String { ls("budgets.alerts.globalDisabledHint", comment: "") }

        /// Accessibility label for the period type segmented picker
        static var periodTypeLabel: String { ls("budgets.period.typeLabel", comment: "") }
        /// Placeholder for the custom alert threshold field (1–100)
        static var thresholdPlaceholder: String { ls("budgets.alerts.thresholdPlaceholder", comment: "") }
    }

    // MARK: - Budget Detail

    enum BudgetDetail {
        static var infoTitle: String { ls("budgets.detail.info", comment: "") }
        static var period: String { ls("budgets.detail.period", comment: "") }
        static var accounts: String { ls("budgets.detail.accounts", comment: "") }
        static var categories: String { ls("budgets.detail.categories", comment: "") }
        static var tags: String { ls("budgets.detail.tags", comment: "") }
        static var needs: String { ls("budgets.detail.needs", comment: "") }
        static var alerts: String { ls("budgets.detail.alerts", comment: "") }
        static var allAccounts: String { ls("budgets.detail.allAccounts", comment: "") }
        static var allCategories: String { ls("budgets.detail.allCategories", comment: "") }
        static var subcategories: String { ls("budgets.detail.subcategories", comment: "") }
        static var allSubcategories: String { ls("budgets.detail.allSubcategories", comment: "") }
        static var notFound: String { ls("budgets.detail.notFound", comment: "") }
        static var statusTitle: String { ls("budgets.detail.status", comment: "") }
        static var chartsTitle: String { ls("budgets.charts.title", comment: "") }
        static var chartsCompliance: String { ls("budgets.charts.compliance", comment: "") }
        static var chartsDailySpending: String { ls("budgets.charts.dailySpending", comment: "") }
        static var chartsCategoryBreakdown: String { ls("budgets.charts.categoryBreakdown", comment: "") }
        static var chartsNoData: String { ls("budgets.charts.noData", comment: "") }
    }

    // MARK: - Planning

    enum Planning {
        static var title: String { ls("planning.title", comment: "") }
        static var detailPlaceholder: String { ls("planning.detailPlaceholder", comment: "iPad/ventana ancha: columna de detalle vacía en Planificación") }
        static var budgets: String { ls("planning.budgets", comment: "") }
        static var goals: String { ls("planning.goals", comment: "") }
        static var comingSoon: String { ls("planning.comingSoon", comment: "") }
        static var scheduledPayments: String {
            ls("planning.scheduledPayments", comment: "")
        }

        enum Scheduled {
            static var totalLabel: String { ls("planning.scheduled.totalLabel", comment: "") }
        }

        enum BudgetCharts {
            static var historyTitle: String { ls("planning.budgetCharts.historyTitle", comment: "") }
            static var historyHint: String { ls("planning.budgetCharts.historyHint", comment: "") }
            static var spendingTitle: String { ls("planning.budgetCharts.spendingTitle", comment: "") }
            static var spendingHint: String { ls("planning.budgetCharts.spendingHint", comment: "") }
            static var byCategoryTitle: String { ls("planning.budgetCharts.byCategoryTitle", comment: "") }
            static var byCategoryHint: String { ls("planning.budgetCharts.byCategoryHint", comment: "") }
            static func spentOf(_ spent: String, _ limit: String) -> String {
                String(format: ls("planning.budgetCharts.spentOf", comment: ""), spent, limit)
            }
            static var recordsTitle: String { ls("planning.budgetCharts.recordsTitle", comment: "") }
            static var recordsHint: String { ls("planning.budgetCharts.recordsHint", comment: "") }
            static var recordsEmpty: String { ls("planning.budgetCharts.recordsEmpty", comment: "") }
            static func recordsMore(_ count: Int) -> String {
                String(format: ls("planning.budgetCharts.recordsMore", comment: ""), count)
            }
        }
    }

    // MARK: - Profile
    // MARK: - Icon Picker

    enum IconPicker {
        static var title: String { ls("iconPicker.title", comment: "") }
        static var preview: String { ls("iconPicker.preview", comment: "") }
        static var shopping: String { ls("iconPicker.shopping", comment: "") }
        static var food: String { ls("iconPicker.food", comment: "") }
        static var transport: String {
            ls("iconPicker.transport", comment: "")
        }
        static var finance: String { ls("iconPicker.finance", comment: "") }
        static var home: String { ls("iconPicker.home", comment: "") }
        static var services: String { ls("iconPicker.services", comment: "") }
        static var entertainment: String {
            ls("iconPicker.entertainment", comment: "")
        }
        static var sports: String { ls("iconPicker.sports", comment: "") }
        static var health: String { ls("iconPicker.health", comment: "") }
        static var personalCare: String {
            ls("iconPicker.personalCare", comment: "")
        }
        static var education: String {
            ls("iconPicker.education", comment: "")
        }
        static var work: String { ls("iconPicker.work", comment: "") }
        static var pets: String { ls("iconPicker.pets", comment: "") }
        static var need: String { ls("iconPicker.need", comment: "") }
        static var tech: String { ls("iconPicker.tech", comment: "") }
        static var travel: String { ls("iconPicker.travel", comment: "") }
        static var communication: String {
            ls("iconPicker.communication", comment: "")
        }
        static var tools: String { ls("iconPicker.tools", comment: "") }
        static var security: String { ls("iconPicker.security", comment: "") }
        static var symbols: String { ls("iconPicker.symbols", comment: "") }
        static var direction: String {
            ls("iconPicker.direction", comment: "")
        }
        static var other: String { ls("iconPicker.other", comment: "") }
    }

    // MARK: - CashFlow View Type

    enum CashFlowViewType {
        static var total: String { ls("cashFlowViewType.total", comment: "") }
        static var byAccount: String {
            ls("cashFlowViewType.byAccount", comment: "")
        }
        static var byCurrency: String {
            ls("cashFlowViewType.byCurrency", comment: "")
        }
    }

    // MARK: - List View Type

    enum ListViewType {
        static var categories: String { ls("listViewType.categories", comment: "") }
        static var subcategories: String {
            ls("listViewType.subcategories", comment: "")
        }
        static var merchants: String { ls("listViewType.merchants", comment: "Distribution list chip: by merchant") }
        static var accounts: String { ls("listViewType.accounts", comment: "Distribution list chip: by account") }
    }

    // MARK: - Comparison Mode

    enum Comparison {
        static var month: String { ls("comparison.month", comment: "Month comparison") }
        static var year: String { ls("comparison.year", comment: "Year comparison") }
    }

    // MARK: - Validation

    enum Validation {
        static var enterAmountGreaterThanZero: String {
            ls("validation.enterAmountGreaterThanZero", comment: "")
        }
        static var selectSourceAccount: String {
            ls("validation.selectSourceAccount", comment: "")
        }
        static var selectDestinationAccount: String {
            ls("validation.selectDestinationAccount", comment: "")
        }
        static var accountsMustBeDifferent: String {
            ls("validation.accountsMustBeDifferent", comment: "")
        }
        static var selectAccount: String {
            ls("validation.selectAccount", comment: "")
        }
        static var selectSubcategory: String {
            ls("validation.selectSubcategory", comment: "")
        }
        static var completeFieldsFirst: String {
            ls("validation.completeFieldsFirst", comment: "")
        }
        static var futureDateTitle: String {
            ls("validation.futureDateTitle", comment: "")
        }
        static var futureDateMessage: String {
            ls("validation.futureDateMessage", comment: "")
        }
    }

    // MARK: - Transfer

    enum Transfer {
        static func transferTo(_ accountName: String) -> String {
            String(format: ls("transfer.transferTo", comment: ""), accountName)
        }
        static func transferFrom(_ accountName: String) -> String {
            String(format: ls("transfer.transferFrom", comment: ""), accountName)
        }
        static var categoryName: String {
            ls("transfer.categoryName", comment: "")
        }
    }

    enum More {
        static var toolsSection: String { ls("more.toolsSection", comment: "") }

        /// Enunciados cortos de las cards del dashboard "Más" (brand-voice).
        enum Subtitle {
            static var panel: String { ls("more.subtitle.panel", comment: "") }
            static var insights: String { ls("more.subtitle.insights", comment: "") }
            static var trends: String { ls("more.subtitle.trends", comment: "") }
            static var distribution: String { ls("more.subtitle.distribution", comment: "") }
            static var budgets: String { ls("more.subtitle.budgets", comment: "") }
            static var scheduledPayments: String { ls("more.subtitle.scheduledPayments", comment: "") }
            static var installments: String { ls("more.subtitle.installments", comment: "") }
            static var goals: String { ls("more.subtitle.goals", comment: "") }
            static var comparative: String { ls("more.subtitle.comparative", comment: "") }
            static var cashFlow: String { ls("more.subtitle.cashFlow", comment: "") }
            static var records: String { ls("more.subtitle.records", comment: "") }
            static var groups: String { ls("more.subtitle.groups", comment: "") }
            static var profile: String { ls("more.subtitle.profile", comment: "") }
        }

        /// Editor del dashboard "Más" (toolbar): reordenar secciones + tab bar.
        enum Editor {
            static var title: String { ls("more.editor.title", comment: "") }
            static var sectionsHeader: String { ls("more.editor.sectionsHeader", comment: "") }
            static var tabBarHint: String { ls("more.editor.tabBarHint", comment: "") }
        }
    }

    // MARK: - Auth (sign-in compartido — botones de provider)

    enum Auth {
        /// "Continuar con Google" — texto del `GoogleSignInButton` (brand guideline: acompaña
        /// SIEMPRE al logo G). Es el verbo NEUTRO: lo usan las superficies donde el usuario puede
        /// estar creando cuenta o entrando a la suya (Ajustes/migración y Grupos).
        static var googleButton: String { ls("auth.googleButton", comment: "") }
        /// W4 (decisión del owner 2026-08-11, punto 15): el ALTA dice crear, no continuar.
        static var googleButtonSignUp: String { ls("auth.googleButtonSignUp", comment: "") }
        /// W4: la RE-ENTRADA dice iniciar sesión — el usuario ya tiene cuenta.
        static var googleButtonSignIn: String { ls("auth.googleButtonSignIn", comment: "") }
    }

    // MARK: - Welcome (Chooser pre-onboarding A4)

    enum Welcome {
        enum Chooser {
            static var title: String { ls("welcome.chooser.title", comment: "") }
            static var subtitle: String { ls("welcome.chooser.subtitle", comment: "") }
            static var optionNewTitle: String { ls("welcome.chooser.optionNew.title", comment: "") }
            static var optionNewBody: String { ls("welcome.chooser.optionNew.body", comment: "") }
            static var optionExistingTitle: String { ls("welcome.chooser.optionExisting.title", comment: "") }
            static var optionExistingBody: String { ls("welcome.chooser.optionExisting.body", comment: "") }
            static var optionInviteTitle: String { ls("welcome.chooser.optionInvite.title", comment: "") }
            static var optionInviteBody: String { ls("welcome.chooser.optionInvite.body", comment: "") }
        }

        /// Sub-chooser de "Ya tengo una cuenta" (2º nivel, H4).
        enum Existing {
            /// Titular de «Ya tengo una cuenta» (referencia del 15-sep): el «¡Hola de nuevo!» de quien vuelve.
            static var title: String { ls("welcome.existing.title", comment: "") }
            static var subtitle: String { ls("welcome.existing.subtitle", comment: "") }
            /// Pregunta de pie, fuera de la tarjeta, y su acción: lleva a «Es mi primera vez».
            static var firstTimeQuestion: String { ls("welcome.existing.firstTimeQuestion", comment: "") }
            static var firstTimeAction: String { ls("welcome.existing.firstTimeAction", comment: "") }
            static var restoreTitle: String { ls("welcome.existing.restoreTitle", comment: "") }
            static var restoreBody: String { ls("welcome.existing.restoreBody", comment: "") }
            static var cloudTitle: String { ls("welcome.existing.cloudTitle", comment: "") }
            static var cloudBody: String { ls("welcome.existing.cloudBody", comment: "") }
            // Sesión 2: tercera card — sign-in con Google.
            static var googleTitle: String { ls("welcome.existing.googleTitle", comment: "") }
            static var googleBody: String { ls("welcome.existing.googleBody", comment: "") }
            /// vb1f (opción A): nota bajo el botón del método con que se creó la cuenta de este Apple ID, según el faro.
            static var usedOnThisDeviceNote: String { ls("welcome.existing.usedOnThisDeviceNote", comment: "") }
        }

        /// Piezas compartidas de las pantallas de entrada del Welcome (`WelcomeForm.swift`).
        enum Form {
            /// El «o» entre dos caminos dentro de la tarjeta.
            static var or: String { ls("welcome.form.or", comment: "") }
        }

        /// Sub-chooser de "Soy nuevo" (2º nivel, A4 de D-A7): dónde viven tus datos.
        enum New {
            static var subtitle: String { ls("welcome.new.subtitle", comment: "") }
            static var privateTitle: String { ls("welcome.new.privateTitle", comment: "") }
            static var privateBody: String { ls("welcome.new.privateBody", comment: "") }
            // `recommendedBadge` RETIRADA (2026-08-10): ninguna de las dos opciones se recomienda
            // — decisión del owner que supersede el §k.6. Se quitó de la vista, de la etiqueta de
            // accesibilidad y de los 16 locales; sin call-sites, la key no sobrevive.
            static var cloudTitle: String { ls("welcome.new.cloudTitle", comment: "") }
            static var cloudBody: String { ls("welcome.new.cloudBody", comment: "") }
            /// Pregunta de pie de «Es mi primera vez»: la salida a grupos de quien solo viene a dividir gastos (propuesta B).
            static var groupsQuestion: String { ls("welcome.new.groupsQuestion", comment: "") }
            static var groupsAction: String { ls("welcome.new.groupsAction", comment: "") }
            // `cloudWarning` RETIRADA (2026-08-11, W2): la renuncia inline de §k.6 sermoneaba —
            // decisión del owner. La idea sigue en el flujo: el `cloudBody` recortado dice quién
            // puede ver los datos, y el consent la lleva completa. Sin call-sites, la key tampoco
            // sobrevive (16 locales).
        }

        /// **Paso 4 del rediseño de sesiones · la puerta de iCloud de la rama privada** (ADR §9) y el
        /// aviso del espejo que se adjunta tarde.
        ///
        /// **Copy PROPIO, y tiene que nombrar iCloud** (decisión de Jürgen, 2026-09-09): no se reusa
        /// «Detectamos datos previos en tu dispositivo» —el alert de `welcome.freshStart.*`— porque ese
        /// texto describe otro hecho y, sobre todo, promete otra consecuencia. Aquí los datos están en
        /// **tu iCloud**, borrarlos los quita de iCloud y no solo de este teléfono, y eso es
        /// irreversible: el copy tiene que decirlo.
        ///
        /// Lo que sí se REUSA son las CIFRAS (`welcome.restore.foundTransactions`, `foundAccounts`) y la
        /// segunda confirmación (`settings.wipeDataSecondConfirmTitle`, `settings.deleteAllDataAction`):
        /// son el mismo hecho contado en el mismo sitio, y una key gemela para decir «3 cuentas» otra vez
        /// es exactamente cómo divergen dos pantallas que hablan de lo mismo.
        enum PrivateICloud {
            static var checking: String { ls("welcome.privateICloud.checking", comment: "") }
            static var wiping: String { ls("welcome.privateICloud.wiping", comment: "") }
            static var foundTitle: String { ls("welcome.privateICloud.foundTitle", comment: "") }
            static var foundBody: String { ls("welcome.privateICloud.foundBody", comment: "") }
            /// «desde marzo de 2025» — el mes del movimiento más antiguo del contenedor.
            static func foundSince(_ monthYear: String) -> String {
                String(format: ls("welcome.privateICloud.foundSince", comment: ""), monthYear)
            }
            /// La sonda alcanzó su tope de registros: la cifra es un MÍNIMO y el copy no puede
            /// presentarla como un total.
            static func foundAtLeast(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("welcome.privateICloud.foundAtLeast", comment: ""), count)
            }
            /// El restore no tiene clave propia para categorías (su pantalla no las enseña), así que
            /// ésta sí es nueva. Va con las otras cifras y no en `Welcome.Restore` porque su única
            /// consumidora es esta pantalla.
            static func foundCategories(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("welcome.privateICloud.foundCategories", comment: ""), count)
            }
            /// La sonda agotó su tope antes de llegar a ningún tipo contable: hay datos, pero no sabemos
            /// cuántos. Un aviso que pide confirmar un borrado irreversible no puede salir en blanco.
            static var foundUnknownAmount: String {
                ls("welcome.privateICloud.foundUnknownAmount", comment: "")
            }
            static var restoreAction: String { ls("welcome.privateICloud.restoreAction", comment: "") }
            static var wipeAction: String { ls("welcome.privateICloud.wipeAction", comment: "") }
            static var wipeConfirmBody: String { ls("welcome.privateICloud.wipeConfirmBody", comment: "") }
            static var wipeConfirmKeep: String { ls("welcome.privateICloud.wipeConfirmKeep", comment: "") }
            static var wipeFailedTitle: String { ls("welcome.privateICloud.wipeFailedTitle", comment: "") }
            static var wipeFailedBody: String { ls("welcome.privateICloud.wipeFailedBody", comment: "") }
            /// Rendirse tras un fallo. Es el ÚNICO gesto que retira el arm del borrado, así que su copy
            /// tiene que sonar a decisión y no a «cerrar».
            static var wipeFailedBack: String { ls("welcome.privateICloud.wipeFailedBack", comment: "") }
            /// Estado K: no hay iCloud en el dispositivo. Distinto de `errorTitle`, y no es un matiz: allí
            /// hay un remedio (reintentar) y aquí no.
            static var noAccountTitle: String { ls("welcome.privateICloud.noAccountTitle", comment: "") }
            /// El título de la salida que SIGUE (UX 2.2 · L1-3): el hecho («este teléfono no tiene iCloud
            /// activo»), no un fallo nuestro. La salida que vuelve atrás conserva `noAccountTitle`.
            static var noAccountProceedTitle: String { ls("welcome.privateICloud.noAccountProceedTitle", comment: "") }
            static var noAccountBody: String { ls("welcome.privateICloud.noAccountBody", comment: "") }
            static var noAccountCta: String { ls("welcome.privateICloud.noAccountCta", comment: "") }
            static var errorTitle: String { ls("welcome.privateICloud.errorTitle", comment: "") }
            static var errorBody: String { ls("welcome.privateICloud.errorBody", comment: "") }
            /// La revisión de iCloud se quedó sin avanzar (card blqa): no culpa a la conexión.
            static var stalledTitle: String { ls("welcome.privateICloud.stalledTitle", comment: "") }
            static var stalledBody: String { ls("welcome.privateICloud.stalledBody", comment: "") }
            static var discardStalledBody: String { ls("welcome.privateICloud.discardStalledBody", comment: "") }
            /// **El cuerpo de `.unreachable` cuando la puerta VUELVE atrás en vez de seguir** (decisión de
            /// Jürgen, 2026-09-14). `errorBody` no sirve ahí: dice «Inténtalo otra vez **antes de
            /// seguir**», y en esa puerta no se ofrece ningún «seguir». Nombra el reintento igual que él,
            /// porque ese botón sigue estando y es el único que de verdad resuelve.
            static var discardUnverifiedBody: String {
                ls("welcome.privateICloud.discardUnverifiedBody", comment: "")
            }
            /// **Y el de `.noICloud`, que es OTRO y no una copia** (review adversarial, 2026-09-14). Con el
            /// cuerpo de arriba, esa pantalla repetía su propio título —«No pudimos revisar tu iCloud» +
            /// «No pudimos revisar qué hay en tu iCloud»— y perdía lo único accionable que `noAccountBody`
            /// sí decía: **que iCloud está apagado en este teléfono**. Sin esa causa, el botón «Reintentar»
            /// que esa fase estrena es un control que parece roto: sin tocar nada, reintentar vuelve aquí.
            static var discardUnverifiedNoAccountBody: String {
                ls("welcome.privateICloud.discardUnverifiedNoAccountBody", comment: "")
            }
            /// Y su salida. `noAccountCta` («Seguir así») describe lo que hace la otra y mentiría aquí.
            static var discardUnverifiedBack: String {
                ls("welcome.privateICloud.discardUnverifiedBack", comment: "")
            }
            /// El espejo que llegó tarde: activaste iCloud después de hacer el onboarding sin él.
            static var lateTitle: String { ls("welcome.privateICloud.lateTitle", comment: "") }
            /// Lleva las cifras dentro porque es el MENSAJE del alert, no el label de un botón: un label
            /// dependiente del estado en el `actions` builder de un `.alert` rompe flujos sin relación
            /// (medido el 2026-09-06, `.claude/rules/swiftui-ds.md`).
            static func lateBody(_ counts: String) -> String {
                String(format: ls("welcome.privateICloud.lateBody", comment: ""), counts)
            }
            static var lateKeep: String { ls("welcome.privateICloud.lateKeep", comment: "") }
            /// **El borrado del aviso tardío quedó a medias**: la zona de iCloud ya se borró y el teléfono no. No reusa
            /// `wipeFailedBody` porque ése dice «Tus datos siguen en iCloud, intactos», que aquí es falso (ticket
            /// `late-icloud-notice-exit-after-a-failed-wipe-leaves-the-blind-resume-armed`).
            static var leftHalfwayTitle: String { ls("welcome.privateICloud.leftHalfwayTitle", comment: "") }
            static var leftHalfwayBody: String { ls("welcome.privateICloud.leftHalfwayBody", comment: "") }
            static var leftHalfwayFinish: String { ls("welcome.privateICloud.leftHalfwayFinish", comment: "") }
            /// **Un borrado de iCloud pendiente se canceló al activar la nube** (ticket
            /// `late-wipe-arm-is-dropped-silently-when-the-device-moves-to-the-cloud`). Lo enseña el arranque en la nube una
            /// vez. Vale para el borrado armado y para el que quedó a medias, así que no afirma qué queda en iCloud.
            static var cancelledInCloudTitle: String { ls("welcome.privateICloud.cancelledInCloudTitle", comment: "") }
            static var cancelledInCloudBody: String { ls("welcome.privateICloud.cancelledInCloudBody", comment: "") }
            /// El «¿seguro?» de «Terminar de borrar»: dice qué se va (lo que queda en el teléfono, también lo nuevo).
            static var leftHalfwayConfirmBody: String {
                ls("welcome.privateICloud.leftHalfwayConfirmBody", comment: "")
            }

            // MARK: El corpus que ya está en el TELÉFONO
            //
            // Copy propio y no reusado del alert de «Empezar desde cero», aunque describan el mismo
            // hecho: aquél es un `.alert` del anchor de `ContentView` y su texto está escrito para dos
            // botones de sistema; éste es una pantalla con dos fases, progreso y error. Reusar sus
            // claves ataría el copy de la puerta a un alert que puede cambiar por motivos que no son
            // los suyos.
            static var foundDeviceTitle: String {
                ls("welcome.privateICloud.foundDeviceTitle", comment: "")
            }
            static var foundDeviceBody: String {
                ls("welcome.privateICloud.foundDeviceBody", comment: "")
            }
            /// La 2.ª confirmación del borrado local. **No puede ser `wipeConfirmBody`**: aquél promete
            /// que lo borrado se va «de iCloud», y en este camino iCloud no se toca.
            static var wipeDeviceConfirmBody: String {
                ls("welcome.privateICloud.wipeDeviceConfirmBody", comment: "")
            }
            static var wipingDevice: String { ls("welcome.privateICloud.wipingDevice", comment: "") }
            /// La salida que NO destruye del aviso del teléfono. Clave propia y no `wipeConfirmKeep`
            /// («Mejor no»): ese label responde a un «¿seguro?» que en esa pantalla todavía no se ha
            /// hecho, y a una pantalla de distancia lleva a otro sitio — allí retrocede una fase, aquí
            /// sale de la puerta.
            static var foundDeviceKeep: String {
                ls("welcome.privateICloud.foundDeviceKeep", comment: "")
            }
            /// «No pudimos revisar este teléfono» (ticket `private-gate-device-notice-has-no-forward-exit`): la lectura del
            /// teléfono falló. Ni «hay datos» ni «no hay»: nada que borrar, solo reintentar o volver.
            static var deviceUnreadableTitle: String {
                ls("welcome.privateICloud.deviceUnreadableTitle", comment: "")
            }
            static var deviceUnreadableBody: String {
                ls("welcome.privateICloud.deviceUnreadableBody", comment: "")
            }
            static var deviceUnreadableBack: String {
                ls("welcome.privateICloud.deviceUnreadableBack", comment: "")
            }
            /// Reintentar un BORRADO que falló. `Welcome.Restore.retry` dice «Reintentar búsqueda», que
            /// aquí no significa nada: no hay ninguna búsqueda que repetir. Se usa en las dos fases de
            /// fallo de borrado; `.unreachable` conserva aquél, porque ahí sí se vuelve a medir.
            static var wipeRetry: String { ls("welcome.privateICloud.wipeRetry", comment: "") }
            /// Y su fallo, por lo mismo: `wipeFailedBody` dice que los datos siguen en iCloud, que aquí
            /// sería falso — siguen en el teléfono. Lo reusa también el fallo del borrado de iCloud cuando la zona ya
            /// se había ido (`WelcomePrivateICloudGateView.wipeFailedBody(zoneGone:)`): es el mismo hecho.
            static var wipeDeviceFailedBody: String {
                ls("welcome.privateICloud.wipeDeviceFailedBody", comment: "")
            }
        }

        /// Step de dos caminos de «Vengo por un grupo» (G2 de Grupos-first). La card del chooser dejó de
        /// hablarle solo al invitado con enlace: aquí elige entre organizar su primer grupo o pegar la
        /// invitación que ya tiene.
        enum Groups {
            static var title: String { ls("welcome.groups.title", comment: "") }
            static var subtitle: String { ls("welcome.groups.subtitle", comment: "") }
            static var createTitle: String { ls("welcome.groups.createTitle", comment: "") }
            static var createBody: String { ls("welcome.groups.createBody", comment: "") }
            static var joinTitle: String { ls("welcome.groups.joinTitle", comment: "") }
            static var joinBody: String { ls("welcome.groups.joinBody", comment: "") }
            /// Card 2osn · pregunta de pie para quien ya tiene una cuenta de Grupos: lleva a «¡Hola de nuevo!».
            static var signInQuestion: String { ls("welcome.groups.signInQuestion", comment: "") }
            static var signInAction: String { ls("welcome.groups.signInAction", comment: "") }
            /// G3 · la PUERTA de la rama organizador, mientras re-mide el canal.
            static var checking: String { ls("welcome.groups.checking", comment: "") }
            /// G3 · el canal sigue apagado tras el refresh forzado. Tono del único sitio donde el kill se
            /// le explica hoy a alguien (`groups.invite.channelUnavailable`): transitorio y honesto, jamás
            /// «enlace no válido» — aquí no hay ningún enlace y el usuario no ha hecho nada mal.
            static var channelOffTitle: String { ls("welcome.groups.channelOffTitle", comment: "") }
            static var channelOffBody: String { ls("welcome.groups.channelOffBody", comment: "") }
            /// **La vuelta al neutro (2026-09-11).** Sustituye a `existingData*`, que era el copy de un
            /// BLOQUEO —«Aquí ya hay datos guardados … crea el grupo desde la app que ya usas»— dicho a la
            /// dueña de esos datos, y con «la app que ya usas» siendo ÉSTA. Ahora la app no bloquea: deja
            /// el dispositivo en blanco y sigue. Se informa mientras se hace, en vez de preguntar (decisión
            /// de Jürgen en el ticket padre).
            ///
            /// **Describe la ACCIÓN, no promete el resultado**, y eso es una corrección de la review: la
            /// primera versión decía «tus datos personales siguen a salvo en tu iCloud», que es una
            /// afirmación categórica sobre algo que este momento todavía no sabe — la espera del export
            /// puede agotarse. Quien no tiene cuenta de iCloud llega igual aquí (el canal solo dice «no hay
            /// copia» **con prueba**, que es lo correcto), y a ése la frase le mentía. Ahora dice qué se está
            /// haciendo; el aviso de la espera agotada dice lo que de verdad pasó.
            static var neutralWorking: String { ls("welcome.groups.neutralWorking", comment: "") }
            /// La entrada con Google o Apple que deja el iCloud privado aparte (opción B, 2026-11-10): los cuatro textos
            /// que esa entrada dice distinto que «Crear mi primer grupo» en la misma pantalla.
            static var cloudAsideWorking: String { ls("welcome.groups.cloudAsideWorking", comment: "") }
            static var cloudAsideUnavailableBody: String { ls("welcome.groups.cloudAsideUnavailableBody", comment: "") }
            static var cloudAsideWipeFailedBody: String { ls("welcome.groups.cloudAsideWipeFailedBody", comment: "") }
            static var cloudAsideBlockedBody: String { ls("welcome.groups.cloudAsideBlockedBody", comment: "") }
            /// La espera del export agotada al dejar iCloud aparte. Sin «si continúas»: esta entrada no ofrece descartar
            /// nada (quien entra puede no ser el dueño del teléfono), así que solo cabe esperar o volver.
            static func cloudAsideStalledBody(_ count: Int) -> String {
                String(format: ls("welcome.groups.cloudAsideStalledBody", comment: "Dejar iCloud aparte con cambios sin subir a iCloud; %d = cuántos"), count)
            }
            static var cloudAsideStalledBodyUnknown: String { ls("welcome.groups.cloudAsideStalledBodyUnknown", comment: "") }
            /// El ÚNICO punto de este flujo donde se pregunta, y se llega solo **con prueba** de que no hay
            /// copia (`PrivateSignOutExportGateLogic.CopyChannel.none`): informar diría «tus datos siguen a
            /// salvo en iCloud», y sin copia eso sería mentira.
            static var neutralNoBackupTitle: String { ls("welcome.groups.neutralNoBackupTitle", comment: "") }
            static var neutralNoBackupBody: String { ls("welcome.groups.neutralNoBackupBody", comment: "") }
            static var neutralNoBackupCta: String { ls("welcome.groups.neutralNoBackupCta", comment: "") }
            /// La espera del export agotó su presupuesto. Copy PROPIO y no el de Ajustes
            /// (`settings.signOutExportPending*`): allí el verbo es «cerrar sesión» y aquí es «empezar tu
            /// grupo», y quien lee esto no ha pedido cerrar nada. La cifra sí dice lo mismo, porque es el
            /// mismo hecho y sale del mismo contador.
            static var neutralStalledTitle: String { ls("welcome.groups.neutralStalledTitle", comment: "") }
            /// Accessor-FUNCIÓN, como su hermano de Ajustes (`Settings.signOutExportPendingMessage`) y por la
            /// misma razón: formatear en la vista deja la key fuera de `L10nFormatAccessorsTests`, que enumera
            /// accessors-función a mano — y una key con `%d` que desaparece de un locale sale cruda, con el
            /// número al lado, sin que ningún test lo vea. El número va tras dos puntos para no arrastrar la
            /// concordancia de plural a los 16 idiomas.
            static func neutralStalledBody(_ count: Int) -> String {
                String(format: ls("welcome.groups.neutralStalledBody", comment: "Vuelta al neutro con cambios sin subir a iCloud; %d = cuántos"), count)
            }
            /// Sin cifra: el historial no se pudo leer, así que no hay número honesto que dar.
            static var neutralStalledBodyUnknown: String { ls("welcome.groups.neutralStalledBodyUnknown", comment: "") }
            static var neutralStalledContinue: String { ls("welcome.groups.neutralStalledContinue", comment: "") }
            static var neutralStalledWait: String { ls("welcome.groups.neutralStalledWait", comment: "") }
            /// **Este teléfono lleva más de un día sin App Attest** y la vuelta al neutro se paró en cambios de grupos que
            /// no suben (2026-09-15). Accessor-FUNCIÓN y cifra tras dos puntos, por lo mismo que `neutralStalledBody`. Dice
            /// «si continúas ahora» y no «si cierras sesión»: aquí nadie ha pedido cerrar nada.
            static func neutralAttestLossBody(_ count: Int) -> String {
                String(format: ls("welcome.groups.neutralAttestLossBody", comment: "Vuelta al neutro sin App Attest; %d = cambios de grupos que se pierden"), count)
            }
            /// Sin cifra: el recuento del outbox de Grupos falló.
            static var neutralAttestLossBodyUnknown: String { ls("welcome.groups.neutralAttestLossBodyUnknown", comment: "") }
            /// El botón destructivo: nombra la pérdida, como «Cerrar sesión y perderlos» en Ajustes.
            static var neutralAttestLossContinue: String { ls("welcome.groups.neutralAttestLossContinue", comment: "") }
            /// **Los cambios de grupos solo suben con una sesión que no está** —caducó, o la abierta es de otra cuenta— y la
            /// vuelta al neutro se paró en ellos (ticket `groups-outbox-rows-without-a-live-session-have-no-exit`). «Si
            /// continúas ahora», como `neutralAttestLossBody`. El botón es `neutralAttestLossContinue`.
            static func neutralNoSessionLossBody(_ count: Int) -> String {
                String(format: ls("welcome.groups.neutralNoSessionLossBody", comment: "Vuelta al neutro sin la sesión de la cuenta que apuntó los cambios; %d = cambios de grupos que se pierden"), count)
            }
            /// Sin cifra: el recuento del outbox de Grupos falló.
            static var neutralNoSessionLossBodyUnknown: String { ls("welcome.groups.neutralNoSessionLossBodyUnknown", comment: "") }
            /// El gemelo de `Groups.Errors.otherAccountAndCaptureUnfinishedSignOutLoss` en esta pantalla (2026-10-05): «si
            /// continúas ahora», como `neutralNoSessionLossBody`.
            static func neutralOtherAccountAndCaptureUnfinishedLossBody(_ count: Int) -> String {
                String(format: ls("welcome.groups.neutralOtherAccountAndCaptureUnfinishedLossBody", comment: "Vuelta al neutro con cambios de grupos de otra cuenta y otros que no se pudieron preparar; %d = cambios de grupos que se pierden"), count)
            }
            /// Sin cifra.
            static var neutralOtherAccountAndCaptureUnfinishedLossBodyUnknown: String {
                ls("welcome.groups.neutralOtherAccountAndCaptureUnfinishedLossBodyUnknown", comment: "")
            }
            /// Quedaron cambios de GRUPOS sin subir de una sesión que caducó. No se descartan nunca, así
            /// que la única salida honesta es volver a entrar con esa cuenta.
            static var neutralBlockedTitle: String { ls("welcome.groups.neutralBlockedTitle", comment: "") }
            static var neutralBlockedBody: String { ls("welcome.groups.neutralBlockedBody", comment: "") }
            /// **La puerta del INVITADO** (`GroupInviteNeutralGateLogic`), que a diferencia de la del
            /// organizador PREGUNTA. Allí la persona acaba de tapear «Crear mi primer grupo» y la pantalla
            /// es la respuesta a su gesto; aquí el reconciler puede llegar por el trigger `.boot`, sin que
            /// nadie haya tocado nada, y borrar el corpus de alguien en un arranque sin que mire es lo que
            /// el ADR 2026-09-09 prohíbe.
            static var inviteNeutralTitle: String { ls("welcome.groups.inviteNeutralTitle", comment: "") }
            /// Dos cuerpos para la MISMA pregunta y no dos preguntas encadenadas: el hecho que cambia es si
            /// hay copia en iCloud, y `neutralNoBackup*` —que sí es una segunda pantalla en la rama del
            /// organizador— se saltaría aquí, porque este gesto ya cubre los dos.
            static var inviteNeutralBody: String { ls("welcome.groups.inviteNeutralBody", comment: "") }
            /// Sin copia en iCloud, **y solo se dice con prueba** (`PrivateSignOutExportGateLogic.CopyChannel.none`).
            static var inviteNeutralBodyNoBackup: String { ls("welcome.groups.inviteNeutralBodyNoBackup", comment: "") }
            static var inviteNeutralCta: String { ls("welcome.groups.inviteNeutralCta", comment: "") }
            /// Este arranque no puede volver al neutro por el cierre privado: su celda es la de la nube o la
            /// de una visita, que hacen OTRO borrado. Se dice y se vuelve; cero escrituras.
            static var neutralUnavailableTitle: String { ls("welcome.groups.neutralUnavailableTitle", comment: "") }
            static var neutralUnavailableBody: String { ls("welcome.groups.neutralUnavailableBody", comment: "") }
            /// **El «ahora no» del INVITADO, con salida** (2026-09-29): el cierre de sesión del teléfono está a medias, o la
            /// celda cambió entre medir y arrancar. La pantalla se re-mide sola cuando el cierre acaba; el texto no afirma
            /// ninguna causa, porque no siempre es la misma, y dice qué hacer si no avanza. Va con `neutralUnavailableTitle`.
            static var inviteRetryBody: String { ls("welcome.groups.inviteRetryBody", comment: "") }
            /// El invitado en el arranque que acaba de pasar los datos a la nube, con el espejo aún montado: reabrir lo
            /// resuelve y la invitación sigue guardada.
            static var inviteRelaunchTitle: String { ls("welcome.groups.inviteRelaunchTitle", comment: "") }
            static var inviteRelaunchBody: String { ls("welcome.groups.inviteRelaunchBody", comment: "") }
            /// El invitado sobre los datos de una cuenta de la nube con la sesión cerrada: ni se puede borrar ni unirse
            /// encima. Si la cuenta es suya, entrar con ella; si no, unirse desde su teléfono.
            static var inviteCloudSignInTitle: String { ls("welcome.groups.inviteCloudSignInTitle", comment: "") }
            static var inviteCloudSignInBody: String { ls("welcome.groups.inviteCloudSignInBody", comment: "") }
            /// **El borrado del arranque no pudo borrar los archivos** (ticket `sign-out-wipe-abort-loops-the-groups-gate`): la
            /// puerta NO lo reintenta sola, que era el bucle. El cuerpo no dice dónde siguen los datos ni que no se tocó nada,
            /// porque ninguna de las dos cosas es verdad en todos los abortos.
            static var wipeFailedTitle: String { ls("welcome.groups.wipeFailedTitle", comment: "") }
            static var wipeFailedBody: String { ls("welcome.groups.wipeFailedBody", comment: "") }
            /// La vuelta al neutro se paró porque el paso de los datos entre iCloud y la nube no está en reposo (los dos
            /// motivos de la migración). No manda a Perfil: en el Welcome no existe.
            static var neutralMigrationBody: String { ls("welcome.groups.neutralMigrationBody", comment: "") }
            /// CTA de las pantallas con una sola salida: vuelta al step con las otras vías intactas.
            static var gateBack: String { ls("welcome.groups.gateBack", comment: "") }
            static var nameBody: String { ls("welcome.groups.nameBody", comment: "") }
            /// Card ycke (C2) · cerrar el formulario del primer grupo sin tu nombre: la pregunta de una línea que deja entrar
            /// en Grupos sin crear el grupo.
            static var closeNameTitle: String { ls("welcome.groups.closeNameTitle", comment: "") }
            static var closeNameBody: String { ls("welcome.groups.closeNameBody", comment: "") }
        }

        /// Alta born-cloud desde la card «nube» de "Soy nuevo" (A5 de D-A7). Solo tres keys propias:
        /// las fases terminales (relanzamiento, espera de líder, mismatch, error) y la nota §13 del
        /// método reusan las de `Cloud` — son literalmente el mismo hecho.
        enum BornCloud {
            static var title: String { ls("welcome.bornCloud.title", comment: "") }
            static var subtitle: String { ls("welcome.bornCloud.subtitle", comment: "") }
            /// Progreso del claim: la cuenta se está CREANDO, no verificando.
            static var creating: String { ls("welcome.bornCloud.creating", comment: "") }
            /// R2 · el alta terminó SIN relanzamiento (el proceso montó el store neutro). Copy propio y no
            /// el de `Storage.Relaunch`: aquí no hay nada que reabrir, hay que seguir al onboarding.
            static var readyTitle: String { ls("welcome.bornCloud.readyTitle", comment: "") }
            static var readyBody: String { ls("welcome.bornCloud.readyBody", comment: "") }
            static var readyCta: String { ls("welcome.bornCloud.readyCta", comment: "") }
            /// El alta encontró la cuenta ya creada (el Apple ID tenía una) y entró en ella: la terminal lo dice en vez de
            /// «¡Tu cuenta está lista!». Ticket `born-cloud-signup-lands-on-existing-account-silently`.
            static var readyExistingAccountTitle: String { ls("welcome.bornCloud.readyExistingAccountTitle", comment: "") }
        }

        /// R2 · terminal del Welcome cuando el destino elegido necesita el espejo de iCloud y este proceso
        /// montó el store NEUTRO. Copy propio y NO `Storage.Relaunch.*`: aquel describe una migración de un
        /// corpus que ya existe; aquí el usuario acaba de elegir y todavía no tiene datos.
        /// «Abriendo tu invitación…» (card z81w): la bienvenida mientras se abre un enlace en una instalación nueva.
        enum InviteOpening {
            static var title: String { ls("welcome.inviteOpening.title", comment: "") }
        }

        enum MirrorRelaunch {
            static var title: String { ls("welcome.mirrorRelaunch.title", comment: "") }
            /// Por qué hay que reabrir (UX 2.2 · L1-4, decisión de Jürgen: el reinicio se queda y se explica).
            static var privacyNote: String { ls("welcome.mirrorRelaunch.privacyNote", comment: "") }
            /// R0 · el cuerpo dice ya la variante AUTO-EXIT («ve a la pantalla de inicio y vuelve»), porque
            /// desde este chip el terminal se cierra solo al pasar a background y pedir que el usuario
            /// mate la app a mano sería instrucción de más.
            ///
            /// Es un cambio de VALOR y no una key `bodyAutoExit` nueva —al revés que `Storage.Relaunch`—
            /// porque aquí no hay bifurcación: `Storage.Relaunch` mantiene las dos porque tiene cuatro
            /// consumidores repartidos entre auto-exit y manual, y este terminal tiene UNO solo. Una key
            /// con un valor vivo y otro muerto es residuo, no cobertura.
            static var body: String { ls("welcome.mirrorRelaunch.body", comment: "") }
        }

        /// Pantalla de sign-in a cuenta del Modo Nube (H4).
        enum Cloud {
            static var title: String { ls("welcome.cloud.title", comment: "") }
            static var subtitle: String { ls("welcome.cloud.subtitle", comment: "") }
            // Sesión 2 Google: subtitle del intro con provider .google + nota §13 (ambos
            // providers) + pantalla R9 de provider-mismatch (sub-first, H4).
            static var subtitleGoogle: String { ls("welcome.cloud.subtitleGoogle", comment: "") }
            /// UX 2.2 · lote decidido 15 (QA de 2.1, 19-oct): el aviso dice que en este iPhone ya se usó OTRA cuenta de Yala.
            /// «Esa cuenta usa otro método» sonaba a que la cuenta de Google ya estaba en uso. Keys nuevas: el cuerpo pasa
            /// de uno a dos argumentos, y una traducción vieja con un solo `%@` no puede quedar viva.
            static var providerMismatchTitle: String { ls("welcome.cloud.otherAccountUsedTitle", comment: "") }
            /// Body con el nombre VISIBLE del método conocido ("Apple"/"Google").
            /// `accountProvider`: con qué método se creó la cuenta usada en este iPhone. `chosenProvider`: el que se acaba de
            /// elegir.
            static func providerMismatchBody(accountProvider: String, chosenProvider: String) -> String {
                String(format: ls("welcome.cloud.otherAccountUsedBody", comment: ""), accountProvider, chosenProvider)
            }
            static func providerMismatchBodyGeneric(chosenProvider: String) -> String {
                String(format: ls("welcome.cloud.otherAccountUsedBodyGeneric", comment: ""), chosenProvider)
            }
            /// Paso 6 · el intro al que encamina el faro dice de dónde viene. Solo el nombre VISIBLE del
            /// método («Apple»/«Google»), nunca un correo (decisión de Jürgen, 2026-09-09).
            static func beaconOrigin(_ providerName: String) -> String {
                String(format: ls("welcome.cloud.beaconOrigin", comment: ""), providerName)
            }
            /// Paso 6 · la misma línea cuando el faro no dice con qué método se creó la cuenta.
            static var beaconOriginGeneric: String { ls("welcome.cloud.beaconOriginGeneric", comment: "") }
            /// Paso 6 · la salida de la entrada encaminada por el faro: vuelve al chooser entero.
            static var createAnother: String { ls("welcome.cloud.createAnother", comment: "") }
            static var checking: String { ls("welcome.cloud.checking", comment: "") }
            static var adopting: String { ls("welcome.cloud.adopting", comment: "") }
            static var adoptingHint: String { ls("welcome.cloud.adoptingHint", comment: "") }
            static var notFoundTitle: String { ls("welcome.cloud.notFoundTitle", comment: "") }
            static var notFoundBody: String { ls("welcome.cloud.notFoundBody", comment: "") }
            /// Bloque [I] · la salida de «no hay cuenta»: lleva al alta con el proveedor ya elegido.
            static var notFoundCta: String { ls("welcome.cloud.notFoundCta", comment: "") }
            static var blockedTitle: String { ls("welcome.cloud.blockedTitle", comment: "") }
            static var blockedBody: String { ls("welcome.cloud.blockedBody", comment: "") }
            /// El SEGUNDO mundo de la misma pantalla: el dueño que restauró de iCloud y volvió atrás con
            /// el import a medias. `checkHasExistingData` cuenta filas y no sabe de quién son, así que a
            /// él le cuenta en contra lo que él mismo está bajando.
            static var blockedRestoreHint: String { ls("welcome.cloud.blockedRestoreHint", comment: "") }
            /// «Volver». Lo comparten dos pantallas: el bloqueo por datos de otra cuenta y «No encontramos una cuenta» en
            /// un teléfono que no puede darse de alta. Si el texto deja de servir a las dos, sepáralas.
            static var blockedBack: String { ls("welcome.cloud.blockedBack", comment: "") }
            static var errorTitle: String { ls("welcome.cloud.errorTitle", comment: "") }
            static var errorBody: String { ls("welcome.cloud.errorBody", comment: "") }
            /// 403 en el claim: la cuenta existe pero el backend no deja entrar. Copy PROPIO —el de
            /// `error*` culpa a la conexión, y aquí la conexión está perfectamente bien.
            static var accountBlockedTitle: String { ls("welcome.cloud.accountBlockedTitle", comment: "") }
            /// Body con el correo de soporte (`AppConstants.supportEmail`): esta pantalla vive FUERA de
            /// la app, así que el formulario de Perfil no está a mano y el correo es lo único accionable.
            static func accountBlockedBody(_ supportEmail: String) -> String {
                String(format: ls("welcome.cloud.accountBlockedBody", comment: ""), supportEmail)
            }
            static var retry: String { ls("welcome.cloud.retry", comment: "") }
            static var waitingTitle: String { ls("welcome.cloud.waitingTitle", comment: "") }
            static var waitingBody: String { ls("welcome.cloud.waitingBody", comment: "") }
            static var continueToApp: String { ls("welcome.cloud.continueToApp", comment: "") }
            static var hydrationBanner: String { ls("welcome.cloud.hydrationBanner", comment: "") }
            /// Los dos cuerpos de «Cancelar la activación» en la barra del adopt de la bienvenida (ticket
            /// `welcome-adopt-cancel-dialog-says-from-here`, decisión B de Jürgen del 2026-10-04). Llevan la primera frase
            /// de los de Almacenamiento (`Storage.Confirm.cancelAdoptBody` / `cancelAdoptEffectBody`) y cambian la segunda:
            /// al confirmar, la pantalla vuelve al selector, así que no hay «desde aquí»; nombran «Ya tengo una cuenta»
            /// con el texto exacto de `welcome.chooser.optionExisting.title` de cada idioma.
            static var cancelAdoptBody: String { ls("welcome.cloud.cancelAdoptBody", comment: "") }
            static var cancelAdoptEffectBody: String { ls("welcome.cloud.cancelAdoptEffectBody", comment: "") }
            static var cancelling: String { ls("welcome.cloud.cancelling", comment: "Bajo la barra tras «Sí, cancelar»") }
        }

        enum Restore {
            static var searching: String { ls("welcome.restore.searching", comment: "") }
            static var searchingTip: String { ls("welcome.restore.searchingTip", comment: "") }
            enum Progress {
                static var connecting: String { ls("welcome.restore.progress.connecting", comment: "") }
                static var importing: String { ls("welcome.restore.progress.importing", comment: "") }
                static var completed: String { ls("welcome.restore.progress.completed", comment: "") }
                static var partial: String { ls("welcome.restore.progress.partial", comment: "") }
            }
            enum Wiped {
                static var title: String { ls("welcome.restore.wiped.title", comment: "") }
                static var body: String { ls("welcome.restore.wiped.body", comment: "") }
            }
            static func foundTitle(_ name: String) -> String {
                String(format: ls("welcome.restore.foundTitle", comment: ""), name)
            }
            static var foundTitleAnonymous: String { ls("welcome.restore.foundTitleAnonymous", comment: "") }
            static var foundBody: String { ls("welcome.restore.foundBody", comment: "") }
            /// La copia de iCloud es anterior a la nube de Yala (card lokl del lote N3, decisión A de Jürgen).
            static var foundPreCloudNote: String { ls("welcome.restore.foundPreCloudNote", comment: "") }
            static func foundAccounts(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("welcome.restore.foundAccounts", comment: ""), count)
            }
            static func foundTransactions(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("welcome.restore.foundTransactions", comment: ""), count)
            }
            static func foundBudgets(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("welcome.restore.foundBudgets", comment: ""), count)
            }
            static func foundGroups(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("welcome.restore.foundGroups", comment: ""), count)
            }
            static var continueAction: String { ls("welcome.restore.continue", comment: "") }
            static var notFoundTitle: String { ls("welcome.restore.notFoundTitle", comment: "") }
            static var notFoundBody: String { ls("welcome.restore.notFoundBody", comment: "") }
            /// Kill-switch remoto puesto + faro de cuenta nube encendido: los datos EXISTEN, lo que
            /// no está disponible es la nube. Copy propio y no una variante de `notFound` porque los
            /// dos hechos son opuestos — ver `WelcomeRestoreEmptyOutcome`.
            static var cloudPausedTitle: String { ls("welcome.restore.cloudPausedTitle", comment: "") }
            static var cloudPausedBody: String { ls("welcome.restore.cloudPausedBody", comment: "") }
            /// Ni `notFound` ni `cloudPaused`: no hemos podido preguntar. Es el tercer hecho posible y
            /// necesita copy propio porque los otros dos AFIRMAN algo sobre los datos del usuario —uno
            /// que no existen, otro que existen— y aquí no se sabe. No nombra «tu cuenta en la nube»
            /// a propósito: la misma pantalla la ve quien usa iCloud privado, y sin red ninguna de las
            /// dos comprobaciones concluye.
            static var cloudUnverifiedTitle: String { ls("welcome.restore.cloudUnverifiedTitle", comment: "") }
            static var cloudUnverifiedBody: String { ls("welcome.restore.cloudUnverifiedBody", comment: "") }
            /// El tope de la búsqueda se agotó con el import de CloudKit en marcha: los datos EXISTEN y
            /// están bajando. Es el cuarto hecho posible y el contrario de `notFound`, que hasta el
            /// 2026-09-20 era el copy que veía esta persona. Describe lo observado —iCloud sigue
            /// enviando— y da un orden de magnitud, no una promesa: «puede tardar unos minutos» acota
            /// la espera sin comprometer un plazo. Solo lo ve quien tiene un import EN MARCHA y sin
            /// error vigente; el que falla sale por otro lado (`RestoreImportSettlement`), porque a ése
            /// esta frase le mentiría.
            static var importIncompleteTitle: String { ls("welcome.restore.importIncompleteTitle", comment: "") }
            static var importIncompleteBody: String { ls("welcome.restore.importIncompleteBody", comment: "") }
            static var startFresh: String { ls("welcome.restore.startFresh", comment: "") }
            static var retry: String { ls("welcome.restore.retry", comment: "") }
            static var errorTitle: String { ls("welcome.restore.errorTitle", comment: "") }
            static var errorBody: String { ls("welcome.restore.errorBody", comment: "") }
            static var iCloudDisabledTitle: String { ls("welcome.restore.iCloudDisabledTitle", comment: "") }
            static var iCloudDisabledBody: String { ls("welcome.restore.iCloudDisabledBody", comment: "") }
            static var openSettings: String { ls("welcome.restore.openSettings", comment: "") }
            static var startFreshConfirmTitle: String { ls("welcome.restore.startFreshConfirm.title", comment: "") }
            static var startFreshConfirmBody: String { ls("welcome.restore.startFreshConfirm.body", comment: "") }
            static var startFreshConfirmConfirm: String { ls("welcome.restore.startFreshConfirm.confirm", comment: "") }
            static var startFreshConfirmCancel: String { ls("welcome.restore.startFreshConfirm.cancel", comment: "") }
        }

        enum Invite {
            static var title: String { ls("welcome.invite.title", comment: "") }
            static var body: String { ls("welcome.invite.body", comment: "") }
            static var placeholder: String { ls("welcome.invite.placeholder", comment: "") }
            static var invalidLink: String { ls("welcome.invite.invalidLink", comment: "") }
            static var join: String { ls("welcome.invite.join", comment: "") }
            static var back: String { ls("welcome.invite.back", comment: "") }
        }

        // MARK: - Hero (A4 v3.1: pantalla de presentación pre-Chooser)

        enum Hero {
            static var title: String { ls("welcome.hero.title", comment: "") }
            static var titleAccent: String { ls("welcome.hero.titleAccent", comment: "") }
            static var cta: String { ls("welcome.hero.cta", comment: "") }
            static var trust: String { ls("welcome.hero.trust", comment: "") }

            // 8 cards animadas (Sprint 2): capture/assistant/groups/budgets/multiAndCurrencies/import/icloud/more.
            static var captureTitle: String { ls("welcome.hero.cards.capture.title", comment: "") }
            static var captureBody: String { ls("welcome.hero.cards.capture.body", comment: "") }
            static var assistantTitle: String { ls("welcome.hero.cards.assistant.title", comment: "") }
            static var assistantBody: String { ls("welcome.hero.cards.assistant.body", comment: "") }
            static var groupsTitle: String { ls("welcome.hero.cards.groups.title", comment: "") }
            static var groupsBody: String { ls("welcome.hero.cards.groups.body", comment: "") }
            static var budgetsTitle: String { ls("welcome.hero.cards.budgets.title", comment: "") }
            static var budgetsBody: String { ls("welcome.hero.cards.budgets.body", comment: "") }
            static var multiAndCurrenciesTitle: String { ls("welcome.hero.cards.multiAndCurrencies.title", comment: "") }
            static var multiAndCurrenciesBody: String { ls("welcome.hero.cards.multiAndCurrencies.body", comment: "") }
            static var importTitle: String { ls("welcome.hero.cards.import.title", comment: "") }
            static var importBody: String { ls("welcome.hero.cards.import.body", comment: "") }
            static var icloudTitle: String { ls("welcome.hero.cards.icloud.title", comment: "") }
            static var icloudBody: String { ls("welcome.hero.cards.icloud.body", comment: "") }
            static var moreTitle: String { ls("welcome.hero.cards.more.title", comment: "") }
            static var moreBody: String { ls("welcome.hero.cards.more.body", comment: "") }
        }

        // MARK: - FreshStart (segunda barrera: alert al tap "Soy nuevo" si hay data residual)

        enum FreshStart {
            static var alertTitle: String { ls("welcome.freshStart.alertTitle", comment: "") }
            static var alertMessage: String { ls("welcome.freshStart.alertMessage", comment: "") }
            static var alertConfirm: String { ls("welcome.freshStart.alertConfirm", comment: "") }
            /// El wipe LANZÓ. Antes este camino era mudo fuera de Debug y la app entraba igual al
            /// onboarding «de cero» sobre datos que no se borraron.
            static var failedTitle: String { ls("welcome.freshStart.failedTitle", comment: "") }
            static var failedMessage: String { ls("welcome.freshStart.failedMessage", comment: "") }
        }
    }

    // MARK: - Onboarding

    enum Onboarding {
        static var welcomeTitle: String {
            ls("onboarding.welcomeTitle", comment: "")
        }
        static var welcomeSubtitle: String {
            ls("onboarding.welcomeSubtitle", comment: "")
        }
        static var nameLabel: String {
            ls("onboarding.nameLabel", comment: "")
        }
        static var namePlaceholder: String {
            ls("onboarding.namePlaceholder", comment: "")
        }
        static var currencyTitle: String {
            ls("onboarding.currencyTitle", comment: "")
        }
        static var currencySubtitle: String {
            ls("onboarding.currencySubtitle", comment: "")
        }
        static var secondaryTitle: String {
            ls("onboarding.secondaryTitle", comment: "")
        }
        static var secondarySubtitle: String {
            ls("onboarding.secondarySubtitle", comment: "")
        }
        static func secondaryHint(_ count: Int, _ max: Int) -> String {
            String(format: ls("onboarding.secondaryHint", comment: ""), count, max)
        }
        static var periodTitle: String {
            ls("onboarding.periodTitle", comment: "")
        }
        static var periodSubtitle: String {
            ls("onboarding.periodSubtitle", comment: "")
        }
        static var finish: String {
            ls("onboarding.finish", comment: "")
        }
        static var startUsingYala: String {
            ls("onboarding.startUsingYala", comment: "")
        }
        static var categoriesTitle: String {
            ls("onboarding.categoriesTitle", comment: "")
        }
        static var categoriesSubtitle: String {
            ls("onboarding.categoriesSubtitle", comment: "")
        }
        static var categoriesYes: String {
            ls("onboarding.categoriesYes", comment: "")
        }
        static var categoriesNo: String {
            ls("onboarding.categoriesNo", comment: "")
        }
        static var categoriesRecommended: String {
            ls("onboarding.categoriesRecommended", comment: "")
        }
        static var categoriesInfo: String {
            ls("onboarding.categoriesInfo", comment: "")
        }
        static var notificationsTitle: String {
            ls("onboarding.notificationsTitle", comment: "")
        }
        static var notificationsSubtitle: String {
            ls("onboarding.notificationsSubtitle", comment: "")
        }
        static var notificationsSkip: String {
            ls("onboarding.notificationsSkip", comment: "")
        }
        static var notificationsSelectAll: String {
            ls("onboarding.notificationsSelectAll", comment: "")
        }
        static var notificationsDeselectAll: String {
            ls("onboarding.notificationsDeselectAll", comment: "")
        }
        static var recommended: String {
            ls("onboarding.recommended", comment: "")
        }
        static var languageTitle: String {
            ls("onboarding.languageTitle", comment: "")
        }
        static var languageSubtitle: String {
            ls("onboarding.languageSubtitle", comment: "")
        }
        // Expenses Only Mode step
        static var expensesOnlyTitle: String {
            ls("onboarding.expensesOnlyTitle", comment: "")
        }
        static var expensesOnlySubtitle: String {
            ls("onboarding.expensesOnlySubtitle", comment: "")
        }
        static var expensesOnlyOptionAll: String {
            ls("onboarding.expensesOnlyOptionAll", comment: "")
        }
        static var expensesOnlyOptionExpenses: String {
            ls("onboarding.expensesOnlyOptionExpenses", comment: "")
        }
        static var expensesOnlyDescAll: String {
            ls("onboarding.expensesOnlyDescAll", comment: "")
        }
        static var expensesOnlyDescExpenses: String {
            ls("onboarding.expensesOnlyDescExpenses", comment: "")
        }
        // Usage mode: 3 options (Solo gastos, Día a día, Control total)
        static var usageModeExpensesOnly: String { ls("onboarding.usageMode.expensesOnly", comment: "") }
        static var usageModeExpensesOnlyQuote: String { ls("onboarding.usageMode.expensesOnly.quote", comment: "") }
        static var usageModeExpensesOnlyDesc: String { ls("onboarding.usageMode.expensesOnly.desc", comment: "") }
        static var usageModeDayToDay: String { ls("onboarding.usageMode.dayToDay", comment: "") }
        static var usageModeDayToDayQuote: String { ls("onboarding.usageMode.dayToDay.quote", comment: "") }
        static var usageModeDayToDayDesc: String { ls("onboarding.usageMode.dayToDay.desc", comment: "") }
        static var usageModeFullControl: String { ls("onboarding.usageMode.fullControl", comment: "") }
        static var usageModeFullControlQuote: String { ls("onboarding.usageMode.fullControl.quote", comment: "") }
        static var usageModeFullControlDesc: String { ls("onboarding.usageMode.fullControl.desc", comment: "") }
        static var privacyTitle: String { ls("onboarding.privacyTitle", comment: "") }
        static var privacySubtitle: String { ls("onboarding.privacySubtitle", comment: "") }
        static var privacyLocal: String { ls("onboarding.privacyLocal", comment: "") }
        static var privacyNoTracking: String { ls("onboarding.privacyNoTracking", comment: "") }
        static var privacyIcloud: String { ls("onboarding.privacyIcloud", comment: "") }
        static var categoriesDefault: String { ls("onboarding.categoriesDefault", comment: "") }
        static var categoriesCustom: String { ls("onboarding.categoriesCustom", comment: "") }
        static var privacyTutorialsHint: String { ls("onboarding.privacyTutorialsHint", comment: "") }
        static var tutorialsTitle: String { ls("onboarding.tutorialsTitle", comment: "") }
        static var tutorialsSubtitle: String { ls("onboarding.tutorialsSubtitle", comment: "") }
        static var tutorialsExplore: String { ls("onboarding.tutorialsExplore", comment: "") }
        static var tutorialsSettingsHint: String { ls("onboarding.tutorialsSettingsHint", comment: "") }

        // Account Setup step
        static var accountTitle: String { ls("onboarding.accountTitle", comment: "") }
        static var accountSubtitle: String { ls("onboarding.accountSubtitle", comment: "") }
        static var accountTypeLabel: String { ls("onboarding.accountTypeLabel", comment: "") }
        static var accountNameLabel: String { ls("onboarding.accountNameLabel", comment: "") }
        static var accountNamePlaceholder: String { ls("onboarding.accountNamePlaceholder", comment: "") }
        static var accountCurrencyLabel: String { ls("onboarding.accountCurrencyLabel", comment: "") }
        static var accountBalanceLabel: String { ls("onboarding.accountBalanceLabel", comment: "") }
        static var accountBalanceHint: String { ls("onboarding.accountBalanceHint", comment: "") }
        static var accountBalanceSkipHint: String { ls("onboarding.accountBalanceSkipHint", comment: "") }
        static var accountBalanceHintGeneral: String { ls("onboarding.accountBalanceHintGeneral", comment: "") }
        static var accountBalanceHintCash: String { ls("onboarding.accountBalanceHintCash", comment: "") }
        static var accountBalanceHintChecking: String { ls("onboarding.accountBalanceHintChecking", comment: "") }
        static var accountBalanceHintSavings: String { ls("onboarding.accountBalanceHintSavings", comment: "") }
        static var accountBalanceLearnMore: String { ls("onboarding.accountBalanceLearnMore", comment: "") }
        static var balanceGuideHint: String { ls("onboarding.balanceGuideHint", comment: "") }
        static var balanceManualOption: String { ls("onboarding.balanceManualOption", comment: "") }
        static var balanceManualHint: String { ls("onboarding.balanceManualHint", comment: "") }
        static var balanceGuidedIncompleteHint: String { ls("onboarding.balanceGuidedIncompleteHint", comment: "") }
        // UX 2.2 · L1UI (pasada UI del lote 1)
        static var balanceGuidedTitle: String { ls("onboarding.balanceGuided.title", comment: "") }
        static var balanceGuidedSubtitle: String { ls("onboarding.balanceGuided.subtitle", comment: "") }
        static var balancePlaceholder: String { ls("onboarding.balance.placeholder", comment: "") }
        static var balanceRequiredHint: String { ls("onboarding.balance.requiredHint", comment: "") }
        /// «Paso **N** de M», con el número en markdown para pintarlo en negrita.
        static var progressStepFormat: String { ls("onboarding.progress.step", comment: "") }
        static var accountNameAllTogetherFormat: String { ls("onboarding.accountName.allTogether", comment: "") }
        static var privacyLocalShort: String { ls("onboarding.privacyLocalShort", comment: "") }
        static var privacyNoTrackingShort: String { ls("onboarding.privacyNoTrackingShort", comment: "") }
        static var privacyIcloudShort: String { ls("onboarding.privacyIcloudShort", comment: "") }
        static var privacyAIShort: String { ls("onboarding.privacyAIShort", comment: "") }
        static var privacyAIDetail: String { ls("onboarding.privacyAIDetail", comment: "") }
        static var accountBalanceGuideTitle: String { ls("onboarding.accountBalanceGuideTitle", comment: "") }
        static var accountBalanceGuideIntro: String { ls("onboarding.accountBalanceGuideIntro", comment: "") }
        static var accountBalanceGuideGeneral: String { ls("onboarding.accountBalanceGuideGeneral", comment: "") }
        static var accountBalanceGuideCash: String { ls("onboarding.accountBalanceGuideCash", comment: "") }
        static var accountBalanceGuideChecking: String { ls("onboarding.accountBalanceGuideChecking", comment: "") }
        static var accountBalanceGuideSavings: String { ls("onboarding.accountBalanceGuideSavings", comment: "") }
        static var accountBalanceGuideClosing: String { ls("onboarding.accountBalanceGuideClosing", comment: "") }
        static var accountBalanceHintCreditCard: String { ls("onboarding.accountBalanceHintCreditCard", comment: "") }
        // Balance Calculator Sheet — instruction + mode toggle
        static var calcInstruction: String { ls("onboarding.calc.instruction", comment: "") }
        static var calcDirectSpending: String { ls("onboarding.calc.directSpending", comment: "") }
        static var calcDirectSpendingHint: String { ls("onboarding.calc.directSpendingHint", comment: "") }
        static var calcSwitchToDirect: String { ls("onboarding.calc.switchToDirect", comment: "") }
        static var calcSwitchToDetailed: String { ls("onboarding.calc.switchToDetailed", comment: "") }
        // Balance Calculator Sheet — field hints
        static var calcBankAccountsHint: String { ls("onboarding.calc.bankAccountsHint", comment: "") }
        static var calcSavingsHint: String { ls("onboarding.calc.savingsHint", comment: "") }
        static var calcCashHint: String { ls("onboarding.calc.cashHint", comment: "") }
        static var calcCreditCardSpendingHint: String { ls("onboarding.calc.creditCardSpendingHint", comment: "") }
        static var calcCreditLineHint: String { ls("onboarding.calc.creditLineHint", comment: "") }
        static var calcAvailableCreditHint: String { ls("onboarding.calc.availableCreditHint", comment: "") }
        // Balance Calculator Sheet
        static var calcTitle: String { ls("onboarding.calc.title", comment: "") }
        static var calcIntro: String { ls("onboarding.calc.intro", comment: "") }
        static var calcBankAccounts: String { ls("onboarding.calc.bankAccounts", comment: "") }
        static var calcSavings: String { ls("onboarding.calc.savings", comment: "") }
        static var calcCash: String { ls("onboarding.calc.cash", comment: "") }
        static var calcCreditCardSpending: String { ls("onboarding.calc.creditCardSpending", comment: "") }
        static var calcOptional: String { ls("onboarding.calc.optional", comment: "") }
        static var calcAvailable: String { ls("onboarding.calc.available", comment: "") }
        static var calcBalance: String { ls("onboarding.calc.balance", comment: "") }
        static var calcTipCashFlow: String { ls("onboarding.calc.tipCashFlow", comment: "") }
        static var calcTipPatrimonial: String { ls("onboarding.calc.tipPatrimonial", comment: "") }
        static var calcUseBalance: String { ls("onboarding.calc.useBalance", comment: "") }
        static var calcAdjustLater: String { ls("onboarding.calc.adjustLater", comment: "") }
        // Credit card calculator
        static var calcCreditCardTitle: String { ls("onboarding.calc.creditCard.title", comment: "") }
        static var calcCreditLine: String { ls("onboarding.calc.creditLine", comment: "") }
        static var calcAvailableCredit: String { ls("onboarding.calc.availableCredit", comment: "") }
        static var calcCurrentSpending: String { ls("onboarding.calc.currentSpending", comment: "") }
        static var calcYourBalance: String { ls("onboarding.calc.yourBalance", comment: "") }
        static var calcCreditCardTip: String { ls("onboarding.calc.creditCard.tip", comment: "") }
        static var calcResultBalance: String { ls("onboarding.calc.result.balance", comment: "") }
        static var calcResultAvailable: String { ls("onboarding.calc.result.available", comment: "") }
        static var calcCreditCardOwed: String { ls("onboarding.calc.creditCard.owed", comment: "") }
        /// «Línea **%1$@** − Disponible **%2$@**», cifras en markdown.
        static var calcCreditCardFormulaFormat: String { ls("onboarding.calc.creditCard.formula", comment: "") }
        // Simple account explanations (cash/checking/savings)
        // Shared expenses (patrimonial only)
        static var calcSharedExpenses: String { ls("onboarding.calc.sharedExpenses", comment: "") }
        static var calcOthersOweMe: String { ls("onboarding.calc.othersOweMe", comment: "") }
        static var calcIOwe: String { ls("onboarding.calc.iOwe", comment: "") }
        static var calcCashExplanation: String { ls("onboarding.calc.cashExplanation", comment: "") }
        static var calcCheckingExplanation: String { ls("onboarding.calc.checkingExplanation", comment: "") }
        static var calcSavingsExplanation: String { ls("onboarding.calc.savingsExplanation", comment: "") }
        static var calcBalanceLabelChecking: String { ls("onboarding.calc.balanceLabelChecking", comment: "") }
        static var calcBalanceLabelSavings: String { ls("onboarding.calc.balanceLabelSavings", comment: "") }
        static var calcBalanceLabelCash: String { ls("onboarding.calc.balanceLabelCash", comment: "") }
        static var accountImportTip: String { ls("onboarding.accountImportTip", comment: "") }
        static var accountMoreTip: String { ls("onboarding.accountMoreTip", comment: "") }

        // Purpose step (binary: solo gastos vs control)
        static var purposeTitle: String { ls("onboarding.purpose.title", comment: "") }
        static var purposeExpenses: String { ls("onboarding.purpose.expenses", comment: "") }
        static var purposeExpensesDesc: String { ls("onboarding.purpose.expensesDesc", comment: "") }
        static var purposeControl: String { ls("onboarding.purpose.control", comment: "") }
        static var purposeControlDesc: String { ls("onboarding.purpose.controlDesc", comment: "") }
        /// Que el modo se cambia luego (UX 2.2 · L1-5): quita el miedo a equivocarse al elegir.
        static var purposeChangeLaterHint: String { ls("onboarding.purpose.changeLaterHint", comment: "") }
        // «Todo junto en una sola cuenta»: primera opción del paso «¿Dónde está tu dinero?» (UX 2.2 · L1-9).
        static var accountsSingle: String { ls("onboarding.accounts.single", comment: "") }
        static var accountsSingleDesc: String { ls("onboarding.accounts.singleDesc", comment: "") }
        // «¿Dónde está tu dinero?»: una sola cuenta o un tipo de cuenta (antes, dos pasos)
        static var accountTypeTitle: String { ls("onboarding.accountType.title", comment: "") }
        static var accountTypeSubtitle: String { ls("onboarding.accountType.subtitle", comment: "") }
        static var accountTypeCheckingHint: String { ls("onboarding.accountType.checkingHint", comment: "") }
        static var accountTypeSavingsHint: String { ls("onboarding.accountType.savingsHint", comment: "") }
        static var accountTypeCreditHint: String { ls("onboarding.accountType.creditHint", comment: "") }
        static var accountTypeCashHint: String { ls("onboarding.accountType.cashHint", comment: "") }
        // Name hint
        static var nameHint: String { ls("onboarding.nameHint", comment: "") }
        // Categories subcategory view
        static var categoriesViewSubs: String { ls("onboarding.categories.viewSubs", comment: "") }
        // (v1 goal/style/accountGuided keys removed — unused in v2)
        // Currency + Name step (adaptive by account organization)
        static var currencyNameTitleSingle: String { ls("onboarding.currencyName.titleSingle", comment: "") }
        static var currencyNameSubtitleSingle: String { ls("onboarding.currencyName.subtitleSingle", comment: "") }
        static var currencyNameTitleSeparate: String { ls("onboarding.currencyName.titleSeparate", comment: "") }
        static var currencyNameSubtitleSeparate: String { ls("onboarding.currencyName.subtitleSeparate", comment: "") }
        /// «Solo gastos» tiene su propio copy (UX 2.2 · L1-11): el de una sola cuenta habla de «llevar el control»,
        /// justo lo que esa persona acaba de decir que no quiere.
        static var currencyNameTitleExpenses: String { ls("onboarding.currencyName.titleExpenses", comment: "") }
        static var currencyNameSubtitleExpenses: String { ls("onboarding.currencyName.subtitleExpenses", comment: "") }
        // Balance step
        static var balanceTitle: String { ls("onboarding.balance.title", comment: "") }
        static var balanceSubtitle: String { ls("onboarding.balance.subtitle", comment: "") }
        // Confirmation step
        static var confirmTitle: String { ls("onboarding.confirm.title", comment: "") }
        static var confirmAccountLabel: String { ls("onboarding.confirm.accountLabel", comment: "") }
        static var confirmCurrencyLabel: String { ls("onboarding.confirm.currencyLabel", comment: "") }
        static var confirmBalanceLabel: String { ls("onboarding.confirm.balanceLabel", comment: "") }
        static var confirmModeLabel: String { ls("onboarding.confirm.modeLabel", comment: "") }
        static var confirmMotivationExpenses: String { ls("onboarding.confirm.motivationExpenses", comment: "") }
        static var confirmMotivationDayToDay: String { ls("onboarding.confirm.motivationDayToDay", comment: "") }
        static var confirmMotivationFullControl: String { ls("onboarding.confirm.motivationFullControl", comment: "") }

        // Quick Budget step
        static var budgetTitle: String { ls("onboarding.budgetTitle", comment: "") }
        static var budgetSubtitle: String { ls("onboarding.budgetSubtitle", comment: "") }
        static var budgetYes: String { ls("onboarding.budgetYes", comment: "") }
        static var budgetNo: String { ls("onboarding.budgetNo", comment: "") }
        static var budgetCategoryLabel: String { ls("onboarding.budgetCategoryLabel", comment: "") }
        static var budgetAmountLabel: String { ls("onboarding.budgetAmountLabel", comment: "") }
        static var budgetAmountPlaceholder: String { ls("onboarding.budgetAmountPlaceholder", comment: "") }
        static var budgetMoreTip: String { ls("onboarding.budgetMoreTip", comment: "") }
        static var budgetPreviewLabel: String { ls("onboarding.budgetPreviewLabel", comment: "") }
    }

    // MARK: - Bulk Edit

    enum BulkEdit {
        static var currencyWarning: String {
            ls("bulkEdit.currencyWarning", comment: "")
        }
        static var cannotEditGroupRecords: String {
            ls("bulkEdit.cannotEditGroupRecords", comment: "Editar varios: la selección lleva registros de un grupo")
        }
        /// Card 6u5f: la categoría de la pata que lleva tu parte partida en líneas sale de ellas; se cambia en «Partir tu parte».
        static var cannotEditSplitRecipeCategory: String {
            ls("bulkEdit.cannotEditSplitRecipeCategory", comment: "Editar varios: un registro tiene tu parte partida en líneas")
        }
        static func editCount(_ count: Int) -> String {
            String(format: ls("bulkEdit.editCount", comment: ""), count)
        }
        static var successMessage: String {
            ls("bulkEdit.successMessage", comment: "")
        }
        static var commonTags: String {
            ls("bulkEdit.commonTags", comment: "")
        }
        static var partialTags: String {
            ls("bulkEdit.partialTags", comment: "")
        }
        static var availableTags: String {
            ls("bulkEdit.availableTags", comment: "")
        }
        static var cannotEditTransferSubcategory: String {
            ls("bulkEdit.cannotEditTransferSubcategory", comment: "")
        }
        static var cannotEditTransferAmountCrossCurrency: String {
            ls("bulkEdit.cannotEditTransferAmountCrossCurrency", comment: "")
        }
        static var cannotEditTransferAccount: String {
            ls("bulkEdit.cannotEditTransferAccount", comment: "")
        }
    }

    // MARK: - Voice Language

    enum VoiceLanguage {
        /// «Idioma de la app»: la voz se transcribe en el idioma elegido en Yala.
        static var appLanguage: String {
            ls("voiceLanguage.appLanguage", comment: "Voice language option that follows the language chosen in the app")
        }
    }

    // MARK: - Inbox

    enum Inbox {
        static var title: String {
            ls("inbox.title", comment: "")
        }
        // A0-Bridge V2.0 (P1-3): CTA desde TX bridgeada read-only con draft pendiente
        static var openInbox: String { ls("inbox.openInbox", comment: "") }

        /// Aviso y hoja de los gastos de grupo repetidos (bug del 2026-11-09): borrador «Elige cuenta» o «Préstamo a
        /// grupos» de más en un gasto que ya está en tus registros. Las cifras van fuera de la frase («Borradores de más:
        /// 1»), para no depender de plurales en los 16 idiomas.
        enum GroupLeftovers {
            static var bannerTitle: String { ls("inbox.groupLeftovers.bannerTitle", comment: "") }
            static var bannerMessage: String { ls("inbox.groupLeftovers.bannerMessage", comment: "") }
            static var bannerAction: String { ls("inbox.groupLeftovers.bannerAction", comment: "") }
            static var intro: String { ls("inbox.groupLeftovers.intro", comment: "") }
            static func extraDrafts(_ count: Int) -> String {
                String(format: ls("inbox.groupLeftovers.extraDrafts", comment: ""), count)
            }
            static func extraLoans(_ count: Int) -> String {
                String(format: ls("inbox.groupLeftovers.extraLoans", comment: ""), count)
            }
            static var remove: String { ls("inbox.groupLeftovers.remove", comment: "") }
            static var confirmTitle: String { ls("inbox.groupLeftovers.confirmTitle", comment: "") }
            static var confirmMessage: String { ls("inbox.groupLeftovers.confirmMessage", comment: "") }
            static var confirmAction: String { ls("inbox.groupLeftovers.confirmAction", comment: "") }
            static var failed: String { ls("inbox.groupLeftovers.failed", comment: "") }
        }

        /// Convertir un borrador en transferencia entre cuentas (YAL-362).
        enum Transfer {
            /// El borrador marcado no tiene la cuenta de enfrente en este teléfono.
            static var counterpartyMissing: String { ls("inbox.transfer.counterpartyMissing", comment: "") }
            static var partnerTitle: String { ls("inbox.transfer.partnerTitle", comment: "") }
            /// %1$@ = importe de la otra pierna, %2$@ = su cuenta.
            static func partnerMessage(_ amount: String, _ account: String) -> String {
                String(format: ls("inbox.transfer.partnerMessage", comment: ""), amount, account)
            }
            static var partnerYes: String { ls("inbox.transfer.partnerYes", comment: "") }
            static var partnerNo: String { ls("inbox.transfer.partnerNo", comment: "") }
        }

        // A0-Bridge V2.0 (P1-4): sheets finalización drafts especializados
        enum GroupExpenseDraft {
            static var title: String { ls("inbox.groupExpenseDraft.title", comment: "") }
            static var assignSubcategory: String { ls("inbox.groupExpenseDraft.assignSubcategory", comment: "") }
            /// Banner explicativo (asignar categoría). Formato: %@ = nombre del grupo.
            static var banner: String { ls("inbox.groupExpenseDraft.banner", comment: "") }
            /// Card 9o4n: el borrador de cuenta de un gasto de grupo que ya está en tus cuentas (otro borrador lo aprobó).
            static var alreadyRegistered: String { ls("inbox.groupExpenseDraft.alreadyRegistered", comment: "") }
        }

        enum GroupSettlementDraft {
            static var title: String { ls("inbox.groupSettlementDraft.title", comment: "") }
            static var assignAccount: String { ls("inbox.groupSettlementDraft.assignAccount", comment: "") }
            /// Banner explicativo (liquidación). Formato: %@ = nombre del grupo.
            static var banner: String { ls("inbox.groupSettlementDraft.banner", comment: "") }
            /// Error al finalizar el borrador de una liquidación cuyo pago ya está registrado (hay marca de aprobación).
            static var alreadyRegistered: String { ls("inbox.groupSettlementDraft.alreadyRegistered", comment: "") }
            /// UX 2.2 · L13-12: el borrador de un pago, con nombre. «Pago a Ana · Viaje a Cusco» / «Pago de Ana · …».
            static func paidTo(_ name: String, group: String) -> String {
                String(format: ls("inbox.groupSettlementDraft.paidTo", comment: ""), name, group)
            }
            static func paidBy(_ name: String, group: String) -> String {
                String(format: ls("inbox.groupSettlementDraft.paidBy", comment: ""), name, group)
            }
            /// Grupos B · card 10: lo que el pago cobra de una venta. «Cobras «%1$@»: %2$@ de %3$@ cuentan como ingreso hoy.»
            static func collectsOneToday(_ sale: String, _ amount: String, _ category: String) -> String {
                String(format: ls("inbox.groupSettlementDraft.collectsOneToday", comment: ""), sale, amount, category)
            }
            /// Igual, con un pago que no es de hoy. %4$@ = la fecha del pago.
            static func collectsOneOn(_ sale: String, _ amount: String, _ category: String, _ date: String) -> String {
                String(format: ls("inbox.groupSettlementDraft.collectsOneOn", comment: ""), sale, amount, category, date)
            }
            /// Un pago que cobra varias ventas. %@ = el total cobrado.
            static func collectsManyToday(_ amount: String) -> String {
                String(format: ls("inbox.groupSettlementDraft.collectsManyToday", comment: ""), amount)
            }
            /// Igual, con un pago que no es de hoy. %2$@ = la fecha del pago.
            static func collectsManyOn(_ amount: String, _ date: String) -> String {
                String(format: ls("inbox.groupSettlementDraft.collectsManyOn", comment: ""), amount, date)
            }
        }

        /// Aviso de que cambió el importe de una liquidación ya aprobada a una cuenta real (ticket
        /// `settlement-amount-edited-after-approval-leaves-the-bank-stale`).
        enum GroupSettlementAmountChange {
            static var title: String { ls("inbox.groupSettlementAmountChange.title", comment: "") }
            /// La otra persona me pagó. Formato: persona, grupo, importe revisado, importe nuevo, cuenta, importe en la cuenta.
            static func bannerReceived(_ person: String, _ group: String, _ before: String, _ now: String,
                                       _ account: String, _ inAccount: String) -> String {
                String(format: ls("inbox.groupSettlementAmountChange.bannerReceived", comment: ""),
                       person, group, before, now, account, inAccount)
            }
            /// Yo le pagué a la otra persona. Mismo formato.
            static func bannerSent(_ person: String, _ group: String, _ before: String, _ now: String,
                                   _ account: String, _ inAccount: String) -> String {
                String(format: ls("inbox.groupSettlementAmountChange.bannerSent", comment: ""),
                       person, group, before, now, account, inAccount)
            }
            /// Sin el nombre de la otra persona. Formato: grupo, importe revisado, importe nuevo, cuenta, importe en la cuenta.
            static func bannerUnnamed(_ group: String, _ before: String, _ now: String,
                                      _ account: String, _ inAccount: String) -> String {
                String(format: ls("inbox.groupSettlementAmountChange.bannerUnnamed", comment: ""),
                       group, before, now, account, inAccount)
            }
            /// Botón principal. Formato: importe nuevo.
            static func adjust(_ amount: String) -> String {
                String(format: ls("inbox.groupSettlementAmountChange.adjust", comment: ""), amount)
            }
            /// Botón secundario. Formato: importe en la cuenta.
            static func keep(_ amount: String) -> String {
                String(format: ls("inbox.groupSettlementAmountChange.keep", comment: ""), amount)
            }
            /// Segunda línea de la fila. Formato: cuenta, importe en la cuenta.
            static func rowDetail(_ account: String, _ inAccount: String) -> String {
                String(format: ls("inbox.groupSettlementAmountChange.rowDetail", comment: ""), account, inAccount)
            }
            static var transactionGone: String { ls("inbox.groupSettlementAmountChange.transactionGone", comment: "") }
        }

        // M6: sheet finalización Caso A pendiente cuenta.
        enum GroupExpenseAccountDraft {
            static var title: String { ls("inbox.groupExpenseAccountDraft.title", comment: "") }
            static var assignAccount: String { ls("inbox.groupExpenseAccountDraft.assignAccount", comment: "") }
            /// Banner explicativo (asignar cuenta). Formato: %@ = nombre del grupo.
            static var banner: String { ls("inbox.groupExpenseAccountDraft.banner", comment: "") }
        }

        // Enfoque B: sheet finalización Caso A cuando faltan cuenta + subcategoría (match falla).
        enum GroupExpenseAccountSubcategoryDraft {
            static var title: String { ls("inbox.groupExpenseAccountSubcategoryDraft.title", comment: "") }
            /// Banner explicativo (asignar cuenta + subcategoría). Formato: %@ = nombre del grupo.
            static var banner: String { ls("inbox.groupExpenseAccountSubcategoryDraft.banner", comment: "") }
        }

        enum GroupDraft {
            static var finalize: String { ls("inbox.groupDraft.finalize", comment: "") }
            static var fromGroup: String { ls("inbox.groupDraft.fromGroup", comment: "") }
            /// UX 2.2 · L13-15: «¿Ya lo apuntaste?» con los movimientos parecidos del día.
            static var linkTitle: String { ls("inbox.groupDraft.linkTitle", comment: "") }
            static var linkHint: String { ls("inbox.groupDraft.linkHint", comment: "") }
            static var linkRowHint: String { ls("inbox.groupDraft.linkRowHint", comment: "") }
        }
        static var pending: String {
            ls("inbox.pending", comment: "")
        }
        static var archived: String {
            ls("inbox.archived", comment: "")
        }
        static var noDescription: String {
            ls("inbox.noDescription", comment: "")
        }
        static var noAmount: String {
            ls("inbox.noAmount", comment: "")
        }
        static var missingLabel: String {
            ls("inbox.missingLabel", comment: "")
        }
        static var needsAccount: String {
            ls("inbox.needsAccount", comment: "")
        }
        static var needsSubcategory: String {
            ls("inbox.needsSubcategory", comment: "")
        }
        static var approve: String {
            ls("inbox.approve", comment: "")
        }
        static var delete: String {
            ls("inbox.delete", comment: "")
        }
        static var noPending: String {
            ls("inbox.noPending", comment: "")
        }
        static var noPendingDescription: String {
            ls("inbox.noPendingDescription", comment: "")
        }
        /// Tras tocar la notificación de un movimiento del banco, mientras la app lo trae (`BusquedaAvisoBanco`).
        static var bankSearchTitle: String {
            ls("inbox.bankSearch.title", comment: "")
        }
        static var bankSearchMessage: String {
            ls("inbox.bankSearch.message", comment: "")
        }
        static var bulkHint: String {
            ls("inbox.bulkHint", comment: "")
        }
        /// Estado del borrador como lo lee VoiceOver en la fila («pendiente», «aprobado», «rechazado»).
        static func status(_ status: DraftStatus) -> String {
            switch status {
            case .pending: ls("inbox.status.pending", comment: "")
            case .approved: ls("inbox.status.approved", comment: "")
            case .rejected: ls("inbox.status.rejected", comment: "")
            }
        }
        static var newTag: String {
            ls("inbox.newTag", comment: "")
        }
        static var noArchived: String {
            ls("inbox.noArchived", comment: "")
        }
        static var noArchivedDescription: String {
            ls("inbox.noArchivedDescription", comment: "")
        }
        static func selectedCount(_ count: Int) -> String {
            String(format: ls("inbox.selectedCount", comment: ""), count)
        }
        static var editDraft: String {
            ls("inbox.editDraft", comment: "")
        }
        static var cannotApprove: String {
            ls("inbox.cannotApprove", comment: "")
        }
        static var sourceVoice: String {
            ls("inbox.sourceVoice", comment: "")
        }
        static var sourceEmail: String {
            ls("inbox.sourceEmail", comment: "")
        }
        static var sourceScreenshot: String {
            ls("inbox.sourceScreenshot", comment: "")
        }
        static var sourceScreenshotList: String {
            ls("inbox.sourceScreenshotList", comment: "")
        }
        static var sourceReceipt: String {
            ls("inbox.sourceReceipt", comment: "")
        }
        static var sourceScheduledPayment: String {
            ls("inbox.sourceScheduledPayment", comment: "")
        }
        static var sourceSubscription: String {
            ls("inbox.sourceSubscription", comment: "")
        }
        static var sourceApplePay: String {
            ls("inbox.sourceApplePay", comment: "")
        }
        static var sourceAutomation: String {
            ls("inbox.sourceAutomation", comment: "")
        }
        static var sourceSiri: String {
            ls("inbox.sourceSiri", comment: "")
        }
        /// Un borrador que dejó la IA de la persona (Claude, ChatGPT, Grok) por el conector de Yala.
        static var sourceAIConnector: String {
            ls("inbox.sourceAIConnector", comment: "")
        }
        /// Lo que la persona apuntó en Yala web. Nombre de producto: igual en los 16 idiomas.
        static var sourceYalaWeb: String {
            ls("inbox.sourceYalaWeb", comment: "")
        }
        static var sourceGroupExpense: String {
            ls("inbox.sourceGroupExpense", comment: "")
        }
        static var sourceGroupSettlement: String {
            ls("inbox.sourceGroupSettlement", comment: "")
        }
        static var sourceGroupScheduledExpense: String {
            ls("inbox.sourceGroupScheduledExpense", comment: "")
        }
        static var sourceManual: String {
            ls("inbox.sourceManual", comment: "")
        }
        /// "Esta transacción se elimina solo desde el grupo origen."
        static var groupDraftCannotDelete: String {
            ls("inbox.groupDraftCannotDelete", comment: "")
        }
        /// "Quitar de aquí": oculta en este teléfono un gasto de grupo cuyo grupo no está aquí.
        static var hideHere: String {
            ls("inbox.hideHere", comment: "")
        }
        static var hideHereHint: String {
            ls("inbox.hideHereHint", comment: "")
        }
        static var errorNoAccount: String {
            ls("inbox.errorNoAccount", comment: "")
        }
        static var errorNoAmount: String {
            ls("inbox.errorNoAmount", comment: "")
        }
        static var errorNoSubcategory: String {
            ls("inbox.errorNoSubcategory", comment: "")
        }
        static var errorArchivedAccount: String {
            ls("inbox.errorArchivedAccount", comment: "")
        }
        static var errorFutureDate: String {
            ls("inbox.errorFutureDate", comment: "")
        }
        static var errorGroupExpenseGone: String {
            ls("inbox.errorGroupExpenseGone", comment: "")
        }
        static var duplicateWarningTitle: String {
            ls("inbox.duplicateWarningTitle", comment: "")
        }
        static var duplicateWarningMessage: String {
            ls("inbox.duplicateWarningMessage", comment: "")
        }
        /// «Ya hay uno parecido: Wong · S/ 89.90 · 15 oct. ¿Guardarlo de todas formas?» (lote 0 de Bandeja sin duplicados).
        static func duplicateWarningNamed(_ twin: String) -> String {
            String(format: ls("inbox.duplicateWarningNamed", comment: ""), twin)
        }
        static var createAnyway: String {
            ls("inbox.createAnyway", comment: "")
        }
        /// Pantalla final del lote: cuántos se quedaron en la Bandeja por parecerse a un registro que ya existe.
        static func bulkSkippedDuplicates(_ count: Int) -> String {
            String(format: ls("inbox.bulkDuplicates.skipped", comment: ""), count)
        }
        static func deleteConfirmMessage(_ count: Int) -> String {
            String(format: ls("inbox.deleteConfirmMessage", comment: ""), count)
        }
        static func approveableCount(_ count: Int, _ total: Int) -> String {
            String(format: ls("inbox.approveableCount", comment: ""), count, total)
        }
        static var saveLater: String {
            ls("inbox.saveLater", comment: "")
        }
        /// Enlace de un pendiente de pago planificado: asociarlo a un registro ya guardado (lote L09).
        static var plannedLinkExisting: String {
            ls("inbox.planned.linkExisting", comment: "")
        }
        static var deleteTitle: String {
            ls("inbox.deleteTitle", comment: "")
        }
        static var deleteMessage: String {
            ls("inbox.deleteMessage", comment: "")
        }
        static var reject: String {
            ls("inbox.reject", comment: "")
        }
        /// Menú «⋯» del editor del borrador (UX 2.2 · L4-5).
        static var discardToArchived: String { ls("inbox.draft.discardToArchived", comment: "Draft editor menu — moves the draft to Archived") }
        static var deleteForever: String { ls("inbox.draft.deleteForever", comment: "Draft editor menu — deletes the draft for good") }
        /// Aviso tras descartar desde el editor, con su botón para deshacerlo.
        static var movedToArchived: String { ls("inbox.draft.movedToArchived", comment: "Toast after discarding a draft") }
        /// UX 2.2 · L13-11: aviso tras convertir un borrador en gasto de grupo, con «Ver».
        static func movedToGroup(_ group: String) -> String {
            String(format: ls("inbox.movedToGroup", comment: ""), group)
        }
        static var movedToGroupView: String { ls("inbox.movedToGroupView", comment: "") }
        static var undoDiscard: String { ls("inbox.draft.undo", comment: "Toast button — undo the discard") }
        /// Editor de un descartado: «Lo descartaste el 13 oct.» (UX 2.2 · L4-9).
        static func discardedOn(_ date: String) -> String {
            String(format: ls("inbox.draft.discardedOn", comment: "Draft editor of a discarded draft: when it was discarded. %@ = short date"), date)
        }
        /// La frase fija bajo el título de la Bandeja (UX 2.2 · L4-8).
        static var explainer: String { ls("inbox.explainer", comment: "Fixed line under the Inbox title: what lands here") }
        /// «Guardar los N listos» (UX 2.2 · L4-7).
        static func saveReady(_ count: Int) -> String {
            String(format: ls("inbox.saveReady", comment: "Inbox button above the list: save every ready draft at once. %d = count (2 or more)"), count)
        }
        static func saveReadyConfirmTitle(_ count: Int) -> String {
            String(format: ls("inbox.saveReady.confirmTitle", comment: "Confirmation before saving every ready draft. %d = count"), count)
        }
        static var saveReadyConfirmMessage: String { ls("inbox.saveReady.confirmMessage", comment: "Confirmation message before saving every ready draft") }
        static var saveReadyConfirmButton: String { ls("inbox.saveReady.confirmButton", comment: "Confirmation button: save them") }
        /// En la pantalla final, lo que no se guardó y por qué (UX 2.2 · L4-7).
        static func stillPending(_ count: Int) -> String {
            String(format: ls("inbox.stillPending", comment: "Bulk save success: how many drafts are still pending. %d = count"), count)
        }
        /// Bajo «N transacciones creadas»: «S/ 60.50 en total» (UX 2.2 · L4-13).
        static func bulkSuccessTotal(_ amount: String) -> String {
            String(format: ls("inbox.bulkSuccess.total", comment: "Bulk approve success — total saved, e.g. «S/ 60.50 en total»"), amount)
        }
        static var approveAll: String {
            ls("inbox.approveAll", comment: "")
        }
        static var returnToPending: String {
            ls("inbox.returnToPending", comment: "")
        }
        static var discardChangesTitle: String {
            ls("inbox.discardChangesTitle", comment: "")
        }
        static var discardChanges: String {
            ls("inbox.discardChanges", comment: "")
        }
        static var keepEditing: String {
            ls("inbox.keepEditing", comment: "")
        }
        static var discardChangesMessage: String {
            ls("inbox.discardChangesMessage", comment: "")
        }
        static var approveSuccess: String {
            ls("inbox.approveSuccess", comment: "")
        }
        static var approveNext: String {
            ls("inbox.approveNext", comment: "")
        }
        static var transactionCreated: String {
            ls("inbox.transactionCreated", comment: "")
        }
        static var transactionsCreated: String {
            ls("inbox.transactionsCreated", comment: "")
        }
        static var viewInRecords: String {
            ls("inbox.viewInRecords", comment: "")
        }
        static var backToInbox: String {
            ls("inbox.backToInbox", comment: "")
        }

        // MARK: Alert Modal

        enum Alert {
            enum Title {
                static var scheduled: String {
                    ls("inbox.alert.title.scheduled", comment: "")
                }
                static var subscriptions: String {
                    ls("inbox.alert.title.subscriptions", comment: "")
                }
                static var automations: String {
                    ls("inbox.alert.title.automations", comment: "")
                }
                static var mixed: String {
                    ls("inbox.alert.title.mixed", comment: "")
                }
            }

            /// «Borradores de Siri: 2», en su propia línea del aviso (auditoría UX 2.2, L15-7).
            static func siriDrafts(_ count: Int) -> String {
                String(format: ls("inbox.alert.siriDrafts", comment: ""), count)
            }

            enum Message {
                static func scheduled(_ count: Int) -> String {
                    String(format: ls("inbox.alert.message.scheduled", comment: ""), count)
                }
                static func subscriptions(_ count: Int) -> String {
                    String(format: ls("inbox.alert.message.subscriptions", comment: ""), count)
                }
                static func automations(_ count: Int) -> String {
                    String(format: ls("inbox.alert.message.automations", comment: ""), count)
                }

                enum Mixed {
                    static func scheduled(_ count: Int) -> String {
                        String(format: ls("inbox.alert.message.mixed.scheduled", comment: ""), count)
                    }
                    static func subscriptions(_ count: Int) -> String {
                        String(format: ls("inbox.alert.message.mixed.subscriptions", comment: ""), count)
                    }
                    static func automations(_ count: Int) -> String {
                        String(format: ls("inbox.alert.message.mixed.automations", comment: ""), count)
                    }
                }
            }
        }

        static func pendingBadge(_ count: Int) -> String {
            String(format: ls("inbox.pendingBadge", comment: ""), count)
        }
    }

    // MARK: - Voice Input

    /// «Esto leí» / «Esto entendí» con la tarjeta B1 (opción A, Jürgen 2026-11-22).
    enum EstoLei {
        static var seeAll: String { ls("estoLei.seeAll", comment: "Opens the full record editor inside the review sheet") }
        static var seeAllA11y: String { ls("estoLei.seeAllA11y", comment: "") }
        static var chooseCategory: String { ls("estoLei.chooseCategory", comment: "Amber chip when the category is missing") }
        static func toComplete(_ count: Int) -> String {
            String(format: ls("estoLei.toComplete", comment: "How many marked records still miss something"), count)
        }
        static func savedIn(_ account: String) -> String {
            String(format: ls("estoLei.savedIn", comment: "Saved record line: account name"), account)
        }
        static var again: String { ls("estoLei.again", comment: "Record another voice note that adds to the sheet") }
        static var whatYouSaid: String { ls("estoLei.whatYouSaid", comment: "") }
        static var inboxNoticePhoto: String { ls("estoLei.inboxNotice.photo", comment: "") }
        static var inboxNoticeVoice: String { ls("estoLei.inboxNotice.voice", comment: "") }
        static var inboxNoticeView: String { ls("estoLei.inboxNotice.view", comment: "Opens the Inbox") }
        static var appendNotePhoto: String { ls("estoLei.appendNote.photo", comment: "") }
        static var appendNoteVoice: String { ls("estoLei.appendNote.voice", comment: "") }
        static var seePhotos: String { ls("estoLei.seePhotos", comment: "") }
    }

    enum Voice {
        static var title: String {
            ls("voice.title", comment: "")
        }
        /// Card tjws: la etiqueta de VoiceOver de la frase en vivo mientras se graba. Nombra «el dispositivo», no «el iPhone»:
        /// también se oye en el iPad (`LocalizationParityTests.liveTranscriptLabel_namesNoDeviceModel`).
        static var liveTranscriptAccessibility: String {
            ls("voice.live.transcriptAccessibility", comment: "VoiceOver label for the live on-device transcript")
        }
        static var recording: String {
            ls("voice.recording", comment: "")
        }
        static var recorded: String {
            ls("voice.recorded", comment: "")
        }
        static var pleaseWait: String {
            ls("voice.pleaseWait", comment: "")
        }
        static var tapToRecord: String {
            ls("voice.tapToRecord", comment: "")
        }
        static var youCanSay: String {
            ls("voice.youCanSay", comment: "")
        }
        static var hintTypeExample: String {
            ls("voice.hintTypeExample", comment: "")
        }
        static var hintAmountExample: String {
            ls("voice.hintAmountExample", comment: "")
        }
        static var hintSubcategoryExample: String {
            ls("voice.hintSubcategoryExample", comment: "")
        }
        static var hintMerchantExample: String {
            ls("voice.hintMerchantExample", comment: "")
        }
        static var hintTagExample: String {
            ls("voice.hintTagExample", comment: "")
        }
        static var hintDateExample: String {
            ls("voice.hintDateExample", comment: "")
        }
        static var exampleLabel: String {
            ls("voice.exampleLabel", comment: "")
        }
        static var example1: String {
            ls("voice.example1", comment: "")
        }
        static var example2: String {
            ls("voice.example2", comment: "")
        }
        static var example3: String {
            ls("voice.example3", comment: "")
        }
        static var processingAudio: String {
            ls("voice.processingAudio", comment: "")
        }
        static var analyzing: String {
            ls("voice.analyzing", comment: "")
        }
        static var parsing: String {
            ls("voice.parsing", comment: "")
        }
        static var saving: String {
            ls("voice.saving", comment: "")
        }
        static var errorNoAmount: String {
            ls("voice.errorNoAmount", comment: "")
        }
        static var errorNoApiKey: String {
            ls("voice.errorNoApiKey", comment: "")
        }
        static var errorNoConnection: String {
            ls("voice.errorNoConnection", comment: "")
        }
        static var errorMicPermission: String {
            ls("voice.errorMicPermission", comment: "")
        }
        static var errorSaveFailed: String {
            ls("voice.errorSaveFailed", comment: "")
        }
        static var openSettings: String {
            ls("voice.openSettings", comment: "")
        }
        static var tryImage: String {
            ls("voice.tryImage", comment: "")
        }
        static var understanding: String { ls("voice.processing.understanding", comment: "") }
        static var preparing: String { ls("voice.processing.preparing", comment: "") }
        static var recordAgain: String { ls("voice.recordAgain", comment: "") }
        static var reviewTitle: String { ls("voice.review.title", comment: "") }
        static func reviewTitleMany(_ count: Int) -> String {
            String(format: ls("voice.review.titleMany", comment: ""), count)
        }
        static func saveMany(_ count: Int) -> String {
            String(format: ls("voice.review.saveMany", comment: ""), count)
        }
        static var reviewInboxNote: String { ls("voice.review.inboxNote", comment: "") }
        static var reviewSelectAll: String { ls("voice.review.selectAll", comment: "") }
        static var reviewDeselectAll: String { ls("voice.review.deselectAll", comment: "") }
        static func reviewSelectedOf(_ selected: Int, _ total: Int) -> String {
            String(format: ls("voice.review.selectedOf", comment: ""), selected, total)
        }
        static func reviewSaveSelected(_ count: Int, amount: String) -> String {
            String(format: ls("voice.review.saveSelected", comment: ""), count, amount)
        }
        static var reviewMissingHint: String { ls("voice.review.missingHint", comment: "") }
        static var reviewLeftInInbox: String { ls("voice.review.leftInInbox", comment: "") }
        static func reviewIncludeA11y(_ name: String) -> String {
            String(format: ls("voice.review.includeA11y", comment: ""), name)
        }
        static var failureNoConnectionTitle: String { ls("voice.failure.noConnection.title", comment: "") }
        static var failureMicTitle: String { ls("voice.failure.mic.title", comment: "") }
        static var failureNoVoiceTitle: String { ls("voice.failure.noVoice.title", comment: "") }
        static var failureNoVoiceMessage: String { ls("voice.failure.noVoice.message", comment: "") }
        static var failureNoAmountTitle: String { ls("voice.failure.noAmount.title", comment: "") }
        /// Salida a mano cuando la voz o la foto no pueden (UX 2.2 · L4-3).
        static var enterManually: String { ls("voice.enterManually", comment: "Secondary button when voice/photo fails: open the manual entry form") }
        static var failureNoAmountMessage: String { ls("voice.failure.noAmount.message", comment: "") }
        static var failureGenericTitle: String { ls("voice.failure.generic.title", comment: "") }
        static var failureGenericMessage: String { ls("voice.failure.generic.message", comment: "") }
        /// El plan free probó la voz con su cupo de prueba entero (lo decide el gateway: `yala_trial_exhausted`).
        static var failureTrialUsedUpTitle: String { ls("voice.failure.trialUsedUp.title", comment: "Free plan used up its trial voice notes") }
        static var failureTrialUsedUpMessage: String { ls("voice.failure.trialUsedUp.message", comment: "Free plan used up its trial voice notes: Pro has no limit") }
        static var failureBusyTitle: String { ls("voice.failure.busy.title", comment: "Gateway burst limit (429): wait a minute") }
        static var failureBusyMessage: String { ls("voice.failure.busy.message", comment: "Gateway burst limit (429): wait a minute") }
        static var failureDailyLimitTitle: String { ls("voice.failure.dailyLimit.title", comment: "Daily voice quota reached (429)") }
        static var failureDailyLimitMessage: String { ls("voice.failure.dailyLimit.message", comment: "Daily voice quota reached (429)") }
        /// Botón que abre la hoja de Yala Pro desde el cupo de prueba agotado (voz y foto).
        static var trialSeePro: String { ls("ai.trial.seePro", comment: "Button that opens Yala Pro when the trial is used up") }
    }

    // MARK: - Image Input

    enum Image {
        static var title: String {
            ls("image.title", comment: "")
        }
        static var selectTitle: String {
            ls("image.selectTitle", comment: "")
        }
        static var selectSubtitle: String {
            ls("image.selectSubtitle", comment: "")
        }
        static var selectButton: String {
            ls("image.selectButton", comment: "")
        }
        static var processing: String {
            ls("image.processing", comment: "")
        }
        static var processingSubtitle: String {
            ls("image.processingSubtitle", comment: "")
        }
        static var errorTitle: String {
            ls("image.errorTitle", comment: "")
        }
        static var errorLoad: String {
            ls("image.errorLoad", comment: "")
        }
        static var errorNoData: String {
            ls("image.errorNoData", comment: "")
        }
        static var errorUnrecognized: String {
            ls("image.errorUnrecognized", comment: "")
        }
        static var errorGeneric: String {
            ls("image.errorGeneric", comment: "")
        }
        static var errorPhotoPermission: String {
            ls("image.errorPhotoPermission", comment: "")
        }
        static var errorCorrupted: String {
            ls("image.errorCorrupted", comment: "")
        }
        static var errorSaveFailed: String {
            ls("image.errorSaveFailed", comment: "")
        }
        static var errorNoApiKey: String {
            ls("image.errorNoApiKey", comment: "")
        }
        static var errorNoConnection: String {
            ls("image.errorNoConnection", comment: "")
        }
        static var openSettings: String {
            ls("image.openSettings", comment: "")
        }
        static var transactionDetected: String {
            ls("image.transactionDetected", comment: "")
        }
        static var transactionsDetectedCount: String {
            ls("image.transactionsDetectedCount", comment: "")
        }
        static var reviewDraft: String {
            ls("image.reviewDraft", comment: "")
        }
        static var transactionsDetected: String {
            ls("image.transactionsDetected", comment: "")
        }
        static var goToInbox: String {
            ls("image.goToInbox", comment: "")
        }
        static func transactionsDetectedMessage(_ count: Int) -> String {
            String(format: ls("image.transactionsDetectedMessage", comment: ""), count)
        }
        static func analyzingIn(_ seconds: Int) -> String {
            String(format: ls("image.analyzingIn", comment: ""), seconds)
        }
        static func imagesSelected(_ count: Int) -> String {
            String(format: ls("image.imagesSelected", comment: ""), count)
        }
        static var youCanUpload: String {
            ls("image.youCanUpload", comment: "")
        }
        static var hintReceipts: String {
            ls("image.hintReceipts", comment: "")
        }
        static var hintBankScreenshots: String {
            ls("image.hintBankScreenshots", comment: "")
        }
        static var hintRestaurantTickets: String {
            ls("image.hintRestaurantTickets", comment: "")
        }
        static var hintStatements: String {
            ls("image.hintStatements", comment: "")
        }
        static var hintPaymentProofs: String {
            ls("image.hintPaymentProofs", comment: "")
        }
        static var hintMultiple: String {
            ls("image.hintMultiple", comment: "")
        }
        static var exampleLabel: String {
            ls("image.exampleLabel", comment: "")
        }
        static var example1: String {
            ls("image.example1", comment: "")
        }
        static var example2: String {
            ls("image.example2", comment: "")
        }
        static var example3: String {
            ls("image.example3", comment: "")
        }

        /// El registro por imagen de la propuesta C (2026-10-04): elegir, leer, revisar y fallar en la misma hoja.
        enum Entry {
            static var title: String { ls("image.entry.title", comment: "") }
            static var subtitle: String { ls("image.entry.subtitle", comment: "") }
            static var camera: String { ls("image.entry.camera", comment: "") }
            static var photos: String { ls("image.entry.photos", comment: "") }
            static var file: String { ls("image.entry.file", comment: "") }
            static var multipleHint: String { ls("image.entry.multipleHint", comment: "") }
            static var readingOne: String { ls("image.entry.readingOne", comment: "") }
            static var readingMany: String { ls("image.entry.readingMany", comment: "") }
            static var readingStep: String { ls("image.entry.readingStep", comment: "") }
            static func readingProgress(_ current: Int, _ total: Int) -> String {
                String(format: ls("image.entry.readingProgress", comment: ""), current, total)
            }
            static var reviewTitle: String { ls("image.entry.reviewTitle", comment: "") }
            static func reviewTitleMany(_ count: Int) -> String {
                String(format: ls("image.entry.reviewTitleMany", comment: ""), count)
            }
            static func photosFailed(_ count: Int) -> String {
                count == 1
                    ? ls("image.entry.photoFailedOne", comment: "")
                    : String(format: ls("image.entry.photoFailedMany", comment: ""), count)
            }
            static var otherPhoto: String { ls("image.entry.otherPhoto", comment: "") }
            /// Qué contraseña pide un PDF del banco (UX 2.2 · L4-15).
            static var passwordHint: String { ls("image.entry.passwordHint", comment: "Hint under the PDF password message: which password it usually is") }
            /// iPad: soltar un recibo (UX 2.2 · L4-11).
            static var dropHint: String { ls("image.entry.dropHint", comment: "Hint in the photo/file sheet on iPad: you can drop a receipt on the window") }
            static var dropToRead: String { ls("image.entry.dropToRead", comment: "Label shown while dragging a file over the window") }
            static var cancelReading: String { ls("image.entry.cancelReading", comment: "") }
            static var failureNoAmountTitle: String { ls("image.entry.failure.noAmount.title", comment: "") }
            static var failureNoAmountMessage: String { ls("image.entry.failure.noAmount.message", comment: "") }
            static var failureUnreadableTitle: String { ls("image.entry.failure.unreadable.title", comment: "") }
            static var failureUnreadableFileTitle: String { ls("image.entry.failure.unreadableFile.title", comment: "") }
            static var failureUnreadableFileMessage: String {
                ls("image.entry.failure.unreadableFile.message", comment: "")
            }
            static var failureCameraTitle: String { ls("image.entry.failure.camera.title", comment: "") }
            static var failureCameraMessage: String { ls("image.entry.failure.camera.message", comment: "") }
            static var failureGenericTitle: String { ls("image.entry.failure.generic.title", comment: "") }
            static var failureGenericMessage: String { ls("image.entry.failure.generic.message", comment: "") }
            /// El plan free probó la foto con su cupo de prueba entero (`yala_trial_exhausted` del gateway).
            static var failureTrialUsedUpTitle: String { ls("image.entry.failure.trialUsedUp.title", comment: "Free plan used up its trial photos") }
            static var failureTrialUsedUpMessage: String { ls("image.entry.failure.trialUsedUp.message", comment: "Free plan used up its trial photos: Pro has no limit") }
            static var failureBusyTitle: String { ls("image.entry.failure.busy.title", comment: "Gateway burst limit (429): wait a minute") }
            static var failureBusyMessage: String { ls("image.entry.failure.busy.message", comment: "Gateway burst limit (429): wait a minute") }
            static var failureDailyLimitTitle: String { ls("image.entry.failure.dailyLimit.title", comment: "Daily photo quota reached (429)") }
            static var failureDailyLimitMessage: String { ls("image.entry.failure.dailyLimit.message", comment: "Daily photo quota reached (429)") }

            // Un PDF página a página (ticket pdf-statement-reads-only-the-first-page, 2026-10-08).
            static func readingPageProgress(_ current: Int, _ total: Int) -> String {
                String(format: ls("image.entry.readingPageProgress", comment: ""), current, total)
            }
            static var passwordTitle: String { ls("image.entry.password.title", comment: "") }
            static var passwordMessage: String { ls("image.entry.password.message", comment: "") }
            static var passwordField: String { ls("image.entry.password.field", comment: "") }
            static var passwordOpen: String { ls("image.entry.password.open", comment: "") }
            static var passwordWrong: String { ls("image.entry.password.wrong", comment: "") }
            /// Páginas de PDF que no entraron en la tanda; `limit` es el tope de páginas por vez.
            static func pagesLeftOut(_ count: Int, limit: Int) -> String {
                count == 1
                    ? String(format: ls("image.entry.pagesLeftOutOne", comment: ""), limit)
                    : String(format: ls("image.entry.pagesLeftOutMany", comment: ""), count, limit)
            }
            /// Fotos compartidas de una vez que no entraron en la tanda; `limit` es el tope de fotos por vez.
            static func sharedPhotosLeftOut(_ count: Int, limit: Int) -> String {
                count == 1
                    ? String(format: ls("image.entry.sharedLeftOutOne", comment: ""), limit)
                    : String(format: ls("image.entry.sharedLeftOutMany", comment: ""), count, limit)
            }
            /// El cupo de prueba se acabó a mitad de la tanda: `count` fotos o páginas sin leer.
            static func trialLeftOut(_ count: Int) -> String {
                count == 1
                    ? ls("image.entry.trialLeftOutOne", comment: "")
                    : String(format: ls("image.entry.trialLeftOutMany", comment: ""), count)
            }
            static func dailyLimitLeftOut(_ count: Int) -> String {
                count == 1
                    ? ls("image.entry.dailyLimitLeftOutOne", comment: "")
                    : String(format: ls("image.entry.dailyLimitLeftOutMany", comment: ""), count)
            }
        }
    }

    // MARK: - Face ID protection guide

    enum FaceIDGuide {
        static var title: String { ls("faceIDGuide.title", comment: "") }
        static var subtitle: String { ls("faceIDGuide.subtitle", comment: "") }
        static var step1Title: String { ls("faceIDGuide.step1Title", comment: "") }
        static var step1Detail: String { ls("faceIDGuide.step1Detail", comment: "") }
        static var step2Title: String { ls("faceIDGuide.step2Title", comment: "") }
        static var step2Detail: String { ls("faceIDGuide.step2Detail", comment: "") }
        static var step3Title: String { ls("faceIDGuide.step3Title", comment: "") }
        static var step3Detail: String { ls("faceIDGuide.step3Detail", comment: "") }
        static var guarantee: String { ls("faceIDGuide.guarantee", comment: "") }
        /// El nombre que iOS da a la opción del menú del icono. Se pinta en «Lo que vas a ver».
        static var previewAction: String { ls("faceIDGuide.previewAction", comment: "") }
    }

    // MARK: - Step Guide (flujo por pasos, referencia del 2026-09-15)
    enum StepGuide {
        static func progress(_ current: Int, _ total: Int) -> String {
            String(format: ls("stepGuide.progress", comment: ""), current, total)
        }
        static var markDone: String { ls("stepGuide.markDone", comment: "") }
        /// «Te faltan 2 pasos · tu avance se guarda» (plural en el `.stringsdict`; L15-10).
        static func remaining(_ count: Int) -> String {
            String(format: ls("stepGuide.remaining", comment: ""), count)
        }
        static var stuck: String { ls("stepGuide.stuck", comment: "") }
        static var whatYouWillSee: String { ls("stepGuide.whatYouWillSee", comment: "") }
        static var phaseDone: String { ls("stepGuide.phaseDone", comment: "") }
        static var phaseActive: String { ls("stepGuide.phaseActive", comment: "") }
        static var phaseUpcoming: String { ls("stepGuide.phaseUpcoming", comment: "") }
    }

    // MARK: - Subscription
    enum Subscription {
        static var title: String { ls("subscription.title", comment: "") }
        static var paywallTitle: String { ls("subscription.paywallTitle", comment: "") }
        static var paywallSubtitle: String { ls("subscription.paywallSubtitle", comment: "") }
        static var subscribe: String { ls("subscription.subscribe", comment: "") }
        static var processing: String { ls("subscription.processing", comment: "") }
        static var restore: String { ls("subscription.restore", comment: "") }
        static var restoreEmptyTitle: String { ls("subscription.restoreEmptyTitle", comment: "") }
        static var restoreEmpty: String { ls("subscription.restoreEmpty", comment: "") }
        static var purchaseNotActivated: String { ls("subscription.purchaseNotActivated", comment: "") }
        static var planMonthly: String { ls("subscription.planMonthly", comment: "") }
        static var planYearly: String { ls("subscription.planYearly", comment: "") }
        static var perYear: String { ls("subscription.perYear", comment: "") }
        /// «/ mes» sin precio, para ir detrás de `displayPrice` como `perYear`. `perMonth("")` dejaba un espacio de más.
        static var perMonthUnit: String { ls("subscription.perMonthUnit", comment: "") }
        /// Título del aviso cuando «Restaurar compras» falla por algo que no es cancelar.
        static var restoreErrorTitle: String { ls("subscription.restoreErrorTitle", comment: "") }
        /// Apple devolvió una compra cuya firma no se pudo verificar.
        static var verificationFailed: String { ls("subscription.error.verificationFailed", comment: "") }
        static func perMonth(_ price: String) -> String {
            String(format: ls("subscription.perMonth", comment: ""), price)
        }
        static func saveBadge(_ percent: Int) -> String {
            String(format: ls("subscription.saveBadge", comment: ""), percent)
        }
        static var featureVoice: String { ls("subscription.feature.voice", comment: "") }
        static var featureImage: String { ls("subscription.feature.image", comment: "") }
        static var featureReports: String { ls("subscription.feature.reports", comment: "") }
        static var featureCurrencies: String { ls("subscription.feature.currencies", comment: "") }
        static var featureThemes: String { ls("subscription.feature.themes", comment: "") }
        static var featureExport: String { ls("subscription.feature.export", comment: "") }
        static var featureAIAssistant: String { ls("subscription.feature.aiAssistant", comment: "") }
        static var legalFooter: String { ls("subscription.legalFooter", comment: "") }
        static var termsOfUseLink: String { ls("subscription.termsOfUseLink", comment: "") }
        static var privacyPolicyLink: String { ls("subscription.privacyPolicyLink", comment: "") }
        static var errorTitle: String { ls("subscription.errorTitle", comment: "") }
        static var activeTitle: String { ls("subscription.activeTitle", comment: "") }
        static var activeSubtitle: String { ls("subscription.activeSubtitle", comment: "") }
        static var currentPlan: String { ls("subscription.currentPlan", comment: "") }
        static var renewsOn: String { ls("subscription.renewsOn", comment: "") }
        static var manageInAppStore: String { ls("subscription.manageInAppStore", comment: "") }
        static var startFreeTrial: String { ls("subscription.startFreeTrial", comment: "") }
        static func trialThenPrice(_ days: String, _ price: String) -> String {
            String(format: ls("subscription.trialThenPrice", comment: ""), days, price)
        }
    }

    // MARK: - Trial Offer
    enum TrialOffer {
        static var title: String { ls("subscription.trialOffer.title", comment: "") }
        static var subtitle: String { ls("subscription.trialOffer.subtitle", comment: "") }
        static var pricesUnavailable: String { ls("subscription.trialOffer.pricesUnavailable", comment: "Oferta de prueba: no cargaron los precios de la App Store") }
        static var startTrial: String { ls("subscription.trialOffer.startTrial", comment: "") }
        static var maybeLater: String { ls("subscription.trialOffer.maybeLater", comment: "") }
    }

    enum Tutorials {
        static var subtitle: String { ls("tutorials.subtitle", comment: "") }
        static var stepsCount: String { ls("tutorials.stepsCount", comment: "") }
        static var next: String { ls("tutorials.next", comment: "") }
        static var previous: String { ls("tutorials.previous", comment: "") }
        static var done: String { ls("tutorials.done", comment: "") }
        static var start: String { ls("tutorials.start", comment: "") }
        static var understood: String { ls("tutorials.understood", comment: "") }
        static var nextTutorial: String { ls("tutorials.nextTutorial", comment: "") }
        static func stepLabel(_ number: Int) -> String { String(format: ls("tutorials.stepLabel %d", comment: ""), number) }

        // Categories
        static var categoryGettingStarted: String { ls("tutorials.category.gettingStarted", comment: "") }
        static var categoryDailyUse: String { ls("tutorials.category.dailyUse", comment: "") }
        static var categoryPersonalization: String { ls("tutorials.category.personalization", comment: "") }
        static var categoryAdvanced: String { ls("tutorials.category.advanced", comment: "") }
        static var categoryPowerUser: String { ls("tutorials.category.powerUser", comment: "") }

        // 1. createAccount (3 steps)
        static var createAccountTitle: String { ls("tutorials.createAccount.title", comment: "") }
        static var createAccountIntroTitle: String { ls("tutorials.createAccount.intro.title", comment: "") }
        static var createAccountIntroDesc: String { ls("tutorials.createAccount.intro.desc", comment: "") }
        static var createAccountStep0Title: String { ls("tutorials.createAccount.step0.title", comment: "") }
        static var createAccountStep1Title: String { ls("tutorials.createAccount.step1.title", comment: "") }
        static var createAccountStep2Title: String { ls("tutorials.createAccount.step2.title", comment: "") }
        static var createAccountCompletionTitle: String { ls("tutorials.createAccount.completion.title", comment: "") }
        static var createAccountCompletionDesc: String { ls("tutorials.createAccount.completion.desc", comment: "") }

        // 2. createCategories (4 steps)
        static var createCategoriesTitle: String { ls("tutorials.createCategories.title", comment: "") }
        static var createCategoriesIntroTitle: String { ls("tutorials.createCategories.intro.title", comment: "") }
        static var createCategoriesIntroDesc: String { ls("tutorials.createCategories.intro.desc", comment: "") }
        static var createCategoriesStep0Title: String { ls("tutorials.createCategories.step0.title", comment: "") }
        static var createCategoriesStep1Title: String { ls("tutorials.createCategories.step1.title", comment: "") }
        static var createCategoriesStep2Title: String { ls("tutorials.createCategories.step2.title", comment: "") }
        static var createCategoriesStep3Title: String { ls("tutorials.createCategories.step3.title", comment: "") }
        static var createCategoriesCompletionTitle: String { ls("tutorials.createCategories.completion.title", comment: "") }
        static var createCategoriesCompletionDesc: String { ls("tutorials.createCategories.completion.desc", comment: "") }

        // 3. createTags (2 steps)
        static var createTagsTitle: String { ls("tutorials.createTags.title", comment: "") }
        static var createTagsIntroTitle: String { ls("tutorials.createTags.intro.title", comment: "") }
        static var createTagsIntroDesc: String { ls("tutorials.createTags.intro.desc", comment: "") }
        static var createTagsStep0Title: String { ls("tutorials.createTags.step0.title", comment: "") }
        static var createTagsStep1Title: String { ls("tutorials.createTags.step1.title", comment: "") }
        static var createTagsCompletionTitle: String { ls("tutorials.createTags.completion.title", comment: "") }
        static var createTagsCompletionDesc: String { ls("tutorials.createTags.completion.desc", comment: "") }

        // 4. createRecord (4 steps)
        static var createRecordTitle: String { ls("tutorials.createRecord.title", comment: "") }
        static var createRecordIntroTitle: String { ls("tutorials.createRecord.intro.title", comment: "") }
        static var createRecordIntroDesc: String { ls("tutorials.createRecord.intro.desc", comment: "") }
        static var createRecordStep0Title: String { ls("tutorials.createRecord.step0.title", comment: "") }
        static var createRecordStep1Title: String { ls("tutorials.createRecord.step1.title", comment: "") }
        static var createRecordStep2Title: String { ls("tutorials.createRecord.step2.title", comment: "") }
        static var createRecordStep3Title: String { ls("tutorials.createRecord.step3.title", comment: "") }
        static var createRecordCompletionTitle: String { ls("tutorials.createRecord.completion.title", comment: "") }
        static var createRecordCompletionDesc: String { ls("tutorials.createRecord.completion.desc", comment: "") }

        // 5. importData (2 steps)
        static var importDataTitle: String { ls("tutorials.importData.title", comment: "") }
        static var importDataIntroTitle: String { ls("tutorials.importData.intro.title", comment: "") }
        static var importDataIntroDesc: String { ls("tutorials.importData.intro.desc", comment: "") }
        static var importDataStep0Title: String { ls("tutorials.importData.step0.title", comment: "") }
        static var importDataStep1Title: String { ls("tutorials.importData.step1.title", comment: "") }
        static var importDataCompletionTitle: String { ls("tutorials.importData.completion.title", comment: "") }
        static var importDataCompletionDesc: String { ls("tutorials.importData.completion.desc", comment: "") }

        // 6. createBudgets (4 steps)
        static var createBudgetsTitle: String { ls("tutorials.createBudgets.title", comment: "") }
        static var createBudgetsIntroTitle: String { ls("tutorials.createBudgets.intro.title", comment: "") }
        static var createBudgetsIntroDesc: String { ls("tutorials.createBudgets.intro.desc", comment: "") }
        static var createBudgetsStep0Title: String { ls("tutorials.createBudgets.step0.title", comment: "") }
        static var createBudgetsStep1Title: String { ls("tutorials.createBudgets.step1.title", comment: "") }
        static var createBudgetsStep2Title: String { ls("tutorials.createBudgets.step2.title", comment: "") }
        static var createBudgetsStep3Title: String { ls("tutorials.createBudgets.step3.title", comment: "") }
        static var createBudgetsCompletionTitle: String { ls("tutorials.createBudgets.completion.title", comment: "") }
        static var createBudgetsCompletionDesc: String { ls("tutorials.createBudgets.completion.desc", comment: "") }

        // 7. createScheduledPayments (5 steps)
        static var createScheduledPaymentsTitle: String { ls("tutorials.createScheduledPayments.title", comment: "") }
        static var createScheduledPaymentsIntroTitle: String { ls("tutorials.createScheduledPayments.intro.title", comment: "") }
        static var createScheduledPaymentsIntroDesc: String { ls("tutorials.createScheduledPayments.intro.desc", comment: "") }
        static var createScheduledPaymentsStep0Title: String { ls("tutorials.createScheduledPayments.step0.title", comment: "") }
        static var createScheduledPaymentsStep1Title: String { ls("tutorials.createScheduledPayments.step1.title", comment: "") }
        static var createScheduledPaymentsStep2Title: String { ls("tutorials.createScheduledPayments.step2.title", comment: "") }
        static var createScheduledPaymentsStep3Title: String { ls("tutorials.createScheduledPayments.step3.title", comment: "") }
        static var createScheduledPaymentsStep4Title: String { ls("tutorials.createScheduledPayments.step4.title", comment: "") }
        static var createScheduledPaymentsCompletionTitle: String { ls("tutorials.createScheduledPayments.completion.title", comment: "") }
        static var createScheduledPaymentsCompletionDesc: String { ls("tutorials.createScheduledPayments.completion.desc", comment: "") }

        // 8. createFavorites (2 steps)
        static var createFavoritesTitle: String { ls("tutorials.createFavorites.title", comment: "") }
        static var createFavoritesIntroTitle: String { ls("tutorials.createFavorites.intro.title", comment: "") }
        static var createFavoritesIntroDesc: String { ls("tutorials.createFavorites.intro.desc", comment: "") }
        static var createFavoritesStep0Title: String { ls("tutorials.createFavorites.step0.title", comment: "") }
        static var createFavoritesStep1Title: String { ls("tutorials.createFavorites.step1.title", comment: "") }
        static var createFavoritesCompletionTitle: String { ls("tutorials.createFavorites.completion.title", comment: "") }
        static var createFavoritesCompletionDesc: String { ls("tutorials.createFavorites.completion.desc", comment: "") }

        // 9. editPanel (3 steps)
        static var editPanelTitle: String { ls("tutorials.editPanel.title", comment: "") }
        static var editPanelIntroTitle: String { ls("tutorials.editPanel.intro.title", comment: "") }
        static var editPanelIntroDesc: String { ls("tutorials.editPanel.intro.desc", comment: "") }
        static var editPanelStep0Title: String { ls("tutorials.editPanel.step0.title", comment: "") }
        static var editPanelStep1Title: String { ls("tutorials.editPanel.step1.title", comment: "") }
        static var editPanelStep2Title: String { ls("tutorials.editPanel.step2.title", comment: "") }
        static var editPanelCompletionTitle: String { ls("tutorials.editPanel.completion.title", comment: "") }
        static var editPanelCompletionDesc: String { ls("tutorials.editPanel.completion.desc", comment: "") }

        // 10. panelFiltering (5 steps)
        static var panelFilteringTitle: String { ls("tutorials.panelFiltering.title", comment: "") }
        static var panelFilteringIntroTitle: String { ls("tutorials.panelFiltering.intro.title", comment: "") }
        static var panelFilteringIntroDesc: String { ls("tutorials.panelFiltering.intro.desc", comment: "") }
        static var panelFilteringStep0Title: String { ls("tutorials.panelFiltering.step0.title", comment: "") }
        static var panelFilteringStep1Title: String { ls("tutorials.panelFiltering.step1.title", comment: "") }
        static var panelFilteringStep2Title: String { ls("tutorials.panelFiltering.step2.title", comment: "") }
        static var panelFilteringStep3Title: String { ls("tutorials.panelFiltering.step3.title", comment: "") }
        static var panelFilteringStep4Title: String { ls("tutorials.panelFiltering.step4.title", comment: "") }
        static var panelFilteringCompletionTitle: String { ls("tutorials.panelFiltering.completion.title", comment: "") }
        static var panelFilteringCompletionDesc: String { ls("tutorials.panelFiltering.completion.desc", comment: "") }

        // 11. inboxApproval (4 steps)
        static var inboxApprovalTitle: String { ls("tutorials.inboxApproval.title", comment: "") }
        static var inboxApprovalIntroTitle: String { ls("tutorials.inboxApproval.intro.title", comment: "") }
        static var inboxApprovalIntroDesc: String { ls("tutorials.inboxApproval.intro.desc", comment: "") }
        static var inboxApprovalStep0Title: String { ls("tutorials.inboxApproval.step0.title", comment: "") }
        static var inboxApprovalStep1Title: String { ls("tutorials.inboxApproval.step1.title", comment: "") }
        static var inboxApprovalStep2Title: String { ls("tutorials.inboxApproval.step2.title", comment: "") }
        static var inboxApprovalStep3Title: String { ls("tutorials.inboxApproval.step3.title", comment: "") }
        static var inboxApprovalCompletionTitle: String { ls("tutorials.inboxApproval.completion.title", comment: "") }
        static var inboxApprovalCompletionDesc: String { ls("tutorials.inboxApproval.completion.desc", comment: "") }

        // 12. applePay (4 steps)
        static var applePayTitle: String { ls("tutorials.applePay.title", comment: "") }
        static var applePayIntroTitle: String { ls("tutorials.applePay.intro.title", comment: "") }
        static var applePayIntroDesc: String { ls("tutorials.applePay.intro.desc", comment: "") }
        static var applePayStep0Title: String { ls("tutorials.applePay.step0.title", comment: "") }
        static var applePayStep1Title: String { ls("tutorials.applePay.step1.title", comment: "") }
        static var applePayStep2Title: String { ls("tutorials.applePay.step2.title", comment: "") }
        static var applePayStep3Title: String { ls("tutorials.applePay.step3.title", comment: "") }
        static var applePayOpenShortcuts: String { ls("tutorials.applePay.openShortcuts", comment: "") }
        static var applePayGuarantee: String { ls("tutorials.applePay.guarantee", comment: "") }
        static func applePayPendingDrafts(_ count: Int) -> String {
            String(format: ls("tutorials.applePay.pendingDrafts", comment: ""), count)
        }
        static var applePayNoPaymentYet: String { ls("tutorials.applePay.status.none", comment: "") }
        static func applePayLastPayment(_ day: String) -> String {
            String(format: ls("tutorials.applePay.status.lastPayment", comment: ""), day)
        }
        // Step Descriptions
        static var createAccountStep0Desc: String { ls("tutorials.createAccount.step0.desc", comment: "") }
        static var createAccountStep1Desc: String { ls("tutorials.createAccount.step1.desc", comment: "") }
        static var createAccountStep2Desc: String { ls("tutorials.createAccount.step2.desc", comment: "") }
        static var createCategoriesStep0Desc: String { ls("tutorials.createCategories.step0.desc", comment: "") }
        static var createCategoriesStep1Desc: String { ls("tutorials.createCategories.step1.desc", comment: "") }
        static var createCategoriesStep2Desc: String { ls("tutorials.createCategories.step2.desc", comment: "") }
        static var createCategoriesStep3Desc: String { ls("tutorials.createCategories.step3.desc", comment: "") }
        static var createTagsStep0Desc: String { ls("tutorials.createTags.step0.desc", comment: "") }
        static var createTagsStep1Desc: String { ls("tutorials.createTags.step1.desc", comment: "") }
        static var createRecordStep0Desc: String { ls("tutorials.createRecord.step0.desc", comment: "") }
        static var createRecordStep1Desc: String { ls("tutorials.createRecord.step1.desc", comment: "") }
        static var createRecordStep2Desc: String { ls("tutorials.createRecord.step2.desc", comment: "") }
        static var createRecordStep3Desc: String { ls("tutorials.createRecord.step3.desc", comment: "") }
        static var importDataStep0Desc: String { ls("tutorials.importData.step0.desc", comment: "") }
        static var importDataStep1Desc: String { ls("tutorials.importData.step1.desc", comment: "") }
        static var createBudgetsStep0Desc: String { ls("tutorials.createBudgets.step0.desc", comment: "") }
        static var createBudgetsStep1Desc: String { ls("tutorials.createBudgets.step1.desc", comment: "") }
        static var createBudgetsStep2Desc: String { ls("tutorials.createBudgets.step2.desc", comment: "") }
        static var createBudgetsStep3Desc: String { ls("tutorials.createBudgets.step3.desc", comment: "") }
        static var createScheduledPaymentsStep0Desc: String { ls("tutorials.createScheduledPayments.step0.desc", comment: "") }
        static var createScheduledPaymentsStep1Desc: String { ls("tutorials.createScheduledPayments.step1.desc", comment: "") }
        static var createScheduledPaymentsStep2Desc: String { ls("tutorials.createScheduledPayments.step2.desc", comment: "") }
        static var createScheduledPaymentsStep3Desc: String { ls("tutorials.createScheduledPayments.step3.desc", comment: "") }
        static var createScheduledPaymentsStep4Desc: String { ls("tutorials.createScheduledPayments.step4.desc", comment: "") }
        static var createFavoritesStep0Desc: String { ls("tutorials.createFavorites.step0.desc", comment: "") }
        static var createFavoritesStep1Desc: String { ls("tutorials.createFavorites.step1.desc", comment: "") }
        static var editPanelStep0Desc: String { ls("tutorials.editPanel.step0.desc", comment: "") }
        static var editPanelStep1Desc: String { ls("tutorials.editPanel.step1.desc", comment: "") }
        static var editPanelStep2Desc: String { ls("tutorials.editPanel.step2.desc", comment: "") }
        static var panelFilteringStep0Desc: String { ls("tutorials.panelFiltering.step0.desc", comment: "") }
        static var panelFilteringStep1Desc: String { ls("tutorials.panelFiltering.step1.desc", comment: "") }
        static var panelFilteringStep2Desc: String { ls("tutorials.panelFiltering.step2.desc", comment: "") }
        static var panelFilteringStep3Desc: String { ls("tutorials.panelFiltering.step3.desc", comment: "") }
        static var panelFilteringStep4Desc: String { ls("tutorials.panelFiltering.step4.desc", comment: "") }
        static var inboxApprovalStep0Desc: String { ls("tutorials.inboxApproval.step0.desc", comment: "") }
        static var inboxApprovalStep1Desc: String { ls("tutorials.inboxApproval.step1.desc", comment: "") }
        static var inboxApprovalStep2Desc: String { ls("tutorials.inboxApproval.step2.desc", comment: "") }
        static var inboxApprovalStep3Desc: String { ls("tutorials.inboxApproval.step3.desc", comment: "") }
        static var applePayStep0Desc: String { ls("tutorials.applePay.step0.desc", comment: "") }
        static var applePayStep1Desc: String { ls("tutorials.applePay.step1.desc", comment: "") }
        static var applePayStep2Desc: String { ls("tutorials.applePay.step2.desc", comment: "") }
        static var applePayStep3Desc: String { ls("tutorials.applePay.step3.desc", comment: "") }
        static var applePayCompletionTitle: String { ls("tutorials.applePay.completion.title", comment: "") }
        static var applePayCompletionDesc: String { ls("tutorials.applePay.completion.desc", comment: "") }
    }

    enum FAQ {
        static var subtitle: String { ls("faq.subtitle", comment: "") }
        static var sectionGeneral: String { ls("faq.section.general", comment: "") }
        static var sectionData: String { ls("faq.section.data", comment: "") }
        static var sectionPro: String { ls("faq.section.pro", comment: "") }
        static var whatIsYalaQ: String { ls("faq.whatIsYala.q", comment: "") }
        static var whatIsYalaA: String { ls("faq.whatIsYala.a", comment: "") }
        static var howToRecordQ: String { ls("faq.howToRecord.q", comment: "") }
        static var howToRecordA: String { ls("faq.howToRecord.a", comment: "") }
        static var multiCurrencyQ: String { ls("faq.multiCurrency.q", comment: "") }
        static var multiCurrencyA: String { ls("faq.multiCurrency.a", comment: "") }
        static var changeCategoryQ: String { ls("faq.changeCategory.q", comment: "") }
        static var changeCategoryA: String { ls("faq.changeCategory.a", comment: "") }
        static var importDataQ: String { ls("faq.importData.q", comment: "") }
        static var importDataA: String { ls("faq.importData.a", comment: "") }
        static var exportDataQ: String { ls("faq.exportData.q", comment: "") }
        static var exportDataA: String { ls("faq.exportData.a", comment: "") }
        static var deleteDataQ: String { ls("faq.deleteData.q", comment: "") }
        static var deleteDataA: String { ls("faq.deleteData.a", comment: "") }
        static var whatIsProQ: String { ls("faq.whatIsPro.q", comment: "") }
        static var whatIsProA: String { ls("faq.whatIsPro.a", comment: "") }
        static var cancelSubQ: String { ls("faq.cancelSub.q", comment: "") }
        static var cancelSubA: String { ls("faq.cancelSub.a", comment: "") }
    }

    // MARK: - Notifications

    enum Notifications {
        static var title: String { ls("notifications.title", comment: "") }
        static var addNew: String { ls("notifications.addNew", comment: "") }
        static var edit: String { ls("notifications.edit", comment: "") }
        static var delete: String { ls("notifications.delete", comment: "") }
        static var deleteConfirm: String { ls("notifications.deleteConfirm", comment: "") }
        static var permissionRequired: String { ls("notifications.permissionRequired", comment: "") }
        static var permissionMessage: String { ls("notifications.permissionMessage", comment: "") }
        static var openSettings: String { ls("notifications.openSettings", comment: "") }

        // Form fields
        static var name: String { ls("notifications.name", comment: "") }
        static var namePlaceholder: String { ls("notifications.namePlaceholder", comment: "") }
        static var text: String { ls("notifications.text", comment: "") }
        static var textPlaceholder: String { ls("notifications.textPlaceholder", comment: "") }
        static var time: String { ls("notifications.time", comment: "") }
        static var active: String { ls("notifications.active", comment: "") }

        // Report data types
        static var dataBalance: String { ls("notifications.data.balance", comment: "") }
        static var dataExpenses: String { ls("notifications.data.expenses", comment: "") }
        static var dataIncome: String { ls("notifications.data.income", comment: "") }
        static var dataTopCategory: String { ls("notifications.data.topCategory", comment: "") }
        static var selectData: String { ls("notifications.selectData", comment: "") }

        // Day preferences
        static var daySunday: String { ls("notifications.day.sunday", comment: "") }
        static var dayMonday: String { ls("notifications.day.monday", comment: "") }
        static var dayLastOfMonth: String { ls("notifications.day.lastOfMonth", comment: "") }
        static var dayFirstOfMonth: String { ls("notifications.day.firstOfMonth", comment: "") }
        static var selectDay: String { ls("notifications.selectDay", comment: "") }
        static var allDays: String { ls("notifications.allDays", comment: "") }
        static var selectWeekdays: String { ls("notifications.selectWeekdays", comment: "") }

        // Default notification names (Brand Voice friendly)
        static var endOfDayName: String { ls("notifications.endOfDay.name", comment: "") }
        static var endOfDayText: String { ls("notifications.endOfDay.text", comment: "") }
        static var lunchTimeName: String { ls("notifications.lunchTime.name", comment: "") }
        static var lunchTimeText: String { ls("notifications.lunchTime.text", comment: "") }

        // Reports
        static var dailyReportName: String { ls("notifications.dailyReport.name", comment: "") }
        static var weeklyReportName: String { ls("notifications.weeklyReport.name", comment: "") }
        static var monthlyReportName: String { ls("notifications.monthlyReport.name", comment: "") }

        // Report hints (shown in list)
        static func dailyReportHint(_ time: String, _ data: String) -> String {
            String(format: ls("notifications.dailyReport.hint", comment: ""), time, data)
        }
        static func weeklyReportHint(_ data: String, _ day: String) -> String {
            String(format: ls("notifications.weeklyReport.hint", comment: ""), data, day)
        }
        static func monthlyReportHint(_ data: String, _ day: String) -> String {
            String(format: ls("notifications.monthlyReport.hint", comment: ""), data, day)
        }

        // System notifications
        static var scheduledPaymentsName: String { ls("notifications.scheduledPayments.name", comment: "") }
        static var scheduledPaymentsHint: String { ls("notifications.scheduledPayments.hint", comment: "") }
        /// "Tienes %d pagos planificados para hoy 📅" — plural en .stringsdict (body de la
        /// summary diaria agendada del canal híbrido D1).
        /// `locale:` explícito: con override in-app, la .lproj se carga por path y Foundation
        /// pierde la procedencia — sin locale, la CATEGORÍA plural se elegiría con el idioma
        /// del SISTEMA (verificado empíricamente en el review adversarial 2026-07-22).
        static func scheduledPaymentsSummaryBody(_ count: Int) -> String {
            String(
                format: ls("notifications.scheduledPayments.summaryBody", comment: ""),
                locale: LanguageManager.resolved.locale,
                count
            )
        }

        // Groups
        static var groupsName: String { ls("notifications.groups.name", comment: "") }
        static var groupsHint: String { ls("notifications.groups.hint", comment: "") }

        enum Group {
            static func newExpense(_ member: String, _ desc: String, _ myShare: String) -> String {
                String(format: ls("notifications.groups.newExpense", comment: ""), member, desc, myShare)
            }
            static func newExpenseNoDesc(_ member: String, _ myShare: String) -> String {
                String(format: ls("notifications.groups.newExpenseNoDesc", comment: ""), member, myShare)
            }
            static func modifiedExpense(_ member: String, _ desc: String, _ myShare: String) -> String {
                String(format: ls("notifications.groups.modifiedExpense", comment: ""), member, desc, myShare)
            }
            static func modifiedExpenseNoDesc(_ member: String, _ myShare: String) -> String {
                String(format: ls("notifications.groups.modifiedExpenseNoDesc", comment: ""), member, myShare)
            }
            static func settlement(_ member: String, _ amount: String) -> String {
                String(format: ls("notifications.groups.settlement", comment: ""), member, amount)
            }
            static func newMember(_ member: String) -> String {
                String(format: ls("notifications.groups.newMember", comment: ""), member)
            }
            static func multipleChanges(_ count: Int) -> String {
                String(format: ls("notifications.groups.multipleChanges", comment: ""), count)
            }
            /// Nudge amable al DEUDOR de una deuda parada. `amount` ya viene formateado por
            /// `YalaFormatterStatic.currency`; `creditor` es el `resolvedDisplayName` del acreedor.
            /// Los argumentos son POSICIONALES (`%1$@`/`%2$@`) porque varios idiomas invierten el
            /// orden — en inglés se nombra antes a la persona que al importe.
            static func settlementReminder(_ amount: String, _ creditor: String) -> String {
                String(format: ls("notifications.groups.settlementReminder", comment: ""), amount, creditor)
            }
            /// El mismo nudge cuando se le debe a VARIAS personas del grupo: una sola notificación,
            /// sin nombrar a nadie (ver `GroupSettlementReminderService`, «una por grupo»).
            static var settlementReminderMultiple: String { ls("notifications.groups.settlementReminderMultiple", comment: "") }
            static var fallbackGroup: String { ls("notifications.groups.fallbackGroup", comment: "") }
            static var fallbackMember: String { ls("notifications.groups.fallbackMember", comment: "") }
        }


        // Empty state
        static var emptyTitle: String { ls("notifications.empty.title", comment: "") }
        static var emptyMessage: String { ls("notifications.empty.message", comment: "") }

        // Test notification
        static var testNotification: String { ls("notifications.testNotification", comment: "") }

        static var testScheduledPayment: String { ls("notifications.testReport.scheduledPayment", comment: "") }

        // Section headers
        static var sectionReminders: String { ls("notifications.section.reminders", comment: "") }
        static var sectionReports: String { ls("notifications.section.reports", comment: "") }
        static var sectionSystem: String { ls("notifications.section.system", comment: "") }
        static var sectionCustom: String { ls("notifications.section.custom", comment: "") }

        // Budget alerts
        static var budgetAlertsTitle: String { ls("notifications.budgetAlerts.title", comment: "") }
        static var budgetAlertsHint: String { ls("notifications.budgetAlerts.hint", comment: "") }

        // Recordatorios de liquidación de grupo
        static var settlementRemindersTitle: String { ls("notifications.settlementReminders.title", comment: "") }
        static var settlementRemindersHint: String { ls("notifications.settlementReminders.hint", comment: "") }
        /// Se muestra en lugar del hint cuando el maestro de avisos de Grupos está apagado y el
        /// toggle no puede entregar nada.
        static var settlementRemindersGroupsOff: String { ls("notifications.settlementReminders.hintGroupsOff", comment: "") }

        // MARK: - Scheduled Payment Notifications (personalized)

        enum ScheduledPayment {
            /// "Hoy vence: %@ por %@" (name, amount)
            static func dueToday(_ name: String, _ amount: String) -> String {
                String(format: ls("notifications.scheduledPayment.dueToday", comment: ""), name, amount)
            }

            /// "Mañana toca pagar %@ por %@" (name, amount): el aviso con un día de antelación. Con `dueSoon` salía
            /// «En 1 días toca pagar…».
            static func dueTomorrow(_ name: String, _ amount: String) -> String {
                String(format: ls("notifications.scheduledPayment.dueTomorrow", comment: ""), name, amount)
            }

            /// "Mañana llega %@ de %@" (amount, name)
            static func dueTomorrowIncome(_ amount: String, _ name: String) -> String {
                String(format: ls("notifications.scheduledPayment.dueTomorrow.income", comment: ""), amount, name)
            }

            /// "En %d día(s) vence: %@ por %@" (days, name, amount)
            static func dueSoon(_ days: Int, _ name: String, _ amount: String) -> String {
                String(format: ls("notifications.scheduledPayment.dueSoon", comment: ""), days, name, amount)
            }

            /// "Pago vencido: %@ por %@" (name, amount)
            static func overdue(_ name: String, _ amount: String) -> String {
                String(format: ls("notifications.scheduledPayment.overdue", comment: ""), name, amount)
            }

            /// "Hoy recibes: %@ de %@" (amount, name)
            static func dueTodayIncome(_ amount: String, _ name: String) -> String {
                String(format: ls("notifications.scheduledPayment.dueToday.income", comment: ""), amount, name)
            }

            /// "En %d día(s) recibes: %@ de %@" (days, amount, name)
            static func dueSoonIncome(_ days: Int, _ amount: String, _ name: String) -> String {
                String(format: ls("notifications.scheduledPayment.dueSoon.income", comment: ""), days, amount, name)
            }

            /// "Ingreso pendiente: %@ de %@" (amount, name)
            static func overdueIncome(_ amount: String, _ name: String) -> String {
                String(format: ls("notifications.scheduledPayment.overdue.income", comment: ""), amount, name)
            }
        }

        // MARK: - Report Notifications (with real data)

        /// Dynamic report text: "notifications.report.{dataType}.{period}" with one format argument
        static func reportData(_ dataType: ReportDataType, period: String, value: String) -> String {
            String(format: ls("notifications.report.\(dataType.rawValue).\(period)", comment: ""), value)
        }

        // Empty state messages
        static var emptyExpensesDaily: String { ls("notifications.report.empty.expenses.daily", comment: "") }
        static var emptyExpensesWeekly: String { ls("notifications.report.empty.expenses.weekly", comment: "") }
        static var emptyExpensesMonthly: String { ls("notifications.report.empty.expenses.monthly", comment: "") }
        static var emptyIncome: String { ls("notifications.report.empty.income", comment: "") }
        static var emptyTopCategory: String { ls("notifications.report.empty.topCategory", comment: "") }
    }

    // MARK: - Notification Primer

    enum NotificationPrimer {
        static var title: String { ls("notificationPrimer.title", comment: "") }
        static var benefit1: String { ls("notificationPrimer.benefit1", comment: "") }
        static var benefit2: String { ls("notificationPrimer.benefit2", comment: "") }
        static var benefit3: String { ls("notificationPrimer.benefit3", comment: "") }
        static var accept: String { ls("notificationPrimer.accept", comment: "") }
        static var reject: String { ls("notificationPrimer.reject", comment: "") }
        static var hint: String { ls("notificationPrimer.hint", comment: "") }
        // En contexto (UX 2.2 · L5-14)
        static var scheduledTitle: String { ls("notificationPrimer.scheduled.title", comment: "Primer after the first planned payment") }
        static var scheduledBenefit: String { ls("notificationPrimer.scheduled.benefit", comment: "Primer after the first planned payment") }
        static var budgetTitle: String { ls("notificationPrimer.budget.title", comment: "Primer when a budget alert is turned on") }
        static var budgetBenefit: String { ls("notificationPrimer.budget.benefit", comment: "Primer when a budget alert is turned on") }
    }

    // MARK: - What's New

    enum WhatsNew {
        static var title: String { ls("whatsNew.title", comment: "") }
        static func subtitle(_ version: String) -> String {
            String(format: ls("whatsNew.subtitle", comment: ""), version)
        }
        static var continueButton: String { ls("whatsNew.continue", comment: "") }

        // v1.1 features
        static var v11ResumenTitle: String { ls("whatsNew.v11.resumen.title", comment: "") }
        static var v11ResumenDescription: String { ls("whatsNew.v11.resumen.description", comment: "") }
        static var v11BudgetDetailTitle: String { ls("whatsNew.v11.budgetDetail.title", comment: "") }
        static var v11BudgetDetailDescription: String { ls("whatsNew.v11.budgetDetail.description", comment: "") }
        static var v11ExcludeTitle: String { ls("whatsNew.v11.exclude.title", comment: "") }
        static var v11ExcludeDescription: String { ls("whatsNew.v11.exclude.description", comment: "") }

        // v1.2 features
        static var v12CashFlowTitle: String { ls("whatsNew.v12.cashFlow.title", comment: "") }
        static var v12CashFlowDescription: String { ls("whatsNew.v12.cashFlow.description", comment: "") }
        static var v12ComparativeTitle: String { ls("whatsNew.v12.comparative.title", comment: "") }
        static var v12ComparativeDescription: String { ls("whatsNew.v12.comparative.description", comment: "") }
        static var v12ThemesTitle: String { ls("whatsNew.v12.themes.title", comment: "") }
        static var v12ThemesDescription: String { ls("whatsNew.v12.themes.description", comment: "") }
        static var v12ScheduledTitle: String { ls("whatsNew.v12.scheduled.title", comment: "") }
        static var v12ScheduledDescription: String { ls("whatsNew.v12.scheduled.description", comment: "") }
        static var v12MoreForYouTitle: String { ls("whatsNew.v12.moreForYou.title", comment: "") }
        static var v12MoreForYouDescription: String { ls("whatsNew.v12.moreForYou.description", comment: "") }

        // v2.0 features
        static var v20GroupsTitle: String { ls("whatsNew.v20.groups.title", comment: "") }
        static var v20GroupsDescription: String { ls("whatsNew.v20.groups.description", comment: "") }
        static var v20AITitle: String { ls("whatsNew.v20.ai.title", comment: "") }
        static var v20AIDescription: String { ls("whatsNew.v20.ai.description", comment: "") }
        static var v20RedesignTitle: String { ls("whatsNew.v20.redesign.title", comment: "") }
        static var v20RedesignDescription: String { ls("whatsNew.v20.redesign.description", comment: "") }
        static var v21GroupsTitle: String { ls("whatsNew.v21.groups.title", comment: "") }
        static var v21GroupsDescription: String { ls("whatsNew.v21.groups.description", comment: "") }
        static var v21LoggingTitle: String { ls("whatsNew.v21.logging.title", comment: "") }
        static var v21LoggingDescription: String { ls("whatsNew.v21.logging.description", comment: "") }
        static var v21DataTitle: String { ls("whatsNew.v21.data.title", comment: "") }
        static var v21DataDescription: String { ls("whatsNew.v21.data.description", comment: "") }
        // 2.2 (UX 2.2 · L5-15). Texto a revisar antes de publicar: ticket `whats-new-2-2-review-before-release`.
        static var v22DualCurrencyTitle: String { ls("whatsNew.v22.dualCurrency.title", comment: "") }
        static var v22DualCurrencyDescription: String { ls("whatsNew.v22.dualCurrency.description", comment: "") }
        static var v22SiriTitle: String { ls("whatsNew.v22.siri.title", comment: "") }
        static var v22SiriDescription: String { ls("whatsNew.v22.siri.description", comment: "") }
        static var v22FasterEntryTitle: String { ls("whatsNew.v22.fasterEntry.title", comment: "") }
        static var v22FasterEntryDescription: String { ls("whatsNew.v22.fasterEntry.description", comment: "") }
        static var v22LeftToPayTitle: String { ls("whatsNew.v22.leftToPay.title", comment: "") }
        static var v22LeftToPayDescription: String { ls("whatsNew.v22.leftToPay.description", comment: "") }
    }

    // MARK: - App Update

    enum AppUpdate {
        static var title: String { ls("appUpdate.title", comment: "") }
        static func message(_ version: String) -> String {
            String(format: ls("appUpdate.message", comment: ""), version)
        }
        static var updateButton: String { ls("appUpdate.updateButton", comment: "") }
        static var dismissButton: String { ls("appUpdate.dismissButton", comment: "") }

        /// Pantalla BLOQUEANTE de forzado (min-version). DARK hasta encender el fetch de /config.
        enum Force {
            static var title: String { ls("appUpdate.force.title", comment: "") }
            static var message: String { ls("appUpdate.force.message", comment: "") }
            static var updateButton: String { ls("appUpdate.force.updateButton", comment: "") }
        }
    }

    // MARK: - Weekday

    enum Weekday {
        static var shortSunday: String { ls("weekday.short.sunday", comment: "") }
        static var shortMonday: String { ls("weekday.short.monday", comment: "") }
        static var shortTuesday: String { ls("weekday.short.tuesday", comment: "") }
        static var shortWednesday: String { ls("weekday.short.wednesday", comment: "") }
        static var shortThursday: String { ls("weekday.short.thursday", comment: "") }
        static var shortFriday: String { ls("weekday.short.friday", comment: "") }
        static var shortSaturday: String { ls("weekday.short.saturday", comment: "") }
    }

    // MARK: - iCloud Sync

    enum iCloud {
        static var title: String { ls("icloud.title", comment: "") }
        static var description: String { ls("icloud.description", comment: "") }
        static var privacyNote: String { ls("icloud.privacyNote", comment: "") }
        static var statusSynced: String { ls("icloud.statusSynced", comment: "") }
        static var statusSyncing: String { ls("icloud.statusSyncing", comment: "") }
        static var statusNoAccount: String { ls("icloud.statusNoAccount", comment: "") }
        static var statusError: String { ls("icloud.statusError", comment: "") }
        static func lastSync(_ time: String) -> String {
            String(format: ls("icloud.lastSync", comment: ""), time)
        }
        static var noAccountWarning: String { ls("icloud.noAccountWarning", comment: "") }
        static var syncingData: String { ls("icloud.syncingData", comment: "") }
        static var syncingDescription: String { ls("icloud.syncingDescription", comment: "") }
        static var syncingSkip: String { ls("icloud.syncing.skip", comment: "") }
        static var dataFoundTitle: String { ls("icloud.dataFoundTitle", comment: "") }
        static var dataFoundMessage: String { ls("icloud.dataFoundMessage", comment: "") }
        static var dataFoundAction: String { ls("icloud.dataFoundAction", comment: "") }
        static var remoteOnboardingCompleted: String { ls("icloud.remoteOnboardingCompleted", comment: "") }
        /// Aviso del dispositivo que recibe «Vaciar datos» de otro que siguió usando Yala (encargo S27i).
        static var remoteWipeKeptSetup: String { ls("icloud.remoteWipeKeptSetup", comment: "") }
        enum SyncIndicator {
            static var failed: String { ls("icloud.syncIndicator.failed", comment: "") }
            static func stalled(_ days: Int) -> String {
                String(format: ls("icloud.syncIndicator.stalled", comment: ""), days)
            }
            static var hint: String { ls("icloud.syncIndicator.hint", comment: "") }
        }
        enum Detail {
            static func upToDate(_ relative: String) -> String {
                String(format: ls("icloud.detail.upToDate", comment: ""), relative)
            }
            static var errorTitle: String { ls("icloud.detail.errorTitle", comment: "") }
            static var errorMessage: String { ls("icloud.detail.errorMessage", comment: "") }
            static func stalledTitle(_ days: Int) -> String {
                String(format: ls("icloud.detail.stalledTitle", comment: ""), days)
            }
            static var stalledMessage: String { ls("icloud.detail.stalledMessage", comment: "") }
            static func technicalCode(_ code: String) -> String {
                String(format: ls("icloud.detail.technicalCode", comment: ""), code)
            }
            enum CTA {
                static var retry: String { ls("icloud.detail.cta.retry", comment: "") }
                static var diagnose: String { ls("icloud.detail.cta.diagnose", comment: "") }
                static var viewTechnical: String { ls("icloud.detail.cta.viewTechnical", comment: "") }
            }
        }
        static var remoteWipeTitle: String { ls("icloud.remoteWipe.title", comment: "") }
        static var remoteWipeMessage: String { ls("icloud.remoteWipe.message", comment: "") }
        static var remoteWipeConfirm: String { ls("icloud.remoteWipe.confirm", comment: "") }
        static var remoteWipeCancel: String { ls("icloud.remoteWipe.cancel", comment: "") }
        /// El aviso que sale en lugar del de borrado cuando faltan los datos y iCloud no está disponible en este
        /// iPhone (iCloud Drive apagado, sin sesión de iCloud). No ofrece borrar nada.
        static var unavailableNoticeTitle: String { ls("icloud.unavailableNotice.title", comment: "") }
        static var unavailableNoticeMessage: String { ls("icloud.unavailableNotice.message", comment: "") }
        static var forceSyncButton: String { ls("icloud.forceSync.button", comment: "") }
        static var forceSyncDescription: String { ls("icloud.forceSync.description", comment: "") }
        static var forceSyncOfflineNote: String { ls("icloud.forceSync.offlineNote", comment: "") }
        static var mismatchTitle: String { ls("icloud.mismatch.title", comment: "") }
        static var mismatchMessage: String { ls("icloud.mismatch.message", comment: "") }
        static var mismatchAction: String { ls("icloud.mismatch.action", comment: "") }
        // El Apple ID del teléfono cambió y la sesión privada era del anterior (ADR 2026-09-09 §1).
        // Vocabulario de USUARIO y no el interno: se habla de «tu cuenta de iCloud» y de dónde quedan
        // los datos, nunca de «sesión privada» — ver `.claude/rules/l10n.md`.
        static var appleIDChangedTitle: String { ls("icloud.appleIDChanged.title", comment: "") }
        static var appleIDChangedMessage: String { ls("icloud.appleIDChanged.message", comment: "") }
        static var appleIDChangedConfirm: String { ls("icloud.appleIDChanged.confirm", comment: "") }
        static var appleIDChangedLater: String { ls("icloud.appleIDChanged.later", comment: "") }
        static var appleIDChangedGroupsLine: String { ls("icloud.appleIDChanged.groupsLine", comment: "") }
    }

    // MARK: - Modo Nube (I14): almacenamiento / migración / consentimiento

    enum Storage {
        static var title: String { ls("storage.title", comment: "") }
        static var waitingForLeader: String { ls("storage.waitingForLeader", comment: "") }
        /// El botón de salir de esa espera (ticket `adopt-follower-waits-for-the-leader-with-no-ceiling`, texto de Jürgen del
        /// 2026-09-23): «Cancelar la activación» bajo «otro de tus dispositivos está activando la nube» se leía como parar
        /// el OTRO teléfono, y ese no se entera.
        static var stopWaiting: String { ls("storage.waiting.stopWaiting", comment: "") }
        /// El journal de la migración no se deja leer (ticket `an-unreadable-migration-journal-reads-as-never-started`).
        static var journalUnreadableMessage: String { ls("storage.journalUnreadable.message", comment: "") }

        /// Paso 10 · la sección «Grupos»: qué cuenta usa esta sesión privada para grupos, y su desenlace.
        enum Groups {
            static var title: String { ls("storage.groups.title", comment: "") }
            static var noAccountBody: String { ls("storage.groups.noAccountBody", comment: "") }
            static var associateButton: String { ls("storage.groups.associateButton", comment: "") }
            /// "Tus grupos usan %@." — el correo, o el proveedor cuando no hay correo capturado.
            static func associatedBody(_ cuenta: String) -> String {
                String(format: ls("storage.groups.associatedBody", comment: ""), cuenta)
            }
            static var associatedUnnamedBody: String { ls("storage.groups.associatedUnnamedBody", comment: "") }
            /// "Tus grupos están en %@. Entra para verlos en este iPhone."
            static func needsSignInBody(_ cuenta: String) -> String {
                String(format: ls("storage.groups.needsSignInBody", comment: ""), cuenta)
            }
            static var needsSignInUnnamedBody: String { ls("storage.groups.needsSignInUnnamedBody", comment: "") }
            static var signInButton: String { ls("storage.groups.signInButton", comment: "") }
            /// Ocupa el sitio de «Asociar» / «Entrar» cuando el canal de Grupos está matado en remoto.
            static var channelPausedNote: String { ls("storage.groups.channelPausedNote", comment: "") }
            static var detachButton: String { ls("storage.groups.detachButton", comment: "") }
            static var sameAccountBody: String { ls("storage.groups.sameAccountBody", comment: "") }
            static var detachTitle: String { ls("storage.groups.detachTitle", comment: "") }
            static var detachBody: String { ls("storage.groups.detachBody", comment: "") }
            static var detachKeep: String { ls("storage.groups.detachKeep", comment: "") }
            static var detachRemove: String { ls("storage.groups.detachRemove", comment: "") }
            static var detachWorking: String { ls("storage.groups.detachWorking", comment: "") }
            static var detachWaiting: String { ls("storage.groups.detachWaiting", comment: "") }
            static var detachBlockedTitle: String { ls("storage.groups.detachBlockedTitle", comment: "") }
            static var detachBlockedTransient: String { ls("storage.groups.detachBlockedTransient", comment: "") }
            static var detachBlockedPermanent: String { ls("storage.groups.detachBlockedPermanent", comment: "") }
            static var detachBlockedSession: String { ls("storage.groups.detachBlockedSession", comment: "") }
            /// **Dos causas a la vez en el desasociar** (2026-10-05, opción B de Jürgen, ticket
            /// `detach-with-a-stuck-groups-drain-names-only-the-first-of-two-causes`): la captura de grupos atascada
            /// (`Groups.Errors.captureUnfinished`) y, además, lo que en un cierre abriría la salida de perderlos. El desasociar no
            /// ofrece esa salida, así que el texto nombra las dos causas y dice qué hacer para todo
            /// (`CloudSignOutFlowLogic.DetachBlockedNotice.alsoCaptureUnfinished`). Este, con la sesión caducada; texto literal
            /// de Jürgen.
            static var detachBlockedSessionAndCaptureUnfinished: String {
                ls("storage.groups.detachBlockedSessionAndCaptureUnfinished", comment: "")
            }
            /// El gemelo del teléfono sin App Attest: arranca con el hecho de `Groups.Errors.attestUnavailable`. **No termina en
            /// «vuelve a intentarlo»**: reabrir Yala cura el drain, no la verificación, y prometerlo era falso (review del
            /// 2026-10-05). El aviso del App Attest a secas tampoco promete nada.
            static var detachBlockedAttestAndCaptureUnfinished: String {
                ls("storage.groups.detachBlockedAttestAndCaptureUnfinished", comment: "")
            }
            /// El gemelo de los cambios de otra cuenta: arranca con el hecho de `Groups.Errors.groupsChangesFromAnotherAccount`.
            /// **Desde el 2026-10-05 no dice «algunos de ellos»** (ticket `stuck-groups-drain-hides-held-rows-of-another-account`):
            /// lo atascado puede ser tuyo —filas de otra cuenta en el outbox y un cambio propio que el drain no captura—, y
            /// entonces «ellos», los de la otra cuenta, era falso. Vale para los dos casos.
            static var detachBlockedOtherAccountAndCaptureUnfinished: String {
                ls("storage.groups.detachBlockedOtherAccountAndCaptureUnfinished", comment: "")
            }
            static var detachPurgeFailedTitle: String { ls("storage.groups.detachPurgeFailedTitle", comment: "") }
            static var detachPurgeFailedBody: String { ls("storage.groups.detachPurgeFailedBody", comment: "") }
            static var detachBlockedBridge: String { ls("storage.groups.detachBlockedBridge", comment: "") }
            static var detachBlockedSessionNotClosed: String { ls("storage.groups.detachBlockedSessionNotClosed", comment: "") }
            static var detachFinishButton: String { ls("storage.groups.detachFinishButton", comment: "") }
            static var detachPendingBody: String { ls("storage.groups.detachPendingBody", comment: "") }
            static var detachBusy: String { ls("storage.groups.detachBusy", comment: "") }
            /// G1 de la revisión 2.3 (decisión 55): la fila de la cuenta y su enlace; y la hoja de soltar (decisión 59).
            static var usedByGroups: String { ls("storage.groups.usedByGroups", comment: "") }
            static var changeAccount: String { ls("storage.groups.changeAccount", comment: "") }
            static var changeAccountTitle: String { ls("storage.groups.changeAccountTitle", comment: "") }
            static var changeAccountCommon: String { ls("storage.groups.changeAccountCommon", comment: "") }
            static var changeAccountKeepEffect: String { ls("storage.groups.changeAccountKeepEffect", comment: "") }
            static func changeAccountKeepEffectCount(_ count: Int, _ amounts: String) -> String {
                String(format: ls("storage.groups.changeAccountKeepEffectCount", comment: ""), count, amounts)
            }
            static var changeAccountRemoveEffect: String { ls("storage.groups.changeAccountRemoveEffect", comment: "") }
        }

        enum Status {
            static var icloudTitle: String { ls("storage.status.icloudTitle", comment: "") }
            static var icloudBody: String { ls("storage.status.icloudBody", comment: "") }
            static var cloudTitle: String { ls("storage.status.cloudTitle", comment: "") }
            static var cloudBody: String { ls("storage.status.cloudBody", comment: "") }
        }

        enum Migrate {
            static var title: String { ls("storage.migrate.title", comment: "") }
            static var body: String { ls("storage.migrate.body", comment: "") }
            static var button: String { ls("storage.migrate.button", comment: "") }
            static var previewButton: String { ls("storage.migrate.previewButton", comment: "") }
            /// Los conteos de «Ver qué migraría» no se dejaron leer: sin cifras.
            static var previewUnreadable: String { ls("storage.migrate.previewUnreadable", comment: "") }
            /// "%1$lld movimientos · %2$lld categorías · %3$lld cuentas · %4$lld presupuestos".
            static func previewResult(_ tx: Int, _ cat: Int, _ acc: Int, _ budgets: Int) -> String {
                L10n.formatWithAppLocale(ls("storage.migrate.previewResult", comment: ""), tx, cat, acc, budgets)
            }
            /// C-7: con sesión de nube viva la migración REUSA esa cuenta y no pregunta el método.
            /// `%@` = nombre visible del proveedor (`ProviderMismatchLogic.displayName`, jamás el
            /// rawValue del wire); método desconocido → `accountReuseNoteGeneric`.
            static func accountReuseNote(_ providerName: String) -> String {
                String(format: ls("storage.migrate.accountReuseNote", comment: ""), providerName)
            }
            static var accountReuseNoteGeneric: String {
                ls("storage.migrate.accountReuseNoteGeneric", comment: "")
            }
            /// La nota que sustituye a `accountReuseNote` cuando la comprobación ya rechazó la cuenta de la sesión viva
            /// (ticket `migrate-card-keeps-promising-an-account-the-check-refused`): el motivo y la salida que ya daba la
            /// hoja, sin su «No cambiamos nada», que habla del toque y no de la tarjeta.
            static func refusedNote(for reason: StorageMigrationIdentityGateLogic.Block) -> String {
                switch reason {
                case .accountHasPersonalData:         return ls("storage.migrate.refusedPersonalData", comment: "")
                case .anotherGroupsAccountAssociated: return ls("storage.migrate.refusedOtherGroups", comment: "")
                case .accountReturnedToICloud:        return ls("storage.migrate.refusedReturned", comment: "")
                case .sessionFromBeforeFreshStart:    return ls("storage.migrate.refusedFreshStart", comment: "")
                case .migrationInProgressOnAnotherDevice:
                    return ls("storage.migrate.refusedOtherDevice", comment: "")
                }
            }
        }

        enum Adopt {
            static var title: String { ls("storage.adopt.title", comment: "") }
            static var body: String { ls("storage.adopt.body", comment: "") }
            static var button: String { ls("storage.adopt.button", comment: "") }
            /// C-7: la sesión viva NO es la cuenta que migró este corpus (el faro del device nombra
            /// otra). `%@` = método visible de la sesión actual; desconocido → variante genérica.
            static func otherAccountNote(_ providerName: String) -> String {
                String(format: ls("storage.adopt.otherAccountNote", comment: ""), providerName)
            }
            static var otherAccountNoteGeneric: String {
                ls("storage.adopt.otherAccountNoteGeneric", comment: "")
            }
        }

        enum Revert {
            static var title: String { ls("storage.revert.title", comment: "") }
            static var body: String { ls("storage.revert.body", comment: "") }
            static var button: String { ls("storage.revert.button", comment: "") }
            static var ineligible: String { ls("storage.revert.ineligible", comment: "") }
            /// `ReverseEligibility.degradedNoMap`: no es pasajero, así que no dice «ahora mismo» (card i9qh del QA del 19-oct).
            static var ineligibleOtherDevice: String { ls("storage.revert.ineligibleOtherDevice", comment: "") }
            /// `ReverseEligibility.mirrorHistoryExpired`: volver vaciaría este teléfono. No es pasajero.
            static var ineligibleMirrorHistory: String { ls("storage.revert.ineligibleMirrorHistory", comment: "") }

            /// El aviso de datos previos en iCloud antes de volver (ticket
            /// `reverse-to-icloud-merges-prior-icloud-data-without-asking`).
            enum Prior {
                static var checking: String { ls("storage.revert.prior.checking", comment: "") }
                static var title: String { ls("storage.revert.prior.title", comment: "") }
                static func groupRecords(_ count: Int) -> String {
                    L10n.formatWithAppLocale(ls("storage.revert.prior.groupRecords", comment: ""), count)
                }
                static var groupsNote: String { ls("storage.revert.prior.groupsNote", comment: "") }
                static var merge: String { ls("storage.revert.prior.merge", comment: "") }
                static var discard: String { ls("storage.revert.prior.discard", comment: "") }
                static var checkFailedTitle: String { ls("storage.revert.prior.checkFailedTitle", comment: "") }
                static var checkFailedBody: String { ls("storage.revert.prior.checkFailedBody", comment: "") }
                static var stalledTitle: String { ls("storage.revert.prior.stalledTitle", comment: "") }
                static var stalledBody: String { ls("storage.revert.prior.stalledBody", comment: "") }
                static var wipeFailed: String { ls("storage.revert.prior.wipeFailed", comment: "") }
                static var wipeStopped: String { ls("storage.revert.prior.wipeStopped", comment: "") }
                static func wiping(_ deleted: Int) -> String {
                    L10n.formatWithAppLocale(ls("storage.revert.prior.wiping", comment: ""), deleted)
                }
                static var noAccountTitle: String { ls("storage.revert.prior.noAccountTitle", comment: "") }
                static var noAccountBody: String { ls("storage.revert.prior.noAccountBody", comment: "") }
            }

            /// La hoja con fases de «Volver a tu iCloud» (revisión 2.3, decisión 53, V2): qué pasa, qué hacer con lo que
            /// ya hay en tu iCloud y confirmar. Sustituye a los tres globos de antes.
            enum Sheet {
                static var title: String { ls("storage.revert.sheet.title", comment: "") }
                static var dataTitle: String { ls("storage.revert.sheet.dataTitle", comment: "") }
                static var dataDetail: String { ls("storage.revert.sheet.dataDetail", comment: "") }
                static var accountTitle: String { ls("storage.revert.sheet.accountTitle", comment: "") }
                static var accountDetail: String { ls("storage.revert.sheet.accountDetail", comment: "") }
                static var storedTitle: String { ls("storage.revert.sheet.storedTitle", comment: "") }
                static var storedDetail: String { ls("storage.revert.sheet.storedDetail", comment: "") }
                static var cloudAgainTitle: String { ls("storage.revert.sheet.cloudAgainTitle", comment: "") }
                static var cloudAgainDetail: String { ls("storage.revert.sheet.cloudAgainDetail", comment: "") }
                static var continueButton: String { ls("storage.revert.sheet.continue", comment: "") }
                static func priorBody(_ summary: String) -> String {
                    String(format: ls("storage.revert.sheet.priorBody", comment: ""), summary)
                }
                static var priorBodyNoCount: String { ls("storage.revert.sheet.priorBodyNoCount", comment: "") }
                static var mergeDetail: String { ls("storage.revert.sheet.mergeDetail", comment: "") }
                static var discardDetail: String { ls("storage.revert.sheet.discardDetail", comment: "") }
                static var confirmTitle: String { ls("storage.revert.sheet.confirmTitle", comment: "") }
                static func confirmMerge(_ summary: String) -> String {
                    String(format: ls("storage.revert.sheet.confirmMerge", comment: ""), summary)
                }
                static var confirmMergeNoCount: String { ls("storage.revert.sheet.confirmMergeNoCount", comment: "") }
                static func confirmDiscard(_ summary: String) -> String {
                    String(format: ls("storage.revert.sheet.confirmDiscard", comment: ""), summary)
                }
                static var confirmDiscardNoCount: String { ls("storage.revert.sheet.confirmDiscardNoCount", comment: "") }
                static var confirmDiscardButton: String { ls("storage.revert.sheet.confirmDiscardButton", comment: "") }
            }
        }

        enum Sync {
            static var title: String { ls("storage.sync.title", comment: "") }
            static var upToDate: String { ls("storage.sync.upToDate", comment: "") }
            /// Plural en `Localizable.stringsdict` (ticket `storage-sync-sign-in-count-has-no-plural`): con `String(format:)`
            /// salía «Inicia sesión para subir 1 cambios».
            static func needsSignIn(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("storage.sync.needsSignIn", comment: ""), count)
            }
            /// La sincronización espera a que inicies sesión y la cola no se dejó contar: sin cifra.
            static var needsSignInUncounted: String { ls("storage.sync.needsSignInUncounted", comment: "") }
            /// Quedan cambios sin subir y el motor no completó su último ciclo (sin red, en backoff o parado por el gate de
            /// dominio). Plural en el `.stringsdict`.
            static func waitingForConnection(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("storage.sync.waitingForConnection", comment: ""), count)
            }
            /// Lo mismo cuando las colas no se dejaron contar: sin cifra, pero tampoco «Todo sincronizado».
            static var waitingForConnectionUncounted: String {
                ls("storage.sync.waitingForConnectionUncounted", comment: "")
            }
            /// El motor está parado y esperar no lo arranca (card 39ww del lote N3). Plural en el `.stringsdict`.
            static func stopped(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("storage.sync.stopped", comment: ""), count)
            }
            /// Lo mismo sin cifra: la cola a cero o sin contar.
            static var stoppedUncounted: String { ls("storage.sync.stoppedUncounted", comment: "") }
            static var signInButton: String { ls("storage.sync.signInButton", comment: "") }
            /// La segunda línea del aviso del Panel (card pz4v): la primera es la misma de esta pantalla.
            static var panelNoticeBody: String { ls("panel.syncSignIn.body", comment: "") }
        }

        /// Los pasos con su cifra de «Activar la nube» y «Volver a iCloud» (opción B, ticket
        /// `cloud-progress-shows-real-steps-and-counts`).
        enum Steps {
            static var forwardTitle: String { ls("storage.steps.forwardTitle", comment: "") }
            static var reverseTitle: String { ls("storage.steps.reverseTitle", comment: "") }
            static var connect: String { ls("storage.steps.connect", comment: "") }
            static var prepare: String { ls("storage.steps.prepare", comment: "") }
            static var upload: String { ls("storage.steps.upload", comment: "") }
            static var confirm: String { ls("storage.steps.confirm", comment: "") }
            static var waitICloud: String { ls("storage.steps.waitICloud", comment: "") }
            static var waitICloudDetail: String { ls("storage.steps.waitICloudDetail", comment: "") }
            static var keepOpen: String { ls("storage.steps.keepOpen", comment: "") }
            static var wipePrior: String { ls("storage.steps.wipePrior", comment: "") }
            static var bring: String { ls("storage.steps.bring", comment: "") }
            static var review: String { ls("storage.steps.review", comment: "") }
            static var reviewDetail: String { ls("storage.steps.reviewDetail", comment: "") }
            static var uploadToICloud: String { ls("storage.steps.uploadToICloud", comment: "") }
            static var keepUsing: String { ls("storage.steps.keepUsing", comment: "") }
            /// «650 de 1,537» o «650 de 1537», según el idioma de la app: el mismo formato que las demás cifras de la pantalla
            /// (`L10n.formatWithAppLocale`).
            static func uploadedCount(_ done: Int, of total: Int) -> String {
                String(format: ls("storage.steps.uploadedCount", comment: ""), number(done), number(total))
            }
            static func pendingCount(_ count: Int) -> String {
                String(format: ls("storage.steps.pendingCount", comment: ""), number(count))
            }
            static func wipedCount(_ count: Int) -> String {
                String(format: ls("storage.steps.wipedCount", comment: ""), number(count))
            }
            /// La cifra suelta con el idioma de la app; los textos de los pasos la reciben ya formateada (`%@`).
            private static func number(_ value: Int) -> String {
                value.formatted(.number.locale(AppLocale.current))
            }
        }

        enum Progress {
            static var migrating: String { ls("storage.progress.migrating", comment: "") }
            static var reverting: String { ls("storage.progress.reverting", comment: "") }
            static var resume: String { ls("storage.progress.resume", comment: "") }
            static var retry: String { ls("storage.progress.retry", comment: "") }
            static var waitingImport: String { ls("storage.progress.waitingImport", comment: "") }
            static var waitingICloudExport: String { ls("storage.progress.waitingICloudExport", comment: "") }
            /// Espera de la vuelta a iCloud (`reverseUpload`), ticket `reverse-upload-has-no-ceiling-and-no-exit`.
            static var reverseUploading: String { ls("storage.progress.reverseUploading", comment: "") }
            static func reversePending(_ count: Int) -> String {
                L10n.formatWithAppLocale(ls("storage.progress.reversePending", comment: ""), count)
            }
            static var reverseICloudFull: String { ls("storage.progress.reverseICloudFull", comment: "") }
            static var reverseICloudUnavailable: String {
                ls("storage.progress.reverseICloudUnavailable", comment: "")
            }
            static var reverseICloudMaybeOff: String { ls("storage.progress.reverseICloudMaybeOff", comment: "") }
            /// La muestra de la vuelta no se deja leer en este teléfono (ticket
            /// `reverse-upload-unreadable-sample-waits-the-long-ceiling`): calco del `snapshotLocalFailure` de la ida.
            static var reverseLocalFailure: String { ls("storage.progress.reverseLocalFailure", comment: "") }
            static var cancelReverse: String { ls("storage.progress.cancelReverse", comment: "") }
            /// «Cancelar la activación» durante la subida del snapshot de la ida (ticket
            /// `snapshot-upload-has-no-ceiling-and-no-way-out`).
            static var cancelMigration: String { ls("storage.progress.cancelMigration", comment: "") }
            /// La vuelta a iCloud parada porque la sesión de la nube ya no vale, antes de montar el espejo (ticket
            /// `reverse-before-mount-stays-stuck-with-an-expired-session`). El BOTÓN que la acompaña reusa
            /// `Storage.Sync.signInButton`: es el mismo gesto que ya pide el banner hermano de esta pantalla, y dos
            /// literales para un mismo botón acaban divergiendo.
            static var reverseNeedsSignIn: String { ls("storage.progress.reverseNeedsSignIn", comment: "") }
            // El claim de un ADOPT aparcado por un motivo que esperar no arregla, dicho antes del techo (ticket
            // `adopt-claim-stays-parked-with-no-ceiling`).
            static var adoptSessionExpired: String { ls("storage.progress.adoptSessionExpired", comment: "") }
            /// Con el correo de soporte (`AppConstants.supportEmail`): esperar no despierta una cuenta que no deja entrar.
            static func adoptAccountUnavailable(_ supportEmail: String) -> String {
                String(format: ls("storage.progress.adoptAccountUnavailable", comment: ""), supportEmail)
            }
            /// La sesión borrada en la espera del seguidor: la salida se llama «Dejar de esperar», no «Cancelar la activación».
            static var followerSessionExpired: String { ls("storage.progress.followerSessionExpired", comment: "") }
        }

        /// Después de que la vuelta a iCloud termine sin llegar —por la espera o porque el servidor no dejó empezar—:
        /// la tarjeta de relanzar, la nota de la tarjeta de «Volver a iCloud» y la alerta del toque.
        enum ReverseAbort {
            static var relaunchTitle: String { ls("storage.reverseAbort.relaunchTitle", comment: "") }
            static var relaunchBody: String { ls("storage.reverseAbort.relaunchBody", comment: "") }
            static var icloudFull: String { ls("storage.reverseAbort.icloudFull", comment: "") }
            static var icloudUnavailable: String { ls("storage.reverseAbort.icloudUnavailable", comment: "") }
            static var stalled: String { ls("storage.reverseAbort.stalled", comment: "") }
            /// Sin correo de soporte, como la ida (`storage.failed.snapshotLocalFailure`): volver a intentarlo sí puede
            /// funcionar.
            static var localFailure: String { ls("storage.reverseAbort.localFailure", comment: "") }
            static var claimRetryLater: String { ls("storage.reverseAbort.claimRetryLater", comment: "") }
            /// Con el correo de soporte (`AppConstants.supportEmail`), molde de `welcome.cloud.accountBlockedBody`:
            /// reintentar no cambia este rechazo, así que el texto dice a quién acudir.
            static func claimRefused(_ supportEmail: String) -> String {
                String(format: ls("storage.reverseAbort.claimRefused", comment: ""), supportEmail)
            }
            static var otherDeviceReverting: String { ls("storage.reverseAbort.otherDeviceReverting", comment: "") }
            /// Con el correo de soporte, como `claimRefused`, pero con texto PROPIO: aquí la vuelta sí había
            /// empezado —el servidor concedió la reserva—, así que «ese intento no cambió nada» sería falso.
            static func preMountRefused(_ supportEmail: String) -> String {
                String(format: ls("storage.reverseAbort.preMountRefused", comment: ""), supportEmail)
            }
            static var preMountStalled: String { ls("storage.reverseAbort.preMountStalled", comment: "") }
            static var preMountOtherDevice: String { ls("storage.reverseAbort.preMountOtherDevice", comment: "") }

            /// El texto de un porqué. UN solo sitio para la nota de la tarjeta, la de relanzar y la alerta del toque:
            /// con dos copias, la alerta y la nota acabarían diciendo cosas distintas del mismo rechazo.
            static func note(for reason: ReverseAbortReason) -> String {
                switch reason {
                case .icloudFull:
                    return icloudFull
                case .icloudUnavailable:
                    return icloudUnavailable
                case .stalled, .cancelled:
                    // `cancelled` no llega aquí (`ReverseUploadWaitingCopyLogic.abortNote` lo filtra); se agrupa con
                    // `stalled` para que el switch sea exhaustivo sin un `default` que se trague un motivo nuevo.
                    return stalled
                case .localFailure:
                    return localFailure
                case .claimRetryLater:
                    return claimRetryLater
                case .claimRefused:
                    return claimRefused(AppConstants.supportEmail)
                case .otherDeviceReverting:
                    return otherDeviceReverting
                case .preMountRefused:
                    return preMountRefused(AppConstants.supportEmail)
                case .preMountStalled:
                    return preMountStalled
                case .preMountOtherDevice:
                    return preMountOtherDevice
                }
            }
        }

        /// El aviso de un «Migrar a la nube» que se paró sin escribir nada (ticket
        /// `settings-migrate-to-cloud-adopts-silently-instead-of-migrating`). Título y cuerpo salen de aquí y de ningún
        /// otro sitio: la hoja no elige textos.
        enum MigrateBlock {
            static var personalDataTitle: String { ls("storage.migrateBlock.personalDataTitle", comment: "") }
            /// Con «Usar otra cuenta» debajo: dice los dos caminos.
            static var personalDataBody: String { ls("storage.migrateBlock.personalDataBody", comment: "") }
            /// Sin ese botón (la sesión era la de sus grupos): solo el camino que tiene.
            static var personalDataBodyNoSwitch: String { ls("storage.migrateBlock.personalDataBodyNoSwitch", comment: "") }
            static var otherGroupsTitle: String { ls("storage.migrateBlock.otherGroupsTitle", comment: "") }
            static var otherGroupsBody: String { ls("storage.migrateBlock.otherGroupsBody", comment: "") }
            /// "…y tus grupos ya usan %@…" — el correo de la cuenta asociada.
            static func otherGroupsBodyEmail(_ email: String) -> String {
                String(format: ls("storage.migrateBlock.otherGroupsBodyEmail", comment: ""), email)
            }
            static var returnedTitle: String { ls("storage.migrateBlock.returnedTitle", comment: "") }
            static var returnedBody: String { ls("storage.migrateBlock.returnedBody", comment: "") }
            /// La sesión viva estaba en un teléfono que empezó desde cero (ticket
            /// `fresh-start-keeps-a-groups-session-that-migrate-promotes`).
            static var freshStartSessionTitle: String { ls("storage.migrateBlock.freshStartSessionTitle", comment: "") }
            /// Manda a desasociar en «Grupos», que con esa sesión viva la sección ofrece en un teléfono con sesión privada, y a
            /// volver a activar la nube, que sin sesión abre la elección de cuenta. No nombra el correo: la sección ya lo
            /// enseña. En una sesión solo-grupos esa sección no existe (`groups-only-session-storage-screen-says-data-lives-in-icloud`).
            static var freshStartSessionBody: String { ls("storage.migrateBlock.freshStartSessionBody", comment: "") }
            static var useAnotherAccount: String { ls("storage.migrateBlock.useAnotherAccount", comment: "") }
            /// «Desasociarla y seguir» (card 9mc6): la cuenta de grupos que bloquea llegó del iCloud de otra instalación.
            static var detachAndContinue: String { ls("storage.migrateBlock.detachAndContinue", comment: "") }
            /// Bajo «Desasociarla y seguir»: soltarla aquí no la suelta en la copia local de otro dispositivo (review del 9mc6).
            static var detachNote: String { ls("storage.migrateBlock.detachNote", comment: "") }
            /// Otro dispositivo de esta misma persona está llevando sus datos a esa cuenta (ticket
            /// `settings-migrate-blocks-a-second-device-before-its-marker`, opción A de Jürgen del 2026-10-08). El título es su
            /// texto. El cuerpo nombra las dos salidas —terminar allí, o reintentar allí si se paró— y no promete que aquí se
            /// active solo: con el otro parado no pasaría nunca.
            static var otherDeviceTitle: String { ls("storage.migrateBlock.otherDeviceTitle", comment: "") }
            static var otherDeviceBody: String { ls("storage.migrateBlock.otherDeviceBody", comment: "") }
            /// Junto a «Usar otra cuenta» cuando la cuenta rechazada era de Apple: en el iPhone, «Iniciar sesión con Apple»
            /// firma siempre con el Apple ID del dispositivo, así que elegir Apple otra vez acaba en la misma cuenta
            /// (Jürgen, 2026-09-16; poder elegir otro Apple ID es otro ticket).
            static var appleSameAccountNote: String { ls("storage.migrateBlock.appleSameAccountNote", comment: "") }

            static func title(for reason: StorageMigrationIdentityGateLogic.Block) -> String {
                switch reason {
                case .accountHasPersonalData:         return personalDataTitle
                case .anotherGroupsAccountAssociated: return otherGroupsTitle
                case .accountReturnedToICloud:        return returnedTitle
                case .sessionFromBeforeFreshStart:    return freshStartSessionTitle
                case .migrationInProgressOnAnotherDevice: return otherDeviceTitle
                }
            }

            /// - Parameters:
            ///   - offersAnotherAccount: si la hoja enseña «Usar otra cuenta». El cuerpo de «ya tiene finanzas personales»
            ///     solo dice «usa otra cuenta» cuando ese botón existe.
            ///   - associatedEmail: el correo de la cuenta de grupos asociada; sin él, el texto no la nombra.
            static func body(
                for reason: StorageMigrationIdentityGateLogic.Block,
                offersAnotherAccount: Bool,
                associatedEmail: String?
            ) -> String {
                switch reason {
                case .accountHasPersonalData:
                    return offersAnotherAccount ? personalDataBody : personalDataBodyNoSwitch
                case .anotherGroupsAccountAssociated:
                    guard let email = associatedEmail, !email.isEmpty else { return otherGroupsBody }
                    return otherGroupsBodyEmail(email)
                case .accountReturnedToICloud:
                    return returnedBody
                case .sessionFromBeforeFreshStart:
                    return freshStartSessionBody
                case .migrationInProgressOnAnotherDevice:
                    return otherDeviceBody
                }
            }
        }

        enum Relaunch {
            static var title: String { ls("storage.relaunch.title", comment: "") }
            static var body: String { ls("storage.relaunch.body", comment: "") }
            /// Cover terminal con auto-exit en background (sign-out/entrada secundaria):
            /// basta ir al inicio — la app se cierra sola. `body` (compartido con la
            /// relaunchCard de migración/reversa, que NO auto-exita) queda intacto.
            static var bodyAutoExit: String { ls("storage.relaunch.bodyAutoExit", comment: "") }
            /// H-2026-07-18-6 — variante del cover terminal para el cierre SOLO-GRUPOS:
            /// los datos personales siguen en el device (device en `.icloud`); lo aclara
            /// para no desorientar tras el relaunch.
            static var bodyAutoExitGroupsOnly: String {
                ls("storage.relaunch.bodyAutoExitGroupsOnly", comment: "")
            }
        }

        enum Failed {
            static var migration: String { ls("storage.failed.migration", comment: "") }
            static var reverse: String { ls("storage.failed.reverse", comment: "") }
            static var migrationICloudFull: String { ls("storage.failed.migrationICloudFull", comment: "") }
            static var migrationICloudOff: String { ls("storage.failed.migrationICloudOff", comment: "") }
            static var migrationICloudStalled: String { ls("storage.failed.migrationICloudStalled", comment: "") }
            // Una subida del snapshot que venció su techo, por MOTIVO (ticket
            // `snapshot-upload-has-no-ceiling-and-no-way-out`, decisión de Jürgen: texto por motivo, no el genérico).
            static var snapshotStalled: String { ls("storage.failed.snapshotStalled", comment: "") }
            /// El techo corto venció con motivos definitivos turnándose y ninguno llegó solo al plazo (ticket
            /// `snapshot-upload-alternating-definitive-causes-never-reach-the-short-ceiling`, decisión de Jürgen: motivo
            /// propio, sin plazo). `snapshotStalled` dice «lleva días», y esta salida llega a los 15 min.
            static var snapshotMixedCauses: String { ls("storage.failed.snapshotMixedCauses", comment: "") }
            static var snapshotSessionExpired: String { ls("storage.failed.snapshotSessionExpired", comment: "") }
            /// Con el correo de soporte (`AppConstants.supportEmail`): reintentar no despierta una cuenta suspendida.
            static func snapshotAccountUnavailable(_ supportEmail: String) -> String {
                String(format: ls("storage.failed.snapshotAccountUnavailable", comment: ""), supportEmail)
            }
            static var snapshotLocalFailure: String { ls("storage.failed.snapshotLocalFailure", comment: "") }
            // Uno de los tres pasos sin cifra que baje (22 %, 35 %, 80 %) que venció su techo (ticket
            // `forward-migration-steps-have-no-ceiling-and-no-exit`). Las frases de la cuenta y del dispositivo se reusan
            // de la subida; estas tres existen porque las de la subida hablan de subir los datos.
            static var stepStalled: String { ls("storage.failed.stepStalled", comment: "") }
            static var stepSessionExpired: String { ls("storage.failed.stepSessionExpired", comment: "") }
            static var stepOtherDevice: String { ls("storage.failed.stepOtherDevice", comment: "") }
            static var stepLineageUnproven: String { ls("storage.failed.stepLineageUnproven", comment: "") }
            // El relevo del MISMO iCloud al que aún no le llegaron las filas que el líder subió (ticket
            // `migration-takeover-may-duplicate-rows-whose-leader-identities-never-arrived`): los datos sí coinciden.
            static var stepLeaderRowsNotArrived: String { ls("storage.failed.stepLeaderRowsNotArrived", comment: "") }
            // El claim de un ADOPT que venció su techo (ticket `adopt-claim-stays-parked-with-no-ceiling`). Frases propias:
            // quien entraba en su cuenta puede estar en un teléfono recién instalado, y las de la ida hablan de sus datos
            // en el dispositivo.
            static var adoptStalled: String { ls("storage.failed.adoptStalled", comment: "") }
            static var adoptSessionExpired: String { ls("storage.failed.adoptSessionExpired", comment: "") }
            static func adoptAccountUnavailable(_ supportEmail: String) -> String {
                String(format: ls("storage.failed.adoptAccountUnavailable", comment: ""), supportEmail)
            }
            // El EFECTO del adopt —el reconcile, tras un claim que ya contestó— que venció su techo (ticket
            // `adopt-effect-retries-forever-with-no-ceiling`, textos de Jürgen del 2026-09-23). No afirman nada de la nube.
            static var adoptEffectLocalFailure: String { ls("storage.failed.adoptEffectLocalFailure", comment: "") }
            static var adoptEffectStalled: String { ls("storage.failed.adoptEffectStalled", comment: "") }
            // El efecto del adopt que no pudo comprobar que los datos de este dispositivo vengan de esa cuenta (ticket
            // `adopt-uploads-a-foreign-corpus-without-a-lineage-check`). No subió nada, y lo dice.
            static var adoptEffectLineageUnproven: String { ls("storage.failed.adoptEffectLineageUnproven", comment: "") }
        }

        /// **Activar la nube con un borrado de iCloud pendiente** (ticket
        /// `late-wipe-arm-is-dropped-silently-when-the-device-moves-to-the-cloud`). La nube no puede terminar ese borrado:
        /// el diálogo deja elegir entre esperar y activarla sin borrar. El cuerpo no afirma qué queda dónde —el borrado
        /// armado y el que quedó a medias dejan cosas distintas—, por eso dice «puede».
        enum PendingICloudWipe {
            static var title: String { ls("storage.pendingICloudWipe.title", comment: "") }
            static var body: String { ls("storage.pendingICloudWipe.body", comment: "") }
            static var proceed: String { ls("storage.pendingICloudWipe.proceed", comment: "") }
            static var wait: String { ls("storage.pendingICloudWipe.wait", comment: "") }
            /// La hoja del borrado pendiente (revisión 2.3, decisión 57, opción 1 de Jürgen): cada estado dice su verdad.
            static var bodyHalfway: String { ls("storage.pendingICloudWipe.bodyHalfway", comment: "") }
            static var proceedHalfway: String { ls("storage.pendingICloudWipe.proceedHalfway", comment: "") }
            static var proceedDetail: String { ls("storage.pendingICloudWipe.proceedDetail", comment: "") }
            static var proceedDetailHalfway: String { ls("storage.pendingICloudWipe.proceedDetailHalfway", comment: "") }
            static var finish: String { ls("storage.pendingICloudWipe.finish", comment: "") }
            static var finishDetail: String { ls("storage.pendingICloudWipe.finishDetail", comment: "") }
            static var finishDetailHalfway: String { ls("storage.pendingICloudWipe.finishDetailHalfway", comment: "") }
            /// El «¿seguro?» de terminar desde Ajustes un borrado armado que no empezó (`LateICloudNotice.finishArmedWipe`).
            static var finishConfirmBody: String { ls("storage.pendingICloudWipe.finishConfirmBody", comment: "") }
            /// Las variantes con el alcance que purga los grupos de este dispositivo (`.handover`).
            static var finishDetailWithGroups: String { ls("storage.pendingICloudWipe.finishDetailWithGroups", comment: "") }
            static var finishDetailHalfwayWithGroups: String {
                ls("storage.pendingICloudWipe.finishDetailHalfwayWithGroups", comment: "")
            }
            static var finishConfirmBodyWithGroups: String {
                ls("storage.pendingICloudWipe.finishConfirmBodyWithGroups", comment: "")
            }
        }

        enum Confirm {
            static var migrateTitle: String { ls("storage.confirm.migrateTitle", comment: "") }
            static var migrateBody: String { ls("storage.confirm.migrateBody", comment: "") }
            static var migrateContinue: String { ls("storage.confirm.migrateContinue", comment: "") }
            static var migrate2Title: String { ls("storage.confirm.migrate2Title", comment: "") }
            static var migrate2Body: String { ls("storage.confirm.migrate2Body", comment: "") }
            static var migrate2Confirm: String { ls("storage.confirm.migrate2Confirm", comment: "") }
            static var revertContinue: String { ls("storage.confirm.revertContinue", comment: "") }
            static var revert2Title: String { ls("storage.confirm.revert2Title", comment: "") }
            static var revert2Body: String { ls("storage.confirm.revert2Body", comment: "") }
            static var cancelReverseTitle: String { ls("storage.confirm.cancelReverseTitle", comment: "") }
            static var cancelReverseBody: String { ls("storage.confirm.cancelReverseBody", comment: "") }
            /// El cuerpo del mismo diálogo ANTES del montaje del espejo: ahí no hay espejo que apagar, así que no se
            /// pide cerrar y volver a abrir Yala (ticket `reverse-before-mount-has-no-way-to-abandon-the-return`).
            static var cancelReverseBeforeMountBody: String {
                ls("storage.confirm.cancelReverseBeforeMountBody", comment: "")
            }
            static var cancelReverseConfirm: String { ls("storage.confirm.cancelReverseConfirm", comment: "") }
            /// El «no» del mismo diálogo antes del montaje. «Seguir esperando» describe la espera de la subida; en
            /// las cuatro fases previas la vuelta está AVANZANDO, y nadie espera nada.
            static var cancelReverseKeepBeforeMount: String {
                ls("storage.confirm.cancelReverseKeepBeforeMount", comment: "")
            }
            static var cancelReverseKeep: String { ls("storage.confirm.cancelReverseKeep", comment: "") }
            // «Cancelar la activación» de la ida, durante la subida del snapshot.
            static var cancelMigrationTitle: String { ls("storage.confirm.cancelMigrationTitle", comment: "") }
            static var cancelMigrationBody: String { ls("storage.confirm.cancelMigrationBody", comment: "") }
            /// El cuerpo del mismo diálogo en el claim de un ADOPT: nada de «tus datos siguen en este dispositivo» (ticket
            /// `adopt-claim-stays-parked-with-no-ceiling`).
            static var cancelAdoptBody: String { ls("storage.confirm.cancelAdoptBody", comment: "") }
            /// El cuerpo en el EFECTO del adopt: el de arriba afirma que no cambió nada en la nube, y aquí el reconcile puede
            /// haber subido algo (ticket `adopt-effect-retries-forever-with-no-ceiling`).
            static var cancelAdoptEffectBody: String { ls("storage.confirm.cancelAdoptEffectBody", comment: "") }
            static var cancelMigrationConfirm: String { ls("storage.confirm.cancelMigrationConfirm", comment: "") }
            static var cancelMigrationKeep: String { ls("storage.confirm.cancelMigrationKeep", comment: "") }
            /// El mismo diálogo en la espera del seguidor (ticket `adopt-follower-waits-for-the-leader-with-no-ceiling`): este
            /// teléfono solo espera, así que ni «cancelar la activación» ni «seguir activando la nube» son verdad ahí.
            static var stopWaitingTitle: String { ls("storage.confirm.stopWaitingTitle", comment: "") }
            static var stopWaitingBody: String { ls("storage.confirm.stopWaitingBody", comment: "") }
            static var stopWaitingConfirm: String { ls("storage.confirm.stopWaitingConfirm", comment: "") }
            static var stopWaitingKeep: String { ls("storage.confirm.stopWaitingKeep", comment: "") }
        }

        enum Errors {
            static var title: String { ls("storage.errors.title", comment: "") }
            static var generic: String { ls("storage.errors.generic", comment: "") }
            /// La tarjeta de adopt que abrió la salida de un adopt anterior, firmada con OTRA cuenta (ticket
            /// `adopt-claim-stays-parked-with-no-ceiling`): no se adopta.
            static var adoptOtherAccount: String { ls("storage.errors.adoptOtherAccount", comment: "") }
            /// El adopt de Almacenamiento no llegó a empezar porque iCloud seguía trayendo datos (ticket
            /// `settings-adopt-stalled-before-the-claim-keeps-the-session`).
            static var adoptICloudNotSettled: String { ls("storage.errors.adoptICloudNotSettled", comment: "") }
            static var signIn: String { ls("storage.errors.signIn", comment: "") }
            /// «Volver a iCloud» con la salida anterior de la espera todavía a medias (`reverse_abort` pendiente).
            static var reversePendingExit: String { ls("storage.errors.reversePendingExit", comment: "") }
            /// «Migrar a la nube» no pudo preguntar al backend por la cuenta, así que no siguió.
            static var identityCheck: String { ls("storage.errors.identityCheck", comment: "") }
            /// El sign-in para retomar la vuelta a iCloud trajo OTRA cuenta (ticket
            /// `reverse-before-mount-stays-stuck-with-an-expired-session`). La vuelta no se retoma: el outbox que
            /// subiría no lleva dueño, así que con el `sub` de al lado escribiría el corpus de una persona en la
            /// cuenta de otra.
            static var reverseSignInOtherAccount: String {
                ls("storage.errors.reverseSignInOtherAccount", comment: "")
            }
            /// «Iniciar sesión» de la tarjeta de sincronización trajo OTRA cuenta que la del motor (ticket
            /// `cloud-session-expiry-with-only-group-changes-has-no-sign-in-door`). Esa sesión se cierra y no se reanuda
            /// nada: el outbox pendiente no lleva dueño y subiría a nombre de la cuenta que entró.
            static var syncSignInOtherAccount: String {
                ls("storage.errors.syncSignInOtherAccount", comment: "")
            }
        }

        /// W3 (2026-08-11): los 7 bullets numerados se podaron a TRES + un pie, y las keys
        /// pasaron a nombres semánticos — con `point1…point7` la numeración mentía sobre lo
        /// que quedó dentro. Qué salió y a dónde: el resumen que viaja al proveedor de IA
        /// vive ahora en `aiConsent.chatMessage` (que ya lo decía, y gana el horizonte de 13
        /// meses) y la ubicación de los servidores en la política de privacidad.
        enum Consent {
            static var title: String { ls("storage.consent.title", comment: "") }
            static var pointServers: String { ls("storage.consent.pointServers", comment: "") }
            static var pointPhotos: String { ls("storage.consent.pointPhotos", comment: "") }
            static var pointAccess: String { ls("storage.consent.pointAccess", comment: "") }
            /// Es un alivio, no una advertencia: va al pie y con jerarquía secundaria.
            static var footer: String { ls("storage.consent.footer", comment: "") }
            static var privacyLink: String { ls("storage.consent.privacyLink", comment: "") }
        }

        /// Chooser Apple|Google de la entrada de migración/adopt (Bloque C 2026-07-17).
        enum SignIn {
            static var title: String { ls("storage.signin.title", comment: "") }
            static var body: String { ls("storage.signin.body", comment: "") }
            /// «Otra cuenta de Apple»: Apple por la web, con un Apple ID distinto del del teléfono (ticket
            /// `cloud-sign-in-cannot-choose-another-apple-id`).
            static var anotherAppleID: String { ls("storage.signin.anotherAppleID", comment: "") }
        }
    }

    // MARK: - Shortcut Notifications

    enum Shortcut {
        /// Dialog del intent Siri cuando algunos items no se entendieron.
        /// La key lleva los placeholders en el CONTENIDO (`%1$lld de %2$lld`), no en el
        /// nombre — por eso requiere `String(format:)` con `Int64` y no `String(localized:)`.
        static func successPartial(_ recorded: Int, _ total: Int) -> String {
            String(format: ls("shortcut.siriNatural.success.partial", comment: ""), Int64(recorded), Int64(total))
        }

        enum Notification {
            static var errorTitle: String { ls("shortcut.notification.errorTitle", comment: "") }
            static var errorBody: String { ls("shortcut.notification.errorBody", comment: "") }
            /// «Pago de S/ 25,90 en Tambo por revisar» (sin comercio, «Pago de S/ 25,90 por revisar»). Auditoría UX 2.2,
            /// L15-8: hasta entonces decía «Se ha registrado un gasto», y era un borrador por aprobar.
            static func applePayTitle(amount: String, merchant: String) -> String {
                merchant.isEmpty
                    ? String(format: ls("shortcut.applePay.notification.titleNoMerchant", comment: ""), amount)
                    : String(format: ls("shortcut.applePay.notification.title", comment: ""), amount, merchant)
            }
            static var applePayBody: String { ls("shortcut.applePay.notification.body", comment: "") }
        }
    }

    // MARK: - Tips

    enum Tips {
        static var subtitle: String { ls("tips.subtitle", comment: "") }

        enum Section {
            static var quickEntry: String { ls("tips.section.quickEntry", comment: "") }
            static var organize: String { ls("tips.section.organize", comment: "") }
            static var advanced: String { ls("tips.section.advanced", comment: "") }
        }

        enum Voice {
            static var title: String { ls("tips.voice.title", comment: "") }
            static var detail: String { ls("tips.voice.detail", comment: "") }
        }

        enum Favorites {
            static var title: String { ls("tips.favorites.title", comment: "") }
            static var detail: String { ls("tips.favorites.detail", comment: "") }
        }

        enum Budgets {
            static var title: String { ls("tips.budgets.title", comment: "") }
            static var detail: String { ls("tips.budgets.detail", comment: "") }
        }

        enum Tags {
            static var title: String { ls("tips.tags.title", comment: "") }
            static var detail: String { ls("tips.tags.detail", comment: "") }
        }

        enum Filters {
            static var title: String { ls("tips.filters.title", comment: "") }
            static var detail: String { ls("tips.filters.detail", comment: "") }
        }

        enum Export {
            static var title: String { ls("tips.export.title", comment: "") }
            static var detail: String { ls("tips.export.detail", comment: "") }
        }

        enum Siri {
            static var title: String { ls("tips.siri.title", comment: "") }
            static var detail: String { ls("tips.siri.detail", comment: "") }
            static var close: String { ls("tips.siri.close", comment: "") }
        }
    }

    // MARK: - TipKit

    enum TipKit {
        static var skip: String { ls("tipkit.skip", comment: "") }
        static var next: String { ls("tipkit.next", comment: "") }
        static var done: String { ls("tipkit.done", comment: "") }
        /// «1 de 9» en la píldora de la guía sombreada (UX 2.2 · L5-10).
        static func stepProgress(_ current: Int, _ total: Int) -> String {
            String(format: ls("tipkit.stepProgress", comment: "Coach mark step N of M"), current, total)
        }
        // TipKit standalone tips
        static var comparison: String { ls("tipkit.comparison.title", comment: "") }
        /// Dice para qué sirven los dos chips de la comparación (card g6nw, 2026-10-31). Hasta entonces explicaba «P-1» y
        /// «A-1», los círculos retirados en L11-4; no nombra los chips porque su texto cambia con el período.
        static var comparisonMessage: String {
            ls("tipkit.comparison.message", comment: "Comparison tip: what the two chips compare with")
        }
        // AI Charts tips
        static var aiChartsPro: String { ls("tipkit.aiCharts.pro.title", comment: "") }
        static var aiChartsProMessage: String { ls("tipkit.aiCharts.pro.message", comment: "") }
        static var aiChartsFree: String { ls("tipkit.aiCharts.free.title", comment: "") }
        static var aiChartsFreeMessage: String { ls("tipkit.aiCharts.free.message", comment: "") }
        // Grupo D: Settings
        static var settingsAccounts: String { ls("tipkit.settings.accounts.title", comment: "") }
        static var settingsAccountsMessage: String { ls("tipkit.settings.accounts.message", comment: "") }
        static var settingsPersonalization: String { ls("tipkit.settings.personalization.title", comment: "") }
        static var settingsPersonalizationMessage: String { ls("tipkit.settings.personalization.message", comment: "") }
        static var settingsTutorials: String { ls("tipkit.settings.tutorials.title", comment: "") }
        static var settingsTutorialsMessage: String { ls("tipkit.settings.tutorials.message", comment: "") }
        // Cash Flow Setup Tour
        static var cfSetupBanner: String { ls("tipkit.cfSetup.banner.title", comment: "") }
        static var cfSetupBannerMessage: String { ls("tipkit.cfSetup.banner.message", comment: "") }
        static var cfSetupLine: String { ls("tipkit.cfSetup.line.title", comment: "") }
        static var cfSetupLineMessage: String { ls("tipkit.cfSetup.line.message", comment: "") }
        static var cfSetupStarting: String { ls("tipkit.cfSetup.starting.title", comment: "") }
        static var cfSetupStartingMessage: String { ls("tipkit.cfSetup.starting.message", comment: "") }
        static var cfSetupCreate: String { ls("tipkit.cfSetup.create.title", comment: "") }
        static var cfSetupCreateMessage: String { ls("tipkit.cfSetup.create.message", comment: "") }
        // Cash Flow Table Tour
        static var cfTableCell: String { ls("tipkit.cfTable.cell.title", comment: "") }
        static var cfTableCellMessage: String { ls("tipkit.cfTable.cell.message", comment: "") }
        static var cfTableAvailable: String { ls("tipkit.cfTable.available.title", comment: "") }
        static var cfTableAvailableMessage: String { ls("tipkit.cfTable.available.message", comment: "") }
        static var cfTableAdd: String { ls("tipkit.cfTable.add.title", comment: "") }
        static var cfTableAddMessage: String { ls("tipkit.cfTable.add.message", comment: "") }

        // Pro Tour (post-subscription)
        static var proVoiceInputTitle: String { ls("tipkit.pro.voiceInput.title", comment: "") }
        static var proVoiceInputMessage: String { ls("tipkit.pro.voiceInput.message", comment: "") }
        static var proImageInputTitle: String { ls("tipkit.pro.imageInput.title", comment: "") }
        static var proImageInputMessage: String { ls("tipkit.pro.imageInput.message", comment: "") }
        static var proSmartInsightsTitle: String { ls("tipkit.pro.smartInsights.title", comment: "") }
        static var proSmartInsightsMessage: String { ls("tipkit.pro.smartInsights.message", comment: "") }
        static var proPremiumIconsTitle: String { ls("tipkit.pro.premiumIcons.title", comment: "") }
        static var proPremiumIconsMessage: String { ls("tipkit.pro.premiumIcons.message", comment: "") }
        static var proProThemesTitle: String { ls("tipkit.pro.proThemes.title", comment: "") }
        static var proProThemesMessage: String { ls("tipkit.pro.proThemes.message", comment: "") }
        static var proQuickEntryTitle: String { ls("tipkit.pro.quickEntry.title", comment: "") }
        static var proQuickEntryMessage: String { ls("tipkit.pro.quickEntry.message", comment: "") }
        static var proChatFabTitle: String { ls("tipkit.pro.chatFab.title", comment: "") }
        static var proQuickAIMessage: String { ls("tipkit.pro.quickAI.message", comment: "") }
        static var proAiSummaryTitle: String { ls("tipkit.pro.aiSummary.title", comment: "") }
        static var proAiSummaryMessage: String { ls("tipkit.pro.aiSummary.message", comment: "") }
    }

    // MARK: - Dev Seed (DEBUG only)

    enum DevSeed {
        // Accounts
        static var accountMain: String { ls("devseed.accountMain", comment: "") }
        static var accountSavings: String { ls("devseed.accountSavings", comment: "") }
        // Tags
        static var tagWork: String { ls("devseed.tagWork", comment: "") }
        static var tagVacation: String { ls("devseed.tagVacation", comment: "") }
        static var tagShared: String { ls("devseed.tagShared", comment: "") }
        static var tagUrgent: String { ls("devseed.tagUrgent", comment: "") }
        static var tagFixed: String { ls("devseed.tagFixed", comment: "") }
        // Budgets
        static var budgetEatingOut: String { ls("devseed.budgetEatingOut", comment: "") }
        static var budgetMobility: String { ls("devseed.budgetMobility", comment: "") }
        static var budgetFriendsOutings: String { ls("devseed.budgetFriendsOutings", comment: "") }
        static var budgetPersonalCare: String { ls("devseed.budgetPersonalCare", comment: "") }
        static var budgetHomeEssentials: String { ls("devseed.budgetHomeEssentials", comment: "") }
        // Scheduled Payments
        static var spGym: String { ls("devseed.spGym", comment: "") }
        static var spRent: String { ls("devseed.spRent", comment: "") }
        static var spPhone: String { ls("devseed.spPhone", comment: "") }
        static var spInsurance: String { ls("devseed.spInsurance", comment: "") }
        static var spInternet: String { ls("devseed.spInternet", comment: "") }
        // Notes — Fixed monthly
        static var noteSalary: String { ls("devseed.noteSalary", comment: "") }
        static var noteGymMonthly: String { ls("devseed.noteGymMonthly", comment: "") }
        static var noteRent: String { ls("devseed.noteRent", comment: "") }
        static var notePhonePlan: String { ls("devseed.notePhonePlan", comment: "") }
        static var noteElectricity: String { ls("devseed.noteElectricity", comment: "") }
        static var noteWater: String { ls("devseed.noteWater", comment: "") }
        static var noteElectricityWater: String { ls("devseed.noteElectricityWater", comment: "") }
        static var noteInternetFiber: String { ls("devseed.noteInternetFiber", comment: "") }
        static var noteInsuranceMonthly: String { ls("devseed.noteInsuranceMonthly", comment: "") }
        // Notes — Supermarket
        static var noteSupermarket1: String { ls("devseed.noteSupermarket1", comment: "") }
        static var noteSupermarket2: String { ls("devseed.noteSupermarket2", comment: "") }
        static var noteSupermarket3: String { ls("devseed.noteSupermarket3", comment: "") }
        static var noteSupermarket4: String { ls("devseed.noteSupermarket4", comment: "") }
        static var noteSupermarket5: String { ls("devseed.noteSupermarket5", comment: "") }
        // Notes — Restaurant
        static var noteLunch: String { ls("devseed.noteLunch", comment: "") }
        static var noteDinner: String { ls("devseed.noteDinner", comment: "") }
        static var noteBrunch: String { ls("devseed.noteBrunch", comment: "") }
        static var noteMealWithFriends: String { ls("devseed.noteMealWithFriends", comment: "") }
        // Notes — Delivery
        static var noteDelivery1: String { ls("devseed.noteDelivery1", comment: "") }
        static var noteDelivery2: String { ls("devseed.noteDelivery2", comment: "") }
        static var noteDeliveryFood: String { ls("devseed.noteDeliveryFood", comment: "") }
        // Notes — Transport
        static var noteTaxi: String { ls("devseed.noteTaxi", comment: "") }
        static var noteBus: String { ls("devseed.noteBus", comment: "") }
        // Notes — Travel
        static var noteHotel: String { ls("devseed.noteHotel", comment: "") }
        static var noteFlight: String { ls("devseed.noteFlight", comment: "") }
        static var noteTour: String { ls("devseed.noteTour", comment: "") }
        static var noteExcursion: String { ls("devseed.noteExcursion", comment: "") }
        // Notes — Fuel
        static var noteGasStation: String { ls("devseed.noteGasStation", comment: "") }
        static var noteGasoline: String { ls("devseed.noteGasoline", comment: "") }
        static var noteFuel: String { ls("devseed.noteFuel", comment: "") }
        // Notes — Maintenance
        static var noteRepair: String { ls("devseed.noteRepair", comment: "") }
        static var noteCleaning: String { ls("devseed.noteCleaning", comment: "") }
        static var notePlumber: String { ls("devseed.notePlumber", comment: "") }
        static var noteElectrician: String { ls("devseed.noteElectrician", comment: "") }
        // Notes — Freelance
        static var noteFreelance: String { ls("devseed.noteFreelance", comment: "") }
        static var noteConsulting: String { ls("devseed.noteConsulting", comment: "") }
        static var noteSideProject: String { ls("devseed.noteSideProject", comment: "") }
        // Notes — Transfers
        static func noteTransferTo(_ account: String) -> String {
            String(format: ls("devseed.noteTransferTo", comment: ""), account)
        }
        static func noteTransferFrom(_ account: String) -> String {
            String(format: ls("devseed.noteTransferFrom", comment: ""), account)
        }
        // Step labels
        static var stepCategories: String { ls("devseed.stepCategories", comment: "") }
        static var stepAccounts: String { ls("devseed.stepAccounts", comment: "") }
        static var stepTags: String { ls("devseed.stepTags", comment: "") }
        static var stepExchangeRates: String { ls("devseed.stepExchangeRates", comment: "") }
        static var stepBudgets: String { ls("devseed.stepBudgets", comment: "") }
        static var stepScheduledPayments: String { ls("devseed.stepScheduledPayments", comment: "") }
        static var stepSavingBase: String { ls("devseed.stepSavingBase", comment: "") }
        static var stepTransactions: String { ls("devseed.stepTransactions", comment: "") }
        static var stepInitialBalances: String { ls("devseed.stepInitialBalances", comment: "") }
        static var stepSaving: String { ls("devseed.stepSaving", comment: "") }
        static var stepDone: String { ls("devseed.stepDone", comment: "") }
        static var stepDeleting: String { ls("devseed.stepDeleting", comment: "") }
        static var stepReloading: String { ls("devseed.stepReloading", comment: "") }

        /// Perfil `ficha` (capturas y vídeo de la App Store): los grupos y la cuenta en divisa extranjera, en el idioma
        /// de la app. Las cifras viven en `DevSeedFicha`, por divisa.
        enum Ficha {
            static var groupTrip: String { ls("devseed.ficha.groupTrip", comment: "") }
            static var groupWeekend: String { ls("devseed.ficha.groupWeekend", comment: "") }
            static var memberYou: String { ls("devseed.ficha.memberYou", comment: "") }
            static var memberA: String { ls("devseed.ficha.memberA", comment: "") }
            static var memberB: String { ls("devseed.ficha.memberB", comment: "") }
            static var memberC: String { ls("devseed.ficha.memberC", comment: "") }
            static var expenseLodging: String { ls("devseed.ficha.expenseLodging", comment: "") }
            static var expenseTour: String { ls("devseed.ficha.expenseTour", comment: "") }
            static var expenseGroupDinner: String { ls("devseed.ficha.expenseGroupDinner", comment: "") }
            static var expenseAirportTaxi: String { ls("devseed.ficha.expenseAirportTaxi", comment: "") }
            static var expenseLocalMeal: String { ls("devseed.ficha.expenseLocalMeal", comment: "") }
            static var expenseMuseum: String { ls("devseed.ficha.expenseMuseum", comment: "") }
            static var expenseTransport: String { ls("devseed.ficha.expenseTransport", comment: "") }
            static var expenseGroceries: String { ls("devseed.ficha.expenseGroceries", comment: "") }
            static var expenseSouvenirs: String { ls("devseed.ficha.expenseSouvenirs", comment: "") }
            static var expenseWeekendStay: String { ls("devseed.ficha.expenseWeekendStay", comment: "") }
            static var expenseWeekendMeal: String { ls("devseed.ficha.expenseWeekendMeal", comment: "") }
            /// «Travel EUR», «Viagem USD», «Ahorros USD»: el nombre lleva el código ISO de la cuenta.
            static func accountForeign(_ currencyCode: String) -> String {
                String(format: ls("devseed.ficha.accountForeign", comment: ""), currencyCode)
            }
        }
    }

    // MARK: - UI-test demo seams

    /// Lo que «dicen» los seams DEBUG que sustituyen a la red en las capturas y el vídeo de la App Store
    /// (`-uitest-chat-draft`, `-uitest-chat-suggestions`, `-uitest-chat-reply`, `-uitest-voice-result`,
    /// `-uitest-image-result`). En español conservan el texto de siempre, que es el que leen los XCUITest.
    enum UITestDemo {
        enum Chat {
            static var draftMessage: String { ls("uitestDemo.chat.draftMessage", comment: "") }
            static var draftNoteTaxi: String { ls("uitestDemo.chat.draftNoteTaxi", comment: "") }
            static var draftNoteGroceries: String { ls("uitestDemo.chat.draftNoteGroceries", comment: "") }
            static var suggestionSplit: String { ls("uitestDemo.chat.suggestionSplit", comment: "") }
            static var suggestionMonth: String { ls("uitestDemo.chat.suggestionMonth", comment: "") }
            static var suggestionBudget: String { ls("uitestDemo.chat.suggestionBudget", comment: "") }
            static var pizzaNote: String { ls("uitestDemo.chat.pizzaNote", comment: "") }
        }
        enum Voice {
            static var lunchTranscript: String { ls("uitestDemo.voice.lunchTranscript", comment: "") }
            static var lunchNote: String { ls("uitestDemo.voice.lunchNote", comment: "") }
            static var twoTranscript: String { ls("uitestDemo.voice.twoTranscript", comment: "") }
            static var taxiNote: String { ls("uitestDemo.voice.taxiNote", comment: "") }
            static var coffeeNote: String { ls("uitestDemo.voice.coffeeNote", comment: "") }
        }
        enum Photo {
            static var merchant: String { ls("uitestDemo.photo.merchant", comment: "") }
            static var secondMerchant: String { ls("uitestDemo.photo.secondMerchant", comment: "") }
            /// El total del recibo de la ficha de cada idioma (la boleta que se ve al lado en la captura), con punto
            /// decimal. 251.81 si la cadena no es un número.
            static var receiptTotal: Double { Double(ls("uitestDemo.photo.receiptTotal", comment: "")) ?? 251.81 }
            static func page(_ number: Int) -> String {
                String(format: ls("uitestDemo.photo.pageFormat", comment: ""), number)
            }
        }
    }

    // MARK: - Yala AI Onboarding

    enum YalaAI {
        enum Onboarding {
            // Common (shared across steps)
            static var continueAction: String { ls("yalaAI.onboarding.continue", comment: "") }
            static var back: String { ls("yalaAI.onboarding.back", comment: "") }
            static var close: String { ls("yalaAI.onboarding.close", comment: "") }
            static var previewLabel: String { ls("yalaAI.onboarding.previewLabel", comment: "") }
            static func progressLabel(_ current: Int, _ total: Int) -> String {
                String(format: ls("yalaAI.onboarding.progressLabel", comment: ""), current, total)
            }

            // Step 1 — Hero with chat preview animation (3 scenarios)
            static var step1Title: String { ls("yalaAI.onboarding.step1.title", comment: "") }
            static var step1Subtitle: String { ls("yalaAI.onboarding.step1.subtitle", comment: "") }
            // Los importes llegan ya formateados en la divisa principal (`YalaAIOnboardingDemoAmounts`).
            static func step1DemoScenario1User(_ lunch: String) -> String { String(format: ls("yalaAI.onboarding.step1.demoScenario1User", comment: ""), lunch) }
            static func step1DemoScenario1Bot(_ lunch: String) -> String { String(format: ls("yalaAI.onboarding.step1.demoScenario1Bot", comment: ""), lunch) }
            static var step1DemoScenario2User: String { ls("yalaAI.onboarding.step1.demoScenario2User", comment: "") }
            static func step1DemoScenario2Bot(_ coffeeThisMonth: String, _ aboveAverage: String) -> String {
                String(format: ls("yalaAI.onboarding.step1.demoScenario2Bot", comment: ""), coffeeThisMonth, aboveAverage)
            }
            static var step1DemoScenario3User: String { ls("yalaAI.onboarding.step1.demoScenario3User", comment: "") }
            static func step1DemoScenario3Bot(_ perMonth: String, _ perYear: String) -> String {
                String(format: ls("yalaAI.onboarding.step1.demoScenario3Bot", comment: ""), perMonth, perYear)
            }
            static var step1DemoAmountLabel: String { ls("yalaAI.onboarding.step1.demoAmountLabel", comment: "") }
            static var step1A11yLabel: String { ls("yalaAI.onboarding.step1.a11yLabel", comment: "") }

            // Step 2 — What you can do (3 cards)
            static var step2Title: String { ls("yalaAI.onboarding.step2.title", comment: "") }
            static var step2Subtitle: String { ls("yalaAI.onboarding.step2.subtitle", comment: "") }
            static var step2Card1Badge: String { ls("yalaAI.onboarding.step2.card1.badge", comment: "") }
            static var step2Card1Title: String { ls("yalaAI.onboarding.step2.card1.title", comment: "") }
            static var step2Card1Body: String { ls("yalaAI.onboarding.step2.card1.body", comment: "") }
            static var step2Card2Title: String { ls("yalaAI.onboarding.step2.card2.title", comment: "") }
            static var step2Card2Body: String { ls("yalaAI.onboarding.step2.card2.body", comment: "") }
            static var step2Card3Title: String { ls("yalaAI.onboarding.step2.card3.title", comment: "") }
            static var step2Card3Body: String { ls("yalaAI.onboarding.step2.card3.body", comment: "") }

            // Step 3 — Tone (descripción de cada opción; el paso «Hazla a tu manera» vive en L10n+UXAudit22Lote14)
            static var step3ToneNormalDescription: String { ls("yalaAI.onboarding.step3.toneNormalDescription", comment: "") }
            static var step3ToneConsiderateDescription: String { ls("yalaAI.onboarding.step3.toneConsiderateDescription", comment: "") }
            static var step3ToneSarcasticDescription: String { ls("yalaAI.onboarding.step3.toneSarcasticDescription", comment: "") }

            // Step 3 — Focus / style (descripción y frase de ejemplo de cada opción)
            static var step4FocusBalancedDescription: String { ls("yalaAI.onboarding.step4.focusBalancedDescription", comment: "") }
            static var step4FocusSaverDescription: String { ls("yalaAI.onboarding.step4.focusSaverDescription", comment: "") }
            static var step4FocusCautiousDescription: String { ls("yalaAI.onboarding.step4.focusCautiousDescription", comment: "") }
            static var step4FocusBalancedQuote: String { ls("yalaAI.onboarding.step4.focusBalancedQuote", comment: "") }
            static func step4FocusSaverQuote(_ perMonth: String) -> String { String(format: ls("yalaAI.onboarding.step4.focusSaverQuote", comment: ""), perMonth) }
            static var step4FocusCautiousQuote: String { ls("yalaAI.onboarding.step4.focusCautiousQuote", comment: "") }
        }
    }

    // MARK: - Stats Records polish (stats-polish-panel-alignment)

    enum Stats {
        enum Insights {
            static var detailHeader: String {
                ls("stats.insights.detailHeader", comment: "Detail mode section header — generic 'Your numbers' (period shown as subtitle)")
            }
            static var aiCardTitle: String {
                ls("stats.insights.aiCardTitle", comment: "Pro Insights AI tappable card title")
            }
            static var aiCardSubtitle: String {
                ls("stats.insights.aiCardSubtitle", comment: "Pro Insights AI tappable card subtitle")
            }
            static func dailyAvgIn(_ period: String) -> String {
                String(format: ls("stats.insights.dailyAvgIn %@", comment: "Daily average context label (e.g., 'per day in this month')"), period)
            }
            static func needDailyFormat(_ amount: String) -> String {
                String(format: ls("stats.insights.need.dailyFormat %@", comment: "Need bucket daily average label (e.g., '≈ S/12/day')"), amount)
            }
            static var modeDetail: String {
                ls("stats.insights.modeDetail", comment: "Content mode pill label: detailed monthly figures view")
            }
        }
        enum Trends {
            static var comparisonTitle: String {
                ls("stats.trends.comparisonTitle", comment: "Title for the period comparison section (M/A selector to the right)")
            }
            static func insightTitleFree(_ period: String) -> String {
                String(format: ls("stats.trends.insightTitleFree %@", comment: "Trend Insight Card title for Free users (param: period name, e.g., 'mes')"), period)
            }
            static var insightTitlePro: String {
                ls("stats.trends.insightTitlePro", comment: "Trend Insight Card title for Pro users")
            }
            static var refineWithAI: String {
                ls("stats.trends.refineWithAI", comment: "CTA chip in Free trend insight card — opens upsell sheet")
            }
            static var generateAI: String {
                ls("stats.trends.generateAI", comment: "CTA in Pro pre-AI trend insight card — triggers AI generation")
            }
            static var regenerate: String {
                ls("stats.trends.regenerate", comment: "CTA in Pro post-AI trend insight card — regenerates AI analysis")
            }
            static var aiFootnote: String {
                ls("stats.trends.aiFootnote", comment: "Footer label in Pro post-AI trend insight card balancing the Regenerate chip — identitarian tag")
            }
            enum Insight {
                /// Sin período anterior con datos. No lleva el nombre del período: «Este mes» es un rótulo y dentro de
                /// una frase salía «tu primer Este mes» (lote 07 de mejoras necesarias 2.3).
                static var onsetNoPrevious: String {
                    ls("stats.trends.insight.onsetNoPrevious", comment: "Trend Insight: there is no previous period with data to compare with")
                }
                static func varUpExpense(_ percent: Int, _ previousPeriod: String) -> String {
                    String(format: ls("stats.trends.insight.varUpExpense %d %@", comment: "Trend Insight: expense rose %d%% vs %@ (previous period label)"), percent, previousPeriod)
                }
                static func varDownExpense(_ percent: Int, _ previousPeriod: String) -> String {
                    String(format: ls("stats.trends.insight.varDownExpense %d %@", comment: "Trend Insight: expense fell %d%% vs %@ (previous period label)"), percent, previousPeriod)
                }
                static func varUpIncome(_ percent: Int, _ previousPeriod: String) -> String {
                    String(format: ls("stats.trends.insight.varUpIncome %d %@", comment: "Trend Insight: income rose %d%% vs %@ (previous period label)"), percent, previousPeriod)
                }
                static func varDownIncome(_ percent: Int, _ previousPeriod: String) -> String {
                    String(format: ls("stats.trends.insight.varDownIncome %d %@", comment: "Trend Insight: income fell %d%% vs %@ (previous period label)"), percent, previousPeriod)
                }
                static func varUpBalance(_ percent: Int, _ previousPeriod: String) -> String {
                    String(format: ls("stats.trends.insight.varUpBalance %d %@", comment: "Trend Insight: balance rose %d%% vs %@ (previous period label)"), percent, previousPeriod)
                }
                static func varDownBalance(_ percent: Int, _ previousPeriod: String) -> String {
                    String(format: ls("stats.trends.insight.varDownBalance %d %@", comment: "Trend Insight: balance fell %d%% vs %@ (previous period label)"), percent, previousPeriod)
                }
                static var stableExpense: String {
                    ls("stats.trends.insight.stableExpense", comment: "Trend Insight: expense holds stable (variation < 5%)")
                }
                static var stableIncome: String {
                    ls("stats.trends.insight.stableIncome", comment: "Trend Insight: income holds stable (variation < 5%)")
                }
                static var stableBalance: String {
                    ls("stats.trends.insight.stableBalance", comment: "Trend Insight: balance holds stable (variation < 5%)")
                }
                // V2 — Tendencia: racha sostenida (%@ = duración, ej. «3 meses»).
                static func sustainedUpExpense(_ duration: String) -> String {
                    String(format: ls("stats.trends.insight.sustainedUpExpense %@", comment: "Trend Insight bullet: expense has risen for %@ (duration, e.g. '3 months') in a row"), duration)
                }
                static func sustainedDownExpense(_ duration: String) -> String {
                    String(format: ls("stats.trends.insight.sustainedDownExpense %@", comment: "Trend Insight bullet: expense has fallen for %@ (duration) in a row"), duration)
                }
                static func sustainedUpIncome(_ duration: String) -> String {
                    String(format: ls("stats.trends.insight.sustainedUpIncome %@", comment: "Trend Insight bullet: income has grown for %@ (duration) in a row"), duration)
                }
                static func sustainedDownIncome(_ duration: String) -> String {
                    String(format: ls("stats.trends.insight.sustainedDownIncome %@", comment: "Trend Insight bullet: income has fallen for %@ (duration) in a row"), duration)
                }
                static func sustainedUpBalance(_ duration: String) -> String {
                    String(format: ls("stats.trends.insight.sustainedUpBalance %@", comment: "Trend Insight bullet: balance has grown (positive net) for %@ (duration) in a row"), duration)
                }
                static func sustainedDownBalance(_ duration: String) -> String {
                    String(format: ls("stats.trends.insight.sustainedDownBalance %@", comment: "Trend Insight bullet: balance has fallen (negative net) for %@ (duration) in a row"), duration)
                }
                static func durationWeeks(_ count: Int) -> String {
                    String(format: ls("stats.trends.insight.durationWeeks %d", comment: "Duration inside the sustained-trend bullet: N weeks (N >= 3)"), count)
                }
                static func durationMonths(_ count: Int) -> String {
                    String(format: ls("stats.trends.insight.durationMonths %d", comment: "Duration inside the sustained-trend bullet: N months (N >= 3)"), count)
                }
                static func durationYears(_ count: Int) -> String {
                    String(format: ls("stats.trends.insight.durationYears %d", comment: "Duration inside the sustained-trend bullet: N years (N >= 3)"), count)
                }
                // V2 — Flujo de efectivo.
                static func cashFlowSurplus(_ ratio: Int) -> String {
                    String(format: ls("stats.trends.insight.cashFlowSurplus %d", comment: "Trend Insight bullet: income covered %d%% of expenses, net flow positive"), ratio)
                }
                static func cashFlowDeficit(_ ratio: Int) -> String {
                    String(format: ls("stats.trends.insight.cashFlowDeficit %d", comment: "Trend Insight bullet: income covered %d%% of expenses, net flow negative"), ratio)
                }
                static var cashFlowNoIncome: String {
                    ls("stats.trends.insight.cashFlowNoIncome", comment: "Trend Insight bullet: expenses logged but no income in the period")
                }
                // V2 — Día de la semana con mayor gasto promedio.
                static func weekdayPeak(_ weekday: String, _ average: String) -> String {
                    String(format: ls("stats.trends.insight.weekdayPeak %@ %@", comment: "Trend Insight bullet: %1$@ weekday name is the priciest day, %2$@ average spend amount"), weekday, average)
                }
            }
        }
        enum Distribution {
            // Vacíos de las tarjetas de Distribución cuando el período no trae movimientos de esa dimensión. Antes decían
            // «Aún no tienes categorías / subcategorías / etiquetas» aunque existieran (lote 07 de mejoras necesarias 2.3).
            static var emptyNoMovementsTitle: String {
                ls("stats.distribution.empty.noMovementsTitle", comment: "Distribution list empty state: no movements in the period")
            }
            static var emptyNoSubcategoryMovementsTitle: String {
                ls("stats.distribution.empty.noSubcategoryMovementsTitle", comment: "Distribution subcategory list empty state: no movements with a subcategory in the period")
            }
            /// Bajo una fila en negativo, en vez del porcentaje: te devolvieron más de lo que gastaste ahí.
            static var refunds: String { ls("stats.distribution.refunds", comment: "Row caption when refunds exceed spending") }
            static var emptyNoTagMovementsTitle: String {
                ls("stats.distribution.empty.noTagMovementsTitle", comment: "Distribution tag chart empty state: no tagged movements in the period")
            }
            static func insightTitleFree(_ period: String) -> String {
                String(format: ls("stats.distribution.insightTitleFree %@", comment: "Distribution Insight Card title for Free users (param: period name)"), period)
            }
            static var insightTitlePro: String {
                ls("stats.distribution.insightTitlePro", comment: "Distribution Insight Card title for Pro users")
            }
            static var aiFootnote: String {
                ls("stats.distribution.aiFootnote", comment: "Footer label in Pro post-AI distribution insight card")
            }
            static var modeCharts: String {
                ls("stats.distribution.modeCharts", comment: "Content mode pill label: charts view (pies + sankey + need bars)")
            }
            enum Insight {
                // Sin el nombre del período: «Este mes» es un rótulo, y en «este %@» salía «este Este mes» (lote 07 de
                // mejoras necesarias 2.3). La tarjeta ya está dentro del período elegido.
                static var onsetNoMovements: String {
                    ls("stats.distribution.insight.onsetNoMovements", comment: "Distribution Insight: no movements in the selected period")
                }
                static func newCategoryInPeriod(_ name: String) -> String {
                    String(format: ls("stats.distribution.insight.newCategoryInPeriod %@", comment: "Distribution Insight: user tried a new category in the selected period (param: category name)"), name)
                }
                static func concentrated(_ percent: Int, _ topCategory: String) -> String {
                    String(format: ls("stats.distribution.insight.concentrated %d %@", comment: "Distribution Insight: spending concentrated in top category (>=40%)"), percent, topCategory)
                }
                static func balanced(_ maxPercent: Int) -> String {
                    String(format: ls("stats.distribution.insight.balanced %d", comment: "Distribution Insight: spending balanced across categories"), maxPercent)
                }
                static func shiftedUp(_ percent: Int, _ category: String, _ previousLabel: String) -> String {
                    String(format: ls("stats.distribution.insight.shiftedUp %d %@ %@", comment: "Distribution Insight: top category rose %d%% vs %@"), percent, category, previousLabel)
                }
                static func shiftedDown(_ percent: Int, _ category: String, _ previousLabel: String) -> String {
                    String(format: ls("stats.distribution.insight.shiftedDown %d %@ %@", comment: "Distribution Insight: top category fell %d%% vs %@"), percent, category, previousLabel)
                }
                static func topSub(_ percent: Int, _ sub: String, _ parent: String) -> String {
                    String(format: ls("stats.distribution.insight.topSub %d %@ %@", comment: "Distribution Insight: top subcategory dominates within parent"), percent, sub, parent)
                }
            }
        }
        enum Sankey {
            static var subtitle: String {
                ls("stats.sankey.subtitle", comment: "Sankey widget internal subtitle (above the KPI total amount)")
            }
        }
        /// Rótulo bajo el hero de las cuatro pestañas: dice QUÉ magnitud es la cifra.
        /// El caso lo deriva `StatsHeroCaptionLogic` del mismo estado que elige el número
        /// — no es fijo por pestaña (ver la cabecera de ese fichero).
        enum Hero {
            /// El saldo de las cuentas al cierre de un período que ya terminó. En curso, «Tienes hoy»
            /// (`L10n.Panel.Hero.haveToday`), y el neto, «Te queda» / «Te quedó»: las palabras del Panel.
            static var captionIncomePeriod: String {
                ls("stats.hero.captionIncomePeriod", comment: "Stats hero caption: the figure is only the income side for the period")
            }
            static var captionExpensePeriod: String {
                ls("stats.hero.captionExpensePeriod", comment: "Stats hero caption: the figure is only the expense side for the period")
            }
            static var captionTotalPeriod: String {
                ls("stats.hero.captionTotalPeriod", comment: "Stats hero caption: the figure sums income and expense magnitudes (pie total), neither a net nor one side")
            }
        }
    }

}

// MARK: - Cifras con el idioma de la app

nonisolated extension L10n {
    /// Una frase con cifras, con el formato de número del idioma de la APP (`AppLocale`): «1,537» en un teléfono es-PE,
    /// «1537» en es-ES, «1.537» en alemán. Revisión 2.3, zona 41 (lote de mejoras necesarias 11): «Dónde viven tus datos»
    /// sacaba tres formatos en la misma subida —«650 de 1537» (idioma), «5,006 cambios» (`localizedStringWithFormat`,
    /// que usa la REGIÓN de formato) y cifras sin agrupar (`String(format:)` sin locale)—. Sirve también para claves con
    /// plural del `.stringsdict`, como `localizedStringWithFormat`.
    static func formatWithAppLocale(_ format: String, _ arguments: CVarArg...) -> String {
        String(format: format, locale: AppLocale.current, arguments: arguments)
    }
}

// MARK: - App Locale

/// Centralized locale configuration for date formatters and charts.
/// Lee de `LanguageManager.resolved.locale` para mantener un único punto de verdad
/// — evita divergencia entre formatters y strings.
nonisolated enum AppLocale {
    /// The app's current locale for date formatting.
    /// Respects language override if set, otherwise uses system locale.
    static var current: Locale {
        LanguageManager.resolved.locale
    }

    /// Short identifier for SwiftUI .locale() modifiers
    static var identifier: String {
        current.identifier
    }

    /// Creates a configured DateFormatter with the app's locale
    static func dateFormatter(dateFormat: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = current
        formatter.dateFormat = dateFormat
        return formatter
    }
}

// MARK: - UX 2.2 · lote 6 (primera vez con datos previos o en la nube)

/// Los textos nuevos del lote 6 de la auditoría UX 2.2, juntos para que el lote se lea y se revise de una vez. Las
/// claves sí van en el espacio de nombres de su pantalla (`welcome.*`, `storage.consent.*`, `groups.fullActivation.*`).
nonisolated extension L10n {
    enum UXLote6 {
        /// L6-1 · la ayuda de «¡Hola de nuevo!» para quien no recuerda dónde guardó sus datos.
        static var existingDontRemember: String { ls("welcome.existing.dontRemember", comment: "") }
        /// L6-8 · el título de la entrada a la que lleva el faro («Es mi primera vez» con una cuenta previa).
        static var beaconTitle: String { ls("welcome.cloud.beaconTitle", comment: "") }
        /// L6-8 · bajo «Crear otra cuenta»: la anterior no se borra.
        static var beaconCreateAnotherNote: String { ls("welcome.cloud.createAnotherNote", comment: "") }
        /// L6-9 · el botón de «Tu cuenta no está disponible».
        static var writeToSupport: String { ls("welcome.cloud.accountBlockedWrite", comment: "") }
        /// L6-9 · el asunto del correo a soporte desde esa pantalla.
        static var accountBlockedMailSubject: String { ls("welcome.cloud.accountBlockedMailSubject", comment: "") }
        /// L6-7 · «reabre Yala» tras entrar en la nube: ese terminal no se cierra solo al ir a inicio.
        static var relaunchBodyCloseFully: String { ls("welcome.relaunch.bodyCloseFully", comment: "") }
        /// L6-5 · el botón de «Encontramos tus datos».
        static var restoreBringBack: String { ls("welcome.restore.bringBack", comment: "") }
        /// L6-5 · los nombres de las filas del recibo (la palabra sola; el número va a la derecha).
        static var restoreRowTransactions: String { ls("welcome.restore.row.transactions", comment: "") }
        static var restoreRowAccounts: String { ls("welcome.restore.row.accounts", comment: "") }
        static var restoreRowCategories: String { ls("welcome.restore.row.categories", comment: "") }
        static var restoreRowBudgets: String { ls("welcome.restore.row.budgets", comment: "") }
        static var restoreRowGroups: String { ls("welcome.restore.row.groups", comment: "") }
        /// L6-4 · la frase que abre el consentimiento y los títulos de sus tres fichas.
        static var consentLead: String { ls("storage.consent.lead", comment: "") }
        static var consentServersTitle: String { ls("storage.consent.serversTitle", comment: "") }
        static var consentPhotosTitle: String { ls("storage.consent.photosTitle", comment: "") }
        static var consentAccessTitle: String { ls("storage.consent.accessTitle", comment: "") }
        /// L6-4 · el botón del consentimiento, por contexto (`CloudConsentCopyLogic`).
        static var consentAcceptEnter: String { ls("storage.consent.acceptEnter", comment: "") }
        static var consentAcceptCreate: String { ls("storage.consent.acceptCreate", comment: "") }
        static var consentAcceptMove: String { ls("storage.consent.acceptMove", comment: "") }
        /// L6-6 · el aviso tardío de iCloud.
        static var lateLead: String { ls("welcome.privateICloud.lateLead", comment: "") }
        static var lateMerge: String { ls("welcome.privateICloud.lateMerge", comment: "") }
        static var lateWipe: String { ls("welcome.privateICloud.lateWipe", comment: "") }
        static var lateMergeExplainer: String { ls("welcome.privateICloud.lateMergeExplainer", comment: "") }
        /// L6-9 · «Tu cuenta ya tiene finanzas personales» → Ajustes, donde se cierra la sesión.
        static var blockedGoToSignOut: String { ls("groups.fullActivation.blockedGoToSignOut", comment: "") }
        /// L6-10 · el ejemplo de «¿Traemos tus gastos de grupo?».
        static var historyExample: String { ls("groups.fullActivation.historyExample", comment: "") }
    }
}
