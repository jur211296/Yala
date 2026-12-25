//
//  RestaurarConGota.swift
//  Yala
//
//  «Restaurar desde iCloud» con la Gota (maqueta C1, card YAL-728): ella trae los datos y las cifras suben con su nombre, en
//  la misma tarjeta que se ve al terminar. Solo pinta: la espera, sus conteos y su final los lleva `RestoreProgressView`.
//

import SwiftUI

enum RestaurarConGotaLogica {
    struct Fila: Equatable {
        let tipo: RestoreFoundRowsLogic.Kind
        /// `nil` mientras no ha llegado ninguno: se pinta «–».
        let cifra: Int?
    }

    /// Volvieron de verdad: iCloud terminó y trajo algo. Quien no tenía copia también termina, y a esa persona no se le
    /// puede decir que sus datos volvieron.
    static func volvieron(fase: OnboardingRestorePhase, cifras: ICloudAccountSummary?) -> Bool {
        fase == .completed && (cifras?.hasAnyData ?? false)
    }

    static func estado(fase: OnboardingRestorePhase, cifras: ICloudAccountSummary?) -> MascotaEstado {
        switch fase {
        case .connecting: .pensando
        case .importing: .sincronizando
        case .completed: volvieron(fase: fase, cifras: cifras) ? .loHizo : .reposo
        // Se acabó el tiempo y siguen llegando: ni celebra ni se da por terminado.
        case .partial: .sincronizando
        }
    }

    /// Las cuatro filas de la maqueta, siempre; los grupos solo si hay, como en la tarjeta del final.
    static func filas(fase: OnboardingRestorePhase, cifras: ICloudAccountSummary?) -> [Fila] {
        func cifra(_ cuantos: Int?) -> Int? {
            // Un cero solo se afirma cuando iCloud terminó: si se acabó el tiempo, aún puede llegar.
            guard let cuantos, cuantos > 0 else { return fase == .completed ? 0 : nil }
            return cuantos
        }
        var filas = [
            Fila(tipo: .transactions, cifra: cifra(cifras?.transactionsCount)),
            Fila(tipo: .accounts, cifra: cifra(cifras?.accountsCount)),
            Fila(tipo: .categories, cifra: cifra(cifras?.categoriesCount)),
            Fila(tipo: .budgets, cifra: cifra(cifras?.budgetsCount)),
        ]
        if let grupos = cifras?.groupsCount, grupos > 0 { filas.append(Fila(tipo: .groups, cifra: grupos)) }
        return filas
    }
}

struct RestaurarConGota<Barra: View>: View {
    let fase: OnboardingRestorePhase
    let cifras: ICloudAccountSummary?
    /// El texto de la fase, el de siempre.
    let textoDeFase: String
    @ViewBuilder let barra: Barra

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento

    private var volvieron: Bool { RestaurarConGotaLogica.volvieron(fase: fase, cifras: cifras) }
    private var terminado: Bool { OnboardingRestoreProgress.isTerminal(fase) }

    var body: some View {
        // Con scroll y alto mínimo: en un iPhone SE o con texto grande la tarjeta no cabe.
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: DS.Spacing.lg) {
                    GotaDeEspera(estado: RestaurarConGotaLogica.estado(fase: fase, cifras: cifras),
                                 lado: GotaDeEsperaLado.restaurar, sigue: !terminado, luz: .cuenta)
                        .mascotaContexto(.bienvenida)
                    textos
                    barra
                    tarjeta
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.lg)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var textos: some View {
        VStack(spacing: DS.Spacing.xs) {
            Text(volvieron ? MascotaEsperas4Texto.tusDatosVolvieron : textoDeFase)
                .font(DS.Typography.title2)
                .foregroundStyle(.primary)
                .contentTransition(.opacity)
                .accessibilityIdentifier("restaurar_gota_titulo")
            // Al terminar se va sin mover lo demás.
            Text(L10n.Welcome.Restore.searchingTip)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .opacity(terminado ? 0 : 1)
                .accessibilityHidden(terminado)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var tarjeta: some View {
        let filas = RestaurarConGotaLogica.filas(fase: fase, cifras: cifras)
        return VStack(spacing: 0) {
            ForEach(filas, id: \.tipo) { fila in
                if fila.tipo != filas.first?.tipo { Divider() }
                AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.xs, minSpacerLength: DS.Spacing.sm) {
                    SolidIconTile(systemName: fila.tipo.icon, fill: fila.tipo.fill, size: 32)
                    Text(fila.tipo.name)
                        .font(DS.Typography.body)
                        .foregroundStyle(.primary)
                } trailing: {
                    Text(fila.cifra.map { $0.formatted(.number) } ?? "–")
                        .font(DS.Typography.headline)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                }
                .padding(.vertical, DS.Spacing.sm)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(fila.cifra.map { fila.tipo.spokenCount($0) } ?? fila.tipo.name)
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.xs)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .dsAnimation(DS.Animation.number, value: filas, reduceMotion: reducirMovimiento)
    }
}
