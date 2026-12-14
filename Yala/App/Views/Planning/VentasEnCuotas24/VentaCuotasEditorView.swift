//
//  VentaCuotasEditorView.swift
//  Yala
//
//  El formulario de una venta en cuotas (Ventas en cuotas 2.4): qué vendiste, el precio, las cuotas, la primera, la
//  cuenta donde se cobra, la persona (opcional), cómo cuenta y el aviso. La cuota se calcula sin intereses y la última
//  absorbe el residuo de céntimos. Desde el alta compartida lleva arriba «Compré | Vendí».
//

import SwiftData
import SwiftUI

/// Lo que se anota desde «＋ Compra o venta en cuotas».
enum CuotasAltaTipo: Hashable {
    case compra
    case venta
}

/// El selector «Compré | Vendí» del alta compartida. Segmentado, con su nombre para VoiceOver.
struct CuotasAltaTipoPicker: View {
    @Binding var tipo: CuotasAltaTipo

    var body: some View {
        Picker(VentasEnCuotas24Text.altaTipo, selection: $tipo) {
            Text(VentasEnCuotas24Text.altaCompre).tag(CuotasAltaTipo.compra)
            Text(VentasEnCuotas24Text.altaVendi).tag(CuotasAltaTipo.venta)
        }
        .pickerStyle(.segmented)
        .accessibilityLabel(VentasEnCuotas24Text.altaTipo)
        .accessibilityIdentifier("cuotas_alta_tipo")
    }
}

struct VentaCuotasEditorView: View {
    enum Modo {
        case nueva
        case editar(ScheduledPayment)
    }

    let modo: Modo
    /// Solo en el alta compartida: el «Compré | Vendí» de arriba.
    var tipo: Binding<CuotasAltaTipo>?
    var onSaved: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var titulo = ""
    @State private var precioTexto = ""
    @State private var cuotas = 6
    @State private var primera = Date.now
    @State private var cuentas: [Account] = []
    @State private var cuentaID: PersistentIdentifier?
    @State private var subcategoria: Subcategory?
    @State private var showsCategorias = false
    @State private var personas: [SplitGroup] = []
    @State private var personaZoneID: String?
    @State private var cuentaComo: VentaCuotasLogic.Modo = .ingreso
    @State private var avisar = true
    @State private var cobrado: Double = 0
    @State private var errorMessage: String?
    @State private var cargado = false

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            Form {
                if let tipo {
                    YalaFormSection { CuotasAltaTipoPicker(tipo: tipo) }
                }
                ventaSection
                cuotasSection
                personaSection
                cuentaComoSection
                avisoSection
                if let errorMessage {
                    YalaFormSection { Text(errorMessage).foregroundStyle(Color.hotPink).font(DS.Typography.caption) }
                }
                YalaFormSection {
                    Button(action: guardar) {
                        Text(VentasEnCuotas24Text.editorGuardar)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .disabled(!puedeGuardar)
                    .accessibilityIdentifier("ventas_editor_save_bottom")
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(esNueva ? VentasEnCuotas24Text.editorNewTitle : VentasEnCuotas24Text.editorEditTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: guardar, isDisabled: !puedeGuardar,
                                   disabledHint: VentasEnCuotas24Text.editorMissing,
                                   accessibilityID: "ventas_editor_save")
                }
            }
            .sheet(isPresented: $showsCategorias) {
                SubcategorySelectorSheet(selectedSubcategory: $subcategoria, transactionType: .income)
            }
            .onAppear(perform: cargar)
        }
    }

    private var esNueva: Bool { if case .nueva = modo { return true } else { return false } }

    // MARK: - Secciones

    private var ventaSection: some View {
        YalaFormSection(VentasEnCuotas24Text.editorQue) {
            TextField(VentasEnCuotas24Text.editorQue, text: $titulo,
                      prompt: Text(VentasEnCuotas24Text.editorQuePlaceholder))
                .accessibilityIdentifier("ventas_editor_title")
            TextField(VentasEnCuotas24Text.editorPrecio, text: $precioTexto,
                      prompt: Text(VentasEnCuotas24Text.editorPrecio))
                .amountKeyboard()
                .accessibilityIdentifier("ventas_editor_price")
            if cuentas.isEmpty {
                Text(VentasEnCuotas24Text.editorSinCuentas)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            } else {
                Picker(VentasEnCuotas24Text.editorSeCobraEn, selection: $cuentaID) {
                    ForEach(cuentas) { cuenta in
                        Text(cuenta.name).tag(Optional(cuenta.persistentModelID))
                    }
                }
                .accessibilityIdentifier("ventas_editor_account")
            }
            Button {
                showsCategorias = true
            } label: {
                HStack {
                    Text(VentasEnCuotas24Text.editorCategoria).foregroundStyle(.primary)
                    Spacer()
                    Text(subcategoria?.name ?? VentasEnCuotas24Text.editorSinCategoria)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ventas_editor_category")
        }
    }

    private var cuotasSection: some View {
        YalaFormSection {
            Stepper(value: $cuotas, in: 2...60) {
                HStack {
                    Text(VentasEnCuotas24Text.editorCuotas)
                    Spacer()
                    Text("\(cuotas)").monospacedDigit().foregroundStyle(Color(uiColor: .secondaryLabel))
                }
            }
            .accessibilityIdentifier("ventas_editor_count")
            AdaptiveRowStack {
                Text(VentasEnCuotas24Text.editorCuota)
            } trailing: {
                Text(montos.first.map(dinero) ?? "—").monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ventas_editor_installment")
            DatePicker(VentasEnCuotas24Text.editorPrimera, selection: $primera, displayedComponents: .date)
                .accessibilityIdentifier("ventas_editor_first")
        } header: {
            Text(VentasEnCuotas24Text.editorCuotas)
        }
    }

    private var personaSection: some View {
        YalaFormSection {
            Picker(VentasEnCuotas24Text.editorAQuien, selection: $personaZoneID) {
                Text(VentasEnCuotas24Text.editorNadie).tag(String?.none)
                ForEach(personas, id: \.cloudKitZoneID) { persona in
                    Text(persona.name).tag(Optional(persona.cloudKitZoneID))
                }
            }
            .accessibilityIdentifier("ventas_editor_person")
        } footer: {
            Text(VentasEnCuotas24Text.editorAQuienNota)
        }
    }

    private var cuentaComoSection: some View {
        YalaFormSection {
            Picker(VentasEnCuotas24Text.editorCuentaComo, selection: $cuentaComo) {
                Text(VentasEnCuotas24Text.modoIngreso).tag(VentaCuotasLogic.Modo.ingreso)
                Text(VentasEnCuotas24Text.modoDevolucion).tag(VentaCuotasLogic.Modo.devolucion)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel(VentasEnCuotas24Text.editorCuentaComo)
            .accessibilityIdentifier("ventas_editor_counts_as")
        } header: {
            Text(VentasEnCuotas24Text.editorCuentaComo)
        } footer: {
            Text(cuentaComo == .ingreso ? VentasEnCuotas24Text.notaIngreso : VentasEnCuotas24Text.notaDevolucion)
        }
    }

    private var avisoSection: some View {
        YalaFormSection {
            Toggle(VentasEnCuotas24Text.editorAvisar, isOn: $avisar)
                .accessibilityIdentifier("ventas_editor_remind")
        } footer: {
            if let primeraCuota = montos.first, esNueva {
                Text(VentasEnCuotas24Text.editorResumen(cuotas, dinero(primeraCuota),
                                                        VentasEnCuotas24Text.dia(primera)))
            }
        }
    }

    // MARK: - Datos

    private var cuentaSeleccionada: Account? { cuentas.first { $0.persistentModelID == cuentaID } }

    private var moneda: String {
        cuentaSeleccionada?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue
    }

    private var precio: Double {
        let valor = abs(AmountInputHelper.parseDecimal(precioTexto))
        return valor.isFinite ? valor : 0
    }

    private var montos: [Double] {
        guard precio > 0 else { return [] }
        return VentaCuotasLogic.montos(total: precio, cuotas: cuotas)
    }

    private var tituloLimpio: String { titulo.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var puedeGuardar: Bool {
        !tituloLimpio.isEmpty && VentaCuotasLogic.centimos(precio) > 0 && cuentaSeleccionada != nil
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true)
    }

    private func cargar() {
        guard !cargado else { return }
        cargado = true
        cuentas = VentaCuotasService.cuentas(context: modelContext)
        personas = VentaCuotasService.personas(context: modelContext)
        switch modo {
        case .nueva:
            cuentaID = cuentas.first?.persistentModelID
            primera = calendar.date(byAdding: .month, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
        case .editar(let payment):
            titulo = payment.name
            if let total = payment.saleTotal {
                precioTexto = MontoEditableLocal.texto(total)
            }
            cuotas = min(max(payment.saleInstallmentCount ?? 6, 2), 60)
            primera = payment.saleFirstDueDate ?? payment.nextDueDate
            if let account = payment.account, !cuentas.contains(where: { $0.persistentModelID == account.persistentModelID }) {
                cuentas.insert(account, at: 0)
            }
            cuentaID = payment.account?.persistentModelID
            subcategoria = payment.subcategory
            personaZoneID = payment.salePersonZoneID
            cuentaComo = VentaCuotasLogic.Modo(raw: payment.saleCountsAs)
            avisar = VentaAvisoPreferencia.avisa(payment.id)
            cobrado = VentaCuotasService.venta(of: payment, context: modelContext)?.cobrado ?? 0
            // Lo cobrado se suma en la moneda de la venta: con cobros, solo cuentas de esa moneda.
            if cobrado > 0 { cuentas = cuentas.filter { $0.currencyCode == payment.currencyCode } }
        }
    }

    private func guardar() {
        guard puedeGuardar, let cuenta = cuentaSeleccionada else {
            errorMessage = VentasEnCuotas24Text.editorMissing
            DS.Haptic.error()
            return
        }
        guard VentaCuotasLogic.centimos(precio) >= VentaCuotasLogic.centimos(cobrado) else {
            errorMessage = VentasEnCuotas24Text.editorMenosQueCobrado
            DS.Haptic.error()
            return
        }
        let datos = VentaCuotasService.Datos(
            titulo: tituloLimpio, total: VentaCuotasLogic.centimosAMonto(VentaCuotasLogic.centimos(precio)),
            cuotas: cuotas, primera: primera, cuenta: cuenta, subcategoria: subcategoria, modo: cuentaComo,
            personaZoneID: personaZoneID, avisar: avisar)
        let ok: Bool
        switch modo {
        case .nueva:
            ok = VentaCuotasService.crear(datos, context: modelContext) != nil
        case .editar(let payment):
            ok = VentaCuotasService.editar(payment, datos: datos, context: modelContext)
        }
        if ok {
            DS.Haptic.success()
            onSaved()
            dismiss()
        } else {
            DS.Haptic.error()
            errorMessage = VentasEnCuotas24Text.editorError
        }
    }
}

/// «＋ Compra o venta en cuotas»: el mismo formulario con «Compré | Vendí» arriba. Abre en el tipo del segmento.
struct CuotasAltaView: View {
    @State private var tipo: CuotasAltaTipo
    var onSaved: (CuotasAltaTipo) -> Void = { _ in }

    init(tipoInicial: CuotasAltaTipo, onSaved: @escaping (CuotasAltaTipo) -> Void = { _ in }) {
        _tipo = State(initialValue: tipoInicial)
        self.onSaved = onSaved
    }

    var body: some View {
        switch tipo {
        case .compra:
            CompraEnCuotasEditorView(modo: .nueva, onSaved: { onSaved(.compra) }, tipo: $tipo)
        case .venta:
            VentaCuotasEditorView(modo: .nueva, tipo: $tipo, onSaved: { onSaved(.venta) })
        }
    }
}
