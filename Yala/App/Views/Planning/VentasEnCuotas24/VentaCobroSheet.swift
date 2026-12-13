//
//  VentaCobroSheet.swift
//  Yala
//
//  «Cobré» y «Una parte» de una venta en cuotas (Ventas en cuotas 2.4): cuánto te pagaron, cuándo, y en qué cuenta
//  entra (la de la venta, de solo lectura). Lo cobrado llena la cuota que toca; si sobra, sigue con la siguiente.
//

import SwiftData
import SwiftUI

struct VentaCobroSheet: View {
    enum Forma: Hashable {
        case todo
        case parte
    }

    let payment: ScheduledPayment
    let venta: VentaCuotasLogic.Venta
    let numero: Int
    let inicial: Forma

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var forma: Forma = .todo
    @State private var montoTexto = ""
    @State private var fecha = Date.now
    @State private var errorMessage: String?
    @State private var cargado = false

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            Form {
                YalaFormSection {
                    Picker(VentasEnCuotas24Text.cobroForma, selection: $forma) {
                        Text(VentasEnCuotas24Text.cobroTodo).tag(Forma.todo)
                        Text(VentasEnCuotas24Text.cobroParte).tag(Forma.parte)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel(VentasEnCuotas24Text.cobroForma)
                    .accessibilityIdentifier("ventas_cobro_forma")
                }
                YalaFormSection {
                    if forma == .parte {
                        TextField(VentasEnCuotas24Text.cobroMonto, text: $montoTexto,
                                  prompt: Text(VentasEnCuotas24Text.cobroMonto))
                            .amountKeyboard()
                            .accessibilityIdentifier("ventas_cobro_amount")
                    } else {
                        AdaptiveRowStack {
                            Text(VentasEnCuotas24Text.cobroMonto)
                        } trailing: {
                            Text(dinero(faltaCuota)).monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("ventas_cobro_amount_whole")
                    }
                    DatePicker(VentasEnCuotas24Text.cobroFecha, selection: $fecha, in: ...Date.now,
                               displayedComponents: .date)
                        .accessibilityIdentifier("ventas_cobro_date")
                    AdaptiveRowStack {
                        Text(VentasEnCuotas24Text.cobroEntraEn)
                    } trailing: {
                        Text(payment.account?.name ?? "—").foregroundStyle(Color(uiColor: .secondaryLabel))
                    }
                    .accessibilityElement(children: .combine)
                } footer: {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        if monto > 0 { Text(explicacion) }
                        if excede {
                            Text(VentasEnCuotas24Text.cobroMaximo(dinero(maximo)))
                                .foregroundStyle(Color.hotPink)
                        }
                        if let errorMessage {
                            Text(errorMessage).foregroundStyle(Color.hotPink)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(VentasEnCuotas24Text.cobroTitulo(numero))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: apuntar, isDisabled: !puedeApuntar,
                                   disabledHint: VentasEnCuotas24Text.cobroMaximo(dinero(maximo)),
                                   accessibilityID: "ventas_cobro_save")
                }
            }
            .onAppear(perform: cargar)
        }
    }

    // MARK: - Datos

    /// Lo que falta de la cuota que se cobra.
    private var faltaCuota: Double {
        VentaCuotasLogic.calendario(venta, hoy: .now, calendar: calendar)
            .first { $0.numero == numero }?.falta ?? 0
    }

    /// Lo que falta de la venta entera: no se cobra más.
    private var maximo: Double { VentaCuotasLogic.faltan(venta) }

    private var monto: Double {
        guard forma == .parte else { return faltaCuota }
        let valor = abs(AmountInputHelper.parseDecimal(montoTexto))
        return valor.isFinite ? valor : 0
    }

    private var excede: Bool { VentaCuotasLogic.centimos(monto) > VentaCuotasLogic.centimos(maximo) }

    private var puedeApuntar: Bool { VentaCuotasLogic.centimos(monto) > 0 && !excede }

    private var explicacion: String {
        switch venta.modo {
        case .ingreso:
            return VentasEnCuotas24Text.cobroExplicaIngreso(VentasEnCuotas24Text.mesNombre(fecha), dinero(monto))
        case .devolucion:
            return VentasEnCuotas24Text.cobroExplicaDevolucion(payment.account?.name ?? "—", dinero(monto))
        }
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: venta.moneda, forceFullPrecision: true)
    }

    private func cargar() {
        guard !cargado else { return }
        cargado = true
        forma = inicial
    }

    private func apuntar() {
        guard puedeApuntar else { return }
        if VentaCuotasService.cobrar(payment, monto: monto, fecha: fecha, context: modelContext) != nil {
            DS.Haptic.success()
            dismiss()
        } else {
            DS.Haptic.error()
            errorMessage = VentasEnCuotas24Text.cobroError
        }
    }
}
