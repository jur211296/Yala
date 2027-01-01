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
//  Sin SwiftData, la cuenta sale de la tarjeta de Wallet (`TarjetasConocidas`, la que la app ya vio decidir sola) y la
//  categoría de la sugerencia de ese comercio, buscada con una clave tolerante: el nombre que manda Apple Pay lleva
//  códigos de terminal («El Pv Miraflores M095 3») que cambian de un pago a otro. Cuando la app crea el borrador, la
//  tarjeta que sigue en pantalla se pone al día con lo que reconoció la Bandeja (`alCrearBorradores`).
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
    /// El borrador pide su formulario (`InboxDraft.requiresApprovalForm`) o «Guardar» no pudo con él: la tarjeta enseña
    /// la cuenta reconocida pero solo ofrece «Aprobar en Yala». Opcional para leer lo que se guardó antes de existir.
    var pideFormulario: Bool? = nil
    /// El importe y la moneda del pago, para el monto corto de la isla (`LiveActivities24Logica.montoCompacto`).
    /// Opcionales para leer lo que se guardó antes de existir: sin ellos, la isla enseña el monto entero.
    var importe: Double? = nil
    var moneda: String? = nil

    /// Cuándo se abrió la tarjeta: de ahí cuenta su retiro.
    var abierta: Date { Date(timeIntervalSince1970: creadaEn) }

    /// Lo que reconoció la Bandeja en el borrador, encima de lo que la tarjeta ya enseñaba. Lo que el borrador no trae
    /// no borra lo que había: la cuenta de la tarjeta de Wallet sigue siendo la misma.
    func reconocido(clave: String, cuentaID: String?, cuentaNombre: String?, subcategoriaID: String?,
                    subcategoriaNombre: String?, pideFormulario: Bool) -> ApplePayTarjetaDatos {
        var datos = self
        datos.clave = clave
        if let cuentaID, let cuentaNombre {
            datos.cuentaID = cuentaID
            datos.cuentaNombre = cuentaNombre
        }
        if let subcategoriaID, let subcategoriaNombre {
            datos.subcategoriaID = subcategoriaID
            datos.subcategoriaNombre = subcategoriaNombre
        }
        datos.pideFormulario = pideFormulario ? true : nil
        return datos
    }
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
        buscar(comercio: comercio, tarjeta: tarjeta, en: todas(defaults: defaults))
    }

    /// Las palabras que identifican un comercio: las de `InboxMatchLogic.merchantTokens` sin las que llevan cifras, que
    /// son códigos de terminal o de local («M095»). «El Pv Miraflores M095 3» y «EL PV MIRAFLORES M011 1» → «miraflores».
    static func palabras(_ comercio: String) -> Set<String> {
        Set(InboxMatchLogic.merchantTokens(comercio).filter { !$0.contains(where: \.isNumber) })
    }

    /// La sugerencia de ese comercio: primero el nombre exacto (con esa tarjeta, o sin tarjeta); si no, la de un comercio
    /// con las MISMAS palabras, mejor con esa tarjeta y la más reciente. Las mismas, no algunas: «Miraflores» no es
    /// «Wong Miraflores».
    static func buscar(comercio: String, tarjeta: String?, en mapa: [String: ApplePaySugerencia]) -> ApplePaySugerencia? {
        if let exacta = mapa[clave(comercio: comercio, tarjeta: tarjeta)]
            ?? (tarjeta == nil ? nil : mapa[clave(comercio: comercio, tarjeta: nil)]) {
            return exacta
        }
        let buscadas = palabras(comercio)
        guard !buscadas.isEmpty else { return nil }
        let tarjetaBuscada = clave(comercio: "", tarjeta: tarjeta)
        return mapa.values
            .filter { palabras($0.comercio) == buscadas }
            .max { a, b in
                let mismaA = tarjeta != nil && clave(comercio: "", tarjeta: a.tarjeta) == tarjetaBuscada
                let mismaB = tarjeta != nil && clave(comercio: "", tarjeta: b.tarjeta) == tarjetaBuscada
                if mismaA != mismaB { return !mismaA }
                return a.apuntadaEn < b.apuntadaEn
            }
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

/// Los nombres de las cuentas, para enseñar la de la tarjeta de Wallet sin abrir SwiftData. Los escribe la app al arrancar
/// y al volver a primer plano (`refrescarSugerencias`), sin las archivadas.
nonisolated enum ApplePayNombresDeCuenta {
    static let key = "liveActivities24.applePay.cuentas"

    static func todos(defaults: UserDefaults?) -> [String: String] {
        defaults?.dictionary(forKey: key) as? [String: String] ?? [:]
    }

    static func escribir(_ nombres: [String: String], defaults: UserDefaults?) {
        defaults?.set(nombres, forKey: key)
    }
}

/// Lo que enseña la tarjeta cuando la app no está arrancada: la cuenta y la categoría que se pueden deducir sin SwiftData.
nonisolated enum ApplePaySinApp {
    struct Resuelto: Equatable {
        var cuentaID: String?
        var cuentaNombre: String?
        var subcategoriaID: String?
        var subcategoriaNombre: String?
    }

    /// La cuenta de la tarjeta de Wallet manda, como en `processPending` (`accountFromCard` antes que la última usada);
    /// si no se conoce, la de la sugerencia. Su nombre, del mapa de nombres o de cualquier sugerencia con esa cuenta. La
    /// categoría, de la sugerencia del comercio con la clave tolerante.
    static func resolver(comercio: String, tarjeta: String?, cuentaDeTarjeta: UUID?,
                         sugerencias: [String: ApplePaySugerencia], nombres: [String: String]) -> Resuelto {
        var resuelto = Resuelto()
        let sugerencia = comercio.isEmpty ? nil : ApplePaySugerenciasTarjeta.buscar(
            comercio: comercio, tarjeta: tarjeta, en: sugerencias)
        if let id = cuentaDeTarjeta?.uuidString,
           let nombre = nombres[id] ?? sugerencias.values.first(where: { $0.cuentaID == id })?.cuentaNombre {
            resuelto.cuentaID = id
            resuelto.cuentaNombre = nombre
        } else if let sugerencia {
            resuelto.cuentaID = sugerencia.cuentaID
            resuelto.cuentaNombre = nombres[sugerencia.cuentaID] ?? sugerencia.cuentaNombre
        }
        if let sugerencia {
            resuelto.subcategoriaID = sugerencia.subcategoriaID
            resuelto.subcategoriaNombre = sugerencia.subcategoriaNombre
        }
        return resuelto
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
        // Un borrador que pide su formulario enseña su cuenta, pero se completa en la Bandeja: como si le faltara.
        let pideFormulario = datos.pideFormulario == true
        let botones = LiveActivities24Logica.botonesApplePay(
            tieneMonto: datos.monto != nil, tieneCuenta: datos.cuentaNombre != nil && !pideFormulario,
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
                if datos.cuentaNombre == nil || datos.subcategoriaNombre == nil || pideFormulario { tono = .saber }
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
                                      etiquetaAccesible: T.string("a11y.completarEnYala"))]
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
        // La isla compacta, sin «S/» y sin decimales desde 1 000 (decisión 3 de la identidad); la cifra, entera.
        let corto = datos.importe.flatMap { importe in
            datos.moneda.map { LiveActivities24Logica.montoCompacto(importe, moneda: $0,
                                                                    principal: CurrencyDefaults.currentPreferred) }
        }
        let compacto = datos.monto == nil ? "" : (corto ?? datos.monto ?? "")
        let resumen = ([titulo, cifra, detalle] + pildoras.map(\.texto)).filter { !$0.isEmpty }.joined(separator: ", ")
        return TarjetaVivaEstado(
            cabecera: T.Cabecera.applePay, icono: icono, tono: tono, titulo: titulo, cifra: cifra, detalle: detalle,
            pildoras: pildoras, botones: lista, compacto: terminado ? "✓" : compacto, terminado: terminado,
            progreso: nil, tramo: nil, relojDesde: nil, relojPausado: nil, enlace: enlace, resumenAccesible: resumen)
    }

    // MARK: Abrir

    /// Abre la tarjeta del pago que el intent acaba de encolar, con su retiro a los 5 minutos (`abrirConRetiro`). Devuelve
    /// si la abrió: si no, el intent manda su notificación de siempre.
    static func abrir(pendiente: ApplePayPendingExpense, monto: String?) async -> Bool {
        guard LiveActivities24Gestor.habilitadas else { return false }
        let referencia = NotificacionesQueSeLimpian.referenciaApplePay(pendiente.id)
        let comercio = pendiente.merchant?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var datos = ApplePayTarjetaDatos(
            referencia: referencia, monto: monto, comercio: comercio, tarjeta: pendiente.card,
            cuentaID: nil, cuentaNombre: nil, subcategoriaID: nil, subcategoriaNombre: nil, clave: nil,
            creadaEn: Date.now.timeIntervalSince1970)
        if monto != nil, let (importe, moneda) = importeYMoneda(pendiente) {
            datos.importe = importe
            datos.moneda = moneda
        }

        if let context = LiveActivities24Contexto.actual {
            // La app ya arrancó: el borrador se crea ahora y la tarjeta enseña lo que de verdad tiene.
            InboundCaptureDrain.drain(context: context)
            if let draft = borrador(referencia: referencia, context: context) {
                completar(&datos, con: draft)
            }
        } else {
            let tarjeta = pendiente.card?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resuelto = ApplePaySinApp.resolver(
                comercio: comercio, tarjeta: pendiente.card,
                cuentaDeTarjeta: TarjetasConocidas.cuenta(de: (tarjeta?.isEmpty ?? true) ? nil : tarjeta),
                sugerencias: ApplePaySugerenciasTarjeta.todas(defaults: defaults),
                nombres: ApplePayNombresDeCuenta.todos(defaults: defaults))
            datos.cuentaID = resuelto.cuentaID
            datos.cuentaNombre = resuelto.cuentaNombre
            datos.subcategoriaID = resuelto.subcategoriaID
            datos.subcategoriaNombre = resuelto.subcategoriaNombre
        }

        // Pieza 2b: con el gateway a mano, el servidor la pasa a «El banco lo confirmó» o la retira al vencer.
        let cierre = LiveActivities24PushToken.cierrePorServidor(
            pendiente: pendiente, referencia: referencia,
            confirmado: estadoConfirmado(datos), vencido: estadoVencido(datos))
        guard await LiveActivities24Gestor.abrirConRetiro(
            TarjetaApplePayAtributos(referencia: referencia), estado: estado(datos, fase: .propuesta),
            cierrePorServidor: cierre) != nil
        else { return false }
        ApplePayPedidosTarjeta.guardarDatos(datos, defaults: defaults)
        return true
    }

    /// El importe y la moneda del pago crudo, con las mismas piezas con que el intent escribe el monto de la tarjeta
    /// (`QuickExpenseIntent`): el intent solo pasa el texto ya formateado, y del texto no se sabe la moneda («$» es de
    /// seis).
    static func importeYMoneda(_ pendiente: ApplePayPendingExpense) -> (Double, String)? {
        guard let parsed = ApplePayAmountParser.parse(pendiente.rawAmount) else { return nil }
        let moneda = ApplePayCurrencyHint.notificationCurrency(
            parsedCurrency: parsed.currency, ambiguousSymbol: parsed.ambiguousSymbol, hint: ApplePayCurrencyHint.read(),
            lastUsedAccountID: LastUsedAccountStore.read(), defaultCurrency: SiriIntentContextCache.read()?.defaultCurrency)
        return (abs(parsed.amount), moneda)
    }

    /// Lo que la Bandeja reconoció en el borrador. Lo que pide el formulario no se guarda desde la tarjeta: «Aprobar en
    /// Yala», pero la cuenta reconocida se sigue enseñando (antes se borraba y la tarjeta decía «Sin cuenta»).
    private static func completar(_ datos: inout ApplePayTarjetaDatos, con draft: InboxDraft) {
        datos = datos.reconocido(
            clave: ClaveBorrador.de(draft.createdAt),
            cuentaID: draft.account?.shortcutID.uuidString, cuentaNombre: draft.account?.name,
            subcategoriaID: draft.subcategory?.shortcutID.uuidString, subcategoriaNombre: draft.subcategory?.name,
            pideFormulario: draft.requiresApprovalForm)
    }

    // MARK: Botones

    /// La tarjeta de ese pago que sigue en pantalla. Al cambiar una terminada se abre otra con la misma referencia
    /// (`LiveActivities24Gestor.actualizar`): la vieja puede seguir un instante en la lista, ya retirada.
    static func tarjeta(_ referencia: String) -> Activity<TarjetaApplePayAtributos>? {
        Activity<TarjetaApplePayAtributos>.activities.last {
            $0.attributes.referencia.lowercased() == referencia.lowercased()
                && ($0.activityState == .active || $0.activityState == .ended)
        }
    }

    static func guardar(referencia: String) async {
        LiveActivities24Respaldo.cancelar(identificador: NotificacionesQueSeLimpian.identificador(referencia: referencia))
        // La notificación única del servidor (si el correo del mismo pago llegó) tampoco sale: decisión 4A.
        avisarUsada(referencia: referencia, resultado: "guardado")
        guard var datos = ApplePayPedidosTarjeta.datos(referencia, defaults: defaults) else { return }
        let actividad = tarjeta(referencia)
        if let context = LiveActivities24Contexto.actual {
            InboundCaptureDrain.drain(context: context)
            guard let draft = borrador(referencia: referencia, context: context),
                  aprobar(draft, cuentaID: datos.cuentaID, subcategoriaID: datos.subcategoriaID, context: context,
                          repetido: buscarRepetido)
            else {
                // No se pudo guardar desde la tarjeta (o parece repetido): se queda en la Bandeja, que es lo que ofrece
                // «Aprobar en Yala».
                if let actividad {
                    datos.pideFormulario = true
                    ApplePayPedidosTarjeta.guardarDatos(datos, defaults: defaults)
                    await LiveActivities24Gestor.actualizar(
                        actividad, estado: estado(datos, fase: .propuesta), abierta: datos.abierta)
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
        let actividad = tarjeta(referencia)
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

    /// Cómo busca repetidos el «Guardar» de la tarjeta de Apple Pay: el mismo criterio que la tarjeta del correo y que
    /// deslizar en la Bandeja (`InboxDuplicateCheck.possibleDuplicate`). Con el pago de Apple Pay y el correo del banco
    /// en pantalla a la vez, sin esto el gasto se guardaba dos veces (hallazgo H4 de la auditoría del 20-dic-2026).
    static let buscarRepetido: (InboxDraft, ModelContext) throws -> TransactionItem? = { draft, context in
        try InboxDuplicateCheck.possibleDuplicate(of: draft, in: context)
    }

    /// Aprueba el borrador con la cuenta y la categoría que enseñó la tarjeta. Solo si queda completo y no pide el
    /// formulario; si no, se queda en la Bandeja. Devuelve si lo guardó.
    ///
    /// Con `repetido`, antes de guardar busca un registro que parezca el mismo pago, ya con la cuenta de la tarjeta puesta:
    /// si lo hay, o si la búsqueda no se puede leer, no guarda y el borrador se queda en la Bandeja para que la persona lo
    /// vea. Sin `repetido` no busca: lo usa la tarjeta del correo, que ya busca por su cuenta.
    @discardableResult
    static func aprobar(_ draft: InboxDraft, cuentaID: String?, subcategoriaID: String?, context: ModelContext,
                        repetido: ((InboxDraft, ModelContext) throws -> TransactionItem?)? = nil) -> Bool {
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
        if let repetido {
            do {
                if try repetido(draft, context) != nil { return false }
            } catch {
                // Una búsqueda que no se deja leer no es «no hay repetido»: no se guarda sin que la persona lo vea.
                #if DEBUG
                print("LiveActivities24ApplePay: Error buscando repetidos: \(error)")
                #endif
                return false
            }
        }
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
        if let registro = draft.approvedTransaction {
            DevolucionesService.soltarSiSePuede(deLosQueSeBorran: [registro], context: context)
            context.delete(registro)
        }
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

    /// Lo que `processPending` hace con los borradores recién creados: apunta la sugerencia para la próxima vez, cumple
    /// los «Guardar» que esperaban y pone al día la tarjeta que sigue en pantalla con lo que reconoció la Bandeja (cuenta,
    /// categoría y sus botones). Devuelve cuántos guardó. Un «Guardar» pedido con Yala cerrada busca repetidos igual que
    /// el de la tarjeta (`buscarRepetido`): si parece repetido, el gasto se queda en la Bandeja.
    @discardableResult
    static func alCrearBorradores(_ creados: [(referencia: String, tarjeta: String?, draft: InboxDraft)],
                                  context: ModelContext, defaults: UserDefaults? = Self.defaults,
                                  repetido: ((InboxDraft, ModelContext) throws -> TransactionItem?)? = nil)
        -> Int {
        let repetido = repetido ?? buscarRepetido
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
            if let cuenta = draft.account { apuntarNombre(cuenta, defaults: defaults) }
            ponerAlDia(referencia: ref, draft: draft, guardarPendiente: pedidos.contains(ref), defaults: defaults)
            guard pedidos.contains(ref) else { continue }
            ApplePayPedidosTarjeta.retirarGuardar(ref, defaults: defaults)
            let datos = ApplePayPedidosTarjeta.datos(ref, defaults: defaults)
            if aprobar(draft, cuentaID: datos?.cuentaID, subcategoriaID: datos?.subcategoriaID, context: context,
                       repetido: repetido) {
                guardados += 1
            }
        }
        return guardados
    }

    /// La tarjeta de ese pago, si sigue en pantalla y propone, pasa a lo que dice el borrador. La hora de retiro no se
    /// mueve: la notificación de respaldo sale cuando salía.
    private static func ponerAlDia(referencia: String, draft: InboxDraft, guardarPendiente: Bool, defaults: UserDefaults?) {
        guard var datos = ApplePayPedidosTarjeta.datos(referencia, defaults: defaults),
              let actividad = tarjeta(referencia),
              LiveActivities24Logica.ponerAlDia(
                  enPantalla: actividad.activityState == .active || actividad.activityState == .ended,
                  guardarPendiente: guardarPendiente)
        else { return }
        completar(&datos, con: draft)
        ApplePayPedidosTarjeta.guardarDatos(datos, defaults: defaults)
        let nuevo = estado(datos, fase: .propuesta)
        let abierta = datos.abierta
        Task { await LiveActivities24Gestor.actualizar(actividad, estado: nuevo, abierta: abierta) }
    }

    private static func apuntarNombre(_ cuenta: Account, defaults: UserDefaults?) {
        var nombres = ApplePayNombresDeCuenta.todos(defaults: defaults)
        guard nombres[cuenta.shortcutID.uuidString] != cuenta.name else { return }
        nombres[cuenta.shortcutID.uuidString] = cuenta.name
        ApplePayNombresDeCuenta.escribir(nombres, defaults: defaults)
    }

    /// Los pagos de Apple Pay de los últimos 30 días que ya tienen cuenta y categoría apuntan su sugerencia si es más
    /// nueva que la que había: la de un borrador que la IA completó después de crearse, o que la persona corrigió.
    private static func sugerenciasDeBorradoresRecientes(
        context: ModelContext, en mapa: [String: ApplePaySugerencia], ahora: Date = .now
    ) -> [String: ApplePaySugerencia] {
        let applePay = DraftSourceType.applePay.rawValue
        let desde = ahora.addingTimeInterval(-30 * 24 * 3600)
        var descriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate<InboxDraft> { $0.sourceTypeRaw == applePay && $0.updatedAt >= desde },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        descriptor.fetchLimit = 200
        var resultado = mapa
        do {
            for draft in try context.fetch(descriptor) {
                guard let cuenta = draft.account, let sub = draft.subcategory, !draft.note.isEmpty,
                      sub.category?.isIncome != true else { continue }
                let clave = ApplePaySugerenciasTarjeta.clave(comercio: draft.note, tarjeta: nil)
                let apuntada = draft.updatedAt.timeIntervalSince1970
                guard (resultado[clave]?.apuntadaEn ?? 0) < apuntada else { continue }
                resultado[clave] = ApplePaySugerencia(
                    cuentaID: cuenta.shortcutID.uuidString, cuentaNombre: cuenta.name,
                    subcategoriaID: sub.shortcutID.uuidString, subcategoriaNombre: sub.name,
                    comercio: draft.note, tarjeta: nil, apuntadaEn: apuntada)
            }
        } catch {
            #if DEBUG
            print("LiveActivities24ApplePay: Error leyendo borradores recientes: \(error)")
            #endif
        }
        return resultado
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
    ///
    /// También deja al día los nombres de las cuentas (la tarjeta enseña la de la tarjeta de Wallet sin SwiftData) y
    /// apunta la sugerencia de los pagos de Apple Pay recientes que nacieron sin cuenta o sin categoría y ya las tienen
    /// (las puso la IA o la persona): así la próxima tarjeta de ese comercio las enseña con la app cerrada.
    static func refrescarSugerencias(context: ModelContext) {
        var mapa = ApplePaySugerenciasTarjeta.todas(defaults: defaults)
        do {
            let cuentas = try context.fetch(FetchDescriptor<Account>())
            ApplePayNombresDeCuenta.escribir(Dictionary(
                cuentas.filter { !$0.isArchived && !$0.isSystemAccount }.map { ($0.shortcutID.uuidString, $0.name) },
                uniquingKeysWith: { a, _ in a }), defaults: defaults)
            mapa = sugerenciasDeBorradoresRecientes(context: context, en: mapa)
            guard !mapa.isEmpty else { return }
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
    /// El pago de un gasto cuya tarjeta del correo ya está en pantalla no abre otra: completa esa
    /// (`LiveActivities24Correo.completarConApplePay`, YAL-646). Devuelve si la completó; entonces no hay tarjeta de Apple
    /// Pay ni aviso de respaldo propio, y el aviso del gasto es el del correo. `false`: el pago sigue como siempre.
    static func completarTarjetaDelCorreo(pendiente: ApplePayPendingExpense) async -> Bool {
        let cifra = importeYMoneda(pendiente)
        let pago = LiveActivities24TarjetaGemela.ApplePay(
            referencia: NotificacionesQueSeLimpian.referenciaApplePay(pendiente.id).lowercased(),
            importe: cifra?.0, moneda: cifra?.1,
            comercio: pendiente.merchant?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
        return await LiveActivities24Correo.completarConApplePay(pago)
    }

    /// Abre la tarjeta y deja programado, a 5 minutos, el aviso de siempre (mismo identificador: la limpieza de
    /// `NotificacionesQueSeLimpian` lo retira igual). Devuelve si la abrió.
    static func abrirConRespaldo(pendiente: ApplePayPendingExpense, monto: String, titulo: String, cuerpo: String,
                                 referencia: String) async -> Bool {
        let identificador = NotificacionesQueSeLimpian.identificador(referencia: referencia)
        let userInfo = [NotificacionesQueSeLimpian.clavePendiente: referencia]
        let tipo = Avisos24Envio.tipo(identificador: identificador, enlace: "inbox", userInfo: userInfo, cuerpo: cuerpo)
        guard LiveActivities24Gestor.permite(tipo), await abrir(pendiente: pendiente, monto: monto) else { return false }
        await programarRespaldo(identificador: identificador, titulo: titulo, cuerpo: cuerpo, userInfo: userInfo, tipo: tipo)
        return true
    }
}

// MARK: - Cuando el correo del banco llegó antes (YAL-661)

extension LiveActivities24ApplePay {
    /// Desde que se abrió la tarjeta, lo que espera el aviso del teléfono si el del correo ya cubre el gasto. El del correo
    /// sale a los 5 minutos de su tarjeta, más el minuto del cron: tiene que encontrar este AÚN programado, porque la
    /// extensión solo deja sonar el del correo si es ella quien cancela el del teléfono (`NotificacionUnicaApplePay.decidir`).
    /// Por eso se aplaza y no se cancela: cancelado, el gasto no sonaría nunca. Y si el del correo no llega, suena este.
    static let esperaAlCorreo: TimeInterval = 10 * 60

    /// Los avisos que esperan al del correo, por identificador, y hasta cuándo. En memoria: la respuesta del servidor y la
    /// programación pasan en el mismo proceso.
    private(set) static var respaldosAplazados: [String: Date] = [:]

    /// El servidor retiró la tarjeta de Apple Pay porque la del correo ya cubre el gasto (`retirada_por_correo`). Se apunta
    /// ANTES de mirar qué hay programado: si el aviso aún no se programó, `programarRespaldo` lo lee. Una rotación del token
    /// repite la respuesta y no lo vuelve a correr.
    static func loAvisaElCorreo(referencia: String, abierta: Date, ahora: Date = .now,
                                centro: any CentroDeRespaldos = CentroDeRespaldosDeIOS()) async {
        let identificador = NotificacionesQueSeLimpian.identificador(referencia: referencia)
        guard respaldosAplazados[identificador] == nil else { return }
        let hasta = abierta.addingTimeInterval(esperaAlCorreo)
        respaldosAplazados[identificador] = hasta
        await LiveActivities24Respaldo.aplazar(identificador: identificador, hasta: hasta, ahora: ahora, centro: centro)
    }

    /// El aviso de siempre, a los 5 minutos; o a su hora aplazada si el correo ya cubre el gasto, llegue la respuesta antes o
    /// mientras se programa.
    static func programarRespaldo(identificador: String, titulo: String, cuerpo: String, userInfo: [String: String],
                                  tipo: TipoAviso24, ahora: Date = .now,
                                  centro: any CentroDeRespaldos = CentroDeRespaldosDeIOS()) async {
        let hasta = respaldosAplazados[identificador]
        // El gasto se resolvió mientras se esperaba al servidor: no hay nada que avisar.
        if hasta != nil, LiveActivities24Respaldo.cancelados.contains(identificador) { return }
        await LiveActivities24Respaldo.programar(
            identificador: identificador, titulo: titulo, cuerpo: cuerpo, enlace: "inbox", userInfo: userInfo, tipo: tipo,
            dentroDe: hasta?.timeIntervalSince(ahora) ?? LiveActivities24Logica.vidaSinUsar, ahora: ahora, centro: centro)
        guard let aplazado = respaldosAplazados[identificador] else { return }
        if LiveActivities24Respaldo.cancelados.contains(identificador) {
            LiveActivities24Respaldo.cancelar(identificador: identificador, centro: centro)
        } else if hasta == nil {
            await LiveActivities24Respaldo.aplazar(identificador: identificador, hasta: aplazado, ahora: ahora, centro: centro)
        }
    }
}

// MARK: - Una sola notificación con Apple Pay y correo (decisión 3B, YAL-649)

extension LiveActivities24ApplePay {
    /// Se guardó o se tocó la tarjeta de Apple Pay: el servidor no manda la notificación única de ese pago (decisión 4A).
    /// Va a `POST /mail/liveactivity/usada` con el uuid del pago, la fila que el servidor deja cuando el correo del banco
    /// confirmó el pago (`prepararAvisosUnicos` del gateway). Sin correo no hay fila y el servidor contesta `ok: false`.
    static func avisarUsada(referencia: String, resultado: String) {
        guard let draftId = NotificacionUnicaApplePay.filaServidor(referencia: referencia), puedeAvisarAlServidor else { return }
        Task { @MainActor in
            _ = await BankEmailDraftService.makeClient().avisarTarjetaCorreo(
                .usada, ["draftId": draftId, "resultado": resultado])
        }
    }

    /// Lo mismo desde el identificador de su notificación de respaldo: lo llama el puente al tocar la tarjeta.
    static func alTocar(respaldo: String) {
        guard let referencia = NotificacionUnicaApplePay.referencia(deRespaldo: respaldo) else { return }
        avisarUsada(referencia: referencia, resultado: "editado")
    }

    private static var puedeAvisarAlServidor: Bool {
        #if DEBUG
        if UITestHooks.isActive { return false }
        #endif
        return ApplePayPendienteServidor.debeRegistrarAhora()
    }
}

/// La notificación única de un gasto que llegó por Apple Pay y por el correo del banco. La manda el servidor con los datos
/// del correo y el MISMO identificador que la de respaldo del teléfono (`draft-applepay:<uuid>`, como `apns-collapse-id`).
/// Lo puro: qué fila del servidor es la de un pago y qué hace la extensión al recibirla. La extensión
/// (`YalaNotificacionSinDuplicar`) lleva una copia de `decidir`, y `NotificacionUnicaTests` comprueba que dicen lo mismo.
nonisolated enum NotificacionUnicaApplePay {
    static let prefijoApplePay = "applepay:"

    /// El `draft_id` de su fila en el servidor: el uuid del pago, en minúsculas. `nil` si no es una referencia de Apple Pay.
    static func filaServidor(referencia: String) -> String? {
        let ref = referencia.lowercased()
        guard ref.hasPrefix(prefijoApplePay) else { return nil }
        let uuid = String(ref.dropFirst(prefijoApplePay.count))
        return UUID(uuidString: uuid) == nil ? nil : uuid
    }

    /// La referencia del pago desde el identificador de su notificación de respaldo, o `nil` si no es de Apple Pay.
    static func referencia(deRespaldo respaldo: String) -> String? {
        // El identificador es `draft-` + la referencia (`NotificacionesQueSeLimpian.identificador`).
        let id = respaldo.lowercased()
        let prefijo = NotificacionesQueSeLimpian.identificador(referencia: "")
        guard id.hasPrefix(prefijo) else { return nil }
        let referencia = String(id.dropFirst(prefijo.count))
        return filaServidor(referencia: referencia) == nil ? nil : referencia
    }

    enum Veredicto: Equatable {
        /// La del teléfono no había salido: se cancela y esta es LA notificación, con su sonido.
        case suena
        /// La del teléfono ya salió: esta la reemplaza (mismo identificador) sin volver a sonar. Tampoco suena si la del
        /// teléfono ya no estaba (se tocó o se guardó la tarjeta y el aviso al servidor no llegó a tiempo).
        case callada
    }

    static func decidir(pendiente: Bool, entregada: Bool) -> Veredicto {
        if entregada { return .callada }
        return pendiente ? .suena : .callada
    }
}
