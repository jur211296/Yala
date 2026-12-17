//
//  SkeletonView.swift
//  Yala
//
//  Skeleton loading views for widget placeholders.
//

import SwiftUI

// MARK: - Generic Widget Skeleton

struct WidgetSkeleton: View {
    let height: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: DS.Radius.lg)
            .fill(.thSecondaryText.opacity(0.1))
            .frame(height: height)
            .shimmer()
    }
}

// MARK: - Trend Card Skeleton

struct TrendWidgetSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            HStack {
                RoundedRectangle(cornerRadius: DS.Radius.sm)
                    .fill(.thSecondaryText.opacity(0.15))
                    .frame(width: 120, height: 20)
                Spacer()
                RoundedRectangle(cornerRadius: DS.Radius.md)
                    .fill(.thSecondaryText.opacity(0.1))
                    .frame(width: 100, height: 28)
            }

            RoundedRectangle(cornerRadius: DS.Radius.sm)
                .fill(.thSecondaryText.opacity(0.15))
                .frame(width: 150, height: 32)

            RoundedRectangle(cornerRadius: DS.Radius.sm)
                .fill(.thSecondaryText.opacity(0.1))
                .frame(height: 180)
        }
        .padding(DS.Card.padding)
        .background(.thCard)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        .shimmer()
    }
}

// MARK: - Cash Flow Skeleton

struct CashFlowSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            RoundedRectangle(cornerRadius: DS.Radius.sm)
                .fill(.thSecondaryText.opacity(0.15))
                .frame(width: 100, height: 18)

            HStack(spacing: DS.Spacing.lg) {
                ForEach(0..<2, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: DS.Radius.sm)
                        .fill(.thSecondaryText.opacity(0.1))
                        .frame(height: 60)
                }
            }

            RoundedRectangle(cornerRadius: DS.Radius.sm)
                .fill(.thSecondaryText.opacity(0.1))
                .frame(height: 120)
        }
        .padding(DS.Card.padding)
        .background(.thCard)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        .shimmer()
    }
}

// MARK: - Latest Records Skeleton

struct LatestRecordsSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            RoundedRectangle(cornerRadius: DS.Radius.sm)
                .fill(.thSecondaryText.opacity(0.15))
                .frame(width: 120, height: 18)

            ForEach(0..<4, id: \.self) { _ in
                HStack {
                    Circle()
                        .fill(.thSecondaryText.opacity(0.1))
                        .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        RoundedRectangle(cornerRadius: DS.Radius.xs)
                            .fill(.thSecondaryText.opacity(0.15))
                            .frame(width: 100, height: 14)
                        RoundedRectangle(cornerRadius: DS.Radius.xs)
                            .fill(.thSecondaryText.opacity(0.1))
                            .frame(width: 60, height: 12)
                    }
                    Spacer()
                    RoundedRectangle(cornerRadius: DS.Radius.xs)
                        .fill(.thSecondaryText.opacity(0.15))
                        .frame(width: 60, height: 16)
                }
            }
        }
        .padding(DS.Card.padding)
        .background(.thCard)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        .shimmer()
    }
}

// MARK: - Categories Pie Skeleton

struct CategoriesPieSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            RoundedRectangle(cornerRadius: DS.Radius.sm)
                .fill(.thSecondaryText.opacity(0.15))
                .frame(width: 100, height: 18)

            HStack(spacing: DS.Spacing.xl) {
                Circle()
                    .fill(.thSecondaryText.opacity(0.1))
                    .frame(width: 120, height: 120)

                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    ForEach(0..<4, id: \.self) { _ in
                        HStack {
                            Circle()
                                .fill(.thSecondaryText.opacity(0.15))
                                .frame(width: 12, height: 12)
                            RoundedRectangle(cornerRadius: DS.Radius.xs)
                                .fill(.thSecondaryText.opacity(0.1))
                                .frame(width: 60, height: 12)
                        }
                    }
                }
            }
        }
        .padding(DS.Card.padding)
        .background(.thCard)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        .shimmer()
    }
}

// MARK: - Panel con datos (mientras carga)

/// La forma de un Panel con datos: saldo, acciones, una cuenta, la gráfica y los últimos registros. La pinta el Panel
/// mientras carga si la última carga terminó con cuentas o registros (`PanelSkeletonMemory`): el esqueleto redactado del
/// Panel vacío enseñaba el bloque rosado de «Crea tu primera cuenta» a quien ya usa Yala a diario (Jürgen, 28-nov-2026).
/// No lleva ningún dato: solo bloques grises.
///
/// Si la carga pasa de 10 s, Yala IA aparece dentro de la tarjeta grande y dice «Traigo tus datos de iCloud; puede tardar
/// un poco.» (punto 23 de la mascota, card YAL-452). Antes, nada. Con la mascota apagada en «Vacíos, errores y carga»,
/// el esqueleto de siempre.
struct PanelDataShapeSkeleton: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme
    @State private var cargaLenta = false
    /// En un iPhone bajo (SE) la mitad inferior de la tarjeta queda bajo la barra de pestañas: ahí el aviso va arriba.
    @State private var pantallaBaja = false

    private var diceCargaLenta: Bool {
        cargaLenta && appPreferences.muestraMascota(en: .vaciosErroresCarga)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    RoundedRectangle(cornerRadius: DS.Radius.sm)
                        .fill(.thSecondaryText.opacity(0.15))
                        .frame(width: 110, height: 16)
                    RoundedRectangle(cornerRadius: DS.Radius.sm)
                        .fill(.thSecondaryText.opacity(0.18))
                        .frame(width: 200, height: 40)
                    RoundedRectangle(cornerRadius: DS.Radius.sm)
                        .fill(.thSecondaryText.opacity(0.1))
                        .frame(width: 160, height: 14)
                }
                HStack(spacing: DS.Spacing.lg) {
                    ForEach(0..<4, id: \.self) { _ in
                        Circle()
                            .fill(.thSecondaryText.opacity(0.12))
                            .frame(width: 52, height: 52)
                            .frame(maxWidth: .infinity)
                    }
                }
                HStack(spacing: DS.Spacing.md) {
                    RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                        .fill(.thSecondaryText.opacity(0.12))
                        .frame(height: 120)
                    RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                        .fill(.thSecondaryText.opacity(0.08))
                        .frame(width: 60, height: 120)
                }
                TrendWidgetSkeleton()
                    .overlay(alignment: pantallaBaja ? .top : .bottom) {
                        if diceCargaLenta {
                            cargaLentaAviso
                        }
                    }
                LatestRecordsSkeleton()
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.top, DS.Spacing.lg)
            .shimmer()
        }
        .scrollDisabled(true)
        .onGeometryChange(for: Bool.self) { $0.size.height < 700 } action: { pantallaBaja = $0 }
        // Un solo elemento para VoiceOver, en vez de bloques sin nombre: «Cargando…», o la frase de Yala IA.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(diceCargaLenta ? MascotaVaciosText.cargaLenta : L10n.Common.loading)
        .task {
            do { try await Task.sleep(for: MascotaVaciosReglas.esperaCargaLenta) } catch { return }
            cargaLenta = true
        }
    }

    /// La Gota sincronizando y la frase, centradas en el bloque de la gráfica del esqueleto.
    private var cargaLentaAviso: some View {
        VStack(spacing: DS.Spacing.md) {
            MascotaGota(estado: .sincronizando, lado: MascotaLado.mediano, paleta: MascotaPaleta(tema: theme), animada: true)
            Text(MascotaVaciosText.cargaLenta)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, DS.Spacing.xl)
        .padding(.vertical, pantallaBaja ? DS.Card.padding : DS.Card.padding + DS.Spacing.xl)
        .accessibilityIdentifier("panel_skeleton_slow_load")
        .transition(.opacity)
    }
}

/// El esqueleto del Panel: con datos en la última carga, la forma de un Panel con filas encima del Panel (montado,
/// oculto y sin toques, para que sus `onAppear` y observadores sigan como siempre); si no, el esqueleto de siempre.
struct PanelLoadingSkeletonModifier: ViewModifier {
    let isLoading: Bool
    let showsDataShape: Bool

    func body(content: Content) -> some View {
        if showsDataShape {
            ZStack {
                content
                    .opacity(isLoading ? 0 : 1)
                    .allowsHitTesting(!isLoading)
                    .accessibilityHidden(isLoading)
                if isLoading {
                    PanelDataShapeSkeleton()
                        .transition(.loadingPlaceholder)
                        .zIndex(1)
                        .accessibilityIdentifier("panel_data_shape_skeleton")
                }
            }
        } else {
            content.yalaSkeleton(isLoading)
        }
    }
}

extension View {
    /// El esqueleto del Panel según lo que había en la última carga (`PanelSkeletonMemory`).
    func panelLoadingSkeleton(_ isLoading: Bool, showsDataShape: Bool) -> some View {
        modifier(PanelLoadingSkeletonModifier(isLoading: isLoading, showsDataShape: showsDataShape))
    }
}

// MARK: - Shimmer Modifier

struct ShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// El brillo corre solo con el esqueleto a la vista y la app activa (`animaSoloVisible`, lote 2 de eficiencia):
    /// Estadísticas monta su esqueleto desde el arranque, aunque nunca se abra.
    @State private var sweeping = false

    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { geometry in
                    if !reduceMotion {
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        .clear,
                                        .white.opacity(0.2),
                                        .clear,
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geometry.size.width * 0.5)
                            .offset(x: (sweeping ? 1 : 0) * geometry.size.width * 1.5 - geometry.size.width * 0.25)
                    }
                }
                .mask(content)
                // Card ehsu: implícita. El esqueleto vive casi siempre dentro de una pestaña, donde `ContentView` apaga
                // las transacciones y el `withAnimation` de antes dejaba el brillo quieto en su posición final.
                // Una pasada del brillo de izquierda a derecha, sin fin mientras se vea.
                .animation(sweeping ? .linear(duration: 1.5).repeatForever(autoreverses: false) : nil, value: sweeping)
            )
            .animaSoloVisible($sweeping, si: !reduceMotion)
    }
}

extension View {
    func shimmer() -> some View {
        modifier(ShimmerModifier())
    }
}
