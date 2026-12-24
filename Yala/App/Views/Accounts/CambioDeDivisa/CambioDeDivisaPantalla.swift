//
//  CambioDeDivisaPantalla.swift
//  Yala
//
//  Cuentas 2.4 · la pantalla que tapa el formulario de la cuenta mientras se cambia su divisa (punto 7 de las maquetas,
//  propuesta B1 «tapa»: `docs/propuestas/cuentas-2-4/index.html`, `phDv`). Sustituye al velo con una rueda sin avance,
//  sin Cancelar y sin salida (ticket `account-currency-conversion-overlay-has-no-ceiling`).
//
//  Cuatro caras, todas del mismo `CambioDeDivisaAvance`:
//  - convirtiendo: porcentaje, barra, los tres pasos con su cifra, el tiempo que falta y «Cancelar»;
//  - terminada: el resumen y «Listo»;
//  - cancelada: «No se cambió nada» y «Volver»;
//  - sin conexión: no se empezó, y por qué.
//

import SwiftUI

struct CambioDeDivisaPantalla: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences
    let avance: CambioDeDivisaAvance
    let onCancel: () -> Void
    let onClose: () -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: DS.Spacing.lg) {
                    Spacer(minLength: DS.Spacing.xl)
                    tarjeta
                        .gotaSentada(conMascota ? DivisaConGota.estado(avance.fase) : nil)
                    Spacer(minLength: DS.Spacing.xl)
                }
                .padding(.horizontal, DS.Spacing.lg)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .yalaScreenBackground(.subtle)
        .accessibilityIdentifier("account_currency_converting")
    }

    /// La Gota sentada en la tarjeta (maqueta C2, card YAL-728).
    private var conMascota: Bool { appPreferences.muestraMascota(en: .vaciosErroresCarga) }

    @ViewBuilder
    private var tarjeta: some View {
        VStack(spacing: DS.Spacing.lg) {
            switch avance.fase {
            case .tasas, .registros, .guardando:
                convirtiendo
            case let .terminada(resumen):
                terminada(resumen)
            case .cancelada:
                cancelada
            case .sinConexion:
                sinConexion
            }
        }
        .padding(DS.Spacing.xl)
        .frame(maxWidth: .infinity)
        .solidCard()
    }

    // MARK: - Convirtiendo

    private var convirtiendo: some View {
        VStack(spacing: DS.Spacing.md) {
            Text(CambioDeDivisaTexto.titulo(hacia: avance.hacia))
                .font(DS.Typography.headline)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text(verbatim: "\(avance.porcentaje) %")
                .font(DS.Typography.panelHeroAmount)
                .monospacedDigit()
                .accessibilityHidden(true)

            ProgressView(value: avance.fraccion)
                .tint(.accentColor)
                .accessibilityLabel(CambioDeDivisaTexto.accesibilidadAvance)
                .accessibilityValue(Text(verbatim: "\(avance.porcentaje) %"))
                .accessibilityIdentifier("cambio_divisa_barra")

            VStack(spacing: DS.Spacing.sm) {
                ForEach(avance.pasos, id: \.self) { paso in
                    filaDePaso(paso)
                }
            }
            .padding(.top, DS.Spacing.xs)

            TimelineView(.periodic(from: .now, by: 1)) { contexto in
                if let segundos = avance.segundosQueFaltan(ahora: contexto.date) {
                    Text(CambioDeDivisaTexto.quedan(segundos: segundos))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("cambio_divisa_quedan")
                }
            }

            Text(CambioDeDivisaTexto.nota(desde: avance.desde))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            YalaSecondaryButton(
                L10n.Common.cancel,
                isDisabled: !avance.sePuedeCancelar,
                destructive: true,
                action: onCancel
            )
            .accessibilityIdentifier("cambio_divisa_cancelar")
        }
    }

    private func filaDePaso(_ paso: CambioDeDivisaAvance.Paso) -> some View {
        let estado = avance.estado(de: paso)
        return HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
            Image(systemName: icono(estado))
                .foregroundStyle(estado == .hecho ? DS.Semantic.successForeground : .secondary)
                .accessibilityHidden(true)
            // A tamaños de accesibilidad el detalle baja a su propia línea: al lado partía el nombre del paso.
            let detalleEnCurso = estado == .enCurso ? detalle(paso) : nil
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    nombreDePaso(paso, estado: estado)
                    if let detalleEnCurso { textoDeDetalle(detalleEnCurso) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                nombreDePaso(paso, estado: estado)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let detalleEnCurso { textoDeDetalle(detalleEnCurso) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cambio_divisa_paso_\(identificador(paso))")
        .accessibilityValue(Text(estadoAccesible(estado)))
    }

    private func nombreDePaso(_ paso: CambioDeDivisaAvance.Paso, estado: CambioDeDivisaAvance.EstadoPaso) -> some View {
        Text(nombre(paso))
            .font(conMascota && estado == .enCurso ? DS.Typography.subheadlineEmphasized : DS.Typography.subheadline)
            .foregroundStyle(estado == .pendiente ? .secondary : .primary)
    }

    private func textoDeDetalle(_ detalle: String) -> some View {
        Text(detalle)
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
    }

    private func icono(_ estado: CambioDeDivisaAvance.EstadoPaso) -> String {
        switch estado {
        case .hecho: "checkmark.circle.fill"
        case .enCurso: "circle.dotted"
        case .pendiente: "circle"
        }
    }

    private func nombre(_ paso: CambioDeDivisaAvance.Paso) -> String {
        switch paso {
        case .tasas: CambioDeDivisaTexto.pasoTasas
        case .registros: CambioDeDivisaTexto.pasoRegistros
        case .guardar: CambioDeDivisaTexto.pasoGuardar
        }
    }

    private func detalle(_ paso: CambioDeDivisaAvance.Paso) -> String? {
        switch (paso, avance.fase) {
        case let (.tasas, .tasas(hechos, total)): CambioDeDivisaTexto.detalleTasas(hechos, de: total)
        case let (.registros, .registros(hechos, total)): CambioDeDivisaTexto.detalleRegistros(hechos, de: total)
        default: nil
        }
    }

    private func identificador(_ paso: CambioDeDivisaAvance.Paso) -> String {
        switch paso {
        case .tasas: "tasas"
        case .registros: "registros"
        case .guardar: "guardar"
        }
    }

    /// Para VoiceOver y para el XCUITest: el estado del paso en palabras fijas.
    private func estadoAccesible(_ estado: CambioDeDivisaAvance.EstadoPaso) -> String {
        switch estado {
        case .hecho: "✓"
        case .enCurso: detalleEnCurso ?? "…"
        case .pendiente: "·"
        }
    }

    private var detalleEnCurso: String? {
        switch avance.fase {
        case let .tasas(hechos, total): CambioDeDivisaTexto.detalleTasas(hechos, de: total)
        case let .registros(hechos, total): CambioDeDivisaTexto.detalleRegistros(hechos, de: total)
        default: nil
        }
    }

    // MARK: - Terminada

    private func terminada(_ resumen: CambioDeDivisaAvance.Resumen) -> some View {
        VStack(spacing: DS.Spacing.md) {
            // Con la mascota, la Gota celebra en lugar del ✓.
            if !conMascota {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 44)) // A11Y-DT: icono de estado, no texto
                    .foregroundStyle(DS.Semantic.successForeground)
                    .accessibilityHidden(true)
            }

            Text(CambioDeDivisaTexto.Terminada.titulo(cuenta: avance.nombreCuenta, hacia: avance.hacia))
                .font(DS.Typography.headline)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("cambio_divisa_terminada")

            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(CambioDeDivisaTexto.Terminada.registros(resumen.registros))
                if resumen.aproximados > 0 {
                    Text(CambioDeDivisaTexto.Terminada.aproximados(resumen.aproximados))
                }
                if resumen.planes > 0 {
                    Text(CambioDeDivisaTexto.Terminada.planes(resumen.planes))
                }
                if resumen.borradores > 0 {
                    Text(CambioDeDivisaTexto.Terminada.borradores(resumen.borradores))
                }
            }
            .font(DS.Typography.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)

            YalaPrimaryButton(CambioDeDivisaTexto.Terminada.listo, action: onClose)
                .accessibilityIdentifier("cambio_divisa_listo")
        }
    }

    // MARK: - Cancelada

    private var cancelada: some View {
        VStack(spacing: DS.Spacing.md) {
            Image(systemName: "arrow.uturn.backward.circle")
                .font(.system(size: 44)) // A11Y-DT: icono de estado, no texto
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text(CambioDeDivisaTexto.Cancelada.titulo)
                .font(DS.Typography.headline)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("cambio_divisa_cancelada")

            Text(CambioDeDivisaTexto.Cancelada.cuerpo(cuenta: avance.nombreCuenta, desde: avance.desde))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            YalaPrimaryButton(CambioDeDivisaTexto.Cancelada.volver, action: onClose)
                .accessibilityIdentifier("cambio_divisa_volver")
        }
    }

    // MARK: - Sin conexión

    private var sinConexion: some View {
        VStack(spacing: DS.Spacing.md) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 40)) // A11Y-DT: icono de estado, no texto
                .foregroundStyle(DS.Semantic.warningForeground)
                .accessibilityHidden(true)

            Text(CambioDeDivisaTexto.SinConexion.titulo)
                .font(DS.Typography.headline)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("cambio_divisa_sin_conexion")

            Text(CambioDeDivisaTexto.SinConexion.cuerpo)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            YalaPrimaryButton(L10n.Common.understood, action: onClose)
                .accessibilityIdentifier("cambio_divisa_entendido")
        }
    }
}
