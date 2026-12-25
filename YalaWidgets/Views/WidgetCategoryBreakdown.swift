//
//  WidgetCategoryBreakdown.swift
//  YalaWidgets
//
//  Las piezas de los cuatro widgets de reparto del gasto (tanda 3 del rediseño 2.2, S35f2,
//  `docs/widgets/AUDITORIA-WIDGETS-2-2.md`): el ranking de «Categorías / Subcategorías que más gastan» y la tarta de
//  «Categorías / Subcategorías en círculo». Categorías y subcategorías llegan en DTO distintos y se pintan igual, así que
//  cada widget traduce los suyos a `WidgetBreakdownItem` y el resto es común. «En qué gastas» (card YAL-691) usa la
//  tarta y su propia lista (`WidgetSpendingList`), que cierra con «Otros».
//
//  Reglas que siguen (`.claude/rules/widgets.md`): solo `WidgetDS` y `WidgetColors`; el color de la categoría va en
//  rellenos (insignia, barra, porción, punto) y nunca en el texto, que es primario o gris; una cosa teñida por widget
//  (las barras en el ranking, el total en la tarta).
//

import SwiftUI
import WidgetKit

/// Una categoría o subcategoría con lo que se gastó en ella y su parte del gasto del período.
struct WidgetBreakdownItem: Identifiable {
    let id: String
    let name: String
    let iconName: String
    let colorHex: String
    let amount: Double
    /// 0…100.
    let percentage: Double
    /// Un color que no sale de un hex de la foto: el gris de «Otros».
    var fixedColor: Color? = nil
    /// «≈» de ESTA fila, medida por la app con lo suyo (`WidgetCategory.isApproximate`, lote L19); la de «Otros», con lo
    /// que las filas no enseñan. Las subcategorías no la traen, como en Distribución.
    var isApproximate: Bool = false
    /// Cuánto de la fila salió de una tasa aproximada; `nil` con una foto vieja. De aquí sale la marca de «Otros».
    var approximateMagnitude: Double? = nil

    /// El mismo para la porción del aro, la insignia, la barra y el punto de la leyenda.
    var color: Color { fixedColor ?? WidgetColors.fill(hex: colorHex) }
}

/// «31 %», «31%» o «31 %» según el idioma, sin decimales.
enum WidgetPercentText {
    static func text(_ percentage: Double) -> String {
        (percentage / 100).formatted(.percent.precision(.fractionLength(0)))
    }
}

// MARK: - Cabecera

/// La cabecera con el título largo («Categorías que más gastan») si cabe junto al período, y si no, el corto
/// («Categorías»): el largo se truncaba («Categorías que más gas…») y en alemán o en subcategorías no cabe nunca.
struct WidgetBreakdownHeader: View {
    let title: String
    let shortTitle: String
    let systemImage: String
    let period: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            header(title)
            header(shortTitle)
        }
    }

    private func header(_ text: String) -> some View {
        WidgetCardHeader(title: text, systemImage: systemImage, tint: WidgetColors.electricIndigo) {
            WidgetHeaderDetail(text: period)
        }
    }
}

// MARK: - Ranking

/// Una fila del ranking: insignia sólida con el icono, nombre, importe y porcentaje, y debajo la barra de su parte del
/// gasto. El importe no encoge (antes bajaba a 7 pt en los largos): lo que cede es el nombre. Lo teñido son las barras.
struct WidgetRankingRow: View {
    let item: WidgetBreakdownItem
    let currencyCode: String
    let displayFormat: String

    var body: some View {
        HStack(spacing: WidgetDS.Spacing.sm) {
            WidgetBadge(systemImage: item.iconName, color: item.color)

            VStack(alignment: .leading, spacing: WidgetDS.Spacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: WidgetDS.Spacing.xs) {
                    Text(item.name)
                        .font(WidgetDS.Typography.label)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: WidgetDS.Spacing.xs)

                    // La marca es la de ESTA fila, medida con sus conversiones (lote L19, YAL-69); no hereda la del total.
                    WidgetAmountText(
                        value: item.amount,
                        currencyCode: currencyCode,
                        displayFormat: displayFormat,
                        font: WidgetDS.Typography.label,
                        secondaryFont: WidgetDS.Typography.captionSmall,
                        isEstimate: item.isApproximate
                    )
                    .fixedSize()

                    Text(WidgetPercentText.text(item.percentage))
                        .font(WidgetDS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .frame(minWidth: WidgetDS.Chart.legendPercentWidth, alignment: .trailing)
                        .fixedSize()
                }

                WidgetMeterBar(fraction: item.percentage / 100, color: item.color)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// El ranking entero: las filas reparten el alto que deja la cabecera. Los huecos mínimos son pequeños para que las tres
/// quepan en el mediano de un iPhone SE (321 × 148); en uno más alto los reparten los `Spacer`.
///
/// Siempre reparte `slots` puestos: los que no tienen fila llevan una copia invisible de la primera. Con una o dos
/// categorías las filas quedan arriba con el ritmo de la lista llena; repartidas entre ellas, la segunda se iba al fondo
/// del widget y el centro quedaba vacío (matriz de estados, card dz6c).
struct WidgetRankingList: View {
    static let slots = 3

    let items: [WidgetBreakdownItem]
    let currencyCode: String
    let displayFormat: String

    var body: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.none) {
            ForEach(0..<max(Self.slots, items.count), id: \.self) { index in
                if index > 0 { Spacer(minLength: WidgetDS.Spacing.xxs) }
                if index < items.count {
                    WidgetRankingRow(item: items[index], currencyCode: currencyCode, displayFormat: displayFormat)
                } else if let first = items.first {
                    WidgetRankingRow(item: first, currencyCode: currencyCode, displayFormat: displayFormat)
                        .hidden()
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

// MARK: - Lista con «Otros»

/// La lista de «En qué gastas» mediano: las que más gastan y «Otros», que suman el total del desglose. Agrupa con
/// `pieLegend`, como la tarta. Reparte siempre los mismos puestos (los vacíos, con una fila invisible) para que una lista
/// corta quede arriba. Donde cuatro filas no caben (iPhone SE, texto grande) baja un punto la letra y, si aún no
/// caben, junta una fila más en «Otros»: no recorta ninguna ni deja de cuadrar.
struct WidgetSpendingList: View {
    static let maxRows = 4

    let items: [WidgetBreakdownItem]
    let total: Double
    /// Lo aproximado de todo el desglose, para la marca de «Otros».
    let approximateMagnitude: Double?
    let currencyCode: String
    let displayFormat: String

    var body: some View {
        ViewThatFits(in: .vertical) {
            list(maxRows: Self.maxRows, font: WidgetDS.Typography.labelSmall)
            list(maxRows: Self.maxRows, font: WidgetDS.Typography.labelTiny)
            list(maxRows: Self.maxRows - 1, font: WidgetDS.Typography.labelSmall)
            list(maxRows: Self.maxRows - 2, font: WidgetDS.Typography.labelSmall)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func list(maxRows: Int, font: Font) -> some View {
        let legend = WidgetInsightsLogic.pieLegend(
            items, maxRows: maxRows, total: total, amount: \.amount, percentage: \.percentage
        )
        let rows = legend.shown + (legend.others.map { [WidgetPieBreakdown.othersItem($0, shown: legend.shown, approximateMagnitude: approximateMagnitude)] } ?? [])

        return VStack(alignment: .leading, spacing: WidgetDS.Spacing.none) {
            ForEach(0..<maxRows, id: \.self) { index in
                if index > 0 { Spacer(minLength: WidgetDS.Spacing.xxs) }
                if index < rows.count {
                    WidgetSpendingRow(item: rows[index], font: font, currencyCode: currencyCode, displayFormat: displayFormat)
                } else if let first = rows.first {
                    WidgetSpendingRow(item: first, font: font, currencyCode: currencyCode, displayFormat: displayFormat)
                        .hidden()
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

/// Nombre, importe y porcentaje, y debajo la barra de su parte del gasto. Sin insignia: con ella no caben cuatro. Lo que
/// cede es el nombre, nunca el importe.
struct WidgetSpendingRow: View {
    let item: WidgetBreakdownItem
    let font: Font
    let currencyCode: String
    let displayFormat: String

    var body: some View {
        VStack(alignment: .leading, spacing: WidgetDS.Spacing.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: WidgetDS.Spacing.xs) {
                Text(item.name)
                    .font(font)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: WidgetDS.Spacing.xs)

                WidgetAmountText(
                    value: item.amount,
                    currencyCode: currencyCode,
                    displayFormat: displayFormat,
                    font: font,
                    secondaryFont: WidgetDS.Typography.captionSmall,
                    isEstimate: item.isApproximate
                )
                .fixedSize()

                Text(WidgetPercentText.text(item.percentage))
                    .font(WidgetDS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(minWidth: WidgetDS.Chart.legendPercentWidth, alignment: .trailing)
                    .fixedSize()
            }

            WidgetMeterBar(fraction: item.percentage / 100, color: item.color)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Tarta

/// El aro con el total en el centro y debajo la leyenda: hasta cinco filas con importe y porcentaje (con más trozos, las
/// cuatro primeras y «Otros», y el aro se agrupa igual: `WidgetInsightsLogic.pieLegend`). Lo que los trozos no cubren
/// del total también va a «Otros», así que aro, leyenda y centro suman lo mismo. Sustituye a las burbujas, que se
/// solapaban y se salían del widget. Lo teñido es el total.
///
/// La leyenda pide su alto y el aro se queda con lo que sobra, hasta `donutSizeLarge`: en el grande de un iPhone SE
/// (321 × 324) o con el texto más grande, encoge el aro y no se corta la leyenda. Con pocas filas el aro crece hasta
/// `donutSizeLargeMax` (`maxDiameter`): con dos categorías el de 156 dejaba un tercio del widget vacío debajo.
struct WidgetPieBreakdown: View {
    static let maxLegendRows = 5

    let items: [WidgetBreakdownItem]
    let total: Double
    let isEstimate: Bool
    /// Lo aproximado de todo el desglose, para la marca de «Otros».
    let approximateMagnitude: Double?
    let currencyCode: String
    let displayFormat: String

    var body: some View {
        let legend = WidgetInsightsLogic.pieLegend(
            items, maxRows: Self.maxLegendRows, total: total, amount: \.amount, percentage: \.percentage
        )
        let rows = legend.shown + (legend.others.map { [Self.othersItem($0, shown: legend.shown, approximateMagnitude: approximateMagnitude)] } ?? [])

        VStack(spacing: WidgetDS.Spacing.md) {
            // El aro pinta las MISMAS filas que la leyenda (`rows`), no los trozos sueltos, y cada arco mide su
            // porcentaje: una categoría a favor (0 %) no tiene arco.
            WidgetDonut(slices: rows.map { WidgetDonutSlice(id: $0.id, value: $0.percentage, color: $0.color) }) {
                GeometryReader { geo in
                    center(diameter: min(geo.size.width, geo.size.height))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: Self.maxDiameter(rows: rows.count), maxHeight: Self.maxDiameter(rows: rows.count))
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: WidgetDS.Spacing.sm) {
                ForEach(rows) { row in
                    WidgetLegendRow(item: row, currencyCode: currencyCode, displayFormat: displayFormat)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// El tope del aro: `donutSizeLarge` con la leyenda llena, y por cada fila que falta, lo que esa fila deja libre,
    /// hasta `donutSizeLargeMax`.
    static func maxDiameter(rows: Int) -> CGFloat {
        let missing = CGFloat(max(maxLegendRows - rows, 0))
        return min(WidgetDS.Chart.donutSizeLarge + missing * WidgetDS.Chart.legendRowPitch, WidgetDS.Chart.donutSizeLargeMax)
    }

    /// «Total» y la cifra, dentro del hueco del aro (que mide `diameter × donutInnerRatio`).
    private func center(diameter: CGFloat) -> some View {
        VStack(spacing: WidgetDS.Spacing.none) {
            Text("widget.ui.total", bundle: .main)
                .font(WidgetDS.Typography.captionSmall)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            WidgetAmountText(
                value: total,
                currencyCode: currencyCode,
                displayFormat: displayFormat,
                font: WidgetDS.Typography.headline,
                secondaryFont: WidgetDS.Typography.captionSmall,
                isEstimate: isEstimate
            )
            .widgetNumericTransition(total)
            .widgetAccentable()
        }
        .frame(width: max(diameter * WidgetDS.Chart.donutInnerRatio - WidgetDS.Spacing.sm, 0))
        .accessibilityElement(children: .combine)
    }

    static func othersItem(
        _ others: WidgetInsightsLogic.PieOthers, shown: [WidgetBreakdownItem], approximateMagnitude: Double?
    ) -> WidgetBreakdownItem {
        WidgetBreakdownItem(
            id: "\u{1}legend-others",
            name: String(localized: "widget.ui.others", bundle: .main),
            iconName: "ellipsis.circle.fill",
            colorHex: "",
            amount: others.amount,
            percentage: others.percentage,
            fixedColor: WidgetColors.othersFill,
            isApproximate: WidgetDataService.othersIsApproximate(
                total: approximateMagnitude, shown: shown.map(\.approximateMagnitude), amount: others.amount)
        )
    }
}

/// Una fila de la leyenda: punto de su color, nombre, importe y porcentaje.
struct WidgetLegendRow: View {
    let item: WidgetBreakdownItem
    let currencyCode: String
    let displayFormat: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: WidgetDS.Spacing.sm) {
            Circle()
                .fill(item.color)
                .frame(width: WidgetDS.Chart.legendDot, height: WidgetDS.Chart.legendDot)
                .accessibilityHidden(true)

            Text(item.name)
                .font(WidgetDS.Typography.labelSmall)
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: WidgetDS.Spacing.xs)

            // Como las filas del ranking: la marca de ESTA fila (lote L19, YAL-69).
            WidgetAmountText(
                value: item.amount,
                currencyCode: currencyCode,
                displayFormat: displayFormat,
                font: WidgetDS.Typography.labelSmall,
                secondaryFont: WidgetDS.Typography.captionSmall,
                isEstimate: item.isApproximate
            )
            .fixedSize()

            Text(WidgetPercentText.text(item.percentage))
                .font(WidgetDS.Typography.captionSmall)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .frame(minWidth: WidgetDS.Chart.legendPercentWidth, alignment: .trailing)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Sin gastos

/// El aro vacío, gris, con «Sin gastos» dentro: lo que ocupa una tarta cuando no hay gastos en el período. Antes era un
/// texto suelto en medio del widget, y el bloque se leía como un hueco (matriz de estados, card dz6c). Mide lo que le
/// den, hasta `maxDiameter`.
struct WidgetEmptyRing: View {
    var maxDiameter: CGFloat = WidgetDS.Chart.donutSizeLarge

    var body: some View {
        GeometryReader { geo in
            let diameter = min(geo.size.width, geo.size.height, maxDiameter)
            ZStack {
                Circle()
                    .strokeBorder(WidgetColors.track, lineWidth: diameter / 2 * (1 - WidgetDS.Chart.donutInnerRatio))
                Text("widget.ui.noExpenses", bundle: .main)
                    .font(diameter < WidgetDS.Chart.donutSizeLarge ? WidgetDS.Typography.captionSmall : WidgetDS.Typography.label)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(width: max(diameter * WidgetDS.Chart.donutInnerRatio - WidgetDS.Spacing.sm, 0))
            }
            .frame(width: diameter, height: diameter)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .combine)
    }
}

/// «Sin gastos en este período», legible y centrado (antes, gris terciario con un icono de bandeja).
struct WidgetBreakdownEmpty: View {
    var body: some View {
        Text("widget.ui.noExpenses", bundle: .main)
            .font(WidgetDS.Typography.label)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
