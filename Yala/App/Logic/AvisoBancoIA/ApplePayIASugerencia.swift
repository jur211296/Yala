//
//  ApplePayIASugerencia.swift
//  Yala
//
//  Apple Pay con Pro (2.3, aviso-banco-push; decisión de Jürgen del 27-nov): si el historial del comercio no da la
//  categoría o la tarjeta no decide la cuenta, una llamada a la IA por gasto propone una de las de la persona. Es la
//  misma lectura que la voz y Siri (`text.parse`, por el proxy de siempre, con su registro de uso y coste), con la lista
//  de subcategorías y de cuentas (solo nombres, clase y divisa).
//
//  Corre DESPUÉS de guardar el borrador, para no retrasar su llegada a la Bandeja, y solo rellena lo que siga vacío: si
//  la persona ya eligió cuenta o categoría, no se toca. Lo que pone lleva la marca «Sugerido por Yala IA».
//
//  Sin el permiso de IA aceptado en su texto vigente no sale nada del teléfono (lote Legal y privacidad 2.3.1): hasta
//  entonces solo miraba Pro y mandaba importe, comercio y tarjeta aunque la persona no hubiera aceptado.
//

import Foundation
import SwiftData

@MainActor
enum ApplePayIASugerencia {

    struct Pendiente {
        let draft: InboxDraft
        let tarjeta: String?
        let comercio: String
        let importe: String
    }

    /// ¿Aceptó la persona el permiso de IA con el texto vigente? Sustituible en los tests.
    static var permisoIA: @MainActor () -> Bool = { AIConsentRevision.hasCurrentProcessingConsent() }

    /// La lectura de la frase (`text.parse`, por el proxy). Sustituible en los tests para contar las llamadas sin red.
    static var leer: @MainActor (
        _ frase: String, _ subcategorias: [String], _ moneda: ParserCurrencyContext, _ cuentas: [CuentaSolaAlLeerPeticion.Cuenta]
    ) async throws -> [ParsedTransaction] = { frase, subcategorias, moneda, cuentas in
        try await TranscriptionParserService.shared.parseMultiple(
            text: frase, expenseSubcategories: subcategorias, incomeSubcategories: [], currency: moneda, accounts: cuentas)
    }

    /// Sin red en los tests de interfaz, solo con Pro y solo con el permiso de IA. Una tarea por tanda, en serie: un
    /// gasto por llamada.
    static func lanzar(_ pendientes: [Pendiente], context: ModelContext) {
        guard !pendientes.isEmpty, !UITestHooks.isActive, FeatureGateService.shared.isProUser, permisoIA() else { return }
        Task { @MainActor in
            var cambio = false
            for pendiente in pendientes where await sugerir(pendiente, context: context) { cambio = true }
            if cambio { SessionState.shared.incrementDataVersion() }
        }
    }

    /// Pide la propuesta y la pone si sigue haciendo falta. `true` si cambió el borrador.
    static func sugerir(_ p: Pendiente, context: ModelContext) async -> Bool {
        // El permiso se vuelve a mirar aquí: entre la llegada y la llamada la persona pudo retirarlo.
        guard AvisoBancoIALogica.applePayPideIA(
            esPro: true, permisoIA: permisoIA(), tieneCuenta: p.draft.account != nil,
            tieneCategoria: p.draft.subcategory != nil, tieneComercio: !p.comercio.isEmpty) else { return false }

        let nombres = DraftBuilder.fetchVisibleSubcategoryNames(context: context)
        let accounts = DraftBuilder.fetchActiveAccounts(context: context)
        let candidatas = DraftBuilder.cuentaSolaCandidates(in: accounts)
        let mainCurrency = p.draft.cachedCurrencyCode ?? CurrencyDefaults.currentPreferred
        let parsed: ParsedTransaction
        do {
            let lista = try await leer(
                AvisoBancoIALogica.applePayFrase(importe: p.importe, comercio: p.comercio, tarjeta: p.tarjeta),
                nombres.expense,
                ParserCurrencyContext.load(mainCurrency: mainCurrency, context: context),
                CuentaSolaAlLeerPeticion.cuentas(from: candidatas, envio: .nombres))
            guard let first = lista.first else { return false }
            parsed = first
        } catch {
            #if DEBUG
            print("ApplePayIASugerencia: Error: \(error)")
            #endif
            return false
        }

        // Mientras la IA contestaba, la persona pudo aprobar, descartar o rellenar el borrador.
        guard !p.draft.isDeleted, p.draft.status == .pending else { return false }
        var marca = AvisoBancoSugeridos.Marca()
        // Lo de antes, para deshacer SOLO lo de aquí si el guardado falla (el contexto es compartido: sin `rollback`).
        let antes = (p.draft.subcategory, p.draft.confidenceSubcategory, p.draft.account, p.draft.cachedCurrencyCode, p.draft.needsUserInput)

        if p.draft.subcategory == nil,
           AvisoBancoIALogica.usaCategoriaDeIA(
               historialDio: false, iaCategoria: parsed.subcategoryHint, iaConfianza: parsed.confidence.subcategory),
           let hint = parsed.subcategoryHint,
           let sub = DraftBuilder.matchSubcategoryByHint(hint: hint, isExpense: true, context: context) {
            p.draft.subcategory = sub
            p.draft.confidenceSubcategory = parsed.confidence.subcategory
            marca.categoria = sub.shortcutID.uuidString
        }
        // La cuenta solo si la propone por la tarjeta: sin el nombre de la tarjeta no hay de dónde sacarla.
        if p.draft.account == nil,
           let id = CuentaSolaAlLeer.cuentaDeIA(parsed.accountHint, payment: p.tarjeta, among: candidatas),
           let account = DraftBuilder.routedAccount(id, currency: p.draft.cachedCurrencyCode, in: accounts) {
            p.draft.account = account
            p.draft.cachedCurrencyCode = account.currencyCode
            marca.cuenta = account.shortcutID.uuidString
        }
        guard marca.cuenta != nil || marca.categoria != nil else { return false }
        p.draft.needsUserInput = DraftBuilder.computeNeedsUserInput(
            hasAmount: true, hasAccount: p.draft.account != nil, hasSubcategory: p.draft.subcategory != nil)
        do {
            SaveBreadcrumb.willSave("ApplePayIASugerencia.sugerir")
            try context.save()
            SaveBreadcrumb.didSave("ApplePayIASugerencia.sugerir")
        } catch {
            #if DEBUG
            print("ApplePayIASugerencia: Error saving: \(error)")
            #endif
            (p.draft.subcategory, p.draft.confidenceSubcategory, p.draft.account, p.draft.cachedCurrencyCode, p.draft.needsUserInput) = antes
            return false
        }
        AvisoBancoSugeridos.apuntar(marca, createdAt: p.draft.createdAt)
        return true
    }
}
