//
//  ConciliadorEntradaFila.swift
//  Yala
//
//  La entrada al conciliador en la hoja de la cuenta (decisión de Jürgen del 9-dic-2026): «Comparar con tu estado de
//  cuenta», con «1 gratis al mes» si la del mes no se usó o «Pro» si ya se usó.
//

import SwiftUI

struct ConciliadorEntradaFila: View {
    let acceso: ConciliadorLogica.Acceso
    let accion: () -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Con texto de accesibilidad la insignia baja bajo el título: a su lado lo partía sílaba a sílaba.
    private var tituloEInsignia: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.xxs))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
    }

    var body: some View {
        Button(action: accion) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(DS.Typography.title3)
                    .foregroundStyle(theme.onAccent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(theme.accent))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    tituloEInsignia {
                        Text(ConciliadorTexto.entradaTitulo)
                            .font(DS.Typography.bodyBold)
                            .foregroundStyle(.thPrimaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        insignia
                            .fixedSize()
                    }
                    Text(ConciliadorTexto.entradaSubtitulo)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: DS.Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.chevron)
                    .foregroundStyle(.thSecondaryText)
                    .accessibilityHidden(true)
            }
            .padding(DS.Spacing.md)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("account_detail_reconcile")
    }

    @ViewBuilder
    private var insignia: some View {
        switch acceso {
        case .regalo:
            Text(ConciliadorTexto.insigniaRegalo)
                .font(DS.Typography.badgeLabel)
                .foregroundStyle(Color.white)
                .padding(.horizontal, DS.Spacing.sm)
                .padding(.vertical, DS.Spacing.xxs)
                .background(Capsule().fill(Color.incomeFill))
                .accessibilityIdentifier("account_detail_reconcile_gift")
        case .oferta:
            Text(ConciliadorTexto.insigniaPro)
                .font(DS.Typography.badgeLabel)
                .foregroundStyle(Color.proGoldInk)
                .padding(.horizontal, DS.Spacing.sm)
                .padding(.vertical, DS.Spacing.xxs)
                .background(Capsule().fill(Color.proGold))
                .accessibilityIdentifier("account_detail_reconcile_pro")
        case .libre:
            EmptyView()
        }
    }
}

/// Las dos presentaciones del conciliador desde la hoja de la cuenta: el conciliador y la oferta de Pro. El modelo lo
/// guarda quien presenta (la lectura cuesta IA) y se suelta en el `onDismiss`, nunca en un `onDisappear` del contenido.
struct ConciliadorPresentaciones: ViewModifier {
    @Binding var conciliador: ConciliadorModelo?
    @Binding var abierto: ConciliadorModelo?
    @Binding var muestraPro: Bool
    let alCerrar: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(item: $conciliador, onDismiss: cerrado) { modelo in
                ConciliadorView(modelo: modelo)
            }
            .proUpgradeSheet(isPresented: $muestraPro, feature: .imageInput, context: .proFeature, preview: .conciliador)
    }

    private func cerrado() {
        abierto?.descartarBorradores()
        abierto = nil
        alCerrar()
    }
}

extension ConciliadorLogica {
    /// El acceso de hoy a conciliar `principal`: Pro, la gratis del mes o la oferta. Si la del mes se gastó en esta misma
    /// cuenta se deja entrar: repetir ese período no gasta otra, y `ConciliadorModelo.leer` mira que sea el mismo.
    @MainActor
    static func accesoActual(_ principal: UUID) -> Acceso {
        let deEstaCuenta = principal.uuidString.lowercased() + "|"
        return acceso(isPro: FeatureGateService.shared.isProUser,
                      regaloUsado: !CupoGratis.shared.cabeConciliar { $0.hasPrefix(deEstaCuenta) })
    }

    /// La lectura que usa el conciliador: en DEBUG con la semilla, la inventada; si no, la de producción.
    @MainActor
    static func lectura(monedaPrincipal: String) -> EstadoDeCuentaLector.Lectura {
        #if DEBUG
        if let perfil = ConciliadorSemillaUITest.perfil { return ConciliadorSemillaUITest.lectura(perfil) }
        #endif
        return EstadoDeCuentaLector.lecturaDeProduccion(monedaPrincipal: monedaPrincipal)
    }
}
