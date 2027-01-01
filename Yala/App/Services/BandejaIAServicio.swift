//
//  BandejaIAServicio.swift
//  Yala
//
//  Capa de IA liviana de la Bandeja (2.3.1): el cableado de `BandejaIALogica`. Lo llaman, DESPUÉS de guardar sus
//  borradores para no retrasar su llegada, Apple Pay (`ApplePayDraftService`), el aviso del banco
//  (`BankNoticeDraftService`) y el correo del banco (`BankEmailDraftService`). Una llamada por cargo, en serie.
//
//  Solo rellena lo que siga vacío y la descripción solo si la persona no la tocó; lo que pone lleva la marca «Sugerido
//  por Yala IA» (`AvisoBancoSugeridos`). La pareja con un planificado no toca el borrador: se apunta en
//  `BandejaIAParejas` y la Bandeja la convierte en «¿Es tu pago X?».
//
//  Sin interruptor (`BandejaIAInterruptor`), sin red o con la IA caída, no pasa nada: siguen las reglas de siempre.
//  Sin el permiso de IA aceptado con su texto vigente (`AIConsentRevision.hasCurrentProcessingConsent`, decisión de
//  Jürgen del 3-dic-2026, como la sugerencia de Apple Pay) no sale nada a la IA por ningún camino: el borrador se queda
//  con la lectura local, sin emparejar ni sugerir.
//

import Foundation
import OpenAI
import SwiftData

@MainActor
enum BandejaIAServicio {

    /// Un borrador recién guardado que puede pasar por la capa.
    struct Pendiente {
        let draft: InboxDraft
        let via: BandejaIALogica.Via
        /// El comercio tal como llegó (la descripción antes de limpiarla).
        let comercio: String
        /// La moneda que dijo la fuente (`nil` con un `$` suelto: manda la de la cuenta).
        let divisa: String?
        /// La tarjeta de Wallet, o el banco y los últimos 4 del aviso o del correo.
        let medioDePago: String?
    }

    /// Lo que contesta la IA a una petición. Sustituible en los tests y, en XCUITest, por `BandejaIAUITestRespuesta`.
    static var transporte: @MainActor (BandejaIALogica.Cargo, BandejaIALogica.Peticion) async throws
        -> BandejaIALogica.Respuesta = { cargo, peticion in
            #if DEBUG
            if UITestHooks.bandejaIAFake { return BandejaIAUITestRespuesta.responder(cargo, peticion) }
            #endif
            return try await pedir(peticion)
        }

    /// ¿Aceptó la persona el permiso de IA con el texto vigente? Sustituible en los tests (mismo nombre y misma lectura
    /// que `ApplePayIASugerencia.permisoIA`).
    static var permisoIA: @MainActor () -> Bool = { AIConsentRevision.hasCurrentProcessingConsent() }

    /// ¿Toma la capa estos borradores? Con el interruptor apagado devuelve `false` y quien llama sigue con lo de antes.
    /// Sin el permiso de IA los toma y no hace nada (`true`): así Apple Pay tampoco cae en la sugerencia de 2.3, que
    /// también habla con la IA. El borrador se queda con la lectura local.
    @discardableResult
    static func lanzar(_ pendientes: [Pendiente], context: ModelContext) -> Bool {
        guard BandejaIAInterruptor.encendida else { return false }
        guard !pendientes.isEmpty, permisoIA() else { return true }
        let previa = ultimaTanda
        ultimaTanda = Task { @MainActor in
            // En serie también entre tandas: dos llegadas seguidas no piden a la vez por el mismo planificado.
            await previa?.value
            await ordenar(pendientes, context: context)
        }
        return true
    }

    /// Dónde se apuntan las parejas: el de la Bandeja (`InboxViewModel.distinctDefaults`). Los tests pasan uno aislado.
    static var almacen: UserDefaults = .standard

    /// La última tanda lanzada. Los tests la esperan; producción no la mira.
    private(set) static var ultimaTanda: Task<Void, Never>?

    /// Ordena los borradores uno a uno. `true` si cambió algo (la Bandeja se recarga).
    @discardableResult
    static func ordenar(_ pendientes: [Pendiente], context: ModelContext, now: Date = .now) async -> Bool {
        var cambio = false
        for pendiente in pendientes where await ordenar(pendiente, context: context, now: now) { cambio = true }
        if cambio { SessionState.shared.incrementDataVersion() }
        return cambio
    }

    /// Un cargo: pide, valida y aplica. `true` si cambió el borrador o apuntó una pareja.
    static func ordenar(_ p: Pendiente, context: ModelContext, now: Date = .now) async -> Bool {
        // El permiso se vuelve a mirar aquí: entre la llegada y la llamada la persona pudo retirarlo.
        guard permisoIA() else { return false }
        guard !p.draft.isDeleted, p.draft.modelContext != nil, p.draft.status == .pending,
              let amount = p.draft.amount else { return false }

        let cargo = BandejaIALogica.Cargo(
            via: p.via, comercio: p.comercio, importe: amount, divisa: p.divisa ?? p.draft.cachedCurrencyCode,
            fecha: p.draft.date ?? p.draft.createdAt, medioDePago: p.medioDePago)
        let accounts = DraftBuilder.fetchActiveAccounts(context: context)
        let candidatas = candidatas(for: p.draft, accounts: accounts, context: context)
        guard BandejaIALogica.pideIA(
            encendida: true, via: p.via, comercio: p.comercio, hayCandidatas: !candidatas.isEmpty) else { return false }

        let nombres = DraftBuilder.fetchVisibleSubcategoryNames(context: context)
        let cuentasCandidatas = DraftBuilder.cuentaSolaCandidates(in: accounts)
        let peticion = BandejaIALogica.peticion(
            cargo: cargo, subcategoriasGasto: nombres.expense, subcategoriasIngreso: nombres.income,
            cuentas: CuentaSolaAlLeerPeticion.cuentas(from: cuentasCandidatas, envio: .nombres), candidatas: candidatas)

        let respuesta: BandejaIALogica.Respuesta
        do {
            respuesta = try await transporte(cargo, peticion)
        } catch {
            #if DEBUG
            print("BandejaIAServicio: Error: \(error)")
            #endif
            return false
        }
        let r = BandejaIALogica.resultado(
            respuesta, subcategorias: nombres.expense + nombres.income, cuentas: cuentasCandidatas.map(\.name),
            candidatas: candidatas)

        // Mientras la IA contestaba, la persona pudo aprobar, descartar o rellenar el borrador.
        guard !p.draft.isDeleted, p.draft.modelContext != nil, p.draft.status == .pending else { return false }
        let draftKey = BandejaIAParejas.clave(of: p.draft)
        let cambioBorrador = aplicar(r, a: p, cargo: cargo, accounts: accounts, cuentas: cuentasCandidatas, context: context)
        if let pareja = r.pareja {
            BandejaIAParejas.apuntar(draftKey: draftKey, paymentID: pareja, almacen)
        }
        return cambioBorrador || r.pareja != nil
    }

    // MARK: - Aplicar

    private static func aplicar(
        _ r: BandejaIALogica.Resultado, a p: Pendiente, cargo: BandejaIALogica.Cargo, accounts: [Account],
        cuentas: [CuentaSolaAlLeer.Cuenta], context: ModelContext
    ) -> Bool {
        let draft = p.draft
        let antes = (draft.note, draft.subcategory, draft.confidenceSubcategory, draft.account, draft.cachedCurrencyCode,
                     draft.needsUserInput)
        var marca = AvisoBancoSugeridos.Marca()
        var cambio = false

        if let nota = BandejaIALogica.nota(actual: draft.note, comercioQueLlego: p.comercio, limpio: r.nombreLimpio) {
            draft.note = nota
            cambio = true
        }
        // La categoría: el correo ya la propuso su lectura; aquí, solo si sigue vacía, como en el correo. La de una
        // devolución está vacía a propósito: la pone su gasto.
        if draft.subcategory == nil, !draft.tieneGastoApuntado,
           AvisoBancoIALogica.usaCategoriaDeIA(
               historialDio: false, iaCategoria: r.subcategoria, iaConfianza: r.confianzaSubcategoria),
           let hint = r.subcategoria,
           let sub = DraftBuilder.matchSubcategoryByHint(hint: hint, isExpense: cargo.importe < 0, context: context) {
            draft.subcategory = sub
            draft.confidenceSubcategory = r.confianzaSubcategoria
            marca.categoria = sub.shortcutID.uuidString
            cambio = true
        }
        // La cuenta: solo si el medio de pago la nombra (una palabra de su nombre escrita en él) y la IA se fía.
        if draft.account == nil, p.via != .correoBanco, r.confianzaCuenta >= BandejaIALogica.confianzaMinima,
           let id = CuentaSolaAlLeer.cuentaDeIA(r.cuenta, payment: p.medioDePago, among: cuentas),
           let account = DraftBuilder.routedAccount(id, currency: cargo.divisa, in: accounts) {
            draft.account = account
            draft.cachedCurrencyCode = account.currencyCode
            marca.cuenta = account.shortcutID.uuidString
            cambio = true
        }
        guard cambio else { return false }
        draft.needsUserInput = DraftBuilder.computeNeedsUserInput(
            hasAmount: draft.amount != nil, hasAccount: draft.account != nil, hasSubcategory: draft.subcategory != nil)
        do {
            SaveBreadcrumb.willSave("BandejaIAServicio.aplicar")
            try context.save()
            SaveBreadcrumb.didSave("BandejaIAServicio.aplicar")
        } catch {
            #if DEBUG
            print("BandejaIAServicio: Error saving: \(error)")
            #endif
            // El contexto es compartido: se deshace SOLO lo de aquí, sin `rollback`.
            (draft.note, draft.subcategory, draft.confidenceSubcategory, draft.account, draft.cachedCurrencyCode,
             draft.needsUserInput) = antes
            return false
        }
        if marca.cuenta != nil || marca.categoria != nil {
            AvisoBancoSugeridos.apuntar(marca, createdAt: draft.createdAt)
        }
        return true
    }

    // MARK: - Candidatas

    /// Los planificados que pueden ser este cargo, con el emparejador de siempre. Una lectura que falla no manda ninguno.
    static func candidatas(for draft: InboxDraft, accounts: [Account], context: ModelContext) -> [BandejaIALogica.Candidata] {
        guard let consumption = InboxArrivalJoin.consumption(of: draft) else { return [] }
        let pending: [InboxDraft]
        do {
            let raw = DraftStatus.pending.rawValue
            pending = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> { $0.statusRaw == raw }))
        } catch {
            #if DEBUG
            print("BandejaIAServicio: Error: \(error)")
            #endif
            return []
        }
        var targets = InboxPlannedTargets(pending: pending, context: context)
        let nombres = Dictionary(accounts.map { ($0.shortcutID, $0.name) }, uniquingKeysWith: { first, _ in first })
        return BandejaIALogica.candidatas(
            para: BandejaPlanificadoMatchLogic.Arrival(consumption), entre: targets.all().map(\.planned),
            nombreCuenta: { nombres[$0] }, rates: InboxArrivalJoin.appRates())
    }

    // MARK: - Red

    enum BandejaIAError: Error { case sinRespuesta }

    /// La llamada al gateway (`inbox.enrich`). Modelo y formato los decide la fila del gateway (`managed`, JSON estricto).
    static func pedir(_ peticion: BandejaIALogica.Peticion) async throws -> BandejaIALogica.Respuesta {
        let client = try await ProxyClientFactory.makeOpenAI(task: .inboxEnrich)
        let query = ChatQuery(
            messages: [
                .system(.init(content: .textContent(peticion.sistema))),
                .user(.init(content: .string(peticion.usuario))),
            ],
            model: .gpt4_1_mini,
            responseFormat: .jsonObject,
            temperature: 0
        )
        let result = try await client.chats(query: query)
        guard let content = result.choices.first?.message.content else { throw BandejaIAError.sinRespuesta }
        return try JSONDecoder().decode(BandejaIALogica.Respuesta.self, from: Data(content.utf8))
    }
}

#if DEBUG
/// La respuesta de la IA en XCUITest (`-uitest-bandeja-ia`), sin red: el nombre limpio de una tabla corta y la pareja de
/// importe más parecido (hasta 25 %), como haría el modelo con el caso de Apple One e iCloud. Lo que se hace con ella es
/// lo de producción.
@MainActor
enum BandejaIAUITestRespuesta {
    static func responder(_ cargo: BandejaIALogica.Cargo, _ peticion: BandejaIALogica.Peticion) -> BandejaIALogica.Respuesta {
        let upper = cargo.comercio.uppercased()
        let nombre = upper.contains("APPLE") ? "Apple" : cargo.comercio
        let mejor = peticion.candidatas
            .map { ($0, abs(abs(cargo.importe) - abs($0.importe)) / max(abs($0.importe), 0.01)) }
            .filter { $0.1 <= 0.25 }
            .min { $0.1 < $1.1 }
        return BandejaIALogica.Respuesta(
            merchantName: nombre, match: mejor?.0.id, matchConfidence: mejor == nil ? 0 : 0.9)
    }
}
#endif
