//
//  VentaCuotasDetailView.swift
//  Yala
//
//  El detalle de una venta en cuotas (Ventas en cuotas 2.4): lo que te falta cobrar, el comprador, cómo cuenta, el
//  calendario con el estado de cada cuota y «Cobré», «Una parte» y «Recordarle». Borrar una venta a medias pregunta
//  si se van también los cobros ya hechos.
//

import SwiftData
import SwiftUI

struct VentaCuotasDetailView: View {
    let id: UUID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    @State private var payment: ScheduledPayment?
    @State private var venta: VentaCuotasLogic.Venta?
    @State private var persona: String?
    @State private var miNombre = ""
    @State private var showsEditor = false
    @State private var cobro: VentaCobroPedido?
    @State private var asksDelete = false
    @State private var errorMessage: String?

    private var calendar: Calendar { .current }

    var body: some View {
        Group {
            if let payment, let venta, !payment.isDeleted, payment.modelContext != nil {
                contenido(payment, venta)
            } else {
                ContentUnavailableView(VentasEnCuotas24Text.emptyTitle, systemImage: "arrow.down.circle")
            }
        }
        .yalaScreenBackground(.panel)
        .navigationTitle(venta?.titulo ?? VentasEnCuotas24Text.addVenta)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if payment != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(VentasEnCuotas24Text.editar) { showsEditor = true }
                        .accessibilityIdentifier("ventas_detail_edit")
                }
            }
        }
        .sheet(isPresented: $showsEditor, onDismiss: cargar) {
            if let payment { VentaCuotasEditorView(modo: .editar(payment)) }
        }
        .sheet(item: $cobro, onDismiss: cargar) { pedido in
            if let payment, let venta {
                VentaCobroSheet(payment: payment, venta: venta, numero: pedido.numero, inicial: pedido.forma)
            }
        }
        .alert(VentasEnCuotas24Text.borrarTitulo, isPresented: $asksDelete) {
            Button(VentasEnCuotas24Text.borrarSoloFalta, role: .destructive) { borrar(conCobros: false) }
            Button(VentasEnCuotas24Text.borrarTodo, role: .destructive) { borrar(conCobros: true) }
            Button(VentasEnCuotas24Text.borrarCancelar, role: .cancel) {}
        } message: {
            Text(VentasEnCuotas24Text.borrarMensaje)
        }
        .onAppear(perform: cargar)
    }

    // MARK: - Contenido

    private func contenido(_ payment: ScheduledPayment, _ venta: VentaCuotasLogic.Venta) -> some View {
        let cuotas = VentaCuotasLogic.calendario(venta, hoy: .now, calendar: calendar)
        let actual = cuotas.first { $0.estado != .cobrada }
        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                hero(venta, actual: actual)

                SectionBox(title: venta.titulo) {
                    filaDato(VentasEnCuotas24Text.detailComprador) { comprador }
                    Divider()
                    filaDato(VentasEnCuotas24Text.detailVendida) {
                        Text(VentasEnCuotas24Text.dia(payment.createdAt))
                    }
                    Divider()
                    filaDato(VentasEnCuotas24Text.editorSeCobraEn) { Text(payment.account?.name ?? "—") }
                    Divider()
                    filaDato(VentasEnCuotas24Text.editorCuentaComo) {
                        Text(venta.modo == .ingreso ? VentasEnCuotas24Text.modoIngreso
                                                    : VentasEnCuotas24Text.modoDevolucion)
                    }
                }

                Text(venta.modo == .ingreso ? VentasEnCuotas24Text.notaIngreso : VentasEnCuotas24Text.notaDevolucion)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)

                if let actual {
                    botones(actual)
                }

                SectionBox(title: VentasEnCuotas24Text.detailCalendario) {
                    ForEach(cuotas) { cuota in
                        filaCuota(cuota, de: venta.cuotas, esActual: cuota.numero == actual?.numero)
                        if cuota.numero != cuotas.count { Divider() }
                    }
                }
                .accessibilityIdentifier("ventas_detail_schedule")

                if let errorMessage {
                    Text(errorMessage).font(DS.Typography.caption).foregroundStyle(Color.hotPink)
                }

                Button(role: .destructive) {
                    if VentaCuotasLogic.centimos(venta.cobrado) > 0 {
                        asksDelete = true
                    } else {
                        borrar(conCobros: false)
                    }
                } label: {
                    Text(VentasEnCuotas24Text.borrar)
                        .frame(maxWidth: .infinity)
                        .padding(DS.Spacing.md)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.hotPink)
                .solidCard()
                .accessibilityIdentifier("ventas_detail_delete")
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .readableColumn()
        }
    }

    private func hero(_ venta: VentaCuotasLogic.Venta, actual: VentaCuotasLogic.Cuota?) -> some View {
        let ultima = CuotasCalculo.fecha(cuota: venta.cuotas, primera: venta.primera, calendar: calendar)
        return VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(actual == nil ? VentasEnCuotas24Text.detailTerminada : VentasEnCuotas24Text.detailTeFalta)
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
            AmountText(value: actual == nil ? venta.total : VentaCuotasLogic.faltan(venta),
                       currencyCode: venta.moneda, font: DS.Typography.panelHeroAmount, animatesValue: true)
                .accessibilityIdentifier("ventas_detail_left")
            ProgressView(value: VentaCuotasLogic.fraccionCobrada(venta))
                .tint(Color.incomeAmount)
                .accessibilityHidden(true)
            if let actual {
                Text(VentasEnCuotas24Text.detailProxima(actual.numero, venta.cuotas, dinero(actual.falta),
                                                        VentasEnCuotas24Text.dia(actual.fecha)))
                    .font(DS.Typography.caption)
            }
            Text(VentasEnCuotas24Text.detailCobraste(dinero(venta.cobrado), dinero(venta.total),
                                                     VentasEnCuotas24Text.mes(ultima)))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("ventas_detail_collected")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var comprador: some View {
        if let persona {
            Text(persona)
        } else {
            Button {
                showsEditor = true
            } label: {
                Text(VentasEnCuotas24Text.detailSinPersona + " · " + VentasEnCuotas24Text.detailEnlazar)
                    .foregroundStyle(theme.accentText)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ventas_detail_link_person")
        }
    }

    private func filaDato<V: View>(_ titulo: String, @ViewBuilder valor: () -> V) -> some View {
        AdaptiveRowStack {
            Text(titulo).foregroundStyle(.secondary)
        } trailing: {
            valor()
        }
        .font(DS.Typography.label)
        .padding(DS.Spacing.md)
        .accessibilityElement(children: .combine)
    }

    private func botones(_ actual: VentaCuotasLogic.Cuota) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Spacing.sm) { botonesContenido(actual) }
            VStack(spacing: DS.Spacing.sm) { botonesContenido(actual) }
        }
    }

    @ViewBuilder
    private func botonesContenido(_ actual: VentaCuotasLogic.Cuota) -> some View {
        YalaPrimaryButton(VentasEnCuotas24Text.cobre, icon: "checkmark") {
            cobro = VentaCobroPedido(numero: actual.numero, forma: .todo)
        }
        .accessibilityIdentifier("ventas_detail_collect")
        Button {
            cobro = VentaCobroPedido(numero: actual.numero, forma: .parte)
        } label: {
            Text(VentasEnCuotas24Text.unaParte)
                .frame(maxWidth: .infinity)
                .padding(DS.Spacing.md)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard()
        .accessibilityIdentifier("ventas_detail_partial")
        if persona != nil, let texto = textoRecordatorio(actual) {
            ShareLink(item: texto) {
                Label(VentasEnCuotas24Text.recordarle, systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
                    .padding(DS.Spacing.md)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .solidCard()
            .accessibilityIdentifier("ventas_detail_remind")
        }
    }

    private func filaCuota(_ cuota: VentaCuotasLogic.Cuota, de total: Int, esActual: Bool) -> some View {
        AdaptiveRowStack {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(VentasEnCuotas24Text.rowCuotaDe(cuota.numero, total).capitalizedSentence)
                    .font(DS.Typography.label)
                Text(VentasEnCuotas24Text.dia(cuota.fecha))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        } trailing: {
            VStack(alignment: .trailing, spacing: DS.Spacing.xxs) {
                Text(dinero(cuota.monto))
                    .font(DS.Typography.label)
                    .monospacedDigit()
                Text(estado(cuota))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(colorEstado(cuota))
            }
        }
        .padding(DS.Spacing.md)
        .background(esActual ? theme.accent.opacity(0.08) : Color.clear)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ventas_detail_installment_\(cuota.numero)")
    }

    private func estado(_ cuota: VentaCuotasLogic.Cuota) -> String {
        switch cuota.estado {
        case .cobrada:
            return VentasEnCuotas24Text.estadoCobrada
        case .porCobrar(let cobrado), .atrasada(_, let cobrado):
            if VentaCuotasLogic.centimos(cobrado) > 0 {
                return VentasEnCuotas24Text.estadoParcial(numero(cobrado), numero(cuota.monto))
            }
            if case .atrasada = cuota.estado { return VentasEnCuotas24Text.estadoAtrasada }
            return VentasEnCuotas24Text.estadoPorCobrar
        }
    }

    private func colorEstado(_ cuota: VentaCuotasLogic.Cuota) -> Color {
        switch cuota.estado {
        case .cobrada: return Color.incomeAmount
        case .atrasada: return Color.groupOweAmount
        case .porCobrar: return .secondary
        }
    }

    // MARK: - Datos

    private func textoRecordatorio(_ actual: VentaCuotasLogic.Cuota) -> String? {
        guard let venta, !miNombre.isEmpty else { return nil }
        return VentasEnCuotas24Text.recordatorio(
            vendedor: miNombre, titulo: venta.titulo, numero: actual.numero, de: venta.cuotas,
            monto: paraMandar(actual.falta), faltan: paraMandar(VentaCuotasLogic.faltan(venta)))
    }

    /// Para el recordatorio, que lee otra persona: con la cifra aunque el ojo esté cerrado.
    private func paraMandar(_ valor: Double) -> String {
        appPreferences.currencySinTapar(valor, currencyCode: venta?.moneda ?? "", forceFullPrecision: true)
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: venta?.moneda ?? "", forceFullPrecision: true)
    }

    /// «100.00»: lo cobrado de una cuota en el calendario, sin símbolo y con el mismo formato que los montos de al lado
    /// (la preferencia de número de la app, no el idioma: con es-419 salía «150,00 de 300,00» junto a «$ 1,650.00»).
    private func numero(_ valor: Double) -> String {
        appPreferences.number(valor, forceFullPrecision: true)
    }

    private func cargar() {
        guard let leido = VentaCuotasService.payment(id: id, context: modelContext), !leido.isDeleted else {
            payment = nil
            venta = nil
            return
        }
        // Un cobro que llegó por la Bandeja avanza el pago planificado un mes entero: se devuelve a lo que dicen los
        // cobros antes de pintar.
        VentaCuotasService.reconciliarTodas(context: modelContext)
        payment = leido
        venta = VentaCuotasService.venta(of: leido, context: modelContext)
        persona = VentaCuotasService.nombrePersona(zoneID: leido.salePersonZoneID, context: modelContext)
        miNombre = VentaCuotasService.miNombre(zoneID: leido.salePersonZoneID, context: modelContext)
    }

    private func borrar(conCobros: Bool) {
        guard let payment else { return }
        if VentaCuotasService.borrar(payment, conCobros: conCobros, context: modelContext) {
            DS.Haptic.warning()
            self.payment = nil
            venta = nil
            dismiss()
        } else {
            DS.Haptic.error()
            errorMessage = VentasEnCuotas24Text.borrarError
        }
    }
}

/// Qué cuota se cobra y cómo abre la hoja.
struct VentaCobroPedido: Identifiable {
    let numero: Int
    let forma: VentaCobroSheet.Forma
    var id: Int { numero * 10 + (forma == .todo ? 0 : 1) }
}

private extension String {
    /// «cuota 3 de 6» → «Cuota 3 de 6» (el texto de la fila viene en minúscula para ir en medio de una frase).
    var capitalizedSentence: String {
        guard let first else { return self }
        return String(first).uppercased() + dropFirst()
    }
}
