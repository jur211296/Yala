//
//  ApplePayAutomationGuideView.swift
//  Yala
//
//  Desde 2.4 (Integraciones, parte 2) abre la guía de pasos exactos de un paso por pantalla (`IntegracionGuiaView`), con
//  «Cartera» en vez de «Wallet». Lo de abajo cuenta la historia de la pantalla anterior.
//
//  «Registrar con Apple Pay» como guía por pasos (`YalaStepGuide`, referencia del 2026-09-15). Hasta el 2026-10-02
//  era un carrusel de vídeo más en Tutoriales; es el único tutorial que se hace FUERA de Yala —en Atajos—, y por eso
//  el primero que pasa a la forma de la referencia (lo pidió Jürgen).
//
//  Lo que pone cada rasgo: los cuatro pasos y sus textos son los del tutorial; el primero abre Atajos y queda hecho al
//  abrirse; «Lo que vas a ver» es la captura de ese paso; la cabecera cuenta los pagos de Apple Pay que esperan en la
//  bandeja, que es la señal de que la automatización ya funciona.
//
//  Desde la auditoría UX 2.2 (lote 15, L15-9, opción C) los textos valen para el Atajos de iOS 26 y el de iOS 27 —en
//  27 «Automatización» dejó de ser una pestaña y vive en Biblioteca— y «Lo que vas a ver» son capturas de iOS 27
//  (`tutorial-applePay-stepN` en el catálogo de imágenes) en vez de los vídeos de iOS 26.
//

import SwiftData
import SwiftUI

struct ApplePayAutomationGuideView: View {
    static let applePayDraftsFilter: Predicate<InboxDraft> = {
        let source = DraftSourceType.applePay.rawValue
        return #Predicate<InboxDraft> { $0.sourceTypeRaw == source }
    }()

    var body: some View {
        IntegracionGuiaView(.applePay)
    }
}

/// Lo que la cabecera de la guía de Apple Pay sabe de verdad (lote 03 de las necesarias 2.3): si ya llegó algún pago y
/// cuándo el último. El contador de pendientes solo sale con alguno.
enum ApplePayGuideStatusLogic {
    static func lines(lastArrival: Date?, pendingCount: Int, locale: Locale = AppLocale.current) -> [String] {
        guard let lastArrival else { return [L10n.Tutorials.applePayNoPaymentYet] }
        let day = lastArrival.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))
        var lines = [L10n.Tutorials.applePayLastPayment(day)]
        if pendingCount > 0 { lines.append(L10n.Tutorials.applePayPendingDrafts(pendingCount)) }
        return lines
    }

    /// El aviso suave para quien ya tiene pagos de Apple Pay (atajo armado) y no ha hecho el paso de la tarjeta.
    static func cardUpdateLines(hasPayments: Bool, completedSteps: Int, totalSteps: Int) -> [String] {
        hasPayments && completedSteps < totalSteps ? [L10n.CuentaSolaAlLeer.ApplePay.updateShortcut] : []
    }
}
