//
//  BandejaIAAvisoLogic.swift
//  Yala
//
//  Aviso de la Bandeja para aceptar el permiso de IA (opción A de Jürgen del 4-dic-2026, ticket
//  `2026-12-04-bandeja-aviso-permiso-de-ia`). Con la capa de IA liviana encendida y sin el permiso vigente, los cargos
//  que llegan se quedan con la lectura local (`BandejaIAServicio.lanzar`). El aviso lo dice arriba de la Bandeja y abre
//  el permiso con su texto de siempre; se puede cerrar y vuelve a los 30 días.
//
//  La fecha del cierre vive en `UserDefaults` con clave propia, fuera de `AppPreferences`: es de este teléfono y no
//  viaja (cerrarlo aquí no lo cierra en otro).
//

import Foundation

enum BandejaIAAvisoLogic {

    /// Cuánto tarda en volver un aviso cerrado.
    static let reappearInterval: TimeInterval = 30 * 24 * 60 * 60

    /// Dónde se apunta el cierre.
    static let dismissedAtKey = "bandejaIAAviso.dismissedAt"

    /// ¿Se ve el aviso? Solo con la capa encendida, sin el permiso vigente y sin un cierre de hace menos de 30 días.
    /// Un cierre «en el futuro» (se cerró con el reloj adelantado) lo esconde como mucho 30 días más: no para siempre.
    static func shows(layerOn: Bool, hasCurrentConsent: Bool, dismissedAt: Date?, now: Date) -> Bool {
        guard layerOn, !hasCurrentConsent else { return false }
        guard let dismissedAt else { return true }
        let elapsed = now.timeIntervalSince(dismissedAt)
        if elapsed < 0 { return -elapsed > reappearInterval }
        return elapsed >= reappearInterval
    }

    /// El último cierre apuntado en este teléfono. Se guarda en segundos desde 1970: `0` (o nada) es «nunca se cerró», y
    /// así una prueba de interfaz lo deja de fábrica con el argumento `-bandejaIAAviso.dismissedAt 0`.
    static func dismissedAt(in defaults: UserDefaults) -> Date? {
        let seconds = defaults.double(forKey: dismissedAtKey)
        return seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
    }

    /// Apunta el cierre: el aviso no vuelve hasta dentro de 30 días.
    static func recordDismissal(in defaults: UserDefaults, now: Date) {
        defaults.set(now.timeIntervalSince1970, forKey: dismissedAtKey)
    }

    /// Lo que mira la Bandeja, con las fuentes de verdad de producción.
    @MainActor
    static func showsNow(defaults: UserDefaults = .standard, now: Date = .now) -> Bool {
        shows(
            layerOn: BandejaIAInterruptor.encendida,
            hasCurrentConsent: AIConsentRevision.hasCurrentProcessingConsent(defaults),
            dismissedAt: dismissedAt(in: defaults),
            now: now
        )
    }
}
