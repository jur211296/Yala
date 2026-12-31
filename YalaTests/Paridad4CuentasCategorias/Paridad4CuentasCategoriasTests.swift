//
//  Paridad4CuentasCategoriasTests.swift
//  YalaTests
//
//  Lo que la web tenía y el iPhone no, en cuentas y categorías (YAL-888), con los ejemplos del ticket: ver los registros de
//  una cuenta (CTA-40), la TREA y el vencimiento (CTA-42), crear una categoría de ingreso (CTA-53) y ver los registros de
//  una categoría o una etiqueta (CTA-61).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Paridad 4 · ver en Registros", .serialized)
@MainActor
struct Paridad4VerEnRegistrosTests {

    /// Una sesión con otros filtros puestos, los que «ver los de esta categoría» no puede arrastrar.
    private func sesionConFiltros(_ context: ModelContext) throws -> (SessionState, YalaCategory, Account, YalaTag) {
        let comida = YalaCategory(name: "Comida", colorHex: "#FF9500", isIncome: false)
        let ocio = YalaCategory(name: "Ocio", colorHex: "#FF9500", isIncome: false)
        let sueldo = Account(
            name: "Sueldo", currencyCode: "PEN", colorHex: "#6366F1", iconName: "star.fill",
            type: AccountType.checking.rawValue)
        let viaje = YalaTag(name: "Viaje", colorHex: "#6366F1")
        context.insert(comida)
        context.insert(ocio)
        context.insert(sueldo)
        context.insert(viaje)
        try context.save()
        let sesion = SessionState()
        sesion.selectedCategoryIDs = [ocio.persistentModelID]
        sesion.excludedTags = [viaje.persistentModelID]
        sesion.searchText = "taxi"
        sesion.choosePeriod(.thisMonth)
        return (sesion, comida, sueldo, viaje)
    }

    @Test("Una categoría: solo ella y de todo el tiempo; los filtros de antes se van")
    func categoria() throws {
        let context = try makeTestContext()
        let (sesion, comida, _, _) = try sesionConFiltros(context)
        VerEnRegistros.preparar(.categoria(comida.persistentModelID), en: sesion)
        #expect(sesion.selectedCategoryIDs == [comida.persistentModelID])
        #expect(sesion.selectedSubcategoryIDs.isEmpty)
        #expect(sesion.excludedTags.isEmpty)
        #expect(sesion.searchText.isEmpty)
        #expect(sesion.selectedPeriod == .allTime)
    }

    @Test("Una etiqueta que estaba oculta en el filtro se ve, sola y de todo el tiempo")
    func etiqueta() throws {
        let context = try makeTestContext()
        let (sesion, _, _, viaje) = try sesionConFiltros(context)
        VerEnRegistros.preparar(.etiqueta(viaje.persistentModelID), en: sesion)
        #expect(sesion.selectedTags == [viaje.persistentModelID])
        #expect(sesion.excludedTags.isEmpty)
        #expect(sesion.selectedCategoryIDs.isEmpty)
        #expect(sesion.selectedPeriod == .allTime)
    }

    @Test("Una cuenta: con el período de su hoja, también el personalizado")
    func cuenta() throws {
        let context = try makeTestContext()
        let (sesion, _, sueldo, _) = try sesionConFiltros(context)
        VerEnRegistros.preparar(.cuenta(sueldo.persistentModelID), periodo: .lastMonth, en: sesion)
        #expect(sesion.selectedAccountIDs == [sueldo.persistentModelID])
        #expect(sesion.selectedCategoryIDs.isEmpty)
        #expect(sesion.selectedPeriod == .lastMonth)

        let rango = DateInterval(start: Date(timeIntervalSince1970: 1_790_000_000), duration: 86_400 * 9)
        VerEnRegistros.preparar(.cuenta(sueldo.persistentModelID), periodo: .custom, rango: rango, en: sesion)
        #expect(sesion.selectedPeriod == .custom)
        #expect(sesion.customDateRange == rango)
    }

    @Test("«Ver todos los registros» no sale con la cuenta excluida ni sin registros")
    func cuandoSale() {
        #expect(VerEnRegistros.ofreceVerTodos(cuentaExcluida: false, hayRegistros: true))
        #expect(!VerEnRegistros.ofreceVerTodos(cuentaExcluida: true, hayRegistros: true))
        #expect(!VerEnRegistros.ofreceVerTodos(cuentaExcluida: false, hayRegistros: false))
    }
}

@Suite("Paridad 4 · la TREA y el vencimiento en la hoja de la cuenta")
@MainActor
struct Paridad4InteresTests {

    private let quinceDeMarzo = Calendar.current.date(from: DateComponents(year: 2027, month: 3, day: 15)) ?? .now

    @Test("Un ahorro a plazo al 7 % que vence el 15 de marzo enseña las dos cosas")
    func ahorroAPlazo() throws {
        let contenido = try #require(CuentaInteresLogica.contenido(tasa: 0.07, vence: quinceDeMarzo))
        #expect(contenido.tasa == Metas24Text.accountRate(Metas24Text.percent(0.07)))
        #expect(contenido.tasa?.contains("7") == true)
        #expect(contenido.vence == Metas24Text.day(quinceDeMarzo))
        #expect(contenido.vence?.contains("15") == true)
    }

    @Test("Con una sola de las dos sale esa; sin ninguna, o con una tasa que no vale, nada")
    func parciales() {
        #expect(CuentaInteresLogica.contenido(tasa: 0.035, vence: nil)?.vence == nil)
        #expect(CuentaInteresLogica.contenido(tasa: nil, vence: quinceDeMarzo)?.tasa == nil)
        #expect(CuentaInteresLogica.contenido(tasa: 0, vence: quinceDeMarzo)?.tasa == nil)
        #expect(CuentaInteresLogica.contenido(tasa: nil, vence: nil) == nil)
        #expect(CuentaInteresLogica.contenido(tasa: 0, vence: nil) == nil)
        #expect(CuentaInteresLogica.contenido(tasa: .nan, vence: nil) == nil)
    }
}

@Suite("Paridad 4 · una categoría de ingreso", .serialized)
@MainActor
struct Paridad4CategoriaDeIngresoTests {

    private func nueva(_ context: ModelContext) throws -> (CategoryDetailViewModel, YalaCategory) {
        let borrador = YalaCategory(name: "", colorHex: "#6366F1", isIncome: false)
        context.insert(borrador)
        try context.save()
        let viewModel = CategoryDetailViewModel(category: borrador, isNewCategory: true)
        viewModel.setContext(context, deletionService: .shared)
        return (viewModel, borrador)
    }

    @Test("Nace como gasto; con «Ingreso» elegido se guarda como ingreso y su subcategoría sin necesidad")
    func seGuardaComoIngreso() throws {
        let context = try makeTestContext()
        let (viewModel, borrador) = try nueva(context)
        #expect(!viewModel.isIncome)
        let sub = Subcategory(name: "Clases", colorHex: "#6366F1", isDefaultSeed: false, category: borrador)
        sub.need = .essential
        context.insert(sub)
        try context.save()
        viewModel.loadSubcategories()

        viewModel.name = "Freelance"
        viewModel.isIncome = true
        viewModel.applySide()
        #expect(borrador.isIncome, "La pantalla de la subcategoría lee el lado del borrador.")
        #expect(viewModel.saveCategory())
        #expect(borrador.isIncome)
        #expect(sub.need == .unclassified)
    }

    @Test("Volver a «Gasto» antes de guardar la deja como gasto")
    func volverAGasto() throws {
        let context = try makeTestContext()
        let (viewModel, borrador) = try nueva(context)
        viewModel.isIncome = true
        viewModel.applySide()
        #expect(viewModel.hasUnsavedChanges)
        viewModel.isIncome = false
        viewModel.applySide()
        #expect(!borrador.isIncome)
        #expect(!viewModel.hasUnsavedChanges)
    }

    @Test("El nombre repetido se mira en el lado elegido")
    func nombreEnSuLado() throws {
        let context = try makeTestContext()
        context.insert(YalaCategory(name: "Ventas", colorHex: "#22C55E", isIncome: true))
        let (viewModel, _) = try nueva(context)
        viewModel.name = "Ventas"
        #expect(!viewModel.isNameTaken)
        viewModel.isIncome = true
        viewModel.applySide()
        #expect(viewModel.isNameTaken)
    }

    @Test("Una que ya existe no cambia de lado")
    func laQueExisteNoCambia() throws {
        let context = try makeTestContext()
        let comida = YalaCategory(name: "Comida", colorHex: "#FF9500", isIncome: false)
        context.insert(comida)
        try context.save()
        let viewModel = CategoryDetailViewModel(category: comida)
        viewModel.setContext(context, deletionService: .shared)
        viewModel.isIncome = true
        viewModel.applySide()
        #expect(!comida.isIncome)
    }
}
