//
//  LiveActivities24ApplePay.swift
//  Yala
//
//  La tarjeta de Apple Pay (recibo A1): «Registramos tu gasto», el monto, comercio · tarjeta y la cuenta y la categoría
//  sugeridas, con «Editar» (abre ese gasto en la Bandeja) y «Guardar» (lo guarda con la sugerencia sin abrir Yala).
//
//  ## De dónde sale la sugerencia
//
//  El intent de Apple Pay corre en el proceso de la app. Si la app ya arrancó (suspendida), el pago se convierte en
//  borrador en el acto con el contexto de la app y la tarjeta enseña SU cuenta y SU categoría. Si iOS la había cerrado,
//  no se abre SwiftData (ticket `applepay-shortcut-warm-launch-empty-data`): la tarjeta lee la última sugerencia que la
//  app apuntó para ese comercio y esa tarjeta (`ApplePaySugerenciasTarjeta`), y «Guardar» deja un pedido en el App Group
//  con lo que se enseñó. Al abrir Yala, `ApplePayDraftService.processPending` crea el borrador con eso y lo aprueba.
//

import ActivityKit
import Foundation
import SwiftData

// MARK: - Lo que la tarjeta recuerda (App Group)

/// Lo que se enseñó en la tarjeta de un pago: hace falta para cambiarla y para que «Guardar» guarde eso mismo.
nonisolated struct ApplePayTarjetaDatos: Codable, Equatable, Sendable {
    var referencia: String
    var monto: String?
    var comercio: String
    var tarjeta: String?
    var cuentaID: String?
    var cuentaNombre: String?
    var subcategoriaID: String?
    var subcategoriaNombre: String?
    /// `ClaveBorrador` del borrador, si ya existe.
    var clave: String?
    var creadaEn: Double
}

/// Las sugerencias por comercio y tarjeta, apuntadas por la app al crear un borrador de Apple Pay completo.
nonisolated struct ApplePaySugerencia: Codable, Equatable, Sendable {
    var cuentaID: String
    var cuentaNombre: String
    var subcategoriaID: String
    var subcategoriaNombre: String
    var comercio: String
    var tarjeta: String?
    var apuntadaEn: Double
}

nonisolated enum ApplePaySugerenciasTarjeta {
    static let key = "liveActivities24.applePay.sugerencias"
    static let limite = 100

    static func clave(comercio: String, tarjeta: String?) -> String {
        let c = comercio.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let t = (tarjeta ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return c + "|" + t
    }

    static func todas(defaults: UserDefaults?) -> [String: ApplePaySugerencia] {
        guard let data = defaults?.data(forKey: key) else { return [:] }
        do {
            return try JSONDecoder().decode([String: ApplePaySugerencia].self, from: data)
        } catch {
            #if DEBUG
            print("ApplePaySugerenciasTarjeta: Error leyendo: \(error)")
            #endif
            return [:]
        }
    }

    static func leer(comercio: String, tarjeta: String?, defaults: UserDefaults?) -> ApplePaySugerencia? {
        let mapa = todas(defaults: defaults)
        return mapa[clave(comercio: comercio, tarjeta: tarjeta)] ?? (tarjeta == nil ? nil : mapa[clave(comercio: comercio, tarjeta: nil)])
    }

    static func escribir(_ mapa: [String: ApplePaySugerencia], defaults: UserDefaults?) {
        var recortado = mapa
        if recortado.count > limite {
            for vieja in recortado.sorted(by: { $0.value.apuntadaEn < $1.value.apuntadaEn }).prefix(recortado.count - limite) {
                recortado.removeValue(forKey: vieja.key)
            }
        }
        do {
            defaults?.set(try JSONEncoder().encode(recortado), forKey: key)
        } catch {
            #if DEBUG
            print("ApplePaySugerenciasTarjeta: Error escribiendo: \(error)")
            #endif
        }
    }

    static func apuntar(_ sugerencia: ApplePaySugerencia, defaults: UserDefaults?) {
        var mapa = todas(defaults: defaults)
        mapa[clave(comercio: sugerencia.comercio, tarjeta: sugerencia.tarjeta)] = sugerencia
        if sugerencia.tarjeta != nil {
            mapa[clave(comercio: sugerencia.comercio, tarjeta: nil)] = sugerencia
        }
        escribir(mapa, defaults: defaults)
    }
}

/// Los pedidos de la tarjeta que esperan a que la app abra: «Guardar» con la sugerencia enseñada y «Deshacer» de algo
/// ya guardado.
nonisolated enum ApplePayPedidosTarjeta {
    static let keyDatos = "liveActivities24.applePay.datos"
    static let keyGuardar = "liveActivities24.applePay.guardar"
    static let keyDeshacer = "liveActivities24.applePay.deshacer"
    /// Un pedido más viejo que esto no se cumple: la persona ya no se acuerda de esa tarjeta.
    static let caducidad: TimeInterval = 7 * 24 * 3600

    static func datos(_ referencia: String, defaults: UserDefaults?) -> ApplePayTarjetaDatos? {
        leerDatos(defaults)[referencia.lowercased()]
    }

    static func guardarDatos(_ datos: ApplePayTarjetaDatos, defaults: UserDefaults?) {
        var mapa = leerDatos(defaults)
        mapa[datos.referencia.lowercased()] = datos
        let ahora = Date.now.timeIntervalSince1970
        mapa = mapa.filter { ahora - $0.value.creadaEn < caducidad }
        do {
            defaults?.set(try JSONEncoder().encode(mapa), forKey: keyDatos)
        } catch {
            #if DEBUG
            print("ApplePayPedidosTarjeta: Error escribiendo: \(error)")
            #endif
        }
    }

    private static func leerDatos(_ defaults: UserDefaults?) -> [String: ApplePayTarjetaDatos] {
        guard let data = defaults?.data(forKey: keyDatos) else { return [:] }
        do {
            return try JSONDecoder().decode([String: ApplePayTarjetaDatos].self, from: data)
        } catch {
            #if DEBUG
            print("ApplePayPedidosTarjeta: Error leyendo: \(error)")
            #endif
            return [:]
        }
    }

    static func pedidosGuardar(defaults: UserDefaults?) -> Set<String> {
        Set(defaults?.stringArray(forKey: keyGuardar) ?? [])
    }

    static func pedirGuardar(_ referencia: String, defaults: UserDefaults?) {
        var pedidos = pedidosGuardar(defaults: defaults)
        pedidos.insert(referencia.lowercased())
        defaults?.set(Array(pedidos).sorted(), forKey: keyGuardar)
    }

    /// Quita el pedido de guardar. Devuelve si estaba (el «Deshacer» llegó antes de que la app lo cumpliera).
    @discardableResult
    static func retirarGuardar(_ referencia: String, defaults: UserDefaults?) -> Bool {
        var pedidos = pedidosGuardar(defaults: defaults)
        let estaba = pedidos.remove(referencia.lowercased()) != nil
        defaults?.set(Array(pedidos).sorted(), forKey: keyGuardar)
        return estaba
    }

    static func pedidosDeshacer(defaults: UserDefaults?) -> Set<String> {
        Set(defaults?.stringArray(forKey: keyDeshacer) ?? [])
    }

    static func pedirDeshacer(_ referencia: String, defaults: UserDefaults?) {
        var pedidos = pedidosDeshacer(defaults: defaults)
        pedidos.insert(referencia.lowercased())
        defaults?.set(Array(pedidos).sorted(), forKey: keyDeshacer)
    }

    static func retirarDeshacer(_ referencias: Set<String>, defaults: UserDefaults?) {
        let quedan = pedidosDeshacer(defaults: defaults).subtracting(referencias)
        defaults?.set(Array(quedan).sorted(), forKey: keyDeshacer)
    }
}

// MARK: - La tarjeta

@MainActor
enum LiveActivities24ApplePay {
    nonisolated static var defaults: UserDefaults? { ApplePayPendingStore.appGroupDefaults }

    /// El estado de la tarjeta en cada fase. Puro salvo los textos.
    static func estado(_ datos: ApplePayTarjetaDatos, fase: LiveActivities24Logica.FaseApplePay) -> TarjetaVivaEstado {
        typealias T = LiveActivities24Texto
        let botones = LiveActivities24Logica.botonesApplePay(
            tieneMonto: datos.monto != nil, tieneCuenta: datos.cuentaNombre != nil,
            tieneCategoria: datos.subcategoriaNombre != nil, fase: fase)
        // Con el borrador ya creado, la Bandeja abre ese gasto; si aún espera en la cola, la Bandeja a secas.
        let destino = datos.clave.map { Avisos24PagoAutomaticoLogica.enlace(clave: $0) } ?? "inbox"
        let enlace = LiveActivities24Enlaces.url(
            destino: destino, respaldo: NotificacionesQueSeLimpian.identificador(referencia: datos.referencia))?
            .absoluteString ?? "\(WidgetURLHelper.urlScheme)://inbox"
        let comercioYTarjeta = [datos.comercio, datos.tarjeta].compactMap { valor -> String? in
            guard let valor, !valor.isEmpty else { return nil }
            return valor
        }.joined(separator: " · ")

        var titulo = T.ApplePay.titulo
        var detalle = comercioYTarjeta
        var icono = "creditcard.fill"
        var tono = TarjetaVivaTono.accion
        var pildoras: [TarjetaVivaPildora] = []
        switch fase {
        case .propuesta:
            if datos.monto == nil {
                titulo = T.ApplePay.sinMontoTitulo
                detalle = T.ApplePay.sinMontoDetalle
                tono = .saber
                pildoras = [TarjetaVivaPildora(texto: T.ApplePay.sinMontoPildora, tono: .saber)]
            } else {
                pildoras.append(datos.cuentaNombre.map { TarjetaVivaPildora(texto: $0, tono: nil) }
                    ?? TarjetaVivaPildora(texto: T.ApplePay.sinCuentaPildora, tono: .saber))
                pildoras.append(datos.subcategoriaNombre.map { TarjetaVivaPildora(texto: $0, tono: nil) }
                    ?? TarjetaVivaPildora(texto: T.ApplePay.sinCategoriaPildora, tono: .saber))
                if datos.cuentaNombre == nil || datos.subcategoriaNombre == nil { tono = .saber }
            }
        case .guardado:
            titulo = T.ApplePay.guardadoTitulo
            icono = "checkmark.circle.fill"
            tono = .hecho
            detalle = ([datos.monto, datos.comercio, datos.cuentaNombre, datos.subcategoriaNombre] as [String?])
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        case .devuelto:
            titulo = T.ApplePay.devueltoTitulo
            detalle = T.ApplePay.devueltoDetalle
            icono = "tray.fill"
            tono = .saber
        }

        let ref = datos.referencia
        var lista: [TarjetaVivaBoton] = []
        switch botones {
        case .completarEnYala:
            lista = [TarjetaVivaBoton(titulo: T.Boton.completarEnYala, accion: .abrir, principal: true, enlace: enlace,
                                      etiquetaAccesible: T.Accesible.completar)]
        case .completar:
            lista = [TarjetaVivaBoton(titulo: T.Boton.completar, accion: .abrir, principal: true, enlace: enlace,
                                      etiquetaAccesible: T.Accesible.completar)]
        case .editarYGuardar:
            lista = [
                TarjetaVivaBoton(titulo: T.Boton.editar, accion: .abrir, principal: false, enlace: enlace,
                                 etiquetaAccesible: T.Accesible.editarApplePay),
                TarjetaVivaBoton(titulo: T.Boton.guardar, accion: .guardarApplePay, principal: true, enlace: ref,
                                 etiquetaAccesible: T.Accesible.guardarApplePay),
            ]
        case .deshacer:
            lista = [TarjetaVivaBoton(titulo: T.Boton.deshacer, accion: .deshacerApplePay, principal: false, enlace: ref,
                                      etiquetaAccesible: T.Accesible.deshacerApplePay)]
        case .ninguno:
            lista = []
        }

        let terminado = fase != .propuesta
        let cifra = fase == .propuesta ? (datos.monto ?? "") : ""
        let resumen = ([titulo, cifra, detalle] + pildoras.map(\.texto)).filter { !$0.isEmpty }.joined(separator: ", ")
        return TarjetaVivaEstado(
            cabecera: T.Cabecera.applePay, icono: icono, tono: tono, titulo: titulo, cifra: cifra, detalle: detalle,
            pildoras: pildoras, botones: lista, compacto: terminado ? "✓" : (datos.monto ?? ""), terminado: terminado,
            progreso: nil, tramo: nil, relojDesde: nil, relojPausado: nil, enlace: enlace, resumenAccesible: resumen)
    }

    // MARK: Abrir

    /// Abre la tarjeta del pago que el intent acaba de encolar. Devuelve si la abrió: si no, el intent manda su
    /// notificación de siempre.
    static func abrir(pendiente: ApplePayPendingExpense, monto: String?) -> Bool {
        guard LiveActivities24Gestor.habilitadas else { return false }
        let referencia = NotificacionesQueSeLimpian.referenciaApplePay(pendiente.id)
        let comercio = pendiente.merchant?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var datos = ApplePayTarjetaDatos(
            referencia: referencia, monto: monto, comercio: comercio, tarjeta: pendiente.card,
            cuentaID: nil, cuentaNombre: nil, subcategoriaID: nil, subcategoriaNombre: nil, clave: nil,
            creadaEn: Date.now.timeIntervalSince1970)

        if let context = LiveActivities24Contexto.actual {
            // La app ya arrancó: el borrador se crea ahora y la tarjeta enseña lo que de verdad tiene.
            InboundCaptureDrain.drain(context: context)
            if let draft = borrador(referencia: referencia, context: context) {
                completar(&datos, con: draft)
            }
        } else if !comercio.isEmpty,
                  let sugerencia = ApplePaySugerenciasTarjeta.leer(comercio: comercio, tarjeta: pendiente.card, defaults: defaults) {
            datos.cuentaID = sugerencia.cuentaID
            datos.cuentaNombre = sugerencia.cuentaNombre
            datos.subcategoriaID = sugerencia.subcategoriaID
            datos.subcategoriaNombre = sugerencia.subcategoriaNombre
        }

        guard LiveActivities24Gestor.abrir(
            TarjetaApplePayAtributos(referencia: referencia), estado: estado(datos, fase: .propuesta)) != nil
        else { return false }
        ApplePayPedidosTarjeta.guardarDatos(datos, defaults: defaults)
        return true
    }

    private static func completar(_ datos: inout ApplePayTarjetaDatos, con draft: InboxDraft) {
        datos.clave = ClaveBorrador.de(draft.createdAt)
        if let cuenta = draft.account {
            datos.cuentaID = cuenta.shortcutID.uuidString
            datos.cuentaNombre = cuenta.name
        }
        if let sub = draft.subcategory {
            datos.subcategoriaID = sub.shortcutID.uuidString
            datos.subcategoriaNombre = sub.name
        }
        if draft.requiresApprovalForm {
            // Lo que pide el formulario no se guarda desde la tarjeta: «Completar».
            datos.cuentaNombre = nil
        }
    }

    // MARK: Botones

    static func guardar(referencia: String) async {
        LiveActivities24Respaldo.cancelar(identificador: NotificacionesQueSeLimpian.identificador(referencia: referencia))
        guard var datos = ApplePayPedidosTarjeta.datos(referencia, defaults: defaults) else { return }
        let actividad = Activity<TarjetaApplePayAtributos>.activities.first { $0.attributes.referencia == referencia }
        if let context = LiveActivities24Contexto.actual {
            InboundCaptureDrain.drain(context: context)
            guard let draft = borrador(referencia: referencia, context: context),
                  aprobar(draft, cuentaID: datos.cuentaID, subcategoriaID: datos.subcategoriaID, context: context)
            else {
                // No se pudo guardar desde la tarjeta: se queda en la Bandeja, que es lo que ofrece «Completar».
                if let actividad {
                    datos.cuentaNombre = nil
                    await LiveActivities24Gestor.actualizar(actividad, estado: estado(datos, fase: .propuesta))
                }
                return
            }
        } else {
            ApplePayPedidosTarjeta.pedirGuardar(referencia, defaults: defaults)
        }
        if let actividad {
            await LiveActivities24Gestor.actualizar(actividad, estado: estado(datos, fase: .guardado), terminado: true)
        }
    }

    static func deshacer(referencia: String) async {
        guard let datos = ApplePayPedidosTarjeta.datos(referencia, defaults: defaults) else { return }
        let actividad = Activity<TarjetaApplePayAtributos>.activities.first { $0.attributes.referencia == referencia }
        let pendienteDeCumplir = ApplePayPedidosTarjeta.retirarGuardar(referencia, defaults: defaults)
        if !pendienteDeCumplir {
            if let context = LiveActivities24Contexto.actual {
                devolverALaBandeja(referencia: referencia, context: context)
            } else {
                ApplePayPedidosTarjeta.pedirDeshacer(referencia, defaults: defaults)
            }
        }
        if let actividad {
            await LiveActivities24Gestor.actualizar(actividad, estado: estado(datos, fase: .devuelto), terminado: true)
        }
    }

    // MARK: Lo que hace la app

    /// El borrador que salió de ese pago (pendiente o aprobado), por el vínculo que apunta `processPending`.
    static func borrador(referencia: String, context: ModelContext) -> InboxDraft? {
        guard let claves = VinculosDeAvisos.pendientes()[referencia.lowercased()], !claves.isEmpty else { return nil }
        let applePay = DraftSourceType.applePay.rawValue
        let descriptor = FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> { $0.sourceTypeRaw == applePay })
        do {
            return try context.fetch(descriptor).first { claves.contains(ClaveBorrador.de($0.createdAt)) }
        } catch {
            #if DEBUG
            print("LiveActivities24ApplePay: Error buscando el borrador: \(error)")
            #endif
            return nil
        }
    }

    /// Aprueba el borrador con la cuenta y la categoría que enseñó la tarjeta. Solo si queda completo y no pide el
    /// formulario; si no, se queda en la Bandeja. Devuelve si lo guardó.
    @discardableResult
    static func aprobar(_ draft: InboxDraft, cuentaID: String?, subcategoriaID: String?, context: ModelContext) -> Bool {
        guard draft.status == .pending else { return draft.status == .approved }
        do {
            if let cuentaID, let uuid = UUID(uuidString: cuentaID), draft.account?.shortcutID != uuid {
                var d = FetchDescriptor<Account>(predicate: #Predicate<Account> { $0.shortcutID == uuid })
                d.fetchLimit = 1
                if let cuenta = try context.fetch(d).first { draft.account = cuenta }
            }
            if let subcategoriaID, let uuid = UUID(uuidString: subcategoriaID), draft.subcategory?.shortcutID != uuid {
                var d = FetchDescriptor<Subcategory>(predicate: #Predicate<Subcategory> { $0.shortcutID == uuid })
                d.fetchLimit = 1
                if let sub = try context.fetch(d).first { draft.subcategory = sub }
            }
        } catch {
            #if DEBUG
            print("LiveActivities24ApplePay: Error leyendo la sugerencia: \(error)")
            #endif
        }
        guard draft.account != nil, draft.subcategory != nil, draft.amount != nil, !draft.requiresApprovalForm
        else { return false }
        DraftService.shared.setContext(context)
        do {
            _ = try DraftService.shared.approveDraft(draft, currencyConverter: CurrencyConverter.shared)
            return true
        } catch {
            #if DEBUG
            print("LiveActivities24ApplePay: Error al guardar: \(error)")
            #endif
            return false
        }
    }

    /// «Deshacer»: el registro que se guardó desde la tarjeta se borra y el gasto vuelve a la Bandeja.
    static func devolverALaBandeja(referencia: String, context: ModelContext) {
        guard let draft = borrador(referencia: referencia, context: context), draft.status == .approved else { return }
        if let registro = draft.approvedTransaction { context.delete(registro) }
        draft.approvedTransaction = nil
        draft.status = .pending
        draft.updatedAt = .now
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("LiveActivities24ApplePay: Error al deshacer: \(error)")
            #endif
            return
        }
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
    }

    /// Lo que `processPending` hace con los borradores recién creados: apunta la sugerencia para la próxima vez y cumple
    /// los «Guardar» que esperaban. Devuelve cuántos guardó.
    @discardableResult
    static func alCrearBorradores(_ creados: [(referencia: String, tarjeta: String?, draft: InboxDraft)],
                                  context: ModelContext, defaults: UserDefaults? = Self.defaults) -> Int {
        let pedidos = ApplePayPedidosTarjeta.pedidosGuardar(defaults: defaults)
        var guardados = 0
        for creado in creados {
            let draft = creado.draft
            if let cuenta = draft.account, let sub = draft.subcategory, !draft.note.isEmpty {
                ApplePaySugerenciasTarjeta.apuntar(ApplePaySugerencia(
                    cuentaID: cuenta.shortcutID.uuidString, cuentaNombre: cuenta.name,
                    subcategoriaID: sub.shortcutID.uuidString, subcategoriaNombre: sub.name,
                    comercio: draft.note, tarjeta: creado.tarjeta, apuntadaEn: Date.now.timeIntervalSince1970),
                    defaults: defaults)
            }
            let ref = creado.referencia.lowercased()
            guard pedidos.contains(ref) else { continue }
            ApplePayPedidosTarjeta.retirarGuardar(ref, defaults: defaults)
            let datos = ApplePayPedidosTarjeta.datos(ref, defaults: defaults)
            if aprobar(draft, cuentaID: datos?.cuentaID, subcategoriaID: datos?.subcategoriaID, context: context) {
                guardados += 1
            }
        }
        return guardados
    }

    /// Los «Deshacer» que llegaron con la app cerrada. Lo llama `processPending` antes de mirar la cola.
    static func cumplirDeshacerPendientes(context: ModelContext, defaults: UserDefaults? = Self.defaults) {
        let pedidos = ApplePayPedidosTarjeta.pedidosDeshacer(defaults: defaults)
        guard !pedidos.isEmpty else { return }
        for referencia in pedidos { devolverALaBandeja(referencia: referencia, context: context) }
        ApplePayPedidosTarjeta.retirarDeshacer(pedidos, defaults: defaults)
    }

    /// Repasa las sugerencias guardadas con las cuentas y categorías de ahora: un nombre cambiado se actualiza y una
    /// cuenta o categoría borrada se olvida. Lo llama `refreshCurrencyHint` (arranque y primer plano).
    static func refrescarSugerencias(context: ModelContext) {
        var mapa = ApplePaySugerenciasTarjeta.todas(defaults: defaults)
        guard !mapa.isEmpty else { return }
        do {
            let cuentas = try context.fetch(FetchDescriptor<Account>())
            let subs = try context.fetch(FetchDescriptor<Subcategory>())
            let cuentasPorID = Dictionary(cuentas.map { ($0.shortcutID.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
            let subsPorID = Dictionary(subs.map { ($0.shortcutID.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
            let memoria = MerchantMemoryService(modelContext: context)
            for (clave, var sugerencia) in mapa {
                guard let cuenta = cuentasPorID[sugerencia.cuentaID], !cuenta.isArchived else {
                    mapa.removeValue(forKey: clave)
                    continue
                }
                sugerencia.cuentaNombre = cuenta.name
                // La categoría la decide la memoria de comercios de hoy (aprende de lo que la persona corrige).
                switch memoria.suggest(for: sugerencia.comercio, isExpense: true) {
                case .autoAssign(let sub), .suggest(let sub):
                    sugerencia.subcategoriaID = sub.shortcutID.uuidString
                    sugerencia.subcategoriaNombre = sub.name
                case .none:
                    if let sub = subsPorID[sugerencia.subcategoriaID] {
                        sugerencia.subcategoriaNombre = sub.name
                    } else {
                        mapa.removeValue(forKey: clave)
                        continue
                    }
                }
                mapa[clave] = sugerencia
            }
        } catch {
            #if DEBUG
            print("LiveActivities24ApplePay: Error refrescando sugerencias: \(error)")
            #endif
            return
        }
        ApplePaySugerenciasTarjeta.escribir(mapa, defaults: defaults)
    }
}

// MARK: - Con su respaldo

extension LiveActivities24ApplePay {
    /// Abre la tarjeta y deja programado, a 5 minutos, el aviso de siempre (mismo identificador: la limpieza de
    /// `NotificacionesQueSeLimpian` lo retira igual). Devuelve si la abrió.
    static func abrirConRespaldo(pendiente: ApplePayPendingExpense, monto: String, titulo: String, cuerpo: String,
                                 referencia: String) async -> Bool {
        let identificador = NotificacionesQueSeLimpian.identificador(referencia: referencia)
        let userInfo = [NotificacionesQueSeLimpian.clavePendiente: referencia]
        let tipo = Avisos24Envio.tipo(identificador: identificador, enlace: "inbox", userInfo: userInfo, cuerpo: cuerpo)
        guard LiveActivities24Gestor.permite(tipo), abrir(pendiente: pendiente, monto: monto) else { return false }
        await LiveActivities24Respaldo.programar(
            identificador: identificador, titulo: titulo, cuerpo: cuerpo, enlace: "inbox", userInfo: userInfo, tipo: tipo)
        return true
    }
}
