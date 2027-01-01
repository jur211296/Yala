//
//  MiParteGastoView.swift
//  Yala
//
//  «Mi parte» de un gasto con devoluciones (propuesta E, pieza 8): la tarjeta del detalle del gasto, la lista de lo que te
//  devolvieron y la tarjeta del detalle de una devolución, desde donde se quita del gasto. Nada de aquí añade devoluciones:
//  eso se hace desde el ingreso.
//

import SwiftData
import SwiftUI

/// Da a su contenido la unión de un registro, al día: cambia sola si llega, se edita o se quita una devolución.
struct ConUnionDelGasto<Contenido: View>: View {
    @Query private var filas: [TransactionItem]
    private let contenido: (UnionDelGasto?) -> Contenido

    init(bolsa: String, @ViewBuilder contenido: @escaping (UnionDelGasto?) -> Contenido) {
        _filas = Query(filter: #Predicate<TransactionItem> { $0.refundBagID == bolsa })
        self.contenido = contenido
    }

    var body: some View {
        contenido(UnionDelGasto(filas: filas))
    }
}

extension EnvironmentValues {
    /// La devolución se abrió desde la lista de su gasto: nombra el gasto sin volver a abrirlo.
    @Entry var devolucionAbiertaDesdeSuGasto = false
}

/// «Mi parte»: lo que pagaste, lo que te devolvieron y lo que te queda.
struct MiParteGastoView: View {
    let gasto: TransactionItem
    let cifras: UnionDelGasto.Cifras
    let onVerDevoluciones: () -> Void

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    private var resumen: BolsaDelGastoLogic.Resumen { cifras.resumen }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            AdaptiveRowStack(spacing: DS.Spacing.sm) {
                Text(DevolucionesEMiParteText.titulo)
                    .font(DS.Typography.headline)
            } trailing: {
                Text(monto(resumen.miParte, aproximado: cifras.miParteAproximado))
                    .font(DS.Typography.title2)
                    .monospacedDigit()
            }
            .foregroundStyle(.primary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("expense_my_share")

            barra

            AdaptiveRowStack(spacing: DS.Spacing.sm) {
                Text(DevolucionesEMiParteText.pagado(con: gasto.account?.name))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
            } trailing: {
                Text(monto(resumen.total))
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("expense_my_share_total")

            Button(action: onVerDevoluciones) {
                HStack(spacing: DS.Spacing.sm) {
                    AdaptiveRowStack(spacing: DS.Spacing.sm) {
                        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                            Text(DevolucionesEMiParteText.devuelto)
                                .font(DS.Typography.subheadline)
                                .foregroundStyle(.secondary)
                            Text(DevolucionesEMiParteText.cuantas(resumen.cantidad))
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    } trailing: {
                        Text(monto(resumen.devuelto, aproximado: cifras.devueltoAproximado))
                            .font(DS.Typography.label)
                            .foregroundStyle(Color.incomeAmount)
                    }
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("expense_refunds")

            if resumen.superaElGasto {
                Label {
                    Text(DevolucionesEMiParteText.deMas(monto(resumen.deMas, aproximado: cifras.deMasAproximado)))
                        .foregroundStyle(.primary)
                } icon: {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(DS.Semantic.warningForeground)
                }
                .font(DS.Typography.caption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("expense_refunds_over")
            }

            if let categoria = gasto.subcategory?.name ?? gasto.category?.name {
                Text(DevolucionesEMiParteText.cuentaEn(categoria, mes: Self.mes(gasto.date)))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tarjetaDeLaUnion()
    }

    /// Tu parte y lo devuelto, a escala. Las cifras van escritas al lado: VoiceOver no la lee.
    private var barra: some View {
        let mia = resumen.total > 0 ? min(max(resumen.miParte / resumen.total, 0), 1) : 0
        return GeometryReader { proxy in
            let hueco = mia > 0 && mia < 1 ? DS.Spacing.xxs : 0
            let ancho = max(0, proxy.size.width - hueco)
            HStack(spacing: hueco) {
                if mia > 0 { Capsule().fill(theme.accent).frame(width: ancho * mia) }
                if mia < 1 { Capsule().fill(Color.incomeFill).frame(width: ancho * (1 - mia)) }
            }
        }
        .frame(height: DS.Spacing.sm)
        .accessibilityHidden(true)
    }

    private func monto(_ importe: Double, aproximado: Bool = false) -> String {
        appPreferences.montoDeLaUnion(importe, currencyCode: gasto.currencyCode, aproximado: aproximado)
    }

    /// «diciembre de 2026».
    static func mes(_ fecha: Date) -> String {
        fecha.formatted(Date.FormatStyle(locale: AppLocale.current).month(.wide).year())
    }
}

/// En el detalle de una devolución: de qué gasto es, qué le hace y «Quitar de este gasto».
struct DevolucionDelGastoView: View {
    let devolucion: TransactionItem
    let gasto: TransactionItem
    let onVerGasto: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.devolucionAbiertaDesdeSuGasto) private var abiertaDesdeSuGasto
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var preguntaQuitar = false
    @State private var fallo = false

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if abiertaDesdeSuGasto {
                filaDelGasto(seAbre: false)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("refund_expense")
            } else {
                Button(action: onVerGasto) { filaDelGasto(seAbre: true) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("refund_expense")
            }

            Text(DevolucionesEMiParteText.baja(mes: MiParteGastoView.mes(gasto.date)))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            Button { preguntaQuitar = true } label: {
                Text(DevolucionesEMiParteText.quitar)
                    .font(DS.Typography.label)
                    .foregroundStyle(.thAccentText)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("refund_unlink")

            if fallo {
                Text(DevolucionesEMiParteText.fallo)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("refund_unlink_error")
            }
        }
        .tarjetaDeLaUnion()
        .alert(DevolucionesEMiParteText.quitarPregunta, isPresented: $preguntaQuitar) {
            Button(L10n.Action.cancel, role: .cancel) {}
            Button(DevolucionesEMiParteText.quitarBoton, role: .destructive) { quitar() }
        } message: {
            Text(DevolucionesEMiParteText.quitarMensaje(destino))
        }
    }

    private func filaDelGasto(seAbre: Bool) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            AdaptiveRowStack(spacing: DS.Spacing.sm) {
                Text(DevolucionesEMiParteText.delGasto)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
            } trailing: {
                Text(TarjetaDevolucionView.nombre(de: gasto))
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
            }
            if seAbre {
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    /// Dónde va a quedar: «Reembolsos», con el nombre que tenga en esta app, o sin categoría si la persona la borró.
    private var destino: String {
        do {
            return try DevolucionesService.subcategoriaDeReembolsos(context: modelContext)?.name
                ?? L10n.Common.uncategorized
        } catch {
            #if DEBUG
            print("DevolucionDelGastoView: Error: reading the refunds subcategory: \(error)")
            #endif
            return L10n.Subcategory.refunds
        }
    }

    private func quitar() {
        do {
            try DevolucionesService.quitarUnion(devolucion, context: modelContext)
            fallo = false
            DS.Haptic.success()
            // Desde la lista del gasto, se vuelve a ella con la cuenta ya hecha.
            if abiertaDesdeSuGasto { dismiss() }
        } catch {
            fallo = true
            DS.Haptic.error()
            #if DEBUG
            print("DevolucionDelGastoView: Error: unlinking a refund: \(error)")
            #endif
        }
    }
}

/// «Te devolvieron»: cada devolución de un gasto. Tocar una abre su detalle, donde se quita o se edita.
struct DevolucionesDelGastoSheet: View {
    let gasto: TransactionItem

    @Environment(\.dismiss) private var dismiss
    @State private var abierta: TransactionItem?
    /// Hay una devolución editándose encima: cerrar la lista se llevaría lo escrito.
    @State private var editando = false

    var body: some View {
        NavigationStack {
            Group {
                // El gasto pudo irse con la hoja abierta: leer un `@Model` borrado aborta.
                if gasto.isDeleted || gasto.modelContext == nil {
                    Color.clear
                } else {
                    ConUnionDelGasto(bolsa: gasto.refundBagID ?? "") { union in
                        ScrollView {
                            if let union { DevolucionesDelGastoLista(union: union) { abierta = $0 } }
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        // Sin devoluciones no queda nada que enseñar: se vuelve al gasto.
                        .onChange(of: union == nil && abierta == nil && !editando) { _, vacia in if vacia { dismiss() } }
                    }
                }
            }
            .navigationTitle(DevolucionesEMiParteText.devuelto)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) { dismiss() }
                        .accessibilityIdentifier("expense_refunds_close")
                }
            }
            .yalaScreenBackground(.partialSheet)
        }
        .abreRegistroDeLaUnion($abierta, desdeSuGasto: true, editando: $editando)
        .yalaSheetDetents([.medium])
    }
}

private struct DevolucionesDelGastoLista: View {
    let union: UnionDelGasto
    let onAbrir: (TransactionItem) -> Void

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let cifras = union.cifras()
        VStack(spacing: DS.Spacing.lg) {
            VStack(spacing: DS.Spacing.xs) {
                Text(monto(cifras.resumen.devuelto, aproximado: cifras.devueltoAproximado))
                    .font(DS.Typography.largeTitle)
                    .foregroundStyle(Color.incomeAmount)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text(DevolucionesEMiParteText.de(TarjetaDevolucionView.nombre(de: union.gasto)))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("expense_refunds_total")

            VStack(spacing: DS.Spacing.none) {
                ForEach(union.devoluciones, id: \.persistentModelID) { fila($0) }
            }
            .padding(.vertical, DS.Spacing.xs)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))

            Text(DevolucionesEMiParteText.otra)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, DS.Spacing.xl)
        .padding(.vertical, DS.Spacing.md)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    private func fila(_ devolucion: TransactionItem) -> some View {
        Button { onAbrir(devolucion) } label: {
            HStack(spacing: DS.Spacing.sm) {
                AdaptiveRowStack(spacing: DS.Spacing.md) {
                    // Con texto de accesibilidad el nombre necesita todo el ancho.
                    if !dynamicTypeSize.isAccessibilitySize { IconoDevolucion(lado: DS.ListRow.iconSize) }
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(TarjetaDevolucionView.nombre(de: devolucion))
                            .font(DS.Typography.label)
                            .foregroundStyle(.primary)
                        Text(detalle(devolucion))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.leading)
                } trailing: {
                    Text(enLaMonedaDelGasto(devolucion))
                        .font(DS.Typography.label)
                        .foregroundStyle(Color.incomeAmount)
                }
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.FormRow.paddingV)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("expense_refund_row")
    }

    /// «1 ene 2027 • Cuenta sueldo»; si llegó en otra moneda, también su importe.
    private func detalle(_ devolucion: TransactionItem) -> String {
        let fecha = devolucion.date.formatted(
            Date.FormatStyle(date: .abbreviated, time: .omitted).locale(AppLocale.current))
        let original = devolucion.currencyCode == union.gasto.currencyCode ? nil
            : appPreferences.currency(devolucion.amount, currencyCode: devolucion.currencyCode, forceFullPrecision: true)
        return [fecha, devolucion.account?.name, original].compactMap(\.self).joined(separator: " • ")
    }

    private func enLaMonedaDelGasto(_ devolucion: TransactionItem) -> String {
        let suya = GroupBridgeStatsAdjustment.refundInExpenseCurrency(
            devolucion, expense: union.gasto, converter: CurrencyConverter.shared)
        return monto(suya.value, aproximado: suya.approximateMagnitude > 0)
    }

    private func monto(_ importe: Double, aproximado: Bool) -> String {
        appPreferences.montoDeLaUnion(importe, currencyCode: union.gasto.currencyCode, aproximado: aproximado)
    }
}

/// El círculo de una devolución, en la fila, la lista y el detalle.
struct IconoDevolucion: View {
    let lado: CGFloat

    var body: some View {
        Image(systemName: "arrow.uturn.backward")
            .font(DS.Typography.label)
            .foregroundStyle(.white)
            .frame(width: lado, height: lado)
            .background(Circle().fill(Color.incomeFill))
            .accessibilityHidden(true)
    }
}

extension AppPreferences {
    /// Un importe de la unión, entero y con «≈» si salió de una tasa que no es la exacta.
    func montoDeLaUnion(_ importe: Double, currencyCode: String, aproximado: Bool) -> String {
        currency(importe, currencyCode: currencyCode, forceFullPrecision: true, isEstimate: aproximado)
    }
}

// MARK: - Piezas

/// El detalle de otro registro de la unión y, si se pide, su editor. Mismo reemplazo de hoja que Registros: Editar cierra el
/// detalle y, al cerrarse, sube el editor.
private struct AbreRegistroDeLaUnion: ViewModifier {
    @Binding var registro: TransactionItem?
    let desdeSuGasto: Bool
    /// `true` desde que se pide el editor hasta que se cierra.
    @Binding var editando: Bool
    @State private var porEditar: TransactionItem?
    @State private var enEdicion: TransactionItem?

    func body(content: Content) -> some View {
        content
            .sheet(item: $registro, onDismiss: abrirEditorSiSePidio) { abierto in
                TransactionDetailSheet(transaction: abierto) {
                    porEditar = abierto
                    registro = nil
                }
                .environment(\.devolucionAbiertaDesdeSuGasto, desdeSuGasto)
            }
            .sheet(item: $enEdicion) { registro in
                NewTransactionView(transactionToEdit: registro)
                    .presentationDetents([.large])
            }
            .onChange(of: porEditar != nil || enEdicion != nil) { _, hay in editando = hay }
    }

    private func abrirEditorSiSePidio() {
        guard let pedido = porEditar else { return }
        porEditar = nil
        enEdicion = pedido
    }
}

extension View {
    /// Cuelga de algo que siga montado si la unión se deshace: con ella se irían el detalle y el editor que presenta.
    func abreRegistroDeLaUnion(
        _ registro: Binding<TransactionItem?>, desdeSuGasto: Bool, editando: Binding<Bool> = .constant(false)
    ) -> some View {
        modifier(AbreRegistroDeLaUnion(registro: registro, desdeSuGasto: desdeSuGasto, editando: editando))
    }

    fileprivate func tarjetaDeLaUnion() -> some View {
        padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
    }
}
