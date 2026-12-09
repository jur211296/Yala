//
//  Avisos24PagoAutomatico.swift
//  Yala
//
//  El aviso del pago automático (2.4, parte 1): «Netflix · S/ 44.90 listo para aprobar». Sale cuando el pago vence y
//  Yala deja su borrador en la Bandeja; tocarlo abre ESE borrador, y sus botones lo aprueban o lo recuerdan en una hora
//  sin abrir Yala. «Aprobar» solo sale con el borrador completo (cuenta y subcategoría).
//

import Foundation
import Observation
import SwiftData
import UserNotifications

// MARK: - Lógica pura

nonisolated enum Avisos24PagoAutomaticoLogica {
    static let prefijoEnlace = "inbox/draft/"

    static func enlace(clave: String) -> String { prefijoEnlace + clave }

    static func clave(fromDeepLink enlace: String) -> String? {
        guard enlace.hasPrefix(prefijoEnlace) else { return nil }
        let clave = String(enlace.dropFirst(prefijoEnlace.count))
        return clave.isEmpty ? nil : clave
    }

    /// «Aprobar» desde el aviso solo con el borrador completo: con cuenta, con subcategoría, sin nada que pida el
    /// formulario (un gasto de grupo, una cuota) y con el importe real. Un pago de importe variable trae una estimación
    /// («≈»): aprobarlo sin abrir Yala la guardaría como lo pagado, así que se completa en Yala, como en el widget
    /// (`ScheduledPaymentWidgetPayLogic.canMarkPaid`).
    static func ofreceAprobar(tieneCuenta: Bool, tieneSubcategoria: Bool, pideFormulario: Bool,
                              esImporteVariable: Bool) -> Bool {
        tieneCuenta && tieneSubcategoria && !pideFormulario && !esImporteVariable
    }
}

// MARK: - La petición de abrir un borrador

/// Tocar el aviso pide abrir ESE borrador; la Bandeja lo consume al encontrarlo. Molde de `AvisoBancoApertura`.
@MainActor
@Observable
final class Avisos24AperturaBorrador {
    static let shared = Avisos24AperturaBorrador()

    private(set) var pendiente: String?

    func pedir(_ clave: String) { pendiente = clave }
    func consumir() { pendiente = nil }

    /// El borrador pendiente con esa clave (`ClaveBorrador.de(createdAt)`), o `nil`.
    static func borrador(clave: String, in context: ModelContext) -> InboxDraft? {
        let pendiente = DraftStatus.pending.rawValue
        let descriptor = FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> { $0.statusRaw == pendiente })
        do {
            return try context.fetch(descriptor).first { ClaveBorrador.de($0.createdAt) == clave }
        } catch {
            #if DEBUG
            print("Avisos24AperturaBorrador: Error: \(error)")
            #endif
            return nil
        }
    }
}

// MARK: - Envío y botones

@MainActor
enum Avisos24PagoAutomatico {

    /// El enlace de la Bandeja con ese borrador (`NotificationService.parseDestination` lo reconoce).
    static func clave(fromDeepLink enlace: String) -> String? { Avisos24PagoAutomaticoLogica.clave(fromDeepLink: enlace) }

    /// Manda el aviso de cada borrador de hoy recién creado. Lo llama `ScheduledPaymentDraftService` tras guardar.
    /// Respeta el «Notificar el día del pago» de cada pago y el interruptor de pagos; marca el día en el tracker para
    /// que el «hoy toca pagar» no se repita.
    static func avisar(borradores: [(draft: InboxDraft, payment: ScheduledPayment)], context: ModelContext,
                       now: Date = .now, calendar: Calendar = .current) async {
        guard case .active = ScheduledPaymentNotificationService.fetchSummaryItemState(context: context) else { return }
        for (draft, payment) in borradores {
            guard payment.notifyOnDueDate, !payment.isGroupPayment,
                  let fecha = draft.date, calendar.isDate(fecha, inSameDayAs: now) else { continue }
            let clave = ClaveBorrador.de(draft.createdAt)
            let monto = YalaFormatterStatic.currency(value: abs(payment.amount), currencyCode: payment.currencyCode,
                                                     isEstimate: payment.isVariableAmount)
            let completo = Avisos24PagoAutomaticoLogica.ofreceAprobar(
                tieneCuenta: draft.account != nil, tieneSubcategoria: draft.subcategory != nil,
                pideFormulario: draft.requiresApprovalForm, esImporteVariable: payment.isVariableAmount)
            let titulo = completo
                ? Avisos24Text.PagoAutomatico.listo(payment.name, monto)
                : Avisos24Text.PagoAutomatico.porRevisar(payment.name, monto)
            let cuerpo: String
            if completo, let cuenta = draft.account?.name, let sub = draft.subcategory?.name {
                cuerpo = Avisos24Text.PagoAutomatico.detalle(cuenta, sub)
            } else {
                cuerpo = Avisos24Text.PagoAutomatico.detalleIncompleto
            }
            let enviado = await NotificationService.shared.sendNotification(
                title: titulo, body: cuerpo,
                deepLink: Avisos24PagoAutomaticoLogica.enlace(clave: clave),
                identifier: NotificacionesQueSeLimpian.identificador(referencia: clave),
                userInfo: [NotificacionesQueSeLimpian.claveDraftID: clave],
                threadIdentifier: NotificacionesQueSeLimpian.identificador(referencia: clave),
                tipo: .pagoAutomatico,
                categoria: Avisos24Categorias.categoria(borradorCompleto: completo))
            if enviado {
                ScheduledPaymentNotificationTracker.shared.markNotified(paymentID: payment.id, date: now, type: .dueDate)
            }
        }
    }

    /// Si el pago del que salió el borrador es de importe variable. Sin poder leerlo, se trata como variable: el
    /// aviso deja el borrador en la Bandeja en vez de guardar una estimación.
    private static func esDeImporteVariable(_ draft: InboxDraft, in context: ModelContext) -> Bool {
        guard let id = draft.sourceScheduledPaymentID.flatMap(UUID.init(uuidString:)) else { return false }
        do {
            var descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate<ScheduledPayment> { $0.id == id })
            descriptor.fetchLimit = 1
            return try context.fetch(descriptor).first?.isVariableAmount ?? false
        } catch {
            #if DEBUG
            print("Avisos24PagoAutomatico: Error leyendo el pago del borrador: \(error)")
            #endif
            return true
        }
    }

    /// «Aprobar» desde el aviso (pide Face ID con el teléfono bloqueado: `authenticationRequired`). Solo con el borrador
    /// completo; si algo falla, avisa y el borrador sigue en la Bandeja.
    static func aprobar(clave: String) async {
        guard let context = ScheduledPaymentNotificationService.shared.modelContext,
              let draft = Avisos24AperturaBorrador.borrador(clave: clave, in: context) else { return }
        let nombre = draft.note
        let monto = YalaFormatterStatic.currency(value: abs(draft.amount ?? 0),
                                                 currencyCode: draft.displayCurrencyCode ?? "", isEstimate: false)
        guard Avisos24PagoAutomaticoLogica.ofreceAprobar(
            tieneCuenta: draft.account != nil, tieneSubcategoria: draft.subcategory != nil,
            pideFormulario: draft.requiresApprovalForm,
            esImporteVariable: esDeImporteVariable(draft, in: context)) else {
            await avisarQueSigueEnLaBandeja(nombre: nombre, clave: clave)
            return
        }
        DraftService.shared.setContext(context)
        do {
            _ = try DraftService.shared.approveDraft(draft, currencyConverter: CurrencyConverter.shared)
            await NotificationService.shared.sendNotification(
                title: Avisos24Text.PagoAutomatico.guardado(nombre, monto),
                body: Avisos24Text.PagoAutomatico.guardadoDetalle,
                deepLink: "records", tipo: .pagoGuardado)
        } catch {
            #if DEBUG
            print("Avisos24PagoAutomatico: Error al aprobar: \(error)")
            #endif
            await avisarQueSigueEnLaBandeja(nombre: nombre, clave: clave)
        }
    }

    private static func avisarQueSigueEnLaBandeja(nombre: String, clave: String) async {
        await NotificationService.shared.sendNotification(
            title: Avisos24Text.PagoAutomatico.espera(nombre),
            body: Avisos24Text.PagoAutomatico.esperaDetalle,
            deepLink: Avisos24PagoAutomaticoLogica.enlace(clave: clave),
            tipo: .pagoNoAprobado)
    }

    /// «Recordar en 1 hora»: el mismo aviso, una hora después (o al terminar el silencio, sin sonar).
    static func recordarEnUnaHora(_ request: UNNotificationRequest, now: Date = .now) async {
        guard let contenido = request.content.mutableCopy() as? UNMutableNotificationContent,
              let (fecha, interrupcion) = DecidirAviso24.programado(
                .pagoAutomatico, para: now.addingTimeInterval(3600), ajustes: Ajustes24Almacen.leer()) else { return }
        Avisos24Envio.aplicar(interrupcion, tipo: .pagoAutomatico, a: contenido)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, fecha.timeIntervalSince(now)), repeats: false)
        do {
            try await UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: request.identifier, content: contenido, trigger: trigger))
        } catch {
            #if DEBUG
            print("Avisos24PagoAutomatico: Error al recordar: \(error)")
            #endif
        }
    }
}
