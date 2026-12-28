//
//  StoreKitManager.swift
//  Yala
//
//  Manages in-app subscriptions using StoreKit 2.
//

import StoreKit
import SwiftUI

/// Manages StoreKit 2 subscription products, purchases, and entitlements.
@MainActor @Observable
final class StoreKitManager {

    static let shared = StoreKitManager()

    // MARK: - Product IDs

    /// Product identifiers configured in App Store Connect
    static let proMonthlyID = "com.yala.pro.monthly"
    static let proYearlyID = "com.yala.pro.yearly"

    // MARK: - State

    /// Available subscription products
    private(set) var products: [Product] = []

    /// Currently active subscription (if any)
    private(set) var activeSubscription: StoreKit.Transaction?

    /// Whether the user has an active Pro subscription
    private(set) var isProUser: Bool = false

    /// Loading state for purchases
    private(set) var isPurchasing: Bool = false

    /// Si esta cuenta de Apple aún tiene derecho a la prueba gratis. Se mide al cargar los productos; hasta
    /// entonces no hay tarjetas de plan que pintar, así que el `true` inicial no promete nada (lote 17 · B4).
    private(set) var isIntroOfferEligible: Bool = true

    /// Error / status message to display
    var errorMessage: String?

    /// Title for the user-facing alert. `nil` → `L10n.Subscription.errorTitle`.
    var alertTitle: String?

    // MARK: - Trial State

    /// Whether user is currently in a trial period
    private(set) var isInTrial: Bool = false

    /// Trial end date (if in trial)
    private(set) var trialEndDate: Date?

    /// Subscription expiration date
    private(set) var subscriptionExpirationDate: Date?

    /// Días de calendario que le quedan a la prueba: 0 = termina hoy. Antes contaba bloques de 24 h y truncaba, y el
    /// banner decía «termina hoy» la víspera (review del lote decidido 06).
    var trialDaysRemaining: Int {
        guard let endDate = trialEndDate else { return 0 }
        return ProPlanStatusLogic.calendarDaysRemaining(until: endDate, now: .now, calendar: .current)
    }

    /// Whether trial is expiring soon (5 days or less)
    var isTrialExpiringSoon: Bool {
        isInTrial && trialDaysRemaining <= 5 && trialDaysRemaining > 0
    }

    /// El plan que la transacción local da por activo: anual o mensual, hasta cuándo, si es la prueba y si se renueva
    /// (auditoría UX 2.2 · L17-1 y L17-8). `nil` sin transacción local (gratis, o Pro que viene de la cuenta de Yala).
    private(set) var activePlan: ProActivePlan?

    /// Si la última suscripción activa que vio este dispositivo era la prueba. La lee la hoja de fin de Pro para decir
    /// «Tu prueba de Pro terminó» o «Tu suscripción terminó» (L17-6). `nil` = nunca se midió (se acabó antes de 2.2).
    var lastActivePlanWasTrial: Bool? {
        UserDefaults.standard.object(forKey: lastActivePlanWasTrialKey) as? Bool
    }

    /// Si ya se sabe si la cuenta tiene derecho a la prueba: solo se mide al cargar los precios. Sin saberlo, los
    /// botones no prometen la prueba (L17-4) y la oferta espera al siguiente arranque (L17-5).
    var isIntroOfferEligibilityKnown: Bool {
        #if DEBUG
        if UITestHooks.fakePrices != nil { return true }
        #endif
        return !products.isEmpty
    }

    /// Lo que las hojas de compra enseñan de cada plan, el anual primero. Vacío hasta que cargan los precios.
    var planOffers: [ProPlanOffer] {
        #if DEBUG
        if let fake = UITestHooks.fakePrices { return Self.fakeOffers(trialAvailable: fake == .eligible) }
        #endif
        return products.map(offer(for:))
    }

    /// El precio del plan activo, para «luego $29.99 al año» (L17-7, L17-8). `nil` sin precios cargados.
    func displayPrice(yearly: Bool) -> String? {
        planOffers.first { $0.isYearly == yearly }?.displayPrice
    }

    /// Días de prueba que se le pueden prometer a esta cuenta (los del primer plan). `nil` sin precios o sin derecho.
    var offeredTrialDays: Int? {
        planOffers.compactMap(\.trialDays).first
    }

    /// Lo que se sabe de esta persona y Pro sin contar el de hoy (lote P15): si ya estuvo, las hojas de compra dicen
    /// «Vuelve a Yala Pro» y «Volver a Pro». Se mide al cargar los precios, desde `Transaction.all`.
    private(set) var proHistory: ProPlanStatusLogic.ProHistory = .never

    /// «Volver a Pro» en vez de «Suscribirse»: ya estuvo, no tiene Pro hoy y no hay prueba que prometerle.
    var showsComeBack: Bool {
        ProPlanStatusLogic.showsComeBack(isPro: isProUser, history: currentProHistory, trialOffered: offeredTrialDays != nil)
    }

    /// El historial, con el que fingen las pruebas de interfaz (`-uitest-pro-history`) por delante. Bajo `-uitest` sin
    /// ese argumento es `.never`: `wasProUser` sobrevive a `-uitest-reset` y haría depender cada prueba de la anterior.
    var currentProHistory: ProPlanStatusLogic.ProHistory {
        #if DEBUG
        if UITestHooks.isActive { return UITestHooks.proHistory ?? .never }
        #endif
        return proHistory
    }

    /// Recorre las suscripciones Pro pasadas de este Apple ID (verificadas) y decide si ya estuvo (lote P15).
    func refreshProHistory() async {
        var past: [ProPlanStatusLogic.PastProTransaction] = []
        var latest: StoreKit.Transaction?
        for await result in StoreKit.Transaction.all {
            guard case .verified(let transaction) = result,
                  transaction.productID == Self.proMonthlyID || transaction.productID == Self.proYearlyID else { continue }
            past.append(.init(isRevoked: transaction.revocationDate != nil))
            if transaction.revocationDate == nil, transaction.purchaseDate >= latest?.purchaseDate ?? .distantPast {
                latest = transaction
            }
        }
        lastProTransactionID = latest?.id
        proHistory = ProPlanStatusLogic.proHistory(pastTransactions: past, deviceSawPro: wasProUser)
    }

    // MARK: - Ofertas y campañas (YAL-42)

    /// La compra de Pro más reciente de este Apple ID que no se reembolsó. Ata la firma de la oferta a esta persona.
    private(set) var lastProTransactionID: UInt64?

    /// Las ofertas de recuperación que Apple da por buenas para esta cuenta, la mejor primero.
    private(set) var eligibleWinBackOfferIDs: [String] = []

    /// Lo que cobrará la próxima renovación si aún lleva una oferta. `nil` = el precio normal del plan.
    private(set) var nextChargeOfferPrice: String?

    /// Quién es esta persona para una campaña de Pro, o `nil` si no le toca ninguna (`ProCampaignLogic.publico`).
    var publicoDeCampanas: ProCampaignLogic.Publico? {
        var tieneCompra = lastProTransactionID != nil
        #if DEBUG
        if UITestHooks.isActive { tieneCompra = OfertasProDePrueba.forma != nil }
        #endif
        return ProCampaignLogic.publico(esPro: isProUser, plan: activePlan, vuelve: showsComeBack, tieneCompra: tieneCompra)
    }

    /// El precio de la oferta de una campaña, de StoreKit: la de recuperación si vuelve y Apple dice que le toca para ese
    /// plan; si no, la promocional de la campaña. `nil` si la App Store no la tiene: sin precio no hay oferta que enseñar.
    func precioDeOferta(offerID: String, productID: String, publico: ProCampaignLogic.Publico) -> OfertaProPrecio? {
        #if DEBUG
        if UITestHooks.fakePrices != nil { return OfertasProDePrueba.precio(productID: productID) }
        #endif
        guard let product = products.first(where: { $0.id == productID }) else { return nil }
        return Self.precioDeOferta(
            offerID: offerID, product: product, publico: publico, eligibleWinBackOfferIDs: eligibleWinBackOfferIDs)
    }

    /// Estático para poder probarlo con los productos de la tienda local sin tocar el estado del manager.
    static func precioDeOferta(
        offerID: String, product: Product, publico: ProCampaignLogic.Publico, eligibleWinBackOfferIDs: [String]
    ) -> OfertaProPrecio? {
        guard let subscription = product.subscription else { return nil }
        let esAnual = product.id == proYearlyID
        if publico == .estuvo {
            for id in eligibleWinBackOfferIDs {
                guard let recuperacion = subscription.winBackOffers.first(where: { $0.id == id }),
                      let precio = OfertaProPrecio(recuperacion, via: .recuperacion(offerID: id), de: product, esAnual: esAnual)
                else { continue }
                return precio
            }
        }
        guard let promocional = subscription.promotionalOffers.first(where: { $0.id == offerID }) else { return nil }
        return OfertaProPrecio(promocional, via: .promocional(offerID: offerID), de: product, esAnual: esAnual)
    }

    private func refreshWinBackEligibility(_ subscription: Product.SubscriptionInfo) async {
        do {
            eligibleWinBackOfferIDs = try await subscription.status.flatMap { status -> [String] in
                guard case .verified(let renewal) = status.renewalInfo else { return [] }
                return renewal.eligibleWinBackOfferIDs
            }
        } catch {
            eligibleWinBackOfferIDs = []
            #if DEBUG
            print("StoreKitManager: Error reading win-back eligibility: \(error)")
            #endif
        }
    }

    /// Compra un plan con la oferta de una campaña. Si la oferta no se puede aplicar no se compra nada: cobrar el precio
    /// normal a quien tocó uno rebajado sería peor que no vender.
    func purchase(oferta: OfertaProVisible, cliente: FirmaDeOfertaClient? = nil) async -> Bool {
        guard !isPurchasing else { return false }
        #if DEBUG
        if UITestHooks.fakePurchase { return await purchase(offerID: oferta.precio.productID) }
        #endif
        guard let product = products.first(where: { $0.id == oferta.precio.productID }) else { return false }
        isPurchasing = true
        let options: Set<Product.PurchaseOption>
        do {
            options = try await opciones(de: oferta, product: product, cliente: cliente ?? FirmaDeOfertaClient())
        } catch {
            isPurchasing = false
            avisarOfertaNoAplicada(oferta, retirar: (error as? FirmaDeOfertaError) == .retirada)
            return false
        }
        return await purchase(product, con: RebajaDeCampana(oferta: oferta, options: options))
    }

    private func opciones(
        de oferta: OfertaProVisible, product: Product, cliente: FirmaDeOfertaClient
    ) async throws -> Set<Product.PurchaseOption> {
        switch oferta.precio.via {
        case .recuperacion(let id):
            guard let offer = product.subscription?.winBackOffers.first(where: { $0.id == id }) else {
                throw FirmaDeOfertaError.retirada
            }
            return [.winBackOffer(offer)]
        case .promocional(let id):
            guard let transactionID = activeSubscription?.id ?? lastProTransactionID else { throw FirmaDeOfertaError.retirada }
            let firma = try await cliente.firmar(campaignID: oferta.campana.id, transactionID: transactionID)
            // El producto y la oferta los pone la campaña del servidor: si ya no son los de la pantalla, la copia es vieja.
            guard firma.productId == product.id, firma.offerId == id else { throw FirmaDeOfertaError.retirada }
            return Set(Product.PurchaseOption.promotionalOffer(id, compactJWS: firma.jws))
        }
    }

    private func avisarOfertaNoAplicada(_ oferta: OfertaProVisible, retirar: Bool) {
        if retirar { OfertasPro.shared.retirar(oferta) }
        alertTitle = OfertasProText.Aviso.errorTitulo
        errorMessage = retirar ? OfertasProText.Aviso.errorTerminada : OfertasProText.Aviso.errorPasajero
    }

    /// Los errores con los que Apple dice que la oferta no vale para esta persona o que la firma no le sirve.
    nonisolated static func esErrorDeOferta(_ error: Error) -> Bool {
        guard let error = error as? Product.PurchaseError else { return false }
        switch error {
        case .ineligibleForOffer, .invalidOfferIdentifier, .invalidOfferPrice, .invalidOfferSignature, .missingOfferParameters:
            return true
        default:
            return false
        }
    }

    /// Si ya era Pro al abrir la hoja de canje. `nil` = no hay ningún canje pendiente de celebrar.
    private var wasProBeforeRedemption: Bool?

    func beginCodeRedemption() { wasProBeforeRedemption = isProUser }

    func endCodeRedemption() { wasProBeforeRedemption = nil }

    /// La hoja de canje de Apple terminó. Antes de iOS 27 no trae la compra: llega por `Transaction.updates`, antes o después
    /// de cerrarse la hoja, así que lo de después del canje lo hace quien vea Pro primero.
    func finishCodeRedemption(_ result: Result<VerificationResult<StoreKit.Transaction>?, any Error>) async {
        do {
            if let verification = try result.get() {
                let transaction = try checkVerified(verification)
                await updateSubscriptionStatus(verifiedPurchase: transaction)
                await transaction.finish()
            } else {
                await updateSubscriptionStatus()
            }
            await celebrateRedemptionIfActivated()
        } catch {
            endCodeRedemption()
            guard !PaywallPricingLogic.isUserCancellation(error) else { return }
            errorMessage = (error as? StoreError) == .failedVerification
                ? L10n.Subscription.verificationFailed
                : error.localizedDescription
        }
    }

    /// Lo mismo que tras una compra: bienvenida, aviso antes del cobro, límites de Pro en el gateway y derecho en la cuenta.
    private func celebrateRedemptionIfActivated() async {
        guard wasProBeforeRedemption == false, isProUser else { return }
        endCodeRedemption()
        AppAttestClient.shared.discardSessionTokenAfterPlanChange()
        await scheduleTrialReminderAfterPurchase()
        didJustSubscribe = true
        Task { @MainActor in await AccountEntitlementService.shared.sync(force: true) }
    }

    /// Si la prueba que se le puede prometer es de un mes (la del primer plan que la tiene): «1 mes», no «30 días».
    var offeredTrialIsOneMonth: Bool {
        planOffers.first { $0.trialDays != nil }?.trialIsOneMonth ?? false
    }

    // MARK: - Downgrade Detection

    private let wasProUserKey = "yala.wasProUser"
    private let lastVerifiedProductIDKey = "yala.lastVerifiedProProductID"
    private let lastVerifiedExpirationKey = "yala.lastVerifiedProExpiresAt"
    /// El `originalID` del derecho guardado, como texto (es un `UInt64`). Sin él, una transacción caducada listada vuelve
    /// a mandar sobre lo guardado (`ProSubscriptionActivationLogic.isSupersededExpiredListing`).
    private let lastVerifiedOriginalIDKey = "yala.lastVerifiedProOriginalID"
    private let lastActivePlanWasTrialKey = "yala.lastActiveProPlanWasTrial"

    /// Whether user was previously a Pro user (persisted)
    var wasProUser: Bool {
        get { UserDefaults.standard.bool(forKey: wasProUserKey) }
        set { UserDefaults.standard.set(newValue, forKey: wasProUserKey) }
    }

    /// Whether user just downgraded from Pro to Free
    var justDowngraded: Bool {
        wasProUser && !isProUser
    }

    // MARK: - Post-Purchase State

    /// Flag to trigger celebration animation after successful purchase
    var didJustSubscribe: Bool = false

    // MARK: - App Group

    /// App Group identifier for sharing state with intents (QuickExpenseIntent Pro gate).
    /// Debe ser el canónico entitled — un suite no-entitled crea un plist LOCAL al sandbox
    /// que ningún lector ve (bug SiriNatural pro_required, roto desde b1e724a0).
    private let appGroupID = SharedContainerService.appGroupIdentifier

    // MARK: - Private

    private var transactionListener: Task<Void, Never>?
    /// Las hojas que la App Store enseña sola (`MensajesDeApple`): frena la de recuperación y enseña las demás.
    private var messageListener: Task<Void, Never>?

    #if DEBUG
    private static let devForceFreeTierKey = "dev.forceFreeTier"
    private static let devForceProTierKey = "dev.forceProTier"

    /// Dev-only flag: when true, forces free tier regardless of StoreKit entitlements.
    /// Persisted to UserDefaults so it survives app restart. Only works with dev bundle.
    private(set) var devForceFreeTier: Bool = false

    /// Dev-only flag: when true, forces Pro tier regardless of StoreKit entitlements.
    /// Persisted to UserDefaults so it survives app restart. Only works with dev bundle.
    private(set) var devForceProTier: Bool = false

    /// Estado Pro de `-uitest-pro`: EFÍMERO a propósito — vive solo en este proceso y NO se
    /// persiste. `nil` = la app no corre bajo uitest y manda el camino normal (dev flags /
    /// entitlements). Ver `applyUITestProTier(_:)` para el porqué de que no sea `devForceProTier`.
    private(set) var uiTestForcedProTier: Bool?
    #endif

    // MARK: - Init

    private init() {
        #if DEBUG
        if Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true {
            devForceFreeTier = UserDefaults.standard.bool(forKey: Self.devForceFreeTierKey)
            devForceProTier = UserDefaults.standard.bool(forKey: Self.devForceProTierKey)
            // Enforce mutual exclusion — Pro wins if both set
            if devForceFreeTier && devForceProTier {
                devForceFreeTier = false
                UserDefaults.standard.removeObject(forKey: Self.devForceFreeTierKey)
            }
            if devForceProTier {
                isProUser = true
            }
        }
        #endif
        transactionListener = listenForTransactions()
        messageListener = MensajesDeApple.escuchar()
    }

    nonisolated deinit {
        // transactionListener is cancelled automatically when StoreKitManager is deallocated
    }

    // MARK: - Load Products

    /// Fetches available subscription products from App Store Connect
    func loadProducts() async {
        do {
            let productIDs: Set<String> = [
                Self.proMonthlyID,
                Self.proYearlyID,
            ]
            #if DEBUG
            print("StoreKitManager: Loading products for IDs: \(productIDs)")
            #endif
            let storeProducts = try await Product.products(for: productIDs)
            #if DEBUG
            print("StoreKitManager: Loaded \(storeProducts.count) products")
            for p in storeProducts {
                let intro = p.subscription?.introductoryOffer
                print("  - \(p.id): \(p.displayPrice), hasIntro: \(intro != nil), period: \(intro?.period.debugDescription ?? "none")")
            }
            #endif
            // Quien ya usó la prueba no la vuelve a tener: el paywall no puede prometérsela (lote 17 · B4). Se mide
            // ANTES de publicar los productos: con ellos puestos y el derecho aún sin medir, el `true` inicial de
            // `isIntroOfferEligible` prometía la prueba durante el `await` (review del lote decidido 06).
            if let subscription = storeProducts.first?.subscription {
                isIntroOfferEligible = await subscription.isEligibleForIntroOffer
                await refreshWinBackEligibility(subscription)
            }
            // P15: antes de publicar los productos, como el derecho a la prueba, para que «Volver a Pro» no parpadee.
            await refreshProHistory()
            // Sort: yearly first (better value), then monthly
            products = storeProducts.sorted { p1, _ in
                p1.id == Self.proYearlyID
            }
        } catch {
            #if DEBUG
            print("StoreKitManager: Error loading products: \(error)")
            #endif
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Purchase

    /// Lo que añade a la compra la oferta de una campaña, ya firmada (`purchase(oferta:)`).
    struct RebajaDeCampana {
        let oferta: OfertaProVisible
        let options: Set<Product.PurchaseOption>
    }

    /// Purchase a subscription product
    func purchase(_ product: Product, con rebaja: RebajaDeCampana? = nil) async -> Bool {
        let wasPro = isProUser
        isPurchasing = true
        defer { isPurchasing = false }
        #if DEBUG
        if UITestHooks.fakePurchase { return completeFakePurchase() }
        #endif

        do {
            let result = try await product.purchase(
                options: Self.purchaseOptions(cloudUserID: CloudAuthService.shared.currentUserID).union(rebaja?.options ?? []))

            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                #if DEBUG
                devForceFreeTier = false
                devForceProTier = false
                UserDefaults.standard.removeObject(forKey: Self.devForceFreeTierKey)
                UserDefaults.standard.removeObject(forKey: Self.devForceProTierKey)
                #endif
                // Aplicar la Transaction verificada ANTES de finish y ANTES de fiarse de
                // currentEntitlements: en sandbox ese iterator puede llegar vacío y el usuario
                // se quedaba Free con el sheet de éxito ya puesto (TF 2.1 b11).
                await updateSubscriptionStatus(verifiedPurchase: transaction)
                await transaction.finish()
                await scheduleTrialReminderAfterPurchase()
                let activated = ProSubscriptionActivationLogic.shouldCelebratePurchase(isProUser: isProUser)
                // Quien pasa del mensual al anual ya era Pro: sin «¡Listo! Tienes Pro», la tarjeta del plan lo dice.
                didJustSubscribe = activated && !(wasPro && rebaja != nil)
                // El token de sesión del gateway lleva el plan dentro: sin olvidarlo, la primera foto tras comprar o
                // restaurar salía con los topes de free hasta 15 min (card vv0k).
                AppAttestClient.shared.discardSessionTokenAfterPlanChange()
                if !activated {
                    alertTitle = L10n.Subscription.errorTitle
                    errorMessage = L10n.Subscription.purchaseNotActivated
                }
                // C-8: la compra acaba de nacer con su `appAccountToken`; vincularla a la cuenta
                // cuanto antes (y no en el próximo foreground) pone el derecho en la cuenta desde el
                // primer segundo. En BACKGROUND a propósito: esperarlo aquí retendría `isPurchasing`
                // y retrasaría la celebración detrás de la red del gateway — con red mala, la compra
                // parecería colgada justo después de que Apple la confirmó.
                Task { @MainActor in await AccountEntitlementService.shared.sync(force: true) }
                return true

            case .userCancelled:
                return false

            case .pending:
                return false

            @unknown default:
                return false
            }
        } catch {
            if let rebaja, Self.esErrorDeOferta(error) {
                avisarOfertaNoAplicada(rebaja.oferta, retirar: true)
                return false
            }
            // Antes salía «Transaction verification failed.» en inglés en cualquier idioma (lote 17 · B8).
            errorMessage = (error as? StoreError) == .failedVerification
                ? L10n.Subscription.verificationFailed
                : error.localizedDescription
            return false
        }
    }

    /// Compra un plan por su id. Sin el `Product` cargado no hay compra posible, salvo la simulada de QA.
    func purchase(offerID: String) async -> Bool {
        #if DEBUG
        if UITestHooks.fakePurchase {
            isPurchasing = true
            defer { isPurchasing = false }
            return completeFakePurchase()
        }
        #endif
        guard let product = products.first(where: { $0.id == offerID }) else { return false }
        return await purchase(product)
    }

    // MARK: - El aviso antes de que termine la prueba

    /// Una compra que empieza la prueba deja agendado el aviso antes del primer cobro, con la fecha REAL de Apple
    /// (`trialEndDate`, la de la transacción), venga de donde venga: hasta el lote 5 de 2.3 solo lo agendaba la oferta del
    /// final de Primeros pasos (Y23-18), y una prueba empezada en el paywall o en la oferta de prueba no avisaba. Sin
    /// permiso de avisos no se agenda ni se pide (Y23-17), y la línea de tiempo no lo promete. Se apunta como prometido
    /// solo si quedó agendado; desde ahí, `reconcileProTrialChargeReminder` lo retira al cancelar o al pasar a pago.
    private func scheduleTrialReminderAfterPurchase() async {
        guard let chargeDate = Self.trialReminderChargeDate(isInTrial: isInTrial, trialEndDate: trialEndDate) else { return }
        if await NotificationService.shared.scheduleProTrialChargeReminder(chargeDate: chargeDate) {
            UserDefaults.standard.set(true, forKey: SetupCompleteTrialOfferLogic.reminderOwedKey)
        }
    }

    /// La fecha del cobro que el aviso anuncia tras una compra, o `nil` si la compra no empezó una prueba.
    nonisolated static func trialReminderChargeDate(isInTrial: Bool, trialEndDate: Date?) -> Date? {
        guard isInTrial else { return nil }
        return trialEndDate
    }

    // MARK: - Purchase options (C-8)

    /// Opciones de compra. Emite `appAccountToken` = el `sub` de la cuenta de Yala cuando hay sesión
    /// de nube viva, para que el derecho pueda VIAJAR con la cuenta y no solo con el Apple ID: Apple
    /// firma ese UUID dentro de la transacción, así que el gateway puede atribuir la suscripción a su
    /// dueño sin confiar en el cliente (`gateway/src/sync/entitlement.ts`).
    ///
    /// Sin sesión de nube NO se emite ningún token: inventar un UUID local crearía una identidad de
    /// compra que no corresponde a ninguna cuenta y que después habría que reconciliar. Esas compras
    /// se vinculan más tarde por JWT, en el primer `sync()` con sesión.
    ///
    /// Estático para poder testear la decisión sin tocar el estado del manager. `cloudUserID` se pasa
    /// explícito (un default que leyera el singleton `@MainActor` se evaluaría en contexto
    /// `nonisolated` — error en Swift 6).
    static func purchaseOptions(cloudUserID: String?) -> Set<Product.PurchaseOption> {
        guard let cloudUserID, let uuid = UUID(uuidString: cloudUserID) else { return [] }
        return [.appAccountToken(uuid)]
    }

    // MARK: - Restore

    /// Restore previous purchases
    func restorePurchases() async {
        do {
            try await AppStore.sync()
            await updateSubscriptionStatus()
            switch ProSubscriptionActivationLogic.restoreOutcome(isProUser: isProUser) {
            case .restoredPro:
                didJustSubscribe = ProSubscriptionActivationLogic.shouldCelebratePurchase(isProUser: isProUser)
                // El token de sesión del gateway lleva el plan dentro: sin olvidarlo, la primera foto tras comprar o
                // restaurar salía con los topes de free hasta 15 min (card vv0k).
                AppAttestClient.shared.discardSessionTokenAfterPlanChange()
            case .noEntitlement:
                alertTitle = L10n.Subscription.restoreEmptyTitle
                errorMessage = L10n.Subscription.restoreEmpty
            }
        } catch {
            // Cancelar el inicio de sesión de Apple no es un error, y restaurar no es comprar: antes salía
            // «Error de compra · Solicitud cancelada» (lote 17 · B2).
            if let alert = PaywallPricingLogic.restoreFailureAlert(
                isUserCancellation: PaywallPricingLogic.isUserCancellation(error),
                message: error.localizedDescription
            ) {
                alertTitle = alert.title
                errorMessage = alert.message
            }
        }
    }

    // MARK: - Subscription Status

    /// Check current entitlements and update subscription state.
    /// `verifiedPurchase` is the Transaction StoreKit just confirmed (compra o
    /// `Transaction.updates`). Cuenta como derecho local aunque `currentEntitlements`
    /// todavía no la liste.
    func updateSubscriptionStatus(verifiedPurchase: StoreKit.Transaction? = nil) async {
        #if DEBUG
        // El override de uitest gana ANTES que los dev flags: es lo que hace que
        // `-uitest-pro` no necesite persistir nada. Sin esta rama, el `refreshSubscriptionStatus`
        // del paso 3 del bootstrap caería al early-return `.dev` de abajo y pondría
        // `isProUser = false`, deshaciendo el arg a mitad del arranque.
        if let uiTestForcedProTier {
            isProUser = uiTestForcedProTier
            applyUITestPlan()
            syncToAppGroup()
            return
        }
        // Cada rama DEV early-return DEBE syncear a App Group: el flag `isProUser`
        // queda consistente cross-process (intents, widgets). Sin esto, SiriNatural
        // en Yala Dev nunca pasa el gate Pro aunque "Simular Pro" esté ON.
        if devForceFreeTier {
            isProUser = false
            syncToAppGroup()
            return
        }
        if devForceProTier {
            isProUser = true
            syncToAppGroup()
            return
        }
        // Dev build: default to Free — Configuration.storekit provides sandbox
        // entitlements that would otherwise always grant Pro.
        // C-8: si la QA de device encendió la resolución por cuenta, el derecho de la CUENTA sí
        // cuenta aquí — sin esta rama, `debugAccountEntitlementEnabledKey` sería inalcanzable
        // (Yala Dev es la ÚNICA build donde esa key se lee, y este early-return la cortocircuitaba).
        if Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true {
            if CloudSyncFlags.accountEntitlementEnabled {
                isProUser = ProEntitlementLogic.isPro(
                    localActive: false,
                    snapshot: AccountEntitlementService.shared.cachedSnapshot,
                    sessionUserID: CloudAuthService.shared.currentUserID,
                    resolutionEnabled: true)
                syncToAppGroup()
                return
            }
            isProUser = false
            syncToAppGroup()
            return
        }
        #endif

        var entitlementFacts: [ProSubscriptionActivationLogic.TransactionFacts] = []
        var foundActive: StoreKit.Transaction?

        if let verifiedPurchase {
            let purchaseFacts = facts(from: verifiedPurchase)
            entitlementFacts.append(purchaseFacts)
            if ProSubscriptionActivationLogic.isActiveLocalEntitlement(purchaseFacts) {
                foundActive = verifiedPurchase
            }
        }

        for await result in StoreKit.Transaction.currentEntitlements {
            do {
                let transaction = try checkVerified(result)
                let txnFacts = facts(from: transaction)
                entitlementFacts.append(txnFacts)
                if ProSubscriptionActivationLogic.isActiveLocalEntitlement(txnFacts) {
                    foundActive = transaction
                }
            } catch {
                #if DEBUG
                print("StoreKitManager: Transaction verification failed: \(error)")
                #endif
            }
        }

        let nextVerified = ProSubscriptionActivationLogic.updatedLastVerified(
            entitlements: entitlementFacts,
            previous: loadLastVerified()
        )
        persistLastVerified(nextVerified)

        let localActive = ProSubscriptionActivationLogic.localActive(
            entitlements: entitlementFacts,
            lastVerified: nextVerified
        )

        activeSubscription = foundActive
        // C-8: el derecho puede venir del Apple ID de este device (`localActive`) O de la cuenta de
        // Yala. La combinación vive en `ProEntitlementLogic` — DARK mientras
        // `accountEntitlementEnabled` sea false, donde esto es idénticamente `localActive`.
        let nowProUser = ProEntitlementLogic.isPro(
            localActive: localActive,
            snapshot: AccountEntitlementService.shared.cachedSnapshot,
            sessionUserID: CloudAuthService.shared.currentUserID,
            resolutionEnabled: CloudSyncFlags.accountEntitlementEnabled)

        // Trial y fecha de expiración siguen siendo del entitlement LOCAL: son datos de la
        // suscripción de este Apple ID. Un Pro heredado de la cuenta no está "en trial" aquí.
        if let transaction = foundActive {
            isInTrial = transaction.offer?.type == .introductory
            trialEndDate = isInTrial ? transaction.expirationDate : nil
            subscriptionExpirationDate = transaction.expirationDate
            let renewal = await Self.renewal(of: transaction)
            activePlan = ProActivePlan(
                isYearly: transaction.productID == Self.proYearlyID,
                expirationDate: transaction.expirationDate,
                isTrial: isInTrial,
                willAutoRenew: renewal?.willAutoRenew,
                renewsYearly: renewal.map { $0.renewsProductID == Self.proYearlyID })
            nextChargeOfferPrice = renewal?.offerPrice.flatMap { price in
                products.first { $0.id == renewal?.renewsProductID }.map { price.formatted($0.priceFormatStyle) }
            }
            UserDefaults.standard.set(isInTrial, forKey: lastActivePlanWasTrialKey)
        } else {
            isInTrial = false
            trialEndDate = nil
            subscriptionExpirationDate = nil
            activePlan = nil
            nextChargeOfferPrice = nil
        }
        // Y23-18: el aviso antes del cobro prometido en la oferta del final se repone o se retira con la suscripción.
        await NotificationService.shared.reconcileProTrialChargeReminder(
            isTrial: isInTrial, willAutoRenew: activePlan?.willAutoRenew, chargeDate: trialEndDate)

        // Force chat FAB visible when transitioning to Pro
        let wasAlreadyPro = isProUser

        // Update Pro status
        isProUser = nowProUser
        if SessionState.shared.isProUser != isProUser {
            SessionState.shared.isProUser = isProUser
        }

        if Self.forcesChatButtonVisible(nowPro: nowProUser, wasProInMemory: wasAlreadyPro, wasProPersisted: wasProUser) {
            UserDefaults.standard.set(true, forKey: "chatFABVisible")
        }

        // Track for downgrade detection
        if isProUser {
            wasProUser = true
        }

        // Sync to App Group for widgets
        syncToAppGroup()
    }

    /// Sync subscription state to App Group for widget access
    /// Si pasar a Pro vuelve a enseñar el botón de Yala IA. Solo al pasar de verdad: el valor en memoria arranca en
    /// `false` en cada lanzamiento, así que sin mirar lo persistido (`wasProUser`, que se baja al resolver el fin de
    /// Pro) cada arranque de un Pro contaba como «pasar a Pro» y deshacía el interruptor que desde UX 2.2 · L14-12 un
    /// Pro también puede apagar. Comprar Pro sigue encendiéndolo (la decisión fue B, no C).
    nonisolated static func forcesChatButtonVisible(nowPro: Bool, wasProInMemory: Bool, wasProPersisted: Bool) -> Bool {
        nowPro && !wasProInMemory && !wasProPersisted
    }

    func syncToAppGroup() {
        guard let defaults = UserDefaults(suiteName: appGroupID) else {
            #if DEBUG
            print("StoreKitManager: Failed to access App Group")
            #endif
            return
        }
        defaults.set(isProUser, forKey: AppPreferences.Keys.isProUser)
        defaults.synchronize()
    }

    // MARK: - Trial Eligibility

    /// Check if the user is eligible for any introductory offer (free trial)
    func isEligibleForIntroOffer() async -> Bool {
        #if DEBUG
        if devForceFreeTier {
            return true
        }
        if devForceProTier {
            return false
        }
        #endif
        // Ensure products are loaded
        if products.isEmpty {
            await loadProducts()
        }
        // Check eligibility on any product in the subscription group
        guard let product = products.first,
              let subscription = product.subscription else { return false }
        return await subscription.isEligibleForIntroOffer
    }

    // MARK: - Helpers

    /// Convenience: get the monthly product
    var monthlyProduct: Product? {
        products.first { $0.id == Self.proMonthlyID }
    }

    /// Convenience: get the yearly product
    var yearlyProduct: Product? {
        products.first { $0.id == Self.proYearlyID }
    }

    /// Calculate monthly equivalent for yearly plan
    func monthlyEquivalent(for product: Product) -> String? {
        guard product.id == Self.proYearlyID else { return nil }
        let monthlyPrice = product.price / 12
        // Con el mismo formato que `displayPrice` («$2.50» junto a «$29.99»), no con el código de la divisa
        // («USD 2.50»), que es lo que daba `.currency(code:)` con el idioma del teléfono (lote 17 · B5).
        return monthlyPrice.formatted(product.priceFormatStyle)
    }

    /// Calculate savings percentage for yearly vs monthly
    var yearlySavingsPercent: Int? {
        guard let monthly = monthlyProduct, let yearly = yearlyProduct else { return nil }
        return PaywallPricingLogic.yearlySavingsPercent(monthly: monthly.price, yearly: yearly.price)
    }

    // MARK: - Plan offers & renewal (UX 2.2 · lote decidido 06)

    private func offer(for product: Product) -> ProPlanOffer {
        let intro = product.subscription?.introductoryOffer
        let days = PaywallPricingLogic.promisedTrialDays(
            hasFreeTrialOffer: intro?.paymentMode == .freeTrial,
            periodUnit: intro?.period.unit,
            periodValue: intro?.period.value ?? 0,
            isEligible: isIntroOfferEligible
        )
        var chargeDate: Date?
        if days != nil, let period = intro?.period {
            chargeDate = PaywallPricingLogic.firstChargeDate(from: .now, unit: period.unit, value: period.value)
        }
        return ProPlanOffer(
            id: product.id,
            isYearly: product.id == Self.proYearlyID,
            displayPrice: product.displayPrice,
            monthlyEquivalent: monthlyEquivalent(for: product),
            trialDays: days,
            firstChargeDate: chargeDate,
            trialIsOneMonth: days != nil && PaywallPricingLogic.trialIsOneMonth(
                periodUnit: intro?.period.unit, periodValue: intro?.period.value ?? 0)
        )
    }

    /// Si la renovación sigue encendida y a qué plan renueva (quien pasó del anual al mensual renueva al mensual).
    /// `nil` si Apple no da un estado verificado.
    private static func renewal(
        of transaction: StoreKit.Transaction
    ) async -> (willAutoRenew: Bool, renewsProductID: String, offerPrice: Decimal?)? {
        guard let status = await transaction.subscriptionStatus,
              case .verified(let renewal) = status.renewalInfo else { return nil }
        return (renewal.willAutoRenew, renewal.autoRenewPreference ?? transaction.productID,
                renewal.offer == nil ? nil : renewal.renewalPrice)
    }

    // MARK: - Private Helpers

    private func facts(from transaction: StoreKit.Transaction) -> ProSubscriptionActivationLogic.TransactionFacts {
        ProSubscriptionActivationLogic.TransactionFacts(
            productID: transaction.productID,
            productTypeIsAutoRenewable: transaction.productType == .autoRenewable,
            revocationDate: transaction.revocationDate,
            expirationDate: transaction.expirationDate,
            originalID: transaction.originalID
        )
    }

    private func loadLastVerified() -> ProSubscriptionActivationLogic.LastVerifiedLocal? {
        guard let productID = UserDefaults.standard.string(forKey: lastVerifiedProductIDKey) else {
            return nil
        }
        let expiration: Date?
        if let raw = UserDefaults.standard.object(forKey: lastVerifiedExpirationKey) as? TimeInterval {
            expiration = Date(timeIntervalSince1970: raw)
        } else {
            expiration = nil
        }
        return ProSubscriptionActivationLogic.LastVerifiedLocal(
            productID: productID,
            expirationDate: expiration,
            originalID: UserDefaults.standard.string(forKey: lastVerifiedOriginalIDKey).flatMap { UInt64($0) }
        )
    }

    private func persistLastVerified(_ last: ProSubscriptionActivationLogic.LastVerifiedLocal?) {
        if let last {
            UserDefaults.standard.set(last.productID, forKey: lastVerifiedProductIDKey)
            if let expiration = last.expirationDate {
                UserDefaults.standard.set(expiration.timeIntervalSince1970, forKey: lastVerifiedExpirationKey)
            } else {
                UserDefaults.standard.removeObject(forKey: lastVerifiedExpirationKey)
            }
            if let originalID = last.originalID {
                UserDefaults.standard.set(String(originalID), forKey: lastVerifiedOriginalIDKey)
            } else {
                UserDefaults.standard.removeObject(forKey: lastVerifiedOriginalIDKey)
            }
        } else {
            UserDefaults.standard.removeObject(forKey: lastVerifiedProductIDKey)
            UserDefaults.standard.removeObject(forKey: lastVerifiedExpirationKey)
            UserDefaults.standard.removeObject(forKey: lastVerifiedOriginalIDKey)
        }
    }

    private nonisolated func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let safe):
            return safe
        }
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await result in StoreKit.Transaction.updates {
                guard let self else { return }
                do {
                    let transaction = try self.checkVerified(result)
                    await self.updateSubscriptionStatus(verifiedPurchase: transaction)
                    await transaction.finish()
                    await self.celebrateRedemptionIfActivated()
                } catch {
                    #if DEBUG
                    print("StoreKitManager: Transaction update verification failed: \(error)")
                    #endif
                }
            }
        }
    }

    // MARK: - Dev Reset

    #if DEBUG
    /// Resets all subscription state for development testing.
    /// Only works with the `.dev` bundle — production bundle is rejected.
    /// After calling this, the app behaves as a new free user until restart.
    func resetForDevelopment() {
        guard Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true else {
            print("StoreKitManager: resetForDevelopment rejected — not dev bundle")
            return
        }

        // Stop transaction listener to prevent re-activation
        transactionListener?.cancel()
        transactionListener = nil

        // Clear all subscription state
        isProUser = false
        isInTrial = false
        activeSubscription = nil
        trialEndDate = nil
        subscriptionExpirationDate = nil
        wasProUser = false
        persistLastVerified(nil)
        didJustSubscribe = false
        devForceFreeTier = true
        devForceProTier = false
        UserDefaults.standard.set(true, forKey: Self.devForceFreeTierKey)
        UserDefaults.standard.removeObject(forKey: Self.devForceProTierKey)

        // Sync cleared state to app group
        syncToAppGroup()

        print("StoreKitManager: Dev reset complete — forced free tier (persisted)")
    }

    /// Toggles forced Pro tier for development testing.
    /// Mutually exclusive with devForceFreeTier.
    func toggleDevProTier() {
        guard Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true else { return }

        devForceProTier.toggle()
        if devForceProTier {
            devForceFreeTier = false
            UserDefaults.standard.removeObject(forKey: Self.devForceFreeTierKey)
            isProUser = true
            wasProUser = true
            UserDefaults.standard.set(true, forKey: "chatFABVisible")
        } else {
            devForceFreeTier = true
            UserDefaults.standard.set(true, forKey: Self.devForceFreeTierKey)
            isProUser = false
        }
        UserDefaults.standard.set(devForceProTier, forKey: Self.devForceProTierKey)
        syncToAppGroup()
        print("StoreKitManager: Dev Pro tier \(devForceProTier ? "ON" : "OFF") (persisted)")
    }

    /// Aplica el estado Pro de `-uitest-pro` **sin persistir absolutamente nada**, y borra el
    /// rastro que el camino anterior dejaba. Lo llama SOLO `AppBootstrapper.applyUITestHooksEarly`.
    ///
    /// Antes esto era `toggleDevProTier()`, y ese atajo —reusar el toggle de "Simular Pro" del
    /// Perfil— es lo que convertía un seam de QA en estado GLOBAL: el toggle persiste
    /// `dev.forceProTier` en `UserDefaults.standard`, el `init` de arriba lo relee, y el host de
    /// unit tests comparte bundle (`…yala.dev`) con el de los XCUITest ⇒ **correr los XCUITest y
    /// después los unitarios dejaba `FeatureGateService.shared.isProUser == true` y ponía en rojo
    /// a `ProUpsellServiceOneShotTests`, sin que nadie hubiera tocado nada de Pro.** El wipe de
    /// SwiftData no limpia `UserDefaults`, y el bloque de `-uitest-reset` limpia al ARRANQUE de la
    /// siguiente corrida uitest — lo cual no protege a un target que corre DESPUÉS.
    ///
    /// De ahí las dos mitades:
    /// 1. **efímero** — `uiTestForcedProTier` vive en el proceso y muere con él;
    /// 2. **purga** — se borran las cuatro keys que el toggle escribía. No es limpieza de cinturón:
    ///    cura los simuladores YA contaminados (nada más las borraría) y garantiza que tras
    ///    cualquier launch uitest el disco quede como si `-uitest-pro` no existiera. `wasProUser`
    ///    importa más de lo que parece: sucia hace `justDowngraded == true` en el siguiente launch
    ///    SIN el arg, y `checkForDowngrade` llega a `resetProThemeIfNeeded` (y, desde UX 2.2 · L16-11, la
    ///    hoja de fin de Pro devuelve el icono del sistema). `chatFABVisible` se borra en vez de escribirse a
    ///    `true` porque `true` YA es su default en `AppPreferences` — mismo efecto, cero rastro.
    ///
    /// Sin guard de bundle `.dev`, al revés que el toggle: este método no es la preferencia de dev,
    /// es el seam de test, y solo se alcanza bajo `-uitest` dentro de `#if DEBUG`.
    func applyUITestProTier(_ forced: Bool) {
        uiTestForcedProTier = forced
        isProUser = forced

        devForceProTier = false
        devForceFreeTier = false
        UserDefaults.standard.removeObject(forKey: Self.devForceProTierKey)
        UserDefaults.standard.removeObject(forKey: Self.devForceFreeTierKey)
        UserDefaults.standard.removeObject(forKey: wasProUserKey)
        UserDefaults.standard.removeObject(forKey: "chatFABVisible")

        // El gate Pro de QuickExpenseIntent lee el App Group, no `isProUser` — sin esto los
        // intents verían el estado del launch anterior (paridad con el toggle que sustituye).
        syncToAppGroup()
        print("StoreKitManager: uitest Pro tier \(forced ? "ON" : "OFF") (efímero, sin persistir)")
    }

    /// Precios de mentira para las hojas de compra bajo `-uitest-fake-prices`: en `xcodebuild test` y en un
    /// `simctl launch` la App Store de pruebas no devuelve nada, y sin precios no hay planes que pintar ni probar.
    /// Los de `Configuration.storekit` (4,99 / 29,99, un mes gratis).
    static func fakeOffers(trialAvailable: Bool) -> [ProPlanOffer] {
        let charge = trialAvailable ? Calendar.current.date(byAdding: .month, value: 1, to: .now) : nil
        return [
            ProPlanOffer(id: proYearlyID, isYearly: true, displayPrice: "$29.99", monthlyEquivalent: "$2.50",
                         trialDays: trialAvailable ? 30 : nil, firstChargeDate: charge, trialIsOneMonth: trialAvailable),
            ProPlanOffer(id: proMonthlyID, isYearly: false, displayPrice: "$4.99", monthlyEquivalent: nil,
                         trialDays: trialAvailable ? 30 : nil, firstChargeDate: charge, trialIsOneMonth: trialAvailable),
        ]
    }

    /// `-uitest-fake-purchase`: la compra «sale bien» sin StoreKit y deja Pro encendido en este proceso, como
    /// `-uitest-pro`. En Yala Dev una compra de verdad no activa Pro (el early-return `.dev` de arriba), así que sin
    /// esto no hay forma de probar lo que pasa DESPUÉS de comprar (L17-9).
    private func completeFakePurchase() -> Bool {
        applyUITestProTier(true)
        applyUITestPlan()
        if !SessionState.shared.isProUser { SessionState.shared.isProUser = true }
        didJustSubscribe = ProSubscriptionActivationLogic.shouldCelebratePurchase(isProUser: isProUser)
        return true
    }

    /// El plan que fingen `-uitest-pro-trial-days <n>` y `-uitest-pro-plan <yearly|monthly|yearly-off>` (L17-1, L17-7,
    /// L17-8). Solo con Pro forzado; sin esos argumentos, Pro sin plan (como el Pro que viene de la cuenta).
    private func applyUITestPlan() {
        guard isProUser else {
            isInTrial = false
            trialEndDate = nil
            activePlan = nil
            return
        }
        if let days = UITestHooks.proTrialDays {
            // Mediodía del día N: `trialDaysRemaining` cuenta días de CALENDARIO, así que «ahora + N días + 2 h» daba
            // N + 1 a partir de las 22:00 (el XCUITest del banner salía rojo de noche).
            let calendar = Calendar.current
            let end = calendar.date(byAdding: .hour, value: days * 24 + 12, to: calendar.startOfDay(for: .now))
            isInTrial = true
            trialEndDate = end
            activePlan = ProActivePlan(isYearly: true, expirationDate: end, isTrial: true, willAutoRenew: true)
        } else if let plan = UITestHooks.proPlan {
            let end = Calendar.current.date(byAdding: .day, value: 30, to: .now)
            isInTrial = false
            trialEndDate = nil
            activePlan = ProActivePlan(isYearly: plan != "monthly", expirationDate: end, isTrial: false,
                                       willAutoRenew: plan != "yearly-off")
        } else {
            activePlan = nil
        }
    }
    #endif
}

// MARK: - Errors

enum StoreError: LocalizedError {
    case failedVerification

    var errorDescription: String? {
        switch self {
        case .failedVerification:
            // `NSLocalizedString` y no `L10n`: este tipo no es del main actor. Quien lo pinta (`purchase`) usa
            // `L10n` para respetar el idioma elegido dentro de la app.
            return NSLocalizedString("subscription.error.verificationFailed", comment: "")
        }
    }
}
