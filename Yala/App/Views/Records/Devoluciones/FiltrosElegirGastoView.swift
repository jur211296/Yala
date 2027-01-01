//
//  FiltrosElegirGastoView.swift
//  Yala
//
//  Los filtros de «Elige el gasto» (devoluciones, propuesta E, pieza 5): las fichas bajo el campo de búsqueda y la hoja
//  que abre cada una, o todas juntas. Se aplican al tocar; «Ver 12 gastos» solo cierra. Escriben en
//  `ElegirGastoLogic.Filtros`, que es del buscador: nada de la sesión (Registros, Panel) cambia.
//

import SwiftUI

/// Qué enseña la hoja: un filtro o todos.
enum HojaDeFiltrosDeGasto: String, Identifiable {
    case todos, periodo, cuenta, categoria, monto

    var id: String { rawValue }
}

// MARK: - Lo que dice cada filtro

@MainActor
enum NombresDeFiltrosDeGasto {
    typealias Periodo = PeriodoElegirGastoLogic.Periodo

    static func periodo(_ periodo: Periodo, ahora: Date = .now, calendar: Calendar = .current) -> String {
        switch periodo {
        case .todo: return L10n.Period.allTime
        case .hoy: return L10n.Date.today
        case .ultimos7: return L10n.Period.last7Days
        case .ultimos30: return L10n.Period.last30Days
        case .esteAnio: return L10n.Period.thisYear
        case .mes(let mes): return nombre(mes, ahora: ahora, calendar: calendar)
        case .rango(let desde, let hasta):
            let (primera, ultima) = PeriodoElegirGastoLogic.ordenadas(desde, hasta)
            switch (primera, ultima) {
            case (let a?, let b?):
                let (a, b) = (dia(a, ahora: ahora, calendar: calendar), dia(b, ahora: ahora, calendar: calendar))
                return a == b ? a : DevolucionesEFiltrosText.rango(a, b)
            case (let a?, nil): return DevolucionesEFiltrosText.desde(dia(a, ahora: ahora, calendar: calendar))
            case (nil, let b?): return DevolucionesEFiltrosText.hasta(dia(b, ahora: ahora, calendar: calendar))
            case (nil, nil): return L10n.Period.allTime
            }
        }
    }

    /// «Este mes», «Octubre» o, de otro año, «Octubre de 2025».
    static func nombre(_ mes: PeriodoElegirGastoLogic.Mes, ahora: Date = .now, calendar: Calendar = .current) -> String {
        let actual = PeriodoElegirGastoLogic.Mes(ahora, calendar: calendar)
        if mes == actual { return L10n.Period.thisMonth }
        guard let inicio = mes.inicio(calendar) else { return "" }
        let estilo = Date.FormatStyle(locale: AppLocale.current, calendar: calendar, timeZone: calendar.timeZone)
            .month(.wide)
        let texto = inicio.formatted(mes.anio == actual.anio ? estilo : estilo.year())
        return texto.prefix(1).uppercased(with: AppLocale.current) + texto.dropFirst()
    }

    private static func dia(_ fecha: Date, ahora: Date, calendar: Calendar) -> String {
        let estilo = Date.FormatStyle(locale: AppLocale.current, calendar: calendar, timeZone: calendar.timeZone)
            .day().month(.abbreviated)
        return fecha.formatted(calendar.isDate(fecha, equalTo: ahora, toGranularity: .year) ? estilo : estilo.year())
    }

    static func cuentas(_ filtros: ElegirGastoLogic.Filtros, _ opciones: ElegirGastoLogic.Opciones) -> String? {
        CategoryFilterSummaryLogic.text(
            names: opciones.cuentas.filter { filtros.cuentas.contains($0.id) }.map(\.nombre))
    }

    /// Una categoría entera dice su nombre; con subcategorías elegidas, el de ellas.
    static func categorias(_ filtros: ElegirGastoLogic.Filtros, _ opciones: ElegirGastoLogic.Opciones) -> String? {
        CategoryFilterSummaryLogic.text(names: opciones.categorias.flatMap { categoria -> [String] in
            guard let elegidas = filtros.categorias[categoria.id] else { return [] }
            if elegidas.isEmpty { return [categoria.nombre] }
            return categoria.subcategorias.filter { elegidas.contains($0.id) }.map(\.nombre)
        })
    }

    static func etiquetas(_ filtros: ElegirGastoLogic.Filtros, _ opciones: ElegirGastoLogic.Opciones) -> String? {
        CategoryFilterSummaryLogic.text(
            names: opciones.etiquetas.filter { filtros.etiquetas.contains($0.id) }.map(\.nombre))
    }

    static func necesidades(_ filtros: ElegirGastoLogic.Filtros) -> String? {
        CategoryFilterSummaryLogic.text(
            names: SubcategoryNeed.allCases.filter(filtros.necesidades.contains).map(\.displayName))
    }

    static func monto(_ monto: ElegirGastoLogic.Monto, formato: (Double) -> String) -> String? {
        guard monto.tope != nil else { return nil }
        switch monto.tipo {
        case .cualquiera: return nil
        case .cerca: return monto.a.map { DevolucionesEFiltrosText.cerca(formato($0)) }
        case .mayor: return monto.a.map { DevolucionesEFiltrosText.mayor(formato($0)) }
        case .menor: return monto.a.map { DevolucionesEFiltrosText.menor(formato($0)) }
        case .entre:
            switch (monto.a, monto.b) {
            case (let a?, let b?): return DevolucionesEFiltrosText.rango(formato(min(a, b)), formato(max(a, b)))
            case (let a?, nil): return DevolucionesEFiltrosText.desde(formato(a))
            case (nil, let b?): return DevolucionesEFiltrosText.hasta(formato(b))
            case (nil, nil): return nil
            }
        }
    }

    static func tipo(_ tipo: ElegirGastoLogic.Monto.Tipo) -> String {
        switch tipo {
        case .cualquiera: L10n.Export.any
        case .cerca: DevolucionesEFiltrosText.cerca
        case .mayor: L10n.Export.greaterThan
        case .menor: L10n.Export.lessThan
        case .entre: L10n.Export.between
        }
    }
}

// MARK: - Las fichas

/// Período, Cuenta, Categoría y Monto siempre a la vista; los demás, solo puestos. Se parten en líneas.
struct FichasDeFiltrosDeGasto: View {
    @Binding var filtros: ElegirGastoLogic.Filtros
    let opciones: ElegirGastoLogic.Opciones
    let abrir: (HojaDeFiltrosDeGasto) -> Void

    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        FilterBandLayout {
            ficha(
                DevolucionesEFiltrosIDs.periodo, L10n.Export.period, .periodo,
                valor: filtros.periodo.estaActivo ? NombresDeFiltrosDeGasto.periodo(filtros.periodo) : nil
            ) { filtros.periodo = .todo }
            ficha(
                DevolucionesEFiltrosIDs.cuenta, L10n.Search.Filter.account, .cuenta,
                valor: NombresDeFiltrosDeGasto.cuentas(filtros, opciones)
            ) { filtros.cuentas = [] }
            ficha(
                DevolucionesEFiltrosIDs.categoria, L10n.Search.Filter.category, .categoria,
                valor: NombresDeFiltrosDeGasto.categorias(filtros, opciones)
            ) { filtros.categorias = [:] }
            ficha(
                DevolucionesEFiltrosIDs.monto, L10n.Transaction.amount, .monto,
                valor: NombresDeFiltrosDeGasto.monto(filtros.monto) {
                    appPreferences.currencySinTapar($0, currencyCode: filtros.divisaDelMonto)
                }
            ) { filtros.monto = .init() }

            if let valor = NombresDeFiltrosDeGasto.necesidades(filtros) {
                puesta(DevolucionesEFiltrosIDs.necesidad, valor, .todos) { filtros.necesidades = [] }
            }
            if let valor = NombresDeFiltrosDeGasto.etiquetas(filtros, opciones) {
                puesta(DevolucionesEFiltrosIDs.etiquetas, valor, .todos) { filtros.etiquetas = [] }
            }
            if let divisa = filtros.divisa {
                puesta(DevolucionesEFiltrosIDs.moneda, divisa, .todos) { filtros.divisa = nil }
            }
        }
    }

    @ViewBuilder
    private func ficha(
        _ id: String, _ nombre: String, _ hoja: HojaDeFiltrosDeGasto, valor: String?, quitar: @escaping () -> Void
    ) -> some View {
        if let valor {
            puesta(id, valor, hoja, quitar: quitar)
        } else {
            Button { abrir(hoja) } label: {
                HStack(spacing: DS.Chip.spacing) {
                    Text(nombre)
                        .font(DS.Typography.caption)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(DS.Typography.indicator)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, DS.Spacing.md)
                .frame(minHeight: FilterChipView.closeHitSize)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .contentControlFill(Capsule())
            .pointerHighlight(cornerRadius: nil)
            .accessibilityIdentifier(id)
        }
    }

    private func puesta(
        _ id: String, _ valor: String, _ hoja: HojaDeFiltrosDeGasto, quitar: @escaping () -> Void
    ) -> some View {
        FilterChipView(text: valor, onClear: quitar)
            .opensFilters { abrir(hoja) }
            .highlighted()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(id)
    }
}

enum DevolucionesEFiltrosIDs {
    static let periodo = "elegir_gasto_ficha_periodo"
    static let cuenta = "elegir_gasto_ficha_cuenta"
    static let categoria = "elegir_gasto_ficha_categoria"
    static let monto = "elegir_gasto_ficha_monto"
    static let necesidad = "elegir_gasto_ficha_necesidad"
    static let etiquetas = "elegir_gasto_ficha_etiquetas"
    static let moneda = "elegir_gasto_ficha_moneda"
}

// MARK: - La hoja

struct HojaDeFiltrosDeGastoView: View {
    let hoja: HojaDeFiltrosDeGasto
    @Binding var filtros: ElegirGastoLogic.Filtros
    let opciones: ElegirGastoLogic.Opciones
    /// Cuántos gastos quedan; `nil` mientras se cuentan.
    let encontrados: Int?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedDetent: PresentationDetent = .medium

    private var sizing: SelectorSheetSizing { hoja == .todos ? .large : .mediumFirst }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.xxl) {
                    secciones
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.Spacing.lg)
                .readableColumn()
                .contentShape(Rectangle())
                .dismissKeyboardOnTap()
            }
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(sizing.background(
                selectedDetent: selectedDetent, usesLargeSheets: usesLargeSheets, dynamicTypeSize: dynamicTypeSize))
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if puesto {
                        YalaToolbarTextButton(
                            hoja == .todos ? DevolucionesEFiltrosText.limpiarTodo : DevolucionesEFiltrosText.limpiar,
                            action: limpiar)
                            .accessibilityIdentifier("elegir_gasto_filtros_limpiar")
                    }
                }
            }
            .safeAreaBar(edge: .bottom) {
                YalaPrimaryButton(encontrados.map { DevolucionesEFiltrosText.ver($0) } ?? L10n.Action.done) { dismiss() }
                    .accessibilityIdentifier("elegir_gasto_filtros_ver")
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }
        }
        .selectorSheetSizing(sizing, selectedDetent: $selectedDetent)
    }

    private var titulo: String {
        switch hoja {
        case .todos: L10n.Filters.title
        case .periodo: L10n.Export.period
        case .cuenta: L10n.Search.Filter.account
        case .categoria: L10n.Search.Filter.category
        case .monto: L10n.Transaction.amount
        }
    }

    @ViewBuilder
    private var secciones: some View {
        switch hoja {
        case .periodo: periodo
        case .cuenta: cuentas
        case .categoria: categorias
        case .monto:
            monto
            if opciones.divisas.count > 1 { seccion("dollarsign.circle", L10n.Filters.currency) { monedas } }
        case .todos:
            seccion("calendar", L10n.Export.period) { periodo }
            if !opciones.cuentas.isEmpty { seccion("creditcard", L10n.Search.Filter.account) { cuentas } }
            if !opciones.categorias.isEmpty { seccion("tag", L10n.Search.Filter.category) { categorias } }
            seccion("chart.bar.fill", L10n.Filters.need) { necesidades }
            seccion("banknote.fill", L10n.Transaction.amount) { monto }
            if opciones.divisas.count > 1 { seccion("dollarsign.circle", L10n.Filters.currency) { monedas } }
            if !opciones.etiquetas.isEmpty { seccion("number", L10n.Transaction.tags) { etiquetas } }
        }
    }

    private func seccion(
        _ icono: String, _ nombre: String, @ViewBuilder contenido: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Label(nombre, systemImage: icono)
                .font(DS.Typography.headline)
                .accessibilityAddTraits(.isHeader)
            contenido()
        }
    }

    // MARK: Cada filtro

    private var periodo: some View {
        SeccionDePeriodoDeGasto(periodo: $filtros.periodo, meses: opciones.meses)
    }

    private var cuentas: some View {
        FilterBandLayout {
            opcion(L10n.Filters.allAccounts, filtros.cuentas.isEmpty) { filtros.cuentas = [] }
            ForEach(opciones.cuentas) { cuenta in
                opcion(cuenta.nombre, filtros.cuentas.contains(cuenta.id), color: cuenta.color) {
                    filtros.cuentas.formSymmetricDifference([cuenta.id])
                }
            }
        }
    }

    private var categorias: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            FilterBandLayout {
                opcion(L10n.Filters.allCategories, filtros.categorias.isEmpty) { filtros.categorias = [:] }
                ForEach(opciones.categorias) { categoria in
                    opcion(categoria.nombre, filtros.categorias[categoria.id] != nil, color: categoria.color) {
                        filtros.alternarCategoria(categoria.id)
                    }
                }
            }
            ForEach(opciones.categorias.filter { filtros.categorias[$0.id] != nil && !$0.subcategorias.isEmpty }) {
                categoria in
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(DevolucionesEFiltrosText.subcategorias(de: categoria.nombre))
                        .font(DS.Typography.subheadlineEmphasized)
                        .accessibilityAddTraits(.isHeader)
                    Text(DevolucionesEFiltrosText.subcategoriasNota)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                    FilterBandLayout {
                        ForEach(categoria.subcategorias) { sub in
                            opcion(
                                sub.nombre, filtros.categorias[categoria.id]?.contains(sub.id) == true, color: sub.color
                            ) { filtros.alternarSubcategoria(sub.id, de: categoria.id) }
                        }
                    }
                }
            }
        }
    }

    private var necesidades: some View {
        FilterBandLayout {
            opcion(L10n.Filters.allNeeds, filtros.necesidades.isEmpty) { filtros.necesidades = [] }
            ForEach(SubcategoryNeed.allCases) { necesidad in
                opcion(necesidad.displayName, filtros.necesidades.contains(necesidad)) {
                    filtros.necesidades.formSymmetricDifference([necesidad])
                }
            }
        }
    }

    private var etiquetas: some View {
        FilterBandLayout {
            opcion(L10n.Filters.allTags, filtros.etiquetas.isEmpty) { filtros.etiquetas = [] }
            ForEach(opciones.etiquetas) { etiqueta in
                opcion(etiqueta.nombre, filtros.etiquetas.contains(etiqueta.id), color: etiqueta.color) {
                    filtros.etiquetas.formSymmetricDifference([etiqueta.id])
                }
            }
        }
    }

    private var monedas: some View {
        FilterBandLayout {
            opcion(L10n.Filters.allFeminine, filtros.divisa == nil) { filtros.divisa = nil }
            ForEach(opciones.divisas, id: \.self) { divisa in
                opcion(divisa, filtros.divisa == divisa) { filtros.divisa = divisa }
            }
        }
    }

    private var monto: some View {
        SeccionDeMontoDeGasto(monto: $filtros.monto, divisa: filtros.divisaDelMonto)
    }

    private func opcion(
        _ nombre: String, _ elegida: Bool, color: String? = nil, _ accion: @escaping () -> Void
    ) -> some View {
        OpcionDeFiltroDeGasto(nombre: nombre, elegida: elegida, color: color, accion: accion)
    }

    // MARK: Limpiar

    private var puesto: Bool {
        switch hoja {
        case .todos: filtros.activos > 0
        case .periodo: filtros.periodo.estaActivo
        case .cuenta: !filtros.cuentas.isEmpty
        case .categoria: !filtros.categorias.isEmpty
        case .monto: filtros.monto != .init() || filtros.divisa != nil
        }
    }

    private func limpiar() {
        DS.Haptic.selection()
        switch hoja {
        case .todos: filtros.limpiar()
        case .periodo: filtros.periodo = .todo
        case .cuenta: filtros.cuentas = []
        case .categoria: filtros.categorias = [:]
        case .monto:
            filtros.monto = .init()
            filtros.divisa = nil
        }
    }
}

// MARK: - Piezas

/// Una opción: se toca para ponerla o quitarla. El color va en un punto, no en el texto.
private struct OpcionDeFiltroDeGasto: View {
    let nombre: String
    let elegida: Bool
    var color: String?
    let accion: () -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Button {
            DS.Haptic.selection()
            accion()
        } label: {
            HStack(spacing: DS.Chip.spacing) {
                if let color {
                    Circle()
                        .fill(Color(hex: color))
                        .overlay(Circle().strokeBorder(elegida ? theme.onAccent : .clear, lineWidth: 1))
                        .frame(width: DS.Spacing.md, height: DS.Spacing.md)
                        .accessibilityHidden(true)
                }
                Text(nombre)
                    .font(DS.Typography.label)
                    .lineLimit(1)
            }
            .foregroundStyle(elegida ? theme.onAccent : Color.primary)
            .padding(.horizontal, DS.FormRow.paddingV)
            .frame(minHeight: FilterChipView.closeHitSize)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .contentControlFill(Capsule(), tint: elegida ? theme.accent : nil)
        .pointerHighlight(cornerRadius: nil)
        .accessibilityAddTraits(elegida ? .isSelected : [])
    }
}

private struct SeccionDePeriodoDeGasto: View {
    typealias Periodo = PeriodoElegirGastoLogic.Periodo

    @Binding var periodo: Periodo
    let meses: [PeriodoElegirGastoLogic.Mes]

    private static let sueltos: [Periodo] = [.todo, .hoy, .ultimos7, .ultimos30, .esteAnio]

    /// Los recientes y, si se eligió uno más antiguo, también ese.
    private var mesesALaVista: [PeriodoElegirGastoLogic.Mes] {
        let recientes = Array(meses.prefix(PeriodoElegirGastoLogic.mesesALaVista))
        if case .mes(let elegido) = periodo, !recientes.contains(elegido) { return recientes + [elegido] }
        return recientes
    }

    private var aniosAntiguos: [(anio: Int, meses: [PeriodoElegirGastoLogic.Mes])] {
        Dictionary(grouping: meses.dropFirst(PeriodoElegirGastoLogic.mesesALaVista), by: \.anio)
            .sorted { $0.key > $1.key }
            .map { ($0.key, $0.value.sorted(by: >)) }
    }

    private var desde: Date? {
        if case .rango(let desde, _) = periodo { return desde }
        return nil
    }

    private var hasta: Date? {
        if case .rango(_, let hasta) = periodo { return hasta }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            FilterBandLayout {
                ForEach(Self.sueltos, id: \.self) { opcion($0) }
            }

            rotulo(DevolucionesEFiltrosText.unMes)
            FilterBandLayout {
                ForEach(mesesALaVista, id: \.self) { opcion(.mes($0)) }
                if !aniosAntiguos.isEmpty { otroMes }
            }

            rotulo(DevolucionesEFiltrosText.fechas)
            VStack(spacing: DS.Spacing.sm) {
                FilaDeFechaDeGasto(titulo: DevolucionesEFiltrosText.desde, fecha: desde, id: "desde") {
                    poner(desde: $0, hasta: hasta)
                }
                FilaDeFechaDeGasto(titulo: DevolucionesEFiltrosText.hasta, fecha: hasta, id: "hasta") {
                    poner(desde: desde, hasta: $0)
                }
            }
        }
    }

    private func poner(desde: Date?, hasta: Date?) {
        periodo = desde == nil && hasta == nil ? .todo : .rango(desde: desde, hasta: hasta)
    }

    private func rotulo(_ texto: String) -> some View {
        Text(texto)
            .font(DS.Typography.subheadlineEmphasized)
            .accessibilityAddTraits(.isHeader)
    }

    private func opcion(_ valor: Periodo) -> some View {
        OpcionDeFiltroDeGasto(nombre: NombresDeFiltrosDeGasto.periodo(valor), elegida: periodo == valor) {
            periodo = valor
        }
    }

    /// Los meses antiguos, por año: un menú con todos seguidos se queda corto de alto.
    private var otroMes: some View {
        Menu {
            ForEach(aniosAntiguos, id: \.anio) { grupo in
                Menu(String(grupo.anio)) {
                    ForEach(grupo.meses, id: \.self) { mes in
                        Button(NombresDeFiltrosDeGasto.nombre(mes)) {
                            DS.Haptic.selection()
                            periodo = .mes(mes)
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: DS.Chip.spacing) {
                Text(DevolucionesEFiltrosText.otroMes)
                    .font(DS.Typography.label)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(DS.Typography.indicator)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.primary)
            .padding(.horizontal, DS.FormRow.paddingV)
            .frame(minHeight: FilterChipView.closeHitSize)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .contentControlFill(Capsule())
        .accessibilityIdentifier("elegir_gasto_otro_mes")
    }
}

/// «Desde» o «Hasta»: sin fecha, un botón que la pone en hoy; con fecha, el calendario del sistema y una X.
private struct FilaDeFechaDeGasto: View {
    let titulo: String
    let fecha: Date?
    let id: String
    let poner: (Date?) -> Void

    @State private var valor: Date = .now

    var body: some View {
        AdaptiveRowStack {
            Text(titulo)
                .font(DS.Typography.body)
        } trailing: {
            HStack(spacing: DS.Spacing.none) {
                if fecha == nil {
                    Button(DevolucionesEFiltrosText.elegirFecha) {
                        DS.Haptic.selection()
                        valor = .now
                        poner(valor)
                    }
                    .font(DS.Typography.label)
                    .foregroundStyle(.thAccentText)
                    .buttonStyle(.plain)
                    .frame(minHeight: FilterChipView.closeHitSize)
                    .accessibilityLabel(Text(verbatim: "\(titulo), \(DevolucionesEFiltrosText.elegirFecha)"))
                    .accessibilityIdentifier("elegir_gasto_fecha_\(id)")
                } else {
                    DatePicker(titulo, selection: $valor, in: ...Date.now, displayedComponents: .date)
                        .labelsHidden()
                        .accessibilityLabel(titulo)
                        .environment(\.locale, AppLocale.current)
                    Button {
                        DS.Haptic.selection()
                        poner(nil)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .frame(width: FilterChipView.closeHitSize, height: FilterChipView.closeHitSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: "\(DevolucionesEFiltrosText.quitarFecha), \(titulo)"))
                }
            }
        }
        .padding(.leading, DS.Spacing.lg)
        .padding(.trailing, fecha == nil ? DS.Spacing.lg : DS.Spacing.xs)
        .padding(.vertical, DS.Spacing.xs)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.card))
        .onAppear { if let fecha { valor = fecha } }
        .onChange(of: valor) { _, nuevo in
            if fecha != nil, fecha != nuevo { poner(nuevo) }
        }
    }
}

private struct SeccionDeMontoDeGasto: View {
    @Binding var monto: ElegirGastoLogic.Monto
    let divisa: String

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            FilterBandLayout {
                ForEach(ElegirGastoLogic.Monto.Tipo.allCases, id: \.self) { tipo in
                    OpcionDeFiltroDeGasto(nombre: NombresDeFiltrosDeGasto.tipo(tipo), elegida: monto.tipo == tipo) {
                        monto.tipo = tipo
                    }
                }
            }

            if monto.tipo != .cualquiera {
                let fila = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: DS.Spacing.sm)) : AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
                fila {
                    campo(
                        monto.tipo == .entre ? DevolucionesEFiltrosText.desde : NombresDeFiltrosDeGasto.tipo(monto.tipo),
                        texto: $monto.textoA, id: "elegir_gasto_monto_a")
                    if monto.tipo == .entre {
                        campo(DevolucionesEFiltrosText.hasta, texto: $monto.textoB, id: "elegir_gasto_monto_b")
                    }
                }
            }

            Text(nota)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("elegir_gasto_monto_nota")
        }
        .onChange(of: monto.textoA) { monto.leer() }
        .onChange(of: monto.textoB) { monto.leer() }
    }

    private func campo(_ nombre: String, texto: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(verbatim: "\(nombre) · \(divisa)")
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(
                nombre, text: texto,
                prompt: Text(verbatim: AmountFilterTextLogic.placeholder(decimals: appPreferences.decimalPlaces)))
                .amountKeyboard()
                .font(DS.Typography.amountLarge)
                .accessibilityLabel(Text(verbatim: "\(nombre), \(divisa)"))
                .accessibilityIdentifier(id)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.card))
    }

    private var nota: String {
        guard monto.tipo != .cualquiera else { return DevolucionesEFiltrosText.cualquierMonto }
        guard let tope = monto.tope else { return DevolucionesEFiltrosText.faltaMonto }
        func formato(_ valor: Double) -> String {
            appPreferences.currencySinTapar(valor, currencyCode: divisa, forceFullPrecision: true)
        }
        if monto.tipo == .cerca, let minimo = tope.minimo, let maximo = tope.maximo {
            return DevolucionesEFiltrosText.cercaNota(formato(minimo), formato(maximo))
        }
        return NombresDeFiltrosDeGasto.monto(monto, formato: formato) ?? ""
    }
}
