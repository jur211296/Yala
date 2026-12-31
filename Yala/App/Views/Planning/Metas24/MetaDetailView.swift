//
//  MetaDetailView.swift
//  Yala
//
//  El detalle de una meta (Metas 2.4, lote P06): cuánto llevas, Agregar/Retirar/Usar, en qué cuentas está, la
//  proyección (3 meses que entraron y 5 que vienen, con ✓ en el mes en que llegas) y lo que recibe de lo que entra.
//

import SwiftData
import SwiftUI

struct MetaDetailView: View {
    let metaID: UUID

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    @State private var lectura: MetasServicio.Lectura?
    @State private var hoja: MetaHoja?
    @State private var preguntaBorrar = false
    @State private var errorMessage: String?
    @State private var movimientos: [MovimientoDeMeta] = []
    @State private var cuentasDeMovimientos: [UUID: MovimientosDeMeta.Cuenta] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                if let lectura, let fila = lectura.foto.filas.first(where: { $0.id == metaID }) {
                    contenido(fila: fila, lectura: lectura)
                } else if lectura != nil {
                    ContentUnavailableView(Metas24Text.emptyTitle, systemImage: "target")
                        .padding(.top, DS.Spacing.xxl)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .padding(.bottom, DS.Spacing.xxl)
            .readableColumn()
        }
        .yalaScreenBackground(.panel)
        .navigationTitle(lectura?.foto.filas.first { $0.id == metaID }?.nombre ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { hoja = .editar(metaID) } label: {
                        Label(Metas24Text.detailEdit, systemImage: "pencil")
                    }
                    Button(role: .destructive) { preguntaBorrar = true } label: {
                        Label(Metas24Text.detailDelete, systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .accessibilityLabel(L10n.Action.edit)
                }
                .accessibilityIdentifier("metas_detail_menu")
            }
        }
        .sheet(item: $hoja, onDismiss: reload) { $0.vista }
        .alert(Metas24Text.deleteTitle, isPresented: $preguntaBorrar) {
            Button(L10n.Action.cancel, role: .cancel) {}
            Button(Metas24Text.detailDelete, role: .destructive, action: borrar)
        } message: {
            Text(Metas24Text.deleteMessage)
        }
        .onAppear(perform: reload)
        .onChange(of: sessionState.dataVersion) { _, _ in reload() }
    }

    // MARK: - Partes

    @ViewBuilder
    private func contenido(fila: MetasServicio.Fila, lectura: MetasServicio.Lectura) -> some View {
        hero(fila)
        acciones(fila)
        if fila.cumplida {
            Text(Metas24Text.detailDoneNotice)
                .font(DS.Typography.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.Spacing.lg)
                .solidCard()
                .accessibilityIdentifier("metas_detail_done")
        }
        SectionBox(title: Metas24Text.detailWhere) {
            ForEach(Array(fila.porCuenta.enumerated()), id: \.offset) { indice, parte in
                if let cuenta = lectura.cuenta(parte.cuenta) {
                    AdaptiveRowStack {
                        Text(cuenta.name).font(DS.Typography.label)
                    } trailing: {
                        AmountText(value: parte.monto, currencyCode: cuenta.currencyCode, font: DS.Typography.label,
                                   animatesValue: true)
                    }
                    .padding(DS.Spacing.lg)
                    .accessibilityElement(children: .combine)
                    if indice < fila.porCuenta.count - 1 { Divider().padding(.leading, DS.Spacing.lg) }
                }
            }
        }
        if !fila.cumplida {
            SectionBox(title: Metas24Text.detailProjection) {
                proyeccion(fila)
            }
        }
        SectionBox(title: Metas24Text.detailMonthly) {
            Text(fila.montoMensual > 0
                 ? Metas24Text.perMonth(dinero(fila.montoMensual, fila.divisa))
                 : dinero(0, fila.divisa))
                .font(DS.Typography.label)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.Spacing.lg)
                .accessibilityIdentifier("metas_detail_monthly")
        }
        Text(Metas24Text.detailExplain)
            .font(DS.Typography.caption)
            .foregroundStyle(.thSecondaryText)
        if !movimientos.isEmpty {
            MetaMovimientosSection(movimientos: movimientos, divisa: fila.divisa, cuentas: cuentasDeMovimientos)
        }
        if let errorMessage {
            Text(errorMessage).font(DS.Typography.caption).foregroundStyle(Color.hotPink)
        }
    }

    private func hero(_ fila: MetasServicio.Fila) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(Metas24Text.detailHero)
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
            AmountText(value: fila.actual, currencyCode: fila.divisa, font: DS.Typography.panelHeroAmount,
                       animatesValue: true)
                .accessibilityIdentifier("metas_detail_amount")
            ProgressView(value: fila.progreso)
                .tint(theme.accent)
                .accessibilityHidden(true)
            Text(subtituloHero(fila))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func subtituloHero(_ fila: MetasServicio.Fila) -> String {
        let objetivo = dinero(fila.objetivo, fila.divisa)
        guard let fecha = fila.fechaObjetivo else { return Metas24Text.detailOfNoDate(objetivo) }
        return Metas24Text.detailOfFor(objetivo, Metas24Text.month(MetasCalculo.Mes.de(fecha, calendar: .current)))
    }

    private func acciones(_ fila: MetasServicio.Fila) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Spacing.sm) { botones(fila) }
            VStack(spacing: DS.Spacing.sm) { botones(fila) }
        }
    }

    @ViewBuilder
    private func botones(_ fila: MetasServicio.Fila) -> some View {
        YalaSecondaryButton(Metas24Text.actionAdd, icon: "plus", isDisabled: fila.cumplida) {
            hoja = .mover(.agregar, meta: metaID, cuenta: nil)
        }
        .accessibilityIdentifier("metas_detail_add")
        YalaSecondaryButton(Metas24Text.actionWithdraw, icon: "minus", isDisabled: fila.actual <= 0) {
            hoja = .mover(.retirar, meta: metaID, cuenta: nil)
        }
        .accessibilityIdentifier("metas_detail_withdraw")
        YalaSecondaryButton(Metas24Text.actionUse, icon: "cart", isDisabled: fila.actual <= 0) {
            hoja = .usar(metaID)
        }
        .accessibilityIdentifier("metas_detail_use")
    }

    /// Las barras (en gris lo que entró, en el acento lo proyectado, ✓ en el mes en que llegas) y la frase con la cifra.
    private func proyeccion(_ fila: MetasServicio.Fila) -> some View {
        let maximo = max(1, fila.barras.map(\.monto).max() ?? 1)
        let frase = fraseProyeccion(fila)
        return VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: .bottom, spacing: DS.Spacing.xs) {
                ForEach(fila.barras, id: \.mes) { barra in
                    VStack(spacing: DS.Spacing.xs) {
                        if barra.llega {
                            Image(systemName: "checkmark.circle.fill")
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(theme.accentText)
                        }
                        RoundedRectangle(cornerRadius: DS.Radius.xs)
                            .fill(barra.proyectada ? theme.accent.opacity(0.55) : Color.secondary.opacity(0.35))
                            .frame(height: max(4, 90 * CGFloat(barra.monto) / CGFloat(maximo)))
                        Text(Metas24Text.month(barra.mes))
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 130, alignment: .bottom)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Metas24Text.detailProjection)
            .accessibilityValue(frase)
            Text(frase)
                .font(DS.Typography.caption)
                .accessibilityIdentifier("metas_detail_projection_text")
            Text(Metas24Text.detailRhythm(dinero(fila.ritmo, fila.divisa)))
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)
        }
        .padding(DS.Spacing.lg)
    }

    private func fraseProyeccion(_ fila: MetasServicio.Fila) -> String {
        guard let fecha = fila.fechaObjetivo else {
            guard let llegas = fila.llegas else { return Metas24Text.detailNever }
            return Metas24Text.detailArrives(Metas24Text.longMonth(llegas))
        }
        let mesObjetivo = MetasCalculo.Mes.de(fecha, calendar: .current)
        if let llegas = fila.llegas, llegas <= mesObjetivo {
            return Metas24Text.detailEarly(Metas24Text.longMonth(llegas))
        }
        return Metas24Text.detailNeeds(Metas24Text.longMonth(mesObjetivo), dinero(fila.necesitasAlMes ?? 0, fila.divisa))
    }

    // MARK: - Datos

    private func dinero(_ valor: Double, _ divisa: String) -> String {
        appPreferences.currency(valor, currencyCode: divisa, forceFullPrecision: true)
    }

    private func reload() {
        let nueva = MetasServicio.leer(context: modelContext)
        lectura = nueva
        movimientos = MovimientosDeMeta.de(metaID, en: nueva.foto)
        cuentasDeMovimientos = MovimientosDeMeta.cuentas(de: movimientos, context: modelContext)
    }

    private func borrar() {
        guard let goal = lectura?.meta(metaID) else { return }
        // El cuerpo no vuelve a leer la meta borrada: sin lectura no pinta nada mientras se cierra.
        let anterior = lectura
        lectura = nil
        if MetasServicio.eliminar(goal, context: modelContext) {
            DS.Haptic.warning()
            dismiss()
        } else {
            lectura = anterior
            DS.Haptic.error()
            errorMessage = Metas24Text.saveError
        }
    }
}
