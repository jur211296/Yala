//
//  LiveActivities24Pago.swift
//  Yala
//
//  La tarjeta del pago planificado que vence hoy: nombre, monto, «Vence hoy · desde <cuenta>», con «Editar» (abre el
//  editor del pago) y «Marcar pagado» (lo apunta sin abrir Yala). Sin cuenta, un solo «Elegir cuenta», que abre el mismo
//  editor. Sin «Posponer», a propósito (decisión de Jürgen).
//
//  Sale donde hoy sale el aviso «vence hoy» (`ScheduledPaymentNotificationService.notifyDuePayments`), y solo con la app
//  delante: iOS no deja abrir una tarjeta desde segundo plano. Fuera de eso, el aviso de hoy, igual que siempre.
//

import ActivityKit
import Foundation
import SwiftData

@MainActor
enum LiveActivities24Pago {
    static var defaults: UserDefaults? { UserDefaults(suiteName: WidgetURLHelper.appGroupIdentifier) }

    /// Lo que «Deshacer» necesita: el deshacer del registro (camino con la app viva) o la petición del App Group (camino
    /// con la app cerrada). En memoria: si iOS cierra Yala en esos 2 minutos, el deshacer se pierde y la tarjeta se queda
    /// en «Pagado ✓» (no dice «Deshecho» sin haberlo hecho); se deshace desde el pago.
    private static var deshaceres: [String: RecordedPaymentUndo] = [:]
    private static var peticiones: [String: String] = [:]

    /// Los datos que la tarjeta enseña, sin SwiftData.
    struct Datos: Equatable {
        var pagoID: UUID
        var vencimiento: Date
        var nombre: String
        var monto: String
        var cuenta: String?
        /// El importe y la moneda, para el monto corto de la isla (`LiveActivities24Logica.montoCompacto`). Sin ellos
        /// (el «Deshacer» rehecho desde la tarjeta), la isla enseña el monto entero.
        var importe: Double? = nil
        var moneda: String? = nil
    }

    static func referencia(pagoID: UUID, vencimiento: Date) -> String {
        "\(pagoID.uuidString.lowercased())|\(vencimiento.timeIntervalSince1970)"
    }

    static func partes(_ referencia: String) -> (pagoID: UUID, vencimiento: Date)? {
        let trozos = referencia.split(separator: "|")
        guard trozos.count == 2, let id = UUID(uuidString: String(trozos[0])), let t = Double(trozos[1]) else { return nil }
        return (id, Date(timeIntervalSince1970: t))
    }

    /// «Editar» y «Elegir cuenta»: el detalle de ese pago con su editor abierto.
    static func enlaceEditor(_ pagoID: UUID) -> String {
        enlaceEditor(pagoID, vencimiento: nil)
    }

    static func enlaceEditor(_ pagoID: UUID, vencimiento: Date?) -> String {
        LiveActivities24Enlaces.url(
            destino: AlertDeepLink.scheduledPayment.deepLink(for: pagoID), abrirEditor: true,
            respaldo: vencimiento.map { identificadorRespaldo(pagoID: pagoID, vencimiento: $0) })?
            .absoluteString ?? "\(WidgetURLHelper.urlScheme)://planning/scheduled-payments"
    }

    static func identificadorRespaldo(pagoID: UUID, vencimiento: Date) -> String {
        "liveActivities24.pago." + referencia(pagoID: pagoID, vencimiento: vencimiento)
    }

    static func estado(_ datos: Datos, fase: LiveActivities24Logica.FasePago) -> TarjetaVivaEstado {
        typealias T = LiveActivities24Texto
        let ref = referencia(pagoID: datos.pagoID, vencimiento: datos.vencimiento)
        let editor = enlaceEditor(datos.pagoID, vencimiento: datos.vencimiento)
        var titulo = datos.nombre
        var cifra = datos.monto
        var detalle = datos.cuenta.map { T.Pago.venceHoyDesde($0) } ?? T.Pago.venceHoy
        var icono = "calendar"
        var tono = TarjetaVivaTono.accion
        var pildoras: [TarjetaVivaPildora] = []
        switch fase {
        case .vence:
            if datos.cuenta == nil {
                tono = .saber
                pildoras = [TarjetaVivaPildora(texto: T.Pago.sinCuentaPildora, tono: .saber)]
            }
        case .pagado:
            titulo = T.Pago.pagadoTitulo
            cifra = ""
            detalle = [datos.nombre, datos.monto, datos.cuenta ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
            icono = "checkmark.circle.fill"
            tono = .hecho
        case .deshecho:
            titulo = T.Pago.deshechoTitulo
            cifra = ""
            detalle = T.Pago.deshechoDetalle(datos.nombre)
            icono = "arrow.uturn.backward.circle.fill"
            tono = .saber
        }
        let botones: [TarjetaVivaBoton]
        switch LiveActivities24Logica.botonesPago(tieneCuenta: datos.cuenta != nil, fase: fase) {
        case .editarYMarcar:
            botones = [
                TarjetaVivaBoton(titulo: T.Boton.editar, accion: .abrir, principal: false, enlace: editor,
                                 etiquetaAccesible: T.Accesible.editarPago),
                TarjetaVivaBoton(titulo: T.Boton.marcarPagado, accion: .marcarPagado, principal: true, enlace: ref,
                                 etiquetaAccesible: T.Accesible.marcarPagado),
            ]
        case .elegirCuenta:
            botones = [TarjetaVivaBoton(titulo: T.Boton.elegirCuenta, accion: .abrir, principal: true, enlace: editor,
                                        etiquetaAccesible: T.Accesible.elegirCuenta)]
        case .deshacer:
            botones = [TarjetaVivaBoton(titulo: T.Boton.deshacer, accion: .deshacerPago, principal: false, enlace: ref,
                                        etiquetaAccesible: T.Accesible.deshacerPago)]
        case .ninguno:
            botones = []
        }
        let terminado = fase != .vence
        // La isla compacta, sin «S/» y sin decimales desde 1 000 (decisión 3 de la identidad); la cifra, entera.
        let corto = datos.importe.flatMap { importe in
            datos.moneda.map { LiveActivities24Logica.montoCompacto(importe, moneda: $0,
                                                                    principal: CurrencyDefaults.currentPreferred) }
        } ?? datos.monto
        let resumen = ([titulo, cifra, detalle] + pildoras.map(\.texto)).filter { !$0.isEmpty }.joined(separator: ", ")
        return TarjetaVivaEstado(
            cabecera: T.Cabecera.pago, icono: icono, tono: tono, titulo: titulo, cifra: cifra, detalle: detalle,
            pildoras: pildoras, botones: botones, compacto: terminado ? "✓" : corto, terminado: terminado,
            progreso: nil, tramo: nil, relojDesde: nil, relojPausado: nil, enlace: editor, resumenAccesible: resumen)
    }

    static func datos(de payment: ScheduledPayment, vencimiento: Date) -> Datos {
        Datos(
            pagoID: payment.id, vencimiento: vencimiento, nombre: payment.name,
            monto: YalaFormatterStatic.currency(value: payment.amount, currencyCode: payment.currencyCode, isEstimate: false),
            cuenta: payment.account?.name, importe: payment.amount, moneda: payment.currencyCode)
    }

    // MARK: Abrir

    /// Abre la tarjeta de un pago que vence hoy y programa su aviso de respaldo. Devuelve si la abrió: si no, quien
    /// llama manda el aviso de hoy, como siempre.
    static func abrir(payment: ScheduledPayment, vencimiento: Date, titulo: String, cuerpo: String,
                      enlace: String) async -> Bool {
        guard LiveActivities24Logica.pagoAbreTarjeta(
            esDeGrupo: payment.isGroupPayment, esIngreso: payment.transactionType == "income",
            tieneCategoria: payment.subcategory != nil, montoVariable: payment.isVariableAmount) else { return false }
        let datos = datos(de: payment, vencimiento: vencimiento)
        let ref = referencia(pagoID: payment.id, vencimiento: vencimiento)
        guard !Activity<TarjetaPagoAtributos>.activities.contains(where: { $0.attributes.pagoID == ref }) else {
            return true
        }
        guard LiveActivities24Gestor.abrir(
            TarjetaPagoAtributos(pagoID: ref, vencimiento: vencimiento.timeIntervalSince1970),
            estado: estado(datos, fase: .vence)) != nil else { return false }
        await LiveActivities24Respaldo.programar(
            identificador: identificadorRespaldo(pagoID: payment.id, vencimiento: vencimiento),
            titulo: titulo, cuerpo: cuerpo, enlace: enlace, tipo: .venceHoy)
        return true
    }

    // MARK: Botones

    static func marcarPagado(referencia ref: String) async {
        guard let (pagoID, vencimiento) = partes(ref) else { return }
        LiveActivities24Respaldo.cancelar(identificador: identificadorRespaldo(pagoID: pagoID, vencimiento: vencimiento))
        let actividad = Activity<TarjetaPagoAtributos>.activities.first { $0.attributes.pagoID == ref }
        guard let actividad else { return }
        var datos = Datos(pagoID: pagoID, vencimiento: vencimiento, nombre: actividad.content.state.titulo,
                          monto: actividad.content.state.cifra, cuenta: nil)
        if let context = LiveActivities24Contexto.actual {
            guard let payment = pago(pagoID, context: context) else { return }
            datos = Self.datos(de: payment, vencimiento: vencimiento)
            guard ScheduledPaymentWidgetPayLogic.canMarkPaid(
                isGroupPayment: payment.isGroupPayment, hasAccount: payment.account != nil,
                hasSubcategory: payment.subcategory != nil, isVariableAmount: payment.isVariableAmount) else { return }
            do {
                guard let (_, undo) = try ScheduledPaymentPayNow.recordPaymentNowUndoable(
                    payment, occurrence: vencimiento, amount: payment.amount, draftService: DraftService.shared,
                    currencyConverter: CurrencyConverter.shared, context: context) else { return }
                deshaceres[ref] = undo
                WidgetDataCache.updateCache(context: context)
                SessionState.shared.incrementDataVersion()
            } catch {
                #if DEBUG
                print("LiveActivities24Pago: Error al marcar pagado: \(error)")
                #endif
                return
            }
        } else {
            // Con la app cerrada, la misma petición que el botón del widget: la app la apunta al abrir.
            let peticion = ScheduledPaymentWidgetPaidRequest(
                paymentID: pagoID.uuidString, occurrence: vencimiento, requestedAt: .now)
            ScheduledPaymentWidgetPaidStore.append(peticion, defaults: defaults)
            peticiones[ref] = ScheduledPaymentWidgetPaidStore.keyPrefix + peticion.id.uuidString
        }
        await LiveActivities24Gestor.actualizar(actividad, estado: estado(datos, fase: .pagado), terminado: true)
    }

    static func deshacer(referencia ref: String) async {
        guard let (pagoID, vencimiento) = partes(ref) else { return }
        let actividad = Activity<TarjetaPagoAtributos>.activities.first { $0.attributes.pagoID == ref }
        var deshecho = false
        if let clave = peticiones.removeValue(forKey: ref) {
            ScheduledPaymentWidgetPaidStore.remove(keys: [clave], defaults: defaults)
            deshecho = true
        }
        // El contexto primero: sin él, el deshacer se queda para el próximo toque en vez de perderse.
        if let context = LiveActivities24Contexto.actual, let undo = deshaceres.removeValue(forKey: ref) {
            if ScheduledPaymentPayNow.undoRecordedPayment(undo, context: context) {
                deshecho = true
                WidgetDataCache.updateCache(context: context)
                SessionState.shared.incrementDataVersion()
            }
        }
        guard let actividad, deshecho else { return }
        var nombre = actividad.content.state.titulo
        if let context = LiveActivities24Contexto.actual, let payment = pago(pagoID, context: context) {
            nombre = payment.name
        }
        let datos = Datos(pagoID: pagoID, vencimiento: vencimiento, nombre: nombre, monto: "", cuenta: nil)
        await LiveActivities24Gestor.actualizar(actividad, estado: estado(datos, fase: .deshecho), terminado: true)
    }

    private static func pago(_ id: UUID, context: ModelContext) -> ScheduledPayment? {
        var descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            #if DEBUG
            print("LiveActivities24Pago: Error leyendo el pago: \(error)")
            #endif
            return nil
        }
    }
}
