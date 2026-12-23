//
//  ConciliadorEditarFilaSheet.swift
//  Yala
//
//  «Editar» una fila de lo que falta: nombre y categoría. El monto y la fecha son los del banco y no se tocan. Edita el
//  borrador sin insertar del modelo; no pasa por el editor de la Bandeja, que aprueba y guarda. En una compra en cuotas que
//  se registra completa (YAL-715) se corrigen además el total y la fecha: muchos bancos no los dicen.
//

import SwiftData
import SwiftUI

struct ConciliadorEditarFilaSheet: View {
    let modelo: ConciliadorModelo
    let filaID: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(AppPreferences.self) private var appPreferences

    @State private var nombre = ""
    @State private var subcategoria: Subcategory?
    @State private var eligeCategoria = false
    @State private var total = ""
    @State private var totalSeleccion: TextSelection?
    @State private var fechaCompra = Date.now

    private var fila: ConciliadorMotor.FilaBanco? { modelo.filaQueFalta(filaID)?.fila }
    private var moneda: String { modelo.filaQueFalta(filaID)?.moneda ?? modelo.monedaCuenta }
    /// La compra, solo si se va a registrar completa.
    private var compra: ConciliadorTarjeta.CompraPropuesta? {
        modelo.comprasCompletas.contains(filaID) ? modelo.propuesta(filaID) : nil
    }
    private var borrador: InboxDraft? { fila.flatMap { modelo.borrador($0) } }

    var body: some View {
        NavigationStack {
            Form {
                YalaFormSection(ConciliadorTexto.nombre) {
                    TextField(ConciliadorTexto.nombre, text: $nombre)
                        .accessibilityIdentifier("conciliador_edit_name")
                }
                YalaFormSection(ConciliadorTexto.categoria) {
                    Button {
                        eligeCategoria = true
                    } label: {
                        HStack {
                            Text(subcategoria?.name ?? ConciliadorTexto.eligeCategoria)
                                .foregroundStyle(subcategoria == nil ? AnyShapeStyle(Color.conciliadorAmbarTexto)
                                                                     : AnyShapeStyle(ThemeColor.thPrimaryText))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(DS.Typography.chevron)
                                .foregroundStyle(.thSecondaryText)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("conciliador_edit_category")
                }
                if let compra {
                    YalaFormSection(L10n.ConciliadorTarjeta.editarCompra) {
                        LabeledContent(L10n.ConciliadorTarjeta.editarTotal) {
                            TextField("0.00", text: $total, selection: $totalSeleccion.onlyWhenRequested)
                                .amountKeyboard()
                                .multilineTextAlignment(.trailing)
                                .onChange(of: total) { _, nuevo in
                                    if let texto = AmountInputHelper.reformatKeepingCaret(nuevo, selection: totalSeleccion) {
                                        total = texto.text
                                    }
                                }
                                .accessibilityLabel(L10n.ConciliadorTarjeta.editarTotal)
                                .accessibilityIdentifier("conciliador_edit_total")
                        }
                        DatePicker(L10n.ConciliadorTarjeta.editarFecha, selection: $fechaCompra, in: ...modelo.mes.end,
                                   displayedComponents: [.date])
                            .accessibilityIdentifier("conciliador_edit_date")
                        Text(L10n.ConciliadorTarjeta.cuotaDe(compra.numero, de: compra.cuotas))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.thSecondaryText)
                    }
                }
                if let fila {
                    YalaFormSection(ConciliadorTexto.comoEnElBanco) {
                        AdaptiveRowStack {
                            Text(ConciliadorTexto.diaLargo(fila.fecha))
                                .foregroundStyle(.thSecondaryText)
                        } trailing: {
                            AmountText(value: fila.monto, currencyCode: moneda, forceSign: true)
                        }
                        Text(ConciliadorTexto.enElBanco(fila.crudo))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.thSecondaryText)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(ConciliadorTexto.editar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarTextButton(L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: guardar, accessibilityID: "conciliador_edit_save")
                }
            }
            .sheet(isPresented: $eligeCategoria) {
                SubcategorySelectorSheet(selectedSubcategory: $subcategoria,
                                         transactionType: (fila?.monto ?? 0) > 0 ? .income : .expense)
            }
        }
        .yalaScreenBackground(.subtle)
        .onAppear {
            nombre = borrador?.note ?? fila?.nombre ?? ""
            subcategoria = borrador?.subcategory
            if let compra {
                total = AmountInputHelper.formatWithGrouping(compra.monto)
                fechaCompra = compra.fecha
            }
        }
    }

    private func guardar() {
        if let borrador {
            let limpio = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
            if !limpio.isEmpty { borrador.note = limpio }
            borrador.subcategory = subcategoria
            borrador.cachedSubcategoryName = subcategoria?.name
            if let fila, subcategoria != nil { modelo.marcadas.insert(fila.id) }
        }
        if let compra {
            // El texto lleva dos decimales: sin tocarlo, el total sigue siendo el mismo.
            let monto = AmountInputHelper.parseDecimal(total)
            modelo.corregirCompra(filaID, monto: monto <= 0 || ConciliadorMotor.mismoMonto(monto, compra.monto) ? compra.monto : monto,
                                  fecha: fechaCompra)
        }
        dismiss()
    }
}
