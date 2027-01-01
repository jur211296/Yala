//
//  ElegirGastoView.swift
//  Yala
//
//  «Elige el gasto»: el buscador a pantalla completa al que lleva «Devolución de un gasto registrado» (devoluciones,
//  propuesta E, pieza 4). Todo el historial por mes y día, búsqueda por nombre, nota y monto, y arriba hasta 3 gastos
//  recientes que podrían ser. Un toque devuelve el gasto a quien la abrió y se cierra: **aquí no se guarda nada**.
//
//  Se presenta con `fullScreenCover`. Tiene estado propio: no lee ni cambia los filtros de Registros ni del Panel.
//  Los filtros llegan en la pieza 5, en `barraDeFiltros` y `ElegirGastoLogic.Filtros`.
//

import SwiftData
import SwiftUI

struct ElegirGastoView: View {
    /// El ingreso para el que se busca. Sin monto todavía, no hay sugerencias.
    struct Ingreso: Equatable {
        var nombre: String?
        var importe: Double?
        var divisa: String
        var fecha: Date = .now
    }

    let ingreso: Ingreso
    let onElegir: (TransactionItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.tagCatalog) private var tagCatalog
    @Environment(AppPreferences.self) private var appPreferences

    private enum Carga { case leyendo, lista, fallo }

    private struct Consulta: Equatable {
        let criterio: ElegirGastoLogic.Criterio
        let leidos: Int
    }

    @State private var carga: Carga = .leyendo
    @State private var intento = 0
    @State private var registros: [PersistentIdentifier: TransactionItem] = [:]
    @State private var candidatos: [ElegirGastoLogic.Candidato] = []
    @State private var criterio = ElegirGastoLogic.Criterio()
    @State private var resultado: ElegirGastoLogic.Resultado?
    @State private var limite = ElegirGastoLogic.tramo
    @State private var yaEligio = false

    var body: some View {
        NavigationStack {
            ScrollView {
                contenido
                    .readableColumn()
                    .padding(.bottom, DS.Spacing.xl)
            }
            .safeAreaBar(edge: .top, spacing: DS.Spacing.none) { barraDeFiltros }
            // Borde firme: con el suave, el texto de las filas se leía detrás del campo al desplazarse.
            .scrollEdgeEffectStyle(.hard, for: .top)
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle(DevolucionesEBuscadorText.titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) { dismiss() }
                        .accessibilityIdentifier("elegir_gasto_cerrar")
                }
            }
            .searchable(
                text: $criterio.texto, placement: .navigationBarDrawer(displayMode: .always),
                prompt: DevolucionesEBuscadorText.campo)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .yalaScreenBackground()
        }
        .task(id: intento) { await leer() }
        .task(id: Consulta(criterio: criterio, leidos: candidatos.count)) { await buscar() }
    }

    /// El sitio de las fichas de filtros (pieza 5): bajo el campo y fijas al desplazarse. Vacía va como pila, que mide
    /// cero: un `EmptyView` en `safeAreaBar` ocupaba la pantalla entera y empujaba la lista fuera.
    private var barraDeFiltros: some View {
        HStack(spacing: DS.Spacing.sm) {}
    }

    // MARK: - Leer y buscar

    private func leer() async {
        carga = .leyendo
        do {
            let gastos = try ElegirGastoLogic.leer(modelContext)
            let preferida = appPreferences.defaultCurrencyCode.rawValue
            var copias: [ElegirGastoLogic.Candidato] = []
            copias.reserveCapacity(gastos.count)
            for (indice, tx) in gastos.enumerated() {
                // Con años de historial, las copias se hacen por tandas para no trabar la entrada de la pantalla.
                if indice > 0, indice.isMultiple(of: 300) {
                    await Task.yield()
                    if Task.isCancelled { return }
                }
                guard !tx.isDeleted, tx.modelContext != nil else { continue }
                let etiquetas = (tx.resolvedTagIDs(scheduleBackfill: false) ?? []).compactMap { tagCatalog[$0]?.name }
                copias.append(ElegirGastoLogic.candidato(
                    tx, preferida: preferida, etiquetas: etiquetas, converter: CurrencyConverter.shared))
                registros[tx.persistentModelID] = tx
            }
            candidatos = copias
            carga = .lista
        } catch {
            #if DEBUG
            print("ElegirGastoView: Error: \(error)")
            #endif
            carga = .fallo
        }
    }

    private func buscar() async {
        let pedido = criterio
        let gastos = candidatos
        let referencia = referencia
        if !pedido.textoLimpio.isEmpty {
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
        }
        let nuevo = await Task.detached(priority: .userInitiated) {
            ElegirGastoLogic.resultado(gastos, criterio: pedido, referencia: referencia)
        }.value
        guard !Task.isCancelled else { return }
        if resultado?.criterio != pedido { limite = ElegirGastoLogic.tramo }
        resultado = nuevo
    }

    private var referencia: ElegirGastoLogic.Referencia? {
        guard let importe = importeDelIngreso, let decimal = AmountInputHelper.representable(importe) else { return nil }
        let convertido = CurrencyConverter.shared.convertChecked(
            decimal, from: ingreso.divisa, to: appPreferences.defaultCurrencyCode.rawValue, on: ingreso.fecha,
            context: modelContext)
        return .init(
            importe: importe, divisa: ingreso.divisa,
            importeEnPreferida: (convertido.amount as NSDecimalNumber).doubleValue)
    }

    private var importeDelIngreso: Double? {
        guard let importe = ingreso.importe.map(abs), importe.isFinite, importe > 0 else { return nil }
        return importe
    }

    private func elegir(_ registro: TransactionItem) {
        guard !yaEligio, !registro.isDeleted, registro.modelContext != nil else { return }
        yaEligio = true
        onElegir(registro)
        dismiss()
    }

    // MARK: - Contenido

    @ViewBuilder
    private var contenido: some View {
        switch carga {
        case .fallo:
            RecordsLoadErrorState { intento += 1 }
                .padding(.top, DS.Spacing.xxxl)
        case .leyendo:
            RecordsLoadingIndicator()
        case .lista:
            if candidatos.isEmpty {
                YalaEmptyState(
                    icon: "tray", title: DevolucionesEBuscadorText.sinGastosTitulo,
                    message: DevolucionesEBuscadorText.sinGastosTexto)
                    .padding(.top, DS.Spacing.xxxl)
            } else if let resultado {
                if resultado.gastos.isEmpty && !resultado.criterio.estaVacio {
                    sinResultados(resultado.criterio)
                } else {
                    lista(resultado)
                }
            } else {
                RecordsLoadingIndicator()
            }
        }
    }

    private func sinResultados(_ criterio: ElegirGastoLogic.Criterio) -> some View {
        YalaEmptyState(
            icon: "magnifyingglass",
            title: DevolucionesEBuscadorText.nadaTitulo,
            message: criterio.textoLimpio.isEmpty ? nil : DevolucionesEBuscadorText.nadaTexto(criterio.textoLimpio),
            actionTitle: criterio.textoLimpio.isEmpty ? nil : DevolucionesEBuscadorText.borrarTexto,
            action: { self.criterio.texto = "" },
            actionAccessibilityIdentifier: "elegir_gasto_borrar_texto")
            .padding(.top, DS.Spacing.xxxl)
    }

    private func lista(_ resultado: ElegirGastoLogic.Resultado) -> some View {
        let meses = ElegirGastoLogic.meses(resultado.gastos, limite: limite)
        return LazyVStack(alignment: .leading, spacing: DS.Spacing.none) {
            if resultado.criterio.estaVacio, let contexto {
                Text(contexto)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, DS.Spacing.sm)
                    .accessibilityIdentifier("elegir_gasto_contexto")
            }

            if !resultado.sugerencias.isEmpty {
                sugeridos(resultado.sugerencias)
            }

            Text(resultado.criterio.estaVacio
                 ? DevolucionesEBuscadorText.todos : L10n.Search.resultsCount(resultado.gastos.count))
                .font(DS.Typography.headline)
                .padding(.top, DS.Spacing.lg)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("elegir_gasto_encabezado")

            ForEach(meses) { mes in
                Section {
                    ForEach(mes.dias) { dia in
                        RecordDateSectionView(date: dia.fecha, includesYear: SearchResultsLogic.headerIncludesYear(dia.fecha))
                        ForEach(dia.gastos) { gasto in
                            fila(gasto)
                        }
                    }
                } header: {
                    cabecera(mes)
                }
            }

            if resultado.gastos.count > limite {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DS.Spacing.lg)
                    .id(limite)
                    .onAppear { limite += ElegirGastoLogic.tramo }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private func sugeridos(_ gastos: [ElegirGastoLogic.Candidato]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.none) {
            Text(DevolucionesEBuscadorText.sugeridosTitulo)
                .font(DS.Typography.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("elegir_gasto_sugeridos")
            if let montoDelIngreso {
                Text(DevolucionesEBuscadorText.sugeridosTexto(montoDelIngreso))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DS.Spacing.xxs)
                    .padding(.bottom, DS.Spacing.sm)
            }
            ForEach(gastos) { gasto in
                fila(gasto, conFecha: true)
            }
        }
        .padding(.top, DS.Spacing.lg)
    }

    private func cabecera(_ mes: ElegirGastoLogic.Mes) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(Self.nombre(mes.inicio))
                .font(DS.Typography.subheadlineEmphasized)
            Spacer()
            Text(mes.total, format: .number.locale(AppLocale.current))
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.top, DS.Spacing.lg)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(Self.nombre(mes.inicio)), \(L10n.Search.resultsCount(mes.total))"))
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func fila(_ gasto: ElegirGastoLogic.Candidato, conFecha: Bool = false) -> some View {
        if let registro = registros[gasto.id] {
            RecordRowView(
                record: registro,
                currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                isSelectionMode: false,
                isSelected: false,
                onTap: { elegir(registro) },
                onToggleSelection: {},
                dateCaption: conFecha ? Self.fechaCorta(gasto.fecha) : nil
            )
            .padding(.vertical, DS.Spacing.xs)
            .accessibilityHint(DevolucionesEBuscadorText.pistaFila)
        }
    }

    // MARK: - Textos

    private var montoDelIngreso: String? {
        importeDelIngreso.map {
            appPreferences.currency($0, currencyCode: ingreso.divisa, forceFullPrecision: true)
        }
    }

    /// «Para Ana Torres, S/ 30.00»: para qué ingreso se está buscando.
    private var contexto: String? {
        guard let montoDelIngreso else { return nil }
        let nombre = ingreso.nombre?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return nombre.isEmpty
            ? DevolucionesEBuscadorText.para(montoDelIngreso)
            : DevolucionesEBuscadorText.para(nombre, montoDelIngreso)
    }

    private static func nombre(_ mes: Date) -> String {
        let estilo = Date.FormatStyle(locale: AppLocale.current).month(.wide).year()
        let texto = mes.formatted(estilo)
        return texto.prefix(1).uppercased(with: AppLocale.current) + texto.dropFirst()
    }

    private static func fechaCorta(_ fecha: Date) -> String {
        fecha.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(AppLocale.current))
    }
}
