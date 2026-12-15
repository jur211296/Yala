//
//  MascotaCabeceraTutorial.swift
//  Yala
//
//  Punto 4 de las maquetas de la mascota (pieza 4, card YAL-450): arriba de cada tutorial, la Gota, «Yala IA» y una línea
//  que dice qué hace Yala y qué no hace. Una sola vez por pantalla, y los pasos no cambian. Sale en el primer paso de las
//  guías de Integraciones y de Tutoriales, arriba de las guías por pasos (Apple Pay, Face ID, correo) y en cada mini
//  tutorial del paso 7 de Primeros pasos.
//
//  Con la mascota apagada (Ajustes › Personalización › Yala IA) no sale: es la voz de la mascota. La Gota va quieta (vive
//  dentro de un scroll) y la burbuja es sólida, sin vidrio (`.claude/rules/swiftui-ds.md`). Para VoiceOver, la Gota es
//  decoración y la burbuja se lee como un texto: «Yala IA. <línea>».
//

import SwiftUI

/// De qué trata un tutorial, para elegir su línea. El `rawValue` es el final de la clave de `MascotaAvisos.strings`.
enum MascotaCabeceraTema: String, CaseIterable, Sendable {
    case correos
    case avisos
    case applePay
    case ia
    case siri
    case faceID
    case registrar
    case cuentas
    case bandeja
    case grupos
    case presupuestos
    case pagos
    case inicio
    case graficas
    case panel
    case categorias
    case favoritos
    case compartir

    /// La de una guía de Integraciones.
    static func de(guia: IntegracionGuiaID) -> MascotaCabeceraTema {
        switch guia {
        case .avisos: .avisos
        case .applePay: .applePay
        case .correos: .correos
        case .ia: .ia
        case .siri: .siri
        }
    }

    /// La de un tutorial de «Aprende Yala». Los que van por una guía de Integraciones (correo, Apple Pay) la toman de
    /// ella; los que aún no abren nada (`.pronto`), ninguna.
    static func de(tutorial: Tutorial24) -> MascotaCabeceraTema? {
        switch tutorial {
        case .registrar: .registrar
        case .cuentas: .cuentas
        case .correo: .correos
        case .bandeja: .bandeja
        case .grupos: .grupos
        case .presupuestos: .presupuestos
        case .pagos: .pagos
        case .applePay: .applePay
        case .inicio: .inicio
        case .graficas: .graficas
        case .panel: .panel
        case .categorias: .categorias
        case .favoritos: .favoritos
        case .importar, .yalaIA: nil
        }
    }

    /// La de una guía por pasos (`YalaStepGuide`), por su clave de avance. Una guía que no esté aquí no lleva cabecera.
    static func de(progresoDeGuiaPorPasos id: String) -> MascotaCabeceraTema? {
        switch id {
        case StepGuideProgressStore.applePay: .applePay
        case StepGuideProgressStore.faceID: .faceID
        case StepGuideProgressStore.bankEmailGmail, StepGuideProgressStore.bankEmailOutlook,
             StepGuideProgressStore.bankEmailICloud: .correos
        default: nil
        }
    }

    /// La de un mini tutorial del paso 7 de Primeros pasos.
    static func de(metodo: HomeScreenTutorialLogic.Method) -> MascotaCabeceraTema {
        switch metodo {
        case .widget: .inicio
        case .applePay: .applePay
        case .share: .compartir
        case .mail: .correos
        case .siri: .siri
        case .ai: .ia
        }
    }
}

/// La cabecera: la Gota quieta a la izquierda y una burbuja con «Yala IA» y la línea.
struct MascotaCabeceraTutorial: View {
    let tema: MascotaCabeceraTema

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        if appPreferences.muestraMascota(en: .avisosTutoriales) {
            HStack(alignment: .top, spacing: DS.Spacing.sm) {
                MascotaGota(estado: .ayuda, lado: MascotaCabeceraTutorial.ladoGota, paleta: MascotaPaleta(tema: theme))
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(MascotaText.nombre)
                        .font(DS.Typography.labelSmall.weight(.semibold))
                        .foregroundStyle(.thAccentText)
                    Text(MascotaAvisosText.cabecera(tema))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("mascota_cabecera_tutorial")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// El lado de la Gota: un poco mayor que el avatar de burbuja (28), como la maqueta (≈ 42 pt en un iPhone de 390).
    static let ladoGota: CGFloat = 40
}
