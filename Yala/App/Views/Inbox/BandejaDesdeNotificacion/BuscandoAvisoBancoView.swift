//
//  BuscandoAvisoBancoView.swift
//  Yala
//
//  «Buscando el movimiento del banco…» mientras dura `BusquedaAvisoBanco` (ticket
//  `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`): mejor eso que una Bandeja vacía en silencio. Dos formas:
//  en lugar del vacío, o como aviso encima de los borradores que ya hay.
//
//  Si la búsqueda se acaba sin encontrarlo, el aviso se queda y lo dice (ticket
//  `2026-12-07-movimiento-banco-perdido-bandeja`): sin la rueda, «Aparecerá aquí en cuanto llegue.» y «Reintentar».
//  Antes desaparecía sin decir nada y la persona no sabía si el movimiento se había perdido.
//
//  Con la mascota (y «Vacíos, errores y carga» encendido), la Gota descansa en su bandeja mientras se busca, despierta con
//  «¡Llegó!» cuando aparece y se queda despierta con «Reintentar» si no llega (maqueta C5, card YAL-727). Apagada, la rueda
//  y el reloj de siempre, sin «¡Llegó!».
//

import SwiftUI

struct BuscandoAvisoBancoView: View {

    enum Forma {
        /// En lugar de «No tienes pendientes».
        case vacio
        /// Encima de la lista.
        case aviso
    }

    enum Estado {
        /// La búsqueda sigue: rueda y «Buscando…».
        case buscando
        /// La búsqueda se acabó sin encontrarlo: lo dice y ofrece reintentar.
        case sinLlegar
        /// Acaba de aparecer: solo con la Gota, un momento, con la fila ya en la lista.
        case llego

        var gota: GotaEnSuBandejaEstado {
            switch self {
            case .buscando: .dormida
            case .sinLlegar: .noLlega
            case .llego: .llego
            }
        }

        var titulo: String {
            switch self {
            case .buscando: L10n.Inbox.bankSearchTitle
            case .sinLlegar: MascotaEsperas3Texto.avisoTodaviaNo
            case .llego: MascotaEsperas3Texto.avisoLlego
            }
        }

        var detalle: String {
            self == .llego ? MascotaEsperas3Texto.avisoRevisalo : L10n.Inbox.bankSearchMessage
        }

        /// El id de lo que se lee, para las pruebas de interfaz: los de siempre y uno nuevo.
        var identificador: String {
            switch self {
            case .buscando: "inbox_bank_search"
            case .sinLlegar: "inbox_bank_not_arrived"
            case .llego: "inbox_bank_arrived"
            }
        }
    }

    /// El interruptor que manda sobre esta Gota: el mismo de la Bandeja vacía.
    static let sitio: MascotaSitio = .vaciosErroresCarga

    let forma: Forma
    var estado: Estado = .buscando
    var alReintentar: () -> Void = {}

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if appPreferences.muestraMascota(en: Self.sitio) {
            conGota
        } else {
            sinGota
        }
    }

    // MARK: - Con la Gota

    @ViewBuilder
    private var conGota: some View {
        Group {
            switch forma {
            case .vacio:
                VStack(spacing: DS.Spacing.lg) {
                    GotaEnSuBandeja(estado: estado.gota, escala: tipoDeLetra.isAccessibilitySize ? 0.6 : 1)
                    texto(alineacion: .center)
                }
                .padding(.horizontal, DS.Spacing.xl)
            case .aviso:
                let columnas = tipoDeLetra.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.sm))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: DS.Spacing.md))
                columnas {
                    GotaEnSuBandeja(estado: estado.gota, escala: GotaEnSuBandeja.escalaCompacta)
                    texto(alineacion: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, DS.Spacing.md)
                .padding(.trailing, DS.Spacing.md)
                .padding(.leading, DS.Spacing.sm)
                .contentControlFill(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            }
        }
        .dsAnimation(DS.Animation.appear, value: estado, reduceMotion: reducirMovimiento)
    }

    private func texto(alineacion: HorizontalAlignment) -> some View {
        let centrado = alineacion == .center
        return VStack(alignment: alineacion, spacing: DS.Spacing.sm) {
            VStack(alignment: alineacion, spacing: DS.Spacing.xxs) {
                Text(estado.titulo)
                    .font(centrado ? DS.Typography.title3 : DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                Text(estado.detalle)
                    .font(centrado ? DS.Typography.subheadline : DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
            }
            .multilineTextAlignment(centrado ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(estado.identificador)
            if estado == .sinLlegar { botonReintentarConGota }
        }
    }

    private var botonReintentarConGota: some View {
        Button {
            DS.Haptic.selection()
            alReintentar()
        } label: {
            Text(L10n.Action.retry)
                .font(DS.Typography.label)
                .foregroundStyle(.thPrimaryText)
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xs)
                .frame(minHeight: 36) // A11Y-DT: alto de la cápsula de la maqueta; crece con el texto
                .background(Color(.tertiarySystemFill), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("inbox_bank_search_retry")
    }

    // MARK: - Con la mascota apagada

    @ViewBuilder
    private var sinGota: some View {
        switch (forma, estado) {
        case (_, .llego):
            EmptyView()
        case (.vacio, .buscando):
            VStack(spacing: DS.Spacing.md) {
                ProgressView()
                    .controlSize(.large)
                Text(L10n.Inbox.bankSearchTitle)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                Text(L10n.Inbox.bankSearchMessage)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, DS.Spacing.xl)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("inbox_bank_search")
        case (.vacio, .sinLlegar):
            VStack(spacing: DS.Spacing.md) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thSecondaryText)
                    .accessibilityHidden(true)
                Text(L10n.Inbox.bankSearchMessage)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("inbox_bank_not_arrived")
                botonReintentar
            }
            .padding(.horizontal, DS.Spacing.xl)
        case (.aviso, .buscando):
            HStack(alignment: .center, spacing: DS.Spacing.md) {
                ProgressView()
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Inbox.bankSearchTitle)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.thPrimaryText)
                    Text(L10n.Inbox.bankSearchMessage)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .contentControlFill(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("inbox_bank_search")
        case (.aviso, .sinLlegar):
            HStack(alignment: .center, spacing: DS.Spacing.md) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(.thSecondaryText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Inbox.bankSearchMessage)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.thPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("inbox_bank_not_arrived")
                    botonReintentar
                }
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .contentControlFill(RoundedRectangle(cornerRadius: DS.Radius.lg))
        }
    }

    /// «Reintentar»: vuelve a preguntar a la cola y a la nube por ese movimiento.
    private var botonReintentar: some View {
        Button {
            DS.Haptic.selection()
            alReintentar()
        } label: {
            Text(L10n.Action.retry)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(theme.accentText)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("inbox_bank_search_retry")
    }
}
