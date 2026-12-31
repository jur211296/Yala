//
//  AsistentePresupuestoView.swift
//  Yala
//
//  «Nuevo presupuesto» por pasos (encargo del 17-nov): una pregunta por pantalla con el valor sugerido ya elegido,
//  «Usar formulario» arriba y, al final, el resumen con «Crear presupuesto». Primer asistente sobre
//  `AsistenteCreacionView`. Las preguntas y sus opciones son las de Primeros pasos (`L10n.PrimerosPasos23.Budget`), y lo
//  gastado se calcula con la misma regla (`TutorialPlanningMath`). Lo que no pregunta (cuentas, etiquetas, necesidad,
//  gastos de grupo, widget, subcategorías sueltas) queda como en el formulario recién abierto.
//

import SwiftData
import SwiftUI

struct AsistentePresupuestoView: View {
    typealias Logica = AsistentePresupuestoLogica
    private typealias T = L10n.PrimerosPasos23.Budget
    private typealias P = L10n.PrimerosPasos23.Plan

    @Bindable var estado: AsistentePresupuestoEstado
    /// Se creó el presupuesto, o se descartó: quien presenta cierra la hoja.
    let alCerrar: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState

    // Datos de la persona (se vuelven a leer si el contenido se rehace: no son respuestas).
    @State private var categorias: [Category] = []
    @State private var movimientos: [TransactionItem] = []
    @State private var movimientosDesde: Date?
    @State private var didLoad = false
    @State private var creando = false
    /// «Sí, recuérdame» con las notificaciones negadas: la alerta que lleva a Configuración y lo que sigue al cerrarla.
    @State private var remindMeDenied: TutorialRemindMeDenied?
    @State private var fallo = false
    @State private var muestraMonedas = false
    @FocusState private var topeEnfocado: Bool
    /// El cursor del tope: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var topeSeleccion: TextSelection?
    @FocusState private var nombreEnfocado: Bool

    private var paso: Logica.Paso { estado.navegador.actual }
    private var tituloCrear: String {
        dynamicTypeSize.isAccessibilitySize ? L10n.AsistentePresupuesto.crearCorto : L10n.AsistentePresupuesto.crear
    }
    /// La elegida en «¿Cuánto quieres gastar?»; sin elegirla, la principal (el asistente no pregunta por cuentas).
    private var moneda: String { estado.monedaElegida ?? appPreferences.defaultCurrencyCode.rawValue }

    var body: some View {
        AsistenteCreacionView(
            titulo: L10n.AsistentePresupuesto.titulo,
            pregunta: pregunta,
            detalle: detalle,
            indice: estado.navegador.indice(en: estado.pasos),
            total: estado.pasos.count,
            identidad: paso.rawValue,
            tituloPrincipal: paso == .resumen ? tituloCrear : L10n.Action.next,
            puedeSeguir: estado.puedeSeguir && !creando,
            puedeRetroceder: estado.navegador.puedeRetroceder,
            tieneRespuestas: estado.navegador.tieneRespuestas,
            tituloDescartar: L10n.AsistentePresupuesto.descartarTitulo,
            ocupado: creando,
            celebracion: estado.navegador.creado ? L10n.IAGuiados.doneBudget : nil,
            alSeguir: seguir,
            alRetroceder: retroceder,
            alUsarFormulario: usarFormulario,
            alCerrar: alCerrar
        ) {
            tarjeta
        } contenido: {
            respuesta
        }
        .onAppear(perform: cargar)
        .onChange(of: paso) { _, nuevo in alEntrar(en: nuevo) }
        .tutorialRemindMeDeniedAlert($remindMeDenied)
        .hojaDeMonedaDelPresupuesto($muestraMonedas, moneda: moneda) { estado.elegirMoneda($0, actual: moneda) }
        .alert(L10n.Common.error, isPresented: $fallo) {
            Button(L10n.Common.understood, role: .cancel) {}
        } message: {
            Text(L10n.Common.saveError)
        }
    }

    // MARK: - Pregunta

    private var pregunta: String {
        switch paso {
        case .alcance: return T.scopeQuestion
        case .categorias: return T.categoriesQuestion
        case .periodo: return T.periodQuestion
        case .fechas: return T.datesQuestion
        case .tope:
            switch estado.periodo {
            case .weekly: return T.limitQuestionWeekly
            case .yearly: return T.limitQuestionYearly
            case .unique: return T.limitQuestionOnce
            case .monthly: return T.limitQuestionMonthly
            }
        case .nombre: return T.nameEditQuestion
        case .aviso: return T.alertQuestion
        case .resumen: return L10n.AsistentePresupuesto.resumenPregunta
        }
    }

    private var detalle: String? {
        switch paso {
        case .alcance: return T.scopeSubtitle
        case .categorias: return categorias.isEmpty ? L10n.AsistentePresupuesto.sinCategorias : T.categoriesSubtitle
        case .periodo: return T.periodSubtitle
        case .fechas: return T.datesSubtitle
        case .tope:
            let anterior = gastadoAnterior
            return anterior > 0
                ? L10n.AsistentePresupuesto.gastadoAnterior(estado.periodo, dinero(anterior))
                : T.limitRoundNumber
        case .nombre: return T.nameSubtitle
        case .aviso: return T.alertSubtitle
        case .resumen: return L10n.AsistentePresupuesto.resumenDetalle
        }
    }

    // MARK: - Respuesta

    @ViewBuilder
    private var respuesta: some View {
        switch paso {
        case .alcance: alcance
        case .categorias: categoriasRejilla
        case .periodo: periodo
        case .fechas: fechas
        case .tope: tope
        case .nombre: nombre
        case .aviso: aviso
        case .resumen: resumen
        }
    }

    private var alcance: some View {
        VStack(spacing: DS.Spacing.sm) {
            AsistenteOpcion(titulo: T.scopeAll, detalle: T.scopeAllHint, icono: "chart.pie.fill",
                            elegida: estado.alcance == .all, id: "asistente_presupuesto_alcance_todos") {
                estado.alcance = .all
            }
            AsistenteOpcion(titulo: T.scopeCategories, detalle: T.scopeCategoriesHint, icono: "square.grid.2x2.fill",
                            elegida: estado.alcance == .categories, id: "asistente_presupuesto_alcance_categorias") {
                estado.alcance = .categories
            }
        }
    }

    /// Arriba, las categorías; debajo, las subcategorías de las elegidas, todas marcadas, para quitar las que no se quieran
    /// contar (el patrón del filtro de categoría de Registros, `RecordsQuickCategorySheet`).
    private var categoriasRejilla: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.sm),
                                     count: TutorialGridColumns.count(3, dynamicTypeSize: dynamicTypeSize)),
                      spacing: DS.Spacing.sm) {
                ForEach(categorias, id: \.persistentModelID) { categoria in
                    let gastado = gastadoEsteMes(subcategorias: subcategorias(de: categoria))
                    TutorialSelectableTile(
                        icon: categoria.iconName ?? "tag.fill",
                        color: Color(hex: categoria.colorHex),
                        title: categoria.name,
                        caption: gastado > 0 ? T.categoriesSpent(dinero(gastado)) : nil,
                        isOn: estado.categorias.contains(categoria.persistentModelID),
                        id: "asistente_presupuesto_categoria"
                    ) { alternar(categoria) }
                }
            }
            let elegidas = categorias.filter { estado.categorias.contains($0.persistentModelID) }
            if !elegidas.isEmpty {
                Text(L10n.RecordsQuickFilters23.subcategoriesHint)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
                ForEach(elegidas) { categoria in
                    grupoSubcategorias(categoria)
                        .transition(.opacity)
                }
            }
        }
        .dsAnimation(DS.Animation.appear, value: estado.categorias, reduceMotion: reduceMotion)
    }

    private func grupoSubcategorias(_ categoria: Category) -> some View {
        let color = Color(hex: categoria.colorHex)
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label {
                Text(categoria.name).font(DS.Typography.subheadline.weight(.semibold))
            } icon: {
                Circle().fill(color).frame(width: 10, height: 10)
            }
            .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.xs),
                                     count: TutorialGridColumns.count(4, dynamicTypeSize: dynamicTypeSize)),
                      spacing: DS.Spacing.sm) {
                ForEach(subcategoriasVisibles(de: categoria), id: \.persistentModelID) { sub in
                    AsistenteSubcategoriaCirculo(
                        subcategoria: sub,
                        color: color,
                        marcada: estado.subcategorias.contains(sub.shortcutID)
                    ) { alternar(sub.shortcutID, de: categoria) }
                }
            }
        }
    }

    private var periodo: some View {
        let opciones: [(BudgetPeriodType, String, String)] = [
            (.monthly, BudgetPeriodType.monthly.localizedName, T.periodMonthlyHint),
            (.weekly, BudgetPeriodType.weekly.localizedName, T.periodWeeklyHint),
            (.yearly, BudgetPeriodType.yearly.localizedName, T.periodYearlyHint),
            (.unique, T.periodOnce, T.periodOnceHint),
        ]
        return VStack(spacing: DS.Spacing.sm) {
            ForEach(opciones, id: \.0) { tipo, titulo, pista in
                AsistenteOpcion(titulo: titulo, detalle: pista, elegida: estado.periodo == tipo,
                                id: "asistente_presupuesto_periodo_\(tipo.rawValue)") {
                    estado.periodo = tipo
                }
            }
        }
    }

    private var fechas: some View {
        AsistenteTarjeta {
            DatePicker(T.datesFrom, selection: $estado.inicio, displayedComponents: .date)
                .padding(DS.Spacing.md)
            Divider()
            DatePicker(T.datesTo, selection: $estado.fin, in: estado.inicio..., displayedComponents: .date)
                .padding(DS.Spacing.md)
        }
    }

    private var tope: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            AsistenteTarjeta(esCampo: true) {
                HStack(spacing: DS.Spacing.sm) {
                    MonedaDelPresupuestoCapsula(moneda: moneda, identifierPrefix: "asistente_presupuesto") {
                        topeEnfocado = false
                        muestraMonedas = true
                    }
                    TextField("", text: $estado.topeTexto, selection: $topeSeleccion.onlyWhenRequested,
                              prompt: Text(verbatim: "0").yalaFieldPrompt())
                        .font(DS.Typography.largeTitle.weight(.bold))
                        .yalaFieldText()
                        .amountKeyboard()
                        .focused($topeEnfocado)
                        .onChange(of: estado.topeTexto) { _, nuevo in filtrarTope(nuevo) }
                        .onChange(of: topeEnfocado) { _, enfocado in if !enfocado { topeSeleccion = nil } }
                        .accessibilityLabel(pregunta)
                        .accessibilityIdentifier("asistente_presupuesto_tope")
                }
                .padding(DS.Spacing.lg)
            }
            let sugerencias = Logica.sugerencias(gastadoAnterior: gastadoAnterior)
            if !sugerencias.isEmpty {
                FlowLayout(spacing: DS.Spacing.sm) {
                    ForEach(Array(sugerencias.enumerated()), id: \.offset) { indice, sugerencia in
                        sugerenciaChip(sugerencia.0, valor: sugerencia.1, indice: indice)
                    }
                }
            }
        }
    }

    private func sugerenciaChip(_ tipo: Logica.Sugerencia, valor: Double, indice: Int) -> some View {
        let elegida = estado.tope == valor
        return Button {
            DS.Haptic.selection()
            estado.topeTexto = AmountInputHelper.formatWithGrouping(valor)
            topeEnfocado = false
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(dinero(valor))
                    .font(DS.Typography.subheadline.weight(.semibold))
                Text(L10n.AsistentePresupuesto.sugerencia(tipo))
                    .font(DS.Typography.caption)
                    .foregroundStyle(elegida ? theme.onAccent.opacity(0.85) : Color.secondary)
            }
            .foregroundStyle(elegida ? theme.onAccent : .primary)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .background(Capsule().fill(elegida ? theme.accent : theme.card))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(elegida ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("asistente_presupuesto_sugerencia_\(indice)")
    }

    private var nombre: some View {
        AsistenteTarjeta(esCampo: true) {
            TextField("", text: $estado.nombre, prompt: Text(T.namePlaceholder).yalaFieldPrompt())
                .font(DS.Typography.title3)
                .yalaFieldText()
                .focused($nombreEnfocado)
                .submitLabel(.next)
                .onSubmit { if estado.puedeSeguir { seguir() } }
                .onChange(of: estado.nombre) { _, _ in
                    if nombreEnfocado { estado.nombreEditado = true }
                }
                .padding(DS.Spacing.lg)
                .accessibilityLabel(T.nameEditQuestion)
                .accessibilityIdentifier("asistente_presupuesto_nombre")
        }
    }

    private var aviso: some View {
        VStack(spacing: DS.Spacing.sm) {
            AsistenteOpcion(titulo: T.alertAt75, detalle: T.alertAt75Hint, icono: "bell.badge.fill",
                            elegida: estado.aviso == .at75And100, id: "asistente_presupuesto_aviso_75") {
                estado.aviso = .at75And100
            }
            AsistenteOpcion(titulo: T.alertAt100, icono: "bell.fill", elegida: estado.aviso == .at100,
                            id: "asistente_presupuesto_aviso_100") {
                estado.aviso = .at100
            }
            AsistenteOpcion(titulo: P.noThanks, icono: "bell.slash.fill", elegida: estado.aviso == .none,
                            id: "asistente_presupuesto_aviso_ninguno") {
                estado.aviso = .none
            }
        }
    }

    // MARK: - Resumen

    /// El presupuesto que se arma, a la vista en todas las preguntas. El aviso se enseña desde que se pregunta.
    private var tarjeta: some View {
        let nombre = Logica.nombreLimpio(estado.nombre)
        let conAviso = paso == .aviso || estado.navegador.respondidos.contains(.aviso)
        return FirstBudgetCardPreview(
            name: nombre,
            isNamePlaceholder: nombre.isEmpty,
            look: aspecto,
            caption: leyendaTarjeta,
            limit: estado.tope,
            spent: gastadoActual.spent,
            remainingIsApproximate: gastadoActual.marks(limit: estado.tope).remaining,
            currencyCode: moneda,
            alert: conAviso ? estado.aviso : nil
        )
    }

    private var resumen: some View {
        AsistenteTarjeta {
            fila(.alcance, L10n.AsistentePresupuesto.resumenCuenta, valorAlcance)
            Divider().padding(.leading, DS.Spacing.lg)
            fila(.periodo, L10n.AsistentePresupuesto.resumenPeriodo, nombrePeriodo)
            if estado.periodo == .unique {
                Divider().padding(.leading, DS.Spacing.lg)
                fila(.fechas, L10n.AsistentePresupuesto.resumenFechas, valorFechas)
            }
            Divider().padding(.leading, DS.Spacing.lg)
            fila(.tope, L10n.AsistentePresupuesto.resumenTope, estado.tope.map { dinero($0) } ?? "—")
            Divider().padding(.leading, DS.Spacing.lg)
            fila(.nombre, L10n.AsistentePresupuesto.resumenNombre, Logica.nombreLimpio(estado.nombre))
            Divider().padding(.leading, DS.Spacing.lg)
            fila(.aviso, L10n.AsistentePresupuesto.resumenAviso, valorAviso)
        }
    }

    private func fila(_ destino: Logica.Paso, _ etiqueta: String, _ valor: String) -> some View {
        AsistenteResumenFila(etiqueta: etiqueta, valor: valor, id: "asistente_presupuesto_resumen_\(destino.rawValue)") {
            estado.navegador.cambiar(destino, desde: .resumen)
        }
    }

    private var valorAlcance: String {
        guard estado.alcance == .categories else { return T.scopeAll }
        // Una categoría entera se nombra por ella; a medias, por las subcategorías que quedaron (como Registros).
        let entradas = categoriasElegidas.map { categoria in
            CategoryFilterSummaryLogic.CategoryEntry(
                name: categoria.name,
                subcategories: subcategoriasVisibles(de: categoria).map { (id: $0.shortcutID, name: $0.name) })
        }
        return CategoryFilterSummaryLogic.names(selected: estado.subcategorias, categories: entradas)
            .formatted(.list(type: .and))
    }

    private var nombrePeriodo: String {
        estado.periodo == .unique ? T.periodOnce : estado.periodo.localizedName
    }

    private var valorFechas: String {
        let inicio = estado.inicio.formatted(date: .abbreviated, time: .omitted)
        let fin = estado.fin.formatted(date: .abbreviated, time: .omitted)
        return "\(inicio) – \(fin)"
    }

    private var valorAviso: String {
        switch estado.aviso {
        case .at75And100: return T.cardAlert75
        case .at100: return T.cardAlert100
        case .none: return L10n.AsistentePresupuesto.sinAvisos
        }
    }

    /// Icono y color de la tarjeta: el de la categoría si es una sola; si no, la tarta del acento (como Primeros pasos).
    private var aspecto: (icon: String, color: Color) {
        if estado.alcance == .categories, categoriasElegidas.count == 1, let unica = categoriasElegidas.first {
            return (unica.iconName ?? "tag.fill", Color(hex: unica.colorHex))
        }
        return ("chart.pie.fill", theme.accent)
    }

    private var leyendaTarjeta: String {
        guard let limite = estado.tope else {
            return estado.alcance == .categories ? nombrePeriodo : T.cardCountsAll + " · " + nombrePeriodo
        }
        return P.spentOfLimit(
            dinero(gastadoActual.spent, aproximado: gastadoActual.marks(limit: limite).spent), dinero(limite)) + " · " + nombrePeriodo
    }

    // MARK: - Lo gastado

    private var categoriasElegidas: [Category] {
        estado.categorias.compactMap { id in categorias.first { $0.persistentModelID == id } }
    }

    /// Las categorías que se ofrecen, con sus subcategorías visibles, para las reglas de la selección.
    private var ofrecidas: [Logica.CategoriaOfrecida<PersistentIdentifier, UUID>] {
        categorias.map { Logica.CategoriaOfrecida(id: $0.persistentModelID, subcategorias: subcategorias(de: $0)) }
    }

    /// Las subcategorías MARCADAS de las categorías elegidas: con ellas se calcula lo gastado y se crea el presupuesto.
    private var subcategoriasElegidas: [UUID] {
        guard estado.alcance == .categories else { return [] }
        return Logica.subcategoriasDelPresupuesto(estado.seleccion, ofrecidas: ofrecidas)
    }

    private func subcategoriasVisibles(de categoria: Category) -> [Subcategory] {
        (categoria.subcategories ?? [])
            .filter { $0.isVisible && !$0.isAnySystem }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private func subcategorias(de categoria: Category) -> [UUID] {
        subcategoriasVisibles(de: categoria).map(\.shortcutID)
    }

    private func gastado(subcategorias: [UUID], periodo: BudgetPeriodType, ahora: Date = .now)
        -> TutorialPlanningMath.BudgetSpent {
        TutorialPlanningMath.budgetSpentChecked(
            subcategoryIDs: subcategorias, period: periodo, currencyCode: moneda, transactions: movimientos,
            startDate: estado.inicio, endDate: estado.fin, now: ahora)
    }

    private func gastadoEsteMes(subcategorias: [UUID]) -> Double {
        gastado(subcategorias: subcategorias, periodo: .monthly).spent
    }

    /// Lo gastado en el período en curso con lo elegido (la barra de la tarjeta del resumen).
    private var gastadoActual: TutorialPlanningMath.BudgetSpent {
        gastado(subcategorias: subcategoriasElegidas, periodo: estado.periodo)
    }

    /// Lo gastado el período anterior con lo elegido: de ahí salen los topes sugeridos.
    private var gastadoAnterior: Double {
        guard let fecha = Logica.fechaDelPeriodoAnterior(estado.periodo) else { return 0 }
        return gastado(subcategorias: subcategoriasElegidas, periodo: estado.periodo, ahora: fecha).spent
    }

    private func dinero(_ valor: Double, aproximado: Bool = false) -> String {
        appPreferences.currency(valor, currencyCode: moneda, isEstimate: aproximado)
    }

    // MARK: - Avance

    private func cargar() {
        guard !didLoad else { return }
        didLoad = true
        do {
            let todas = try modelContext.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)]))
            categorias = todas.filter {
                !$0.isIncome && !$0.isSystem && $0.isVisible && !subcategoriasVisibles(de: $0).isEmpty
            }
        } catch {
            #if DEBUG
            print("AsistentePresupuestoView: Error: loading categories: \(error)")
            #endif
        }
        cargarMovimientos()
    }

    /// Los movimientos desde el principio del período anterior (para el tope sugerido) o desde el inicio de «Una sola
    /// vez», lo que sea antes. Solo se vuelve a leer si hace falta ir más atrás.
    private func cargarMovimientos() {
        let calendar = Calendar.current
        let anterior = Logica.fechaDelPeriodoAnterior(estado.periodo) ?? .now
        var desde = calendar.date(byAdding: .day, value: -7, to: min(anterior, calendar.startOfDay(for: .now))) ?? anterior
        if let inicioMes = calendar.date(from: calendar.dateComponents([.year, .month], from: anterior)) {
            desde = min(desde, inicioMes)
        }
        if estado.periodo == .yearly,
           let inicioAno = calendar.date(from: calendar.dateComponents([.year], from: anterior)) {
            desde = min(desde, inicioAno)
        }
        if estado.periodo == .unique { desde = min(desde, calendar.startOfDay(for: estado.inicio)) }
        if let ya = movimientosDesde, ya <= desde { return }
        let descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.date >= desde })
        do {
            movimientos = try modelContext.fetch(descriptor)
            movimientosDesde = desde
        } catch {
            #if DEBUG
            print("AsistentePresupuestoView: Error: loading records: \(error)")
            #endif
        }
    }

    private func ofrecida(_ categoria: Category) -> Logica.CategoriaOfrecida<PersistentIdentifier, UUID> {
        Logica.CategoriaOfrecida(id: categoria.persistentModelID, subcategorias: subcategorias(de: categoria))
    }

    private func alternar(_ categoria: Category) {
        estado.seleccion = Logica.alternarCategoria(ofrecida(categoria), en: estado.seleccion)
    }

    private func alternar(_ subcategoria: UUID, de categoria: Category) {
        estado.seleccion = Logica.alternarSubcategoria(subcategoria, de: ofrecida(categoria), en: estado.seleccion)
    }

    private var nombreSugerido: String {
        Logica.nombreSugerido(
            alcance: estado.alcance,
            periodo: estado.periodo,
            categorias: categoriasElegidas.map(\.name),
            todos: L10n.AsistentePresupuesto.nombreTodos(estado.periodo),
            unidas: { T.nameJoined($0, $1) },
            porDefecto: T.nameFallback
        )
    }

    private func alEntrar(en paso: Logica.Paso) {
        topeEnfocado = false
        nombreEnfocado = false
        switch paso {
        case .tope:
            cargarMovimientos()
        case .nombre:
            if !estado.nombreEditado || Logica.nombreLimpio(estado.nombre).isEmpty {
                estado.nombre = nombreSugerido
                estado.nombreEditado = false
            }
        default:
            break
        }
    }

    private func filtrarTope(_ texto: String) {
        // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
        guard let reformateado = AmountInputHelper.reformatKeepingCaret(texto, selection: topeSeleccion) else { return }
        estado.topeTexto = reformateado.text
    }

    private func seguir() {
        guard estado.puedeSeguir else { return }
        switch paso {
        case .resumen:
            crear()
        case .aviso where estado.aviso.isEnabled:
            pedirPermisoYSeguir()
        default:
            estado.navegador.avanzar(en: estado.pasos)
        }
    }

    private func retroceder() {
        estado.navegador.retroceder(en: estado.pasos)
    }

    private func usarFormulario() {
        estado.usarFormulario(subcategorias: subcategoriasElegidas)
    }

    /// Elegir un aviso pide el permiso de iOS si nunca se pidió, como Primeros pasos (Y23-17); si queda permitido, al
    /// crear se enciende el interruptor general de las alertas de presupuesto.
    private func pedirPermisoYSeguir() {
        guard !creando else { return }
        creando = true
        Task { @MainActor in
            let outcome = await TutorialPermissionMoments.remindMeChosen()
            creando = false
            guard estado.navegador.actual == .aviso else { return }
            estado.avisosPermitidos = outcome.allowed
            // Con las notificaciones negadas, la alerta que lleva a Configuración; al cerrarla, sigue.
            if outcome.needsSettingsAlert {
                remindMeDenied = TutorialRemindMeDenied { estado.navegador.avanzar(en: estado.pasos) }
            } else {
                estado.navegador.avanzar(en: estado.pasos)
            }
        }
    }

    /// Crea con el ViewModel del formulario (las mismas reglas de guardado) y apunta lo mismo que el formulario: el
    /// primer presupuesto de Primeros pasos y el widget.
    private func crear() {
        guard !creando, let limite = estado.tope else { return }
        creando = true
        defer { creando = false }
        let viewModel = BudgetEditorViewModel()
        viewModel.setContext(modelContext, deletionService: EntityDeletionService.shared)
        let quiero = Set(subcategoriasElegidas)
        let subcategoriaIDs = Set(viewModel.allSubcategories.filter { quiero.contains($0.shortcutID) }.map(\.persistentModelID))
        let calendar = Calendar.current
        let nombre = Logica.nombreLimpio(estado.nombre)
        guard let guardado = viewModel.saveBudget(
            existing: nil,
            name: nombre,
            limitAmount: limite,
            currencyCode: moneda,
            periodType: estado.periodo,
            startDate: calendar.startOfDay(for: estado.inicio),
            endDate: calendar.startOfDay(for: estado.fin),
            isActive: true,
            selectedAccounts: [],
            selectedSubcategories: subcategoriaIDs,
            selectedTags: [],
            selectedNeeds: [],
            alertEnabled: estado.aviso.isEnabled,
            alertThresholds: estado.aviso.thresholds,
            includeSharedExpenses: true
        ) else {
            fallo = true
            return
        }
        DS.Haptic.success()
        if estado.aviso.isEnabled, estado.avisosPermitidos { appPreferences.budgetAlertsEnabled = true }
        sessionState.needsBudgetsWidgetRefresh = true
        BudgetEditorView.noteCreated(name: nombre, savedID: guardado, in: modelContext)
        estado.navegador.terminar()
    }
}

/// Una subcategoría en «¿Cuáles?»: el círculo del filtro de categoría de Registros y del primer presupuesto, con el mismo
/// dibujo (los dos son privados allí). Marcada: relleno del color de la categoría y ✓.
private struct AsistenteSubcategoriaCirculo: View {
    let subcategoria: Subcategory
    let color: Color
    let marcada: Bool
    let accion: () -> Void

    var body: some View {
        Button {
            DS.Haptic.selection()
            accion()
        } label: {
            VStack(spacing: DS.Spacing.xxs) {
                Image(systemName: subcategoria.iconName ?? "circle.fill")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(marcada ? Color.white : color)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(marcada ? color : color.opacity(0.15)))
                    .overlay(alignment: .topTrailing) {
                        if marcada {
                            Image(systemName: "checkmark.circle.fill")
                                .font(DS.Typography.caption)
                                .foregroundStyle(.white, color)
                                .offset(x: 4, y: -4)
                        }
                    }
                    .accessibilityHidden(true)
                Text(subcategoria.name)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(marcada ? .primary : .secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(marcada ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("asistente_presupuesto_subcategoria")
    }
}
