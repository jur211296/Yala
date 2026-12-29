//
//  ConciliadorEditarFilaSheet.swift
//  Yala
//
//  «Editar» una fila de lo que falta, con el diseño de Nuevo registro y del editor de la Bandeja: el nombre, el monto grande,
//  la categoría y la fecha abajo. El monto y la fecha son los del banco y no se tocan. Edita el borrador sin insertar del
//  modelo; no pasa por el editor de la Bandeja, que aprueba y guarda. En una compra en cuotas que se registra completa
//  (YAL-715) se corrigen además el total y la fecha: muchos bancos no los dicen.
//

import SwiftData
import SwiftUI

/// Lo que la hoja decide sin pintar nada.
enum ConciliadorEditarFilaLogica {
    /// El nombre que se guarda; vacío, el borrador se queda con el que tenía.
    static func nombre(_ texto: String) -> String? {
        let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        return limpio.isEmpty ? nil : limpio
    }

    /// El total de la compra. El texto lleva dos decimales: sin tocarlo, sigue siendo el mismo; vacío o en cero, también.
    static func total(_ texto: String, antes: Double) -> Double {
        let monto = AmountInputHelper.parseDecimal(texto)
        return monto <= 0 || ConciliadorMotor.mismoMonto(monto, antes) ? antes : monto
    }

    /// La letra del monto baja con su largo, como en el editor de la Bandeja.
    static func proporcion(largo: Int) -> CGFloat {
        switch largo {
        case 0...7: 1
        case 8...9: 54.0 / 64.0
        case 10...11: 46.0 / 64.0
        case 12...13: 38.0 / 64.0
        default: 32.0 / 64.0
        }
    }
}

struct ConciliadorEditarFilaSheet: View {
    let modelo: ConciliadorModelo
    let filaID: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences

    @ScaledMetric(relativeTo: .largeTitle) private var letraDelMonto: CGFloat = 64 // A11Y-DT: @ScaledMetric

    @State private var nombre = ""
    @State private var subcategoria: Subcategory?
    @State private var eligeCategoria = false
    @State private var total = ""
    @State private var totalSeleccion: TextSelection?
    @State private var fechaCompra = Date.now
    @State private var eligeFecha = false
    @State private var anchoDelMonto: CGFloat = 0
    @State private var anchoDeLaCapsula: CGFloat = 0
    @FocusState private var foco: Campo?

    private enum Campo { case nombre, total }

    private var fila: ConciliadorMotor.FilaBanco? { modelo.filaQueFalta(filaID)?.fila }
    private var moneda: String { modelo.filaQueFalta(filaID)?.moneda ?? modelo.monedaCuenta }
    /// La compra, solo si se va a registrar completa.
    private var compra: ConciliadorTarjeta.CompraPropuesta? {
        modelo.comprasCompletas.contains(filaID) ? modelo.propuesta(filaID) : nil
    }
    private var borrador: InboxDraft? { fila.flatMap { modelo.borrador($0) } }
    private var escribe: Bool { foco != nil }
    private var tipo: TransactionType { (fila?.monto ?? 0) > 0 ? .income : .expense }

    var body: some View {
        NavigationStack {
            // El molde de Nuevo registro y de la Bandeja: cuando cabe, los `Spacer` reparten; si no, se desplaza.
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: DS.Spacing.none) {
                        // Con el teclado, menos aire: «Guardar» queda entero encima también en una compra en cuotas.
                        Spacer(minLength: escribe ? DS.Spacing.none : DS.Spacing.lg)
                        centro
                        Spacer(minLength: escribe ? DS.Spacing.sm : DS.Spacing.lg)
                        chipDeFecha
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.bottom, escribe ? DS.Spacing.sm : DS.Spacing.lg)
                        YalaPrimaryButton(L10n.Action.save, action: guardar)
                            .accessibilityIdentifier("conciliador_edit_save")
                            .padding(.horizontal, DS.Spacing.xl)
                            .padding(.bottom, escribe ? DS.Spacing.sm : DS.Spacing.xxl)
                    }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
                .dismissKeyboardOnTap()
            }
            .yalaScreenBackground(.subtle)
            .navigationTitle(NewRecordTitleLogic.title(type: tipo, mode: .edit))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) { dismiss() }
                }
            }
            .sheet(isPresented: $eligeCategoria) {
                SubcategorySelectorSheet(selectedSubcategory: $subcategoria, transactionType: tipo)
            }
            .sheet(isPresented: $eligeFecha) {
                DatePickerSheet(selectedDate: $fechaCompra, maxDate: modelo.mes.end, title: L10n.ConciliadorTarjeta.editarFecha)
            }
        }
        .onAppear(perform: cargar)
    }

    // MARK: - Nombre, monto y categoría

    private var centro: some View {
        VStack(spacing: escribe ? DS.Spacing.lg : DS.Spacing.xl) {
            TextField(ConciliadorTexto.nombre, text: $nombre)
                .recordDescriptionStyle()
                .focused($foco, equals: .nombre)
                .submitLabel(.done)
                .accessibilityLabel(ConciliadorTexto.nombre)
                .accessibilityIdentifier("conciliador_edit_name")

            VStack(spacing: DS.Spacing.xs) {
                if compra != nil {
                    Text(L10n.ConciliadorTarjeta.editarTotal)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                monto
            }
            .padding(.horizontal, DS.Spacing.lg)

            categoria

            delBanco
        }
    }

    private var monto: some View {
        AmountCapsuleRowLayout(
            stacksWhenTight: dynamicTypeSize.isAccessibilitySize,
            maxWidth: anchoDelMonto > 0 ? anchoDelMonto : nil
        ) {
            AmountCurrencyCapsule(
                label: appPreferences.currencyIdentifier(for: moneda), options: [], current: moneda.uppercased(),
                identifierPrefix: "conciliador_edit", onChoose: { _ in })
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { anchoDeLaCapsula = $0 }
            if compra != nil {
                campoDelTotal
            } else {
                Text(verbatim: montoDelBanco)
                    .font(letra(de: montoDelBanco))
                    .foregroundStyle(Color.recordFormAmount(isIncome: tipo == .income))
                    .accessibilityIdentifier("conciliador_edit_bank_amount")
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { anchoDelMonto = $0 }
    }

    private var campoDelTotal: some View {
        TextField("", text: $total, selection: $totalSeleccion.onlyWhenRequested,
                  prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary))
            .font(letra(de: total))
            .foregroundStyle(Color.recordFormAmount(isIncome: tipo == .income))
            .multilineTextAlignment(.center)
            .amountKeyboard()
            .focused($foco, equals: .total)
            .fixedSize(horizontal: true, vertical: false)
            .onChange(of: total) { _, nuevo in
                if let texto = AmountInputHelper.reformatKeepingCaret(nuevo, selection: totalSeleccion) { total = texto.text }
            }
            .accessibilityLabel(L10n.ConciliadorTarjeta.editarTotal)
            .accessibilityIdentifier("conciliador_edit_total")
    }

    /// Sin signo, como en Nuevo registro: lo dicen el título y el color.
    private var montoDelBanco: String { AmountInputHelper.formatWithGrouping(abs(fila?.monto ?? 0)) }

    private func letra(de texto: String) -> Font {
        .system(size: tamano(de: texto), weight: .bold, design: .rounded)
    }

    /// Con texto de accesibilidad, el tamaño que cabe en la fila, como en Nuevo registro: el monto no se corta.
    private func tamano(de texto: String) -> CGFloat {
        let preferido = letraDelMonto * ConciliadorEditarFilaLogica.proporcion(largo: texto.count)
        guard dynamicTypeSize.isAccessibilitySize, anchoDelMonto > 0 else { return preferido }
        let referencia: CGFloat = 100
        let base = UIFont.systemFont(ofSize: referencia, weight: .bold)
        let fuente = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: referencia) } ?? base
        let ancho = ((texto.isEmpty ? "0.00" : texto) as NSString).size(withAttributes: [.font: fuente]).width
        return AmountCapsuleRowFit.fontSize(
            preferred: preferido, widthPerPoint: ancho / referencia, rowWidth: anchoDelMonto,
            capsuleWidth: anchoDeLaCapsula, spacing: DS.Spacing.sm, margin: DS.Spacing.lg)
    }

    private var categoria: some View {
        VStack(spacing: DS.Spacing.sm) {
            SelectionChip(
                icon: subcategoria?.effectiveIconName ?? "tag",
                text: subcategoria?.name ?? ConciliadorTexto.eligeCategoria,
                isSelected: subcategoria != nil,
                color: subcategoria.map { Color(hex: $0.safeCategory.colorHex) },
                isMissing: subcategoria == nil
            ) {
                foco = nil
                eligeCategoria = true
            }
            .accessibilityIdentifier("conciliador_edit_category")

            if let subcategoria {
                CategoryNeedLine(category: subcategoria.safeCategory, need: nil, onNeedTap: {})
            }
        }
        .padding(.horizontal, DS.Spacing.xl)
    }

    // MARK: - Lo que dice el banco

    /// La referencia discreta: qué no se toca y cómo lo escribe el banco. En una compra, de qué cuota sale.
    @ViewBuilder
    private var delBanco: some View {
        if let fila {
            VStack(spacing: DS.Spacing.sm) {
                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: compra == nil ? "lock.fill" : "creditcard")
                        .accessibilityHidden(true)
                    Text(compra.map { L10n.ConciliadorTarjeta.cuotaDe($0.numero, de: $0.cuotas) } ?? ConciliadorTexto.comoEnElBanco)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(Capsule().fill(Color.primary.opacity(0.05)))

                if compra != nil {
                    Text(verbatim: "\(appPreferences.currency(fila.monto, currencyCode: moneda, forceSign: true)) · \(ConciliadorTexto.diaLargo(fila.fecha))")
                }
                Text(ConciliadorTexto.enElBanco(fila.crudo))
            }
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, DS.Spacing.xl)
        }
    }

    // MARK: - La fecha

    @ViewBuilder
    private var chipDeFecha: some View {
        if compra != nil {
            RecordValueChip(icon: "calendar", text: Self.fecha(fechaCompra), isSet: true) {
                foco = nil
                eligeFecha = true
            }
            .accessibilityLabel(L10n.ConciliadorTarjeta.editarFecha)
            .accessibilityValue(Self.fecha(fechaCompra))
            .accessibilityIdentifier("conciliador_edit_date")
        } else if let fila {
            RecordValueChipLabel(icon: "lock.fill", text: Self.fecha(fila.fecha), isSet: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.Transaction.date)
                .accessibilityValue(Self.fecha(fila.fecha))
                .accessibilityIdentifier("conciliador_edit_bank_date")
        }
    }

    private static func fecha(_ fecha: Date) -> String {
        fecha.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: AppLocale.current))
    }

    // MARK: - Cargar y guardar

    private func cargar() {
        nombre = borrador?.note ?? fila?.nombre ?? ""
        subcategoria = borrador?.subcategory
        if let compra {
            total = AmountInputHelper.formatWithGrouping(compra.monto)
            fechaCompra = compra.fecha
        }
    }

    private func guardar() {
        if let borrador {
            if let limpio = ConciliadorEditarFilaLogica.nombre(nombre) { borrador.note = limpio }
            borrador.subcategory = subcategoria
            borrador.cachedSubcategoryName = subcategoria?.name
            if let fila, subcategoria != nil { modelo.marcadas.insert(fila.id) }
        }
        if let compra {
            modelo.corregirCompra(filaID, monto: ConciliadorEditarFilaLogica.total(total, antes: compra.monto), fecha: fechaCompra)
        }
        dismiss()
    }
}
