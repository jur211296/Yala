//
//  ConciliadorEditarFilaSheet.swift
//  Yala
//
//  «Editar» una fila de lo que falta: nombre y categoría. El monto y la fecha son los del banco y no se tocan. Edita el
//  borrador sin insertar del modelo; no pasa por el editor de la Bandeja, que aprueba y guarda.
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

    private var fila: ConciliadorMotor.FilaBanco? { modelo.resultado?.faltan.first { $0.id == filaID } }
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
                if let fila {
                    YalaFormSection(ConciliadorTexto.comoEnElBanco) {
                        AdaptiveRowStack {
                            Text(ConciliadorTexto.diaLargo(fila.fecha))
                                .foregroundStyle(.thSecondaryText)
                        } trailing: {
                            AmountText(value: fila.monto, currencyCode: modelo.monedaCuenta, forceSign: true)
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
        dismiss()
    }
}
