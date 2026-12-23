//
//  FinancialScoreCompactCard.swift
//  Yala
//
//  La nota de salud en «Tus finanzas» del Panel, en una fila baja (lote 1 de la nota de salud, 11-nov-2026): la nota,
//  un mensaje breve con un paso concreto y, si la hay, la línea de lo que la nota no ve. Tocarla abre la hoja con el
//  desglose. Estadísticas › Resumen sigue con la tarjeta completa (`FinancialScoreView`).
//
//  Con la mascota encendida (pieza 4 de la revisión de la mascota, opción 7A, card YAL-623) lo dice Yala IA: la Gota de
//  56 pt a la izquierda y, en su globo, «Tu salud financiera está en 80.», el paso breve y la línea de lo que no ve, con
//  el anillo a la derecha. Apagada, la tarjeta de siempre.
//

import SwiftUI

struct FinancialScoreCompactCard: View {
    let score: FinancialScore
    let sessionState: SessionState
    var hasBudgets: Bool = false

    // A11Y-DT: el anillo crece con el tamaño del texto, como el de la tarjeta completa.
    @ScaledMetric(relativeTo: .title2) private var ringSize: CGFloat = 46

    @State private var showsDetail = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences

    /// El interruptor de «Presupuestos, estadísticas e hitos»: la nota es un consejo de los que van ahí.
    static let sitio: MascotaSitio = .presupuestosHitos

    var body: some View {
        Button {
            showsDetail = true
        } label: {
            if appPreferences.muestraMascota(en: Self.sitio) {
                GotaQueHabla(sitio: Self.sitio, dice: Self.dice(score, isExpensesOnlyMode: sessionState.isExpensesOnlyMode)) {
                    ring
                }
                .contentShape(Rectangle())
            } else {
                cardContent
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .solidCard(padding: DS.Spacing.lg, radius: DS.Panel.widgetRadius)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("panel_health_compact")
        .sheet(isPresented: $showsDetail) {
            FinancialScoreDetailSheet(
                kind: .total,
                score: score.total,
                onPrimaryCTA: nil,
                breakdown: score,
                hasBudgets: hasBudgets
            )
        }
    }

    /// Con tamaños de accesibilidad el anillo va arriba y el texto toma el ancho entero (fallas visibles 2.3.1 · H1 del
    /// barrido del logo y Flujo): al lado del anillo, la columna se quedaba tan estrecha que el título se partía en sílabas
    /// («Tu / salud / finan- / ciera»). A tamaño normal, la fila de siempre, sin cambios.
    @ViewBuilder private var cardContent: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                HStack(alignment: .center, spacing: DS.Spacing.md) {
                    ring
                    Spacer(minLength: 0)
                    chevron
                }
                texts
            }
        } else {
            HStack(alignment: .center, spacing: DS.Spacing.md) {
                ring
                texts
                Spacer(minLength: 0)
                chevron
            }
        }
    }

    /// Lo que dice Yala IA: la nota (o que aún no la hay), el paso breve y, si la hay, la línea de lo que la nota no ve.
    /// Sin cifras de dinero: la nota es un número de 0 a 100, no un monto; por eso vale `.rico`, que no se enmascara.
    ///
    /// Tres niveles (build 7, card YAL-678; Jürgen, 21-dic-2026: «todo mismo tamaño, no da peso a nada específico»): la
    /// nota en grande y en su línea, el paso en gris, y lo que la nota no ve en pequeño.
    static func dice(_ score: FinancialScore, isExpensesOnlyMode: Bool) -> GotaDice {
        let cabeza = score.total.map { MascotaBandejaText.Pestanas.saludNota($0) } ?? MascotaBandejaText.Pestanas.saludSinNota
        var partes: [GotaDice.Parte] = [
            .rico(nivel(cabeza, fuente: DS.Typography.headline)),
            .rico(nivel("\n" + FinancialScoreCopy.cardMessage(for: score, isExpensesOnlyMode: isExpensesOnlyMode),
                        fuente: DS.Typography.subheadline, color: .secondary)),
        ]
        if let unseen = FinancialScoreCopy.unseenLine(for: score, isExpensesOnlyMode: isExpensesOnlyMode) {
            partes.append(.rico(nivel("\n" + unseen, fuente: DS.Typography.caption, color: .secondary)))
        }
        return GotaDice(id: "salud", partes: partes, identificador: "health_compact_message")
    }

    /// Un nivel del globo: su letra y su color.
    private static func nivel(_ texto: String, fuente: Font, color: Color = .primary) -> AttributedString {
        var trozo = AttributedString(texto)
        trozo.font = fuente
        trozo.foregroundColor = color
        return trozo
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(DS.Typography.caption)
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(L10n.Panel.Health.cardTitle)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.primary)
            Text(FinancialScoreCopy.cardMessage(for: score, isExpensesOnlyMode: sessionState.isExpensesOnlyMode))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("health_compact_message")
            if let unseen = FinancialScoreCopy.unseenLine(
                for: score, isExpensesOnlyMode: sessionState.isExpensesOnlyMode
            ) {
                Text(unseen)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("health_unseen")
            }
        }
        .multilineTextAlignment(.leading)
    }

    private var ring: some View {
        ZStack {
            ScoreRingView(
                progress: (score.total.map { Double($0) / 100.0 }) ?? 0,
                size: ringSize,
                lineWidth: ringSize * 0.11,
                foreground: ringForeground
            )
            Text(score.total.map { "\($0)" } ?? L10n.Panel.Health.emptyBadge)
                .font(DS.Typography.headline)
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .foregroundStyle(score.total == nil ? DS.Semantic.disabledForeground : Color.primary)
                .padding(.horizontal, ringSize * 0.12)
        }
        .frame(width: ringSize, height: ringSize)
        .accessibilityLabel(ringAccessibilityLabel)
    }

    /// Relleno sólido del mismo tono que la tarjeta completa (índigo arriba, rosa abajo): nada de rojo de alarma.
    private var ringForeground: AnyShapeStyle {
        guard let total = score.total else {
            return AnyShapeStyle(DS.Semantic.disabledForeground.opacity(0.4))
        }
        return AnyShapeStyle(FinancialScoreTint.color(for: total))
    }

    private var ringAccessibilityLabel: String {
        guard let total = score.total else { return L10n.Panel.Health.noData }
        return L10n.Panel.Health.scoreVoiceover(score: total)
    }
}
