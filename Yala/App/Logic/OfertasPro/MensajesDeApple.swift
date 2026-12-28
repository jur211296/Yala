//
//  MensajesDeApple.swift
//  Yala
//
//  Las hojas que la App Store enseña sola dentro de la app (cobro fallido, subida de precio, oferta de recuperación). Desde
//  que la app escucha `Message.messages`, el sistema deja de enseñarlas y le toca a ella: la de recuperación se frena,
//  porque saldría encima de «Vuelve a Yala Pro» con otra oferta (YAL-42), y las demás se enseñan en cuanto llegan. Callar
//  una subida de precio o un cobro fallido le costaría Pro a la persona.
//

import StoreKit
import UIKit

enum MensajesDeApple {

    static func seEnsena(_ motivo: StoreKit.Message.Reason) -> Bool { motivo != .winBackOffer }

    static func escuchar() -> Task<Void, Never> {
        Task { @MainActor in
            for await mensaje in StoreKit.Message.messages {
                #if DEBUG
                print("MensajesDeApple: motivo \(mensaje.reason.rawValue), se enseña: \(seEnsena(mensaje.reason))")
                #endif
                guard seEnsena(mensaje.reason), let escena = await escenaActiva() else { continue }
                do {
                    try mensaje.display(in: escena)
                } catch {
                    #if DEBUG
                    print("MensajesDeApple: Error: \(error)")
                    #endif
                }
            }
        }
    }

    /// La ventana delante. Si el mensaje llega con la app aún arrancando, espera a que una se active.
    private static func escenaActiva() async -> UIWindowScene? {
        if let escena = escenaDelante { return escena }
        for await _ in NotificationCenter.default.notifications(named: UIScene.didActivateNotification).map({ _ in () }) {
            if let escena = escenaDelante { return escena }
        }
        return nil
    }

    private static var escenaDelante: UIWindowScene? {
        UIApplication.shared.connectedScenes
            .first { $0.activationState == .foregroundActive && $0 is UIWindowScene } as? UIWindowScene
    }
}
