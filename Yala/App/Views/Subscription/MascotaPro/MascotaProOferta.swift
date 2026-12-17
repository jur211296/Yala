//
//  MascotaProOferta.swift
//  Yala
//
//  Puntos 17 y 18 de la mascota Yala IA (pieza 7, card YAL-453). Yala IA presenta Pro en el sitio de la estrella y,
//  junto al icono de una función Pro, la presenta. Solo en la oferta y en la hoja de la función: nunca en la hoja de
//  cobro de Apple, al cancelar ni con cuentas atrás. Solo mira la maestra (`MascotaSitio.pro`).
//

import SwiftUI

/// La Gota en el sitio de la estrella, o la estrella de siempre con la mascota apagada.
struct MascotaProEstrella: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if appPreferences.muestraMascota(en: .pro) {
            MascotaGota(estado: .insigniaPro, lado: 32, paleta: MascotaPaleta(tema: theme), animada: true)
        } else {
            YalaSpark(size: .large, animated: false, solid: true)
                .accessibilityHidden(true)
        }
    }
}

/// «Te aviso 2 días antes de que termine la prueba.»: lo que dice Yala IA en la oferta. Solo si el aviso de verdad se
/// agenda (`SetupCompleteTrialOfferLogic`: permiso de avisos y la fecha del aviso aún por llegar) y el plan elegido
/// trae prueba; si no, no se promete.
enum MascotaProAvisoLogic {
    static func dice(mascota: Bool, puedeAvisar: Bool, cobro: Date?, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard mascota, puedeAvisar, let cobro,
              let aviso = SetupCompleteTrialOfferLogic.reminderDate(chargeDate: cobro, calendar: calendar) else { return false }
        return SetupCompleteTrialOfferLogic.schedulesReminder(at: aviso, now: now)
    }
}

/// La línea del aviso bajo la cabecera de la oferta. El permiso lo mide quien la monta (`midePermisoDeAvisos`), en un
/// contenedor que siempre existe: el `.task` de un `Group` vacío no corre (`swiftui-ds.md`).
struct MascotaProAvisoLinea: View {
    /// El primer cobro del plan elegido; `nil` sin prueba.
    let cobro: Date?
    let puedeAvisar: Bool
    var alignment: TextAlignment = .leading

    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if MascotaProAvisoLogic.dice(mascota: appPreferences.muestraMascota(en: .pro), puedeAvisar: puedeAvisar, cobro: cobro) {
            Text(MascotaPresupuestosText.Pro.aviso)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .multilineTextAlignment(alignment)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mascota_pro_aviso")
        }
    }
}

extension View {
    /// Mide, sin pedirlo nunca, si hay permiso de avisos para prometer el aviso antes del cobro.
    func midePermisoDeAvisos(_ puedeAvisar: Binding<Bool>) -> some View {
        task {
            #if DEBUG
            // `-uitest-notifications-authorized`: el simulador no deja dar el permiso de avisos sin el diálogo de iOS.
            if UITestHooks.isActive, ProcessInfo.processInfo.arguments.contains("-uitest-notifications-authorized") {
                puedeAvisar.wrappedValue = true
                return
            }
            #endif
            puedeAvisar.wrappedValue = SetupCompleteTrialOfferLogic.canScheduleReminder(
                await NotificationService.shared.checkPermissionStatus())
        }
    }
}

/// Punto 18: la Gota junto al icono de la función Pro, en la hoja de la función. Con la mascota apagada, nada.
struct MascotaProFuncion: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if appPreferences.muestraMascota(en: .pro) {
            MascotaGota(estado: .insigniaPro, lado: 40, paleta: MascotaPaleta(tema: theme), animada: true)
        }
    }
}
