//
//  ApproximateMarkWiringTests.swift
//  YalaTests
//
//  Que la señal de «aproximado» llegue de verdad a la PANTALLA.
//  Ticket `fx-presentation-still-shows-1to1`.
//
//  **Por qué hace falta este archivo, dicho sin rodeos.** Toda la cañería —converter, calculadores,
//  ViewModels— está cubierta por tests de comportamiento, y aun así se puede revertir el `isEstimate:`
//  de los cuatro `AmountText` que pintan los totales y **la suite entera sigue en verde**. Eso es
//  exactamente el bug del ticket: el número vuelve a presentarse como exacto. Un `AmountText` es una
//  `View` y afirmar su render pide un XCUITest con una cuenta multimoneda y una fila de tasas
//  incompleta — el más caro de montar de todo el ticket.
//
//  El sustituto es fijar el CABLEADO leyendo el fuente, que es el idioma que este repo ya usa para
//  el mismo compromiso (`PreferredCurrencyChangeOrderTests`, `ExchangeRateMergeWiringTests`). Es más
//  débil que un test de comportamiento —fija el texto, no el resultado— y se elige a conciencia: sin
//  él, quitar la marca de una pantalla no lo nota nadie.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cableado de la marca de aproximado (source-scan)")
struct ApproximateMarkWiringTests {

    private static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    /// El número grande del Panel, en sus dos modos. El de Solo Gastos lleva **solo** el lado del
    /// gasto: es lo que impide que un ingreso antiguo mal convertido marque un número que no lo
    /// incluye.
    @Test("El hero del Panel pasa la marca, y el lado correcto en cada modo")
    func panelHeroPassesTheMark() throws {
        let src = try Self.source("Yala/App/Views/Panel/HeroMonthView.swift")

        #expect(src.contains("isEstimate: periodSummary.expenseApproximate"), """
            El hero en modo Solo Gastos pinta `periodSummary.expense`: su marca tiene que ser la del
            gasto, no la del período entero.
            """)
        // Desde el 2026-11-16 la línea chica es «Tu dinero hoy», con la marca de SU cálculo, no la del saldo grande:
        // puede salir con «≈» por una cuenta en dólares que la grande diluye, o al revés.
        #expect(src.contains("isEstimate: moneyBalanceIsApproximate"), "«Tu dinero hoy» se pinta sin su marca.")
        #expect(src.contains("isEstimate: totalBalanceIsApproximate"), "«Tu saldo hoy» se pinta sin su marca.")
    }

    /// VoiceOver tiene que oír lo mismo que se ve. La marca es información, y dejarla solo en el
    /// glifo la esconde justo de quien no puede verlo.
    @Test("La etiqueta de accesibilidad del Panel también lleva la marca")
    func panelAccessibilityLabelCarriesTheMark() throws {
        let src = try Self.source("Yala/App/Views/Panel/HeroMonthView.swift")
        let label = try #require(src.range(of: "private var heroAccessibilityLabel"))
        let scope = String(src[label.lowerBound...].prefix(700))

        #expect(scope.contains("isEstimate:"), """
            El monto de la etiqueta se formatea sin `isEstimate:`, así que VoiceOver lee como exacto
            el mismo número que en pantalla lleva el «≈».
            """)
    }

    /// El saldo total del Panel es el caso más puro: se convierte al TC de HOY, sin ningún monto
    /// guardado en el que apoyarse. Desde el lote 3 de la auditoría UX 2.2 (L3-1) ya no lo pinta
    /// «Tus finanzas» («Tienes X en N cuentas» se fue): lo dice el hero cuando el período no tiene
    /// movimientos, y la línea «Con tus datos» de la ayuda de la gráfica de saldo. Los dos con marca.
    @Test("El saldo total pasa la marca donde se pinta")
    func panoramaBalancePassesTheMark() throws {
        let section = try Self.source("Yala/App/Views/Panel/Sections/PanelHeroSection.swift")
        #expect(section.contains("totalBalanceIsApproximate: viewModel.panelTotalBalanceIsApproximate"),
                "El hero no recibe la marca del saldo total.")
        // Desde la decisión 8 de 2.3 el saldo total es la cifra grande del hero («Tu saldo hoy» desde el 2026-11-16): la
        // marca va en la cifra y en lo que oye VoiceOver.
        let hero = try Self.source("Yala/App/Views/Panel/HeroMonthView.swift")
        let bigFigure = try #require(hero.range(of: "value: PanelHeroFigureLogic.bigFigureValue(totalBalance: totalBalance ?? 0),"))
        #expect(String(hero[bigFigure.upperBound...].prefix(300)).contains("isEstimate: totalBalanceIsApproximate"),
                "«Tienes hoy» pinta el saldo total sin su marca.")
        let spoken = try #require(hero.range(of: "PanelHeroFigureLogic.bigFigureValue(totalBalance: totalBalance ?? 0),\n            currencyCode: currencyCode, isEstimate: totalBalanceIsApproximate"))
        #expect(!spoken.isEmpty, "VoiceOver lee «Tienes hoy» sin su marca.")
        let help = try Self.source("Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift")
        #expect(help.contains("money(viewModel.panelTotalBalance, isEstimate: viewModel.panelTotalBalanceIsApproximate)"),
                "La ayuda de la gráfica de saldo pinta el saldo total sin su marca.")
        let panorama = try Self.source("Yala/App/Views/Panel/Sections/PanelPanoramaSection.swift")
        #expect(!panorama.contains("viewModel.panelTotalBalance"),
                "«Tus finanzas» vuelve a pintar el saldo total: si lo hace, que lleve la marca y este test se actualice.")
    }

    /// El hero de Tendencias muestra uno de tres números según la métrica, así que su marca no puede
    /// ser una señal única del período.
    @Test("El hero de Tendencias elige la marca de su métrica")
    func trendsHeroPicksTheMetricMark() throws {
        let src = try Self.source("Yala/App/Views/Statistics/TrendsTabView.swift")

        #expect(src.contains("isApproximate: heroKPIIsApproximate(for: $0)"), """
            Con `summary.amountsAreApproximate` a secas, un gasto mal convertido le pone «≈» al total
            de INGRESOS, donde no hubo ninguna conversión.
            """)
        let fn = try #require(src.range(of: "private func heroKPIIsApproximate"))
        let scope = String(src[fn.lowerBound...].prefix(400))
        #expect(scope.contains("incomeAmountsAreApproximate"))
        #expect(scope.contains("expenseAmountsAreApproximate"))
    }

    @Test("El hero de Estadísticas pasa la marca")
    func insightsHeroPassesTheMark() throws {
        let src = try Self.source("Yala/App/Views/Statistics/InsightsTabView.swift")
        // Desde el 2026-10-26 la cifra es el gasto en «Solo gastos» (auditoría, decisión A): la marca sigue al número
        // en los dos modos, emparejada con él.
        // Desde el 20-nov-2026 la cifra de siempre es «Tu dinero hoy» (`StatsHeroView`), con la marca de su cálculo; en
        // «Solo gastos», el gasto con la suya.
        #expect(src.contains("StatsMoneyTodayLogic.Figure(value: summary.totalExpense, isApproximate: summary.expenseAmountsAreApproximate)"))
        let hero = try Self.source("Yala/App/Views/Statistics/StatsHeroView.swift")
        #expect(hero.contains("isEstimate: figure.isApproximate"), "La cifra del hero no lleva su marca.")
        let money = try Self.source("Yala/App/Logic/StatsMoneyTodayLogic.swift")
        #expect(money.contains("isApproximate: money.amountsAreApproximate"), "«Tu dinero hoy» se declara exacto.")
    }

    /// Y el productor del glifo, que es el eslabón que ningún test de la app ejercitaba: vaciar el
    /// efecto de `isEstimate` en el formateador dejaría toda la suite en verde y la app sin marca.
    @Test("El formateador antepone el símbolo de aproximado")
    func formatterPrependsTheApproximateSymbol() {
        let conMarca = CurrencyFormattingHelper.currency(
            1234.56, decimals: 2, identifier: "S/", forceSign: false, isEstimate: true
        )
        let sinMarca = CurrencyFormattingHelper.currency(
            1234.56, decimals: 2, identifier: "S/", forceSign: false, isEstimate: false
        )

        #expect(conMarca.hasPrefix("≈"), "se esperaba el prefijo «≈» y salió \(conMarca)")
        #expect(!sinMarca.hasPrefix("≈"))
        #expect(conMarca.contains(sinMarca.trimmingCharacters(in: .whitespaces)), """
            La marca ANTEPONE, no reemplaza: el número tiene que seguir siendo el mismo.
            """)
    }
}

//
//  MARK: - Superficies secundarias (`fx-approximate-mark-missing-on-secondary-surfaces`, 2026-09-09)
//
//  Mismo compromiso y misma técnica que arriba, sobre las pantallas que pintaban los MISMOS
//  importes sin la marca. Se añade aquí y no en un fichero nuevo a propósito: el molde es idéntico y
//  dos ficheros con el mismo propósito divergen.
//

@Suite("Cableado de la marca en superficies secundarias (source-scan)")
struct ApproximateMarkSecondarySurfacesWiringTests {

    private static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    /// El fuente sin las líneas que son comentario entero. Molde de `WidgetSessionSealTests`, y aquí
    /// tampoco es cosmética: los tests de abajo CUENTAN ocurrencias de símbolos que los docblocks de
    /// este mismo trabajo nombran a propósito. Documentar un invariante lo pondría en rojo sin que
    /// producción hubiera cambiado — que es la forma más tonta de que una red deje de usarse.
    private static func codeOnly(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// Fuente ya filtrado, para los tests que cuentan.
    private static func code(_ path: String) throws -> String { codeOnly(try source(path)) }

    /// El primero del AC: su summary ya traía las tres señales en la misma variable.
    @Test("Flujo de caja pasa la marca en sus cinco importes de período")
    func cashFlowWidgetPassesTheMark() throws {
        let src = try Self.code("Yala/App/Views/Panel/CashFlowWidget.swift")

        #expect(src.contains("isEstimate: summary.amountsAreApproximate"), """
            El `netFlow` del layout pequeño agrega los dos lados: su marca es la del neto.
            """)
        #expect(src.contains("isEstimate: kpiValueIsApproximate"), """
            El KPI del header muestra uno de tres números según `displayMode`. Con una señal única,
            un gasto mal convertido le pone «≈» al total de INGRESOS.
            """)
        // El EMPAREJAMIENTO, no solo la presencia de los dos símbolos: con `contains` sueltos, un
        // `case .income: return summary.expenseAmountsAreApproximate` pasaba en verde.
        // Desde el lote L19 el emparejamiento vive en `CashFlowSummary.isApproximate(showing:)`, que también usan
        // Tendencias, el Panel y la ficha de cuenta para el importe del período anterior; el widget lo llama.
        let fn = try #require(src.range(of: "private var kpiValueIsApproximate"))
        let scope = String(src[fn.lowerBound...].prefix(200))
        #expect(scope.contains("summary.isApproximate(showing: displayMode)"))
        let calc = try Self.code("Yala/App/Logic/Calculators/CashFlowCalculator.swift")
        let pairing = try #require(calc.range(of: "func isApproximate(showing mode: TrendType?) -> Bool"))
        let pairs = String(calc[pairing.lowerBound...].prefix(400))
        #expect(pairs.contains("case .income:            return incomeAmountsAreApproximate"))
        #expect(pairs.contains("case .expense:           return expenseAmountsAreApproximate"))
        #expect(pairs.contains("case .balance, .none:    return amountsAreApproximate"))

        let income = src.components(separatedBy: "isEstimate: summary.incomeAmountsAreApproximate").count - 1
        let expense = src.components(separatedBy: "isEstimate: summary.expenseAmountsAreApproximate").count - 1
        #expect(income == 3, """
            Se esperaban 3 (barra del small, barra del medium y la etiqueta de accesibilidad del
            gráfico) y hay \(income).
            """)
        #expect(expense == 3, "ídem para el gasto; hay \(expense).")
    }

    /// La marca es información: dejarla solo en el glifo la esconde de quien no puede verlo.
    @Test("La etiqueta de accesibilidad del gráfico de flujo lleva la marca")
    func cashFlowChartAccessibilityCarriesTheMark() throws {
        let src = try Self.source("Yala/App/Views/Panel/CashFlowWidget.swift")
        // Desde la decisión 26 de la revisión 2.3 la frase la arma `cashFlowSpokenSummary` (V1: entradas, salidas y lo
        // que queda) y la pasa a `ChartSpokenSummary.cashFlow`, que lleva dentro `cashFlowSummary`.
        let label = try #require(src.range(of: "private var cashFlowSpokenSummary: String {"))
        let scope = String(src[label.lowerBound...].prefix(1_400))
        #expect(scope.contains("isEstimate: summary.incomeAmountsAreApproximate"))
        #expect(scope.contains("isEstimate: summary.expenseAmountsAreApproximate"))
        #expect(scope.contains("ChartSpokenSummary.cashFlow("))
        #expect(src.contains(".accessibilityValue(cashFlowSpokenSummary)"))
    }

    /// La peor omisión del ticket: la hoja existe PORQUE el saldo es multimoneda, y declaraba
    /// exacto justo el número que va a explicar.
    @Test("La hoja del saldo vivo pasa la marca, y su desglose la mide por divisa")
    func liveAnchorSheetPassesTheMark() throws {
        let src = try Self.source("Yala/App/Views/Panel/Sheets/BalanceLiveAnchorEducationSheet.swift")

        #expect(src.contains("isEstimate: liveAnchorIsApproximate"), """
            El número grande de «¿Cuánto tienes hoy?» sin marca es el caso que da nombre al ticket.
            """)
        #expect(src.contains("isEstimate: row.convertedIsApproximate"), """
            Cada fila del desglose lleva la calidad de SU conversión, no el OR del total: heredar la
            del saldo marcaría como dudosa una divisa cuya tasa sí era la de hoy.
            """)
        #expect(src.contains("convertCheckedWithLatestRate"), """
            La fila tiene que pedir la calidad, no solo el número — es la misma llamada que hace
            `LiveBalanceCalculator` para decidir la marca del total.
            """)
    }

    /// El carril entero, de punta a punta. Si un tramo se corta, la hoja recibe `false` y vuelve a
    /// mentir sin que nada se ponga rojo.
    @Test("La señal del saldo vivo recorre calculador, processor, ViewModels y vista")
    func liveAnchorSignalCrossesEveryHop() throws {
        let calc = try Self.source("Yala/App/Logic/Calculators/LiveBalanceCalculator.swift")
        #expect(calc.contains("amountsAreApproximate: breakdown.amountsAreApproximate"), """
            `LiveAnchorInfo` tiene que nacer con la señal del MISMO breakdown que le da el valor.
            """)

        let processor = try Self.source("Yala/Services/TrendDataProcessor.swift")
        #expect(processor.contains("liveAnchorIsApproximate = info.amountsAreApproximate"))
        #expect(processor.contains("liveAnchorIsApproximate: liveAnchorIsApproximate"))

        let panel = try Self.source("Yala/App/ViewModels/PanelViewModel.swift")
        #expect(panel.contains("newTrendLiveAnchorIsApproximate = result.liveAnchorIsApproximate"))
        let stats = try Self.source("Yala/App/ViewModels/StatisticsViewModel.swift")
        #expect(stats.contains("trendLiveAnchorIsApproximate = result.liveAnchorIsApproximate"))

        let chart = try Self.source("Yala/App/Views/Panel/TrendChartView.swift")
        #expect(chart.contains("liveAnchorIsApproximate: liveAnchorIsApproximate"), """
            El último salto: `TrendChartView` tiene que pasárselo a la hoja.
            """)

        // Los dos callsites de la gráfica. Si uno se queda sin pasarlo, esa pantalla abre la hoja
        // con `false` por defecto y no lo nota nadie.
        for path in [
            "Yala/App/Views/Statistics/TrendsTabView.swift",
            "Yala/App/Views/Panel/TrendsCarouselWidget.swift",
        ] {
            let src = try Self.source(path)
            #expect(src.contains("liveAnchorIsApproximate: "), "\(path) no pasa la señal a TrendChartView")
        }
    }

    @Test("El KPI de Distribución pasa la marca del régimen vivo")
    func distributionKPIPassesTheMark() throws {
        // Desde el 20-nov-2026 el hero de Distribución enseña «Tu dinero hoy» por el hero compartido, con su marca; la suma
        // de la tarta (fuera del modo saldo) no acumula calidad de conversión.
        let view = try Self.source("Yala/App/Views/Statistics/CategoriesTabView.swift")
        #expect(view.contains("isApproximate: StatsMoneyTodayLogic.sideMark("),
                "La suma de la tarta perdió la marca de su flecha cuando dicen el mismo importe.")
        let hero = try Self.source("Yala/App/Views/Statistics/StatsHeroView.swift")
        #expect(hero.contains("isEstimate: figure.isApproximate"))

        let calc = try Self.source("Yala/App/Logic/Calculators/BalanceKPICalculator.swift")
        #expect(calc.contains("isApproximate: info.amountsAreApproximate"), """
            En el régimen vivo la señal viene del `LiveAnchorInfo`; si se cablea a `false`, el hero
            de Distribución vuelve a declararse exacto y toda la suite sigue verde.
            """)
    }

    @Test("Registros pasa la marca en sus tres importes")
    func recordsPassesTheMark() throws {
        let src = try Self.code("Yala/App/Views/Statistics/RecordsTabView.swift")
        // La cifra grande es el gasto en «Solo gastos» (2026-10-26): la marca sigue al número, emparejada con él.
        // Desde el 20-nov-2026 por el hero compartido: un lado con su marca, y las flechas con la suya.
        #expect(src.contains("case .incomePeriod: .init(value: recordsSummary.income, isApproximate: recordsSummary.incomeIsApproximate)"))
        #expect(src.contains("case .expensePeriod: .init(value: recordsSummary.expense, isApproximate: recordsSummary.expenseIsApproximate)"))
        #expect(src.contains("incomeIsApproximate: recordsSummary.incomeIsApproximate"))
        #expect(src.contains("expenseIsApproximate: recordsSummary.expenseIsApproximate"))

        // Las flechas de Registros van dentro de un `Button` cuyo `accessibilityLabel` TAPA la etiqueta que
        // `AmountText` se pone a sí mismo. Sin el `accessibilityValue`, VoiceOver no lee el número.
        let hero = try Self.code("Yala/App/Views/Statistics/StatsHeroView.swift")
        let value = hero.components(separatedBy: ".accessibilityValue(spoken)").count - 1
        #expect(value == 1, "el botón de Registros; se esperaba 1 y hay \(value)")
        // Fuera del botón, la cifra dice su lado y su importe con la marca en la etiqueta.
        #expect(hero.contains(".accessibilityLabel(\"\\(label), \\(spoken)\")"))
        #expect(hero.contains("let spoken = appPreferences.currencyHablada(value, currencyCode: currencyCode, isEstimate: isEstimate)"))
    }

    @Test("Estadísticas pasa la marca en los chips y en el promedio diario")
    func insightsSecondarySurfacesPassTheMark() throws {
        let src = try Self.code("Yala/App/Views/Statistics/InsightsTabView.swift")
        // Los chips de ingresos y gastos los pinta el hero compartido desde el resumen (`StatsHeroFlow.init`).
        let hero = try Self.code("Yala/App/Views/Statistics/StatsHeroView.swift")
        #expect(hero.contains("incomeIsApproximate: summary.incomeAmountsAreApproximate"))
        #expect(hero.contains("expenseIsApproximate: summary.expenseAmountsAreApproximate"))
        #expect(src.contains("StatsHeroFlow(summary)"))
        let expense = src.components(separatedBy: "isEstimate: summary.expenseAmountsAreApproximate").count - 1
        #expect(expense == 1, """
            El promedio diario, que es `totalExpense` dividido entre un entero exacto. Hay \(expense).
            """)
        // Opción B del Resumen (24-nov): la acción «Gastas X % más por día» pinta el mismo promedio y lleva su marca.
        #expect(src.contains("dailyAverageIsApproximate: data.periodSummary.expenseAmountsAreApproximate"))
        let decide = try Self.code("Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift")
        #expect(decide.contains("money(action.amount, isEstimate: action.isApproximate)"))
    }

    @Test("Tendencias marca también sus chips, y el hero del Panel ya no tiene")
    func heroChipsPassTheMark() throws {
        let trends = try Self.source("Yala/App/Views/Statistics/TrendsTabView.swift")
        #expect(trends.contains("flow: summary.map { StatsHeroFlow($0) }"), "Tendencias no pasa ingresos y gastos al hero.")

        // El hero del Panel ya no tiene chips (2026-11-16): el gasto del período solo sale en «Solo gastos», con la marca
        // del gasto en la cifra y en lo que oye VoiceOver. Es el MISMO número en los dos sitios.
        let hero = try Self.code("Yala/App/Views/Panel/HeroMonthView.swift")
        let expense = hero.components(separatedBy: "periodSummary.expenseApproximate").count - 1
        #expect(expense == 2, "se esperaban 2 y hay \(expense)")
        #expect(!hero.contains("panel_hero_income_pill"), "Las píldoras de ingresos y gastos volvieron al hero.")
    }

    /// El widget de inicio es el único donde la señal no existía: había que producirla.
    @Test("El widget de inicio produce la señal y la pinta")
    func homeWidgetProducesAndPaintsTheMark() throws {
        let cache = try Self.code("Yala/Services/WidgetDataCache.swift")
        // Acotado a `buildPeriodSummary`: sin el scope, la aserción se cumple con que el símbolo
        // aparezca en cualquier parte del fichero y sobrevive a quitarlo justo de aquí.
        let build = try #require(cache.range(of: "static func buildPeriodSummary("))
        let scope = String(cache[build.lowerBound...])
        let medidas = scope.components(separatedBy: "ApproximateMarkThreshold.marks(").count - 1
        #expect(medidas == 7, """
            Se esperaban 7 (ingreso, gasto, neto, saldo, los totales de los dos círculos desde YAL-703 y, desde el lote
            L19, cada fila de categoría en `topCategories`, que va después en el fichero) y hay \(medidas). `buildPeriodSummary`
            tiene que MEDIR la proporción con el umbral compartido, no comparar a mano ni hacer un OR.
            """)
        #expect(scope.contains("approximate: balanceApproximateMagnitude, total: periodBalance"), """
            El saldo se mide contra el SALDO, no contra la facturación bruta que lo formó. Con
            `Σ|monto|` de denominador la marca no sale casi nunca, y falla justo en quien más
            historial tiene. Lo cazó la review adversarial del 2026-09-09.
            """)
        // Desde `widgets-sum-stored-amounts-from-other-preferred-currencies` la fila viaja con el
        // importe YA resuelto en la divisa vigente, y el flag dice si ESA resolución es aproximada.
        #expect(cache.contains("isExchangeRateProvisional: resolved.approximateMagnitude > 0"), """
            El flag tiene que viajar en `WidgetTransaction`, o el camino de emergencia del widget
            recalcula los totales y los declara exactos sin saberlo.
            """)

        let service = try Self.source("YalaWidgets/Services/WidgetDataService.swift")
        for campo in ["incomeIsApproximate", "expenseIsApproximate", "netCashFlowIsApproximate",
                      "periodBalanceIsApproximate"] {
            #expect(service.contains("let \(campo): Bool?"), """
                `\(campo)` tiene que ser OPCIONAL en el lado que LEE. Este snapshot se decodifica
                como struct entera y sin versionado: una clave no opcional que falte en el payload
                de la versión anterior lanza `keyNotFound`, `loadSnapshot()` devuelve nil y TODOS
                los widgets de la pantalla de inicio se quedan en cero hasta que se abra la app.
                """)
        }

        for (path, campo) in [
            ("YalaWidgets/Widgets/CashFlowWidget.swift", "entry.netCashFlowIsApproximate"),
            ("YalaWidgets/Widgets/ExpenseWidget.swift", "entry.expenseIsApproximate"),
            ("YalaWidgets/Widgets/BalanceWidget.swift", "entry.balanceIsApproximate"),
            ("YalaWidgets/Widgets/CategoriesPieWidget.swift", "entry.expenseIsApproximate"),
            ("YalaWidgets/Widgets/SubcategoriesPieWidget.swift", "entry.expenseIsApproximate"),
        ] {
            let src = try Self.source(path)
            #expect(src.contains("isEstimate: \(campo)"), "\(path) no pinta la marca")
        }

        // Y el campo del LECTOR, que el bucle de arriba no cubre y ningún test de decodificación
        // alcanza: `YalaTests` no compila `YalaWidgets`.
        #expect(service.contains("let isExchangeRateProvisional: Bool?"), """
            `WidgetTransaction.isExchangeRateProvisional` tiene que ser OPCIONAL en el lado que LEE.
            Sin el `?`, un snapshot de la versión anterior con transacciones dentro lanza
            `keyNotFound` en la primera fila y apaga todos los widgets hasta que se abra la app.
            """)
    }

    /// **Los dos cuellos de botella que ningún callsite delata.** Los tests de arriba comprueban que
    /// cada pantalla PASA la señal; estos dos ficheros son el tramo siguiente, y borrar una sola
    /// línea en cualquiera de ellos apaga la marca aguas abajo con toda la suite en verde.
    /// Lo señaló la review adversarial del 2026-09-09.
    @Test("Los componentes intermedios reenvían la marca a quien la pinta")
    func passthroughComponentsForwardTheMark() throws {
        // `WidgetKPI` era el cuello de botella de los widgets viejos; se retiró con el `WDS` en la tanda 3 (S35f2). El
        // total de las tartas de Categorías y Subcategorías va ahora por `WidgetPieBreakdown`.
        let breakdown = try Self.source("YalaWidgets/Views/WidgetCategoryBreakdown.swift")
        let pieBody = try #require(breakdown.range(of: "struct WidgetPieBreakdown: View {"))
        // Hasta el struct siguiente: la marca tiene que ir en ESTE cuerpo, no en otra pieza del fichero.
        let pieEnd = breakdown.range(of: "\nstruct ", range: pieBody.upperBound..<breakdown.endIndex)?.lowerBound
            ?? breakdown.endIndex
        let pieScope = String(breakdown[pieBody.upperBound..<pieEnd])
        #expect(pieScope.contains("isEstimate: isEstimate"), """
            `WidgetPieBreakdown` es el camino de la marca hacia el total del centro de las dos tartas: si deja de
            reenviarla, pierden el «≈» con `isEstimate: entry.expenseIsApproximate` en verde en sus callsites.
            """)

        // Desde el rediseño 2.2 la cifra de Saldo y Gastos va por `WidgetHeroAmount`.
        let hero = try Self.source("YalaWidgets/Views/WidgetCardComponents.swift")
        let heroBody = try #require(hero.range(of: "struct WidgetHeroAmount: View {"))
        #expect(String(hero[heroBody.upperBound...].prefix(900)).contains("isEstimate: isEstimate"), """
            `WidgetHeroAmount` es el camino de la marca hacia `BalanceWidget`, `ExpenseWidget` y
            `CashFlowWidget`: si deja de reenviarla, los tres pierden el «≈» con sus callsites en verde.
            """)

        // Y la cifra del Resumen del mes (S35f1), que pinta sus cuatro cifras con `MonthSummaryFigure`.
        let summary = try Self.source("YalaWidgets/Widgets/MonthSummaryWidget.swift")
        let figureBody = try #require(summary.range(of: "struct MonthSummaryFigure: View {"))
        #expect(String(summary[figureBody.upperBound...].prefix(1_200)).contains("isEstimate: isEstimate"), """
            `MonthSummaryFigure` es el camino de la marca hacia las cifras del Resumen del mes.
            """)
        for campo in ["entry.balanceIsApproximate", "entry.expenseIsApproximate"] {
            #expect(summary.contains("isEstimate: \(campo)"), "El Resumen del mes no pasa \(campo).")
        }
        let portrait = try Self.source("YalaWidgets/Widgets/MonthSummaryPortraitView.swift")
        for campo in ["entry.incomeIsApproximate", "entry.netCashFlowIsApproximate"] {
            #expect(portrait.contains("isEstimate: \(campo)"), "El Resumen del mes vertical no pasa \(campo).")
        }

        let row = try Self.source("Yala/App/Views/Panel/Components/PanelSmallBarRow.swift")
        #expect(row.contains("isEstimate: isEstimate"), """
            Lo mismo para las dos barras del Flujo de caja compacto del Panel.
            """)
    }

    /// El asistente es la única superficie donde la marca NO es tipográfica, y eso tiene que estar
    /// fijado: el día que alguien "complete" el glifo aquí, convierte los importes en `String`.
    @Test("El asistente recibe la señal como booleano y el prompt sabe leerla")
    func assistantReceivesTheSignalAsBooleans() throws {
        let builder = try Self.source("Yala/Services/Chat/FullFinancialContextBuilder.swift")
        #expect(builder.contains("incomeIsApproximate: cashFlow.incomeAmountsAreApproximate"))
        #expect(builder.contains("expenseIsApproximate: cashFlow.expenseAmountsAreApproximate"))
        #expect(builder.contains("balanceIsApproximate: cashFlow.amountsAreApproximate"), """
            Se calculaba el `CashFlowSummary` entero y se leían 3 de sus 6 campos.
            """)

        let ctx = try Self.source("Yala/Services/Chat/FullFinancialContext.swift")
        #expect(ctx.contains("case incomeIsApproximate = \"income_is_approximate\""), """
            La clave del JSON tiene que ser la que el prompt nombra, o el modelo no la encuentra.
            """)

        let prompt = try Self.source("Yala/Services/ChatAssistantService.swift")
        #expect(prompt.contains("income_is_approximate"), """
            Sin la instrucción, los booleanos son un campo que nadie lee — exactamente lo que este
            repo ya se quitó una vez de `LiveAnchorInfo`.
            """)
    }

    /// Cuerpo de una función, acotado entre dos anclas de CÓDIGO (los comentarios ya vienen
    /// filtrados).
    ///
    /// El ancla de cierre hace falta por `WidgetDataCache`, que **sí** lee el flag crudo más abajo
    /// en la misma función y con razón (el saldo histórico no lleva ajuste). En los otros tres el
    /// fichero no tiene ninguna ocurrencia hoy, así que ahí el acotado no acota nada — pero es la
    /// misma forma para los cuatro y no cuesta nada mantenerla.
    ///
    /// Si un ancla deja de resolver, el ámbito se encoge y la aserción POSITIVA se pone roja: la
    /// dirección del fallo es la segura, un ámbito vacío nunca da falso verde.
    private static func scope(_ src: String, from: String, to: String) throws -> String {
        let inicio = try #require(src.range(of: from), "no está el ancla «\(from)»")
        let resto = String(src[inicio.upperBound...])
        let fin = try #require(resto.range(of: to), "no está el ancla «\(to)»")
        return String(resto[..<fin.lowerBound])
    }

    /// **Quién decide si un importe es aproximado cuando el importe son VARIAS filas.**
    /// Ticket `bridge-de-grupos-pierde-la-marca-de-sus-patas`.
    ///
    /// Los cuatro numeradores del umbral suman `adjustment.amountInPreferredCurrency(tx)`, que en un
    /// gasto de grupo bridgeado es la pata real MÁS las de préstamo. El flag de la fila describe
    /// solo una de ellas, y las de préstamo están suprimidas del recorrido: nadie las mira. Este
    /// scan es lo que impide que un consumidor NUEVO —o un revert de una línea— vuelva a leer el
    /// flag crudo al lado de un importe sintetizado.
    ///
    /// Los tests de comportamiento están en `GroupBridgeApproximateMarkTests`; esto solo cierra el
    /// hueco del quinto consumidor que todavía no existe.
    ///
    /// Va con `arguments:` y no con un bucle a propósito: `scope` LANZA, así que un ancla rota
    /// dentro de un `for` aborta la iteración y los ficheros siguientes se dejan de comprobar en
    /// silencio. Con `arguments:` cada fichero es un caso independiente.
    @Test("Los numeradores del umbral leen la magnitud del ajuste, no el flag de la fila",
          arguments: [
        // Desde el 2026-10-10 la regla vive en `CashFlowCalculator.resolvedAmount`, compartida por el
        // Panel y Registros (ticket `records-summary-mixes-preferred-currencies`): se fija el helper y
        // que los productores deleguen en él. El hero del Panel se sumó el mismo día
        // (`stats-aggregators-sum-stored-amounts-from-other-preferred-currencies`): resuelve con el
        // helper y su numerador sale de esa MISMA resolución.
        (fichero: "Yala/App/Logic/Calculators/HeroBucketsCalculator.swift",
         desde: "static func calculate(", hasta: "return Buckets(",
         accessor: "let resolved = CashFlowCalculator.resolvedAmount("),
        (fichero: "Yala/App/Logic/Calculators/HeroBucketsCalculator.swift",
         desde: "static func calculate(", hasta: "return Buckets(",
         accessor: "let approximate = resolved.approximateMagnitude"),
        (fichero: "Yala/App/Logic/Calculators/CashFlowCalculator.swift",
         desde: "static func resolvedAmount(", hasta: "static func calculateCashFlow(",
         accessor: "adjustment.approximateMagnitude(tx, magnitude: abs(value))"),
        (fichero: "Yala/App/Logic/Calculators/CashFlowCalculator.swift",
         desde: "static func calculateCashFlow(", hasta: "var chartData: [CashFlowData] = []",
         accessor: "let resolved = resolvedAmount("),
        (fichero: "Yala/App/ViewModels/RecordsViewModel.swift",
         desde: "private func calculateSummary(", hasta: "let newSummary = RecordsSummary(",
         accessor: "let resolved = CashFlowCalculator.resolvedAmount("),
        // El widget delega en el helper desde el 2026-10-11
        // (`widgets-sum-stored-amounts-from-other-preferred-currencies`), y su numerador sale de esa
        // MISMA resolución, como el hero.
        // Desde el lote 7 de eficiencia (2026-11-27) la foto resuelve cada fila UNA vez al leerla
        // (`FilaFotoWidget`) y los períodos suman esa resolución (`tx.resuelto`).
        (fichero: "Yala/App/Logic/FotoWidgetsArranque/FilaFotoWidget.swift",
         desde: "func leer(_ tx: TransactionItem) -> FilaFotoWidget {", hasta: "let cuenta = tx.account",
         accessor: "resuelto = CashFlowCalculator.resolvedAmount("),
        (fichero: "Yala/Services/WidgetDataCache.swift",
         desde: "static func buildPeriodSummary(", hasta: "var balanceApproximateMagnitude",
         accessor: "let approximate = resolved.approximateMagnitude"),
    ])
    func thresholdNumeratorsReadTheAdjustmentMagnitude(
        ambito: (fichero: String, desde: String, hasta: String, accessor: String)
    ) throws {
        let cuerpo = try Self.scope(
            try Self.code(ambito.fichero), from: ambito.desde, to: ambito.hasta
        )
        #expect(cuerpo.contains(ambito.accessor), """
            \(ambito.fichero) tiene que pedirle la magnitud dudosa al ajuste
            (`\(ambito.accessor)`), y pasarle la MISMA magnitud que suma al denominador.
            """)
        #expect(!cuerpo.contains("isExchangeRateProvisional"), """
            \(ambito.fichero) lee el flag de la FILA dentro del bucle que suma el importe AJUSTADO.
            En un gasto de grupo ese importe es el NETO de varias patas y el flag describe una sola:
            un gasto del que el 90 % salió de una tasa dudosa se cuenta 100 % exacto, y como el
            umbral es un cociente, además desplaza la marca del bucket entero.
            """)
    }

    /// La contrapartida del scan de arriba: el saldo del período del widget **no** lleva ajuste de
    /// bridge, así que no pide la magnitud al ajuste. Sin esto, el arreglo de este ticket invita a
    /// cablear el accessor también aquí, y ahí sí cambiaría el número que se muestra.
    ///
    /// Desde `panel-balance-chart-contradicts-its-own-figure` (2026-10-16) ese saldo sigue la regla
    /// de la curva de la app —la fila ENTERA en su divisa nativa, el saldo por divisa valorado al
    /// cierre con la tasa de ese día (`BalanceValuation`)— y su magnitud dudosa es la calidad de esa
    /// conversión. Antes resolvía cada fila con `resolvedAmount` y `adjustment: .none`.
    @Test("El saldo del período del widget suma la fila entera, valorada al cierre, sin ajuste")
    func unadjustedSurfacesKeepTheRowFlag() throws {
        let cache = try Self.code("Yala/Services/WidgetDataCache.swift")

        let saldo = try Self.scope(
            cache, from: "if let allTx = filasParaSaldo {",
            to: "let categorySlices = categoryExpenseSlices("
        )
        // Desde el lote 7 de eficiencia (2026-11-27) el saldo suma filas leídas una vez (`FilaFotoWidget`):
        // `sumarNativo` es lo que `LiveBalanceCalculator.addNative` haría con el movimiento.
        #expect(saldo.contains("tx.entraEnSaldo"))
        #expect(saldo.contains("tx.sumarNativo(a: &native)"), """
            El saldo del período suma la fila ENTERA —los saldos reflejan montos reales, no «mi
            parte»—, en su divisa nativa: la regla del saldo vivo.
            """)
        let fila = try Self.code("Yala/App/Logic/FotoWidgetsArranque/FilaFotoWidget.swift")
        let vivo = try Self.code("Yala/App/Logic/Calculators/LiveBalanceCalculator.swift")
        // Desde el lote 8 de eficiencia (27-nov-2026) `addNative(_:to:)` delega en `addNative(moneda:monto:to:)`, que es la
        // que suma también el saldo vivo sobre lo ya leído (`SumaSaldoVivo`).
        #expect(vivo.contains("addNative(moneda: transaction.currencyCode, monto: transaction.summableAmount, to: &nativeBalances)"))
        #expect(vivo.contains("nativeBalances[moneda, default: 0] += monto"), """
            `addNative` cambió: `FilaFotoWidget.sumarNativo` es su espejo y tiene que cambiar con él.
            """)
        #expect(fila.contains("saldos[monedaNativa, default: 0] += montoNativo"))
        #expect(fila.contains("monedaNativa: tx.currencyCode,"))
        #expect(fila.contains("montoNativo: tx.summableAmount,"))
        #expect(fila.contains("entraEnSaldo: LiveBalanceCalculator.entersBalance(tx),"))
        #expect(saldo.contains("let converted = valuation.value(native, at: closing)"), """
            Y se valora al cierre del período con `BalanceValuation`: la tasa de ese día, o la regla del saldo vivo si
            el período llega a hoy.
            """)
        #expect(saldo.contains("balanceApproximateMagnitude = (converted.approximateMagnitude as NSDecimalNumber).doubleValue"))
        #expect(!saldo.contains("adjustment"), """
            Cablear aquí el ajuste emparejaría una magnitud neteada con un importe sin netear.
            """)

        // La fila de `WidgetTransaction` también lleva su flag crudo, y eso ya lo fija
        // `homeWidgetProducesAndPaintsTheMark` unos tests más arriba: no se repite aquí.
    }
}

@Suite("El umbral replicado en el widget no puede divergir del de la app")
struct WidgetApproximateThresholdParityTests {

    /// `ApproximateMarkThreshold` no está en la membership del target `YalaWidgetsExtension`, así
    /// que su camino de emergencia replica el umbral. Una réplica sin test de paridad es una copia
    /// que se queda atrás en silencio.
    private func replica(approximate: Double, total: Double) -> Bool {
        let noiseFloor = 0.01
        let fraction = 0.05
        let approximateMagnitude = abs(approximate)
        guard approximateMagnitude > noiseFloor else { return false }
        let totalMagnitude = abs(total)
        guard totalMagnitude > noiseFloor else { return true }
        return approximateMagnitude >= fraction * totalMagnitude * (1 - 1e-9)
    }

    /// **Por qué este test lee el CUERPO ENTERO y no dos literales.** La primera versión grepeaba
    /// `let fraction = 0.05` y poco más, y la review adversarial del 2026-09-09 lo tumbó: invertir
    /// los dos guards, cambiar `>=` por `>` o quitar la tolerancia relativa dejaba la suite en
    /// verde. Y no hay alternativa por comportamiento: `YalaTests` compila `YalaTests` + el target
    /// `Yala`, **nunca `YalaWidgets`** (`project.pbxproj`), así que `marksApproximate` es
    /// inalcanzable desde aquí — igual que `WidgetDataService.loadSnapshot`, que ya se vigila así en
    /// `WidgetSessionSealTests`. Fijar el cuerpo normalizado es la red más fuerte disponible.
    @Test("La réplica del widget es el mismo algoritmo, línea a línea")
    func replicaMatchesTheSourceOfTruth() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
        let service = try String(
            contentsOf: root.appendingPathComponent("YalaWidgets/Services/WidgetDataService.swift"),
            encoding: .utf8
        )
        let fn = try #require(service.range(of: "private static func marksApproximate"))
        let cuerpo = String(service[fn.lowerBound...].prefix(700))

        // Cada paso del algoritmo, en orden y con su forma exacta. Normalizado a una sola línea sin
        // espacios de más para que reindentar no lo rompa.
        let plano = cuerpo
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") }
            .joined(separator: " ")

        for paso in [
            "let noiseFloor = 0.01",
            "let fraction = 0.05",
            "let approximateMagnitude = abs(approximate)",
            "guard approximateMagnitude > noiseFloor else { return false }",
            "let totalMagnitude = abs(total)",
            "guard totalMagnitude > noiseFloor else { return true }",
            "return approximateMagnitude >= fraction * totalMagnitude * (1 - 1e-9)",
        ] {
            #expect(plano.contains(paso), """
                La réplica del widget perdió «\(paso)». No es cosmético: cada uno de estos pasos
                cambia el resultado en algún borde, y aquí no hay test de comportamiento posible.
                """)
        }

        // Y el ORDEN de los dos guards, que decide el caso «denominador inservible».
        let iNum = try #require(plano.range(of: "guard approximateMagnitude > noiseFloor"))
        let iDen = try #require(plano.range(of: "guard totalMagnitude > noiseFloor"))
        #expect(iNum.lowerBound < iDen.lowerBound, """
            El guard del NUMERADOR va primero. Invertidos, un total de cero con cero aproximado
            marcaría — justo el caso que blinda al usuario monomoneda.
            """)

        #expect(ApproximateMarkThreshold.fraction == 0.05, """
            El original cambió de umbral y la réplica del widget se quedó en 0.05: el mismo saldo
            saldría marcado en la app y exacto en la pantalla de inicio.
            """)
    }

    @Test("Réplica y original responden lo mismo en los bordes que importan")
    func replicaAgreesWithTheOriginal() {
        let casos: [(Double, Double)] = [
            (0, 1000),          // nada aproximado
            (0.005, 1000),      // por debajo del suelo de ruido
            (49, 1000),         // 4,9 % — no llega
            (50, 1000),         // 5 % exacto — el borde inclusivo
            (0.15, 3.0),        // el 5 % que en binario se queda corto por un ulp
            (500, 1000),        // 50 %
            (100, 0.001),       // denominador inservible
            (0.005, 0.05),      // 10 % del total, pero el numerador no llega al suelo de ruido
            (0.02, 0.005),      // numerador sobre el suelo, denominador por debajo
            (0, 0),             // todo en cero
            (-60, 1000),        // magnitudes: el signo no debe importar
            (60, -1000),
        ]
        for (approximate, total) in casos {
            #expect(
                replica(approximate: approximate, total: total)
                    == ApproximateMarkThreshold.marks(approximate: approximate, total: total),
                "divergen en (aproximado: \(approximate), total: \(total))"
            )
        }
    }
}
