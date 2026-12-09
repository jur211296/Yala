//
//  FluidezVarianteBTests.swift
//  YalaTests
//
//  Encargo «Fluidez del scroll en el Panel y las pantallas más pesadas» (2-dic-2026), bloque D. Variante B: la fila de
//  botones bajo el hero se fue y el «+» flotante está siempre. Lo que se quita del scroll es el repintado de la página
//  entera cada vez que la fila entraba o salía de la vista (`revealsFloatingActionWhenScrolledAway` escribía un `@State`
//  del `body`). Decisiones de Jürgen del mismo día, tras ver el lienzo: flota un solo «+» (`BotonMas`); un toque abre su
//  hoja (Manual, Voz, Imagen y Yala IA; en Grupos, Gasto, Voz, Foto y Yala IA) y mantenerlo abre el abanico. Presupuestos
//  y Pagos planificados vuelven a su fila de botones bajo el hero y no llevan nada flotante.
//

import Foundation
import Testing

@Suite("Fluidez · variante B: sin fila de botones bajo el hero y con el «+» siempre")
struct FluidezVarianteBTests {

    /// Las seis pantallas del encargo.
    static let pantallas = [
        "Yala/App/Views/Panel/PanelView.swift",
        "Yala/App/Views/Records/RecordsStandaloneView.swift",
        "Yala/App/Views/Statistics/DetailContainerView.swift",
        "Yala/App/Views/Planning/BudgetsListView.swift",
        "Yala/App/Views/Planning/ScheduledPaymentsView.swift",
        "Yala/App/Views/Groups/GroupsContainerView.swift",
    ]

    @Test("Ninguna de las seis vigila el scroll para sacar el «+»", arguments: pantallas)
    func sinVigiaDeScroll(_ path: String) throws {
        let code = FluidezFuente.codeOnly(try FluidezFuente.repoFile(path))
        #expect(!code.contains("revealsFloatingActionWhenScrolledAway"))
        #expect(!code.contains("showFloatingActions"))
        #expect(!code.contains("showFloatingNew"))
    }

    @Test("Las listas que montan esas pantallas tampoco")
    func listasSinVigia() throws {
        for path in [
            "Yala/App/Views/Planning/ScheduledPaymentsListView.swift",
            "Yala/App/Views/Statistics/CategoriesTabView.swift",
            "Yala/App/Views/Statistics/InsightsTabView.swift",
            "Yala/App/Views/Statistics/TrendsTabView.swift",
            "Yala/App/Views/Statistics/RecordsTabView.swift",
        ] {
            let code = FluidezFuente.codeOnly(try FluidezFuente.repoFile(path))
            #expect(!code.contains("revealsFloatingActionWhenScrolledAway"), "\(path)")
            #expect(!code.contains("StatsQuickActionsSlot"), "\(path)")
            #expect(!code.contains("showsFloatingNew"), "\(path)")
        }
    }

    @Test("La fila del Panel y la de Estadísticas ya no existen")
    func filasBorradas() throws {
        #expect(throws: (any Error).self) {
            try FluidezFuente.repoFile("Yala/App/Views/Panel/Components/PanelQuickActionsRow.swift")
        }
        #expect(throws: (any Error).self) {
            try FluidezFuente.repoFile("Yala/App/Views/Statistics/StatsQuickActions.swift")
        }
    }

    @Test("El Panel saca el «+» salvo en la llegada tranquila")
    func panelSoloCallaEnLaLlegadaTranquila() throws {
        let code = FluidezFuente.codeOnly(try FluidezFuente.repoFile("Yala/App/Views/Panel/PanelView.swift"))
        // Lote nocturno A de 2.3.1: tampoco bajo el esqueleto con forma de datos (no ofrece «Crea tu primera cuenta»).
        #expect(code.contains("if !isQuietArrival && !hidesFABForDataSkeleton { FABStackView("))
    }

    @Test("Registros y Estadísticas callan el «+» solo en selección, duplicados o con el registro tapando la lista")
    func registrosYEstadisticas() throws {
        let records = FluidezFuente.codeOnly(try FluidezFuente.repoFile("Yala/App/Views/Records/RecordsStandaloneView.swift"))
        #expect(records.contains(
            "private var showsFloatingActions: Bool { !recordsViewModel.isSelectionMode && "
                + "!recordsViewModel.duplicateModeActive }"))
        let stats = FluidezFuente.codeOnly(try FluidezFuente.repoFile("Yala/App/Views/Statistics/DetailContainerView.swift"))
        #expect(stats.contains(
            "private var showsFloatingActions: Bool { !recordsViewModel.isSelectionMode && "
                + "!recordsViewModel.duplicateModeActive && !recordPaneCoversList }"))
    }

    @Test("Presupuestos y Pagos: su fila de botones bajo el hero y nada flotante")
    func planificacion() throws {
        let budgets = FluidezFuente.codeOnly(try FluidezFuente.repoFile("Yala/App/Views/Planning/BudgetsListView.swift"))
        #expect(budgets.contains("\"budgets_create_button\""))
        #expect(!budgets.contains("\"budgets_create_fab\""))
        let payments = FluidezFuente.codeOnly(
            try FluidezFuente.repoFile("Yala/App/Views/Planning/ScheduledPaymentsListView.swift"))
        #expect(payments.contains("\"scheduled_payments_create_button\""))
        let paymentsHost = FluidezFuente.codeOnly(
            try FluidezFuente.repoFile("Yala/App/Views/Planning/ScheduledPaymentsView.swift"))
        #expect(!paymentsHost.contains("scheduled_payments_create_fab"))
        for code in [budgets, payments, paymentsHost] {
            #expect(!code.contains("BotonMas("))
            #expect(!code.contains("ExpandableFAB("))
        }
    }

    @Test("Grupos: con grupos activos, un solo «+» con gasto, voz, foto y Yala IA")
    func grupos() throws {
        let code = FluidezFuente.codeOnly(try FluidezFuente.repoFile("Yala/App/Views/Groups/GroupsContainerView.swift"))
        #expect(code.contains("if !viewModel.activeGroups.isEmpty { newGroupFAB }"))
        let fab = try FluidezFuente.block(after: "BotonMas(", in: code, open: "(", close: ")")
        let ids = ["groups_fab_new_expense", "groups_fab_voice", "groups_fab_photo", "groups_fab_ai"]
        let posiciones = try ids.map { id in try #require(fab.range(of: "\"\(id)\"")).lowerBound }
        #expect(posiciones == posiciones.sorted(), "el orden de la hoja es el del lienzo aprobado")
        #expect(fab.contains("idBoton: \"groups_fab_new\""))
        #expect(!code.contains("groups_fab_new_group"), "«Nuevo grupo» vive en la barra, no en el «+»")
    }

    @Test("Panel, Registros y Estadísticas: un solo «+», sin Yala IA suelto")
    func unSoloMas() throws {
        let fab = FluidezFuente.codeOnly(try FluidezFuente.repoFile("Yala/App/Views/Shared/FABStackView.swift"))
        #expect(fab.contains("idBoton: \"fab_new_transaction\""))
        let ids = ["fab_manual", "fab_voice", "fab_image", "fab_chat"]
        let posiciones = try ids.map { id in try #require(fab.range(of: "\"\(id)\"")).lowerBound }
        #expect(posiciones == posiciones.sorted(), "Manual, Voz, Imagen y Yala IA, en ese orden")
        #expect(!fab.contains("GlassEffectContainer"), "ya no hay dos círculos que fundir")
    }
}
